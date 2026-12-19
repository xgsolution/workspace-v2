# 0113 — 한도 표의 관리자 쓰기

상태: done (2026-12-19) · 담당: 서버 @minjongi · 로드맵 R5 · ERD: §04(한도 한 테이블) · 앞선 계획서: 0070(베팅 한도 조회) · 0111(당첨 한도 — 이 표의 `max_win`을 읽는다)

## 무엇을 · 왜
당첨 한도(0111)가 한도 표(`bet_limit`의 `PLATFORM` 행)의 최대 당첨을 읽기 시작했는데 그 값은 DB에서만 넣을 수 있다. 운영자가 우리 한도의 줄을 넣고 · 고치고 · 지우는 관리자 쓰기 셋을 만든다. 화면은 계획서 0114.

## 계약 변경
관리자 API(스냅샷) — 새 오퍼레이션 셋 · 권한 `CONFIG_WRITE`(`SUPER`만 — 새 권한이 아니다) · 모두 사유 필수 · 응답은 그 줄(`BetLimit` — 조회의 한 줄과 같은 형태) · 감사 대상 `bet_limit` · 대상 ID = 줄 ID.
- `createBetLimit` `POST /admin/bet-limits`(201) — 본문 `agentId?` · `memberId?` · `providerCode?` · `gameCategory?` · `gameId?` · `currency` · `minBet?` · `maxBet?` · `maxWin?` · `reason`
- `updateBetLimit` `PUT /admin/bet-limits/{limitId}` — 본문 `minBet?` · `maxBet?` · `maxWin?` · `reason`(세 값을 통째로 — null은 미지정)
- `deleteBetLimit` `DELETE /admin/bet-limits/{limitId}?reason=` — 응답은 지운 줄

## 결정
1. **`PLATFORM` 줄만 쓴다.** 게임사의 베팅라인 프리셋(`PROVIDER_CODE`)은 게임사가 준 사실이라 이 쓰기로 넣지도 · 고치지도 · 지우지도 않는다 — 프리셋의 줄 ID는 404 + 10005.
2. **축은 만든 뒤 바뀌지 않는다**(에이전트 · 회원 · 게임사 · 분류 · 게임 · 통화) — 고치기는 금액 셋뿐이다. 다른 축에 걸려면 지우고 새로 넣는다.
3. **금액**: 0 이상의 십진 문자열(소수 8자리까지) · **셋 가운데 하나는 있어야 한다** · 최소 베팅 ≤ 최대 베팅 — 어기면 400 + 10013. 최대 당첨 0은 "당첨을 주지 않는다"는 뜻이라 받는다(0111의 산식 그대로).
4. **축이 가리키는 것은 있어야 하고 서로 맞아야 한다**: 없는 에이전트 · 회원 · 게임사 · 게임 · 통화는 422 `BET_LIMIT_TARGET_NOT_FOUND` · 회원이 그 에이전트의 회원이 아니거나 게임이 그 게임사 · 그 분류의 게임이 아니면 422 `BET_LIMIT_AXIS_CONFLICT`. 분류는 일곱(`LIVE` · `RNG` · `FISHING` · `SPORTS` · `ARCADE` · `CRASH` · `POKER`)만(아니면 400).
5. **같은 축 조합의 줄은 하나다**(유일 인덱스 `bet_limit_platform_uk` — NULL도 같은 값으로 본다): 이미 있으면 422 `BET_LIMIT_AXIS_TAKEN`(먼저 읽어 보고 같은 순간의 것은 인덱스가 막는다).
6. 고치기: 바뀌는 것이 없으면 422 `BET_LIMIT_UNCHANGED` · 없는 줄은 404 + 10005. 줄을 잡고(`FOR UPDATE`) 읽어 판정한다.
7. **지우기는 물리 삭제다**(설정 표 · 앱 계정에 DELETE가 있다) — 지운 값은 감사 로그의 앞 상태에 남는다. 사유 필수.
8. **효과**: 여기서는 줄만 바꾼다 — 최대 당첨은 당첨 한도가 **다음 지급부터** 읽는다(캐시 없음 · 이미 적힌 거래는 그대로 · 진행 중인 라운드도 다음 지급부터 새 한도). 최소 · 최대 베팅은 아직 어떤 판정도 읽지 않는다(저장만).
9. 사유 · 바꾼 관리자는 감사 로그에만 남는다(표에 열을 더하지 않는다 — 마이그레이션 없음). 새 인덱스 없음.
10. 에이전트 세션에는 열지 않는다(운영자의 설정).

## 서버 — xgs-api-v2
- [x] 시그니처 PR(xgs-api-v2 #116): `BetLimitController`의 셋(501) · `BetLimitCreateRequest` · `BetLimitUpdateRequest` · 스냅샷
- [x] `BetLimitWriteService` · `BetLimitRepository`의 쓰기 · 컨트롤러 본문
- [x] 테스트: `BetLimitWriteServiceTest`(8) · `BetLimitWriteIT`(4 — 넣은 최대 당첨을 당첨 한도가 읽는 것까지) · `BetLimitWriteApiTest`(5)
- [x] 문서: 백엔드 `CLAUDE.md`
- [x] 완료 조건: Docker 빌드(통합 테스트 포함) — 1,316건 통과(xgs-api-v2 #117)

## 프론트 — admin-frontend-v2
계획서 0114.

## 하지 않는 것
베팅 한도(`min_bet` · `max_bet`)의 판정 · 프리셋의 쓰기 · 여러 줄 한 번에 · 한 에이전트 · 회원에 실제로 걸리는 한도를 풀어 보여 주는 조회 · 한도의 이력 표.

## 세션 로그
- 2026-12-19 워크스페이스 — 계획서 작성(사용자 선택: 당첨 한도 다음 작업으로 "한도 표의 관리자 쓰기").
- 2026-12-19 xgs-api-v2 — 시그니처 #116 · 구현 #117 머지. 마이그레이션 · 새 인덱스 없음(같은 축의 판정은 유일 인덱스 `bet_limit_platform_uk`). 스냅샷은 시그니처 그대로. **하지 않은 것**: 앱을 띄워 실제 호출로 넣고 지급에 걸리는 것까지 보지는 않았다(리포지토리 통합 테스트 · MockMvc까지).
- 2026-12-19 실제 앱 확인(관리자 API + 화면 + 콜백 앱) — 화면으로 넣은 한도(회원 축 · 최대 당첨 500)가 다음 지급에 걸리고 · 1000으로 고친 뒤 다음 지급이 1000까지 · 지운 뒤 한도 없음. 축이 맞지 않는 입력은 422 `BET_LIMIT_AXIS_CONFLICT`(감사 로그 `FAILED`) · 같은 값의 수정은 `BET_LIMIT_UNCHANGED`. **보지 못한 것**: 성공한 쓰기 셋의 감사 로그 줄(앞뒤 상태).
