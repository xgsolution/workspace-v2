# 0078 — 관리자 계정 쓰기 API (만들기 · 비활성 · 역할 · 잠금 풀기 · 비밀번호 초기화 · 내 비밀번호 바꾸기)

상태: done(2026-12-17 · 계획서 0069의 순서 6 — 정할 것 ④ · ⑤는 2026-12-17 사용자 결정) · 담당: 서버 @minjongi · 앞선 계획서: 0076(조회) · 0037(로그인 잠금) · 0069 · 로드맵 R7

## 목적 (두 문장)
관리자 계정을 만들고 · 멈추고 · 역할을 바꾸는 일을 지금은 DB에서 한다. 그 일을 관리자 API로 옮기고, 임시 비밀번호로 들어온 계정이 반드시 제 비밀번호로 바꾸게 한다.

## 사용자 결정 (2026-12-17)
- 권한 코드는 `ADMIN_WRITE`(`SUPER`만).
- 비밀번호 초기화 · 새 계정의 첫 비밀번호: **서버가 임시 비밀번호를 만들어 응답에 한 번만 보여 주고, 그 계정은 다음 로그인에서 반드시 새 비밀번호로 바꾼다.**
- 비활성 · 역할 변경 · 비밀번호 초기화는 **그 계정의 살아 있는 세션을 바로 끊는다.**
- TOTP는 이 묶음에 넣지 않는다.

## 결정 (구현)
1. **V0047** — 권한 `ADMIN_WRITE`(→ `SUPER`) · `admin_user`에 `password_change_required`(boolean · 기본 false) · `session_epoch`(integer · 기본 0) · `status_reason` · `status_changed_at`(활성이면 둘 다 NULL).
2. **세션을 끊는 방법 = 세션 세대(`session_epoch`).** 로그인이 세대를 세션에 싣고, 관리자 API는 **호출마다** 계정의 상태 · 세대를 DB에서 읽어(PK 한 줄) 활성이 아니거나 세대가 다르면 세션을 버리고 401 + 10002로 답한다. 세션을 끊는 쓰기는 세대를 올린다. — Redis 세션을 계정으로 찾는 색인을 두지 않는다(저장 방식을 바꾸지 않는다). "바로"는 그 계정의 다음 호출이다. 테스트 프로파일에서는 끈다(`xs.admin-session.verify`).
3. **강제 변경** — `password_change_required`가 켜진 계정의 세션은 `GET /admin/auth/me` · `POST /admin/auth/logout` · `POST /admin/auth/password`만 된다. 그 밖(`@RequiresPermission`이 붙은 것 전부)은 **403 + 10003 + `rule: PASSWORD_CHANGE_REQUIRED`**. 로그인 응답 · `me`의 `passwordChangeRequired`로 프론트가 먼저 안다.
4. **내 비밀번호 바꾸기** `POST /admin/auth/password`(`changeMyPassword` · 권한 없음 — 로그인한 누구나 · 멱등 키 예외 구역) — 본문 `currentPassword` · `newPassword`(10~128자). 지금 비밀번호가 틀리면 422 `PASSWORD_CURRENT_MISMATCH` · 같으면 422 `PASSWORD_UNCHANGED`. 성공하면 표시를 끄고 세대를 올려 **다른 세션을 끊고** 이 세션은 새 세대로 잇는다. 204.
5. **쓰기 다섯**(모두 `ADMIN_WRITE` · 사유 필수 · 감사 대상 `admin_user` · 대상 ID = 관리자 ID):
   - `POST /admin/admin-users`(`createAdminUser`) — `loginId`(`^[a-z0-9][a-z0-9._-]{2,49}$`) · `roleCodes`(1개 이상) · `timezone`? · `language`? → 201 `{ user, temporaryPassword }`. 422 `ADMIN_LOGIN_ID_TAKEN` · `ADMIN_ROLE_UNKNOWN`(없거나 범위가 `PLATFORM`이 아닌 역할).
   - `POST …/{adminId}/disable` · `/enable` — 응답은 바뀐 계정. 422 `ADMIN_ALREADY_DISABLED` · `ADMIN_ALREADY_ACTIVE` · `ADMIN_SELF_DISABLE`(자기 자신) · `ADMIN_LAST_SUPER`(마지막 활성 `SUPER`). 켜기는 `LOCKED` · `DISABLED` → `ACTIVE`.
   - `PUT …/{adminId}/roles` — `roleCodes`(통째 교체 · 1개 이상). 422 `ADMIN_ROLE_UNKNOWN` · `ADMIN_ROLES_UNCHANGED` · `ADMIN_LAST_SUPER`(마지막 활성 `SUPER`에게서 `SUPER`를 뗀다).
   - `POST …/{adminId}/unlock` — 임시 잠금과 연속 실패 횟수를 지운다. 422 `ADMIN_NOT_LOCKED`. 세션은 그대로.
   - `POST …/{adminId}/password-reset` → `{ user, temporaryPassword }`. 임시 잠금도 지운다. 422 `ADMIN_SELF_PASSWORD_RESET`(자기 것은 "내 비밀번호 바꾸기"로).
   - 없는 계정은 404 + 10005. 세션을 끊는 것: 비활성 · 역할 · 비밀번호 초기화.
6. **임시 비밀번호를 실은 응답은 멱등 재생용으로 보관하지 않는다** — 쓰기 응답은 24시간 보관되는데 비밀 값이 거기 남으면 안 된다. 컨트롤러가 표시하면(`IdempotencyReplayFilter.ATTR_DO_NOT_STORE`) 보관하지 않는다: 같은 키로 다시 오면 다시 실행된다(만들기는 `ADMIN_LOGIN_ID_TAKEN` · 초기화는 새 임시 비밀번호 — 둘 다 안전하다). 임시 비밀번호는 감사 로그 · 서버 로그에 남기지 않는다(DB에는 해시만).
7. 임시 비밀번호: `SecureRandom` · 20자(헷갈리는 글자를 뺀 영문 대소문자 + 숫자). 만료는 없다(바꾸기 전에는 아무것도 못 한다 · 다시 초기화하면 죽는다).
8. 조회 응답에 `passwordChangeRequired` · `statusReason` · `statusChangedAt`을 더한다(`AdminUserSummary`).
9. 하지 않는 것: 계정 지우기 · 로그인 ID 바꾸기 · 타임존 · 언어 고치기 · 상태 `LOCKED`로 바꾸기(비활성이 있다) · TOTP · 비밀번호 이력 · 복잡도 규칙(길이만 본다).

## 계약 변경 · 서버 — xgs-api-v2
- [x] V0047 · `domain/admin`: `AdminAccountWriteService` · `AdminAccountWriteRepository` · `AdminSessionCheck` · `TemporaryPassword` · `AdminAuthService.changePassword`
- [x] `app-admin-api`: `AdminUserController`(쓰기 다섯) · `AuthController`(`changeMyPassword` · `passwordChangeRequired`) · `SessionAdmin`(세대 · 표시 — 추가만) · 세션 세대 검사 · `PermissionInterceptor`(강제 변경) · DTO · 스냅샷
- [x] `web-common`: `IdempotencyReplayFilter.ATTR_DO_NOT_STORE`
- [x] 테스트: 단위(규칙) · API(`AdminUserWriteApiTest` · `AuthPasswordApiTest`) · IT(`AdminAccountWriteIT`) · 멱등 필터
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB + Redis에 붙여 확인(세션이 끊기는 것 · 강제 변경 · 임시 비밀번호가 감사 로그 · Redis에 없는 것)

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성. 결정 6(응답을 보관하지 않는다)은 "서버가 만든 임시 비밀번호를 응답에 한 번"이라는 사용자 결정과 "쓰기 응답은 24시간 보관된다"는 기존 장치가 부딪혀 넣은 것이다.
- 2026-12-17 xgs-api-v2 — 구현(PR #97 · V0047). 쓰기 여섯(만들기 · 비활성 · 활성 · 역할 · 잠금 풀기 · 비밀번호 초기화) + `POST /admin/auth/password` + 세션 세대.
  - **확인한 것**: Docker 빌드 + 통합 테스트 통과(`AdminAccountWriteIT` 9 · `AdminAuthServiceTest` 14 · `AdminUserWriteApiTest` 8 · `AuthPasswordApiTest` 3 · `PermissionInterceptorSessionTest` 3 · `IdempotencyReplayFilterTest` 13 · 계약 테스트 2). 로컬 실제 DB + Redis: 만들기 201(임시 비밀번호 20자 · 표시 켜짐) · 같은 키로 다시 보내면 재생이 아니라 다시 실행(`ADMIN_LOGIN_ID_TAKEN`) · 임시 비밀번호의 로그인은 `me`만 되고 나머지는 403 `PASSWORD_CHANGE_REQUIRED` · 바꾸면 그 세션은 이어지고 다른 세션은 401 · 역할 변경 · 비활성 · 초기화 뒤 그 계정의 다음 호출이 401 · 다섯 번 틀린 뒤 잠금 → 잠금 풀기 → 로그인 · 초기화를 같은 키로 두 번 → 서로 다른 값이고 마지막 것만 통한다 · 규칙 코드 아홉 전부 · `ops1`의 쓰기 403 · 임시 · 새 비밀번호가 감사 로그 · Redis · 앱 로그에 0건.
  - **도중에 고친 것**: 모르는 JSON 필드는 거절되지 않고 무시된다(본문에 `password`를 실어도 쓰이지 않는다 — 테스트를 그렇게 고쳤다). 테스트 DB에는 역할 `xs_app`이 없어 그 역할의 권한 시험은 뺐다(로컬 실행이 그 역할로 돈다). **비밀번호를 바꾸면 세션 ID도 새로 낸다**(`changeSessionId` — 계획서에는 없던 것 · 세션은 그대로 이어진다).
  - **확인하지 못한 것**: GitHub Actions · 여러 앱 인스턴스에서의 세션 세대(인스턴스 하나로만).
  - **남은 것**: 2단계 인증(따로 계획서) · IP 대역 제한.
