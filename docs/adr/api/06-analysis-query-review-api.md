# 분석 조회·사람 검토 API

- 기능 명세 연결: [기업·기간 분석 맥락 및 지표 탐색](../../functional-spec-draft.md#3-기업기간-분석-맥락)
- 문서 계약 상태와 구현 상태는 별개다. 이 문서의 API는 구현 전 논리 초안이며 현재 **미구현 (초안)**이다.

- 상태: 보완 필요
- 적용 범위: 기업·기간·회계 범위에 따른 MVP 분석 결과 조회와 고정 표본의 사람 검토 기록
- 내부 v1 경로와 ID 형식: [계약 기준안](#내부-v1-요청응답-계약-기준안); 사용자/분석 ID는 UUID
- 저장 구조 기준안: [ADR 0009](../0009-modular-monolith-api-architecture.md); 검토 기록 스키마는 후속
- ERD 제안: [ADR 0011](../0011-database-erd-and-persistence-boundaries.md). 여기서 `analysis_id`를 요청 컨테이너, `snapshot_id`를 불변 계산 기준으로 나누는 안을 검토 중이며, 이 구분은 아직 v1 API 계약에 반영되지 않았다.

## API 목록

| API | 목적 | 입력 초안 | 출력 초안 | 상태 |
|---|---|---|---|---|
| 분석 요약 조회 | 기업·기간·회계 범위와 해당 분석 결과를 한 화면/응답에서 확인 | 기업 식별자, 회계기간, `CFS`/`OFS` | 기업 식별자, 기간, 회계 범위, 계산 결과 참조/값/출처, 공시 근거 참조, 미확인 상태 | **보완 필요** |
| 검토 결과 기록 | 고정 표본에서 Agent 설명의 해석 적합성과 MVP 검증 결과를 사람이 기록 | 분석 초안 참조, 표본/검토 항목, 검토 상태, 사유 및 검토 메모 | 검토 기록 참조, 검토 상태, 시각, 대상 버전 | **미정** |

## 내부 v1 요청·응답 계약 기준안

| Method | 경로 | 요청 | 성공 응답 | 상태/예외 |
|---|---|---|---|---|
| `GET` | `/api/v1/metric-presets` | 없음 | 제품 그룹과 포함 지표 ID 배열 반환 | MVP 정적 데이터; 계산식이나 점수 산정은 하지 않음 |
| `POST` | `/api/v1/analyses` | `{corp_code,fiscal_year,fs_scope}`; 클라이언트는 `rcept_no`를 선택하지 않음; 필수 `Idempotency-Key` | `201 {analysis_id,context,availability,formula_bundle_version,metrics:[]}` | 키 누락은 `422 IDEMPOTENCY_KEY_REQUIRED`; 기업/기간/범위 오류 `422`; 선택 보고서 번호는 ADR 0006 정책으로 서버가 해석; 아직 수집하지 않았다면 `rcept_no:null`, `availability.financial_data=NOT_INGESTED`, `metrics=[]` |
| `GET` | `/api/v1/analyses/{analysis_id}` | UUID | 선택 맥락, 선택 `rcept_no`, availability, 계산 결과(계산 전 빈 배열, 계산 후 핵심 7개 결과), `default_report_metric_ids` 반환 | 다른 사용자 소유 분석은 `404`; 자료 부족은 정상 `200`의 상태로 표현 |
| `GET` | `/api/v1/analyses` | `corp_code?`, `fiscal_year?`, `fs_scope?`, `limit`, `offset` | 현재 사용자 소유 분석 snapshot 목록 | 무결과 `200 items=[]` |
| `POST` | `/api/v1/reviews` | 후속: 분석/초안 참조, 검토 항목, 판정, 사유 | `201` 검토 기록 | MVP 구현 범위에서 제외; 스키마·접근정책 ADR 후 추가 |

`POST /analyses`는 요청한 기업·연도·범위의 공시 선택 규칙을 적용하고 immutable 분석 snapshot을 만든다. 자료를 아직 수집하지 않았다면 `rcept_no`는 null이고 `availability.financial_data=NOT_INGESTED`다. 이 상태에서 02의 `POST /finance/metric-calculations`는 `409 SOURCE_DATA_NOT_READY`를 반환한다. 수집된 뒤 해당 snapshot이 선택한 원자료를 계산하도록 계산 요청을 명시적으로 보내야 한다. 계산 요청 전 `GET /analyses/{id}`는 `metrics=[]`; 계산이 정상 종료되면 결과는 항상 핵심 7개 지표 각각에 대해 값 또는 비계산 상태를 반환한다. GET은 지연 계산을 수행하지 않는다. 클라이언트는 임의 접수번호를 지정해 정정 선택 정책을 우회할 수 없다. 분석 생성의 재시도 중복 방지에는 `Idempotency-Key`를 사용한다. 같은 맥락의 새 분석 요청은 새 snapshot이며 기존 계산 결과를 덮어쓰지 않는다. 다년 비교는 같은 기업·범위에서 연도별 snapshot을 계산해 나란히 보여준다.

### Metric preset 응답

```json
{
  "items": [
    {"preset_id":"all","label":"전체 지표","metric_ids":["GROW-01","GROW-02","PROF-01","LIQ-01","LEV-01","LEV-02","COVER-01"]},
    {"preset_id":"growth_size","label":"성장·규모 변화","metric_ids":["GROW-01","GROW-02"]},
    {"preset_id":"profitability","label":"수익성","metric_ids":["PROF-01"]},
    {"preset_id":"liquidity","label":"유동성","metric_ids":["LIQ-01"]},
    {"preset_id":"capital_structure","label":"자본구조","metric_ids":["LEV-01","LEV-02"]},
    {"preset_id":"interest_burden","label":"이자 부담","metric_ids":["COVER-01"]}
  ]
}
```

프리셋 선택은 클라이언트의 `S`만 바꾼다. `F`와 `R` 상태는 API 호출로 암묵 변경하지 않는다. 제품 프리셋은 탐색용 분류이며 위험·건전성 점수나 등급이 아니다. 프리셋 구성 변경은 승인된 지표 ID를 참조하는 문서 변경으로 관리한다.

### AnalysisSnapshot 응답 요약

```json
{
  "analysis_id":"02377f86-a3cb-4a41-bd4f-9f30d9a789b1",
  "context":{"corp_code":"00126380","corp_name":"삼성전자","stock_code":"005930","fiscal_year":2025,"fs_scope":"CFS","rcept_no":"20260310002820","reprt_code":"11011"},
  "availability":{"financial_data":"AVAILABLE","cfs_available":true,"ofs_available":true},
  "formula_bundle_version":"2026.12.1",
  "metrics":[{"metric_id":"LEV-02","value":null,"unit":"percent","status":"MAPPING_PENDING","status_reason":"ACCOUNT_MAPPING_NOT_APPROVED"}],
  "default_report_metric_ids":["GROW-01","GROW-02","PROF-01","LIQ-01","LEV-01"]
}
```

`metrics[]` 전체 항목은 [02 재무 API](02-financial-analysis-api.md)의 `MetricResult`를 그대로 사용한다. 지표 계산 결과를 중복 정의하거나 이 조회 계층에서 변환하지 않는다.

`financial_data=NOT_INGESTED`는 요청 범위 자료를 아직 수집하지 않았다는 뜻이고, `NOT_AVAILABLE`은 해당 범위/기간에 제공처 자료가 없음을 확인했다는 뜻이다. `PARTIAL`은 요청한 수집 범위 일부만 확보된 상태다. CFS/OFS 각각의 가용성은 별도 필드로 반환하며 한쪽 자료로 다른 쪽을 채우지 않는다.

## 기능 명세 연결과 예상 화면 결과

| 기능 명세 동작 | API 책임 | 예상 결과 | 도메인 상태/예외 | 계약 상태 | 구현 상태 |
|---|---|---|---|---|---|
| 기업·기간·CFS/OFS 분석 맥락 열기 | 분석 요약 조회가 01의 기업 메타데이터, 02의 계산 결과, 03의 근거 참조를 한 응답으로 조합 | 선택한 기업·연도·범위와 지표 결과가 동일 맥락으로 표시 | 일부 원천이 없으면 전체 실패 대신 부분 상태 가능성이 있으나 응답 규칙은 미정; CFS/OFS 혼합 금지 | **보완 필요** | **미구현 (초안)** |
| 7개 지표 카드/연도 추이 로드 | 02 결과 참조를 지표 ID·연도로 조회해 화면 카드에 맞게 제공 | 각 카드에 값, 단위, 회계기간, 상태, 사유 및 출처 참조 | 계산완료 외 상태는 값이 없거나 비교 제한을 분명히 표시; 미구현 지표 구분 | **보완 필요** | **미구현 (초안)** |
| 상세 포커스 `F` 선택 | 현재는 클라이언트 표시 상태; 상세 데이터는 02·03 조회 계약 재사용 | 포커스 지표의 산식·입력·출처·원문 위치 표시 | `F` 변경이 비교 `S`나 보고서 포함 `R`을 바꾸지 않음 | **보완 필요** | **미구현 (초안)** |
| 프리셋으로 비교 집합 `S` 선택 | 제품 프리셋 목록 및 비교 결과 제공 책임은 이 파트 후보; 수치는 02에서 조회 | 선택된 지표의 동일 기업·기간·범위별 결과를 나란히 반환 | 프리셋 클릭은 `S`만 교체; `F`와 `R`은 유지; 프리셋 저장 여부 미정 | **보완 필요** | **미구현 (초안)** |
| 보고서 포함 집합 `R` 준비 | 보고서 생성 요청으로 명시 집합 전달; API가 `default_report_metric_ids` 제공 | 현재 맥락에서 계산완료된 핵심 7개가 초기 후보 | 계산 미완료 지표는 기본 제외; 선택 포함 시 상태와 사유 전달 | **v1 기준안** | **미구현 (초안)** |
| 사람 검토 결과 기록 | 검토 결과 기록 | 검토 대상 초안/버전, 판정 및 사유가 추적 가능 | 해석 적합성은 사람 판단이며 자동 신용등급/점수로 만들지 않음 | **미정** | **미구현 (초안)** |

현재 화면 상태(`F`, `S`, `R`)가 브라우저 임시 상태인지 서버에 저장되는지 결정되지 않았다. 기능 초안의 조작 결과는 API가 다른 선택 상태를 암묵적으로 변경하지 않는다는 요구를 나타낸다.

## 경계와 근거

- MVP는 기업·기간·회계 범위와 재무 분석 결과를 조회하는 최소 경로를 요구한다. **확정**
- 계산 결과·공시 근거·미확인 처리는 각각 02·03·04 파트의 계약을 재사용한다. 이 조회 파트가 새로운 수치나 근거를 계산하지 않는다. **확정**
- Agent 해석 적합성은 고정 표본에서 사람이 평가한다. 사람 검토 기록은 신용평가 API와 다른 범위다. **확정**
- 고정 흐름의 수치 재현성, 근거 연결, 미확인 처리 결과를 기록할 필요가 있다. 실제 필드와 저장 방식은 **보완 필요**

## 미결정

| 항목 | 상태 |
|---|---|
| 분석 화면에서 합성할 데이터 범위와 부분 실패 응답 | **보완 필요** |
| 검토자 ID, 검토 기준, 판정 값, 사유 코드, 수정 기록 | **미정** |
| 분석/검토 참조 ID 형식·발급 방식 | **미정** |
| 단순 조회 결과를 저장하거나 다시 계산할지 | **미정** |
| 이력을 편집·삭제하는 CRUD 권한과 감사 규칙 | **미정** |

기본 CRUD는 데이터 자원 경계와 저장 스키마가 결정된 후 별도 명세한다. 신용 점수·등급·부도확률 또는 대출 승인 API를 이 문서의 사람 검토 기록으로 대체하지 않는다.
