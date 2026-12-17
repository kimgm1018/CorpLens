# ADR 0011: MVP 데이터베이스 ERD와 영속성 경계

- 상태: 제안 — ERD 및 저장 경계 검토 초안
- 작성일: 2026-12-17
- 적용 범위: Spring Boot MVP의 PostgreSQL 주요 엔티티, FK 관계, 변경 이력 및 Flyway 구현 순서
- 관계: [ADR 0009](0009-modular-monolith-api-architecture.md)의 모듈형 모놀리스·Flyway 방침과 API 파트별 논리 계약을 DB 설계로 구체화한다.

## 맥락

현재 Spring Boot 골격에는 PostgreSQL 연결과 Flyway가 설정되어 있고, `V1__initialize_schema.sql`은 `corplens_schema_marker` 기술 표식만 만든다. 제품 테이블은 없다. API 문서는 사용자별 분석·초안·보고서와 공유 기업·공시 원자료를 분리하고, DART 접수번호·원계정·계산 산식·근거를 재현 가능하게 연결하도록 요구한다.

분석 생성 API는 자료 미수집 상태도 허용하고, 수집 뒤 재무 계산을 요청한다. 반면 기존 명세는 `analysis_id`를 사실상 불변 snapshot처럼 다루기도 한다. 이 둘을 함께 지원하려면 사용자 작업의 논리적 컨테이너와 자료·산식 버전이 고정된 계산 snapshot을 별도 엔티티로 두는 편이 적합하다.

정정 이력 자동화, 원본 응답 blob 보존, 사용자 산출물 보존기간, 사람 검토 기록 저장 정책은 아직 정해지지 않았다. 이 초안은 이 항목들을 확정된 요구처럼 DB에 고정하지 않는다.

## 제안 ERD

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
    REPORT_VERSIONS ||--o{ REPORT_VERSION_METRICS : includes
    METRIC_RESULTS ||--o{ REPORT_VERSION_METRICS : snapshots
```

## 엔티티와 책임

### 인증과 사용자 데이터

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `users` | `user_id UUID PK`, `email_canonical`, `password_hash`, `status`, `email_verified_at`, `created_at`, `disabled_at` | 정규화 이메일 unique. 불필요한 이름·주소 등 프로필 필드는 만들지 않음 | 사용자 UUID·최소 프로필 **확정** / 보존·탈퇴 데이터 정책 **미정** |
| `sessions` | `session_id UUID PK`, `user_id FK`, `token_hash UNIQUE`, `created_at`, `last_seen_at`, `expires_at`, `revoked_at` | 토큰 원문 금지. `user_id, expires_at, revoked_at` 조회 인덱스 | **확정** |
| `email_verification_tokens` | `token_id UUID PK`, `user_id FK`, `token_hash UNIQUE`, `expires_at`, `consumed_at`, `created_at` | 원문 token 미저장, 1회 사용 | **보완 필요** |
| `password_reset_tokens` | 위 token 필드와 동일 | 이메일 발송 경로 준비 전 실제 발급은 비활성 | 저장 구조 **보완 필요** / 메일 provider **미정** |

### 기업, 수집, 원자료

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `companies` | `corp_code VARCHAR(8) PK`, `corp_name`, `stock_code`, `fiscal_month`, `indexed_at` | 공유 기업 인덱스. 주민/대표자 등 개인정보성 개황 값은 최소 수집 | `corp_code` 중심 식별 **확정** / 검색·색인 갱신정책 **보완 필요** |
| `ingest_runs` | `ingest_run_id UUID PK`, `corp_code FK`, `provider`, `resource_type`, `request_params JSONB`, `status`, `started_at`, `finished_at`, `response_hash` | 실행 단위 이력. 비밀키 및 원문 전체 payload를 넣지 않음 | 이력/해시 보존 **확정** / 오류·재시도 분류 **보완 필요** |
| `ingest_run_items` | `item_id UUID PK`, `ingest_run_id FK`, optional `rcept_no FK`, `fiscal_year`, `reprt_code`, `fs_div`, `status`, `row_count`, `provider_status`, `safe_error_code` | 연도·범위별 부분 성공을 기록하고 해당하면 원 접수번호를 연결 | **보완 필요** |
| `disclosures` | `rcept_no VARCHAR(14) PK`, `corp_code FK`, `report_nm`, `rcept_dt`, `report_type`, `rm`, `source_url`, `first_seen_at`, `last_seen_at` | 접수번호로 정정·원문 계보 연결. 공시 원문 자체는 저장하지 않음 | 식별·정정 추적 **확정** |
| `report_selections` | `selection_id UUID PK`, `corp_code FK`, `fiscal_year`, `reprt_code`, `fs_div`, `selected_rcept_no FK`, `rule_version`, `selection_seq`, `supersedes_selection_id FK`, `selected_at`, `selection_status` | `(corp_code, fiscal_year, reprt_code, fs_div, selection_seq)` unique. 수정 대신 새 행을 추가하는 이력. 분석 snapshot은 선택 ID를 고정 참조 | 정정 선택 원칙 **확정** / 자동 검토값 구현 **보완 필요** |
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
| `analyses` | `analysis_id UUID PK`, `owner_user_id FK`, `corp_code FK`, `fiscal_year`, `fs_div`, `created_at`, `archived_at` | 사용자가 요청한 분석 맥락의 논리 컨테이너. 같은 조건의 새 요청은 별도 ID 가능 | **보완 필요** |
| `analysis_snapshots` | `snapshot_id UUID PK`, `analysis_id FK`, `snapshot_seq`, `selection_id FK NOT NULL`, `formula_bundle_version`, `mapping_version_id FK`, `availability`, `created_at` | 불변 계산 기준. 자료 미수집 시 snapshot을 만들지 않고 analysis만 생성. 자료 확보 후 source selection을 고정해 생성 | 재현성 원칙 **확정** / API ID·재계산 흐름 **보완 필요** |
| `evidence_locations` | `location_id UUID PK`, `rcept_no FK`, section/page/locator, excerpt 선택값, `location_status`, `checked_at` | 원문 위치와 원문 접근 상태를 분리. 전체 문서 파일을 DB에 넣지 않음 | 위치 상태 구분 **확정** / excerpt 저장조건 **보완 필요** |
| `drafts` | `draft_id UUID PK`, `owner_user_id FK`, `snapshot_id FK`, `model_id`, `prompt_version`, `verification_status`, `created_at` | 초안 생성 단위. 생성본을 덮지 않고 새 draft로 보존 | 근거·검증 추적 **확정** |
| `draft_claims` | `claim_id UUID PK`, `draft_id FK`, 주장 유형, 텍스트, `verification_status`, `status_reason`, `display_order` | 생성된 문장을 주장 단위로 분리 | **보완 필요** |
| `claim_metric_refs` | `claim_id FK`, `metric_result_id FK`; 복합 PK | 주장에 연결된 정확한 수치 결과 참조 | **확정** |
| `claim_evidence_refs` | `claim_id FK`, `location_id FK`; 복합 PK | 주장에 연결된 공시·문서 위치 참조 | **확정** |

### 작업과 보고서

| 테이블 | 핵심 필드 제안 | 제약·책임 | 상태 |
|---|---|---|---|
| `jobs` | `job_id UUID PK`, `owner_user_id FK`, `job_type`, `analysis_id FK NULL`, `snapshot_id FK NULL`, `status`, lease/heartbeat, retry count, safe error code, timestamps | raw stack trace나 비밀정보 저장 금지. 작업을 시작한 소유자를 고정 | **보완 필요** |
| `reports` | `report_id UUID PK`, `owner_user_id FK`, `analysis_id FK`, `created_at` | 보고서의 논리적 리소스. 내용 파일은 버전 행에 둠 | **보완 필요** |
| `report_versions` | `report_version_id UUID PK`, `report_id FK`, `snapshot_id FK`, `draft_id FK`, `generation_job_id FK`, `version_no`, status, `storage_key`, `sha256`, MIME, size, generated_at | 파일은 object storage 참조만 저장. 재생성해도 이전 버전을 덮지 않음 | 이력·출처 추적 **확정** / object storage·보존정책 **보완 필요** |
| `report_version_metrics` | `report_version_id FK`, `metric_result_id FK`, `display_order`; 복합 PK | 사용자 선택 R 집합을 해당 snapshot의 계산 결과에 고정 | **보완 필요** |
| `idempotency_records` | `scope_key_hash`, nullable `owner_user_id FK`, route, key, body hash, response/resource reference, expiry | `scope_key_hash + route + key` unique. 동일 키/본문 재요청의 결과 재사용. 민감 본문 전체 저장은 피함 | 원칙 **확정** / 익명 요청 scope·TTL **보완 필요** |

사람 검토 기록 테이블은 API와 판정 필드가 확정되기 전까지 만들지 않는다. 현재 검토 API 초안도 MVP 구현 범위에서 제외되어 있다.

## 공통 저장 규칙 제안

- 서비스 생성 리소스의 기본 키는 UUID. `corp_code`, `rcept_no`, 계정 ID는 원본 형식의 문자열을 유지한다.
- 시간은 PostgreSQL `TIMESTAMPTZ`로 UTC 저장, 사업일은 `DATE`로 분리한다. 금액 원문은 `TEXT`, 정규화 수치는 충분한 정밀도의 `NUMERIC`으로 저장하고 적용 scale은 검산 후 확정한다.
- 상태는 초기에 `VARCHAR`와 필요한 `CHECK` 제약으로 관리한다. PostgreSQL enum 타입은 상태 확장 시 migration 부담이 있어 사용하지 않는 안을 권한다.
- FK는 이력·공유 출처 계보가 cascade로 사라지지 않도록 기본 `ON DELETE RESTRICT`를 사용한다. 실제 삭제가 필요한 사용자 데이터는 보존 결정 후 명시적 정리 migration/service로 처리한다.
- `JSONB`는 제공처 요청 조건, locator처럼 구조가 유동적인 보조 메타데이터에 한정한다. 핵심 검색·관계·상태 필드는 정규 컬럼으로 둔다.

## 핵심 관계와 동작

1. **공유 원자료와 사용자 소유 결과를 분리한다.** `companies`, `disclosures`, `financial_raw_rows`는 공용 출처 데이터이고 `analyses`, `drafts`, `reports`, `jobs`는 사용자 소유 데이터다.
2. **정정 선택은 버전 행을 추가한다.** `report_selections`가 선택 규칙 버전과 이전 선택을 가리킨다. 이미 생성된 `analysis_snapshots`는 기존 selection을 계속 참조한다.
3. **분석 요청과 계산 기준을 분리한다.** `analyses`는 화면/사용자 작업 ID이고 `analysis_snapshots`는 접수번호·CFS/OFS·formula bundle·mapping version이 고정된 재현 단위다. snapshot이 없으면 지표 계산·draft·report를 만들 수 없다.
4. **입력 계보를 여러 단계로 보존한다.** `metric_results` → `metric_result_inputs` → `normalized_input_sources` → `financial_raw_rows` → `disclosures` 순으로 원 공시까지 추적한다.
5. **삭제는 cascade로 처리하지 않는다.** 탈퇴는 사용자 상태 비활성화와 세션 폐기를 수행한다. shared DART 행과 과거 출처 계보가 사용자 삭제에 따라 지워지지 않게 하고, 사용자 결과의 삭제/비식별은 보존 정책 확정 후 별도로 설계한다.
6. **파일과 전체 DART 응답은 PostgreSQL에 넣지 않는다.** 보고서 산출물은 object storage key/hash/size만 DB에 두며, 전체 provider response blob 저장은 이용 조건 확인 전 보류한다.

## API 계약에 필요한 보완

이 ERD가 채택되면 다음 계약 변경이 필요하다. 이 초안만으로 기존 API 계약을 이미 확정 변경한 것으로 보지 않는다.

| API 영역 | 제안 변경 | 상태 |
|---|---|---|
| `POST /analyses` | analysis 컨테이너를 만들고 자료가 있으면 snapshot도 생성. 자료가 없으면 `snapshot_id: null`, `NOT_INGESTED` 반환 | **보완 필요** |
| 계산 요청 | 요청 ID는 `analysis_id`; 서버는 자료 선택이 끝나면 snapshot을 생성/선택하고 결과는 `snapshot_id`에 귀속 | **보완 필요** |
| 분석 결과 조회 | 현재 snapshot 요약을 반환하고 필요하면 `snapshot_id`로 과거 버전을 조회 | **보완 필요** |
| draft/report/job | 각 자원과 snapshot/owner 연결을 응답에 제공하고 owner mismatch는 기존 404 원칙 유지 | **보완 필요** |
| 사람 검토 | 저장 테이블/API 필드 정의를 검토 API 결정까지 보류 | **미정** |

`analysis_snapshots`는 자료 선택과 계산 재현성을 위한 저장 단위이며, 프론트엔드의 `F/S/R` 임시 선택을 자동으로 저장하지 않는다.

## Flyway 이행 순서 제안

현재 PR에서 추가된 V1은 기술 표식 `corplens_schema_marker`만 만든다. 이 테이블은 제품 도메인 데이터가 아니다. 실제 도메인 마이그레이션을 추가할 때는 기존 V1을 수정하지 않고 후속 migration에서 표식 테이블을 제거하는 방식을 권한다. 이미 공유된 migration을 다시 작성하지 않기 위함이다.

1. `V2`: users, sessions, verification/reset tokens, companies
2. `V3`: ingest runs/items, disclosures, report selections, financial raw rows
3. `V4`: mapping versions/rules, normalized inputs/source links, analyses/snapshots, metric results/input links
4. `V5`: evidence locations, drafts/claims/reference links, jobs/idempotency
5. `V6`: reports, report versions, selected metric links, bootstrap marker cleanup

마이그레이션은 먼저 로컬 빈 PostgreSQL에서 적용하고, 각 버전의 rollback 대신 전진 수정 migration으로 이력을 보존한다. 실제 schema 작업은 ERD와 API 변경 검토 후 별도 구현 업무에서 시작한다.

## 검토 및 결정이 필요한 항목

| 항목 | 추천안 | 상태 |
|---|---|---|
| PostgreSQL 주요 엔티티와 FK 계보 | 본 ERD의 책임 분리 | **보완 필요** — 사용자 리뷰 후 승인 |
| analysis와 snapshot 분리 | 분석 요청은 유지하고 계산 시 immutable snapshot을 만들며 metric/draft/report는 snapshot 참조 | **보완 필요** — API 계약 동기화 필요 |
| 값·상태 컬럼 | 금액/지표 값은 numeric nullable, 상태는 문자열과 제한된 check constraint | **보완 필요** |
| 삭제 정책 | 사용자 FK cascade 금지, 계정 비활성화 우선 | 접근 차단 **확정** / 사용자 산출물 삭제·보존 **미정** |
| DART 전체 응답 저장 | 저장하지 않고 원행 및 응답 해시 유지 | 제공 조건 확인 전 **미정** |
| account mapping 승인 workflow | 버전 행을 immutable로 보존하고 적용 시 승인 metadata 필요 | **보완 필요** |
| 사람 검토 데이터 | 현재 MVP schema 밖에 두고 별도 결정 후 추가 | **미정** |

## 결과

- 계산 결과와 보고서에서 원 공시까지 이어지는 관계를 DB FK로 설계할 수 있다.
- 자료 미수집 상태의 analysis와 실제 계산 가능한 snapshot을 구분한다.
- 미결정 보존·원문 저장 정책을 DB의 cascade 또는 payload 저장으로 선반영하지 않는다.
- 본 문서는 ERD 제안이며 Flyway 도메인 스키마 구현 완료를 의미하지 않는다.

## 참고

- [ADR 0009: MVP 내부 API와 백엔드 구조](0009-modular-monolith-api-architecture.md)
- [API 공통 계약](api/README.md), [기업·데이터 수집 API](api/01-company-data-api.md), [재무 분석 API](api/02-financial-analysis-api.md), [분석 조회 API](api/06-analysis-query-review-api.md), [인증 API](api/07-authentication-api.md)
