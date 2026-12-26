# 5G (`R_5Gs`)

두 레포에 걸친 요약 · 결정 · 운영 설정이다. 구현 메모는 `xgs-api-v2/docs/providers/fivegaming.md`, 결정과 질문은 계획서 0176.

**실제 5G 호출은 확인하지 못했다.**

| 콜백 | 우리 사건 | 라운드 ID | 트랜잭션 ID | 매핑 ID |
|---|---|---|---|---|
| `game/v2/balance` | 잔액 조회 | — | — | — |
| `game/v2/debit` · `bet` | 베팅(라운드에 하나) | `round_id` | `idempotency_key` | `round_id` |
| `game/v2/credit` · `payout` | 그 베팅의 지급 · 라운드를 닫는다 | `round_id` | `idempotency_key` | `round_id` |
| `game/v2/credit` · `refund` | 그 라운드의 베팅의 취소 | `round_id` | `idempotency_key` | `idempotency_key` |
| `game/v2/credit` · `bonus` | 상금 | `bonus_id` | `bonus_id` | `bonus_id` |

- **콜백 주소**: `/callback/r-5gs` — 5G가 뒤에 `/game/v2/debit` · `/credit` · `/balance`를 붙인다.
- **인증**: 두 겹의 Ed25519 서명(루트 키 → 중간 키 → 본문). nonce는 5분까지만 받는다 — **콜백 앱의 시계를 맞춘다**.
- **금액은 센트의 정수다.** 통화는 어디에도 없어 운영자 ID 하나에 통화 하나를 설정한다.
- **라운드에 베팅도 지급도 하나다**(사용자 결정 2026-12-26) — 다른 번호의 지급은 실패 + ERROR.
- **환경 변수**(이름만): 두 앱 `XS_FIVEGAMING_PROVIDERS` · `XS_FIVEGAMING_ROOT_PUBLIC_KEY` · `XS_FIVEGAMING_OPERATOR_ID_R_5GS` · `XS_FIVEGAMING_CURRENCY_R_5GS` / 에이전트 API `XS_FIVEGAMING_API_URL` · `XS_FIVEGAMING_KEY_ID_R_5GS` · `XS_FIVEGAMING_PRIVATE_KEY_R_5GS`.
- **켜기 전에 할 일**: 우리 키 쌍을 만들어 공개키를 등록하고 key ID를 받는다 · 환경에 맞는 루트 공개키를 받는다 · 콜백 주소와 나가는 IP를 알린다 · 게임 목록을 받아 등록한다 · 통화를 넣고 월렛 그룹에 할당한다.

## 확인하지 못한 것
- 운영자 ID 하나가 통화 하나인가 — 요청에도 콜백에도 통화가 없다.
- 소수가 없는 통화(KRW)도 센트로 오는가(100이 1원인가).
- 한 라운드에 `payout`이 여러 번 오는 게임이 있는가(지금은 한 번으로 본다).
- 낙첨에도 `payout` 0이 오는가 — 오지 않으면 라운드는 정리 잡이 닫는다.
- 지급이 끝난 라운드에 `refund`가 오는가 — 매뉴얼에 없다. 와도 돌려주지 않고 실패로 답한다(사용자 결정 2026-12-26).
