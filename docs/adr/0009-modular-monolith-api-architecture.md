# ADR 0009: MVP 내부 API와 백엔드 구조

- 상태: 승인 — Spring Boot 기반 골격 구현 시작
- 작성일: 2026-12-14
- 토의: Codex와 Cursor가 저장소의 기능 명세·API 초안·ADR 0001/0003/0005/0006/0007을 대조해 설계
- 적용 범위: MVP 내부 API 서버, 모듈 경계, 실행 방식, 저장 책임 및 구현 순서
- 제외: 프론트엔드 기술/화면 구조, 실제 배포 토폴로지, Open DART 이용조건 최종 법률 검토

## 맥락

저장소에는 외부 Open DART API 실증, 재무지표 방법론 및 사용자 흐름 문서가 있지만 실행 가능한 내부 서비스 API는 없다. 내부 API를 먼저 구현하면 요청·응답·상태·저장 책임이 기능별로 달라져 변경 비용이 커질 수 있다. 반대로 초기부터 별도 Agent 서비스, 외부 큐, 다중 언어 런타임을 도입하면 1인 MVP의 배포·관측 복잡도가 커진다.

이 결정은 재무 정책을 다시 정하지 않는다. 지표와 산식은 [ADR 0003](0003-corporate-analysis-metric-set.md), 회계범위는 [ADR 0005](0005-sample-companies-and-statement-scope.md), 정정 제출 선택은 [ADR 0006](0006-annual-report-correction-selection.md), 차입금·이자 입력범위는 [ADR 0007](0007-borrowing-and-interest-input-scope.md), AI 계산 책임은 [ADR 0001](0001-analysis-evidence-and-calculation-boundary.md)을 따른다.

## 결정

### 실행 구조

- Java 21, Spring Boot 4.2.0, Gradle, PostgreSQL을 사용하는 **모듈형 모놀리스**로 시작한다. 이 버전은 2026-12-17 기준 최신 안정 릴리스이며 Spring Boot 4.2 공식 시스템 요구사항은 Java 17 이상이다. [시스템 요구사항](https://docs.spring.io/spring-boot/system-requirements.html)
- HTTP API, 도메인 서비스, DB, Open DART 어댑터, 결정론 계산 엔진을 한 앱 저장소/배포 단위에서 운영한다.
- Agent 분석과 HWPX 보고서는 작업 행을 먼저 저장한 뒤 `202 Accepted`와 `job_id`를 반환한다. MVP에서는 DB 기반 작업 테이블과 앱 내 단일 작업 루프로 처리하고 외부 메시지 브로커는 두지 않는다.
- 작업은 `queued → running → succeeded | failed` 상태를 갖는다. worker lease/heartbeat로 프로세스 재시작 뒤 만료된 `running` 작업을 복구할 수 있게 한다. 실행 함수는 작업 ID 기준 중복 실행에 안전해야 한다.
- 외부 DART 수집은 저용량 MVP에서 동기 응답으로 시작한다. 요청 시간 제한, 페이지/연도별 부분 성공, 수집 이력을 응답에 명시한다. 실측에서 요청 시간이 사용자 흐름에 부적합해지면 동일 계약을 비동기 job으로 대체한다.
- 별도 worker, 라이브러리 패키지, 서비스 분리는 처리시간·배포 격리·자원 경쟁의 측정 근거가 생긴 뒤 ADR로 결정한다.

### 저장소 구조 기준안

```text
apps/
  api/
    build.gradle
    gradlew                     # Gradle Wrapper
    Dockerfile
    src/main/java/kr/corplens/api/
      CorpLensApiApplication.java
      common/
        error/                   # 공통 오류 형식과 예외 매핑
        security/                # 비밀번호 검증, session cookie, CSRF
        web/                     # 요청 ID, pagination 등 HTTP 공통 기능
      config/                    # 설정 및 환경 profile
      persistence/               # DB 설정 및 공통 persistence 구성
      modules/
        auth/                    # controller, dto, service, repository, entity
        company/
        finance/
        evidence/
        analysis/
        agent/
        report/
        jobs/
        system/                  # API 정보 및 운영 health
      adapters/
        opendart/                # client, provider DTO, parser, error map
        report_hwpx/             # 선택한 HWPX 도구 연결 어댑터
      engines/
        mapping/                 # 승인 매핑 파일과 버전
        metrics/                 # 부작용 없는 산식 함수
        evidenceverify/          # 출처 참조 존재/도달 검증
        draftverify/             # 계산값 일치 및 인용 검증
    src/main/resources/
      application.yml
      db/migration/              # Flyway migrations
    src/test/java/               # 후속 기능별 단위/통합/계약 검증
docs/
  adr/
  api/
```

기능 모듈은 필요에 따라 `controller`, `dto`, `service`, `repository`, `entity`로 나눈다. 모듈이 작으면 억지로 빈 클래스를 만들지 않고 실제 책임이 생길 때 분리한다. `engines`에는 HTTP·DB 의존을 넣지 않는다. 저장 계층은 분석/Agent/보고서/인증별 자원 소유 모듈에 둔다. 도메인 계층 간 의존은 Spring component scan에 기대어 임의 순환하지 않도록 service interface를 통해 한 방향으로 유지한다.

### 의존성 규칙

| 방향 | 허용 책임 | 금지 |
|---|---|---|
| `modules.company` → `adapters.opendart` | 공급자 응답을 내부 원자료와 ingest 상태로 변환 | 외부 DTO를 API 응답으로 직접 노출 |
| `modules.finance` → company service, `engines.metrics/mapping` | 원자료 참조를 정규화하고 승인 산식 실행 | 호출자가 보낸 임의 숫자 계산, Agent 호출 |
| `modules.evidence` → company disclosure service, `engines.evidenceverify` | 공시 검색 및 출처/위치 검증 | 공시 목록 수집을 중복 수행 |
| `modules.analysis` → company/finance/evidence service | 화면 맥락과 결과 조합 | 자체 산식·새 재무 판단 |
| `modules.agent` → analysis/finance/evidence service | 근거 기반 초안, 검증 실행 | 재무값 생성·변경, 검증 전 주장 승인 |
| `modules.report` → agent 검증 결과, HWPX adapter | 명시된 지표 집합으로 보고서 생성 | 미검증 자유 텍스트를 원본처럼 신뢰 |
| HTTP router → module service → repository | 입력 검증과 애플리케이션 조정 | router에 산식·DB 질의 로직 직접 작성 |

모듈 간 통신은 Java service interface를 사용한다. 모듈 A가 모듈 B의 repository/entity를 직접 수정하지 않는다. 트랜잭션 소유권은 쓰기를 수행하는 모듈의 service에 있다.

## API 공통 계약

- Base path: `/api/v1`. JSON은 UTF-8, 시간은 UTC ISO-8601, 날짜는 `YYYY-MM-DD`.
- 사용자/분석/작업/초안/보고서 ID는 UUID. Open DART 원 식별자(`corp_code`, `rcept_no`)는 문자열 그대로 보존한다.
- 성공 조회/동기 처리: `200`; 신규 리소스: `201`; 작업 접수: `202`; 본문 없는 로그아웃: `204`.
- 오류 형식과 `metric_status`, `job_status`, `ingest_status`는 [API 공통 계약](api/README.md)을 따른다. HTTP 상태는 전송/요청 성공 여부, 도메인 상태는 계산·자료의 이용 가능 여부다.
- 공개 API: signup, login, email-verification request/complete, password-reset request/complete. 나머지 사용자별 리소스는 인증 세션과 소유권 검사를 요구한다. 서버 내부 공용 DART 원자료를 사용자 소유 분석 자원과 분리한다.
- 목록은 `limit` 기본 20, 허용 범위 1–100, `offset` 기본 0을 사용한다. 반환 객체에는 `items`, `limit`, `offset`, `total`을 둔다. 대규모 공시 목록에서 성능 문제가 측정되면 cursor 방식으로 변경한다.
- 외부 수집, 분석 생성, 초안·보고서 작업은 `Idempotency-Key`가 필수다. 사용자·경로·키·body hash를 24시간 저장하며 동일 body 재전송은 기존 응답을 반환하고, 같은 키에 다른 body는 `409 IDEMPOTENCY_KEY_REUSED`다.
- API 오류 본문은 Spring `ProblemDetail` 기반 RFC 9457 형식을 사용하고 `code`, `requestId` 확장 필드를 포함한다. 요청 ID는 `X-Request-Id`로 전달하며 허용 형식 밖의 요청 ID는 서버가 새 UUID로 대체한다.
- Springdoc OpenAPI 3을 사용해 `/v3/api-docs` JSON과 `/swagger-ui.html`을 제공한다. Swagger에는 현재 구현된 컨트롤러만 노출하고, 각 동작에 한국어 설명·요청/응답 예시·성공 및 주요 오류 응답을 어노테이션으로 기록한다. 미구현 API의 계약·예시는 파트별 Markdown 명세에 유지하며, 구현되기 전에는 Swagger의 실행 가능한 API처럼 표시하지 않는다. 사용 안내는 [Swagger UI 사용 안내](../swagger-api-guide.md)를 따른다.

## 인증 기본안

- 이메일+비밀번호 계정, 서버 발급 UUID 사용자 ID.
- 서버 생성 고엔트로피 opaque session token을 브라우저 `HttpOnly; Secure; SameSite=Lax` cookie로 전달하고 DB에는 토큰 해시만 저장한다.
- 마지막 인증된 API 활동 이후 10분 유휴 만료, refresh token 없음. 서버가 만료를 판정하고 `last_seen_at`을 갱신한다.
- 성공한 인증 요청은 session cookie 만료시간도 sliding idle timeout과 맞춰 갱신한다.
- 가입은 계정만 만들고 세션은 생성하지 않는다. 로그인 후 화면이 세션을 받는다.
- 로그아웃은 현재 세션을 폐기한다. 비밀번호 재설정 완료·탈퇴는 전체 세션을 폐기한다. 탈퇴는 계정 상태를 disabled로 만들어 로그인 및 접근을 막는다.
- 비밀번호 재설정은 메일 발송/이메일 소유 확인이 설정되지 않은 환경에서 비활성 처리한다. 계정 존재 여부를 응답으로 노출하지 않는다.
- 쿠키 인증의 상태 변경 요청은 double-submit CSRF 보호를 요구한다. `GET /api/v1/auth/csrf`에서 JS-readable host-only CSRF cookie와 JSON token을 발급하고, 상태 변경 요청에서 `X-CSRF-Token` 값이 cookie 값과 일치하는지 확인한다. 로그인 성공 시 CSRF 값을 회전한다. 로그인·가입·로그아웃·reset 요청은 Origin allowlist와 rate limit도 적용한다.
- 비밀번호 해시는 Argon2id를 기본 구현안으로 둔다. 알고리즘/비용 값은 운영 환경에서 검토하고 설정으로 관리하며 비밀번호·토큰은 로그에 남기지 않는다.

## 주요 데이터 소유권

| 테이블/자원 | 소유 모듈 | 최소 데이터 |
|---|---|---|
| `users`, `sessions`, `email_verification_tokens`, `password_reset_tokens` | auth | 사용자 UUID, 정규화 이메일, email_verified_at, password hash, 활성 상태, token hash, 만료/폐기 시각 |
| `companies` | company | `corp_code`, 법인명, 종목코드, 색인 기준일; 기업개황 PII 제외 |
| `ingest_runs`, `disclosures`, `financial_raw_rows` | company | 요청조건·제공처 상태·수집시각·응답 해시·원 계정 및 원 금액 문자열 |
| `report_selections` | company | 기업·연도·보고서·CFS/OFS별 선택 `rcept_no` 및 정정 추적 |
| `mapping_versions`, `normalized_inputs`, `metric_results` | finance | 매핑 버전, 변환 기록, 산식 버전, 값/단위/범위/상태/입력·출처 계보 |
| `analyses` | analysis | 요청 사용자와 기업·연도·범위·선택 접수번호·생성 버전 |
| `evidence_locations` | evidence | 접수번호·출처 위치 참조·위치 검증 상태; 원문 파일 저장은 별도 결정 |
| `drafts`, `draft_claims` | agent | 모델/프롬프트 버전, 주장·근거 참조, 검증 상태·사유 |
| `reports` | report | 분석/초안 참조, 명시적 지표 집합 R, HWPX 저장 참조와 상태 |
| `jobs` | jobs | `owner_user_id`, 작업 유형/상태/lease/재시도 횟수/결과 참조/안전한 오류 코드. 사용자 요청 분석/보고서와 동일 소유자를 저장하고 모든 job 조회에서 강제 |
| `idempotency_records` | common | user/route/key unique scope, request body hash, response status/body or resource ref, created_at, expires_at |

모든 사용자별 분석/초안/보고서 조회에서 `owner_user_id` 조건을 서버에서 강제한다. 공용 기업·공시 원자료의 조회가 사용자 소유 분석 데이터 권한 검사를 우회하게 만들지 않는다.

위 표는 논리적 데이터 소유권 기준이다. PostgreSQL 테이블·FK와 분석 컨테이너/snapshot 분리는 검토 중인 [ADR 0011 ERD 제안](0011-database-erd-and-persistence-boundaries.md)에 두며, 별도 승인이 완료되기 전에는 기존 API의 `analysis_id` 계약을 변경된 것으로 간주하지 않는다.

## 트랜잭션·외부 연결

- 외부 DART 요청 중 DB 트랜잭션을 열린 채 유지하지 않는다. 요청 전 `ingest_run=running` 생성, 각 성공 페이지/세트 저장, 마지막에 `succeeded|partial|failed`와 counts 갱신.
- 같은 원본 식별자의 재수집은 unique key 기반 upsert/무변경 처리하며 기존 ingest 이력을 삭제하지 않는다. 응답 hash는 정규화된 raw response 바이트에서 SHA-256으로 계산한다. 키 등 비밀값은 hash 입력/저장하지 않는다.
- 연결 중단/부분 실패가 있어도 성공한 연도·범위 자료는 보존하되, 완전 수집이 확인되지 않은 키에 계산 완료 상태를 반환하지 않는다.
- DB migration은 Flyway versioned migration으로만 변경한다. 수동 운영 스키마 수정은 하지 않는다.
- 비밀 설정은 환경변수와 로컬 개발 시 Docker Compose가 읽는 `.env`에서만 공급한다. Spring Boot 직접 실행은 OS 환경변수 또는 별도로 지정한 비커밋 설정 파일을 사용한다. 예: `DATABASE_URL`, `OPENDART_API_KEY`, `SESSION_COOKIE_SECURE`, `SESSION_IDLE_TIMEOUT_SECONDS`. `.env`는 커밋하지 않는다.

## API 파트·동기/비동기

세부 입출력은 [API 파트별 명세](api/README.md)를 따른다.

| 파트 | 책임 | 처리 |
|---|---|---|
| 01 company | 기업 색인/검색, 공시·재무 수집/조회 | 조회 및 ingest 동기 |
| 02 finance | 정규화와 공식 산식 계산/계보 | 동기 |
| 03 evidence | 수집된 공시 검색 및 출처 확인 | 동기, 원문 위치 미지원은 명시 |
| 06 analysis | 기업/기간/범위와 결과를 합성 조회 | 동기 |
| 04 agent | 근거 연결 분석 초안 및 수치/인용 검증 | 생성 202 job, 조회/검증 동기 |
| 05 report | 검증 통과 결과를 HWPX로 생성·다운로드 | 생성 202 job, 조회/다운로드 동기 |
| 07 auth | 가입·로그인·세션·재설정·비활성화 | 동기 |

## 구현 순서

1. Gradle Wrapper 기반 Spring Boot 앱, profile/env 설정, actuator health, 공통 오류/요청 ID, PostgreSQL/Flyway
2. auth 가입·로그인·로그아웃·me, 유휴 세션·CSRF·owner dependency
3. Open DART client/parser fixture, company index/read, 동기 ingest와 이력
4. mapping version 및 metric pure functions, finance API와 baseline 회귀
5. analysis 합성 조회와 status/lineage 계약
6. disclosure/evidence 조회 및 출처 검증
7. durable DB job runner, agent 초안/코드 검증 (외부 모델 adapter는 stub 가능한 경계)
8. HWPX report job/다운로드, 실패 상태와 artifact 권한
9. 수동 검토 기록 및 보존기간 작업은 제품 결정 후 추가

각 단계는 해당 API 계약 테스트와 migration을 포함한다. 전체 구현 완료를 기다리지 않고 각 수직 흐름을 fixture 기반으로 검증한다.

## 검증 전략

- 산식 단위 테스트: `docs/financial-metric-baseline.csv`의 입력/기대값, `BigDecimal` 정밀도, 분모 0/누락/음수 및 비교주의 사례.
- Open DART adapter: 실제 실증에서 비밀값 제거 후 제공되는 fixture를 사용하고 CI에서 실 외부 호출 금지.
- API 계약: Spring MVC 테스트 클라이언트로 200/201/202/204 및 401/403/404/409/422/502/503 스키마, cookie/CSRF, 사용자 소유권, 페이지네이션 확인.
- 도메인 상태: HTTP 200 안에서 `MAPPING_PENDING`, `INPUT_MISSING`, `INCALCULABLE`, CFS 부재 등 확인.
- 부분 ingest: 일부 기간/범위 실패 시 성공 원자료는 남고 계산 결과가 완전 데이터만 사용함을 확인.
- Job: 202 접수, 상태 polling, 재시작 후 lease 회복, 중복 `Idempotency-Key`, 실패 error sanitization 확인.
- 수직 통합: fixture → ingest → normalize/calculate → analysis → stub draft → verify → stub HWPX report/download.

기술 호환성 참고: [Spring Boot 4.2 시스템 요구사항](https://docs.spring.io/spring-boot/system-requirements.html), [Springdoc OpenAPI의 Spring Boot 4 지원 및 Gradle 설정](https://github.com/springdoc/springdoc-openapi#-getting-started).

## 미결정 및 구현 시 확정할 세부값

| 항목 | 현재 기본안 | 상태 |
|---|---|---|
| 탈퇴 후 사용자 생성 분석·초안·보고서의 삭제/유예/비식별 | 계정 접근 즉시 차단, 데이터 삭제는 수행하지 않으며 후속 정책 수립 | **미정** |
| 가입·로그인에서 중복 이메일 존재를 드러내는 상세 문구 | 외부 계정 존재를 과도하게 노출하지 않으며 가입 중복은 일반 안내; 정확한 409 정책은 보안 검토 | **보완 필요** |
| DART 전체 원 응답 blob 보존 | 행 단위 출처·원문 문자열·hash 보존, 전체 blob은 미저장 | **미정** (제공조건 확인 후) |
| 비밀번호 재설정 메일 | adapter/기능은 메일 소유확인 경로가 준비될 때 활성화 | **미정** (메일 제공 시점) |
| 세션 cookie secure 플래그 | 배포환경은 Secure, 로컬 HTTP는 개발설정에서만 비활성화 | **확정 제안** |
| 데이터·파일·Job 보존 기간 및 자동 청소 | 무기한 보존으로 가정하지 않고 TTL 삭제 기능도 보존정책 결정 후 구현 | **미정** |
| 원문 문서의 페이지/문단 위치 파서 | MVP는 DART 링크와 위치 `UNRESOLVED`를 허용 | **미정** |
| 구현 언어/프레임워크 | Java 21, Spring Boot 4.2.0, Gradle modular monolith | **확정 및 골격 구현 중** |
| 비동기 Queue/worker 분리 | DB job 테이블의 앱 내 runner부터 시작 | **구현 기준 제안** |

## 결과

- 요청·응답과 상태 계약을 각 기능 파트 문서에 먼저 정의해 구현 범위를 검토할 수 있다.
- 단일 애플리케이션 안에서 모듈 간 책임을 유지하며, 측정 근거 없이 서비스 분리를 앞당기지 않는다.
- 도메인 검증 상태, HTTP status, 비동기 job 상태는 서로 다른 의미로 제공한다.
- Spring Boot 백엔드 골격은 `COR-19`에서 구현을 시작한다. 실제 서비스 기능과 미정 제품 정책은 관련 API 명세 및 후속 ADR에 따라 단계적으로 추가한다.
