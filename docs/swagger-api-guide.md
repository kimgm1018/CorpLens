# Swagger UI와 API 사용 안내

- 상태: 로컬 개발 안내
- 기준: Spring Boot 백엔드 골격
- 구현 여부: Swagger 연결과 API 문서 기준은 구현됨. 실제 제품 API는 아직 대부분 미구현

## 로컬에서 열기

JDK 21과 Docker Compose를 준비하고, 저장소 루트에서 실행한다.

```bash
docker compose --env-file .env.example up --build
```

실행 후 브라우저에서 다음 주소를 연다.

| 목적 | 주소 |
|---|---|
| Swagger UI | <http://localhost:8080/swagger-ui.html> |
| OpenAPI JSON | <http://localhost:8080/v3/api-docs> |
| API 서비스 정보 | <http://localhost:8080/api/v1/system/info> |

Swagger UI는 Springdoc이 애플리케이션의 실제 Controller와 OpenAPI 어노테이션에서 생성한다. 현재 UI에 나타나는 경로만 이 백엔드에서 실행할 수 있다. API 설계 문서에만 있고 Controller가 아직 없는 기능은 Swagger에 실행 가능한 경로로 나타나지 않는다.

## 현재 구현된 API 호출 예시

### 서비스 정보

`GET /api/v1/system/info`는 인증 없이 서비스 이름, API 버전, 서버 시각을 반환한다.

```bash
curl --include http://localhost:8080/api/v1/system/info
```

예상 응답:

```http
HTTP/1.1 200
Content-Type: application/json
```

```json
{
  "service": "corplens-api",
  "apiVersion": "v1",
  "serverTime": "2026-12-17T10:30:00Z"
}
```

Swagger UI에서도 `System` 그룹을 열고 `GET /api/v1/system/info` → **Try it out** → **Execute**를 선택하면 같은 응답을 확인할 수 있다. 시간은 호출 시점에 따라 달라진다.

## 제품 API 예시와 사용법

현재 제품 API 경로별 요청·응답·오류 정책의 기준은 [파트별 API 명세](adr/api/README.md)와 연결된 문서다. 기업 수집, 인증, 재무 계산, 분석, 근거, Agent 작업, 보고서 API는 계약 초안에 정의되어 있지만 Controller 구현 전에는 Swagger에서 호출할 수 없다.

새 엔드포인트를 구현할 때는 Controller에 Springdoc 어노테이션을 추가해 다음 내용을 Swagger에 함께 노출한다.

- 한글 요약과 동작 설명
- 인증·CSRF·필수 헤더 등 호출 전제
- 성공 응답과 대표적인 오류 응답
- 개인정보·실제 API 키가 포함되지 않은 유효한 예시 요청/응답
- 비동기 작업이면 접수 응답과 후속 상태 조회 방법

API 동작 및 도메인 정책의 기준 문서는 파트별 명세로 유지한다. 어노테이션 예시가 Markdown 계약과 달라지면 구현 전 계약을 먼저 맞춘다. 도메인 정책·산식·보안 흐름을 Swagger 예시에만 새로 결정하지 않는다.

## 새 API 문서화 패턴

```java
@Operation(
    summary = "기업 정보 조회",
    description = "세션 인증이 필요한지, 조회 조건과 자료 가용성을 설명합니다.",
    responses = {
        @ApiResponse(responseCode = "200", description = "조회 성공",
            content = @Content(examples = @ExampleObject(value = "{ ... }"))),
        @ApiResponse(responseCode = "404", description = "기업을 찾을 수 없음",
            content = @Content(schema = @Schema(implementation = ProblemDetail.class)))
    })
```

예시 데이터는 재현 가능한 가짜 값 또는 공개 표본만 사용한다. 비밀키, 세션 토큰, 비밀번호, 실제 사용자 정보를 예시나 로그에 넣지 않는다. 등록된 API 오류는 `ProblemDetail`의 `code`, `requestId` 확장 필드를 설명하고, 금융 데이터 미수집·미매핑 같은 업무 상태와 HTTP 오류를 구별한다.

## 상태 확인

| 범위 | 현재 상태 |
|---|---|
| Swagger UI/OpenAPI JSON 제공 | 구현됨 (`springdoc-openapi-starter-webmvc-ui`) |
| `GET /api/v1/system/info` | 구현됨, 응답 예시와 설명 포함 |
| 제품 API 계약과 정적 예시 | 파트별 Markdown 초안에 있음 |
| 제품 API Controller 및 Swagger의 실행 예시 | 미구현; 각 API 구현 시 명세와 함께 추가 |
| Swagger 인증 쿠키/CSRF 상호작용 | 인증 구현 전이므로 미구현 |
