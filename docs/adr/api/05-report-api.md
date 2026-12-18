# 보고서 API

- 상태: 초안
- 적용 범위: 검증된 분석 결과를 사람이 확인 가능한 보고서로 출력
- 선택 형식: MVP는 한국어 HWPX만 생성·보관. [보고서 생성 결정](../../report-generation.md)에 따라 형식을 채택했으며 CorpLens 연동과 양식 검증은 미완료
- 내부 v1 경로·job·다운로드 계약: [요청·응답 기준안](#내부-v1-요청응답-계약-기준안)
- 파일 저장 provider는 **미정**이며 파일 본문은 DB 외부에 저장한다. 탈퇴 요청 시 보고서와 해당 draft content는 즉시 접근을 차단하고 7일 후 정리한다 ([ADR 0011](../0011-database-erd-and-persistence-boundaries.md)). 삭제 worker는 **미구현**
- 기능 명세 연결: [분석 초안·보고서 흐름](../../functional-spec-draft.md#5-분석-초안보고서-흐름)
- 문서 계약 상태와 구현 상태는 별개이며 CorpLens 내부 보고서 API는 현재 **미구현 (초안)**이다.

## API 목록

| API | 목적 | 입력 초안 | 출력 초안 | 상태 |
|---|---|---|---|---|
| 보고서 생성 | 코드 검증을 통과한 분석 결과와 근거로 HWPX 초안 생성 | `analysis_id`, verified `draft_id`, 명시적 `metric_ids` 집합 | 202 job 및 report UUID | **v1 계약 기준안** |
| 보고서 조회·다운로드 | 생성된 HWPX와 메타데이터 제공 | UUID `report_id` | 상태/버전 조회; 인증 download route로 파일 streaming | **v1 계약 기준안** |
| 보고서 목록/이력 조회 | 분석에 연결된 사용자 소유 보고서 확인 | 선택적 `analysis_id`, limit/offset | 보고서 상태·생성시각·분석 참조 목록 | **v1 계약 기준안** |

## 내부 v1 요청·응답 계약 기준안

화면 상태 `F`(상세 포커스), `S`(비교 집합), `R`(보고서 지표 집합)은 별도 상태다. 저장이 확정되지 않은 MVP에서 `F`와 `S`는 클라이언트가 관리하고, 보고서 생성 요청은 명시적인 `R`만 전달한다.

| Method | 경로 | 요청 | 성공 응답 | 상태/예외 |
|---|---|---|---|---|
| `POST` | `/api/v1/reports` | `{analysis_id,draft_id,metric_ids[]}`; 필수 `Idempotency-Key` | `202 {report_id,job_id,status:"QUEUED"}` | 키 누락은 `422 IDEMPOTENCY_KEY_REQUIRED`; 분석/초안 소유권 불일치는 `404`; `verification_status`가 `PASSED` 또는 `PASSED_WITH_UNCONFIRMED`가 아니면 `409 DRAFT_NOT_VERIFIED` |
| `GET` | `/api/v1/reports` | `analysis_id?`, `limit`, `offset` | `200 {items:[ReportSummary],limit,offset,total}`; 사용자 소유 보고서만 | 무결과 `200 items=[]`; 다른 사용자의 보고서는 결과에 포함하지 않음 |
| `GET` | `/api/v1/reports/{report_id}` | ID | `200 {report_id,job_id,analysis_id,draft_id,status,metric_ids,created_at,completed_at,warning_count}` | report status는 연결된 Job의 상태 projection이며 별도 상태 원본이 아님; `QUEUED/RUNNING` 중에도 조회 가능 |
| `GET` | `/api/v1/reports/{report_id}/download` | ID, 인증 세션 | HWPX 파일 streaming (`Content-Disposition: attachment`) | 연결 Job이 `SUCCEEDED`이고 파일이 존재할 때만 다운로드; 그 외 `409 REPORT_NOT_READY`; 소유권 불일치/없음은 `404` |

### 생성 요청과 응답 예시

```json
{
  "analysis_id": "02377f86-a3cb-4a41-bd4f-9f30d9a789b1",
  "draft_id": "e403d0ea-5f40-4f87-b3d9-8487a9f2103a",
  "metric_ids": ["LIQ-01", "LEV-01", "PROF-01", "GROW-01", "GROW-02"]
}
```

```json
{
  "report_id": "ae4fcb09-d586-4b18-a206-e72457314a96",
  "job_id": "3b91013e-821b-4a87-8ec4-1674ed9085a4",
  "status": "QUEUED"
}
```

### R 초기값 및 검증

- `analysis` 응답은 `default_report_metric_ids`를 제공한다. 값은 분석 맥락의 MVP 핵심 7개 중 `COMPUTED` 상태인 지표 ID만 담는다. 이는 API가 제공하는 기본 선택 제안이다.
- 사용자가 전송한 `metric_ids`는 허용된 지표 집합과 중복 여부를 서버가 검증한다. 비교 집합 `S`에서 자동으로 복사하지 않는다.
- 요청에서 계산 미완료 지표를 명시해도 숫자를 생성하지 않는다. 지원 상태와 이유를 보고서에 표시하는 동작은 기능 초안의 MVP 기준으로 둔다.
- 보고서의 수치와 주장 본문은 검증 완료된 draft claims 및 연결된 metric result에서만 가져온다. 미확인 claim 텍스트를 최종 사실처럼 렌더링하지 않고, 보고서에 필요한 경우 미확인 상태/사유로 명시한다.
- 저장 파일 경로나 내부 object storage 주소를 API에 노출하지 않는다. 다운로드는 소유권 검사 후 API를 통해 전달한다.

HWPX 생성 오류는 job의 `FAILED` 상태와 안전한 오류 코드로 전달한다. 보고서 MIME/다운로드 이름은 생성기에 지정하며 한글 파일명 처리를 포함한다. 웹 렌더링은 `rhwp`의 샘플 호환성·라이선스 검토 후 별도 결정이고 이 API의 HWPX 생성 성공과 분리한다.

## 탈퇴 후 보고서 정리

- 탈퇴 요청이 접수되면 계정을 즉시 비활성화하고 모든 인증 세션을 폐기해 보고서 접근을 막는다.
- 사용자 소유 `reports`와 연결된 보고서용 draft에 요청 시각 + 7일의 `purge_after`를 기록한다. 이 시각은 계정 복구 허용 기간으로 정의하지 않는다.
- 정리 worker는 HWPX object 삭제를 먼저 시도한다. 실패하면 artifact를 `DELETE_PENDING`으로 두고 다음 재시도 시각을 기록한다. 삭제 성공 후 artifact 행, report version 및 report 행을 실제 삭제한다. draft는 purge 대상 보고서가 더 이상 참조하지 않을 때 실제 삭제한다. 같은 draft를 여러 보고서가 참조하면 그 보고서 purge가 모두 끝날 때까지 유지한다.
- 공용 `companies`, DART `disclosures`, `financial_raw_rows`는 사용자 탈퇴 때문에 삭제하지 않는다. 사용자 관련 Redis cache가 향후 추가되면 탈퇴 시 즉시 무효화한다.
- 동일 이메일 재가입, 탈퇴 철회 및 기존 계정/보고서 복구 동작은 **미정**이며 이 문서의 삭제 기준만으로 동작을 제공하지 않는다.
- Flyway 스키마는 정리 시각과 재시도 상태를 저장할 기반만 둔다. 실제 object storage 연동·예약 실행·재시도는 구현되지 않았다.

## 기능 명세 연결과 예상 결과

| 사용자 흐름 | 요청/연결 API | 예상 결과 | 주요 예외 상태 | 문서 상태 | 구현 상태 |
|---|---|---|---|---|---|
| 보고서 준비 및 포함 지표 확인 | 06 분석 조회 결과와 사용자가 확정한 `R` 집합 | 현재 기업·회계연도·CFS/OFS 범위와 포함할 지표가 미리 표시됨 | 비교 집합 `S`를 보고서 집합으로 자동 사용하지 않음 | **보완 필요** | **미구현 (초안)** |
| 분석 초안 작성 | 04 분석 초안 생성 및 코드 검증 | 수치와 공시 근거가 연결된 주장, 미확인 항목과 사유 반환 | 검증 전 자유 텍스트는 보고서에 확정 내용처럼 포함하지 않음 | **보완 필요** | **미구현 (초안)** |
| HWPX 생성 | 보고서 생성에 분석 참조와 명시적 `R` 전달 | HWPX 파일 참조, 생성 상태, 검증 경고, 원 분석/계산 버전 반환 | 생성 실패·부분 결과·동기/비동기 상태 모델 미정 | **보완 필요** | **미구현 (초안)** |
| 미완료 지표 선택 포함 | 보고서 요청의 `R`에 지표와 상태 포함 | 숫자를 만들어내지 않고 상태명·사유를 보고서에 기록 | 상태 표현과 보고서 포함 가능 범위는 보완 필요 | **미정** | **미구현 (초안)** |
| 웹 열람 및 원본 다운로드 | 보고서 조회 | 검증된 문서 참조와 다운로드 결과 제공; 웹 미리보기 후보는 별도 연결 | `rhwp` 채택과 문서 호환성 미검증; 렌더 실패 시 다운로드 대체 동작 미정 | **보완 필요** | **미구현 (초안)** |

기본 `R`은 v1 기준으로 계산완료된 핵심 7개 지표 ID를 API가 제공한다. 생성 시점의 값·단위·기간·범위·출처는 화면에서 확인한 동일 계산 버전에 연결되어야 한다.

## 외부 보고서 도구 연결

| 연동 | 역할 | 상태 |
|---|---|---|
| `korean-report-hwpx` MCP 서버 | 작성 가이드, 문서 구조 검사, HWPX 초안 생성 | **확정** (도구 선택) / **보완 필요** (CorpLens 미연동) |
| 읽기 전용 웹 HWPX 렌더러 | 브라우저에서 생성 보고서 보기 | `rhwp`를 무료·MIT 후보로 확인. 샘플 렌더링·리소스 라이선스 점검 후 채택 결정 | **보완 필요** |

MCP 도구의 구체 호출명·입력 스키마, CorpLens Agent SDK 연결 방식은 확인 후 명세한다. 도구가 산식 계산이나 신용 판단을 맡지 않는다. **확정**

## 확정된 계약 원칙

- MVP의 주 출력 형식은 한국어 HWPX 초안이다. `korean-report-hwpx` MCP 서버를 쓰는 도구 방향을 채택했다. **확정**
- CorpLens의 MCP 연결, 기업분석 서식, 표·차트·인용 배치와 한글 열기 검증은 아직 구현 전이다. **보완 필요**
- 보고서 생성기는 검증된 지표와 근거를 사용한다. **확정**
- 화면/API 결과와 보고서의 수치·단위·기간·출처가 일치해야 한다. **확정**
- 문단의 인용을 원문 근거까지 따라갈 수 있어야 하며 검증 실패 항목은 미확인으로 표시한다. **확정**

## 미결정

| 항목 | 상태 |
|---|---|
| 보고서 생성 | `202` DB-backed Job 기준안 |
| HWPX 문서 반환 | 인증된 다운로드 endpoint가 파일 streaming; 내부 저장경로는 노출 금지 |
| report ID는 논리 자원, 각 재생성은 immutable `report_version_id`; 탈퇴 요청 후 7일 정리 | **MVP 기준 확정** |
| 분석/snapshot/draft 중 보고서 외 사용자 데이터의 보존·삭제 범위 | **미정** |
| object storage provider와 운영 백업 정책 | **미정** |
| 템플릿, 섹션 구조, 시각 스타일 및 인쇄 규칙 | **미정** |
| 다운로드 권한과 인증 방식 | 세션 인증 및 report owner 확인 기준안 |
| 웹 열람 라이브러리 최종 채택과 샘플 문서 호환성 | **보완 필요** — 조사 후보는 [ADR 0008](../0008-free-hwpx-web-viewer-evaluation.md) 참조 |
| Word·Notion 등 다른 형식 내보내기 | **미정** (MVP 후속 후보) |

보고서 API는 Agent가 생성한 비검증 자유 텍스트를 그대로 신뢰하지 않는다. 04 파트의 코드 검증을 통과한 주장과 출처만 받는다. `PASSED_WITH_UNCONFIRMED` 초안은 생성 요청을 허용하되, 확인된 claim만 사실 서술에 사용하고 미확인 항목은 상태와 사유를 별도 표시한다. **확정** 사용자는 한글에서 생성된 문서를 열어 검토·편집한다. **확정**
