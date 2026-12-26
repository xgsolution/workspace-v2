# 0175 — BTgaming 어댑터 (`R_BTGMs`)

상태: in-progress — 백엔드 구현 · 시험 끝 · 머지(2026-12-26 · xgs-api-v2#195) · 남은 것은 게임사에 확인할 것과 실제 호출 · 담당: 백엔드 @minjongi · 앞선 계획서: 0171(콜백의 공통 구조) · 0172
근거 문서: `docs/provider-manual/R_BTGMs/` — Seamless v2.3.11. 매뉴얼은 git에 올리지 않는다.

## 사용자 결정 (2026-12-26)
- **같은 로직의 게임사라도 묶지 않고 게임사마다 따로 만든다** — 어댑터 · 실행기 · 설정 · 등록 · 문서가 코드마다 하나다.
- **slot · arcade · live만 받는다** — table · fish · p2p · shooting은 등록하지 않고 콜백이 와도 실패다(이 분류의 `start`는 베팅이 아니라 게임으로 가져간 돈이다).

## 매뉴얼에서 읽은 것 (요약)
- 콜백은 주소 둘(`get_user_balance` · `transfer`)이고 JSON이다. 돈의 종류는 `transfer_type` 넷(`start` · `end` · `refund` · `reward`)이다.
- 인증은 `auth_code` — 필드 값들과 우리가 정해 준 키의 MD5다. **`trans_details` · `betform_details`는 계산에 들어가지 않는다.**
- 세션 토큰이 없다 — 회원(`username`)과 게임(`game_code`)으로 온다.
- 한 라운드에 `start` · `end` 짝이 여럿일 수 있다(프리 게임). 낙첨에도 `end` 0이 온다.
- 실행은 `POST /agent/user_login` 하나다. 통화의 자리가 없다.

## 게임사별 매핑
| 콜백 | 우리 사건 | 라운드 ID | 트랜잭션 ID | 매핑 ID |
|---|---|---|---|---|
| `get_user_balance` | 잔액 조회 | — | — | — |
| `transfer` · `start` | 베팅(0이면 무료 게임) | `round_id` | `tran_id` | `order_id` |
| `transfer` · `end` | 그 베팅의 정산(0이면 낙첨) | `round_id` | `tran_id` | `order_id` |
| `transfer` · `refund` | 그 베팅(`order_id`)의 취소 | `round_id` | `tran_id` | `tran_id` |
| `transfer` · `reward` | 상금 | `tran_id` | `tran_id` | `tran_id` |

## 내가 정한 것 (묻지 않았다)
1. 한 라운드의 남은 베팅이 없을 때 라운드가 닫힌다(베팅 번호 = `order_id` — Allbet의 길).
2. `trans_details`의 금액이 서명된 `amount`와 다르면 거절한다(서명 밖의 값을 믿지 않는다).
3. `refund`의 금액이 스테이크와 다르면 되돌리지 않는다. 모르는 베팅의 `refund`는 실패이고 늦게 온 베팅을 막는다.
4. 음수의 `reward`는 거절하고 ERROR를 남긴다.
5. 회원 하나는 통화 하나다. 이름이 다른 통화는 `XS_BTGAMING_CURRENCIES`로 잇는다.
6. 무료 게임(`start` 0)도 차단 · 점검 · 중지의 문을 지난다 — 매뉴얼은 언제나 성공을 기대하지만 문에 걸리면 실패로 답한다.
7. 게임은 등록하지 않는다 — 게임 목록을 받으면 관리자의 게임 등록으로 넣는다.

## 작업
- 공통 처리에 더한 것(다섯 게임사의 계획서 0175–0179가 함께 쓴다 · 게임사에 매이지 않는다): 회원과 **게임**으로 세션 찾기(그 게임의 세션이 없으면 가장 최근 세션) · 되돌릴 금액의 대조 · 라운드에 베팅과 지급이 하나뿐인 게임사 · 무엇인지 말하지 않는 거래의 되돌림(`REVERSE`) · 베팅과 당첨이 섞인 묶음(`BETS_FIRST`) · 여럿의 되돌림(`REVERSALS`) · 어댑터가 정하는 HTTP 상태 · 세 마디까지의 콜백 주소.
- 백엔드: V0086(등록 · 운영 중지) · `adapter/btgaming` · `launch/btgaming` · 설정 · 공통 규칙 시험(`ProviderRulesIT`)의 말 하나.
- 관리자 · 에이전트 API의 형태와 화면은 바뀌지 않는다.

## 게임사에 확인할 것
- 음수의 `reward`가 실제로 오는가(지금은 거절 + ERROR).
- 다시 보낸 `reward`의 `tran_id`가 같은가 — 다르면 상금이 두 번 나간다.
- 통화는 운영자 번호(계정)가 정하는가 — 실행 요청에 통화의 자리가 없다.
- `trans_details`(라운드 · 주문 번호)를 서명에 넣을 수 있는가 — 지금은 서명 밖이다.

## 완료 조건
- [x] 매뉴얼의 서명 예제 값이 맞는다
- [x] 공통 규칙 시험(심리스 · 트랜스퍼)을 통과한다
- [ ] 실제 BTgaming 호출
