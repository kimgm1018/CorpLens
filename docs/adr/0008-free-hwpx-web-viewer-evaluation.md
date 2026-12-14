# ADR 0008: 무료 HWPX 웹 열람 라이브러리 검토

- 상태: 제안 (라이브러리 최종 채택 미정)
- 작성일: 2026-12-14
- 대체 관계: 없음

## 맥락

CorpLens는 `korean-report-hwpx`를 이용해 편집 가능한 HWPX 보고서 초안을 생성하는 방향을 채택했다. 보고서를 웹 화면에서 읽을 수 있도록 할 때, 별도 비용 없이 상용 웹 서비스에 통합할 수 있는 HWPX 렌더러가 있는지 확인했다. 우선 요구는 읽기 전용 열람이며 편집 기능은 현재 범위가 아니다.

## 결정

1. **읽기 전용 웹 열람 후보로 `rhwp`를 우선 검증한다.** 공개 저장소는 HWPX 파싱과 브라우저 WebAssembly 렌더링 기능, MIT 라이선스를 안내한다. [rhwp](https://github.com/edwardkim/rhwp)
2. 현재는 조사 단계의 후보 선정이며 CorpLens 제품의 최종 렌더러로 채택한 것은 아니다. 실제 보고서 샘플로 표·차트·글꼴·각주·페이지 나눔·수치 표시를 검증한 뒤 채택 여부를 결정한다.
3. `ClassingHWP`는 Apache 2.0에 Commons Clause를 추가한 라이선스로, 유료·광고 서비스에서 별도 협의가 필요하다고 명시하므로 무료 상용 웹서비스 후보에서는 제외한다. [ClassingHWP 라이선스](https://github.com/ClassingHWP/classinghwp#라이선스)
4. 한컴오피스 뷰어는 개인 비상업적 이용을 무료로 허용하지만, 기업·단체 이용 또는 재배포에는 한컴의 사전 서면 승인이 필요하다. 따라서 웹서비스에 무료 내장할 수 있는 SDK로 보지 않는다. [한컴 뷰어 사용권](https://www2.hancom.com/product/office/officeViewer)
5. 한컴 한글 SDK는 HWP/HWPX 뷰잉·변환 기능을 제공하나 구매형 SDK로 안내되어 있어 무료 라이브러리 목록에는 넣지 않는다. [한글 SDK](https://www.hancomoffice.com/product/sdk/hwpSdk)

## 결과

- 무료·MIT 기반의 브라우저 HWPX 열람 후보를 확인했다. 비용과 라이선스 측면에서는 rhwp가 우선 검증할 후보지만, 조판 호환성과 운영 안정성은 아직 검증되지 않았다.
- 보고서 생성물은 HWPX 원본으로 유지한다. 웹 뷰어는 열람 표현 계층으로만 취급하며, 뷰어가 문서 내용을 수정하거나 재저장하는 흐름은 이번 결정에 포함하지 않는다.
- rhwp 적용 전 샘플 회귀 검토 및 사용된 폰트·렌더링 리소스의 라이선스 확인이 필요하다. 주 프로젝트의 MIT 라이선스만으로 번들 자산의 라이선스까지 결정되는 것은 아니다.
- 기존 문서에서 채택한 HWPX 생성기 `korean-report-hwpx`와 이 ADR의 웹 열람기는 서로 다른 역할이다.

## 참고

- [rhwp 저장소](https://github.com/edwardkim/rhwp) — HWP/HWPX 브라우저 렌더링 및 MIT 라이선스 안내.
- [ClassingHWP 저장소](https://github.com/ClassingHWP/classinghwp) — 브라우저 렌더러와 Commons Clause 조건.
- [한컴오피스 뷰어 사용권](https://www2.hancom.com/product/office/officeViewer) — 개인 비상업적 이용 및 기업·단체 재배포 승인 조건.
- [한컴 한글 SDK](https://www.hancomoffice.com/product/sdk/hwpSdk) — HWP/HWPX 보기·생성·변환 SDK.
