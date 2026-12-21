# 0133 — 회원의 게임 세션 일괄 종료

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R5 · 앞선 계획서: 0130(게임 세션 강제 종료 — "회원 · 에이전트 단위로 한 번에 끊기는 없다") · 0052(회원 차단 — "차단 때 세션 끊기는 없다") · 0035(에이전트의 세션 종료)

## 무엇을 · 왜
운영자가 회원 한 명의 게임을 끊으려면 지금은 게임 세션 화면에서 그 회원의 살아 있는 세션을 하나씩 종료해야 한다(0130). 부정 이용을 확인하고 회원을 차단할 때가 그 경우다 — 차단은 새로 들어오는 문만 닫고 진행 중인 세션을 끊지 않는다. 한 회원의 살아 있는 세션을 한 번에 끝내는 쓰기와 회원 상세의 버튼을 더한다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 남은 작은 것 가운데 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **회원 단위만 한다.** 에이전트 단위(그 에이전트의 모든 회원의 세션)는 하지 않았다 — 한 번에 끊기는 세션이 훨씬 많고, 에이전트를 멈추는 길(비활성)이 이미 새 차감을 막는다.
- **주소는 회원 아래다**: `POST /admin/members/{memberId}/terminate-sessions`. 권한은 한 건 종료와 같은 `SESSION_TERMINATE`(`SUPER` · `OPERATOR`) — 새 권한 · 마이그레이션 없음.
- **그 회원의 모든 게임사 · 게임 · 통화의 살아 있는 세션 전부다**(조건으로 좁히지 않는다 — 좁혀 끊는 것은 세션 화면의 한 건 종료가 한다).
- **살아 있는 세션이 없으면 422 `MEMBER_NO_LIVE_SESSION`이다**(200 + 0이 아니다) — 다른 쓰기의 "바뀌는 것이 없다"와 같은 틀이고, 감사 로그에 성공한 빈 줄이 쌓이지 않는다.
- **응답은 끝낸 수뿐이다**(`memberId` · `terminatedCount`). 어느 세션인지는 감사 로그의 뒤 상태(`terminatedSessionIds`)에 남는다.
- **회원을 막지 않는다 · 차단과 묶지 않는다.** 차단하면서 끊으려면 두 번 누른다(차단 → 세션 종료) — 한 동작으로 묶으면 차단만 하려던 운영자가 세션을 끊게 된다.
- **화면은 살아 있는 세션을 세지 않는다** — 버튼은 권한이 있으면 언제나 있고, 없으면 서버의 422로 안내한다.
- 에이전트 세션에는 열지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `terminateMemberGameSessions` `POST /admin/members/{memberId}/terminate-sessions` — 권한 `SESSION_TERMINATE` · 본문 `GameSessionTerminateRequest`(사유 · 필수 · 1~500자) → `MemberSessionsTerminateResult{memberId, terminatedCount}`.
- 404 + 10001(없는 회원) · 422 + `MEMBER_NO_LIVE_SESSION`.

## 백엔드 — xgs-api-v2 (PR #139)
- [x] `GameSessionTerminateService.terminateAllOfMember` · `GameSessionQueryRepository.memberExists` · `terminateOfMember`(조건부 UPDATE 한 번 · `RETURNING` · 살아 있다는 조건은 한 건 종료와 같다 · `game_session_member_ix` — 새 인덱스 없음) · `MemberSessionsTermination`
- [x] `MemberController.terminateSessions` · `MemberSessionsTerminateResult` · 감사 대상 `member` · 대상 ID = 회원 ID · 뒤 상태에 끝낸 세션 ID 전부
- [x] 테스트: 서비스 +3 · `GameSessionTerminateIT` +2(앱 계정) · `MemberSessionsTerminateApiTest` 4
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #166)
- [x] `pnpm api:sync` · `features/member-list`: `terminateSessions` · `useMemberSessionsTerminate`(세션 목록의 조회를 버린다) · `memberSessionsWriteMessage` · `MemberSessionsTerminateDialog`
- [x] 회원 상세의 "세션 종료" 버튼(권한 `SESSION_TERMINATE`이 있을 때만 · 차단된 회원에게도) · 사전 다섯
- [x] 테스트 · README

## 완료 조건
- [x] 살아 있는 세션 둘 · 닫힌 것 · 만료된 것 · 다른 회원의 것이 있을 때 그 회원의 살아 있는 둘만 끝난다
- [x] 다시 부르면 422 `MEMBER_NO_LIVE_SESSION`이고 첫 표시는 그대로다
- [x] 화면에서 버튼 → 사유 → 끝낸 수의 안내 · 게임 세션 화면에서 그 세션들이 "종료"

## 하지 않는 것 · 알려진 한계
- 에이전트 단위의 일괄 종료 · 게임사나 통화로 좁힌 종료 · 종료 되돌리기 · 게임사 종료 호출은 없다.
- 차단과 한 동작으로 묶지 않았다.
- 끝낸 직후 회원이 다시 실행하면 새 세션이다(막는 것은 차단).
- 세션이 아주 많은 회원은 그만큼의 행을 한 문장에서 고친다(세션은 실행마다 한 줄이고 만료 뒤 30일에 지워진다).

## 세션 로그
- 2026-12-21 백엔드 PR #139 · 프론트 PR #166. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker — 1,471건 · 실패 0 · 첫 실행은 내가 쓴 통합 테스트의 컴파일 오류로 실패해 고쳤다) · 프론트 `format:check` · `typecheck` · `lint` · `test`(418 파일 · 3,129건).
- 2026-12-21 실제 앱(관리자 API jar · 로컬 PG): 회원 5에게 살아 있는 세션 둘 · 만료된 것 하나, 회원 4에게 하나를 넣고 불렀다 — 200 + `terminatedCount: 2` · 그 둘에만 종료 시각과 운영자 · 나머지는 그대로 · 다시 부르면 422 `MEMBER_NO_LIVE_SESSION` · 없는 회원 404 + 10001 · 사유 없음 400 + 10013 · 세션 없음 401 · 감사 로그의 뒤 상태에 끝낸 세션 ID 둘(거절된 호출은 `FAILED` 한 줄).
- 2026-12-21 브라우저(프론트 백엔드 모드 · 운영자 계정): 회원 #5 상세의 "세션 종료" → 대화상자의 안내 → "게임 세션 2개를 종료했습니다" → 다시 보내면 "살아 있는 게임 세션이 없습니다"이고 대화상자는 열린 채 → 게임 세션 화면에서 그 둘이 "종료됨".
- 보지 않은 것: 끝낸 세션으로 온 실제 콜백이 10002를 받는지(한 건 종료와 같은 열을 찍는다는 것까지만) · 권한이 없는 계정의 실제 화면(단위 테스트로만) · 한국어 밖의 네 언어 화면 · 세션이 아주 많은 회원.
- 로컬 DB에 남은 것: 시험 세션은 지웠다. 감사 로그 줄은 남았다.
