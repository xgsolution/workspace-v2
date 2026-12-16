# 0059 — 에이전트별 게임 ON/OFF 화면

상태: done(2026-12-16 · admin-frontend-v2 PR #120 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0058(API) · 0057(같은 틀) · 로드맵 R7

## 목적 (두 문장)
에이전트별 게임 ON/OFF API(0058)는 있지만 화면에서 부를 길이 없다. 에이전트 상세에 "꺼진 게임" 카드를 놓아 그 에이전트에서 꺼진 게임을 보고, 끄고, 켠다.

## 결정
1. 에이전트 상세(`/agent/list/{agentId}` — 백엔드 모드)의 API 연동 카드 아래에 **"꺼진 게임" 카드**를 놓는다. 조회는 `GET /admin/agents/{agentId}/disabled-games`(page 방식 · 20줄 · 이전 / 다음 · 순서는 서버가 준 그대로)이고, 에이전트를 볼 수 있으면 보인다(`AGENT_READ` — 상세와 같은 권한). 쪽은 카드의 state다(상세의 주소에 조건을 더하지 않는다 — 덧붙이는 카드다).
2. 한 줄: 게임사 · 게임(이름 + ID) · 전체 스위치(`enabled`) · 실행 가능(`launchable`) · 끈 일시(UTC) · 끈 관리자(`disabledByLoginId` — 없으면 `-`) · 끈 사유(없으면 `-`) · 동작("켜기"). 값은 서버 값 그대로다. 전체 스위치 · 실행 가능은 **따로 도는 값**이라고 카드에 적는다(여기서 켜도 그 둘이 꺼져 있으면 실행되지 않는다).
3. 쓰기는 권한 `AGENT_WRITE`가 있을 때만 그린다: 카드 머리의 **"게임 끄기"**(대화상자 — 게임 ID + 사유)와 줄의 **"켜기"**(대화상자 — 사유). 끌 게임은 **게임 ID를 글자로 받는다** — 에이전트별 상태를 싣는 게임 목록 API가 없고, 게임 고르기 UI는 다른 권한(`CONFIG_READ`)의 조회에 기대게 된다. 모양(영문자 · 숫자 · `_` · `-` · `.` 100자까지 — 백엔드와 같은 규칙)만 보고, 있는 게임인지는 서버가 본다(404).
4. 끄기의 대화상자에 무엇이 막히고 무엇이 그대로인지를 적는다(**이 에이전트에서만** 게임 실행 · 그 게임의 새 베팅이 막히고, 진행 중인 라운드의 지급 · 취소 · 종료는 그대로 · 다른 에이전트와 하부 에이전트는 그대로 · 잔액은 움직이지 않는다). 켜기에는 전체 스위치 · 실행 가능은 따로라고 적는다.
5. 화면은 판정하지 않는다 — 이미 그 값인지는 서버가 본다(422 `AGENT_GAME_ENABLED_UNCHANGED` → 사전의 문구 · 404는 "에이전트나 게임이 없다 — 게임 ID를 확인"). 성공하면 그 에이전트의 꺼진 게임 조회를 버려 다시 받는다. `X-Idempotency-Key`는 `useIdempotentWrite`.
6. 카드는 덧붙이는 정보라 받지 못해도 에이전트 상세를 가리지 않는다.
7. 넣지 않는 것: 게임 목록에서 에이전트별로 끄기 · 여러 게임 한 번에 · 게임사 단위 · 새 주소 · 메뉴 · 목(에이전트 상세는 백엔드 모드에서만 열린다).

## 계약 변경 — xgs-api-v2
없음(0058의 스냅샷을 `pnpm api:sync`로 받는다).

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-game-switch`: `schema.ts` · `api.ts` · `queries.ts` · `write-error.ts`(규칙 · 폼) · `AgentDisabledGamesCard` · 끄기 · 켜기 대화상자 · 에이전트 상세에 카드
- [x] 다섯 사전(`agentGameSwitch`) · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [x] 실제 백엔드 + 브라우저: 끄기 → 카드의 줄 → 켜기 · `AGENT_WRITE`가 없는 계정에는 버튼 없음
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
- 2026-12-16 admin-frontend-v2 PR #120 머지(main `604e046`) — `pnpm api:sync`(xgs-api-v2@373ac6e) · `features/agent-game-switch`(새 폴더 — `schema.ts` · `api.ts` · `queries.ts` · `write-error.ts` · `agent-disabled-games-card.tsx` · `agent-game-switch-dialog.tsx`) · 에이전트 상세에 카드 · 다섯 사전(`agentGameSwitch`).
  - **확인한 것**: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` 통과(테스트 파일 335 · 테스트 2,489 · 새 feature 3파일). 실제 백엔드 + 브라우저(한국어 · `/agent/list/1`): `admin` — 카드의 머리 8개(동작 포함) · "이 에이전트에서 꺼 둔 게임이 없습니다." · "게임 끄기" → 대화상자에 이 에이전트에서만 막힌다는 안내 · 빈 입력 "게임 ID 를 입력하세요." · "사유를 입력하세요."(보내지 않음) · 없는 게임 → 토스트 "그런 에이전트나 게임이 없습니다. 게임 ID 를 확인하세요."(대화상자 그대로) · `dev-slot-olympus`(전체 스위치가 꺼진 게임) 끄기 성공 → 토스트 · 줄에 "꺼짐 | 예 | 끈 일시 | admin | 사유(앞뒤 공백 떼임) | 켜기" · "1개" · 같은 게임을 다시 끄기 → "이미 그 상태입니다…" · 줄의 "켜기" → 전체 스위치 · 실행 가능이 따로라는 안내 · 켜기 성공 → 빈 카드 · "0개". `viewer` — 머리 7개 · 버튼 0 · 직접 부른 PUT 403 + 10003. 콘솔 오류 0 · 관리자 API ERROR 로그 0 · 감사 로그 SUCCESS 2 · FAILED 2 · DENIED 1. 확인 뒤 로컬 DB를 되돌렸다(감사 948 / 로그인 25 · 꺼진 행 0).
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 한국어 밖의 네 언어 화면 · `ops1`(`OPERATOR`)으로 본 화면(권한은 0058의 API 확인에서 봤다) · 21줄이 넘는 쪽 넘기기(테스트로만) · 브라우저의 입력은 타자가 아니라 스크립트로 값을 넣었다.
  - **남은 것**: 게임을 골라서 끄는 UI(지금은 게임 ID를 글자로 받는다 — 에이전트별 상태를 싣는 게임 목록 API가 없다) · 여러 게임 한 번에 · 게임사 단위 · `AGENT_WRITE`(`SUPER` · `OPERATOR`)가 맞는지(사용자 결정 대기).
