# 0130 — 관리자의 게임 세션 강제 종료

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R5 · 앞선 계획서: 0035(에이전트의 세션 종료 — 같은 일을 회원 · 게임사 · 통화로) · 0063 · 0064(게임 세션 조회 · 화면)

## 무엇을 · 왜
게임 세션은 관리자 화면에서 볼 수만 있었다(0063 — "한 건 조회 · 강제 종료는 없다"). 세션을 끊는 길은 에이전트의 `POST /api/v1/game/quit`뿐이라, 운영자가 수상한 세션 하나를 멈추려면 에이전트에게 부탁하거나 회원을 차단해야 했다(차단은 새 실행까지 막는다). 운영자가 **살아 있는 세션 하나**를 화면에서 끝내게 한다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 앞서 후보로 적었던 것 가운데 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **이 작업을 다음으로 골랐다**(남은 후보: 에이전트 서브트리 일괄 비활성).
- **새 권한 `SESSION_TERMINATE`** — `SUPER` · `OPERATOR`(V0064). 회원 차단(`MEMBER_BLOCK`)과 같은 두 역할이다. `VIEWER`와 에이전트 쪽 역할에는 없다.
- **세션 하나씩만** — 회원 · 에이전트 단위로 한 번에 끊는 길은 두지 않았다.
- **사유 필수**(1~500자 · 감사 로그에만 남는다 — 세션 표에 사유 열을 더하지 않았다).
- **종료한 운영자를 `game_session.terminated_by`에 적는다**(V0004부터 있던 빈 열). 조회 응답에는 싣지 않았다(계약에 새 필드 없음 — 누가 끊었는지는 감사 로그로 본다).
- **에이전트 · 게임사에게 알리지 않는다**(콜백 없음). 돈은 움직이지 않고 트랜스퍼의 게임사 지갑도 그대로다.
- **에이전트 세션에는 열지 않았다**(`@AgentScoped` 없음 — 에이전트는 자기 API의 세션 종료를 쓴다).
- 살아 있지 않은 세션(이미 종료 · 닫힘 · 만료)은 **422 `GAME_SESSION_NOT_LIVE`** — 0035처럼 "끝낼 것이 없어도 200"으로 하지 않았다(운영자의 쓰기는 무엇이 바뀌었는지가 분명해야 한다).

## 계약 변경 (`openapi/admin-api.json`)
- `terminateGameSession` `POST /admin/game-sessions/{sessionId}/terminate` — 본문 `GameSessionTerminateRequest{reason}` → `GameSession`(끝난 세션 · `state: TERMINATED`) · 권한 `SESSION_TERMINATE` · `X-Idempotency-Key`.
- 오류: 404 + 10005(없는 세션 — 지워진 것 포함) · 422 `GAME_SESSION_NOT_LIVE` · 403 + 10003 · 409 + 10004(멱등 키).
- 조회(`listGameSessions`)의 형태는 그대로다.

## 백엔드 — xgs-api-v2
- [x] V0064: 권한 `SESSION_TERMINATE` + 역할 둘(테이블 · 인덱스 변경 없음)
- [x] `domain/launch`: `GameSessionTerminateService` · `GameSessionTermination` · `GameSessionQueryRepository.find` · `terminate`(조건부 UPDATE 한 번 — 조회의 `LIVE`와 같은 조건 · DB 시각)
- [x] `GameSessionController.terminateGameSession` · `GameSessionTerminateRequest` · 감사 대상 `game_session`(대상 ID = 세션 ID · 앞뒤에 `state` · `terminatedAt` · `terminatedBy`)
- [x] 테스트: `GameSessionTerminateServiceTest` 3 · `GameSessionTerminateIT` 4(앱 계정) · `GameSessionTerminateApiTest` 4 · `MigrationIT` · 계약 테스트
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/game-sessions`: `api.terminate` · `useTerminateGameSession` · `write-error.ts` · `game-session-terminate-dialog.tsx`
- [x] `/transaction/session` 표의 동작 열 — 그 권한이 있을 때만(목 모드는 언제나) · "종료"는 **서버가 `LIVE`라고 한 줄에만**(화면은 만료 시각과 지금을 견주지 않는다)
- [x] 대화상자: 그 세션만 끝난다 · 진행 중이던 라운드의 지급 · 취소 · 종료는 그대로 · 잔액은 움직이지 않는다 · 회원을 막지 않는다 · 되돌릴 수 없다
- [x] 목: `gameSessionDb.terminate` · `app/api/game-sessions/[sessionId]/terminate` · `guards.test.ts` · 사전 다섯 언어
- [x] 새 주소 · 메뉴 없음. 에이전트 세션에는 권한 코드가 내려가지 않아 버튼이 없다

## 효과 (이미 있는 판정이 낸다 — 0021 · 0023)
끝난 세션의 세션 인증 · 잔액 조회 · 새 차감은 10002 · 진행 중이던 라운드의 지급 · 취소 · `end_round` · 보너스는 통과 · 새 실행은 새 세션.

## 하지 않는 것 · 알려진 한계
- 게임사 화면은 살아 있을 수 있다(다음 베팅이 10002로 막힌다 — 게임사 종료 호출은 실제 게임사의 어댑터와 함께).
- 회원을 막지 않는다 — 다시 실행하면 새 세션이다(막는 것은 회원 차단).
- 회원 · 에이전트 단위의 일괄 종료 · 종료 되돌리기 · 종료한 사람을 조회 응답에 싣는 것 · 에이전트 세션의 종료는 없다.

## 세션 로그
- 2026-12-21 백엔드 PR #136 · 프론트 PR #163. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker) · 프론트 `format:check` · `typecheck` · `lint` · `test`(417 파일 · 3,113건).
- 2026-12-21 실제 앱(관리자 API jar · 로컬 PG · V0064 적용): `viewer` 403 + 10003 · `ops1`의 종료 200(`TERMINATED` · DB `terminated_by`) · 다시 422 `GAME_SESSION_NOT_LIVE` · 없는 세션 404 + 10005 · 감사 로그(성공 줄의 앞뒤 상태 · 거절 줄) · INFO 로그.
- 2026-12-21 브라우저(프론트 백엔드 모드 → 관리자 API): `SUPER` 로그인 → 살아 있는 세션 줄의 "종료" → 대화상자 → 사유 → 성공 토스트 · 목록에서 그 줄이 빠짐 · DB · 감사 로그 확인. **버튼 누르기는 자동화 도구의 좌표 클릭이 이 페이지에서 먹지 않아 DOM `click()`으로 했다**(사람 손의 클릭은 보지 않았다).
- 보지 않은 것: 끝난 세션의 토큰으로 실제 콜백 앱을 불러 10002를 받는 것(이미 있는 판정이고 바꾸지 않았다) · 목 모드의 브라우저 화면 · `OPERATOR` 계정의 브라우저 화면.
- 로컬 DB에 남은 것: V0064 적용 · 세션 304 · 305가 종료됨(둘 다 0129 확인 때 내가 만든 세션).
