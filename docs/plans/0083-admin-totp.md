# 0083 — 관리자 로그인의 2단계 인증(TOTP) API

상태: done(2026-12-17 · 사용자 결정 2026-12-17) · 담당: 서버 @minjongi · 앞선 계획서: 0037(로그인 잠금) · 0078(관리자 계정 쓰기 — 그때 미뤄 둔 것)

## 목적 (두 문장)
관리자 계정이 인증 앱(TOTP · 6자리 · 30초)을 등록해 두면 로그인이 비밀번호에 더해 그 코드를 요구한다. 기기를 잃은 계정은 다른 관리자가 풀어 준다.

## 사용자 결정 (2026-12-17)
- **대상: 각자 켜는 선택.** 켠 계정만 로그인에서 코드를 묻는다. 강제(전원 · 역할별)는 없다 — 나중에 따로 올릴 수 있다.
- **기기 분실: 다른 관리자(`ADMIN_WRITE` — 지금 `SUPER`만)가 풀어 준다.** 복구 코드는 없다. 마지막 `SUPER`가 잃으면 DB에서 직접 푼다(운영 절차 — 아래 9).

## 결정 (구현)
1. **규격**: RFC 6238 — HMAC-SHA1 · 6자리 · 30초 · 비밀값 20바이트(Base32로 내보낸다). 받아들이는 창은 지금 걸음과 앞뒤 한 걸음(±30초)이다. **한 번 쓴 걸음은 다시 받지 않는다**(`totp_last_step` — 같은 코드의 재사용을 막는다).
2. **저장**(V0049): `admin_user.totp_secret`(이미 있는 열 — `SecretCipher`로 암호화해 둔다 · 문맥 = 계정 ID) · 새 열 `totp_enabled_at`(null이 아니면 켜진 것) · `totp_last_step`. 비밀값이 있고 켜진 시각이 없으면 "등록 중"이다. 관리자 API 앱에는 이미 `XS_SECRET_KEY`가 있다(서명 키와 같은 키) — 키가 없으면 등록이 실패한다(500이 아니라 422 `TOTP_UNAVAILABLE`).
3. **내 2단계 인증**(권한 코드 없음 · 로그인한 세션이면 된다 · 경로 `/admin/me/totp` — 멱등 키가 필요 없고 응답을 멱등 저장하지 않는다):
   - `GET /admin/me/totp`(`getMyTotp`) → `{ enabled, enabledAt, pending }`.
   - `POST /admin/me/totp/setup`(`setupMyTotp`) — 본문 `currentPassword`. 새 비밀값을 만들어 등록 중으로 두고 **응답에 한 번만** 싣는다(`secret` — Base32 · `otpauthUri`). 다시 부르면 새 비밀값이다(앞의 것은 버린다). 이미 켜져 있으면 422 `TOTP_ALREADY_ENABLED` · 비밀번호가 틀리면 422 `PASSWORD_CURRENT_MISMATCH`.
   - `POST /admin/me/totp/enable`(`enableMyTotp`) — 본문 `code`. 등록 중인 비밀값으로 맞춰 보고 맞으면 켠다. 등록 중이 아니면 422 `TOTP_NOT_PENDING` · 틀리면 422 `TOTP_CODE_INVALID`. 응답은 상태.
   - `POST /admin/me/totp/disable`(`disableMyTotp`) — 본문 `currentPassword` · `code`. 둘 다 맞아야 끈다(비밀값을 지운다). 켜져 있지 않으면 422 `TOTP_NOT_ENABLED`.
   - 켜고 끄는 것은 **세션을 끊지 않는다**(세션 세대를 올리지 않는다 — 비밀번호가 바뀐 것이 아니다).
4. **로그인**(`POST /admin/auth/login`): 본문에 선택 필드 `totpCode`가 는다. 판정 순서는 계정 → 잠금 · 비활성 → 비밀번호 → **2단계 인증**이다.
   - 켜진 계정인데 코드가 없으면 401 + 10002 + `rule: TOTP_REQUIRED`(이력에 적지 않고 실패로 세지 않는다 — 화면이 코드를 물어 다시 보낸다).
   - 코드가 틀렸으면(모양이 틀린 것 · 이미 쓴 걸음 포함) 401 + 10002 + `rule: TOTP_CODE_INVALID` · 이력 `FAIL_TOTP` · **비밀번호 실패와 같은 횟수에 센다**(연달아 5번 → 15분 잠금 — 0037).
   - **이 두 응답은 비밀번호가 맞았다는 것을 알려 준다** — 두 단계 로그인이 원래 그렇다. 비밀번호가 틀린 응답에는 `rule`이 없다(지금과 같다).
   - 켜지 않은 계정은 `totpCode`를 보내도 보지 않는다.
5. **풀어 주기**: `POST /admin/admin-users/{adminId}/totp-reset`(`resetAdminUserTotp` · 권한 `ADMIN_WRITE` · 사유 필수 · 응답은 바뀐 계정 · 감사 대상 `admin_user`) — 비밀값 · 켜진 시각을 지우고(등록 중인 것도) **그 계정의 세션 세대를 올린다**. 켜져 있지도 등록 중이지도 않으면 422 `ADMIN_TOTP_NOT_ENABLED` · 자기 자신은 422 `ADMIN_SELF_TOTP_RESET`(제 것은 끄기로 — 코드가 있어야 한다) · 없는 계정 404 + 10005.
6. **보이는 값**: `AdminMe` · 계정 한 줄(`AdminUserSummary`)에 `totpEnabled`(불리언)가 는다. 비밀값은 등록 응답 밖으로 나가지 않는다(감사 로그의 요청 본문은 `code` · `totp` · `password` 키를 이미 가린다).
7. 비밀번호 초기화(0078)는 2단계 인증을 건드리지 않는다(따로 푼다). 비밀번호 바꾸기도 그대로다.
8. 강제 등록 · 복구 코드 · 민감한 쓰기 앞의 재확인(step-up) · "이 기기 기억하기"는 없다.
9. **운영 절차(마지막 `SUPER`가 기기를 잃었을 때)**: `UPDATE admin_user SET totp_secret = NULL, totp_enabled_at = NULL, totp_last_step = NULL, session_epoch = session_epoch + 1 WHERE login_id = …` — 백엔드 `CLAUDE.md`에 적는다.

## 계약 변경 · 서버 — xgs-api-v2
- [x] V0049 · `domain/admin`: `Totp`(코드 계산 · 검증) · `AdminTotpService` · 로그인 분기 · 풀어 주기
- [x] `app-admin-api`: `MyTotpController` · `AdminUserController.resetTotp` · `LoginRequest.totpCode` · DTO · `openapi/admin-api.json` · 멱등 필터의 예외 경로 `/admin/me/`
- [x] 테스트: 단위(RFC 6238 시험 벡터 · 창 · 재사용) · API · IT(실제 DB)
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에 붙여 확인(등록 → 켜기 → 코드 없는 로그인 401 `TOTP_REQUIRED` → 코드로 로그인 → 같은 코드 재사용 거절 → 끄기 · 풀어 주기)

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성. 결정 1(±1걸음 · 재사용 금지) · 3(등록 · 끄기에 비밀번호 · 세션을 끊지 않음 · 경로 `/admin/me/totp`) · 4(코드 없는 요청은 실패로 세지 않음 · 틀린 코드는 같은 잠금 횟수) · 5(자기 자신은 거절)는 사용자 결정 밖에서 구현이 고른 값이다.
- 2026-12-17 xgs-api-v2 — 구현(PR #99 · V0049).
  - **확인한 것**: Docker 빌드 + 통합 테스트 통과(`TotpTest` 5 — RFC 6238 부록 B의 SHA-1 시험 값 · 창 ±1 · Base32 · `AdminTotpServiceTest` 9 · `AdminAuthTotpTest` 6 · `MyTotpApiTest` 5 · `AdminTotpIT` 5 — 실제 DB · 계약 테스트 2). 로컬 실제 DB(V0049 적용): 등록(틀린 비밀번호 422 `PASSWORD_CURRENT_MISMATCH` · 등록 전 켜기 422 `TOTP_NOT_PENDING` · 비밀값 32자 · `otpauth://` 주소) → 등록 중 상태 → 켜기(모양이 틀린 코드 422 `TOTP_CODE_INVALID`) → **옛 세션 그대로** → 코드 없는 로그인 401 + `TOTP_REQUIRED` → 켤 때 쓴 코드로 로그인 401 + `TOTP_CODE_INVALID` → 다음 걸음의 코드로 로그인 200 → 같은 코드 다시 401 → `viewer`의 풀기 403 · 자기 자신 422 `ADMIN_SELF_TOTP_RESET` · 켜지 않은 계정 422 `ADMIN_TOTP_NOT_ENABLED` → 다른 관리자가 풀기 200(그 계정의 세션 401 · 비밀번호만으로 로그인) → 다시 켜고 스스로 끄기(틀린 비밀번호 422 · 끈 뒤 세션 그대로). 계정 한 건의 `totpEnabled`. 감사 로그의 요청 · 앞 · 뒤 상태와 앱 로그에 비밀값 0건 · 로그인 이력의 `FAIL_TOTP` · 앱 로그의 ERROR 0줄.
  - **도중에 고친 것**: ① `AdminMe`(로그인 응답 · `me`)에는 `totpEnabled`를 싣지 않았다 — 세션에 넣어 둔 값이 아니라 `getMyTotp`가 지금 값을 준다(세션에 든 기록의 모양을 바꾸지 않으려고). ② 401에 `rule`을 싣는 예외 `AuthRuleException`을 새로 두었다(이제까지 `rule`은 422 · 403에만 있었다). ③ `/admin/me/**`를 멱등 키 필터의 예외 경로로 넣었다(등록의 응답에 비밀값이 실려 보관하지 않는다). ④ 등록 중인 비밀값도 풀어 주기로 지울 수 있다. ⑤ 계정 목록의 응답에 "totp"라는 글자가 없어야 한다던 옛 테스트를 "secret이 없어야 한다"로 고쳤다.
  - **사용자가 정하지 않고 구현이 고른 것**: 창 ±1 걸음 · 받아들인 걸음의 재사용 금지 · 등록 · 끄기에 지금 비밀번호 · 켜고 끄는 것은 세션을 끊지 않음 · 경로 `/admin/me/totp` · 코드 없는 시도는 실패로 세지 않고 틀린 코드는 비밀번호 실패와 같은 횟수 · 자기 자신의 풀기 거절.
  - **확인하지 못한 것**: GitHub Actions · 실제 인증 앱(코드는 같은 규격의 스크립트로 만들었다) · 앱 인스턴스가 여럿일 때 · `XS_SECRET_KEY`가 없는 서버의 422 `TOTP_UNAVAILABLE`(단위 테스트로만).
  - **남은 것**: 복구 코드 · 강제 등록(역할별 필수) · 위험한 조작 앞의 재확인 · IP 대역 제한 · 마지막 `SUPER`가 기기를 잃었을 때는 DB에서 직접 푼다(백엔드 `CLAUDE.md`에 문장이 있다).
