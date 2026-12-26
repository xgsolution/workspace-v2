# 0179 — Winfinity 어댑터 (`L_WNFs`)

상태: in-progress — 백엔드 구현 · 시험 끝 · PR 확인 전 · 남은 것은 게임사에 확인할 것과 실제 호출 · 담당: 백엔드 @minjongi · 앞선 계획서: 0171(콜백의 공통 구조) · 0175
근거 문서: `docs/provider-manual/L_WNFs/` — B2B API 1.1.14(Seamless). 매뉴얼은 Gambit studio(0177) · Winspinity(0178)와 같다. git에 올리지 않는다.

## 사용자 결정 (2026-12-26)
- **매뉴얼이 같아도 묶지 않고 게임사마다 따로 만든다** — 어댑터 · 실행기 · 설정 · 등록 · 문서가 코드마다 하나다. 한 게임사를 고쳐도 다른 게임사는 바뀌지 않는다.
- **회사 ID · API 키 · 콜백 주소를 게임사마다 따로 받는다** — 본문의 `vendor_id`가 이 게임사의 것이 아니면 거절한다.
- **보너스 구매(`purchased_bonus`)와 예약(`reserve`)은 둘 다 받지 않는다** — 실패 + ERROR 로그다.

## 매뉴얼에서 읽은 것 (요약)
- 콜백은 종류마다 주소가 따로이고 JSON이다. 인증은 `hash` — 필드 값들과 API 키를 이은 글의 MD5다. **라운드 ID와 통화는 들어가지 않는다.**
- 한 콜백에 베팅과 당첨이 함께 올 수 있고(`transactions`), 환불도 여럿이 올 수 있다(`refunds` — 전부 되거나 전부 안 되어야 한다).
- **환불은 되돌릴 거래의 ID만 준다** — 베팅인지 당첨인지 말하지 않는다. 통화도 없다.
- 실행은 회사 ID와 API 키로 토큰을 받은 뒤 `start/game`을 부른다. **회원의 잔액 · IP · 나라가 필수다.**

## 게임사별 매핑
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

## 내가 정한 것 (묻지 않았다)
1. **라운드 ID에 회원을 붙인다** — 한 판에 여러 회원이 있을 수 있다. 에이전트에게 나가는 값이다.
2. **환불이 당첨을 가리키면 실제로 준 만큼 거둔다**(재정산 한 건 · 한 번만). 트랜스퍼 회원의 지갑이 모자라면 거두지 않고 실패(코드 6) + ERROR다 — 매뉴얼은 모자라도 처리하라고 하지만 회원 잔액은 음수가 되지 않는다.
3. `refunds`는 하나라도 모르는 거래면 아무것도 되돌리지 않는다. 전부 아는데 도중에 실패하면 이미 되돌린 것은 그대로이고 실패로 답한다 — 다시 오면 남은 것만 처리된다.
4. `transactions`는 베팅을 먼저 처리한다. 베팅 하나가 실패하면 앞서 성립한 베팅을 우리가 취소하고, 첫 당첨이 적용되지 못해도 베팅을 되돌린다.
5. **결과를 모르거나 처리 중이면 HTTP 500이다** — 본문의 코드에는 "다시 보내라"가 없다.
6. 시험 거래(`is_test`)와 강제 인출은 받지 않는다(ERROR).
7. 브라우저 정보(OS · 이름 · 지문 · 시간대)는 고정값이고, 닉네임은 회원 ID를 그대로 보내지 않는다(다른 회원에게 보일 수 있다).
8. 게임은 로비 하나를 등록한다(`l-wnfs-lobby` · `LIVE`) — 테이블마다 열려면 관리자의 게임 등록으로 더한다.

## 작업
- 공통 처리는 계획서 0175의 "작업"과 같다.
- 백엔드: V0090(등록 · 운영 중지) · `adapter/winfinity` · `launch/winfinity` · 설정 · 공통 규칙 시험의 말 하나.
- 관리자 · 에이전트 API의 형태와 화면은 바뀌지 않는다.

## 게임사에 확인할 것
- 이 게임사의 `vendor_id` 값 — 콜백의 값이 설정과 다르면 거절한다.
- `hash`에 들어가는 금액의 표기(`10`인지 `10.00`인지) — 지금은 온 글자 그대로와 뒤의 0을 뗀 글자를 둘 다 받는다.
- 묶음의 `hash`를 잇는 순서 · 라운드 ID를 `hash`에 넣을 수 있는가.
- `refund`가 팁도 가리키는가 · 지급의 환불에서 회원의 잔액이 모자랄 때 어떻게 하는가(매뉴얼은 모자라도 처리하라고 한다).
- 라운드 ID가 회원마다 다른가 · HTTP 500과 시간 초과를 다시 보내는가(횟수 · 간격 · 제한 시간).
- 회원의 나라 코드 하나로 충분한가 · 로비를 여는 값.

## 완료 조건
- [x] 공통 규칙 시험(심리스 · 트랜스퍼 · 팁 · 지급의 환불 · 묶음)을 통과한다
- [ ] 실제 Winfinity 호출
