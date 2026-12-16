# 0077 — 관리자 계정 화면 (조회)

상태: agreed(2026-12-17 · 계획서 0069의 순서 5) · 담당: 프론트 @minjongi · 앞선 계획서: 0076(API) · 로드맵 R7

## 목적 (두 문장)
관리자 계정 · 역할 조회 API(0076)를 화면으로 연다. 최고 운영자가 계정 · 역할 · 잠김 여부 · 마지막 로그인과 역할마다의 권한을 한 곳에서 본다.

## 결정
1. **새 주소 `/config/admin`**(계정 목록) · `/config/admin/roles`(역할) · `/config/admin/{adminId}`(한 건) · 메뉴 "관리자 계정"(설정 묶음) · 권한 `ADMIN_READ`. 새 주소라 **목까지 갖춘다**(`features/admin-users` · `app/api/admin-users` · `app/api/admin-roles`).
2. **계정 목록**: page 방식 · 조건 상태 · 역할 코드. 열: ID · 로그인 ID · 상태 · 역할 · 임시 잠금 · 연속 실패 · 마지막 로그인 (UTC) · 만든 일시 (UTC). 로그인 ID가 한 건으로 가는 링크다.
3. **임시 잠금은 서버 값(`locked` · `lockedUntil`)으로만 적는다** — 화면이 시각을 지금과 견주지 않는다. 상태(`LOCKED` — 운영자가 건 잠금)와 다른 것이라고 적는다.
4. **한 건**: 계정의 값 + 역할 + 권한 코드 전부(서버 값 그대로). 로그인 이력으로 가는 버튼(`/config/login-history?actorId=` — 그 화면을 열 수 있을 때만).
5. **역할**: 역할마다 이름 · 범위 · 계정 수 · 권한(코드 + 설명 — 서버의 글자 그대로). 두 목록은 탭(링크)으로 오간다.
6. 쓰기는 없다(다음 계획서). 비밀번호 · 2단계 인증에 관한 것은 API에 없어 적지 않는다.

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `features/admin-users/*` · 목 라우트 셋 · 페이지 셋 · `config/nav.ts` · `config/backend-screens.ts` · 다섯 사전 · 테스트 · `README.md` · `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 실제 백엔드 + 브라우저 · 목 모드 + 브라우저

## 통합 검증 (상위 폴더)
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
