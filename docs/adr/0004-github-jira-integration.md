# ADR 0004: GitHub–Jira 개발 정보 연동

- 상태: 제안 — 저장소 권한 연결 전
- 작성일: 2026-12-11
- 대상: GitHub Cloud 저장소 `kimgm1018/CorpLens`와 Jira Cloud CorpLens 프로젝트 `COR`

## 맥락

실행 업무는 Jira에서 Story로 관리하고, 코드·문서는 GitHub에서 브랜치와 Pull Request(PR)로 관리한다. 현재 저장소는 GitHub Actions로 문서 검사를 수행하지만 Jira와 GitHub 개발 정보 연결은 구성되지 않았다. Jira 자격 증명은 데스크탑 로컬에 있으므로 이 저장소 작업 환경에서는 Jira REST API를 사용한 자동 이슈 생성·수정 방식을 사용할 수 없다.

## 조사 근거

- Atlassian의 공식 GitHub for Atlassian 앱은 GitHub Cloud 조직/계정과 Jira Cloud 사이트를 연결하며, Jira 업무의 개발 정보 패널에 브랜치·커밋·PR 정보를 표시한다. 연결에는 Jira 사이트 관리자 및 GitHub 조직 소유자 권한이 필요하다. [연결 가이드](https://support.atlassian.com/jira-cloud-administration/docs/integrate-with-github)
- 브랜치명, 커밋 메시지 또는 PR 제목에 Jira 업무 키를 포함해야 자동 연결된다. GitHub Actions 실행/배포 연결은 연동된 커밋의 키에 의해 표시될 수 있다. [개발 정보 연결 가이드](https://support.atlassian.com/jira-cloud-administration/docs/use-the-github-for-jira-app)
- 앱은 개발 정보 권한에 읽기·쓰기·관리 권한을 요구하고, GitHub 권한에는 저장소 코드·이슈·PR·배포 등에 대한 권한이 포함될 수 있다. Rovo에서 GitHub 데이터를 검색 가능하게 할지 연결 과정에서 선택할 수 있다. 따라서 설치 범위를 CorpLens 저장소로 제한하고 Rovo 연결은 끈다. [앱 권한 명세](https://support.atlassian.com/jira-cloud-administration/docs/permissions-required-for-github-for-jira/)

## 결정 제안

1. Jira Cloud의 공식 **GitHub for Atlassian** 앱으로 GitHub–Jira 개발 정보를 연결한다. 자체 GitHub Action, 개인 액세스 토큰 또는 Jira API 토큰을 사용해 이슈를 자동 생성·변경하지 않는다.
2. GitHub 앱 설치 권한은 `kimgm1018/CorpLens` 저장소 하나로 제한한다. 조직 전체 저장소 접근은 선택하지 않는다. GitHub 계정 선택 화면이 개인 계정 저장소에 대한 단일 저장소 범위를 지원하지 않으면 설치를 진행하지 않고 대안 검토를 요청한다.
3. Jira 연결 시 GitHub 데이터의 Atlassian Rovo 검색 사용은 비활성화한다. CI/CD 파이프라인에서 Jira 상태 전환이나 배포 등록을 자동으로 수행하는 Jira Automation은 별도 결정 전까지 설정하지 않는다.
4. Jira는 실행 업무의 원본 시스템으로 유지한다. GitHub Issues는 자동 동기화되지 않는다. GitHub Issue 템플릿은 외부/임시 요청 수집용으로 유지하고, 실행할 항목은 검토 후 Jira Story에 등록한다.
5. Jira 이슈 키를 세 위치에 일관되게 사용해 개발 정보를 연결한다.
   - 브랜치: `COR-<번호>-<간단한-kebab-case-설명>`
   - 커밋: `COR-<번호>: <변경 요약>`
   - PR 제목: `COR-<번호> <변경 요약>`
6. Jira 이슈 상태는 사람이 Jira에서 관리한다. PR 열기/병합에 따른 상태 자동 전환은 사용하지 않는다.

## 권한 승인 절차

앱 권한 부여는 이 문서 검토 후 사용자가 명시적으로 확인한 다음 진행한다. 연결 화면에서는 다음을 확인한다.

- 요청되는 GitHub 권한과 Atlassian Jira 개발정보 권한을 앱 설치 화면에서 검토한다.
- `Only select repositories`를 선택하고 `CorpLens`만 허용한다.
- Rovo GitHub 검색 사용은 끈다.
- 앱 설치와 연결을 완료한 뒤 GitHub 앱 설치 범위, Jira의 연결 조직/계정, 저장소 목록을 읽어 확인한다.
- 설치 화면이 예상 범위보다 넓은 저장소·Rovo·보안·워크플로/배포 접근을 강제하거나 개인 계정의 단일 저장소 선택을 제공하지 않으면 설치를 중단한다.

## 검증 및 완료 조건

1. Jira의 `COR` 프로젝트 설정에서 GitHub 개발 정보 제공자가 연결된 것으로 확인된다.
2. Jira의 앱 관리와 GitHub 설치 설정에서 연결 주체가 CorpLens 하나의 저장소로 제한된 것을 확인한다.
3. Rovo 접근이 비활성화된 상태를 확인한다.
4. 작업 브랜치·커밋·PR을 Jira Story 키에 연결하고, 해당 Jira Story의 개발 정보 패널에 나타나는지 검증한다.
5. Jira 이슈 내용/상태가 앱이나 GitHub Actions에 의해 자동 변경되지 않는 것을 확인한다.

## 결과와 미결정

- 연결 후 Jira 이슈에서 개발 진행 흔적을 따라갈 수 있다. 이 연동 자체는 Jira 이슈 CRUD 동기화나 상태 전환 자동화를 제공하는 것으로 취급하지 않는다.
- Atlassian 앱 권한은 연결 사용자에게 넓은 GitHub 권한을 요청할 수 있으므로 실제 승인 화면의 범위를 이 ADR의 단일 저장소 목표와 대조해야 한다.
- GitHub 계정이 개인 저장소 형태를 단일 저장소 권한으로 연결할 수 있는지, 연결 후 과거 개발 이력 backfill 범위, 저장/전송 기간은 실제 설치 화면과 Atlassian 정책에서 확인한다.
- 앱 설치·OAuth 권한 승인 및 실제 개발 패널 검증은 아직 수행하지 않았다. 이를 완료한 뒤 새 ADR 또는 이 ADR의 결정 상태를 갱신한다.

## 참고 자료

- Atlassian, [Connect GitHub Cloud to Jira](https://support.atlassian.com/jira-cloud-administration/docs/integrate-with-github)
- Atlassian, [Link GitHub development information to Jira work items](https://support.atlassian.com/jira-cloud-administration/docs/use-the-github-for-jira-app)
- Atlassian, [Permissions required for GitHub for Atlassian](https://support.atlassian.com/jira-cloud-administration/docs/permissions-required-for-github-for-jira/)
- CorpLens, [Jira 자격 증명과 스프린트 운영 ADR 0002](0002-jira-credentials-and-sprint-workflow.md)
