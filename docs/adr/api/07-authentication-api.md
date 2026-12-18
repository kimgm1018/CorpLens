# 사용자 인증 API

- 상태: 보완 필요
- 적용 범위: 서비스 계정 가입, 로그인, 로그아웃, 현재 인증 사용자 확인
- 인증 API 기능 범위: **확정**
- 사용자 식별자: 서버가 발급하는 UUID 사용 **확정**
- 세션 만료: 마지막 인증 활동 기준 유휴 10분, refresh 없음 (v1 기본안)
- 인증 구현: 서버측 opaque session + HttpOnly cookie + CSRF (v1 기본안)

세부 요청·응답과 보안 조건은 아래 내부 v1 계약 기준안을 따른다. 실행 가능한 인증 라우트는 아직 구현되지 않았다.

## API 목록

| API | v1 경로·방식 | 요청 초안 | 응답 초안 | 상태 |
|---|---|---|---|---|
| CSRF 토큰 | `GET /api/v1/auth/csrf` | 없음 | token 및 CSRF cookie | v1 기준안 |
| 회원가입 | `POST /api/v1/auth/signup` | 이메일·비밀번호·확인값 | UUID 사용자와 ACTIVE 상태, session 없음 | v1 기준안 |
| 이메일 확인 요청 | `POST /api/v1/auth/email-verification-requests` | 이메일 | 설정 시 `202`; 계정 존재와 무관한 동일 응답 | 메일 provider 설정 전 비활성 |
| 이메일 확인 완료 | `POST /api/v1/auth/email-verifications` | 1회 token | `204`; `email_verified_at` 기록 | 메일 provider 설정 전 비활성 |
| 로그인 | `POST /api/v1/auth/login` | 이메일·비밀번호 | UUID·만료시각 및 HttpOnly session cookie | v1 기준안 |
| 로그아웃 | `POST /api/v1/auth/logout` | 세션·CSRF | 현재 세션 폐기 | v1 기준안 |
| 현재 사용자 확인 | `GET /api/v1/auth/me` | 세션 | UUID 및 최소 프로필 | v1 기준안 |
| 비밀번호 재설정 요청 | `POST /api/v1/auth/password-reset-requests` | 이메일 | 메일 활성 시 계정 무관 접수 결과 | 메일/소유 확인 준비 전 비활성 |
| 비밀번호 재설정 완료 | `POST /api/v1/auth/password-resets` | 1회 token·새 암호 | 암호 변경·전체 세션 폐기 | v1 기준안, 이메일 게이트 |
| 비밀번호 변경 | `PUT /api/v1/auth/me/password` | 현재·새 암호 | 암호 변경·현재 외 세션 폐기 | v1 기준안 |
| 회원 탈퇴/계정 비활성화 | `DELETE /api/v1/auth/me` | 현재 암호·명시 확인 | 계정 disabled·전체 세션 폐기 | 보고서/HWPX 및 연결 초안은 접근 즉시 차단, 7일 후 정리; 재가입·복구 미정 |

## 내부 v1 인증 API 계약 기준안

모든 경로는 `/api/v1` prefix를 포함한다. 응답과 cookie는 별개다. 세션 token은 JSON body에 절대 반환하지 않는다.

| Method | 경로 | 인증 | 요청 | 성공 | 오류/상태 |
|---|---|---|---|---:|---|
| `GET` | `/api/v1/auth/csrf` | 없음 또는 세션 | 없음 | `200 {csrf_token}`와 CSRF cookie | 각 토큰은 세션 로그인 시 교체 |
| `POST` | `/api/v1/auth/signup` | 없음 + CSRF | `{email,password,password_confirmation}` | `201 {user_id,status:"ACTIVE"}`; session 발급 없음 | 필드 오류 `422`; 가입 충돌 `409 SIGNUP_CONFLICT` (계정 존재를 직접 설명하지 않는 문구) |
| `POST` | `/api/v1/auth/email-verification-requests` | 없음 + CSRF | `{email}` | mail 활성 시 `202 {message}`; 주소 존재와 무관한 동일 응답 | mail 미설정 `503 FEATURE_UNAVAILABLE` |
| `POST` | `/api/v1/auth/email-verifications` | 없음 + CSRF | `{token}` | `204`; 일회용 token을 소비하고 주소 확인시각 저장 | token invalid/expired/reused `422 INVALID_VERIFICATION_TOKEN` |
| `POST` | `/api/v1/auth/login` | 없음 + CSRF | `{email,password}` | `200 {user_id,expires_at,csrf_token}` + `Set-Cookie` | 계정 미존재/비밀번호 오류 모두 `401 INVALID_CREDENTIALS` |
| `POST` | `/api/v1/auth/logout` | 세션 + CSRF | 빈 객체 | `204`; 세션 revoke 및 cookie 만료 | 세션 만료/폐기 `401` |
| `GET` | `/api/v1/auth/me` | 세션 | 없음 | `200 {user_id,email,status,created_at,expires_at}` | 만료/폐기 `401` |
| `POST` | `/api/v1/auth/password-reset-requests` | 없음 + CSRF | `{email}` | 메일 설정/소유확인 활성 시 `202 {message}`; 계정 여부와 무관한 동일 메시지 | 기능 비활성 환경은 `503 FEATURE_UNAVAILABLE`; 실제 발송을 가장하지 않음 |
| `POST` | `/api/v1/auth/password-resets` | reset token + CSRF | `{token,new_password}` | `204`; 토큰 1회 소비, 전체 세션 폐기 | 무효/만료/재사용 `422 INVALID_RESET_TOKEN` |
| `PUT` | `/api/v1/auth/me/password` | 세션 + CSRF | `{current_password,new_password}` | `204`; 다른 세션 폐기, 현재 세션 유지 | 현재 암호 불일치 `401`; 형식 오류 `422` |
| `DELETE` | `/api/v1/auth/me` | 세션 + CSRF | `{current_password,confirmation:"DELETE"}` | `204`; 계정 disabled, 전 세션 폐기, 보고서 접근 차단 및 7일 purge 예약 | 암호 불일치 `401`; 동일 이메일 재가입·삭제 철회는 미정 |

### 인증 예시

`POST /api/v1/auth/signup`

```json
{"email":"user@example.com","password":"a-long-passphrase","password_confirmation":"a-long-passphrase"}
```

```json
{"user_id":"550e8400-e29b-41d4-a716-446655440000","status":"ACTIVE"}
```

`POST /api/v1/auth/login`의 JSON response:

```json
{
  "user_id":"550e8400-e29b-41d4-a716-446655440000",
  "expires_at":"2026-12-14T07:23:00Z",
  "csrf_token":"<opaque-csrf-token>"
}
```

브라우저에는 별도 `Set-Cookie: corplens_session=<opaque-token>; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=600`을 보낸다. 실제 토큰은 서버에서 생성한 난수이고 DB에는 SHA-256 이상의 단방향 hash만 둔다. 로컬 개발에서 Secure를 끄는 것은 개발 설정에만 적용한다.

## 계정·자격 증명 규칙 기준안

- 로그인 식별자는 이메일 하나다. 가입 시 앞뒤 공백 제거와 lowercase canonicalization으로 아직 해제되지 않은 이메일 간 unique 비교를 한다. 탈퇴 계정의 이메일 해제 시점은 미정이고, 해제 동작은 별도 정책 승인 전 실행하지 않는다. 원래 대소문자를 표시용으로 보존할 필요는 없으며 추가 개인 필드는 만들지 않는다.
- 비밀번호 길이는 Unicode code point 기준 12–128자. 서버는 확인 입력과 일치 여부를 검증하고 `password_confirmation`은 저장하지 않는다. 조합문자 유형별 강제 규칙은 두지 않는다.
- 비밀번호 저장은 Argon2id 단방향 hash로 한다. hash 파라미터는 구현 시 사용 라이브러리의 현재 권고값을 사용하고 설정/기록한다. 실제 자격 증명은 테스트 fixture에 넣지 않는다.
- 가입 후 자동 로그인은 하지 않는다. 이메일 확인이 설정되지 않은 MVP에서는 재설정 기능을 비활성화한다. 공개 사용자 가입을 열기 전 이메일 소유 확인 정책을 활성화해야 한다.
- 이메일 확인 token은 DB에 hash로 저장하고 24시간 유효·1회 사용으로 한다. 비밀번호 재설정 token은 hash 저장·30분 유효·1회 사용으로 한다. 두 token은 서로 교환해 쓸 수 없다.
- 로그인 실패 응답은 사용자 없음/암호 불일치를 구분하지 않는다. 계정별 잠금보다 IP/계정 hash 기준 rate limiting을 우선 적용하며 임계값은 인프라 설정으로 관리한다.

## 세션과 CSRF 계약

- `sessions`: `id UUID`, `user_id`, `token_hash`, `created_at`, `last_seen_at`, `expires_at`, `revoked_at`, `user_agent_hash?` (IP 원문은 저장하지 않음).
- 유휴 만료는 10분이다. 인증된 요청에서 `now >= expires_at`이면 `401`이며, 요청 성공 시 `last_seen_at=now`, `expires_at=now+10m`으로 sliding 갱신하고 응답의 `Set-Cookie Max-Age=600`도 갱신한다. 만료 시각은 서버가 판단한다.
- 다중 기기 로그인은 허용한다. 로그아웃은 현재 세션만, reset과 계정 비활성화는 전체 세션을 revoke한다.
- CSRF는 double-submit 방식이다. `GET /api/v1/auth/csrf`가 random token을 `corplens_csrf` (JS-readable, Secure, SameSite=Lax, host-only) cookie와 JSON body로 제공한다. 상태 변경 요청은 cookie 값과 `X-CSRF-Token` header 값의 일치를 확인한다. 로그인 성공 시 세션과 CSRF token을 교체한다. 모든 POST/PUT/DELETE에 적용한다.
- 쿠키 CORS는 배포 origin allowlist와 credentials 설정을 사용한다. wildcard origin과 credentials를 함께 허용하지 않는다. TLS 종단 위치는 배포 ADR에서 정한다.

## 구현 범위와 보안 요약

- 1차 구현: signup/login/logout/me/csrf, 서버 세션, 사용자 자원 소유권 검사.
- 다음 단계: 비밀번호 변경, 탈퇴 계정 비활성화.
- 비밀번호 재설정은 이메일 소유확인과 메일 provider 연결 전 비활성화한다.
- 이메일 외 불필요한 사용자 프로필을 수집하지 않는다. 비밀번호·세션 자격 증명은 로그·문서·응답에 노출하지 않고 평문 저장하지 않는다. **확정**
- **승인 정책:** 탈퇴 요청을 접수하면 접근을 즉시 막고, 생성된 HWPX 보고서와 report version 및 그 보고서에만 사용된 draft content를 요청 7일 뒤 정리한다. object storage 삭제 실패는 재시도 대상으로 남긴다. 공유 DART 원자료는 유지한다.
- 재가입 이메일 해제 시점, 탈퇴 철회, 기존 UUID/분석/보고서 복구는 **미정**이다. 이메일 unique release와 purge worker는 스키마 기반만 설계하며 실제 자동 동작은 미구현이다.
- 분석·snapshot 및 보고서 외 draft/job의 보존 기간은 이번 7일 정책에 포함하지 않는다. **미정**

## 범위 경계

- 외부 소셜 로그인, 역할 기반 권한, 다중 조직/테넌트는 MVP 범위 밖이다.
- 사용자별 분석·초안·보고서는 `owner_user_id`로 접근을 분리한다. 접근하지 못하는 타 사용자 자원은 존재하지 않는 것처럼 `404`로 응답한다.
- TLS 종단 위치와 허용 origin 도메인은 배포 구조 결정 뒤 환경별 설정으로 고정한다.
