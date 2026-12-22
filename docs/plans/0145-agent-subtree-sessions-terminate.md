# 0145 — 에이전트와 하부의 게임 세션 일괄 종료

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0141(에이전트의 게임 세션 일괄 종료 — "하부 에이전트까지 한 번에"를 남겼다) · 0131(서브트리 일괄 비활성 — 화면의 체크박스가 같은 틀)

## 무엇을 · 왜
에이전트 단위 일괄 종료(0141)는 그 에이전트의 자기 회원만 끝낸다. 계층 전체의 세션을 끊어야 할 때(상위 에이전트의 계약 종료 · 사고 대응)는 하부마다 되풀이해야 했다. 하부까지 한 번에 끝내는 오퍼레이션을 더한다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 다시 청해, 결정이 필요한 후보(알림 웹훅과 임계의 관리자 쓰기 · 1차 게임사)는 두고 결정 없이 할 수 있는 이 작업을 골랐다. 0141 · 0131의 틀을 따르고 **가장 좁게** 정했다.
- **새 오퍼레이션 하나다 — 0141의 오퍼레이션은 그대로다**(자기 회원만). 주소는 일괄 비활성(`…/suspend-subtree`)을 따라 `…/terminate-sessions-subtree`.
- **하부는 계산하는 순간의 계층이다**(비활성인 에이전트 포함 · 깊이 10 — `AgentScope`와 같다). 맨 위 에이전트에게 세션이 없어도 하부에 있으면 끝낸다.
- 권한은 `SESSION_TERMINATE` 그대로(`SUPER` · `OPERATOR`) · 마이그레이션 · 새 인덱스 없음.
- **서브트리 일괄 비활성과 묶지 않았다.** 비활성으로 한다고 세션이 끊기지 않고, 세션을 끊는다고 비활성이 되지 않는다 — 둘 다 하려면 따로 부른다(화면도 대화상자가 따로다).
- 계층 어디에도 살아 있는 세션이 없으면 422 `AGENT_SUBTREE_NO_LIVE_SESSION`.
- 응답은 끝낸 세션의 수 · 그 회원의 수 · **그 회원들이 속한 에이전트의 수**(`agentCount` — 세션이 끝난 에이전트만 센다 · 하부 전체의 수가 아니다). 에이전트별 내역은 응답에 없다.
- 감사 로그는 한 줄이다(대상 `agent` · 대상 ID = 맨 위 에이전트 · 뒤 상태에 `subtree: true` · 끝낸 세션 ID와 에이전트 ID — 각각 1000개까지 · 넘으면 잘렸다고 적는다).
- 화면은 새 버튼이 아니라 **같은 "세션 종료" 대화상자의 체크박스 "하부 에이전트도 함께"**다 — 직속 하부가 있는 에이전트에만 그린다(0131과 같다).
- 에이전트 세션에는 열지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `terminateAgentSubtreeGameSessions` `POST /admin/agents/{agentId}/terminate-sessions-subtree` — 권한 `SESSION_TERMINATE` · 본문 `GameSessionTerminateRequest{reason}` → 200 `AgentSubtreeSessionsTerminateResult{agentId, terminatedCount, memberCount, agentCount}` · 404 + 10005 · 422 `AGENT_SUBTREE_NO_LIVE_SESSION`. 더해진 줄뿐이다.

## 백엔드 — xgs-api-v2 (PR #150)
- [x] `GameSessionQueryRepository.terminateOfAgentSubtree`(0141과 같은 조건부 UPDATE 한 번 — 에이전트의 조건만 재귀 CTE) · `GameSessionTerminateService.terminateAllOfAgentSubtree` · `AgentSessionController` · DTO
- [x] 테스트: `GameSessionTerminateServiceTest`(수 · 감사 상태 · 1000개 상한 · 규칙 · 404) · `AgentSubtreeSessionsTerminateApiTest` · `GameSessionTerminateIT`(세 단계 · 비활성인 에이전트 · 계층 밖은 남는다 · 하부에서 부르면 그 아래만)
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #181)
- [x] `pnpm api:sync` · `features/agent-list`: `terminateSubtreeSessions` · `useAgentSubtreeSessionsTerminate` · 규칙 문구 · `agent-sessions-terminate-dialog.tsx`의 체크박스
- [x] 켜면 안내가 바뀌고 하부까지의 오퍼레이션으로 보낸다 — 끝낸 세션 · 회원 · 에이전트의 수는 서버 값 그대로(화면은 하부를 세지 않는다)
- [x] 사전 다섯 · 테스트 · README · `CLAUDE.md` (새 주소 · 메뉴 · 목 없음)

## 확인한 것
- 백엔드 `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker · 첫 빌드) — `GameSessionTerminateIT` 8 · `GameSessionTerminateServiceTest` 12 · `AgentSubtreeSessionsTerminateApiTest` 4 · `ContractConformanceTest` 2.
- 로컬 PG(앱 계정 역할 · 트랜잭션 안에서 돌리고 되돌림): 에이전트 1과 그 하부 3의 회원에게 넣은 세션은 끝나고 계층 밖(에이전트 5)의 회원의 것은 남는다 · 앞뒤의 살아 있는 세션 수는 같다(194). 실행 계획(순차 읽기를 끄고 본 것)에서 하부는 `agent_parent_ix`로 내려가고, 세션은 0141과 같이 `game_session_expires_ix`로 살아 있는 세션을 읽어 해시로 맞춘다.
- 프론트 `format:check` · `typecheck` · `lint` · `test`(423 파일 · 3,169건) 통과.

## 확인하지 못한 것
- **실제 앱(jar)을 띄운 호출과 브라우저의 화면**(이번에는 띄우지 않았다 — 테스트와 DB의 쿼리 확인까지다) · 감사 로그에 실제로 적힌 한 줄.
- 큰 계층 · 살아 있는 세션이 아주 많을 때의 시간(0141의 "나중에 확인한 것"과 같은 한계 — 최악은 살아 있는 세션 전체를 한 번 읽는다).
- 한국어 밖의 문구(화면에서 보지 않았다).

## 남긴 것
- 잡는 사이에 새로 만들어진 하부 · 게임사나 통화로 좁힌 종료 · 에이전트 세션 · 비활성과 함께 끊는 선택지 · 에이전트별 내역.
