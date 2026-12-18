# ADR 0011: MVP 데이터베이스 ERD와 영속성 경계

- 상태: 승인 — MVP 우선 범위의 1차 스키마 구현 기준; 계산·Agent 세부 스키마는 후속
- 작성일: 2026-12-18
- 적용 범위: Spring Boot MVP의 PostgreSQL 주요 엔티티, FK 관계, 변경 이력 및 Flyway 구현 순서
- 관계: [ADR 0009](0009-modular-monolith-api-architecture.md)의 모듈형 모놀리스·Flyway 방침과 API 파트별 논리 계약을 DB 설계로 구체화한다.

## 맥락

현재 Spring Boot 골격에는 PostgreSQL 연결과 Flyway가 설정되어 있고, `V1__initialize_schema.sql`은 `corplens_schema_marker` 기술 표식만 만든다. 제품 테이블은 없다. Notion의 `12. API 명세 및 ERD 초안`은 저장 스키마와 ERD가 미정이라고 기록하고 있어, 최신 상세 API 계약 및 이 ERD와 동기화된 데이터베이스 결정으로 간주하지 않는다. API 문서는 사용자별 분석·초안·보고서와 공유 기업·공시 원자료를 분리하고, DART 접수번호·원계정·계산 산식·근거를 재현 가능하게 연결하도록 요구한다.

분석 생성 API는 자료 미수집 상태도 허용하고, 수집 뒤 재무 계산을 요청한다. 반면 기존 명세는 `analysis_id`를 사실상 불변 snapshot처럼 다루기도 한다. 이 둘을 함께 지원하려면 사용자 작업의 논리적 컨테이너와 자료·산식 버전이 고정된 계산 snapshot을 별도 엔티티로 두는 편이 적합하다.

정정 이력 자동화, 원본 응답 blob 보존, 사람 검토 기록 저장 정책은 아직 정해지지 않았다. 사용자 확인에 따라 MVP 보고서는 HWPX만 생성하고, 계정 탈퇴 요청 시 접근을 즉시 막은 뒤 연결된 HWPX artifact와 보고서 버전, 해당 보고서의 초안 내용을 7일 후 정리하는 기준을 채택한다. 재가입·복구 정책은 미정이다.

## 목표 ERD

```mermaid
erDiagram
    USERS ||--o{ SESSIONS : has
    USERS ||--o{ EMAIL_VERIFICATION_TOKENS : receives
    USERS ||--o{ PASSWORD_RESET_TOKENS : receives
    USERS ||--o{ ANALYSES : owns
    USERS ||--o{ JOBS : owns
    USERS ||--o{ DRAFTS : owns
    USERS ||--o{ REPORTS : owns
    USERS o|--o{ IDEMPOTENCY_RECORDS : scopes

    COMPANIES ||--o{ INGEST_RUNS : collects
    INGEST_RUNS ||--o{ INGEST_RUN_ITEMS : records
    COMPANIES ||--o{ DISCLOSURES : publishes
    COMPANIES ||--o{ REPORT_SELECTIONS : selects
    DISCLOSURES o|--o{ INGEST_RUN_ITEMS : fetched
    DISCLOSURES ||--o{ REPORT_SELECTIONS : selected_as
    COMPANIES ||--o{ FINANCIAL_RAW_ROWS : reports
    DISCLOSURES ||--o{ FINANCIAL_RAW_ROWS : contains
    INGEST_RUN_ITEMS ||--o{ FINANCIAL_RAW_ROWS : ingests

    REPORT_SELECTIONS ||--o{ ANALYSIS_SNAPSHOTS : anchors
    ANALYSES ||--o{ ANALYSIS_SNAPSHOTS : versions
    MAPPING_VERSIONS ||--o{ ACCOUNT_MAPPINGS : defines
    MAPPING_VERSIONS ||--o{ NORMALIZED_INPUTS : used_by
    NORMALIZED_INPUTS ||--o{ NORMALIZED_INPUT_SOURCES : derived_from
    FINANCIAL_RAW_ROWS ||--o{ NORMALIZED_INPUT_SOURCES : contributes
    ANALYSIS_SNAPSHOTS ||--o{ METRIC_RESULTS : calculates
    METRIC_RESULTS ||--o{ METRIC_RESULT_INPUTS : uses
    NORMALIZED_INPUTS ||--o{ METRIC_RESULT_INPUTS : supplies

    DISCLOSURES ||--o{ EVIDENCE_LOCATIONS : locates
    ANALYSES o|--o{ JOBS : schedules
    ANALYSIS_SNAPSHOTS o|--o{ JOBS : processes
    ANALYSIS_SNAPSHOTS ||--o{ DRAFTS : drafts
    DRAFTS ||--o{ DRAFT_CLAIMS : contains
    DRAFT_CLAIMS ||--o{ CLAIM_METRIC_REFS : cites
    METRIC_RESULTS ||--o{ CLAIM_METRIC_REFS : supports
    DRAFT_CLAIMS ||--o{ CLAIM_EVIDENCE_REFS : cites
    EVIDENCE_LOCATIONS ||--o{ CLAIM_EVIDENCE_REFS : supports

    ANALYSES ||--o{ REPORTS : produces
    REPORTS ||--o{ REPORT_VERSIONS : versions
    ANALYSIS_SNAPSHOTS ||--o{ REPORT_VERSIONS : based_on
    JOBS ||--o{ REPORT_VERSIONS : generates
    REPORT_VERSIONS ||--o{ REPORT_VERSION_METRIC_SELECTIONS : includes
    REPORT_VERSIONS ||--o{ REPORT_ARTIFACTS : stores
    METRIC_RESULTS o|--o{ REPORT_VERSION_METRIC_SELECTIONS : resolves_to
```

## A/B 설계 검토와 MVP 초기 구현 범위

Cursor Agent의 읽기 전용 설계 검토에서 두 구현 순서를 비교했다.

| 기준 | A: 전체 도메인 스키마 선반영 | B: 우선 수직 흐름부터 단계 적용 |
|---|---|---|
| 초기 복잡도 | 계산·근거·Agent 전 테이블의 계약을 한 번에 고정 | 회원·공용 데이터·분석 연결부·HWPX 보고서 흐름을 우선 적용 |
| FK/재현성 | 처음부터 전체 metric→raw 계보 연결 | 원자료·정정 선택·snapshot·보고서 버전은 고정하고 metric/draft 세부 관계는 후속 migration으로 추가 |
| 미정 정책 영향 | 탈퇴 정리·Agent claim·매핑 승인까지 미리 결정해야 함 | 7일 보고서 정리와 미정 재가입 정책을 분리 가능 |
| 확장 부담 | 올바르면 낮지만 잘못 고정하면 큰 ALTER/백필 | 단계별 FK 추가 필요; 이 ADR의 목표 ERD와 API 계약을 참조해 변경 방향을 유지 |

**B를 선택한다.** 논리 목표 ERD는 유지하되, Flyway는 `V2` 회원·기업, `V3` 수집·원자료·보고서 선택, `V4` 분석 snapshot·job·초안 연결, `V5` HWPX 보고서·artifact, `V6` bootstrap marker 정리 순으로 적용한다. 매핑·정규화·metric result 입력 계보와 Agent claim/evidence 세부 테이블은 후속 작업이다. 보고서 계약에 필요한 `analysis_id`, snapshot, `draft_id`, job 및 선택 metric ID 참조는 초기 스키마에서 잃지 않는다.

### 초기 구현 범위 ERD

```mermaid
erDiagram
    USERS ||--o{ SESSIONS : owns
    USERS ||--o{ EMAIL_VERIFICATION_TOKENS : owns
    USERS ||--o{ PASSWORD_RESET_TOKENS : owns
    USERS ||--o{ ANALYSES : owns
    COMPANIES ||--o{ ANALYSES : analyzes
    COMPANIES ||--o{ INGEST_RUNS : collects
    INGEST_RUNS ||--o{ INGEST_RUN_ITEMS : contains
    COMPANIES ||--o{ DISCLOSURES : publishes
    DISCLOSURES ||--o{ REPORT_SELECTIONS : selected_from
    INGEST_RUN_ITEMS ||--o{ FINANCIAL_RAW_ROWS : stores
    REPORT_SELECTIONS ||--o{ ANALYSIS_SNAPSHOTS : pins
    ANALYSES ||--o{ ANALYSIS_SNAPSHOTS : versions
    ANALYSIS_SNAPSHOTS ||--o{ JOBS : processes
    ANALYSIS_SNAPSHOTS ||--o{ DRAFTS : drafts
    ANALYSES ||--o{ REPORTS : groups
    REPORTS ||--o{ REPORT_VERSIONS : versions
    DRAFTS ||--o{ REPORT_VERSIONS : supplies
    JOBS ||--o{ REPORT_VERSIONS : generates
    REPORT_VERSIONS ||--o{ REPORT_VERSION_METRIC_SELECTIONS : selects
    REPORT_VERSIONS ||--o{ REPORT_ARTIFACTS : stores
```

`report_version_metric_selections.metric_id`는 지금은 선택 ID 목록으로 보존하며, finance migration에서 결과 FK를 추가한다. 보고서 생성 버전은 snapshot과 draft를 같은 analysis/owner에 복합 FK로 묶는다. 미수집 analysis에는 snapshot이 없고, 그 상태로 보고서 생성은 허용하지 않는다.

## 엔티티와 책임

### 인증과 사용자 데이터

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `users` | `user_id UUID PK`, `email_canonical`, `password_hash`, `status`, `email_verified_at`, `created_at`, `disabled_at`, `deletion_requested_at`, `email_released_at` | `email_released_at IS NULL`인 동안 이메일 unique. 탈퇴 요청 시 접근 차단·세션 폐기. 이메일 해제 시점은 미정 | UUID·세션 만료 원칙 **확정** / 재가입·이메일 해제 시점 **미정** |
| `sessions` | `session_id UUID PK`, `user_id FK`, `token_hash UNIQUE`, `created_at`, `last_seen_at`, `expires_at`, `revoked_at` | 토큰 원문 금지. `user_id, expires_at, revoked_at` 조회 인덱스 | **확정** |
| `email_verification_tokens` | `token_id UUID PK`, `user_id FK`, `token_hash UNIQUE`, `expires_at`, `consumed_at`, `created_at` | 원문 token 미저장, 1회 사용 | **보완 필요** |
| `password_reset_tokens` | 위 token 필드와 동일 | 이메일 발송 경로 준비 전 실제 발급은 비활성 | 저장 구조 **보완 필요** / 메일 provider **미정** |

### 기업, 수집, 원자료

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `companies` | `corp_code VARCHAR(8) PK`, `corp_name`, `stock_code`, `fiscal_month`, `indexed_at` | 공유 기업 인덱스. 주민/대표자 등 개인정보성 개황 값은 최소 수집 | `corp_code` 중심 식별 **확정** / 검색·색인 갱신정책 **보완 필요** |
| `ingest_runs` | `ingest_run_id UUID PK`, `corp_code FK`, `provider`, `resource_type`, `request_params JSONB`, `status`, `started_at`, `finished_at`, `response_hash` | 실행 단위 이력. 비밀키 및 원문 전체 payload를 넣지 않음 | 이력/해시 보존 **확정** / 오류·재시도 분류 **보완 필요** |
| `ingest_run_items` | `item_id UUID PK`, `ingest_run_id FK`, `corp_code FK`, optional `rcept_no FK`, `fiscal_year`, `reprt_code`, `fs_scope`, `status`, `row_count`, `provider_status`, `safe_error_code` | 복합 FK로 원행과 기업·접수번호·연도·보고서·회계범위가 일치해야 함 | **보완 필요** |
| `disclosures` | `rcept_no VARCHAR(14) PK`, `corp_code FK`, `report_nm`, `rcept_dt`, `report_type`, `rm`, `source_url`, `first_seen_at`, `last_seen_at` | 접수번호로 정정·원문 계보 연결. 공시 원문 자체는 저장하지 않음 | 식별·정정 추적 **확정** |
| `report_selections` | `selection_id UUID PK`, `corp_code FK`, `fiscal_year`, `reprt_code`, `fs_scope`, `selected_rcept_no FK`, `rule_version`, `selection_seq`, `supersedes_selection_id FK`, `selected_at` | `(corp_code, fiscal_year, reprt_code, fs_scope, selection_seq)` unique. 기업·기간·보고서·범위가 같은 이력만 supersede 가능. 상태는 선후 관계로 판별 | 정정 선택 원칙 **확정** / 자동 검토값 구현 **보완 필요** |
| `financial_raw_rows` | `raw_row_id UUID PK`, `ingest_item_id FK`, `corp_code FK`, `rcept_no FK`, `bsns_year`, `reprt_code`, `fs_div`, `sj_div`, 계정 ID·명·상세, 원 금액 문자열, 기간명, `currency`, `provider_row_ordinal`, `collected_at` | 원 금액은 문자열로 보존. 계정 ID만으로 unique 설정 금지; 동일 계정의 반복 행·상세행을 보존 | 원행 계보 **확정** / 단위 필드 및 row fingerprint **보완 필요** |

### 매핑, 정규화, 계산

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `mapping_versions` | `mapping_version_id UUID PK`, `version_key UNIQUE`, `status`, `created_at`, `approved_at`, `source_note` | 적용된 버전은 수정하지 않고 새 버전을 발행 | 버전 추적 **확정** / 승인 workflow **보완 필요** |
| `account_mappings` | `mapping_id UUID PK`, `mapping_version_id FK`, `provider`, `account_id`, `sj_div`, 정규화 개념 ID, 적용 범위, `mapping_rule` | 비표준·중복·합산 규칙을 명시하고 버전에 귀속 | 기업별 매핑 **보완 필요** |
| `normalized_inputs` | `normalized_input_id UUID PK`, `mapping_version_id FK`, 정규화 개념 ID, `numeric` 값, 단위, 기간, `status`, `status_reason` | 결측을 0으로 대체하지 않음. 원문 숫자와 변환값 분리 | 정규화 규칙 **보완 필요** |
| `normalized_input_sources` | `normalized_input_id FK`, `raw_row_id FK`, `contribution_role`, `contribution_order`; 복합 PK | 여러 원행 합산 및 입력 계보를 N:M으로 표현 | 출처 연결 **확정** |
| `metric_results` | `metric_result_id UUID PK`, `snapshot_id FK`, `metric_id`, `formula_version`, `mapping_version_id FK`, 값 nullable, 단위, 상태·사유, 표시 정밀도, 계산 시각 | `(snapshot_id, metric_id, calculation_seq)` unique. 산식 값은 `numeric`, JSON에서는 decimal 문자열 | 산식·입력 추적 **확정** / 정밀도·반올림 구현 **보완 필요** |
| `metric_result_inputs` | `metric_result_id FK`, `normalized_input_id FK`, 입력 역할; 복합 PK | 계산에 사용한 정규화 입력을 정확히 고정 | **보완 필요** |

산식 정의와 formula bundle은 MVP에서 DB 편집형 마스터로 만들지 않고 코드의 버전으로 관리하는 안을 권합니다. 결과 행에는 `formula_bundle_version`과 `formula_version`을 기록합니다. 사용자 임의 공식 편집 기능은 MVP 범위에 없습니다.

### 분석 snapshot, 근거, Agent

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `analyses` | `analysis_id UUID PK`, `owner_user_id FK`, `corp_code FK`, `fiscal_year`, `reprt_code`, `fs_scope`, `financial_data_status`, `created_at`, `archived_at` | 사용자가 요청한 분석 맥락의 논리 컨테이너. 같은 조건의 새 요청은 별도 ID 가능. MVP는 annual report code 11011 | 초기 저장 경계 **승인** |
| `analysis_snapshots` | `snapshot_id UUID PK`, `analysis_id FK`, `snapshot_seq`, `selection_id FK NOT NULL`, `formula_bundle_version`, nullable `mapping_version_key`, `created_at` | 불변 기준. 회사·연도·보고서·CFS/OFS가 analysis 및 selection과 일치해야 함. 미수집이면 snapshot 미생성 | 재현성 원칙 **확정** / metric 계보는 후속 |
| `evidence_locations` | `location_id UUID PK`, `rcept_no FK`, section/page/locator, excerpt 선택값, `location_status`, `checked_at` | 원문 위치와 원문 접근 상태를 분리. 전체 문서 파일을 DB에 넣지 않음 | 위치 상태 구분 **확정** / excerpt 저장조건 **보완 필요** |
| `drafts` | `draft_id UUID PK`, `owner_user_id FK`, `analysis_id FK`, `snapshot_id FK`, `draft_content JSONB`, `model_id`, `prompt_version`, `verification_status`, `created_at`, `purge_after` | 초기 스키마는 JSON 문서 본문과 검증 집계만 저장. claim/evidence 관계는 후속 finance/agent 스키마에서 정규화 | 초기 연결 **승인** / claim 세부 구조 **후속** |
| `draft_claims` | `claim_id UUID PK`, `draft_id FK`, 주장 유형, 텍스트, `verification_status`, `status_reason`, `display_order` | 생성된 문장을 주장 단위로 분리 | **보완 필요** |
| `claim_metric_refs` | `claim_id FK`, `metric_result_id FK`; 복합 PK | 주장에 연결된 정확한 수치 결과 참조 | **확정** |
| `claim_evidence_refs` | `claim_id FK`, `location_id FK`; 복합 PK | 주장에 연결된 공시·문서 위치 참조 | **확정** |

### 작업과 보고서

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `jobs` | `job_id UUID PK`, `owner_user_id FK`, `job_type`, `analysis_id FK NULL`, `snapshot_id FK NULL`, `status`, lease/heartbeat, attempt count, safe error code, timestamps | raw stack trace나 비밀정보 저장 금지. snapshot이 있으면 analysis도 있어야 하며 동일 owner/analysis/snapshot 관계를 복합 FK로 강제 | **보완 필요** |
| `reports` | `report_id UUID PK`, `owner_user_id FK`, `analysis_id FK`, `created_at`, `purge_after` | 안정적인 사용자 보고서 ID. 탈퇴 시 7일 후 정리 시각 설정 | 7일 purge 기준 **확정** |
| `report_versions` | `report_version_id UUID PK`, `report_id FK`, `snapshot_id FK`, `draft_id FK`, `generation_job_id FK`, `version_no`, `created_at` | 재생성은 새 불변 버전. 상태는 생성 job에서 읽고 중복 상태를 저장하지 않음 | 버전 및 연결 **확정** |
| `report_version_metric_selections` | `report_version_id FK`, `metric_id`, `display_order`; 복합 PK | 보고서 버전의 선택 목록은 수정 불가; 탈퇴 purge 때 버전 삭제 직전 삭제. finance migration에서 해당 snapshot의 `metric_result_id` FK를 추가 | 초기 선택 목록 불변성 **승인** / 결과 FK **후속** |
| `report_artifacts` | `artifact_id UUID PK`, `report_version_id FK`, `artifact_format=HWPX`, `storage_provider`, `storage_key`, `sha256`, MIME, byte size, status, retry timestamps/count | object 삭제 실패 시 `DELETE_PENDING`과 저장 key를 보존해 재시도. object 삭제 성공 후 artifact·report·version metadata 행 hard delete | HWPX와 7일 purge **승인** / storage provider **미정** |
| `idempotency_records` | `scope_key_hash`, nullable `owner_user_id FK`, `route_template`, `idempotency_key_hash`, body hash, response/resource reference, expiry | `scope_key_hash + route_template + idempotency_key_hash` unique. 원 키와 본문 전체를 저장하지 않음 | 원칙 **확정** / 익명 요청 scope·TTL **보완 필요** |

사람 검토 기록과 세부 `draft_claims`/evidence 참조 테이블은 API와 판정 필드가 확정되기 전까지 만들지 않는다. 현재 검토 API 초안도 MVP 구현 범위에서 제외되어 있다.

## 공통 저장 규칙 제안

- 서비스 생성 리소스의 기본 키는 UUID. `corp_code`, `rcept_no`, 계정 ID는 원본 형식의 문자열을 유지한다.
- 시간은 PostgreSQL `TIMESTAMPTZ`로 UTC 저장, 사업일은 `DATE`로 분리한다. 금액 원문은 `TEXT`, 정규화 수치는 충분한 정밀도의 `NUMERIC`으로 저장하고 적용 scale은 검산 후 확정한다.
- 상태는 초기에 `VARCHAR`와 필요한 `CHECK` 제약으로 관리한다. PostgreSQL enum 타입은 상태 확장 시 migration 부담이 있어 사용하지 않는 안을 권한다.
- FK는 이력·공유 출처 계보가 cascade로 사라지지 않도록 기본 `ON DELETE RESTRICT`를 사용한다. 실제 삭제가 필요한 사용자 데이터는 보존 결정 후 명시적 정리 migration/service로 처리한다.
- `JSONB`는 제공처 요청 조건, locator처럼 구조가 유동적인 보조 메타데이터에 한정한다. 핵심 검색·관계·상태 필드는 정규 컬럼으로 둔다.
- Redis는 아직 backend scaffold의 범위가 아니며 PostgreSQL 원자료·snapshot·보고서 파일을 대체하지 않는다. Redis 도입 시 재생성 가능한 cache만 저장하고, 읽기 때 TTL을 갱신해 30일 미사용이면 만료시키는 안을 권한다. cache hit count는 삭제 판단의 필수값이 아니다. 사용량 분석이 필요하면 cache 수명주기와 분리해 집계한다.

## 핵심 관계와 동작

1. **공유 원자료와 사용자 소유 결과를 분리한다.** `companies`, `disclosures`, `financial_raw_rows`는 공용 출처 데이터이고 `analyses`, `drafts`, `reports`, `jobs`는 사용자 소유 데이터다.
2. **정정 선택은 버전 행을 추가한다.** `report_selections`가 선택 규칙 버전과 이전 선택을 가리킨다. 이미 생성된 `analysis_snapshots`는 기존 selection을 계속 참조한다.
3. **분석 요청과 계산 기준을 분리한다.** `analyses`는 화면/사용자 작업 ID이고 `analysis_snapshots`는 접수번호·CFS/OFS·formula bundle·mapping version이 고정된 재현 단위다. snapshot이 없으면 지표 계산·draft·report를 만들 수 없다.
4. **입력 계보를 여러 단계로 보존한다.** `metric_results` → `metric_result_inputs` → `normalized_input_sources` → `financial_raw_rows` → `disclosures` 순으로 원 공시까지 추적한다.
5. **탈퇴 정리는 예약하고 공유 데이터는 보존한다.** 탈퇴 요청 시 계정을 즉시 비활성화하고 모든 세션을 revoke한다. 연결 보고서와 보고서용 초안에는 `purge_after = deletion_requested_at + 7 days`를 설정한다. 정리 worker는 object delete에 실패하면 artifact를 `DELETE_PENDING`으로 유지하고 다음 시각에 재시도한다. object 삭제 성공 뒤 artifact 행, report-version metric 선택·version, report 행을 실제 삭제한다. draft는 만료 대상 보고서에서 더 이상 참조하지 않을 때 삭제한다. 공유 기업·공시·재무 원자료는 삭제하지 않는다. 재가입·복구 정책은 별도 결정 전 구현하지 않는다. `email_released_at`은 추후 정책에 따라 이메일 고유값을 해제할 수 있게 하는 필드이며, 해제 시점 동작은 미구현이다.
6. **파일과 전체 DART 응답은 PostgreSQL에 넣지 않는다.** HWPX 본문은 외부 파일 저장소에 두고 artifact row는 provider/key/hash/size/MIME만 갖는다. 개발/운영 저장 provider는 아직 선택하지 않았다. 전체 provider response blob 저장은 이용 조건 확인 전 보류한다.

## API 계약에 필요한 보완

초기 스키마는 아래 기준으로 API를 구현한다. 특히 `analysis_id`와 immutable `snapshot_id`를 분리하고, 보고서 생성은 snapshot과 검증된 draft를 함께 요구한다. 파트별 API 문서는 이 구현 기준에 맞춰 동기화해야 한다.

| API 영역 | 제안 변경 | 상태 |
|---|---|---|
| `POST /analyses` | 논리 analysis를 만들고 자료가 선택되면 별도 snapshot을 생성. 자료 미수집이면 snapshot 없이 `NOT_INGESTED` 반환 | **기준 승인** |
| 계산 요청/조회 | 입력과 metric 결과를 snapshot에 귀속. metric table과 raw input lineage는 후속 migration으로 확장 | API 동기화 **보완 필요** |
| draft/report/job | owner·analysis·snapshot의 관계를 DB 복합 FK로 검증. 보고서 버전은 snapshot·draft·생성 job을 함께 고정 | **기준 승인** |
| 탈퇴 | 세션과 접근을 즉시 차단하고, 보고서·보고서용 draft purge 시각을 7일 뒤로 예약 | 정책 **승인** / 정리 worker **미구현** |
| 사람 검토 | 저장 테이블/API 필드 정의를 검토 API 결정까지 보류 | **미정** |

`analysis_snapshots`는 자료 선택과 계산 재현성을 위한 저장 단위이며, 프론트엔드의 `F/S/R` 임시 선택을 자동으로 저장하지 않는다.

## Flyway 이행 순서 제안

현재 PR에서 추가된 V1은 기술 표식 `corplens_schema_marker`만 만든다. 이 테이블은 제품 도메인 데이터가 아니다. 실제 도메인 마이그레이션을 추가할 때는 기존 V1을 수정하지 않고 후속 migration에서 표식 테이블을 제거하는 방식을 권한다. 이미 공유된 migration을 다시 작성하지 않기 위함이다.

1. `V2`: users, sessions, verification/reset tokens, companies
2. `V3`: ingest runs/items, disclosures, report selections, financial raw rows
3. `V4`: analyses/snapshots, DB-backed jobs, initial draft document, idempotency
4. `V5`: reports, immutable report versions, selected metric IDs, HWPX artifact metadata, report/draft purge scheduling fields
5. `V6`: bootstrap marker cleanup; finance metric and Agent/evidence detail follow in later migrations

마이그레이션은 로컬의 빈 PostgreSQL에서 전체 적용과 schema 검증을 거친다. 적용된 migration은 수정하지 않고, 변경은 전진 migration으로 반영한다. purge worker와 Redis cache TTL 자동화는 이 DDL만으로 구현 완료된 것이 아니다.

## 검토 및 결정이 필요한 항목

| 항목 | 추천안 | 상태 |
|---|---|---|
| PostgreSQL 주요 엔티티와 FK 계보 | 본 ERD 초기 구현 범위의 세 경계 | **승인** — Flyway V2–V6 |
| analysis와 snapshot 분리 | 분석 요청은 유지하고 선택 source를 immutable snapshot으로 고정 | **승인** — API 필드 동기화 보완 필요 |
| 값·상태 컬럼 | 원 금액 문자열, 후속 계산값 numeric, 상태는 문자열과 제한된 check | DDL 범위별 적용 |
| 탈퇴 후 보고서 | 즉시 접근 차단, 보고서/HWPX/해당 draft content를 7일 뒤 purge; 공유 DART 원자료 유지 | **승인** / 배치 미구현 |
| 재가입·복구 | 이메일 재사용·계정 복구 시나리오 | **미정** |
| Redis cache | PostgreSQL 원본을 대체하지 않는 재생성 cache; idle 30일 TTL | **보완 필요** — Redis 도입 전 ADR과 운영 구현 필요 |
| DART 전체 응답 저장 | 저장하지 않고 원행 및 응답 해시 유지 | 제공 조건 확인 전 **미정** |
| account mapping 승인 workflow | 버전 행을 immutable로 보존하고 적용 시 승인 metadata 필요 | **보완 필요** |
| 사람 검토 데이터 | 현재 MVP schema 밖에 두고 별도 결정 후 추가 | **미정** |

## 결과

- 우선 구현 범위를 회원, 기업·수집·원자료, 분석 연결부, HWPX 보고서로 구분했다.
- 자료 미수집 상태의 analysis와 실제 계산 가능한 snapshot을 구분한다.
- snapshot·draft·job·report version의 owner/analysis 관계를 FK로 검증한다.
- 탈퇴 보고서 정리와 cache 정책을 명시하되, 자동화 미구현 상태를 구분한다.
- 이 ADR은 초기 persistence baseline 승인이다. finance/evidence/Agent 세부 스키마와 재가입 정책은 후속 결정이다.

## 참고

- [ADR 0009: MVP 내부 API와 백엔드 구조](0009-modular-monolith-api-architecture.md)
- [API 공통 계약](api/README.md), [기업·데이터 수집 API](api/01-company-data-api.md), [재무 분석 API](api/02-financial-analysis-api.md), [분석 조회 API](api/06-analysis-query-review-api.md), [인증 API](api/07-authentication-api.md)
