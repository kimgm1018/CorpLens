# CorpLens

기업 정보를 모아 정량 지표와 근거 자료를 검토하고, 분석 결과를 보고서로 정리하는 기업 분석 자동화 프로젝트입니다.

## 목표

- 공개·연계 데이터의 출처를 추적할 수 있게 수집한다.
- 재무·기업 분석 지표는 검증 가능한 공식과 기준에 따라 계산한다.
- AI는 근거 자료 요약과 문서 작성에 활용하고, 계산 결과나 출처가 불명확한 사실을 만들어내지 않는다.
- 분석 결과를 검토 가능한 형태로 제공하고, 이후 Notion·한글·Word 등으로 내보내는 방안을 검토한다.

## 범위

초기 제품 범위는 기업 정보 조회, 정량 지표 산출, 근거 기반 설명과 보고서 생성으로 구체화합니다. 데이터 제공처별 이용 조건과 실제 제공 필드는 구현 전에 확인합니다. 특정 상용 서비스의 기능이나 분석 기준을 그대로 복제한다고 가정하지 않습니다.

## 프로젝트 문서

- [에이전트 작업 규칙](AGENTS.md)
- [자동화 운영 계획](docs/automation.md)
- [ADR 0001: 분석 근거와 계산 책임](docs/adr/0001-analysis-evidence-and-calculation-boundary.md)
- [ADR 0003: 기업 분석 정량지표 채택](docs/adr/0003-corporate-analysis-metric-set.md)
- [ADR 0004: GitHub–Jira 개발 정보 연동](docs/adr/0004-github-jira-integration.md) — 앱 권한 승인 및 설치 검증 전 제안
- [4주 MVP 요구사항](docs/mvp-scope.md)
- [데이터 실증 계획 및 기록 양식](docs/data-source-validation.md)
- [채택 재무지표 및 산식·검증 기준](docs/financial-metrics.md)
- [한국어 HWPX 보고서 생성 연동](docs/report-generation.md)
- [파트별 API 명세 초안](docs/adr/api/README.md) — 구현 전 논리 계약이며 확정되지 않은 항목을 상태 태그로 표시합니다.
- [ADR 0009: MVP 내부 API와 백엔드 구조](docs/adr/0009-modular-monolith-api-architecture.md) — Spring Boot 모듈형 모놀리스, 모듈 책임, 실행·저장·검증 기준
- [ADR 0010: MVP 재무지표 검증 게이트](docs/adr/0010-mvp-financial-metric-validation-gates.md) — 표본 검증 상태와 지표별 제공 조건
- [ADR 0011: 데이터베이스 ERD와 영속성 경계](docs/adr/0011-database-erd-and-persistence-boundaries.md) — 분석/snapshot 분리와 도메인 테이블 제안 (**검토용 초안**)
- [Swagger UI 사용 안내](docs/swagger-api-guide.md) — 현재 구현된 API의 예시와 호출 방법, 계약 초안과의 구분

## 백엔드 로컬 실행

요구 사항: JDK 21, Docker Compose.

```bash
docker compose --env-file .env.example up --build
```

로컬 주소:

- API 정보: `http://localhost:8080/api/v1/system/info`
- OpenAPI JSON: `http://localhost:8080/v3/api-docs`
- Swagger UI: `http://localhost:8080/swagger-ui.html`
- Liveness: `http://localhost:8080/actuator/health/liveness`
- Readiness: `http://localhost:8080/actuator/health/readiness`

Compose는 PostgreSQL 포트를 로컬 loopback에만 바인딩하고 개발용 데이터베이스 비밀번호를 사용합니다. 운영 환경에는 이 구성을 사용하지 말고 별도 비밀 설정과 배포 구성을 적용해야 합니다.

## 시작 상태

지표 집합과 기본 산식은 ADR 0003에서 채택했습니다. 실제 표본의 원계정 매핑, 계산 검산, 데이터 이용 조건 확인은 구현 전 검증 과제로 남아 있습니다. 기술 스택과 API 저장 계약 등 다른 미정 설계는 별도 문서에서 관리합니다.
