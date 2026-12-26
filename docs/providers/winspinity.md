# Winspinity (`R_WNSs`)

두 레포에 걸친 요약 · 결정 · 운영 설정이다. 구현 메모는 `xgs-api-v2/docs/providers/winspinity.md`, 결정과 질문은 계획서 0178.

**실제 Winspinity 호출은 확인하지 못했다.** 매뉴얼은 Gambit studio(0177) · Winfinity(0179)와 같지만 코드 · 설정 · 문서는 따로다(사용자 결정 2026-12-26).

| 콜백 | 우리 사건 | 라운드 ID | 트랜잭션 ID | 매핑 ID |
|---|---|---|---|---|
| `balance` | 잔액 조회 | — | — | — |
| `transaction` · `bet` | 베팅 | `round_id-회원 ID` | `transaction_id` | `transaction_id` |
| `transaction` · `bet_free` | 금액 0의 베팅 | 위와 같다 | `transaction_id` | `transaction_id` |
| `transaction` · `win` · `win_free` | 지급(`related_transaction_id`가 있으면 그 베팅의) | 위와 같다 | `transaction_id` | `transaction_id` |
| `transaction` · `jackpot` · `win_tournament` · `promo_win` · `loyalty_prize_win` | 상금 | `transaction_id` | `transaction_id` | `transaction_id` |
| `transaction` · `tip` | 팁 | `transaction_id` | `transaction_id` | `transaction_id` |
| `transactions` | 위의 것 여럿 — 베팅이 먼저 전부 되거나 전부 안 된다 | | | |
| `refund` · `refunds` | 앞선 거래의 되돌림 — 우리 기록에서 베팅 · 팁 · 지급을 찾는다 | `round_id-회원 ID` | 환불의 ID | 되돌릴 거래의 ID |
| `finish-round` | 라운드 종료 | `round_id-회원 ID` | — | — |
| `bonus` | 라운드 없는 상금 | `transaction_id` | `transaction_id` | `transaction_id` |

- **콜백 주소**: `/callback/r-wnss/` 뒤에 `transaction` · `transactions` · `refund` · `refunds` · `balance` · `bonus` · `finish-round` · `reserve` · `force-withdraw` — 게임사에 종류마다 하나씩 알린다(뒤의 둘은 거절만 한다).
- **인증**: `hash`(필드 값들 + API 키의 MD5)와 `vendor_id`. **라운드 ID · 통화가 `hash` 밖이다** — 콜백 앱 앞에서 게임사의 IP만 들인다.
- **받지 않는 것**(사용자 결정): 보너스 구매 · 예약. 그 밖에 시험 거래 · 강제 인출. 실패로 답하고 ERROR를 남긴다.
- **실행**: 회원의 잔액 · IP가 필요하다 — 에이전트가 `X-Real-IP`를 준다. 회원 하나는 통화 하나다.
- **환경 변수**(이름만): 두 앱 `XS_WINSPINITY_PROVIDERS` · `XS_WINSPINITY_VENDOR_ID_R_WNSS` · `XS_WINSPINITY_API_KEY_R_WNSS` / 에이전트 API `XS_WINSPINITY_API_URL` · `XS_WINSPINITY_B2B_ID_R_WNSS` · `XS_WINSPINITY_COUNTRY_R_WNSS`.
- **켜기 전에 할 일**: 회사 ID · API 키 · vendor ID를 받는다 · 콜백 주소들과 나가는 IP를 알린다 · 게임사의 콜백 IP를 앞단에 건다 · 게임과 통화를 넣고 월렛 그룹에 할당한다.

## 확인하지 못한 것
- 이 게임사의 `vendor_id` 값 — 콜백의 값이 설정과 다르면 거절한다.
- `hash`에 들어가는 금액의 표기(`10`인지 `10.00`인지) — 지금은 온 글자 그대로와 뒤의 0을 뗀 글자를 둘 다 받는다.
- 묶음의 `hash`를 잇는 순서 · 라운드 ID를 `hash`에 넣을 수 있는가.
- `refund`가 팁도 가리키는가.
- 게임사에 알릴 것: 지급의 환불에서 트랜스퍼 회원의 잔액이 모자라면 우리는 실패(코드 6)로 답한다(사용자 결정 2026-12-26 — 매뉴얼은 모자라도 처리하라고 한다). 게임사가 그 답을 어떻게 다루는가.
- 라운드 ID가 회원마다 다른가 · HTTP 500과 시간 초과를 다시 보내는가(횟수 · 간격 · 제한 시간).
- 회원의 나라 코드 하나로 충분한가 · 로비를 여는 값.
