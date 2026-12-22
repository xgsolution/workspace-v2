# 0151 — Pragmatic Play adjustment (라운드에 붙는 잔액 조정)

상태: done (2026-12-22 — 남긴 것은 아래) · 담당: 백엔드 @minjongi · 앞선 계획서: 0148(콜백 어댑터 ①) · 0150(promoWin) · 0109(재정산)
근거 문서: `docs/provider-manual/L_PPs/`의 "Integration API specification" 3.254 — 3.15 Adjustment · 3.17 Error codes. 매뉴얼 파일은 git에 올리지 않는다.

## 무엇을 · 왜
0148 · 0150이 남긴 것이다. `adjustment`는 라이브 카지노(`L_PPs`)가 라운드의 결과를 바로잡으며 보내는 호출이다 — 금액에 부호가 있고(음수면 회원에게서 거둔다) 회원이 접속해 있지 않아도 온다. 지금까지는 100(재시도 요청)이라 Pragmatic의 대기열에 쌓이기만 했다. 라이브를 열기 전에 필요하다.
호출에는 세션 토큰(선택)도 통화도 원 거래의 ID도 없다 — 회원 ID · 라운드 ID · 금액 · `reference`뿐이다.

## 내가 정한 것 (묻지 않았다 — 가장 좁게)
- **새 종류를 만들지 않고 재정산(0109)으로 처리한다.** 양수 = 돌려주기(`REFUND`) · 음수 = 거두기(`RECOVERY`). 거래 종류 · 원장 줄 · 에이전트 `resettlement` 본문 · 리포트 · 집계 대조 점검이 모두 이미 있는 것이라 마이그레이션도 나가는 계약의 변경도 없다.
- **원 거래는 "그 회원의 그 라운드에서 가장 나중에 성립한 베팅 · 지급"이다**(재정산은 원 거래가 있어야 한다 — 월렛 통화를 거기서 읽는다 · D22). 통화도 그 라운드의 것이다. 열린 라운드도 닫힌 라운드도 찾는다.
- **그 라운드에 성립한 거래가 없으면 받지 않는다**(10013 → 7 — 모르는 라운드 · 다른 회원의 라운드 · 거래 보존 60일 밖). 회원 자체가 없으면 10001 → 2.
- **음수인데 모자라면**: 트랜스퍼는 10014 → Pragmatic의 1 "Insufficient balance"(매뉴얼이 바라는 답 · 0109의 사용자 결정과 같다 · 돈은 움직이지 않는다). 심리스는 재정산 그대로 **원장이 먼저**이고 에이전트가 거절하면 그 코드로 답한다(되돌리지 않는다 — 0109의 규칙).
- **금액 0은 거래 없이 잔액만 답한다.**
- 세션 토큰이 함께 와도 쓰지 않는다(없어도 되는 호출이다). `validBetAmount`(유효 베팅)는 쓰지 않는다.

## 한 것 (xgs-api-v2 PR #155)
- 도메인: `GameTxnService.adjust(GameRoundAdjustment)` · `GameTxnRepository.findRoundOriginal`(열린 표의 유일 제약 + 닫힌 표의 `game_round_member_ix` → 거래의 `game_transaction_round_ix`) · `memberKnown`.
- 어댑터: `adjustment.html` → `CallbackType.ADJUST`(세션 토큰 빈 글 · details `walletId` · `roundId` 필수 · 금액은 부호 있는 십진 — 지수 · `+`는 7). 응답은 `result`와 같은 형태.
- 진입점: `ADJUST` → `adjust`.
- 마이그레이션 · 새 인덱스 · 스웨거 스냅샷 · 프론트 변경 없음. 관리자 화면에는 "재정산 · 환불 / 회수" 거래로 보인다.

## 확인
- `gradle build` 통과 · 통합 테스트 `:persistence:test :domain:test -PintegrationTests=true` 전체 통과(`GameTxnIT` 19개 — 하나 추가: 닫힌 라운드의 돌려주기 · 열린 라운드의 거두기 · 모자라면 10014 · 중복 · 0 · 모르는 라운드 · 다른 회원 · 모르는 회원 · 심리스의 에이전트 `resettlement`(recovery)).
- 실제 앱(콜백 jar + 로컬 PG · Redis · 개발 시드의 트랜스퍼 세션): `bet` 10 → `result` 4 → `adjustment` +3(지갑 +3 · `RESETTLE`/`REFUND` · 원 거래 = 그 지급) → 같은 것 다시(같은 답) → `endRound` → `adjustment` −2(닫힌 라운드 · 지갑 −2) → 0(잔액만) → 지갑보다 큰 음수 1(재전송도 1 · `FAILED` 거래) → 모르는 라운드 7 · 모르는 회원 2 · 틀린 hash 5 · `roundId` 없음 7 · 오류 로그 0줄.
- **확인하지 못한 것**: 실제 Pragmatic Play 호출 · 실제 앱에서의 심리스(통합 테스트로만).

## 남긴 것
1. 닫힌 라운드는 그 회원의 라운드를 읽으며 게임사 라운드 ID로 거른다 — 회원의 라운드가 아주 많을 때의 시간은 재지 않았다(필요하면 인덱스).
2. 라운드가 60일보다 오래됐으면 7이다(재정산과 같은 창).
3. 심리스의 거두기에서 에이전트가 거절한 몫은 에이전트가 진다(0109 그대로).

## 세션 로그
- 2026-12-22 xgs-api-v2 — 도메인 · 어댑터 · 테스트 · 실제 앱 확인 · PR #155 머지.
- 2026-12-22 workspace — 이 계획서 · README · 0147 · 0148 · CLAUDE.md.
