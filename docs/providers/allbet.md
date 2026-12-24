# Allbet — 연동 문서

게임사 코드 `L_ABs` · 라이브 카지노 · 계획서 0169 · 매뉴얼 `docs/provider-manual/L_ABs/`(Single Wallet API 2.0 — git에 올리지 않는다) · 구현 메모 `xgs-api-v2/docs/providers/allbet.md`

**상태(2026-12-23)**: 등록 · 실행기 · 잔액 · 베팅 · 취소 · 정산 · 이벤트 상금까지 구현했다(2026-12-24 머지). **A1의 답을 받기 전에는 운영에서 켜지 않는다**(아래 "확인하지 못한 것"). 실제 Allbet 호출은 확인하지 못했다.

## 주소와 인증
- Allbet에 알릴 주소: `https://<콜백 호스트>/callback/l-abs` — 뒤에 `/GetBalance/{회원 계정}` · `/Transfer` · `/CancelTransfer`가 붙는다.
- 양방향 모두 `Authorization: AB <Operator ID>:<서명>`(HMAC-SHA1)이고 키는 방향마다 다르다. 키를 Base64로 풀어 쓴다는 말은 매뉴얼에 없고 예시로 확인했다.
- 우리 서버의 나가는 IP를 Allbet에 알려야 한다.

## 오퍼레이션
| Allbet | 우리 | 상태 |
|---|---|---|
| `GetBalance` | 회원의 최근 세션으로 잔액 | 구현 |
| `Transfer` 10 베팅 | 차감 | 구현 |
| `CancelTransfer` | 취소 | 구현 |
| `Transfer` 20 정산 | 지급(0 = 낙첨) · 음수면 재정산의 거두기 | 구현 |
| `Transfer` 21 수동 정산 | 정산 전이면 지급 · 정산 뒤면 차액만 재정산 | 구현(A1 확인 전) |
| `Transfer` 40 이벤트 · 30 행사 상금(`details` 없음) | 보너스 | 구현 |
| `Transfer` 31 참가비(`details` 없음) | — | 받지 않는다(10100) |
| `Transfer` 30 · 31 · 32 전자게임(`billNo`) | — | 범위 밖(40000) |

## 다른 게임사와 다른 점
- **세션 토큰이 없다.** 회원 계정(`walletId` + 접미사)으로 회원을 찾고 가장 최근 세션으로 판정한다.
- **`CancelTransfer`에는 `originalDetails`가 언제나 온다**(사용자 확인 2026-12-24) — 없거나 비었으면 정상적인 콜백이 아니다: 돈을 움직이지 않고 ERROR 로그 + 50000으로 답한다(다시 보내게 — `details`가 없는 베팅 · 정산도 같다 · 행사 상금만 예외). 라운드 ID는 `gameRoundId` + 회원이다(베팅은 `details` · 취소는 `originalDetails` — 계획서 0171).
- **회원 하나는 통화 하나다** — 잔액 조회와 취소에 통화가 없어서다. 다른 통화로 연 적이 있는 회원의 실행은 10005다.
- **행사 상금은 `details` 없이도 받고 라운드 ID · 트랜잭션 ID가 모두 `tranId`다**(사용자 결정 2026-12-24 — 매뉴얼이 필수이고 고유한 거래 ID라고 적는 값이다).
- 에이전트가 받는 `roundId`는 `<gameRoundId>-<walletId>`다.
- 정산이 거래 ID가 아니라 베팅 번호로 온다 — 그래서 베팅 번호의 표(`provider_bet`)를 둔다.

- 당첨 한도에 걸린 베팅의 수동 정산은 처음 준 금액보다 많이 주지 않는다.
- 정산한 베팅의 취소와 이미 정산한 베팅의 정산(20)은 10007이다 — Allbet은 다시 보내지 않는다.
- **추가 베팅**(같은 `betNum` · 새 `tranId`)은 정산 전이면 차감하고, 이미 정산한 베팅이면 10007로 거절한다(사용자 확인 2026-12-24). 앞의 추가 베팅이 아직 처리 중이면 정산은 50000이다(다시 보내면 판정한다 — 계획서 0171).

## 환경 변수 (이름만)
- 두 앱: `XS_ALLBET_PROVIDERS` · `XS_ALLBET_OPERATOR_ID_<코드>` · `XS_ALLBET_PLAYER_SUFFIX_<코드>`
- 콜백 앱: `XS_ALLBET_PARTNER_KEY_<코드>` · `XS_ALLBET_CURRENCIES_<코드>`(선택 · `KRW:KRW2`)
- 에이전트 API 앱: `XS_ALLBET_API_URL` · `XS_ALLBET_API_KEY_<코드>` · `XS_ALLBET_AGENTS_<코드>`(`KRW:에이전트`)

## 켜기 전에
- 통화의 비율 — `KRW2`는 1,000원, `KRW3`은 100원 단위다. 게임사 통화의 비율을 그 단위로 넣는다. **앱이 견주지 않으므로 틀리면 금액이 통째로 틀린다.**
- 앱이 여럿이면 서버의 시계를 맞춘다(`version`이 시각이다).

## 확인하지 못한 것
계획서 0169의 A1–A5 — 특히 **A1(수동 정산의 `amount`가 전체 금액인가 차액인가)**은 정산을 켜기 전에 답이 있어야 한다.
