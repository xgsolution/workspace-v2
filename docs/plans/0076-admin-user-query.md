# 0076 — 관리자 계정 · 역할 조회 API

상태: done(2026-12-17 · xgs-api-v2 PR #96) · agreed(2026-12-17 · 계획서 0069의 순서 5 — 권한 코드 `ADMIN_READ` · `ADMIN_WRITE`는 2026-12-17 사용자 결정) · 담당: 서버 @minjongi · 앞선 계획서: 0069 · 0037(로그인 잠금 · 이력) · ERD `admin_user` · `admin_role` · 로드맵 R7

## 목적 (두 문장)
누가 관리자 사이트에 들어올 수 있고 무엇을 할 수 있는지를 지금은 DB를 열어야 안다. 관리자 계정과 역할 → 권한을 읽는 관리자 API 셋을 낸다(화면은 0077 · 쓰기는 다음 계획서).

## 결정
1. **권한 `ADMIN_READ`** — 새 코드(V0046) · **`SUPER`만**. (`ADMIN_WRITE`는 쓰기 계획서의 마이그레이션에서 넣는다 — 쓰는 엔드포인트와 함께.)
2. **`GET /admin/admin-users`** — `listAdminUsers` · page 방식 · 관리자 ID 오름차순 · 조건 `status`(`ACTIVE` · `LOCKED` · `DISABLED`) · `roleCode`.
   한 줄 = `adminId` · `loginId` · `status` · `roles`(`roleCode` + `name`) · `locked`(연속 실패의 임시 잠금 중인가 — **DB 시각으로 서버가 판정**) · `lockedUntil`(잠금 중일 때만) · `failedLoginCount` · `lastLoginAt` · `createdAt` · `timezone` · `language`.
3. **`GET /admin/admin-users/{adminId}`** — `getAdminUser` · 한 줄 + `permissions`(그 역할들의 권한 코드 합집합 — 로그인이 세션에 싣는 것과 같은 기준). 없으면 404 + 10005.
4. **`GET /admin/admin-roles`** — `listAdminRoles` · 쪽 없음 · 역할 코드 오름차순 · 한 줄 = `roleCode` · `name` · `scope` · `adminCount`(그 역할이 붙은 관리자 계정 수) · `permissions`(`permissionCode` + `description`).
5. **역할은 로그인과 같은 기준으로 싣는다** — 범위가 `PLATFORM`인 역할만(에이전트 쪽 역할이 `admin_user`에 붙어 있어도 로그인이 없는 것으로 본다). 역할 목록에는 두 범위 모두 나온다.
6. **싣지 않는 것**: 비밀번호 해시 · TOTP 비밀값(있는지도 싣지 않는다 — 판정이 없다) · 살아 있는 세션. 이 조회도 감사 로그에 남는다.
7. 계정은 수십 줄이다 — 새 인덱스 없음.

## 계약 변경 · 서버 — xgs-api-v2
- [x] V0046(`ADMIN_READ` → `SUPER`) · `AdminUserController` · `AdminRoleController` · DTO · 스냅샷
- [x] `domain/admin`: `AdminAccount` · `AdminAccountDetail` · `AdminRoleInfo` · `AdminAccountQueryRepository` · `AdminAccountQueryService`
- [x] 테스트: `AdminUserApiTest` · `AdminAccountQueryIT`
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에 붙여 확인(마이그레이션 적용 포함)

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 xgs-api-v2 — PR #96(커밋 `d0b568f`). 시그니처와 구현을 한 PR로 올렸다(읽기 셋 · 작은 기능).
  - **확인한 것**: Docker 빌드(`gradle build -PintegrationTests=true`) 성공 — `AdminAccountQueryIT` 5 · `AdminUserApiTest` 6 · `ContractConformanceTest` 2 · `MigrationIT` 1 · 관리자 API 테스트 255 실패 0. 로컬 실제 DB(V0046 적용 — 46번째): 목록 3줄 · 조건(`roleCode` + `status`) · 한 건의 권한 15개(`ops1`) · 역할 넷(`SUPER` 25 = `admin_permission` 전부 · `OPERATOR` 15 = DB) · 없는 계정 404 · 틀린 입력 400 · `ops1` · `viewer` 403 · 세션 없음 401 · 조회가 감사 로그에 남음 · 관리자 API ERROR 0.
  - **도중에 고친 것**: 역할 조건의 SQL이 글 블록의 앞 공백이 잘려 `TRUEAND`가 됐다(통합 테스트가 잡았다) — 한 줄 글로 바꿨다. 첫 재빌드에서 `ProviderStatusApiTest` 다섯이 403으로 실패했는데 코드가 아니라 메모리 부족(`Cannot allocate memory` — 빌드 도중 프론트 검사를 함께 돌렸다)이었고, 단독으로 다시 돌려 전부 통과했다.
  - **확인하지 못한 것**: GitHub Actions(조직에서 막혀 있다) · 계정이 수백 줄일 때의 쪽 넘김(로컬은 3줄 — 통합 테스트의 7줄로 봤다).
  - **남은 것**: 쓰기(계획서 0078 — `ADMIN_WRITE`).
