# SexyCasino (`L_SXCs` · AWC Single Wallet)

두 레포에 걸친 요약 · 결정 · 운영 설정이다. 구현 메모는 `xgs-api-v2/docs/providers/sexycasino.md`, 결정과 질문은 계획서 0172.

**실제 AWC 호출은 확인하지 못했다.**

- **콜백 주소**: `/callback/l-sxcs/wallet` 하나 — 종류는 본문의 `action`이 가른다. 받는 것은 `getBalance` · `bet` · `cancelBet` · `voidBet` · `settle` · `resettle` · `voidSettle` · `tip` · `cancelTip`이고 그 밖은 `1036`이다.
- **인증**: 본문의 `key`(= `cert`)뿐이고 **서명이 없다** — 콜백 앱 앞에서 AWC의 IP만 들인다.
- **세션 토큰이 없다** — 회원(`userId` = 우리 회원 ID)으로 세션을 찾고, 회원 하나는 통화 하나다.
- **실행**: 회원을 만들고 로비로 연다. 통화마다 AWC가 정해 준 베팅 한도 ID가 설정에 있어야 한다.
- **환경 변수**(이름만): `XS_SEXYCASINO_PROVIDERS` · `XS_SEXYCASINO_CERT_L_SXCS`(두 앱) · `XS_SEXYCASINO_API_URL` · `XS_SEXYCASINO_AGENT_ID_L_SXCS` · `XS_SEXYCASINO_BET_LIMITS_L_SXCS`(에이전트 API).
- **ID 셋**: 라운드 `<roundId>-<walletId>` · 베팅의 트랜잭션 ID = 매핑 ID = `platformTxId`. 정산 · 취소에는 AWC의 거래 번호가 없어 `settle-` · `resettle-…-<updateTime>` · `void-` · `cancel-`을 붙여 짓는다(에이전트에게 나가는 값).
- **베팅 · 팁이 한 콜백에 여럿이면 전부 되거나 전부 안 된다** — 하나라도 실패하면 앞서 성립한 것을 우리가 취소하고 실패로 답한다(심리스 에이전트는 그 `debit`과 취소 `credit`을 모두 받는다). 정산 · 취소가 여럿이면 하나씩 처리한다.
- **정정(`resettle`)은 여러 번 온다** — 새 금액과 지금까지 준 금액의 차액만 움직인다.
- **팁**은 에이전트에게 `debit`(취소는 `credit`)에 `isTip = "1"`을 더해 간다.
- **사용자 결정**(2026-12-24): 팁은 따로 구분하고 GGR에는 넣는다 · 정산한 베팅의 무효는 재정산 한 건 · 모르는 베팅의 취소는 실패 · 정정은 여러 번 허용하되 멱등 · 여러 베팅의 일부 실패는 전체 실패.
- **켜기 전에 할 일**: AWC에 우리 콜백 주소와 나가는 IP를 알린다 · AWC의 콜백 IP를 받아 앞단에 건다 · `cert` · `agentId` · API 주소 · 한도 ID를 받는다.
