# CorpLens API 명세 초안

- 상태: 초안
- 기준일: 2026-12-11
- 목적: 기능 파트별 API 경계와 입출력 계약을 논의하고, 확정 전 정책과 구현 결정을 분리한다.
- 문서 성격: 구현 전 논리 API 초안이다. 승인된 ADR이나 구현 가능한 OpenAPI 계약으로 간주하지 않는다.
- 구현 구조 기준: [ADR 0009: MVP 내부 API와 백엔드 구조](../0009-modular-monolith-api-architecture.md)
- v1 경로·메서드·요청/응답 기준안: 본 문서의 공통 계약 및 각 파트 문서. 실행 코드와 기계 생성 OpenAPI는 아직 없음.

## 상태 태그

| 태그 | 의미 |
|---|---|
| **확정** | 기존 승인 문서나 명시된 MVP 요구사항으로 합의된 원칙 |
| **보완 필요** | 방향은 있으나 상세 규칙·필드·검증이 추가되어야 함 |
| **미정** | 프로젝트 결정이 없어 구현 계약으로 고정할 수 없음 |

상태는 적용 대상을 분리해서 읽는다. 도메인 정책·데이터 검증이 확정됐어도 내부 API의 경로·스키마·구현이 자동 확정되는 것은 아니다. 반대로 HTTP 경로가 미정이어도 이미 검증·승인된 산식이나 데이터 원칙을 미정으로 낮추지 않는다.

| 상태 대상 | 의미 |
|---|---|
| 도메인/검증 상태 | 기업 분석 원칙, 산식, 데이터 출처 및 표본 검증의 채택 여부 |
| API 계약 상태 | 내부 요청·응답, 경로·메서드, 오류 및 상태 표현의 결정 여부 |
| 구현 상태 | 실제 내부 서비스 코드의 구현·실행 여부 |

각 상태 행은 반드시 위 대상 중 무엇을 가리키는지 함께 적는다. **확정**은 승인된 ADR이나 실제 검증 결과가 있는 도메인 원칙에 사용한다. 미확정인 라우트 때문에 도메인 검증까지 미정으로 표시하지 않는다.

## 지금까지 실제로 확인·확정된 내용

“API를 테스트했다”는 기존 설명은 Open DART **외부 API를 실호출하고 반환 데이터와 공시 원문을 대조했다**는 뜻이다. CorpLens 내부 API 엔드포인트를 호출해 검증했다는 뜻은 아니다. 내부 서버/API 구현이 저장소에 없으므로 내부 API의 통합 테스트 결과도 아직 없다.

| 도메인/검증 항목 | 확인 결과 | 상태 | 근거 |
|---|---|---|---|
| 외부 데이터 제공처 | Open DART 고유번호 파일, 기업개황, 공시검색, 전체 재무제표 호출 및 표본 응답 확인 | **확정** (MVP 수집 출처 채택) | [데이터 출처/API 실증](../data-source-validation.md), [표본 대조 기록](../dart-sample-validation.md) |
| 실증 표본 | 삼성전자·현대자동차·대성하이텍에서 2023~2025 연간 CFS 자료와 주요 원계정을 원 공시와 대조 | **확정** (실증 표본·검증 범위) | [표본 대조 기록](../dart-sample-validation.md) |
| 핵심 재무지표 | 매출액증가율, 총자산증가율, 매출액영업이익률, 유동비율, 부채비율의 입력과 3개년 계산을 대조 | **확정** (5개 지표의 실증 범위) | [표본 대조 기록](../dart-sample-validation.md) |
| 제품 지표 집합·산식 | MVP 핵심 7개 지표와 산식 채택. 종합 점수·등급·부도확률은 제외 | **확정** (제품 방법론) | [ADR 0003](../0003-corporate-analysis-metric-set.md), [재무지표 산식](../../financial-metrics.md) |
| 재무 범위 | 기업집단 분석은 CFS 기본, OFS는 분리 표시, CFS/OFS 혼합·자동 대체 금지 | **확정** | [ADR 0005](../0005-sample-companies-and-statement-scope.md) |
| 연간 정정본 선택 | 제출 이력·철회·정정 범위를 확인해 재무 API 접수번호에 맞추고 비교값 차이를 보존 | **확정** (정책); 자동화는 미구현 | [ADR 0006](../0006-annual-report-correction-selection.md) |
| 차입금의존도·이자보상비율 | 지표와 산식은 채택됐으나 이자부 차입금 구성/이자비용 원계정 매핑 실증은 미완료 | **보완 필요** (계정 매핑) | [표본 대조 기록](../dart-sample-validation.md) |

따라서 지표 자체와 검증된 수식까지 “미정”인 것은 아니다. 남은 검증 범위는 특히 위 두 지표의 입력 매핑, 나머지 예외·경계조건, 자동 수집·정정 처리 구현이다. 외부 API 실증은 내부 서비스 API가 정상 동작한다는 증거로 확장하지 않는다.

## API 문서 상태와 구현 상태 구분

이 저장소의 파트별 API 문서는 논리 계약 초안이다. 기능 명세의 흐름과 API를 연결해 예상 결과를 정의하더라도, 실제 엔드포인트가 구현됐다는 뜻은 아니다.

| 구분 | 현재 표기 | 의미 |
|---|---|---|
| 문서/계약 상태 | **확정**, **보완 필요**, **미정** | 원칙 및 요청·응답 계약의 결정 성숙도 |
| 구현 상태 | **미구현 (초안)** | 저장소에서 실행 가능한 서비스 라우트와 구현을 확인하지 못함 |
| 외부 제공처 상태 | 해당 파트 표에 별도 표기 | 외부 명세 대조, 표본 검증, 운영 연동 여부. 내부 API 구현과 별개 |

`구현 완료`는 라우트와 실제 동작 코드가 저장소에 추가된 뒤에만 사용한다. 이 문서 갱신 시점에는 제품 API 구현이 확인되지 않아 아래 기능/API 연결표의 구현 상태는 모두 **미구현 (초안)**이다.

기존 파트별 표에서 행 상태가 한 열에만 있을 경우, 그 상태는 **API 계약 상태**를 뜻한다. 표본으로 검증된 도메인 결정은 위 표와 해당 ADR을 기준으로 판단한다. API 계약 상태가 `보완 필요`라고 해서 제품 산식이나 검증된 데이터가 미확정이라는 의미는 아니다.

## 기능 명세 ↔ API 연결

기능 이름은 [기능 명세 초안](../../functional-spec-draft.md)을 따른다. 아래는 구현을 시작할 수 있도록 정한 v1 계약 기준안이며, 실제 동작 테스트 전까지 구현 완료를 뜻하지 않는다. 공통 HTTP status/error body와 인증 전송 방식은 이 문서의 공통 계약을 따른다.

| 기능/사용자 결과 | API 파트와 API | 예상 정상 결과 | 주요 도메인 결과/예외 | 문서 상태 | 구현 상태 |
|---|---|---|---|---|---|
| 기업 검색·선택 | 01 기업 후보 식별 | 검색 후보와 `corp_code`, 법인명, 종목코드, 기준일을 반환하고 선택 기업을 분석 맥락으로 사용 | 무결과·동명이인·폐업/비상장 후보는 구분 필요; 검색 범위와 페이징 **미정** | **보완 필요** | **미구현 (초안)** |
| 기업·연도·CFS/OFS 분석 화면 열기 | 06 분석 조회 + 01 수집 + 02 계산 결과 조회 | 기업·사업연도·회계 범위가 고정된 응답에 지표 카드, 원자료 기준, 결과 참조를 함께 반환 | CFS 부재는 CFS 조회 불가로 표시; OFS 자동 대체 금지; 데이터 미수집과 분석 불가를 구분 | **보완 필요** | **미구현 (초안)** |
| 핵심 7개 지표 카드 로드 | 02 지표 계산/계산 결과 조회, 06 분석 조회 | 지표별 값·단위·기간·범위·계산 상태·사유를 반환 | 누락·미매핑·계산불가는 값 없이 상태/사유; 미검증 지표를 완료 값처럼 표시하지 않음 | **보완 필요** | **미구현 (초안)** |
| 지표 상세 열기 | 02 계산 결과 조회 + 03 공시 원문/근거 위치 조회 | 정의·산식 버전·입력 원계정·변환·접수번호·원문 링크/위치까지 계보 표시 | 상세 근거 위치 미지원이면 원문 링크와 위치 미확정 상태를 반환; 추정 인용 금지 | **보완 필요** | **미구현 (초안)** |
| 그룹 프리셋/비교 지표 선택 `S` | 06 분석 조회 + 02 계산 결과 조회 | 요청한 지표 ID 집합의 연도별 결과를 같은 기업·범위 기준으로 반환; 선택 집합만 교체 | 미지원 지표는 허용 목록/상태로 식별; 다른 기업·기간·범위 자료 혼합 금지 | **보완 필요** | **미구현 (초안)** |
| 상세 포커스 `F`, 보고서 집합 `R` 조작 | `F`/`S`/`R`은 클라이언트 임시 상태; `R`은 05 보고서 생성 body로 전송 | `F`, `S`, `R`은 독립적으로 유지; 서버는 `default_report_metric_ids` 제공 | 새로고침/다중 기기 저장은 미지원; `S` 변경만으로 `R` 변경 금지 | **v1 기준안** | **미구현** |
| 분석 초안 생성·검증 | 03 근거 검증 → 04 분석 초안 생성/검증 | 검증된 계산값과 근거 참조를 연결한 주장 및 미확인 항목·사유 반환 | 수치 불일치/근거 검증 실패는 해당 주장 미확인; LLM이 값을 보충하지 않음 | **보완 필요** | **미구현 (초안)** |
| 보고서 미리보기/생성/열람/다운로드 | 05 보고서 생성·조회, 04 검증 결과 참조 | `R`에 해당하는 지표와 분석 초안을 HWPX로 생성, 상태·경고·버전 및 다운로드 참조 반환 | 미완료 지표는 선택 시 상태/사유를 표기; 부분 실패·웹 렌더 상태·비동기 진행 모델 미정 | **보완 필요** | **미구현 (초안)** |
| 회원가입·로그인·로그아웃·현재 사용자 확인 | 07 인증 | 가입 UUID, 로그인 cookie session, 현재 세션 로그아웃, `/me` 최소 프로필 | 일반 인증 오류, idle 10분 만료, CSRF 및 계정 충돌 규칙 | **v1 기준안** | **미구현** |
| 비밀번호 재설정·변경·계정 탈퇴 | 07 인증 | 재설정 generic 접수, 변경 시 다른 세션 폐기, 탈퇴 시 계정 disabled 및 모든 세션 폐기 | 메일/이메일 소유확인 전 reset 비활성; 사용자 생성 데이터의 보존·삭제는 미정 | **v1 기준안/부분 활성화** | **미구현** |

위 연결은 기능 흐름과 v1 API 기준안을 매핑한다. 세부 경로·요청/응답은 각 파트 문서, 공통 상태는 이 문서와 ADR 0009를 따른다.

## 공통 상태·오류 계약

이전 초안의 후보 status 표를 정리해 [MVP 내부 API 공통 계약](#mvp-내부-api-공통-계약-v1-기준안)에 요청별 매핑, 공통 오류 본문 및 도메인 상태 enum을 모았다. 계산 상태와 HTTP status는 별개로 표현한다.

## MVP 내부 API 공통 계약 (v1 기준안)

아래는 [ADR 0009](../0009-modular-monolith-api-architecture.md)의 구현 기준을 파트별 HTTP 계약으로 펼친 것이다. 경로·메서드·응답 의미는 구현 기준안으로 구체화했으나, 아직 코드와 OpenAPI 생성물은 없다.

### 공통 표현

| 항목 | 계약 |
|---|---|
| Base path | `/api/v1` |
| Content type | `application/json; charset=utf-8`; 파일 다운로드는 해당 MIME type |
| 시간/날짜 | UTC ISO-8601 datetime, 날짜 `YYYY-MM-DD` |
| 내부 리소스 ID | UUID 문자열; Open DART `corp_code`, `rcept_no`는 제공처 문자열 그대로 |
| 목록 | `limit` 기본 20, 1–100; `offset` 기본 0; 응답 `{items, limit, offset, total}` |
| 요청 중복 방지 | 외부 수집·분석 생성·초안/보고서 job 요청은 `Idempotency-Key` 필수. 사용자+경로+key를 24시간 보관; 같은 body는 이전 응답 replay, 다른 body는 `409 IDEMPOTENCY_KEY_REUSED` |
| 인증 | HttpOnly session cookie와 서버 측 세션. `GET /auth/csrf`, signup/login/email-verification request+complete/password-reset request+complete만 비인증; logout/me/password change/delete 및 다른 사용자 자원은 세션 인증 필요 |
| 사용자 자원 | 분석·초안·보고서는 `owner_user_id`로 강제 분리. 기업/공시 원자료는 공용 제공 데이터이며 사용자 소유 자료와 구분 |

도메인별 오류 code에는 `INVALID_CREDENTIALS`, `SIGNUP_CONFLICT`, `INVALID_VERIFICATION_TOKEN`, `INVALID_RESET_TOKEN`, `FEATURE_UNAVAILABLE`, `SOURCE_DATA_NOT_FOUND`, `DRAFT_NOT_VERIFIED`, `REPORT_NOT_READY`를 사용한다. `details[].code`는 기계 판독용이며 stack trace·API key·session/reset token·다른 계정 존재 정보를 포함하지 않는다.

### 공통 오류 응답

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "요청을 처리할 수 없습니다.",
    "details": [
      {"field": "fs_scope", "code": "INVALID_ENUM", "message": "허용된 값이 아닙니다."}
    ],
    "request_id": "f47ac10b-58cc-4372-a567-0e02b2c3d479",
    "retryable": false
  }
}
```

| HTTP | 표준 오류 코드 | 발생 상황 | 재시도 |
|---:|---|---|---|
| 400 | `BAD_REQUEST` | 구문은 읽혔지만 일반 요청 의미 오류 | false |
| 401 | `AUTH_REQUIRED` | 세션 없음·만료·폐기 | 로그인 후 재요청 |
| 403 | `FORBIDDEN` / `CSRF_FAILED` | 권한 없음 또는 CSRF 실패 | false |
| 404 | `NOT_FOUND` | 리소스 없음 또는 사용자 소유 아님 | false |
| 409 | `CONFLICT` / `IDEMPOTENCY_KEY_REUSED` | 유일성/상태 충돌 또는 같은 키 다른 요청 | false |
| 422 | `VALIDATION_ERROR` | 필드 형식·범위·조합 검증 실패 | 입력 수정 |
| 429 | `RATE_LIMITED` | 인증/비용 보호 제한 | `Retry-After` 이후 |
| 503 | `FEATURE_UNAVAILABLE` | 환경 설정/필수 메일 통합이 준비되지 않은 비밀번호 재설정 기능 | 나중에 재시도 |
| 502 | `PROVIDER_BAD_RESPONSE` | Open DART/외부 도구가 유효하지 않은 응답 반환 | 보통 false; 원인 해결 뒤 재시도 |
| 503 | `PROVIDER_UNAVAILABLE` | 외부 제공처/의존 서비스 일시 불가 | true, `Retry-After` 제공 가능 |
| 504 | `PROVIDER_TIMEOUT` | 외부 요청 timeout | true |
| 500 | `INTERNAL_ERROR` | 예상하지 못한 서버 오류 | 안전한 메시지와 요청 ID만 반환 |

HTTP 200은 요청 처리가 정상 종료됐음을 뜻한다. 값이 없거나 계산을 완료할 수 없는 결과는 `metric.status` 등 도메인 상태로 표현하며 오류 응답으로 바꾸지 않는다.

### 상태 enum

| 영역 | 값 | 의미 |
|---|---|---|
| 계산 `metric.status` | `COMPUTED` | 산식 입력·범위 검증과 계산 완료 |
|  | `INCALCULABLE` | 정의상 계산 불가(예: 0 분모) |
|  | `INPUT_MISSING` | 필수 원계정/기간 자료 없음 |
|  | `MAPPING_PENDING` | 원계정이 승인 매핑으로 연결되지 않음 |
|  | `COMPARE_CAUTION` | 값은 계산했으나 비교 해석을 제한해야 함 |
|  | `INTERPRET_CAUTION` | 값은 계산했으나 통상 해석에 주의 필요 |
|  | `NOT_IMPLEMENTED` | 제품 지표로 채택됐지만 해당 API 구현 범위 밖 |
| 수집 `ingest.status` | `SUCCEEDED`, `PARTIAL`, `FAILED` | 전체 요청 단위 성공/부분 성공/실패. 연도/회계범위별 `succeeded[]`, `failed[]`로 원인 분리 |
| 작업 `job.status` | `QUEUED`, `RUNNING`, `SUCCEEDED`, `FAILED` | 지속성 있는 background job 진행 상태 |
| 보고서 `report.status` | `QUEUED`, `RUNNING`, `SUCCEEDED`, `FAILED` | 연결된 Job 상태의 읽기 전용 projection; Job이 원본 상태이며 `SUCCEEDED`이고 파일이 존재할 때만 download 허용 |
| 출처 `location_status` | `RESOLVED`, `UNRESOLVED`, `UNAVAILABLE` | 문서 내부 위치 확인·미확정·접근 불가 |
| 출처 `source_status` | `AVAILABLE`, `UNAVAILABLE` | 원문 링크 도달 가능 여부. 위치 파싱 상태와 독립 |
| 분석 `availability.financial_data` | `NOT_INGESTED`, `AVAILABLE`, `PARTIAL`, `NOT_AVAILABLE` | 요청한 재무 범위의 수집·가용 상태; `NOT_INGESTED`는 원자료 부재가 아니라 미수집 |
| 초안 검증 `claim.state` | `PENDING`, `CONFIRMED`, `UNCONFIRMED` | 숫자 일치 및 근거 검증 결과. 전체 초안 완료 상태와 별도 |
| 초안 `verification_status` | `PENDING`, `PASSED`, `PASSED_WITH_UNCONFIRMED`, `FAILED` | 초안 주장별 검증을 집계한 상태 |

### v1 엔드포인트 인벤토리

`{id}`는 UUID이며 `{corp_code}`, `{rcept_no}`만 Open DART 원 식별자를 사용한다. 라우터 세부 스키마는 각 문서의 계약을 따른다.

| 파트 | Method | 경로 | 성공 | 계약 |
|---|---|---|---:|---|
| 인증 | POST | `/api/v1/auth/signup` | 201 | [07](07-authentication-api.md) |
| 인증 | POST | `/api/v1/auth/login` | 200 | [07](07-authentication-api.md) |
| 인증 | POST | `/api/v1/auth/logout` | 204 | [07](07-authentication-api.md) |
| 인증 | GET | `/api/v1/auth/me` | 200 | [07](07-authentication-api.md) |
| 인증 | GET | `/api/v1/auth/csrf` | 200 | [07](07-authentication-api.md) |
| 인증 | POST | `/api/v1/auth/email-verification-requests` | 202 | [07](07-authentication-api.md) |
| 인증 | POST | `/api/v1/auth/email-verifications` | 204 | [07](07-authentication-api.md) |
| 인증 | POST | `/api/v1/auth/password-reset-requests` | 202 | [07](07-authentication-api.md) |
| 인증 | POST | `/api/v1/auth/password-resets` | 204 | [07](07-authentication-api.md) |
| 인증 | PUT | `/api/v1/auth/me/password` | 204 | [07](07-authentication-api.md) |
| 인증 | DELETE | `/api/v1/auth/me` | 204 | [07](07-authentication-api.md) |
| 기업 | GET | `/api/v1/companies` | 200 | [01](01-company-data-api.md) |
| 기업 | GET | `/api/v1/companies/{corp_code}` | 200 | [01](01-company-data-api.md) |
| 기업 | POST | `/api/v1/companies/{corp_code}/ingests/disclosures` | 200 | [01](01-company-data-api.md) |
| 기업 | POST | `/api/v1/companies/{corp_code}/ingests/financial-statements` | 200 | [01](01-company-data-api.md) |
| 기업 | GET | `/api/v1/companies/{corp_code}/disclosures` | 200 | [01](01-company-data-api.md) |
| 기업 | GET | `/api/v1/companies/{corp_code}/financial-statements` | 200 | [01](01-company-data-api.md) |
| 재무 | POST | `/api/v1/finance/normalizations` | 200 | [02](02-financial-analysis-api.md) |
| 재무 | POST | `/api/v1/finance/metric-calculations` | 200 | [02](02-financial-analysis-api.md) |
| 재무 | GET | `/api/v1/finance/metric-results` | 200 | [02](02-financial-analysis-api.md) |
| 분석 | POST | `/api/v1/analyses` | 201 | [06](06-analysis-query-review-api.md) |
| 분석 | GET | `/api/v1/analyses` | 200 | [06](06-analysis-query-review-api.md) |
| 분석 | GET | `/api/v1/metric-presets` | 200 | [06](06-analysis-query-review-api.md) |
| 분석 | GET | `/api/v1/analyses/{analysis_id}` | 200 | [06](06-analysis-query-review-api.md) |
| 분석 | POST | `/api/v1/reviews` | 201 | [06](06-analysis-query-review-api.md), 후속 스키마 |
| 근거 | GET | `/api/v1/disclosures/search` | 200 | [03](03-disclosure-evidence-api.md) |
| 근거 | GET | `/api/v1/disclosures/{rcept_no}` | 200 | [03](03-disclosure-evidence-api.md) |
| 근거 | GET | `/api/v1/disclosures/{rcept_no}/locations` | 200 | [03](03-disclosure-evidence-api.md) |
| 근거 | POST | `/api/v1/evidence-verifications` | 200 | [03](03-disclosure-evidence-api.md) |
| Agent | POST | `/api/v1/analyses/{analysis_id}/drafts` | 202 | [04](04-agent-analysis-api.md) |
| Agent | GET | `/api/v1/drafts/{draft_id}` | 200 | [04](04-agent-analysis-api.md) |
| Agent | POST | `/api/v1/drafts/{draft_id}/verifications` | 200 | [04](04-agent-analysis-api.md) |
| 작업 | GET | `/api/v1/jobs/{job_id}` | 200 | [04](04-agent-analysis-api.md) |
| 보고서 | POST | `/api/v1/reports` | 202 | [05](05-report-api.md) |
| 보고서 | GET | `/api/v1/reports` | 200 | [05](05-report-api.md) |
| 보고서 | GET | `/api/v1/reports/{report_id}` | 200 | [05](05-report-api.md) |
| 보고서 | GET | `/api/v1/reports/{report_id}/download` | 200 | [05](05-report-api.md) |

**MVP 제공 범위:** 위 라우트는 구현 전 v1 계약 기준안이다. `POST /reviews`는 검토 프로토콜이 정해질 때까지 구현 범위 밖이다. 비밀번호 재설정 endpoint는 메일·주소 소유확인이 준비될 때까지 비활성이고, 계정 비활성화는 생성 자료 삭제 없이 세션 차단만 수행한다. 어떤 라우트도 현재 실행 코드가 있는 것으로 간주하지 않는다.

## 파트별 문서

| 파트 | 문서 | 범위 | 현재 상태 |
|---|---|---|---|
| 기업·외부 데이터 수집 | [01-company-data-api.md](01-company-data-api.md) | 기업 식별, 기업개황, 공시 목록 적재, 재무 원자료, Open DART 어댑터. 제공처 지표는 참고 교차 확인 후보 | **보완 필요** |
| 재무 정규화·지표 계산 | [02-financial-analysis-api.md](02-financial-analysis-api.md) | 계정 정규화 입력, 산식 실행, 결과·상태·출처 반환 | **보완 필요** |
| 공시 검색·근거 | [03-disclosure-evidence-api.md](03-disclosure-evidence-api.md) | 공시 검색, 원문 참조, 근거 위치와 인용 검증 | **보완 필요** |
| Agent 분석 | [04-agent-analysis-api.md](04-agent-analysis-api.md) | 검증된 수치·근거를 바탕으로 분석 초안 생성, provider adapter는 별도 | **보완 필요** |
| 보고서 | [05-report-api.md](05-report-api.md) | 검증된 분석 결과로 HWPX 초안 생성·조회. 웹 열람기 후보 검증 필요 | **보완 필요** |
| 분석 조회·사람 검토 | [06-analysis-query-review-api.md](06-analysis-query-review-api.md) | 기업·기간·회계 범위와 결과 조회, MVP 검토 기록 후보 | **보완 필요** |
| 사용자 인증 | [07-authentication-api.md](07-authentication-api.md) | UUID 사용자 식별, 가입·로그인·로그아웃·현재 사용자 확인, 약 10분 세션 목표 | **보완 필요** |

## 공통 미결정 사항

| 항목 | 상태 | 비고 |
|---|---|---|
| API 경로, HTTP 메서드, 버전 관리 | v1 기준안 | `/api/v1`, route inventory 위주. OpenAPI는 앱 코드에서 생성 |
| 인증·인가 | v1 기준안 | UUID, idle 10분 cookie session, CSRF, user-resource ownership |
| 동기/비동기 실행과 작업 상태 저장 | v1 기준안 | DART/계산/조회 동기; Agent/Report는 DB-backed job |
| 공통 오류 응답과 재시도 규칙 | v1 기준안 | ErrorBody와 HTTP mapping은 위 표. 제공처 timeout/retry 횟수는 구현 시 정함 |
| DB 스키마와 API 간 영속성 | v1 기준안 | 논리 자원/소유 모듈은 ADR 0009; 세부 migration DDL은 구현 시 확정 |
| Agent 공급자/SDK, 모델 및 도구 호출 경계 | **미정** | 프레임워크 미선정 |
| OpenAPI 산출물 | v1 기준안 | Springdoc이 런타임 생성하는 OpenAPI JSON(`/v3/api-docs`); 파트 Markdown은 상세 설명 문서 |
| 분석 조회 합성 | **기준안 수립** | `POST /analyses` snapshot + `GET /analyses/{id}` |
| 사람 검토 기록 | **후속** | 현재 평가 요구와 검토자 스키마 정의 전까지 1차 API에서 제외 |

## 범위 밖 또는 후속

- 신용 점수·등급·부도확률·대출 승인 판단 API는 MVP 범위에 포함하지 않는다.
- ECOS 업종 비교 API는 통계표와 모집단·기간·회계 범위 정합성 확인 후 별도 명세한다.
- 신용 점수·등급 등 신용 평가 API는 MVP 제외다. 사람의 해석 적합성 검토 기록과 구별한다.
- 사용자 업로드 비공개 재무자료 및 계정관리 CRUD는 별도 요구사항 확정 전 명세하지 않는다. 기본 서비스 인증 API는 07 문서에 둔다.
- 사용자 지정 지표 그룹 CRUD, 사람 검토 CRUD 및 첨부 데이터 CRUD는 MVP 범위에서 제외하고 요구사항 형성 후 별도 명세한다.

관련 기준: [MVP 범위](../mvp-scope.md), [데이터 출처 및 API 채택안](../data-source-validation.md), [재무지표 명세](../financial-metrics.md), [ADR 0001](../0001-analysis-evidence-and-calculation-boundary.md).
