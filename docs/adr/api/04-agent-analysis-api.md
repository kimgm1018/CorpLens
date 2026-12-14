# Agent 분석 API

- 상태: 초안
- 적용 범위: 검증된 계산 결과와 검색된 근거를 이용한 분석 초안 생성
- 내부 v1 경로·작업 계약: [요청·응답 기준안](#내부-v1-요청응답-계약-기준안)
- Agent provider/model: API 계약과 분리된 구현 adapter; 공급자/모델 선택은 실제 통합 전 결정
- 기능 명세 연결: [분석 초안·보고서 흐름](../../functional-spec-draft.md#5-분석-초안보고서-흐름)
- 내부 API 구현 상태: **미구현 (초안)**

## API 목록

| API | 목적 | 입력 초안 | 출력 초안 | 상태 |
|---|---|---|---|---|
| 분석 초안 생성 | 기업·기간 분석을 위해 검증된 데이터와 근거로 구조화된 초안을 작성 | `analysis_id`, 고정 분석 profile | 202 job 참조 | **v1 계약 기준안** |
| 분석 결과 조회 | 생성된 분석 초안과 검증 상태 조회 | UUID `draft_id` | 초안 주장, 사용 계산 결과·근거, 검증 상태 | **v1 계약 기준안** |
| 초안 검증 | 수치 일치와 출처의 03 파트 검증 결과를 코드로 확인 | 초안 주장, 계산 결과 참조, 인용 검증 결과 | 검증 결과, 누락/불일치 목록, 미확인 사유 | **보완 필요** |

## 내부 v1 요청·응답 계약 기준안

LLM 공급자는 내부 provider adapter 뒤에 두며 외부 모델/SDK 변경이 HTTP 스키마를 바꾸지 않게 한다. 생성은 분석 ID만 입력하고, 분석에 고정된 계산 결과·근거 후보를 서버가 가져온다. 사용자 입력으로 임의 수치를 전달하지 않는다.

| Method | 경로 | 요청 | 성공 응답 | 상태/예외 |
|---|---|---|---|---|
| `POST` | `/api/v1/analyses/{analysis_id}/drafts` | `{analysis_profile:"MVP_COMPANY_REVIEW"}`; 필수 `Idempotency-Key` | `202 {job_id,status:"QUEUED"}` | 키 누락은 `422 IDEMPOTENCY_KEY_REQUIRED`; 소유하지 않은 분석은 `404`; 검증 입력이 없어도 작업에서 미확인 사유 생성 |
| `GET` | `/api/v1/jobs/{job_id}` | 경로 ID | `200 {job_id,owner_user_id,type,status,created_at,updated_at,result_ref,error}` | 다른 사용자 job은 `404`; job의 소유자는 요청 분석/보고서의 소유자로 고정; 실패는 안전한 오류 code만 |
| `GET` | `/api/v1/drafts/{draft_id}` | 경로 ID | `200 Draft` with claims, references, verification status | 초안 미존재/비소유 `404` |
| `POST` | `/api/v1/drafts/{draft_id}/verifications` | 빈 객체 `{}`; 서버가 연결 결과를 다시 조회 | `200 {draft_id,verification_status,claims[]}` | 계산·근거 링크 검증 실패는 정상 200의 `UNCONFIRMED` |

### Job 및 Draft 계약

```json
{
  "job_id": "3b91013e-821b-4a87-8ec4-1674ed9085a4",
  "owner_user_id": "550e8400-e29b-41d4-a716-446655440000",
  "type": "DRAFT_GENERATE",
  "status": "QUEUED",
  "created_at": "2026-12-14T00:00:00Z",
  "updated_at": "2026-12-14T00:00:00Z",
  "result_ref": null,
  "error": null
}
```

완료 시 `result_ref={"draft_id":"<uuid>"}`. `QUEUED → RUNNING → SUCCEEDED|FAILED` 전이만 허용한다. 클라이언트가 임의 상태를 지정할 수 없다. 앱 재시작으로 `RUNNING` lease가 만료된 작업은 재시도할 수 있으며 Agent 호출은 job ID에 대해 중복 결과를 만들지 않도록 한다.

```json
{
  "draft_id": "e403d0ea-5f40-4f87-b3d9-8487a9f2103a",
  "analysis_id": "02377f86-a3cb-4a41-bd4f-9f30d9a789b1",
  "verification_status": "PENDING",
  "claims": [
    {
      "claim_id": "b8fcb56b-1ef5-4a4f-8dd7-98d55e8cf738",
      "text": "2025년 유동비율은 125.50%로 계산되었습니다.",
      "metric_refs": ["LIQ-01"],
      "evidence_refs": [{"rcept_no":"20260310002820","location_id":null}],
      "state": "PENDING",
      "reason": null
    }
  ]
}
```

검증 후 claim 상태는 `CONFIRMED` 또는 `UNCONFIRMED`. DART 접수번호가 있고 원문 링크가 접근 가능하면 문서 내부 위치가 `UNRESOLVED`여도 수치·일반 인용 claim은 확인할 수 있다. 다만 특정 표·페이지·문단 위치에 의존하는 주장은 `location_status=RESOLVED`일 때만 `CONFIRMED`다. 위치 확인은 03의 응답에서 `source_status=AVAILABLE`과 `location_status=UNRESOLVED`처럼 분리한다. 검증 완료된 초안에 claim이 하나 이상 있고 모두 확인되면 `PASSED`, 확인/미확인 claim이 섞이면 `PASSED_WITH_UNCONFIRMED`, claim이 없거나 하나도 확인되지 않으면 `FAILED`다. 작업 중에는 `PENDING`이다. `CONFIRMED`는 숫자와 근거 참조가 코드 검증을 통과했다는 뜻이며, 기업의 해석·전망이 참이라고 자동 판정한다는 뜻이 아니다. 해석 적합성은 사람이 검토한다.

작업 실패는 GET job에서 `status=FAILED`와 `{code,message,retryable}`를 제공한다. 내부 stack trace, 프롬프트 비밀정보, API key는 응답하지 않는다. 제품 프롬프트·모델 식별자·버전은 안전하게 재현할 수 있는 최소 메타데이터로 저장한다.

## 확정된 경계

## 기능 명세 연결과 예상 결과

| 기능 명세 동작 | 입력 책임 | 예상 결과 | 실패/미확인 처리 | 문서 상태 | 구현 상태 |
|---|---|---|---|---|---|
| 분석 초안 생성 | 06의 기업·기간·범위, 02의 검증 가능한 계산 참조, 03의 근거 참조 | 주장/문단, 근거 인용, 사용 데이터 참조와 분석 버전 반환 | 충분한 근거가 없는 항목은 미확인과 사유로 반환; 데이터 누락을 추정하지 않음 | **보완 필요** | **미구현 (초안)** |
| 수치·인용 코드 검증 | 초안 주장, 02 계산 결과, 03 출처/위치 검증 | 일치/불일치 결과와 누락 목록, 검증된 주장 참조 반환 | 수치 불일치나 출처 실패는 보고서용 검증 통과 결과에 포함하지 않음 | 원칙 **확정** / 스키마 **보완 필요** | **미구현 (초안)** |
| 해석 적합성 검토 | 고정 표본의 분석 버전과 사람 판정 | 사람 검토를 위한 재현 가능한 초안 참조 제공 | Agent/API가 해석의 옳고 그름을 자동 승인하지 않음 | 원칙 **확정** / 검토 스키마 **미정** | **미구현 (초안)** |

사용자 기능에서 “분석 초안 생성 완료”는 검증이 모두 성공했다는 뜻과 분리한다. 생성 작업 상태, 코드 검증 상태, 미확인 항목 수를 별도 필드로 표현하는 것이 예상 동작이며 구체 enum은 **보완 필요**다.

- MVP에서는 단일 Agent 흐름으로 시작한다. **확정**
- Agent는 계산 도구의 결과와 검색된 근거를 사용해 초안을 작성한다. **확정**
- 숫자가 계산 결과와 일치하는지, 인용이 03 파트의 출처·위치 검증을 통과했는지 코드로 검사한다. 해석 적합성은 표본에서 사람이 평가하며 API가 자동 판정하지 않는다. **확정**
- 검증되지 않은 수치·출처를 생성하거나 누락 데이터를 추정해 확정값처럼 제시하지 않는다. **확정**
- 근거 부족 및 검증 실패는 문단/항목과 사유가 드러나는 미확인 결과로 반환한다. **확정**

## 미결정

| 항목 | 상태 |
|---|---|
| 분석 초안 생성 처리 | `202`와 DB-backed Job polling 기준안 |
| Agent SDK, 모델, 도구 인터페이스 | **미정** |
| Job lease/복구, 재시도 횟수·취소 정책·Idempotency-Key 저장 기간 | **보완 필요**; 작업 인프라 구현에서 기준값 설정 |
| 임의 사용자 지시문 입력 | MVP에서 허용하지 않고 `MVP_COMPANY_REVIEW` 분석 profile만 지원 | v1 범위 제외 |
| 주장·문단·인용의 ID | UUID; claim schema는 위 v1 기준안 |
| 안전한 로그/재현을 위한 프롬프트·모델 버전 보존 | **보완 필요** |
| 생성물 편집, 사람 승인 및 재생성 이력 | **미정**; 읽기/검증 계약과 별도 범위 |

Agent 출력은 계산 API의 값을 바꾸지 않는다. 계산값 조작 방지 및 근거 참조 제약은 **확정**이다. 보고서 API에는 코드 검증을 통과한 주장과 출처만 전달한다. **확정** Provider/model adapter 내부 구현만 실제 통합 전까지 **미정**이다.
