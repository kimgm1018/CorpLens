# 저장소 자동화 운영 계획

## 현재 저장소에서 동작하는 자동화

- GitHub Actions의 Repository checks가 푸시와 Pull Request 때 필수 프로젝트 문서와 ADR 파일명을 확인한다.
- Issue 템플릿으로 기능 제안과 버그 보고에 필요한 정보를 모은다.
- Pull Request 템플릿으로 변경 목적과 검증 결과를 기록한다.

## 작업 흐름

1. 실행 업무의 원본은 Jira `COR` Story로 관리한다. GitHub Issue 템플릿은 외부/임시 요청 수집용이며 Jira와 자동 동기화되지 않는다.
2. Jira–GitHub 개발 정보 연동이 활성화되면 브랜치명·커밋 메시지·PR 제목에 Jira 업무 키를 넣고 PR에서 해당 Story를 연결한다.
3. Actions 확인이 통과한 뒤 리뷰와 병합을 진행한다.
4. 지표 산식, 데이터 제공처, 권한 정책처럼 이후 기능에 영향을 주는 결정은 ADR로 기록한다.

## 후속 자동화 후보

| 자동화 | 목적 | 상태 |
|---|---|---|
| 문서·ADR 기본 검증 | 필수 문서와 ADR 파일 규칙 확인 | 구현 |
| Issue 및 PR 템플릿 | 작업 입력 품질을 일정하게 유지 | 구현 |
| 코드 포맷·테스트 CI | 애플리케이션 코드 변경 자동 검증 | 코드와 테스트 명령 확정 후 구성 |
| Jira 개발 정보 연동 | Jira Story에 GitHub 브랜치·커밋·PR 표시 | 공식 GitHub for Atlassian 앱을 검토했고, 단일 저장소 권한 승인 및 설치 검증 대기 |
| 배포 자동화 | 승인된 변경의 환경별 배포 | 인프라와 배포 승인 기준 확정 후 구성 |

Jira 업무·스프린트 운영 기준은 [ADR 0002](adr/0002-jira-credentials-and-sprint-workflow.md), GitHub 개발 정보 연결 제안은 [ADR 0004](adr/0004-github-jira-integration.md)에 기록한다. GitHub–Jira 앱은 아직 설치·연결되지 않았고 코드 CI·배포 자동화도 설정되지 않았다. 이 문서의 연동 절차는 앱 설치 및 검증 전까지 계획이다.
