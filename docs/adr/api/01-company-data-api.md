# 기업·외부 데이터 수집 API

- 상태: 초안
- 적용 범위: 기업 식별과 Open DART 자료 수집
- 외부 명세 상태: Open DART 공식 가이드 대조 완료, 실제 호출·응답 검증 전
- 내부 API 경로/메서드: **미정**

## API 목록

| API | 목적 | 입력 초안 | 출력 초안 | 상태 |
|---|---|---|---|---|
| 기업 후보 식별 | 종목코드로 후보를 찾고 내부 기준 `corp_code`를 확인. 이름 검색은 보완 대상 | 종목코드, 선택적 이름 검색어 | `corp_code`, 법인명, 종목코드, 기준일 | **보완 필요** |
| 기업개황 조회 | 기업 식별·표시와 업종·결산월 후보 제공 | `corp_code` | 기업명, 종목코드, 법인구분, 업종코드, 설립일, 결산월 등 | **보완 필요** |
| 공시 목록 수집 | Open DART 목록을 수집·보존해 내부 검색에 제공 | `corp_code`, 기간, 공시/상세 유형, 페이지 조건 | `report_nm`, `rcept_no`, `rcept_dt`, `rm`, 원문 URL(`rcpNo={rcept_no}`), 페이지 정보 | **보완 필요** |
| 재무 원자료 수집 | MVP 최근 확정 연간 재무제표 후보 수집. 분기/반기는 후속 | `corp_code`, 회계연도, `reprt_code=11011`, `fs_div=CFS/OFS` | `corp_code`, `rcept_no`, `reprt_code`, `bsns_year`, `fs_div`, `sj_div`, `sj_nm`, `account_id`, `account_nm`, `account_detail`, `thstrm_nm/amount`, `frmtrm_nm/amount`, `bfefrmtrm_nm/amount`, `thstrm_add_amount`, `frmtrm_add_amount`, `currency`; 단위 필드 검증 필요 | **보완 필요** |
| 제공처 재무지표 조회 | 자체 계산 결과와 제한적으로 교차 확인. 정답 경로 아님 | `corp_code`, 회계연도, 보고서 코드, `idx_code` | `idx_code`, `idx_nm`, `idx_val` | **미정** |

## 외부 Open DART 연결

| 대상 | 외부 API/파일 | 주요 조건 | 상태 |
|---|---|---|---|
| 기업 색인 | `corpCode.xml` ZIP | `corp_code`, 법인명, 종목코드, 수정일 색인 | **보완 필요** |
| 기업개황 | `company.json` | 인증키와 `corp_code` | **보완 필요** |
| 공시검색 | `list.json` | 인증키, 기업, 기간, 공시 유형 및 페이지 조건 | **보완 필요** |
| 전체 재무제표 | `fnlttSinglAcntAll.json` | 인증키, 기업, 회계연도, 보고서 코드, `CFS`/`OFS`; 연간 후보는 사업보고서 코드 `11011` | **보완 필요** |
| 주요 재무지표 | `fnlttSinglIndx.json` | 인증키, 기업, 회계연도, 보고서 코드, 지표 코드; 2023년 3분기 이후 안내, 정답 계산 경로 아님 | **미정** |

공식 가이드: [고유번호](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019018), [기업개황](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019002), [공시검색](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS001&apiId=2019001), [전체 재무제표](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS003&apiId=2019020), [주요 재무지표](https://opendart.fss.or.kr/guide/detail.do?apiGrpCd=DS003&apiId=2022001).

## 데이터 처리 계약 초안

- 인증키는 서버 비밀 설정에서만 읽고 요청·문서·로그에 노출하지 않는다. **확정**
- 수집 이력에 제공처, 요청 조건, 기준일, 오프셋 포함 수집시각, API 상태, 엔드포인트, 원본 식별자, 응답 해시를 남기는 방향이다. 저장 형식과 실제 응답 검증은 **보완 필요**
- 재무 원자료에 원본 금액 문자열, 기간명, 당기·전기·전전기 값과 누적값, 통화·단위를 가능한 범위에서 보존한다. **보완 필요**
- `fs_div`의 CFS/OFS(회계 범위)와 `sj_div`의 BS/IS/CIS/CF/SCE(재무제표 종류)는 별도 필드로 취급한다. 한 분석·계산에서 CFS/OFS를 혼합하지 않는다. **확정**
- 정정 제출은 `report_nm`, `rcept_no`, `rcept_dt`, `rm` 등으로 추적하고 기존 원본을 덮지 않는다. **확정**
- `last_reprt_at=Y`만으로 최종 숫자를 선택하지 않는다. 선택 규칙은 **보완 필요**
- 빈 문자열, 대시, 괄호 음수, 금액 단위 등 원응답 파싱·정규화 규칙은 실제 표본 응답 대조 후 확정한다. **보완 필요**
- 외부 오류·호출 제한·재시도·캐시·중복 적재 계약은 실제 호출 검증 후 정의한다. **미정**
- 대표자명, 주소, 법인등록번호, 사업자등록번호의 응답·로그 포함 여부는 데이터 최소화와 필요성을 검토한 뒤 정한다. **미정**

## 미결정

| 질문 | 상태 |
|---|---|
| 기업 후보 검색 범위와 동명이인 선택 절차 | **미정** |
| 최종 사업보고서/정정본 선택 규칙 | **보완 필요** |
| 보존 기간, 재배포 권한, API 호출 한도 | **보완 필요** |
| 원본 응답 전체 저장 여부와 저장 형식 | **미정** |
| Open DART 제공 지표 API를 MVP에서 실제 호출할지 | **미정** |
| Open DART 금액 응답에서 독립 단위 필드 확인 및 단위 변환 | **보완 필요** |
| 기업개황의 개인/등록 식별정보 반환·로그 최소화 범위 | **미정** |

실증 체크리스트는 [데이터 출처 및 API 채택안](../data-source-validation.md)을 따른다.
