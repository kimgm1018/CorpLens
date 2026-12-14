# 기업·외부 데이터 수집 API

- 상태: 초안
- 적용 범위: 기업 식별과 Open DART 자료 수집
- 외부 명세/표본 실증 상태: Open DART 호출 및 원 공시 대조 완료 ([실증 기록](../../dart-sample-validation.md))
- 내부 API 경로/메서드: [v1 계약 기준안](#내부-v1-계약-기준안), 실행 구현은 **미구현**
- 기능 명세 연결: [기업·기간 분석 맥락](../../functional-spec-draft.md#3-기업기간-분석-맥락)
- 내부 어댑터 구현 상태: **미구현**. 외부 Open DART 호출·표본 검증과 내부 제품 API 구현은 별도다.

## API 목록

| API | 목적 | 입력 초안 | 출력 초안 | 상태 |
|---|---|---|---|---|
| 기업 후보 식별 | 종목코드로 후보를 찾고 내부 기준 `corp_code`를 확인. 이름 검색은 보완 대상 | 종목코드, 선택적 이름 검색어 | `corp_code`, 법인명, 종목코드, 기준일 | **보완 필요** |
| 기업개황 조회 | 기업 식별·표시와 업종·결산월 후보 제공 | `corp_code` | 기업명, 종목코드, 법인구분, 업종코드, 설립일, 결산월 등 | **보완 필요** |
| 공시 목록 수집 | Open DART 목록을 수집·보존해 내부 검색에 제공 | `corp_code`, 기간, 공시/상세 유형, 페이지 조건 | `report_nm`, `rcept_no`, `rcept_dt`, `rm`, 원문 URL(`rcpNo={rcept_no}`), 페이지 정보 | **보완 필요** |
| 재무 원자료 수집 | MVP 최근 확정 연간 재무제표 후보 수집. 분기/반기는 후속 | `corp_code`, 회계연도, `reprt_code=11011`, `fs_div=CFS/OFS` | `corp_code`, `rcept_no`, `reprt_code`, `bsns_year`, `fs_div`, `sj_div`, `sj_nm`, `account_id`, `account_nm`, `account_detail`, `thstrm_nm/amount`, `frmtrm_nm/amount`, `bfefrmtrm_nm/amount`, `thstrm_add_amount`, `frmtrm_add_amount`, `currency`; 단위 필드 검증 필요 | **보완 필요** |
| 제공처 재무지표 조회 | 자체 계산 결과와 제한적으로 교차 확인. 정답 경로 아님 | `corp_code`, 회계연도, 보고서 코드, `idx_code` | `idx_code`, `idx_nm`, `idx_val` | **미정** |

## 내부 v1 계약 기준안

내부 경로는 `/api/v1` prefix를 사용한다. 모든 라우트는 세션 인증을 요구한다. 기업·공시·재무 원자료는 제공처 기반 공용 데이터라 사용자 소유권을 적용하지 않는다. 분석·초안·보고서 등 사용자 생성 자원에만 소유권을 적용한다.

| Method | 경로 | 요청 | 성공 응답 | 핵심 실패/도메인 처리 |
|---|---|---|---|---|
| `GET` | `/api/v1/companies` | `stock_code?`, `q?`, `limit=20`, `offset=0` 중 하나 이상 검색 조건 | `{items:[{corp_code,corp_name,stock_code}],limit,offset,total}` | 검색어와 종목코드가 모두 없으면 `422`; 무결과는 `200 items=[]` |
| `GET` | `/api/v1/companies/{corp_code}` | 경로의 DART 법인 고유번호 | `{corp_code,corp_name,stock_code,as_of}` | 색인에 없으면 `404 NOT_FOUND`; 대표자·주소·등록번호 반환 금지 |
| `POST` | `/api/v1/companies/{corp_code}/ingests/disclosures` | `{from_date,to_date,report_types?,detail_types?}`; 날짜 범위 기본 최대 1년; 필수 `Idempotency-Key` | `200 {ingest_run_id,status,counts,succeeded[],failed[]}` | 키 누락은 `422 IDEMPOTENCY_KEY_REQUIRED`; 제공처 오류는 `502/503/504`; 범위 일부 실패는 `200 status=PARTIAL` |
| `POST` | `/api/v1/companies/{corp_code}/ingests/financial-statements` | `{fiscal_years:[...],fs_scopes:["CFS"],reprt_code:"11011"}`; 필수 `Idempotency-Key` | `200 {ingest_run_id,status,succeeded[],failed[],counts}` | 키 누락은 `422 IDEMPOTENCY_KEY_REQUIRED`; 연도/범위별 부분 결과는 보존하고 실패 내역 제공; 미수집 입력으로 계산 완료 금지 |
| `GET` | `/api/v1/companies/{corp_code}/disclosures` | `from_date?`, `to_date?`, `report_type?`, `limit`, `offset` | 목록: `{items:[{rcept_no,report_nm,rcept_dt,rm,source_url}],...}` | 수집 전이면 `200 items=[]`와 `availability=NOT_INGESTED` |
| `GET` | `/api/v1/companies/{corp_code}/financial-statements` | `fiscal_year` 또는 `fiscal_years`, `fs_scope=CFS|OFS`, `reprt_code=11011` | 원계정 행 참조와 수집 가용성; 원 금액 문자열/단위/기간 보존 | CFS 자료 부재는 `200 availability=UNAVAILABLE`; OFS 자동 대체 금지 |

### 수집 요청·응답 예시

`POST /api/v1/companies/00126380/ingests/financial-statements`

```json
{
  "fiscal_years": [2023, 2024, 2025],
  "fs_scopes": ["CFS"],
  "reprt_code": "11011"
}
```

```json
{
  "ingest_run_id": "c86bf18e-5b54-4a94-aade-b6116f14b8c3",
  "status": "PARTIAL",
  "succeeded": [{"fiscal_year": 2025, "fs_scope": "CFS", "rcept_no": "20260310002820", "row_count": 245}],
  "failed": [{"fiscal_year": 2024, "fs_scope": "CFS", "code": "PROVIDER_TIMEOUT", "retryable": true}],
  "counts": {"requested": 3, "succeeded": 1, "failed": 2}
}
```

수집 실행 기록은 요청 기준·endpoint·응답 상태·수집시각·`response_hash`를 갖는다. 원자료 행은 `corp_code`, `rcept_no`, `reprt_code`, 사업연도, `fs_div`, `sj_div`, 원 계정 ID/명/상세, 원 금액 문자열, 기간명 및 currency를 보존한다. 외부 원 응답 전체 blob은 이용 조건 확인 전 저장하지 않는다. 구체 저장 경계는 [ADR 0009](../0009-modular-monolith-api-architecture.md) 기준안을 따른다.

## 외부 Open DART 연결

| 대상 | 외부 API/파일 | 주요 조건 | 상태 |
|---|---|---|---|
| 기업 색인 | `corpCode.xml` ZIP | `corp_code`, 법인명, 종목코드, 수정일 색인 | 표본 실호출·식별 대조 **확정** / 자동 적재 **미구현** |
| 기업개황 | `company.json` | 인증키와 `corp_code` | 표본 실호출·필드 대조 **확정** / 내부 adapter **미구현** |
| 공시검색 | `list.json` | 인증키, 기업, 기간, 공시 유형 및 페이지 조건 | 표본 실호출·접수번호 대조 **확정** / 내부 adapter **미구현** |
| 전체 재무제표 | `fnlttSinglAcntAll.json` | 인증키, 기업, 회계연도, 보고서 코드, `CFS`/`OFS`; 연간 후보는 사업보고서 코드 `11011` | 표본 실호출·원 공시 대조 **확정** / 내부 adapter **미구현** |
| 주요 재무지표 | `fnlttSinglIndx.json` | 인증키, 기업, 회계연도, 보고서 코드, 지표 코드; 2023년 3분기 이후 안내, 정답 계산 경로 아님 | **미정** |

공식 가이드: [고유번호](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019018), [기업개황](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019002), [공시검색](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019001), [전체 재무제표](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS003&apiId=2019020), [주요 재무지표](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS003&apiId=2022001). 실제 표본 검증 범위는 [Open DART 표본 실증 기록](../../dart-sample-validation.md)을 따른다.

## 데이터 처리 계약 초안

## 기능 명세 연결과 예상 결과

| 기능 명세 동작 | API 책임 | 예상 결과 | 제공처/도메인 상태 | 문서 상태 | 구현 상태 |
|---|---|---|---|---|---|
| 기업 찾기/선택 | 기업 후보 식별 및 기업개황 조회 | 후보마다 `corp_code`, 법인명, 종목코드, 기준일과 최소 표시 정보를 반환 | 무결과, 복수 후보, 식별 실패는 구분; 개인정보성 개황 항목 최소화 | **보완 필요** | **미구현 (초안)** |
| 재무 데이터가 있는 연도 선택 | 공시 목록 및 연간 재무 원자료 수집 | 사업연도·보고서·접수번호·회계범위별 가용성 후보 제공 | 제출/정정 이력은 보존; `last_reprt_at=Y`만으로 최종 숫자 선택 금지 | 선택 규칙은 [ADR 0006](../0006-annual-report-correction-selection.md) 확정 / 수집 자동화 **보완 필요** | **미구현 (초안)** |
| CFS/OFS 분석 기준 변경 | 선택한 `fs_div`로 원자료 요청 | 해당 범위 원자료만 반환해 계산 파트로 전달; 화면에 범위 표시 가능 | CFS 미제공 시 CFS 자료 부재 상태; OFS를 CFS처럼 대체하지 않음 | 범위 원칙 **확정** / 응답 계약 **보완 필요** | **미구현 (초안)** |
| 지표 상세에서 원 공시 확인 | 제출번호/원문 링크 메타데이터 전달, 위치 검색은 03 파트에 위임 | 접수번호, 보고서명·일자, 원문 참조와 원계정 원자료 계보 제공 | 자료 수집 미완료/제공처 오류와 지표 계산 상태는 분리 | **보완 필요** | **미구현 (초안)** |

Open DART 제공처는 내부 API의 사용자용 HTTP status가 아니다. 원본 응답의 `status`/`message` 및 요청 메타데이터를 수집 이력으로 보존하는 방향은 정했으나, 제공처 상태 코드의 내부 표준화·재시도 응답은 **보완 필요**다.

- 인증키는 서버 비밀 설정에서만 읽고 요청·문서·로그에 노출하지 않는다. **확정**
- 수집 이력에 제공처, 요청 조건, 기준일, 오프셋 포함 수집시각, API 상태, 엔드포인트, 원본 식별자, 응답 해시를 남기는 방향이다. 저장 형식과 실제 응답 검증은 **보완 필요**
- 재무 원자료에 원본 금액 문자열, 기간명, 당기·전기·전전기 값과 누적값, 통화·단위를 가능한 범위에서 보존한다. **보완 필요**
- `fs_div`의 CFS/OFS(회계 범위)와 `sj_div`의 BS/IS/CIS/CF/SCE(재무제표 종류)는 별도 필드로 취급한다. 한 분석·계산에서 CFS/OFS를 혼합하지 않는다. **확정**
- 정정 제출은 `report_nm`, `rcept_no`, `rcept_dt`, `rm` 등으로 추적하고 기존 원본을 덮지 않는다. **확정**
- `last_reprt_at=Y`만으로 최종 숫자를 선택하지 않는다. 선택 규칙은 [ADR 0006](../0006-annual-report-correction-selection.md)으로 **확정**; 자동화 구현은 후속
- 빈 문자열, 대시, 괄호 음수, 금액 단위 등 원응답 파싱·정규화 규칙은 실제 표본 응답 대조 후 확정한다. **보완 필요**
- 외부 오류·호출 제한·재시도·캐시·중복 적재 계약은 실제 호출 검증 후 정의한다. **미정**
- 대표자명, 주소, 법인등록번호, 사업자등록번호는 MVP 응답·로그에 포함하지 않는 기준안이다. 필요성이 별도로 입증되기 전 최소수집 원칙을 적용한다. **보완 필요**

## 미결정

| 질문 | 상태 |
|---|---|
| 기업 후보 검색 범위와 동명이인 선택 절차 | **미정** |
| 최종 사업보고서/정정본 선택 규칙 | **확정** (ADR 0006 정책); 자동 선택 코드 미구현 |
| 보존 기간, 재배포 권한, API 호출 한도 | **보완 필요** |
| 원본 응답 전체 저장 여부와 저장 형식 | **미정** |
| Open DART 제공 지표 API를 MVP에서 실제 호출할지 | **미정** |
| Open DART 금액 응답에서 독립 단위 필드 확인 및 단위 변환 | **보완 필요** |
| 기업개황의 개인/등록 식별정보 API 포함 | **보완 필요** (MVP 응답 제외 기준안) |

실증 체크리스트는 [데이터 출처 및 API 채택안](../data-source-validation.md)을 따른다.
