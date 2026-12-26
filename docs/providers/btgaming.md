# BTgaming (`R_BTGMs`)

두 레포에 걸친 요약 · 결정 · 운영 설정이다. 구현 메모는 `xgs-api-v2/docs/providers/btgaming.md`, 결정과 질문은 계획서 0175.

**실제 BTgaming 호출은 확인하지 못했다.**

| 콜백 | 우리 사건 | 라운드 ID | 트랜잭션 ID | 매핑 ID |
|---|---|---|---|---|
| `get_user_balance` | 잔액 조회 | — | — | — |
| `transfer` · `start` | 베팅(0이면 무료 게임) | `round_id` | `tran_id` | `order_id` |
| `transfer` · `end` | 그 베팅의 정산(0이면 낙첨) | `round_id` | `tran_id` | `order_id` |
| `transfer` · `refund` | 그 베팅(`order_id`)의 취소 | `round_id` | `tran_id` | `tran_id` |
| `transfer` · `reward` | 상금 | `tran_id` | `tran_id` | `tran_id` |

- **콜백 주소**: `/callback/r-btgms` — BTgaming이 뒤에 `/get_user_balance` · `/transfer`를 붙인다.
- **인증**: `auth_code`(필드 값들 + 키의 MD5). **라운드 · 주문 번호가 서명 밖이다** — 콜백 앱 앞에서 BTgaming의 IP만 들인다.
- **받는 게임은 slot · arcade · live뿐이다**(사용자 결정 2026-12-26) — 그 밖은 실패다.
- **세션 토큰이 없다** — 회원과 게임 코드로 세션을 찾고 회원 하나는 통화 하나다.
- **환경 변수**(이름만): `XS_BTGAMING_PROVIDERS` · `XS_BTGAMING_MD5_KEY_R_BTGMS` · `XS_BTGAMING_CURRENCIES`(콜백 앱) · `XS_BTGAMING_API_URL` · `XS_BTGAMING_ACCOUNT_ID_R_BTGMS` · `XS_BTGAMING_SECURITY_CODE_R_BTGMS` · `XS_BTGAMING_CURRENCY_R_BTGMS`(에이전트 API).
- **켜기 전에 할 일**: 콜백 주소 · MD5 키 · 나가는 IP를 알린다 · BTgaming의 콜백 IP를 앞단에 건다 · 게임 목록을 받아 등록한다 · 통화를 넣고 월렛 그룹에 할당한다.

## 확인하지 못한 것
- 음수의 `reward`가 실제로 오는가(지금은 거절 + ERROR).
- 다시 보낸 `reward`의 `tran_id`가 같은가 — 다르면 상금이 두 번 나간다.
- 통화는 운영자 번호(계정)가 정하는가 — 실행 요청에 통화의 자리가 없다.
- `trans_details`(라운드 · 주문 번호)를 서명에 넣을 수 있는가 — 지금은 서명 밖이다.
