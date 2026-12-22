# 0139 — 에이전트별 게임 여러 개 한 번에 끄고 켜기

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0058 · 0059(에이전트별 게임 ON/OFF) · 0135(여러 게임 한 번에 켜고 끄기)

## 무엇을 · 왜
에이전트별 게임 ON/OFF는 게임 하나씩만 됐다 — 한 에이전트에서 게임 수십 개를 빼 달라는 요청은 같은 대화상자를 그만큼 되풀이해야 했다. 0135가 전체 스위치에 한 일을 에이전트별 스위치에 한다(0135가 "없다"고 적어 둔 것).

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 다시 청해, 남은 후보 둘(보존 정책 행의 일수 · 알림 웹훅과 임계의 관리자 쓰기)은 결정이 필요해 두고 **결정 없이 할 수 있는 이 작업을 골랐다.** 아래는 0135의 틀을 그대로 따른 것이다.
- 주소 `PUT /admin/agents/{agentId}/games/enabled` · 권한은 한 건과 같은 `AGENT_WRITE`(`SUPER` · `OPERATOR`) · 한 번에 200개까지.
- **전부 되거나 아무것도 안 된다** · 모르는 게임이 하나라도 섞였으면 아무것도 바꾸지 않는다 · **이미 그 값인 게임은 건드리지 않는다**(꺼진 게임의 사유 · 관리자 · 시각을 덮지 않는다).
- 응답은 수뿐이다(어느 게임이 바뀌었는지는 감사 로그).
- 화면에서 끌 게임은 **게임 ID 를 글자로** 받는다(한 건 끄기와 같은 방식 — 카드에는 꺼진 게임만 있어 고를 목록이 없다). 켤 게임은 카드의 줄에서 고른다.
- 하부 에이전트까지 · 조건(게임사 · 분류)에 맞는 전부 · 에이전트 세션은 열지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `setAgentGamesEnabled` `PUT /admin/agents/{agentId}/games/enabled` — 권한 `AGENT_WRITE` · 본문 `AgentGamesEnabledRequest{gameIds(1~200), enabled, reason}` → 200 `AgentGamesEnabledResult{agentId, enabled, requestedCount, changedCount, unchangedCount}` · 404 + 10005(없는 에이전트) · 422 `AGENT_GAME_BULK_UNKNOWN_GAME` · `AGENT_GAME_BULK_UNCHANGED`.

## 백엔드 — xgs-api-v2 (PR #145)
- [x] `AgentGameSwitchService.changeAll` · `AgentGameSwitchRepository.knownGames` · `disableAll`(`INSERT … SELECT … ON CONFLICT DO NOTHING RETURNING` — 같은 사유 · 관리자 · 시각) · `enableAll`(`DELETE … RETURNING`) · `AgentGameBulkSwitchChange` · DTO 둘 · 마이그레이션 · 새 인덱스 없음
- [x] 감사 로그 한 줄: 대상 `agent_game_disabled` · 대상 ID = 에이전트 ID · 뒤 상태에 바뀐 게임 ID 전부 · 켤 때는 앞 상태에 지운 행의 값
- [x] 테스트: `AgentGameBulkSwitchServiceTest` · `AgentGamesBulkSwitchApiTest` · `AgentGameSwitchIT`
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #172)
- [x] `pnpm api:sync` · `features/agent-game-switch`: `setEnabledInBulk` · `useAgentGamesBulkWrite` · `parseGameIds` · `agent-games-bulk-dialog.tsx`
- [x] "꺼진 게임" 카드: "여러 게임 끄기"(게임 ID 들 — 줄바꿈 · 쉼표 · 공백 · 같은 것은 한 번 · 모양과 수만 본다) · 줄의 선택 칸 + "선택한 게임 켜기"(게임 ID 로 기억 · 끝나면 비운다) — `AGENT_WRITE`가 있을 때만
- [x] 화면은 그 게임이 지금 꺼져 있는지 가리지 않는다 · 수는 서버 값 그대로 · 거절은 서버의 `rule`로 문구
- [x] 사전 다섯 · 테스트 · README · `CLAUDE.md` (새 주소 · 메뉴 · 목 없음)

## 확인한 것
- 백엔드 `updateOpenApi build -PintegrationTests=true` 통과(Docker · JDK 25).
- 실제 앱(로컬 DB · 에이전트 3): 모르는 게임 섞임 → 422이고 행 없음 · 셋 끄기(하나는 이미 꺼짐) → 바뀐 수 2 · 그대로 1 · 먼저 끈 사유 그대로 · 두 줄의 시각이 같다 · 같은 멱등 키 → 같은 응답 · 전부 이미 꺼짐 → 422 · 없는 에이전트 404 · 빈 목록 400 + 10013 · `OPERATOR`로 넷 켜기(하나는 꺼져 있지 않음) → 바뀐 수 3 · 그대로 1 · 감사 로그(앞 상태에 지운 행) · 오류 로그 0줄.
- 프론트 `format:check` · `typecheck` · `lint` · `test`(425 파일 · 3,186개) 통과.
- 브라우저(백엔드 모드): 모르는 게임 → 규칙의 문구이고 대화상자가 남는다 · 셋 끄기 → 줄 셋 · 줄 셋을 골라 켜기 → 카드가 비고 선택이 비워진다.

## 확인하지 못한 것
- "이미 꺼져 있던 N개" 문구의 브라우저 표시 · 쪽을 넘긴 선택 · 권한이 없는 계정의 화면(셋 다 테스트로만) · 한국어 밖의 언어 · 200개 가까운 요청 · 같은 게임을 두 관리자가 동시에 바꾸는 경우.

## 남긴 것
- 하부 에이전트까지 한 번에 · 조건에 맞는 전부를 바꾸는 길 · 에이전트 세션 · 게임 목록에서 골라 한 에이전트에서 끄는 길.
