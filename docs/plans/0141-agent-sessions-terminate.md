# 0141 — 에이전트의 게임 세션 일괄 종료

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0130(게임 세션 강제 종료) · 0133(회원 단위 일괄 종료)

## 무엇을 · 왜
세션은 한 건(0130) · 회원 하나(0133)까지만 한 번에 끝낼 수 있었다. 에이전트의 세션을 한꺼번에 끊어야 할 때(계약 종료 · 사고 대응)는 회원마다 되풀이해야 했다. 0133이 "없다"고 적어 둔 에이전트 단위를 연다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 다시 청해, 결정이 필요한 후보 둘(보존 정책 행의 일수 · 알림 웹훅과 임계의 관리자 쓰기)은 두고 결정 없이 할 수 있는 이 작업을 골랐다. 0133의 틀을 따르고 **가장 좁게** 정했다.
- **그 에이전트의 자기 회원만이다 — 하부 에이전트의 회원은 건드리지 않는다.** 하부까지는 에이전트마다 한 번씩 부른다(넓히려면 알려 주면 된다).
- 권한은 `SESSION_TERMINATE` 그대로(`SUPER` · `OPERATOR`) · 마이그레이션 없음.
- **에이전트도 회원도 막지 않고 비활성과 묶지 않았다**(비활성으로 한다고 세션이 끊기지 않고, 세션을 끊는다고 비활성이 되지 않는다 — 비활성인 에이전트에도 한다).
- 살아 있는 세션이 없으면 422 `AGENT_NO_LIVE_SESSION`(0133과 같은 방식).
- 응답은 끝낸 세션의 수와 그 회원의 수다. 감사 로그의 세션 ID는 **1000개까지만** 싣는다(넘으면 잘렸다고 적는다 · 수는 전부).
- 에이전트 세션에는 열지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `terminateAgentGameSessions` `POST /admin/agents/{agentId}/terminate-sessions` — 권한 `SESSION_TERMINATE` · 본문 `GameSessionTerminateRequest{reason}` → 200 `AgentSessionsTerminateResult{agentId, terminatedCount, memberCount}` · 404 + 10005 · 422 `AGENT_NO_LIVE_SESSION`.

## 백엔드 — xgs-api-v2 (PR #146)
- [x] `GameSessionTerminateService.terminateAllOfAgent` · `GameSessionQueryRepository.agentExists` · `terminateOfAgent`(조건부 UPDATE 한 번 — `UPDATE game_session … FROM member WHERE m.agent_id = …` · 새 인덱스 없음) · `AgentSessionController` · DTO
- [x] 감사 로그 한 줄: 대상 `agent` · 대상 ID = 에이전트 ID · 뒤 상태에 끝낸 세션 ID(1000개까지)
- [x] 테스트: `GameSessionTerminateServiceTest` · `AgentSessionsTerminateApiTest` · `GameSessionTerminateIT`
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #174)
- [x] `pnpm api:sync` · `features/agent-list`: `terminateSessions` · `useAgentSessionsTerminate` · `agentSessionsWriteMessage` · `agent-sessions-terminate-dialog.tsx`
- [x] 에이전트 상세의 이름 옆 "세션 종료"(`SESSION_TERMINATE`가 있을 때만) — 화면은 살아 있는 세션을 세지 않고 수는 서버 값 그대로
- [x] 사전 다섯 · 테스트 · README · `CLAUDE.md` (새 주소 · 메뉴 · 목 없음)

## 확인한 것
- 백엔드 `updateOpenApi build -PintegrationTests=true` 통과(Docker · JDK 25).
- 실제 앱(로컬 DB · `OPERATOR` 계정 · 살아 있는 세션이 없던 에이전트 1에 세션 다섯을 넣고): 자기 회원 둘의 살아 있는 셋만 끝남(만료된 것 · 다른 에이전트의 것은 그대로) · 같은 멱등 키 → 같은 응답 · 다시 → 422 · 없는 에이전트 404 · 빈 사유 400 + 10013 · 세션 목록에 `TERMINATED` · 감사 로그 · 오류 로그 0줄.
- 프론트 `format:check` · `typecheck` · `lint` · `test`(427 파일 · 3,199개) 통과.
- 브라우저(백엔드 모드): 끝낸 수 · 회원의 수의 알림과 닫힘 · 다시 누르면 규칙의 문구이고 대화상자가 남는다.
- 넣은 시험 세션은 모두 지웠다(로컬 DB의 세션 수는 넣기 전과 같다).

## 확인하지 못한 것
- **회원이 아주 많은 에이전트에서의 시간**(재지 않았다 — 아래 "나중에 확인한 것") · 세션 1000개를 넘는 종료(단위 테스트로만) · 하부가 여러 단계인 계층 · 권한이 없는 계정의 화면(테스트로만) · 한국어 밖의 언어.
- 실제 앱 확인에서 없는 에이전트 호출 하나가 응답 없이 끝난 적이 있다(curl 000 · 서버 로그와 감사 로그에 흔적 없음). 다시 두 번 불러 404 + 10005를 봤고 원인은 찾지 못했다.

## 나중에 확인한 것 (2026-12-22 · xgs-api-v2 PR #147)
- **하부 에이전트의 회원이 남는 것은 처음부터 확인되고 있었다.** 통합 테스트 · 실제 앱 확인이 "다른 에이전트"로 쓴 회원 3의 에이전트(3)는 시드에서 에이전트 1의 직속 하부다 — 처음 기록에 "하부 관계로는 보지 않았다"고 적은 것이 틀렸다. PR #147이 테스트의 이름을 바꾸고 그 상위 관계를 단언하게 했다(본 코드 변경 없음).
- **실행 계획**(로컬 DB — 회원 199 · 세션 197 · 트랜잭션 안에서 돌리고 롤백): 이 크기에서는 두 표 모두 순차로 읽는다(2.5ms). 순차 읽기를 끄면 회원은 `member_agent_external_uk`(`agent_id` 조건)로 읽고, 세션은 회원별 인덱스가 아니라 `game_session_expires_ix`로 **살아 있는 세션 전부**를 읽어 해시로 맞춘다. 즉 큰 표에서 어느 계획을 고를지는 여기서 알 수 없다 — 최악은 살아 있는 세션 전체를 한 번 읽는 것이고(만료된 세션은 인덱스 조건에서 빠진다), 그 시간은 실제 규모의 데이터에서 재야 한다.

## 남긴 것
- 하부 에이전트까지 한 번에(→ 2026-12-22 계획서 0145가 열었다) · 게임사나 통화로 좁힌 종료 · 에이전트 세션 · 비활성과 함께 끊는 선택지.
