# 0131 — 에이전트 서브트리 일괄 비활성 · 해제

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R5 · 앞선 계획서: 0050 · 0051(에이전트 비활성 · 해제 — 한 건)

## 무엇을 · 왜
에이전트 비활성(D16 · 0050)은 해당 에이전트만 바꾼다 — 하부는 그대로다. 상위 에이전트와 그 아래 전부를 멈춰야 할 때(미수금 · 사고 대응) 운영자는 하부를 하나씩 찾아 눌러야 했고, 풀 때도 어느 것이 그때 함께 건 것인지 기억해야 했다. 한 에이전트와 그 모든 하부를 **한 번에** 멈추고, **그때 함께 건 것만** 한 번에 푸는 길을 둔다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 앞서 후보로 남아 있던 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **한 건 비활성은 그대로 두고 오퍼레이션 둘을 더했다**(`…/suspend-subtree` · `…/activate-subtree`) — 기존 오퍼레이션에 옵션을 더하지 않았다(응답의 형태가 다르다).
- **권한은 `AGENT_SUSPEND` 그대로**(`SUPER`만) — 새 권한을 만들지 않았다.
- **일괄 비활성은 활성인 것만 바꾼다** — 이미 비활성인 에이전트의 사유 · 시각은 덮지 않는다(맨 위 에이전트여도). 맨 위가 이미 비활성이어도 활성인 하부는 건다. 활성인 것이 하나도 없으면 422.
- **일괄 해제는 "그때 함께 건 것"만 푼다** — 이를 위해 행에 표시를 적는다(`agent.suspended_with_agent_id` = 일괄 비활성의 맨 위 에이전트 · V0065). 해제 대상은 맨 위 에이전트 자신(비활성이면 · 어떻게 걸렸든) + 표시가 그 에이전트인 하부다. 따로 비활성으로 둔 하부는 그대로이고 그 수를 응답에 싣는다.
- **가운데 마디에서 부른 일괄 해제는 위에서 건 하부를 풀지 않는다**(표시가 위 에이전트다) — 그 마디 자신만 풀린다. 하부 하나만 먼저 푸는 것은 한 건 해제로 한다(표시도 지워진다).
- **사유 하나를 바뀐 에이전트 모두에 적는다**(같은 시각). 하부마다의 감사 줄은 없다 — 감사 로그 한 줄의 뒤 상태에 바뀐 에이전트 ID 전부를 싣는다.
- **전부 되거나 아무것도 안 된다**(한 트랜잭션 · 서브트리의 행을 에이전트 ID 순서로 잠근다).
- **에이전트 세션에는 열지 않았다**(`@AgentScoped` 없음 — 한 건 비활성도 열려 있지 않다).
- **화면은 대화상자의 체크박스 하나다** — 버튼은 그대로 서버 상태의 반대 하나라서, 이미 비활성인 에이전트의 활성 하부만 거는 길은 화면에 없다(API는 받는다).

## 계약 변경 (`openapi/admin-api.json`)
- `suspendAgentSubtree` `POST /admin/agents/{agentId}/suspend-subtree` · `activateAgentSubtree` `POST /admin/agents/{agentId}/activate-subtree` — 본문 `AgentStatusRequest{reason}` → `AgentSubtreeStatusResult{agent: AgentDetail, subtreeCount, changedCount, untouchedSuspendedCount}` · 권한 `AGENT_SUSPEND` · `X-Idempotency-Key`.
- 오류: 404 + 10005(없는 에이전트) · 422 `AGENT_SUBTREE_ALREADY_SUSPENDED`(활성인 것이 없다) · `AGENT_SUBTREE_NOTHING_TO_ACTIVATE`(풀 것이 없다) · 403 + 10003 · 409 + 10004.
- `AgentDetail`에 `suspendedWithAgentId`(없을 수 있다 — 비활성이 아니거나 한 건 비활성이면 null).

## 백엔드 — xgs-api-v2 (PR #137)
- [x] V0065: `agent.suspended_with_agent_id` + CHECK(활성인 행에는 표시가 없다). 새 인덱스 · 권한 없음
- [x] `AgentRepository.lockSubtree`(재귀 CTE · 깊이 10 · ID 순서 `FOR UPDATE`) · `suspendAll` · `activateAll` · 한 건 `activate`도 표시를 지운다
- [x] `AgentCommandService.suspendSubtree` · `activateSubtree` · `AgentSubtreeStatusChange` · `AgentController`의 둘 · `AgentSubtreeStatusResult`
- [x] 테스트: `AgentCommandServiceTest` +4 · `AgentStatusIT` +1(앱 계정 — 가지 넷 · 따로 비활성인 하부 · 가운데 마디 · 한 건 해제) · `AgentStatusApiTest` +2 · `MigrationIT` · 계약 테스트
- [x] `CLAUDE.md` · 스냅샷

## 프론트 — admin-frontend-v2 (PR #164)
- [x] `pnpm api:sync`(xgs-api-v2@c885436) · `agentListApi.changeSubtreeStatus` · `useAgentSubtreeStatusWrite` · 규칙 코드 둘
- [x] `agent-status-dialog.tsx`: 체크박스 "하부 에이전트도 함께" — 직속 하부가 있는 에이전트(서버 값 `childAgentCount`)에만 · 켜면 안내가 바뀐다 · 결과의 수는 서버 값 그대로
- [x] 에이전트 상세: 일괄 비활성으로 걸린 에이전트에 "일괄 비활성화" 줄(다른 에이전트면 그 상세로 가는 링크)
- [x] 사전 다섯 언어 · 테스트 · README · `CLAUDE.md`. 새 주소 · 메뉴 · 목 없음

## 효과 (이미 있는 판정이 낸다 — 0050)
바뀐 에이전트마다: 에이전트 API 전부 403 + 10015 · 새 차감 · 충전 10015 · 에이전트 쪽 관리자의 로그인 · 세션이 끊긴다. 진행 중인 라운드의 지급 · 취소 · `end_round`는 계속 받는다. 잔액은 움직이지 않는다.

## 하지 않는 것 · 알려진 한계
- 잠근 뒤에 새로 만들어진 하부는 활성으로 남는다(일괄 비활성은 그 순간의 계층을 본다 · 비활성인 상위 아래에도 에이전트를 만들 수 있다 — 0081).
- 하부만(맨 위를 빼고) 바꾸기 · 이미 비활성인 하부의 사유 덮기 · 예약 · 하부마다의 감사 줄 · 에이전트 세션의 일괄 비활성은 없다.
- 화면에서 이미 비활성인 에이전트의 활성 하부만 거는 길은 없다. → 계획서 0142가 열었다("하부 비활성화" 버튼).
- 어느 하부가 바뀌었는지는 응답에 수만 있고 ID는 감사 로그에 있다.

## 세션 로그
- 2026-12-21 백엔드 PR #137 · 프론트 PR #164. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker) — 첫 실행에서 이 작업과 무관한 `AdminTotpIT` 한 건이 30초 걸음의 경계에 걸려 떨어졌고 다시 돌려 전부 통과했다(그 테스트는 고치지 않았다). 프론트 `format:check` · `typecheck` · `lint` · `test`(417 파일 · 3,119건).
- 2026-12-21 실제 앱(관리자 API jar · 로컬 PG · V0065 적용 · 앱 계정): 에이전트 1의 일괄 비활성 200(대상 3 · 바뀐 것 2 · 그대로 1 — 시드에서 비활성이던 4는 사유 그대로) · 다시 422 `AGENT_SUBTREE_ALREADY_SUSPENDED` · 가운데 마디(3)의 일괄 해제 200 · 1의 일괄 해제 200 · 다시 422 `AGENT_SUBTREE_NOTHING_TO_ACTIVATE` · 없는 에이전트 404 + 10005 · 감사 로그(성공 줄의 `changedAgentIds` · 거절 줄).
- 2026-12-21 브라우저(프론트 백엔드 모드 → 관리자 API): `SUPER` 로그인 → 에이전트 1 상세 → "비활성화" → 체크박스를 켜면 안내가 바뀜 → 사유 → 토스트의 수가 서버 값과 같음 · 상세에 "이 에이전트의 일괄 비활성화" → "비활성 해제" + 체크박스 → 해제. **클릭과 입력은 DOM으로 했다**(사람 손의 클릭 · 타이핑은 보지 않았다).
- 보지 않은 것: 두 일괄 쓰기가 동시에 올 때의 줄 서기 · 하부가 아주 많은 에이전트의 실행 시간 · 일괄 비활성 뒤 실제 에이전트 API가 403 + 10015를 내는 것(이미 있는 판정이고 바꾸지 않았다) · 다른 에이전트의 일괄 비활성으로 걸린 에이전트의 상세 링크(테스트로만) · 네 언어의 화면.
- 로컬 DB에 남은 것: V0065 적용. 에이전트 1 · 3은 확인 뒤 활성으로 돌아왔고 4는 시드 그대로 비활성이다.
