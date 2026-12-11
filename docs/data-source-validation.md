# 데이터 출처 및 API 채택안

- 상태: Open DART 공식 API 호출 및 표본 3곳의 2023~2025 핵심 계정 대조 완료. 운영 연동 구현·추가 지표·이용조건 검토는 보완 필요
- 기준일: 2026-12-11
- 제품 MVP 표본: 국내 상장 비금융 제조기업 1~2곳, 확정 연간 재무제표 최대 3개년
- API 검증 표본: 삼성전자·현대자동차·대성하이텍 3곳. 규모별 데이터 구조를 비교하는 검증 표본이며 제품 표본 수 결정을 대체하지 않음
- 기본 회계 범위: 연결재무제표(CFS). 별도재무제표(OFS)는 법인 단독 분석을 위한 보조 결과로 구분 제공
- 여기서 ‘채택’은 MVP의 수집 경로로 선택했다는 뜻이며 실호출 완료를 뜻하지 않는다.

## 1. MVP에서 사용할 출처

| 순위 | 출처/API | 얻을 정보와 용도 | 상태 |
|---|---|---|---|
| 필수 | Open DART 고유번호 파일(corpCode.xml ZIP) | corp_code, 법인명, 종목코드 연결 | 채택 |
| 필수 | Open DART 기업개황(company.json) | 정식명칭, 종목코드, 법인구분, 대표자, 업종코드, 설립일, 결산월 | 채택 |
| 필수 | Open DART 공시검색(list.json) | 사업보고서 목록, 접수번호, 접수일, 정정 여부 및 원문 연결 | 채택 |
| 필수 | Open DART 전체 재무제표(fnlttSinglAcntAll.json) | 원계정 기반 지표 계산 입력 | 채택 |
| 참고 | Open DART 주요 재무지표(fnlttSinglIndx.json) | 계산 엔진 결과의 교차 확인 | 참고 전용, 정답 경로 아님 |
| 조건부 | 한국은행 기업경영분석/ECOS | 업종·규모별 비교 통계 | 통계표·모집단 정합 확인 후 사용 |
| 후속 | KRX Open API | 상장·시장 데이터가 필요해질 때 검토 | MVP 제외 |
| 계약 전제 | NICE 등 신용정보회사 | 신용점수·등급 등 계약 데이터 | 공개 API가 있다고 가정하지 않음 |
| 별도 범위 | 사용자 제출·동의받은 비공개 재무자료 | 비상장/중소기업 분석 확장 | MVP 제외 |

Open DART의 재무정보는 XBRL 정기보고서를 제출한 상장회사와 사업보고서 제출대상이며 IFRS를 적용하는 주요 비상장회사 범위다. 일반 비상장 중소기업 전체를 조회할 수 있는 API라고 설명하지 않는다. DART는 공시의무자가 작성한 자료의 정확성·완전성을 보증하지 않으므로 원 공시와 대조한다.

## 2. Open DART 요청·응답 명세

인증키는 서버 비밀 설정에서만 읽는다. 키 값은 코드, 문서, 로그, 브라우저 코드, Git에 넣지 않는다.

### 기업 식별

- 고유번호 파일: [공식 가이드](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019018). corp_code, corp_name, stock_code, modify_date를 색인한다. 종목코드로 회사 후보를 찾은 뒤 corp_code를 내부 기준 키로 사용한다.
- 기업개황: GET https://opendart.fss.or.kr/api/company.json
- 요청: crtfc_key, corp_code
- 주요 응답: corp_code, corp_name, corp_name_eng, stock_name, stock_code, ceo_nm, corp_cls, jurir_no, bizr_no, adres, induty_code, est_dt, acc_mt
- 목적: 기업 식별과 표시, 업종 후보, 결산월 확인. 신용도 지표로 해석하지 않는다.
- [기업개황 가이드](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019002)

### 공시 검색 및 정정 추적

- GET https://opendart.fss.or.kr/api/list.json
- 요청: crtfc_key 필수. corp_code, bgn_de, end_de, 공시유형, 상세유형 등을 지정한다.
- 주요 응답: corp_cls, corp_name, corp_code, stock_code, report_nm, rcept_no, flr_nm, rcept_dt, rm 및 페이지 정보
- 전체 정기공시 이력에서 같은 기업·회계연도·보고서 유형·재무범위의 유효 제출본을 추적한다. 철회 및 정정 범위를 확인하고 재무 API `rcept_no`와 맞춘다. `last_reprt_at=Y`는 이력 조회·선정 절차를 대체하지 않는다. 상세 규칙은 [ADR 0006](adr/0006-annual-report-correction-selection.md)에 둔다.
- 원문 URL: https://dart.fss.or.kr/dsaf001/main.do?rcpNo={rcept_no}
- [공시검색 가이드](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019001)

### 원재무제표

- GET https://opendart.fss.or.kr/api/fnlttSinglAcntAll.json
- 요청: crtfc_key, corp_code, bsns_year, reprt_code, fs_div
- 연간 MVP 요청: reprt_code=11011(사업보고서). 11013=1분기, 11012=반기, 11014=3분기. fs_div=CFS는 연결, OFS는 별도 재무제표다. 두 범위 결과를 구분하고 한 분석 내에서 혼합하지 않는다.
- CorpLens 기본 분석 범위는 CFS다. OFS를 함께 조회하거나 선택해 보여줄 때는 별도 기준임을 명시한다. CFS가 없거나 조회되지 않는 경우 OFS를 연결 기준인 것처럼 조용히 대체하지 않고, 범위와 조회 상태를 표시한다. **확정**
- 주요 응답:

| 필드 | 의미 |
|---|---|
| rcept_no, reprt_code, bsns_year, corp_code | 원 공시, 보고서, 회계연도, 기업 |
| sj_div, sj_nm | 재무제표 구분·이름: BS, IS, CIS, CF, SCE 등 |
| account_id, account_nm, account_detail | XBRL 표준 계정 ID, 계정명, 계정 상세 |
| thstrm_nm, thstrm_amount | 당기 기간·금액 |
| frmtrm_nm, frmtrm_amount | 전기 기간·금액 |
| bfefrmtrm_nm, bfefrmtrm_amount | 전전기 기간·금액(사업보고서 제공 시) |
| thstrm_add_amount, frmtrm_add_amount | 당기·전기 누적금액 |
| currency | 통화 단위 |

분·반기 손익계산서의 thstrm_amount는 3개월 금액일 수 있다. 연간값과 혼동하지 말고 연간 사업보고서 데이터를 MVP 성장률 입력으로 우선 검토한다. 원본 계정 ID가 없거나 회사별 계정명이 다른 경우 이름만으로 자동 합산·매핑하지 않는다.
- [전체 재무제표 가이드](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS003&apiId=2019020)

### 제공처 재무지표 교차 확인

- GET https://opendart.fss.or.kr/api/fnlttSinglIndx.json
- 요청: crtfc_key, corp_code, bsns_year, reprt_code, idx_code
- 응답: idx_code, idx_nm, idx_val
- API 가이드상 2023년 3분기 이후 데이터다. 기간과 산식의 범위가 제한되므로 원재무제표에서 계산한 결과의 정답으로 쓰지 않는다.
- [주요 재무지표 가이드](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS003&apiId=2022001)

## 3. 지표 계산에 필요한 원계정

아래는 개념 입력이다. 실제 account_id, 계정명, 재무제표 위치는 표본 조회 뒤 검토·승인한다.

| 지표 후보 | 원계정 개념 |
|---|---|
| 유동비율 | 유동자산, 유동부채 |
| 부채비율 | 부채총계, 자본총계 |
| 매출액영업이익률 | 매출액, 영업이익 |
| 매출액증가율 | 당기·전기 매출액 |
| 총자산증가율 | 당기·전기 자산총계 |
| 이자보상비율(후속) | 영업이익, 이자비용 및 관련 주석 |
| 현금흐름보상비율(후속) | 영업활동 현금흐름 및 차입·이자 계정 |

누락값은 0으로 채우지 않는다. 유사한 계정 자동 합산, 연결·별도 혼용, 추정 보완은 하지 않는다. 확인이 안 되면 미제공 또는 매핑 보류다.

## 4. 벤치마크와 비공개 기업 데이터

한국은행 기업경영분석은 업종·규모별 기업 통계를 제공하는 비교 기준 후보다. [기업경영분석 간행물](https://www.bok.or.kr/portal/main/contents.do?menuNo=200455)에서 기준연도와 통계 정의를 확인한다. ECOS API 자동 연계는 통계표/시계열 코드와 모집단·KSIC 세분류·기업규모·기간·회계범위·집계 방식이 표본과 비교 가능한지 확인한 뒤 진행한다. 확인 전에는 비교를 표시하지 않는다. 벤치마크는 승인/거절 기준이 아니다.

사업자 등록상 영업 상태 API는 식별·상태 확인용이지 매출·재무·신용 데이터가 아니다. 비공개 기업 분석은 사용자가 제공하거나 동의한 파일 또는 계약된 공급처를 별도 경로로 설계한다. NICE 점수, 비공개 거래·연체 데이터는 공개 자료에서 추정하지 않는다.

## 5. 보존·정정 규칙

1. 요청 조건, 수집 시각(오프셋 포함), API 상태, 엔드포인트, 원본 식별자와 응답 해시를 기록한다.
2. 원본 금액 문자열과 파싱 숫자, 통화·단위·부호·빈 값 표기를 보존한다.
3. corp_code, rcept_no, 연도, 보고서 코드, CFS/OFS, account_id를 재조회 키로 보존한다.
4. [ADR 0006](adr/0006-annual-report-correction-selection.md)에 따라 정정 제출과 선택 접수번호를 추적한다. 기존 원본을 덮지 않고 버전 관계를 보존하며, 전기 비교값 불일치는 표시한다.
5. 호출한도·보존·재배포 조건은 출시 전에 공식 이용조건으로 확인한다. 확인하지 않은 한도 수치를 고정하지 않는다.
6. 비밀키와 불필요한 개인정보는 저장소, 로그, 문서, 테스트 샘플에 넣지 않는다.

## 6. 실제 API 실증 체크리스트

표본 3곳의 2025년 사업보고서에 대해 아래 API 경로와 핵심 재무 항목을 실제 확인했다. 재현 절차와 대조 결과는 [Open DART 표본 실증 기록](dart-sample-validation.md)에 둔다. 운영용 수집·저장 코드는 아직 구현되지 않았다.

- [x] 로컬 비밀 설정에서 DART 키를 읽고, 키 값을 출력·기록하지 않음
- [x] corpCode 파일에서 세 표본의 corp_code와 종목코드 확인
- [x] company.json 결과의 법인명·종목코드·결산월 대조
- [x] list.json에서 2025년 사업보고서 접수번호 확인, 조회기간 내 별도 정정 사업보고서 후보 여부 점검
- [x] fnlttSinglAcntAll.json에서 2025 연간 CFS/OFS 응답과 접수번호·계정 확인
- [x] document.xml로 받은 원 공시 문서의 주요 재무 항목·금액·부호를 API 응답과 대조
- [x] 세 표본의 2023~2025 CFS 핵심 7개 계정 및 전기 비교값을 원문 대조하고 매출액증가율·총자산증가율·매출액영업이익률·유동비율·부채비율 산식 실증
- [ ] 차입금의존도 구성 계정 및 이자비용 주석 매핑
- [x] 정정본 선택 정책을 현대차 정정 사례로 확인하고 ADR 0006에 기록 (자동화 구현은 미완료)
- [ ] 이용조건·호출한도·재배포 조건 확인
- [ ] ECOS 비교를 쓰면 모집단·분류·기간·단위·시계열 식별자 정합 검증

관련 문서: [MVP 요구사항](mvp-scope.md), [재무지표 명세와 검증 기준](financial-metrics.md), [ADR 0001](adr/0001-analysis-evidence-and-calculation-boundary.md).
