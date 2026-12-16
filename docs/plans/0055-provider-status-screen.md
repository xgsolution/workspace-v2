# 0055 — 게임사 상태 변경 화면

상태: agreed(2026-12-16 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0054(API) · 0053(같은 틀) · 로드맵 R7

## 목적 (두 문장)
게임사 상태 변경 API(0054)는 있지만 화면에서 부를 길이 없다. 게임사 상세에 상태를 바꾸는 버튼과 대화상자를 놓는다.

## 결정
1. 게임사 상세(`/provider/list/{providerCode}`)의 이름 옆에 **"상태 변경" 버튼 하나** — 권한 `CONFIG_WRITE`가 있을 때만 보인다. 상태가 셋이라 0051 · 0053처럼 "반대로 바꾸는 버튼"이 아니라 대화상자에서 고른다.
2. 대화상자: 바꿀 상태(라디오 셋 — 지금 상태는 고를 수 없다. **점검 중일 때의 "점검 중"만 예외** — 예정 종료를 바꾸는 길이다) · 사유(필수 · 500자) · 점검을 골랐을 때만 예정 종료(`YYYY-MM-DD HH:mm` · UTC · 선택 — 충전의 입금 기한과 같은 입력). 고른 상태에 따라 무엇이 막히고 무엇이 그대로인지를 적는다. 점검에는 "예정 종료는 알림이고 저절로 풀리지 않는다"를 적는다.
3. 화면은 판정하지 않는다 — 예정 종료가 지났는지 · 바뀌는 것이 있는지는 서버가 본다(422 `PROVIDER_MAINTENANCE_END_PAST` · `PROVIDER_STATUS_UNCHANGED` → 사전의 문구). 화면은 모양(날짜 형식 · 사유)만 본다.
4. 성공하면 응답(바뀐 게임사)으로 상세를 갈아 끼우고 목록 조회를 버린다. `X-Idempotency-Key`는 `useIdempotentWrite`.
5. 운영 중이 아닌 게임사의 상세에 **상태 사유 · 바꾼 일시(UTC)**를 적는다(서버 값 그대로 · 없으면 `-` — 사유를 받기 전에 바뀐 게임사). 점검 시작 · 종료는 이미 있다.
6. 넣지 않는 것: 목록의 행 동작 · 새 주소 · 메뉴 · 목(게임사 상세는 백엔드 모드에서만 열린다 — 목 모드의 레거시 점검 화면은 그대로).

## 계약 변경 — xgs-api-v2
없음(0054의 스냅샷을 `pnpm api:sync`로 받는다).

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `features/provider-list`: `write-error.ts`(규칙 · 폼) · `api.changeStatus` · `useProviderStatusWrite` · `ProviderStatusDialog` · 상세의 버튼과 사유 · 일시
- [ ] 다섯 사전(`providerDirectory.statusChange` · `detail.statusReason` · `statusChangedAt`) · README 테스트 표 · `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [ ] 실제 백엔드 + 브라우저: 점검(예정 종료) → 중지 → 해제 · 권한 없는 계정에는 버튼 없음
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
