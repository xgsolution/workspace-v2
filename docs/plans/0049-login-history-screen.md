# 0049 — 로그인 이력 화면

상태: agreed(2026-12-15 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0048(로그인 이력 조회 API) · 0047(감사 로그 화면) · 로드맵 R7

## 목적 (두 문장)
로그인 이력 조회 API(0048)가 생겼지만 운영자가 볼 화면이 없다. 감사 로그 화면과 같은 방식의 목록 화면 하나를 연다.

## 결정
- 새 주소 `/config/login-history`(목록 하나 — API에 한 건 조회가 없다) · 메뉴 "로그인 이력"(감사 로그 아래) · 권한 `AUDIT_READ`.
- 새 주소라 목까지 갖춘다(`app/api/login-history` — 백엔드와 같은 규칙 · 같은 오류 코드). 목 모드에서도 열린다.
- 커서 목록의 틀(이전 / 다음 · 커서는 state · 기간 필수 — UTC · 31일까지 · 문제 함수가 조회를 끈다)은 감사 로그 화면 그대로다. 기본 기간은 최근 이레(로그인은 조회만큼 쌓이지 않는다).
- 조건은 API가 받는 둘뿐이다 — 관리자 ID · 결과(다섯 선택지 그대로).
- 계정은 로그인 ID가 있으면 그것을, 없으면 **"없는 계정"** 이라고 적는다(입력한 로그인 ID는 서버에도 없다 — 화면에 그렇게 적는다). 링크는 걸지 않는다(관리자 계정 화면이 없다).
- IP · User-Agent는 서버 값 그대로 적고, 지금은 프론트 서버의 값이라는 것을 표 아래에 적는다.
- 잠금을 푸는 버튼 · IP 조건은 없다(API에 없다).

## 계약 변경 — xgs-api-v2 시그니처 PR
없다(0048의 스냅샷을 `pnpm api:sync`로 받는다).

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync`(사본 · 생성 타입)
- [ ] `features/login-history/{schema,list-params,api,queries,search-fields,mock-db}.ts` · `app/api/login-history/` 목 라우트
- [ ] 화면(`app/[lang]/(dashboard)/config/login-history/page.tsx`) · `config/nav.ts` · `config/backend-screens.ts` · 사전 5개 언어 · 테스트 · README · 레포 `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [ ] 목 모드 · 백엔드 모드에서 목록 · 조건 · 권한 없는 계정
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-15 워크스페이스 — 계획서 작성.
