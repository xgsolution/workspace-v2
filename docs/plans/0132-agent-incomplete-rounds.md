# 0132 — 에이전트 API의 미종결 라운드 조회

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R5 · 앞선 계획서: 0128(거래 이력 조회 — "미완료 라운드 조회는 없다") · 0030(관리자의 라운드 조회) · 0034(정리 잡 — 조용한 라운드를 닫는다)

## 무엇을 · 왜
레거시 에이전트 API에는 `GET /api/v1/getIncompleteRounds`가 있다(`docs/reference/api-analysis.md` — `providerCode` · `userId` · `currency` 필수 · "현재 Pragmatic Play만 지원"). 에이전트가 "이 회원에게 아직 끝나지 않은 라운드가 있는가"를 묻는 길이다 — 포인트를 회수하거나 회원을 내보내기 전에 본다. V2에는 그 조회가 없었다(0128이 뒤로 미뤘다). 우리는 열린 라운드를 표(`game_round_open`)로 갖고 있으므로 게임사에 묻지 않고 답할 수 있다.

## 내가 정한 것 (묻지 않았다)
"지금 코드로 할 수 있는 작은 것부터 이어서 진행"을 청해, 남은 작은 것 가운데 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **이 작업을 먼저 골랐다** — 레거시에 실제로 있는 주소이고 읽기뿐이라 다른 것에 닿지 않는다.
- **주소와 파라미터는 레거시 그대로**(`GET /api/v1/getIncompleteRounds?providerCode=&userId=&currency=` — 셋 다 필수).
- **게임사를 부르지 않는다** — 우리의 열린 라운드 표를 읽는다. 그래서 모든 게임사에서 같고, 뜻은 "게임사가 아는 미종결"이 아니라 **"우리가 아직 닫지 않은 라운드"**다(정리 잡이 조용한 라운드를 24시간 뒤에 닫으면 여기서 빠진다).
- **응답의 필드 이름은 우리가 정했다**(레포에 매뉴얼 원문이 없다) — 틀은 레거시의 `{"status":200,"data":{…}}`이고 이름은 거래 이력(0128)의 것을 따랐다. 레거시 에이전트를 옮기기 전에 원문과 맞춰 본다.
- **금액 둘(`betAmount` · `winAmount`)은 JSON number · 에이전트 표현** — 거래 이력의 같은 이름과 같은 형식으로 맞췄다("십진 문자열" 규칙의 이름 붙은 예외가 둘 늘었다).
- **나중에 열린 것부터 1000줄까지** — 쪽이 없고 넘친 것을 알리는 표시도 없다(한 회원 · 한 게임사의 열린 라운드는 적다).
- **판정 순서는 세션 종료(0035)와 같다**: 모양 10013 → 회원 10001 → 통화 10005 → 게임사 10009. 문을 보지 않는다(차단된 회원 · 점검 중인 게임사의 것도 읽는다).
- **하부 에이전트의 회원은 찾지 않는다**(에이전트는 인증에서만 온다 — 다른 에이전트 API와 같다).

## 계약 변경 (`openapi/agent-api.json`)
- `listIncompleteRounds` `GET /api/v1/getIncompleteRounds` — `providerCode` · `userId` · `currency`(필수) → `IncompleteRoundsResponse{status, data: IncompleteRounds{rounds: IncompleteRound[]}}`.
- `IncompleteRound`: `roundId`(게임사의 라운드 ID — 콜백 · 거래 이력의 것과 같다) · `userId` · `currency` · `providerCode` · `providerName?` · `gameId` · `gameTitle?` · `gameCategory?` · `betAmount`(성립한 베팅의 합 — 취소는 빠져 있다 · number) · `winAmount`(지급한 당첨의 합 · number) · `startDate?` · `lastEventDate?`(UTC).
- 오류: 400 + 10013 · 401 + 10002 · 403 + 10009(없는 게임사) · 404 + 10001(없는 회원) · 422 + 10005(모르는 통화). 열린 라운드가 없으면 200 + 빈 목록.
- 관리자 API는 바뀌지 않는다.

## 백엔드 — xgs-api-v2 (PR #138)
- [x] `domain/callback`: `AgentOpenRoundService`(판정 · 에이전트 표현) · `AgentOpenRoundRepository`(SQL) · `AgentOpenRound`
- [x] `TransactionController.incompleteRounds` · `IncompleteRoundsResponse` · 계약 테스트의 `LEGACY_NUMBERS`에 둘
- [x] 마이그레이션 · 새 인덱스 없음 — 읽기는 유일 제약 `game_round_open_natural_uk (agent_id, provider_code, provider_round_id)`의 앞 두 열이고 회원 · 통화는 읽으며 거른다
- [x] 테스트: `AgentOpenRoundServiceTest` 3 · `AgentOpenRoundIT` 3(앱 계정) · `TransactionApiTest` +4 · 계약 테스트
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #165)
- [x] `pnpm api:sync` — API 문서 화면(`/api-docs`)이 읽는 에이전트 API 스냅샷의 사본에 새 오퍼레이션이 실린다. 화면 코드는 바뀌지 않는다

## 하지 않는 것 · 알려진 한계
- 게임사에 묻지 않는다 — 게임사 쪽에서는 끝났는데 우리가 종료를 받지 못한 라운드도 나온다(정리 잡이 닫을 때까지).
- 처리 중(`PENDING`)인 차감만 있는 라운드 · 실패한 차감만 있던 라운드도 열린 줄이면 나온다(합계 0) — 가르는 표시가 없다.
- 쪽 · 넘침 표시 · 회원 없이 에이전트 전체의 미종결 라운드(거래 이력의 `status=progress`가 기간으로 준다) · 라운드를 닫게 하는 쓰기는 없다.
- 거래 상세(`/transactions/detail` · raw data · tie 목록)는 여전히 없다(게임사의 상세 데이터가 있어야 한다 — 실제 어댑터와 함께).

## 세션 로그
- 2026-12-21 백엔드 PR #138 · 프론트 PR #165. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker — 1,462건 · 실패 0) · 프론트 `format:check` · `typecheck` · `lint` · `test`(417 파일 · 3,119건).
- 2026-12-21 실제 앱(에이전트 API jar · 로컬 PG · 에이전트 1의 시드 키): 회원 1에게 시험용 열린 라운드 셋을 넣고 불렀다 — 그 게임사 · 통화의 둘만 나중 것부터 · 합계 NULL은 0 · 다른 게임사 · 통화는 따로 · 하부 에이전트(3)의 회원 404 + 10001 · 모르는 통화 422 + 10005 · 없는 게임사 403 + 10009 · 파라미터 없음 400 + 10013 · 키 없음 401 + 10002 · 차단된 회원은 200 + 빈 목록. 넣은 줄은 지웠다.
- 보지 않은 것: 비율이 1이 아닌 통화(VND)의 실제 응답(단위 테스트로만) · 1000줄을 넘는 경우 · 실제 게임 흐름(차감 → 조회 → 지급 → 빠짐)으로 이어 본 것(줄을 직접 넣었다) · 브라우저의 API 문서 화면.
- 로컬 DB에 남은 것: 없다.
