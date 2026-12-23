# 0171 — 게임사 콜백의 공통 구조: 정형 이벤트 하나 · 처리 로직 하나

상태: 진행 중 — ① 구현 · 담당: 백엔드 @minjongi · 앞선 계획서: 0021(콜백 파이프라인) · 0023 · 0024(차감 · 지급 · 취소) · 0109 · 0119(재정산 · 보너스) · 0148(Pragmatic Play) · 0155 · 0156(BTi) · 0169(Allbet)
뒤따르는 계획서: 0170(Evolution) — 이 구조 위에 짓는다.

## 사용자 결정 (2026-12-24)
- 내부 구조는 **라운드 ID · 트랜잭션 ID · 매핑 ID**를 가진다.
- **중복은 라운드 ID + 매핑 ID로 판정한다.** 매핑 ID가 무엇인지는 게임사마다 판단한다(Evolution은 `refId` · 트랜잭션 ID가 곧 매핑 ID인 게임사도 있다).
- **라운드 ID는 비울 수 없다(NOT NULL).** 모든 게임사에 라운드 ID로 쓸 값이 있다. 어떤 값인지는 매뉴얼로 판단하고, 매뉴얼로 확정하기 어려우면 묻는다 — 게임사에 문의하거나 실제 콜백의 파라미터를 보고 정한다.
- **BTi의 라운드 ID는 `reserve_id`다.**
- **베팅 없이 주는 상금은 트랜잭션 ID를 라운드 ID로도 쓴다.** Pragmatic Play의 `bonusWin` · `promoWin` · `jackpotWin`은 쌍을 이루는 콜백이 아니다 — 라운드 ID · 트랜잭션 ID가 모두 `reference`다.
- **Pragmatic Play의 `refund`는 `reference`로 베팅을 찾아 그 베팅의 라운드 ID를 쓴다.**
- **Allbet의 취소에는 `originalDetails`가 언제나 온다.** `details`도 `originalDetails`도 없는 요청은 정상적인 콜백이 아니다.
- **판정이 모호하면 반드시 묻고 답을 받은 뒤 진행한다.**
- **내부 처리는 모든 게임사가 같은 형태다.** 게임사마다 다른 것은 콜백의 데이터를 우리 형식으로 바꾸는 일뿐이고, 정형화한 데이터를 넘기면 공통 로직이 처리해 결과를 돌려준다.
- 이미 개발한 게임사도 다시 확인한다.

## 점검 — 지금 코드가 이 구조와 다른 곳

### 구조
1. **매핑 ID가 없다.** 게임사 거래 ID가 표시용 ID와 중복 키를 겸하고, 중복 키(`game_txn_dedup`)에 라운드가 없다.
2. **`refId` 칸의 뜻이 종류마다 다르다** — 취소는 원 베팅의 거래 ID, Allbet의 정산은 베팅 번호, BTi는 구매 ID다.
3. **처리의 입구가 게임사 수만큼 늘었다.** `GameTxnService`에 열두 갈래가 있다: `debit` · `memberDebit` · `credit` · `settle` · `settleBet` · `cancel` · `memberCancel` · `endRound` · `resettle` · `adjust` · `bonus` · `memberBonus`. 지급 하나에 길이 셋이다.
4. **진입점(`ProviderCallbackController`)이 게임사의 사정을 안다** — 세션 토큰인지 회원인지로 갈라 부르고, 지급에 딸려 온 보너스를 따로 처리하고, 어떤 거절에만 거래 ID를 싣는다. 토큰으로 온 차감의 베팅 번호는 버린다.
5. **거절의 까닭이 코드 하나로 뭉친다** — "모르는 베팅" · "이미 정산" · "본문이 틀림"이 모두 10013이고, "확정된 실패"와 "성립했지만 잔액을 모름"이 모두 10000이다. 어댑터가 거래 ID의 유무로 짐작한다.

### 이미 개발한 게임사에서 찾은 문제
코드를 읽어 찾은 것이다. 실제 호출이나 시험으로 재현하지는 않았다 — 구현의 첫 일이 재현하는 시험이다. 세 게임사 모두 아직 중지 상태로 등록되어 있다.

| # | 어디 | 문제 | 결과 |
|---|---|---|---|
| A | 토큰으로 오는 지급(Pragmatic Play) | 열린 라운드만 있으면 지급한다. **차감이 실패해도 라운드는 열린 채 남는다** | 성립하지 않은(실패 · 취소된) 베팅의 당첨을 지급할 수 있다 |
| B | Pragmatic Play의 `refund` | 모르는 베팅의 취소를 성공으로 답하고 **아무것도 등록하지 않는다**(0152의 결정) | 취소보다 늦게 닿은 베팅이 성립해 회원의 돈만 빠진다 |
| C | 모든 게임사 | 게임사가 끝났다고 알린 라운드에 늦은 베팅이 오면 **같은 ID로 새 라운드가 열린다** | 정산되지 않을 베팅이 성립한다 |
| D | Allbet의 추가 베팅 | 이미 정산한 베팅 번호에 늦은 추가 베팅이 오면 이어 붙인다 | 그 스테이크는 정산되지 않는다 |

BTi에서는 돈이 어긋나는 곳을 찾지 못했다. 다만 정산이 예약을 추정한다 — `purchase_id`로 찾지 못하면 그 회원의 가장 최근 예약에 붙인다. 정산의 본문에 예약 ID가 실려 오므로 추정할 까닭이 없다.

## 공통 구조

```
게임사 콜백 ─▶ 어댑터.normalize ─▶ GameEvent(들) ─▶ GameEventService.handle ─▶ GameEventResult ─▶ 어댑터.render ─▶ 응답
             (인증 · 형식 · ID 매핑)   정형 데이터        모든 게임사가 같은 판정 · 쓰기     정형 결과         (코드 · 형식)
```

- **게임사를 아는 것은 양 끝의 어댑터뿐이다.** 진입점은 이어 주기만 하고, 도메인에는 게임사 이름으로 갈라지는 코드가 없다.
- 한 콜백에 일이 둘이면(Pragmatic Play의 `result`에 실린 프로모션 당첨) 어댑터가 이벤트를 둘 낸다. 순서대로 처리하고 실패하면 멈춘다.

### 정형 데이터 `GameEvent`
| 칸 | 뜻 |
|---|---|
| `kind` | `AUTH` · `BALANCE` · `BET` · `WIN` · `CANCEL` · `END_ROUND` · `BONUS` · `RESETTLE` · 스포츠의 예약 넷 |
| `party` | 회원을 찾는 길 — 세션 토큰 또는 (`walletId` · 통화). 찾은 뒤의 처리는 같다 |
| `roundId` | **라운드 ID.** 돈이 움직이는 모든 이벤트에 있어야 한다. 비어 있으면 만들 수 없다 |
| `transactionId` | **트랜잭션 ID** — 기록 · 조회 · 에이전트 콜백에 쓴다. 판정에 쓰지 않는다 |
| `mappingId` | **매핑 ID** — 라운드 ID와 함께 중복을 가린다 |
| `betRef` | 이 이벤트가 가리키는 베팅. 정산 · 취소 · 재정산만 · 없으면 "그 라운드" |
| `betNumbers` | 베팅만 — 뒤의 정산이 이 베팅을 부를 번호가 매핑 ID와 다를 때 |
| `amount` · `finished` | 금액(게임사 표현) · 라운드가 끝났다고 게임사가 말했는가 |
| `winScope` | 정산이 무엇을 끝내는가 — `ROUND`(라운드에 한 번) · `BET`(베팅마다 한 번) · `OPEN`(여러 번 올 수 있다) |

`winScope`는 게임사 이름이 아니라 **정산의 모양**이다. 새 게임사는 셋 가운데 하나를 고른다.

### 왜 `betRef`가 따로 있는가
**"중복을 가리는 값"과 "정산이 가리키는 베팅"이 같지 않은 게임사가 있다.**
- Evolution은 둘 다 `refId`다.
- **Allbet의 추가 베팅은 베팅 번호(`betNum`)가 처음 베팅과 같다.** 베팅의 매핑 ID를 `betNum`으로 하면 추가 베팅이 중복으로 보여 **차감되지 않는다**. 베팅의 매핑 ID는 `tranId`이고, 정산이 `betNum`으로 베팅을 가리킨다.
- **BTi는 한 구매(`purchase_id`)에 정산이 여러 번 온다**(조합 베팅 · 정정). `purchase_id`로 중복을 가리면 두 번째 정산이 사라진다. 매뉴얼도 요청 ID(`req_id`)로 가리라고 한다.

### 게임사별 매핑
| 게임사 | 온 것 | 라운드 ID | 트랜잭션 ID | 매핑 ID | `betRef` | `winScope` |
|---|---|---|---|---|---|---|
| Evolution(0170) | 베팅 | `game.id` | `transaction.id` | `refId` | — | — |
| | 정산 | `game.id` | `transaction.id` | `refId` | `refId` | `ROUND` |
| | 취소 | `game.id` | `cancel-` + `transaction.id` | `refId` | `refId` | — |
| | 상금 | `promoTransaction.id` | `promoTransaction.id` | `promoTransaction.id` | — | — |
| Allbet | 베팅 | `gameRoundId-walletId` | `tranId` | **`tranId`** | (번호 `betNum`들) | — |
| | 정산(20) | `gameRoundId-walletId` | `tranId` | **`betNum`** | `betNum` | `BET` |
| | 수동 정산(21) | `gameRoundId-walletId` | `tranId` | **`tranId`** — 정정은 여러 번 온다 | `betNum` | `BET` |
| | 취소 | `originalDetails`의 `gameRoundId` + `-walletId` | `tranId` | `originalTranId` | `originalTranId` | — |
| | 이벤트 상금(40) | `tranId` | `tranId` | `tranId` | — | — |
| Pragmatic Play | 베팅 · 정산 | `roundId` | `reference` | `reference` | — (라운드) | `OPEN` |
| | 취소 | `reference`로 찾은 베팅의 라운드 | `refund-` + `reference` | `reference` | `reference` | — |
| | 조정 | `roundId` | `reference` | `reference` | — | — |
| | `bonusWin` · `promoWin` · `jackpotWin` | `reference` | `reference` | `reference` | — | — |
| | `result`에 실린 상금 | `promoWinReference` | `promoWinReference` | `promoWinReference` | — | — |
| BTi | 예약 | `reserve_id` | `reserve-` + `reserve_id` | `reserve_id` | — | — |
| | 베팅 확정 | `reserve_id` | `req_id` | `req_id` | `purchase_id` | — |
| | 정산 | 본문의 `Purchase ReserveID`(= `reserve_id`) | `credit-` · `debitc-` + `req_id` | `req_id` | `purchase_id` | `OPEN` |

- Pragmatic Play의 `reference`는 거래마다 하나다(매뉴얼 — 같은 `reference`를 다시 보내도 거래는 하나다). 매뉴얼에 글자가 없어 글자 인식으로 읽었다.
- `refund`의 `roundId`는 선택 파라미터라 기본으로는 오지 않는다. 우리가 등록한 베팅에서 읽으므로 켜 달라고 요청할 필요가 없다.
- SexyCasino는 자기 계획서에서 같은 표를 채운다.

### 라운드 ID가 없는 콜백
**돈을 움직이지 않는다.** 빈 값으로 등록하지도, 우리가 라운드를 추정해 넣지도 않는다. 어댑터가 ERROR 로그를 남기고 **게임사가 다시 보내는 코드**로 답한다(BTi는 성공할 때까지 1분마다 · Allbet은 50000). 원문 로그에서 실제로 온 파라미터를 보고 정한다.

- **BTi의 정산** — 주소에는 `req_id`와 `purchase_id`뿐이지만 본문의 `Purchase`에 `ReserveID`가 있고, 매뉴얼의 필드 표가 이것을 `reserve_id`라고 적는다(6.3절 · 정산 본문의 예시 · 시험 문서의 `DebitCustomer` 예시). Combo Bonus도 같은 본문이다. 지금은 본문을 읽지 못해도 정산하는데, 이제 본문이 필수다. 구매가 여럿이면 주소의 `purchase_id`와 같은 것을 쓴다.

### 확인을 기다리는 것 (② · ③ 전에 답이 필요하다)
1. **Pragmatic Play의 `refund`인데 그 베팅이 없을 때.** 라운드 ID를 읽을 베팅이 없어 "먼저 온 취소"를 등록할 수 없다(문제 B). ①에서는 지금대로 등록하지 않는다.
2. **Allbet의 행사 상금(30).** 매뉴얼은 라이브의 30 · 31에서 `details`가 `NULL`이라고 적는다. "둘 다 없으면 정상이 아니다"를 그대로 따르면 거절하게 된다. ①에서는 지금대로 받는다.

### 판정 — 모든 게임사가 같다
"키" = 라운드 ID + 매핑 ID.

| 온 것 | 순서대로 본다 |
|---|---|
| 베팅 | 같은 키의 취소가 있다 → 거절 / 같은 키의 베팅이 있다 → 원래의 답 / **게임사가 끝냈다고 한 라운드다** → 거절(C) / 가리키는 번호의 베팅이 이미 정산됐다 → 거절(D) / 문 · 한도 · 잔액 → 차감 |
| 정산 | 같은 키의 정산이 있다 → 원래의 답 / `ROUND`인데 라운드가 정산됐다 · `BET`인데 그 베팅이 정산됐다 → 이미 정산됨 / **가리키는 베팅(없으면 그 라운드의 베팅 가운데 하나라도)이 성립해 있지 않다** → 모르는 베팅(A) / 처리 중 → 다시 보내게 / 지급 |
| 취소 | 같은 키의 취소가 있다 → 원래의 답 / 베팅이 없다 → **취소로 등록해 두고**(B) 모르는 베팅 / 처리 중 → 다시 보내게 / 그 베팅을 가리킨 정산이 있다 → 이미 정산됨 / 돌려준다 |
| 라운드 종료 | 열린 라운드가 없으면 성공 / 닫고 "끝난 라운드"로 등록한다 |
| 보너스 · 재정산 | 같은 키가 있다 → 원래의 답 / 지금의 판정 |

- **"끝난 라운드"는 게임사가 끝을 알린 것만 등록한다**(종료 통지 · `finished` · `ROUND` 정산). 남은 베팅이 없어 우리가 닫은 라운드(Allbet의 전부 취소)는 등록하지 않는다 — 같은 판에 다시 걸 수 있다.
- Pragmatic Play는 모르는 베팅의 취소에 여전히 성공으로 답한다. 답하는 말은 어댑터의 것이고, **등록은 공통이다.**

### 정형 결과 `GameEventResult`
코드 · 잔액 · 우리 거래 ID에 **까닭**을 더한다: `DONE` · `REPLAYED` · `IN_PROGRESS` · `UNKNOWN_BET` · `ALREADY_SETTLED` · `ALREADY_CANCELLED` · `ROUND_CLOSED` · `NOT_ESTABLISHED`(확정된 실패) · `APPLIED_UNCONFIRMED`(원장에는 적었으나 에이전트의 답이 없다) · `REFUSED`(그 밖의 거절 — 코드를 본다). 어댑터는 이 값만 보고 게임사의 코드를 고른다.

### 바꾸지 않는 것
돈이 움직이는 규칙은 그대로다 — 심리스 차감은 에이전트 먼저 · 지급은 원장 먼저 · 당첨 한도 · 베팅 한도 · 재정산 · 원장의 줄 · **에이전트에게 가는 콜백의 본문** · 에이전트 API · 관리자 API · 스냅샷.
스포츠의 예약(예약액 · 확정 합 · 마감)은 카지노에 없는 상태라 `domain/sports`가 계속 맡는다. 들어오는 길과 돈을 움직이는 판정은 같은 것을 쓴다.

## 서버 — xgs-api-v2 (PR 셋)

### ① ID 셋과 중복 키 (동작은 그대로)
- [x] `V0079` — `game_txn_dedup`에 라운드 ID를 더하고(**NOT NULL · 빈 글 금지 · 기본값 없음**) `provider_txn_id`를 `mapping_id`로 · PK는 (회원 · 통화 · 종류 · 게임사 · 라운드 ID · 매핑 ID). `game_transaction`에도 게임사의 라운드 ID와 `mapping_id`를 둔다(NOT NULL)
- [x] 정리 잡이 중복 키를 우리 거래 ID로 찾게
- [x] 문제 A–D를 재현하는 시험(`GameTxnIT.problemA…`–`problemD…` — 지금의 잘못된 동작을 단언한다 · ③이 고치면서 단언을 뒤집는다)

### ② 정형 이벤트와 입구 하나
- [ ] `GameEvent` · `GameEventResult` · `GameEventService.handle` — 열두 갈래를 회원 찾기 → 중복 → 판정 → 쓰기의 한 길로
- [ ] 진입점을 줄인다 · 어댑터 넷(기준 · Pragmatic Play · BTi · Allbet)이 위 표대로 이벤트를 낸다 · 옛 명령 타입 삭제
- [ ] 구조 시험(`ArchitectureTest`) — 도메인이 어댑터를 모르고, 어댑터가 저장소를 부르지 않는다
- [ ] 있던 시험이 기대 값을 바꾸지 않고 통과한다(부르는 모양만 바뀐다)

### ③ 공통 규칙으로 고치기
- [ ] A–D · 두 모드 · 네 어댑터에서
- [ ] **같은 시험 묶음을 모든 어댑터에 돌린다** — 재전송 · 거래 ID만 다른 중복 · 먼저 온 취소 · 실패한 베팅의 정산 · 끝난 라운드의 베팅 · 동시에 온 둘. 새 게임사는 이 묶음을 통과해야 끝난 것이다
- [ ] BTi — 정산이 본문의 `ReserveID`로 예약을 찾는다(가장 최근 예약에 붙이던 추정을 없앤다)
- [ ] 라운드 ID가 없는 콜백은 어느 어댑터에서도 돈을 움직이지 않는다
- [ ] Allbet — 추가 베팅이 차감된다
- [ ] 문서 — `docs/providers/*` · `CLAUDE.md`의 파이프라인 설명 · 0152의 "취소를 기억하지 않는다"가 바뀐 것

PR마다 완료 조건: `./gradlew build` + 통합 테스트. ③ 뒤에 로컬 통합 검증(앱 넷 · 가짜 게임사와 에이전트 · 원장 점검과 집계 대조가 `CLEAN`).

## 묻지 않고 정한 것
- 0170보다 **먼저** 한다. Evolution을 지금 구조에 얹으면 입구가 하나 더 늘고 바로 다시 고치게 된다.
- 매핑 ID는 우선 저장만 하고 관리자 화면 · API에는 내보내지 않는다.
- 옛 줄(개발 · 시험 자료)의 라운드 ID는 이미 적힌 라운드에서 채우고, 라운드가 없던 보너스는 그 거래 ID로 채운다. 세 게임사가 중지 상태라 돈에 닿지 않는다.
- 상금에 라운드 ID가 있어도 우리 라운드를 열거나 합계에 더하지 않는다. 에이전트의 `bonus` 본문에도 싣지 않는다(지금 그대로).

## 예상
내가 짓는 시간으로 서너 시간 안팎이다 — 0169의 PR 셋이 두 시간 정도였고, 이번에는 이미 있는 판정과 시험을 함께 고친다.

## 세션 로그
- 2026-12-24 workspace — 진입점 · 어댑터 넷 · 판정 · 스포츠 예약을 읽고 썼다. BTi · Allbet은 매뉴얼의 중복 규칙도 다시 확인했다. 코드는 바꾸지 않았다.
- 2026-12-24 workspace — 사용자 결정(라운드 ID는 NOT NULL · BTi는 `reserve_id`)을 반영했다. 앞서 "BTi의 정산에는 예약 ID가 없다"고 적은 것은 주소만 보고 쓴 잘못이다 — 본문에 있다. 게임사 넷의 라운드 ID를 매뉴얼에서 다시 확인하고 확정하지 못한 둘을 질문으로 남겼다.
- 2026-12-24 xgs-api-v2 — ①을 구현했다. ID 셋(`TxnIds`)이 거래와 중복 키에 적힌다. 매핑 ID는 아직 모든 게임사에서 트랜잭션 ID와 같다(게임사별 값은 ②에서 어댑터가 낸다). 취소 · 정산 · 재정산은 매핑 ID까지로 찾고 되돌릴 베팅의 라운드를 쓴다. 게임사에 보이는 동작이 바뀐 곳은 둘이다 — Pragmatic Play `refund`가 `roundId` 없이도 통과하고, Allbet 취소는 `originalDetails`가 없으면 거절한다. 문제 A–D는 넷 다 시험으로 재현됐다. **남은 틈**: BTi의 같은 정산이 동시에 두 번 와 서로 다른 예약으로 풀리면 라운드가 달라 중복으로 보지 못한다 — ③이 본문의 `ReserveID`로 예약을 찾으면 없어진다.
