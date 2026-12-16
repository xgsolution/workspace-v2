# 0057 — 게임 ON/OFF 화면

상태: done(2026-12-16 · admin-frontend-v2 PR #119 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0056(API) · 0053 · 0055(같은 틀) · 로드맵 R7

## 목적 (두 문장)
게임 ON/OFF API(0056)는 있지만 화면에서 부를 길이 없다. 게임 목록의 줄에 스위치를 바꾸는 버튼과 대화상자를 놓는다.

## 결정
1. 게임 목록(`/provider/game` — 백엔드 모드)에 **동작 열**을 더한다 — 권한 `CONFIG_WRITE`가 있을 때만 열 자체가 있다(거래 오류 표와 같다). 줄마다 **서버 값(`enabled`)의 반대로 바꾸는 버튼 하나**(켜짐 → "끄기" 파괴적 모양 · 꺼짐 → "켜기"). 게임 한 건의 화면이 없어(API에 한 건 조회가 없다) 목록의 행 동작이다.
2. 대화상자는 사유(필수 · 500자)만 받는다. **끄기의 대화상자에는 무엇이 막히고 무엇이 그대로인지를 적는다**(모든 에이전트에서 게임 실행 · 그 게임의 새 베팅이 막히고, 진행 중인 라운드의 지급 · 취소 · 종료는 그대로 · 잔액은 움직이지 않고 진행 중인 게임을 끊지 않는다). 켜기에는 "실행 가능(게임사가 준 사실)은 따로다 — 켜도 실행 가능이 아니면 실행되지 않는다"를 적는다.
3. 화면은 판정하지 않는다 — 이미 그 값인지는 서버가 본다(422 `GAME_ENABLED_UNCHANGED` → 사전의 문구). `enabled`는 불리언 그대로 보낸다.
4. 성공하면 게임 목록의 조회를 버려 다시 받는다(응답은 바뀐 게임이지만 갈아 끼울 한 건 캐시가 없다). `X-Idempotency-Key`는 `useIdempotentWrite`.
5. 목록에 **끈 일시(UTC) · 끈 사유** 열 둘을 더한다(서버 값 `disabledAt` · `disabledReason` 그대로 · 없으면 `-` — 켜진 게임과 사유를 받기 전에 꺼진 게임).
6. 넣지 않는 것: 여러 게임 한 번에 · 에이전트별 켜고 끄기 · 새 주소 · 메뉴 · 목(게임 목록은 백엔드 모드에서만 이 형태다 — 목 모드의 레거시 화면은 그대로).

## 계약 변경 — xgs-api-v2
없음(0056의 스냅샷을 `pnpm api:sync`로 받는다).

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/game-list`: `write-error.ts`(규칙 · 폼) · `api.setEnabled` · `useGameSwitchWrite` · `GameSwitchDialog` · 표의 동작 열과 끈 일시 · 사유 열
- [x] 다섯 사전(`gameCatalog.switch` · `disabledAt` · `disabledReason` · `actions`) · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [x] 실제 백엔드 + 브라우저: 끄기 → 줄의 표시 · 끈 일시 · 사유 → 켜기 · 권한 없는 계정에는 동작 열 없음
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
- 2026-12-16 admin-frontend-v2 PR #119 머지(main `d587f01`) — `pnpm api:sync`(xgs-api-v2@7e89c23) · `features/game-list`의 `write-error.ts` · `game-switch-dialog.tsx` · `api.setEnabled` · `useGameSwitchWrite` · 표의 동작 열과 끈 일시 · 사유 열 · 다섯 사전.
  - **확인한 것**: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` 통과(테스트 파일 332 · 테스트 2,470 · 게임 목록 feature 5파일 41). 실제 백엔드 + 브라우저(`admin` · `/provider/game?providerCode=DEV_SLOT` · 한국어): 열 14개(끈 일시 · 끈 사유 · 동작) · 켜진 줄에 "끄기", 꺼진 줄에 "켜기" · 끄기의 대화상자에 막히는 것 · 그대로인 것 · 빈 사유 "사유를 입력하세요."(보내지 않음) · 끄기 성공 → 토스트 "과일 파티 을(를) 껐습니다." · 줄이 "꺼짐" · 끈 일시 · 사유(앞뒤 공백 떼임) · 버튼 "켜기" · 켜기의 대화상자에 "실행 가능은 따로" · 켜기 성공 → 줄이 "켜짐" · `-` · `-` · 대화상자를 연 채 다른 길로 먼저 끈 뒤 보내면 422 → "이미 그 상태입니다…"(대화상자 그대로). `ops1`(`CONFIG_WRITE` 없음)에게는 동작 열이 없고 직접 `PUT`은 403 + 10003. 콘솔 오류 0 · 관리자 API ERROR 0 · 감사 로그 `SUCCESS` 4 · `FAILED` 1 · `DENIED` 1. 확인 뒤 감사 로그 · 로그인 이력을 지우고(948 / 25) 게임을 켜진 채로 되돌렸으며 띄운 것을 모두 내렸다.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 한국어 밖의 네 언어 화면 · `viewer`로 본 화면 · 브라우저의 입력은 타자가 아니라 스크립트로 값을 넣었다.
  - **남은 것**: 여러 게임 한 번에 · 에이전트별 켜고 끄기(`agent_game_disabled`) · 게임 한 건의 조회 · `CONFIG_WRITE`(`SUPER`만)가 맞는지(사용자 결정 대기).
