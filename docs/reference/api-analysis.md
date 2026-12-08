# X-SOLUTION 매뉴얼 분석 (manual.xg-solution.com)

분석일: 2026-08-28 · 전 섹션(Overview / API / Seamless / Precaution) 정독 · **2026-09-17 증보분 추가(문서 말미)**

## 문서 구조
OverView(Wallet Outline, Preliminary Step, Requirements, Terminology) / API(List, Return Code, Games, User, Provider, Agent, Transaction) / SEAMLESS(Requirements, Launch, Transaction History, Member Balance, DEBIT, CREDIT, END ROUND, BONUS, Return Code) / Currency Code / Language Code / Precaution
→ 2026-09 증보: User/**Session Termination** · Transaction/**Check bet detail · Data Detail · Data Detail by Period** · SEAMLESS/**Resettlement · Resending Mechanism** · **Campaign**(10)

## 두 통합 모드

### MODE A — SEAMLESS (동기, 인바운드)
에이전트가 원장 보유. 프로바이더 → 우리 → 에이전트 콜백 → 응답 → 프로바이더.
```
GET  [AgentCallbackUrl]/balance/:userId
POST [AgentCallbackUrl]/debit     {userId, providerCode, gameId, currency, roundId,
                                   transactionId, amount, creditAmount, isFinished, detail}
POST [AgentCallbackUrl]/credit    {… amount, isCancel, isFinished, detail, refId}
POST [AgentCallbackUrl]/end_round {userId, currency, providerCode, roundId}
POST [AgentCallbackUrl]/bonus     {userId, providerCode, gameId, currency, transactionId, amount}
POST [AgentCallbackUrl]/resettlement {…, amount, type: refund|recovery}   ← 2026-09 증보

성공 → {"status":200, "balance":10000}   실패 → {"status":10000}
인증: 헤더 API-KEY (양방향 동일 키)
```

핵심 규칙:
- **모든 응답이 balance를 실어 보냄** → 콜백이 곧 잔액 조회. 별도 balance 호출하면 예산 2배
- **creditAmount가 not null이면 별도 credit 콜백 없음** → 한 debit이 BET+WIN 두 사건
- **취소 = credit + isCancel=1** (별도 rollback 엔드포인트 없음)
- **isFinished가 라운드 종결의 기본 신호**, end_round는 일부 프로바이더만
- **debit 실패 → 베팅 미성립 → credit(취소 포함) 미발생**
- **중복 호출은 처리하지 말고 성공 응답만** (스펙에 명시)
- 일부 프로바이더는 패배 시 credit 미발송 → end_round 즉시
- **에이전트 잔액 부족 시, debit에 정상 응답해도 프로바이더에 베팅 미전달**
- refId: 아케이드 등 debit 매핑이 어려울 때의 보조 키

### MODE B — TRANSFER (비동기, 아웃바운드)
우리가 원장 보유. 포인트를 에이전트↔유저↔프로바이더 지갑으로 이동.
`/user/point/transfer`, `/user/point/collect`, `/provider/transfer`, `/provider/collect(All)`, `/user/point`, `/agent/point`
- **프로바이더 응답 30초 초과 가능**, AJAX 권장
- 전체 프로바이더 일괄 요청 미지원 (개별 호출만)
- Point Transfer Support: 유저가 진입한 프로바이더로 잔액 자동 이동 (동시 2개 게임 불가, 점검 중이면 실패)

## 에이전트 계층 (Terminology)
```
adm → AG(상위 에이전트) → SB(하위 에이전트) → US(유저) → GP(프로바이더 지갑)
UP2DW/DW2UP · AG2US/US2AG · US2GP/GP2US
BET_D(스포츠 베팅 예치) BET_R(베팅 거부) BET_C(베팅 취소 환불) WIN_C(당첨 취소 회수) BONUS
```
userId: 소문자+숫자만, 6~30자. walletId는 에이전트 3자 prefix로 자동 생성 → **테넌시 경계** (신규 설계에서는 접두 없는 전역 시퀀스 wallet_id로 대체, D19)

## 리턴 코드 (14종 고정, API/Seamless 공통)
```
200 Success(200) / 10000 Unknown error(500) / 10001 User not found(404)
10002 Auth failed(401) / 10003 No permission(401) / 10004 Duplicate transactions(409)
10005 Not allowed value(422) / 10006 Duplicated user id(409) / 10007 IP not allowed(403)
10008 Invalid game(403) / 10009 Invalid provider(403) / 10010 Invalid bet line(403)
10011 Provider maintenance(503) / 10012 Invalid search period(400) / 10013 Bad request(400)
```
⚠️ **잔액 부족 코드 없음** → 에이전트가 10000으로 응답할 수밖에 없음 (신규: 10014 신설, 10015 Agent suspended 신설)

## 이력 조회 `/api/v1/transactions`
page, perPage(1~5000), startDate, endDate, currency, status(progress|completed), providerCode?, userId?, order
- **최대 1시간 구간** (초과 시 10012), 권장 30분 구간 + 초당 1회
- 시각 4종: startDate(베팅시작) endDate(베팅종료) settledDate(정산반영) **dataInsDate(데이터입력)**
- **조회 기준 = dataInsDate** → 단조성 미보장 시 누락 위험
- addedTransaction: 프리스핀 처리 구분 (1=종료 확인 후 잔액변동 없음, 0=있음)
- maxWinningAmountExceeded 플래그
- 응답: txId, roundId, transferType, betAmount, winAmount, beforeAmount, afterAmount, status, gameId/Title/Data, providerCode/Name, gameCategory, gameType, agentId, userId

## 기타 API
- `/api/v1/game/launch` — gameId, userId, currency, language, **limit**(betline), **maxWinningAmount**, isMobile → launch URL. **URL 수정 금지** (수정 시 슬롯 베팅 미처리)
- `/api/v1/game/limits` — 프로바이더×통화별 limitCode (예: L_EVL_KRW01 = 1,000~5,000,000). 미지정 시 에이전트 설정 → 게임 기본값 폴백. 일부 프로바이더만 다중 베팅라인 지원
- `/api/v1/getIncompleteRounds` — providerCode, userId, currency 필수. **현재 Pragmatic Play만 지원**
- `/api/v1/transactions/detail/tie/list` — 바카라 Tie 결과. raw data 미지원 프로바이더는 오차
- `/api/v1/user` — 유저 생성

## 통화 (19종)
KRW USD CNY JPY EUR MYR **VND(1:1000)** PHP THB BRL **IDR(1:1000)** INR USDT CAD HKD MXN ARS AUD NZD

⚠️ **VND·IDR은 모든 요청/응답 금액을 1000으로 나눈 값으로 주고받음** (100,000 VND → 100) — 신규에서는 `currency.agent_wire_scale`(우리↔에이전트). 게임사↔우리 비율은 별도(`provider_currency.provider_wire_scale`)

## Precaution
- **DDoS 방어**: 같은 URL(파라미터 제외) 초당 100회 초과 → IP 24시간 자동 차단
- 프로바이더별 잔액은 합산하지 말고 개별 표시 권장 (인게임 잔액은 진입한 프로바이더 것만 반영)

## 신규 시스템에서 고칠 항목 (전부 additive 가능)
1. **잔액 부족 리턴 코드 신설** (예: 10014) — 정상 거부와 시스템 오류 구분
2. **HMAC 서명 + 타임스탬프 헤더 추가** — 현재 공유 API 키만, 재전송 공격 가능
3. **통화 wire scale factor를 설정화** — 1:1000 변환을 어댑터 경계 한 곳에만
4. **이력 조회에 단조 증가 `seq` 커서 추가** — dataInsDate 기준은 동시 커밋 시 누락 발생
5. **타입 정규화** — amount가 debit/credit은 string, bonus는 number. isFinished/isCancel은 '0'/'1' 문자열
6. **IP 24h 차단 → 에이전트 단위 429 + Retry-After** — 정상 트래픽이 차단될 수 있음
7. **에이전트 비활성 코드 신설** (10015 Agent suspended) — D16

## 프로바이더 능력 매트릭스 (어댑터가 선언해야 할 축)
미종결 라운드 조회 지원 / 별도 end_round 발송 / 패배 시 credit 발송 / 다중 베팅라인 / raw 게임데이터 / debit에 creditAmount 병합 / refId 매핑 제공 / **재전송 스케줄(resend_policy)** / 캠페인 지원 / 통화별 플레이어 ID / 상세 데이터 형식

---

## 증보 분석 (2026-09-17) — 매뉴얼 업데이트분

목차에 추가된 항목: API/User **Session Termination** · API/Transaction **Check bet detail · Data Detail · Data Detail by Period** · SEAMLESS **Resettlement · Resending Mechanism** · **Campaign**(10개). 아래는 전부 신규.

### 캠페인 API (에이전트 → 우리)
```
POST   /api/v1/campaign               name(≤100) · type(1 FreeSpin|2 FreeChip) · payMethod(1 Batch|2 Sequential)
                                      · startDate/endDate("2026-01-01 00:00:00" 로컬 문자열) · currency   → {id, campaignId "CFS…"}
PATCH  /api/v1/campaign/:id           + numOfRounds · betAmountPerRounds (전부 optional)
GET    /api/v1/campaign               pageStart · pageSize · order(1 asc|2 desc) → campaigns[{id, campaignId, name, status, type, gameType, currency, startDate, endDate, createAt}]
GET    /api/v1/campaign/:id           단건
DELETE /api/v1/campaign/:id
POST   /api/v1/campaign/:id/user      userId                 → 등록 건 (같은 회원 중복 등록 허용)
GET    /api/v1/campaign/:id/user      users[{loginId, name, opApiId, campaignRounds, remainingRounds, status, campaignWinAmount, createAt, updateAt}]
POST   /api/v1/campaign/:id/game      gameId
GET    /api/v1/campaign/:id/game      games[{tpCode, gameId, gameTitle, gameTitleKr, createAt}]
PATCH  /api/v1/campaign/:id/status    status(1 Active|2 Inactive) — 생성 직후 기본 상태는 Pending
```
- campaignId 접두: `CFS`(Free Spin) · `CFC`(Free Chip) + 숫자 8자리
- **같은 회원을 한 캠페인에 여러 번 등록 가능, 등록 건마다 별도 보상 대상.** 20스핀 캠페인에 2회 등록 → 총 40스핀
- **Batch**: 조건 충족 시 그 회원의 모든 등록 건을 한 번에 지급. **Sequential**: 등록 건을 하나씩, 조건이 충족될 때마다 다음 건
- 응답 형식이 두 가지 혼재(`status/data` vs `returnCode/description`) — 신규는 하나로 통일하고 구형은 호환 계층에서
- ⚠️ 매뉴얼 오타: Register Campaign Game의 샘플 URL이 `/user`로 적혀 있음(실제는 `/game`)
- ⚠️ `campaignWinAmount: 10,000` 처럼 숫자에 콤마 — 문자열/숫자 혼재 주의

### 세션 종료 `POST /api/v1/game/quit`
providerCode · userId · currency 필수. **트랜스퍼 = 회원 게임 종료, 심리스 = 회원 베팅 차단.** (매뉴얼 표현. V2 설계에서는 두 모드 모두 게임사 세션 종료 API를 호출하고 `terminated_at` 로직을 동일하게 둔다 — 마스터플랜 v2.4 §04)

### 거래 상세
- `GET /api/v1/transactions/detail` — currency·providerCode 필수, transactionId 또는 roundId 중 하나. 결과는 URL·Img URL·JSON·HTML·TEXT 중 하나
- `GET /api/v1/transactions/detail/rawdata` — 동일 파라미터. 바카라 **`isTie: 1`이면 `tieAmount`에 환불액**, Tie가 아니면 둘 다 null

### 재정산 콜백 (우리 → 에이전트) `POST [AgentCallbackUrl]/resettlement`
```
{userId, providerCode, gameId, currency, roundId, transactionId, amount, type: "refund" | "recovery"}
성공 {status:200, balance} · 실패 {status:10000}
```
- **refund = 자산 반환, recovery = 자산 회수.** 중복 호출은 처리하지 말고 성공 응답만
- 기존 `credit + isCancel=1`과 별개 — 이미 종결된 거래를 게임사가 사후에 되돌리는 경로

### 게임사 재전송 규칙 (Resending Mechanism) — 게임사 → 우리
| 게임사 | debit 재전송 | credit 재전송 |
|---|---|---|
| Allbet | 없음 (실패 베팅은 credit 환불) | 0초·20초·1분·3분·9분·27분·1h21m·4h3m·12h9m·36h37m (10회) |
| Evolution | 없음 (실패 베팅은 credit 환불) | 1분·5분·10분 (3회) |
| PragmaticPlay Live | 5초 뒤 1회 | 첫 10분 매분 → 50분간 10분마다 → 23시간 매시간 (24h) |
| PragmaticPlay Slot | 5초 뒤 1회 | 15분마다 24시간 |

→ 신규 설계 반영: `provider.resend_policy` 능력축 · 멱등 캐시 TTL ≥ 48h · **debit은 대부분 재전송되지 않으므로 debit 응답 실패 = 베팅 미성립 + credit 환불 수신 대비** · 우리→에이전트 재시도도 24시간 이상

### 설계 반영 요약
| 매뉴얼 항목 | 마스터플랜 / ERD |
|---|---|
| 캠페인 10 API | `campaign` · `campaign_game` · `campaign_registration`(등록 건 단위, 회원 중복 허용) · 기간은 에이전트 타임존 해석(D17) |
| game/quit | **두 모드 동일**: `game_session.terminated_at` 표식 → 게임사 세션 종료 API 호출 → (트랜스퍼) 게임 지갑 회수. 이후 그 세션 DEBIT 거부, 진행 라운드 CREDIT·취소·END_ROUND 통과 (v2.4) |
| detail / rawdata | `game_transaction_raw` + 게임사 프록시 · `detail_format` 능력축 · Tie는 rawdata |
| resettlement | 콜백 kind RESETTLEMENT · `asset_log` RESETTLE_REFUND/RECOVERY · `game_transaction.type=RESETTLE` |
| resending | `provider.resend_policy` · 멱등 TTL · 에이전트 재시도 스케줄 |

---

## 스포츠 게임사 콜백 분석 — BTi Seamless API for NBS 4.4.3 (2026-09-18)

스포츠 타입 게임사의 기준 계약. 대부분의 스포츠 게임사가 같은 흐름이므로 어댑터는 이 모델로 정규화한다. 반영: 마스터플랜 v2.6 §04 · ERD v2.5 §06(스포츠 5테이블).

### 통신 형태
- 게임사 → 우리 단방향(HTTPS GET/POST). 응답은 `key=value` CRLF 텍스트(`error_code`·`error_message`·`trx_id`·`balance`). 소수(decimal)만, cent 모드 없음.
- 엔드포인트 7개 + JS balance API 1개. **ValidateToken·Reserve는 게임사 프론트 서버 IP, 나머지는 백엔드 IP**(allowlist 둘).
- 로그인: `?operatorToken=` 쿼리 토큰(≤255자, URL 문자만). 우리 게임 세션 토큰을 그대로 쓴다. JS가 30초마다 balance API 호출(잔액 갱신 + 세션 유지).
- **재전송**: Reserve·ValidateToken만 오류 허용. 나머지는 성공(0)을 받을 때까지 최장 **7일** 재전송(초반 빈번, 후반 드묾). Reserve 무응답 → CancelReserve를 성공할 때까지.
- IDR·VND는 1:1000으로 절삭(게임사 화면·BO 전부) → `provider_wire_scale = 1000`.

### 명령 7종
| 명령 | 방식 | 키 파라미터 | 멱등키 | 오류 | 핵심 규칙 |
|---|---|---|---|---|---|
| ValidateToken | GET | auth_token | — | -2 CustomerNotFound · -3 TokenNotValid · -6 RestrictedCustomer | 응답 cust_id·cust_login(영문·숫자·_만, **생성 후 불변·고유**), currency_code(불변), balance, city/country, extSessionID(선택), data XML(선택: 종목별 Min/MaxBet) |
| Reserve | POST(XML) | cust_id · reserve_id(INT64) · amount · extsessionID | reserve_id | -2 · -4 InsufficientFunds · -6 · -23 NoExistingSession · 커스텀 -160~-240 | 구매 시도당 1회. amount 0 = 프리벳. XML은 임시 티켓. 중복 reserve_id는 첫 응답 그대로. 예약은 Commit/Cancel까지 열림 |
| DebitReserve | POST(XML) | reserve_id · amount · req_id(INT64) · purchase_id(INT64) | req_id | **불가**(0 필수) | 베팅마다 1회, amount ≤ 예약액(합계 초과 ≤ 0.01 허용). 트레이더 부분 수락으로 예약액보다 작을 수 있음. XML = 확정 베팅(BetID·PurchaseID 포함). **응답 trx_id는 호출마다 달라야**(수신 확인 지표) |
| CancelReserve | GET | reserve_id | reserve_id | 0 필수(예약 없음도 0 + "Reserve was not found") | DebitReserve가 있으면 오류. 중복은 첫 응답 |
| CommitReserve | GET | reserve_id · purchase_id | reserve_id | 불가 | 예약 종료 + 미사용액 환불(예약 − ΣDebitReserve, ≤0.01 무시). **DebitReserve보다 먼저 올 수 있음 → 기다린다**. 중복은 같은 trx_id |
| CreditCustomer | POST(XML) | req_id · amount · purchase_id | req_id | 불가 | 정산·상태 변경마다(선택/베팅/구매). 2분 창 합산이 양수면 Credit. 여러 구매가 한 명령에. amount 0 = 패배. 콤보/시스템은 마지막 선택 정산까지 Open |
| DebitCustomer | POST(XML) | req_id · amount · purchase_id | req_id | 불가 | 결과 정정(재정산)만. 구매 용도 아님 |

### 정산 XML 구조와 판독 규칙
```
Credit/Debit (CustomerID · MerchantCustomerCode · Amount)
 └ Purchases → Purchase (ReserveID · PurchaseID · seq_num · CreationDateUTC · CurrentStatus Opened|Closed · CurrentBalance ·
                          NumberOfLines/Open/Settled/Won/Lost/Canceled/Draw/CashoutLines)
     └ Selections → Selection (NewLineID/EncodedID · BranchID/Name · MasterLeagueID · NewLeagueID · LeagueName · NewEventID · EventName ·
                                HomeTeam/AwayTeam · EventDateUTC · EventTypeID · LineTypeID ML/HC/O/U · RowTypeID · Points · DecimalOdds ·
                                YourBet · IsLive · LiveScore1/2 · Score · MarketID · Trans* 번역명)
         └ Changes → Change (ID 문자열 · OldStatus · NewStatus · Amount · PrevBalance · NewBalance · DateUTC · TriggeredResult)
             └ Bets → Bet (ID · BetType/BetTypeID · Amount · OldStatus · NewStatus · Odds · IsFreeBet · IsLive · BetSettledDate · IsResettlement · ActionType …)
```
- **상태 코드**: 0 Opened · 1 Lost · 2 Won · 3 Draw · 4 Canceled · 16 Half Lost · 17 Half Won · 32 Cashout · 7~31 순위(아웃라이트·경마).
- **베팅 유형**: 1 Single · 2 Combo · 3/13 System · 5/7 QA · 6 Exact Score. 콤보의 각 라인은 같은 BetID·BetTypeID.
- **최신 판정**: seq_num이 큰 것이 최신. 같으면 CreationDateUTC가 큰 것. 10초 넘게 응답이 없으면 재전송 큐로 가서 **순서가 뒤바뀔 수 있다**(3이 6보다 늦게).
- Changes.NewStatus = 선택(경기) 상태, Bets.NewStatus = 티켓 상태. 콤보는 선택이 Won이어도 티켓은 Opened일 수 있다.
- **재정산**: 별도 명령 없음. IsResettlement 필드 대신 OldStatus/NewStatus·PrevBalance/NewBalance 변화로 판정.
- **유효 스테이크**는 게임사가 주지 않는다: Won/Lost = stake, Half = stake/2, Draw/Canceled/Cashout = 0. OrgStake = 회원이 건 금액, Stake = 수락된 금액.
- 특수 표식: ActionType = Risk Free Bet | Combo Bonus(ChangeID `_1` 접미, Prev/NewBalance 0, Amount = 보너스) | Early Payout | Partial Cash Out(새 purchase_id, PartialCashOutOriginalBetID, RemainingStakeAfterPartialCashout). IsFreeBet·FreebetAmount·ReserveAmountType(Real/FreeBet/RiskFreeBet)·BonusID·BonusCampaignID·FreebetSource. Cashout은 Opened로 돌아가지 않음(Canceled로는 갈 수 있음). Contribution(1% 게이미피케이션).
- ValidateToken data XML: `<Sport MinBet MaxBet>` 기본 + `<Branch ID MinBet MaxBet/>` 종목별 → 우리 `bet_limit`(category SPORTS · 종목 = game 행)에서 생성.
- 커스텀 오류 -160~-240: Reserve에서 반환하면 게임사가 다국어 메시지 표시(사전 등록 1~3일).

### 레거시 처리와 V2 매핑
| 레거시 | 레거시 동작 | V2 |
|---|---|---|
| RESERVE | 예약액 차감 · TRANSACTIONS + THIRDPARTY_SPORTS_RESERVATION · 예약 테이블로 멱등 | `RESERVE` 거래(−amount, BET) · `sports_reservation` OPEN + `sports_purchase` OPEN · 멱등 dedup + reservation UK |
| DEBIT_RESERVE | 베팅 정보 저장 · SPORTS_BET + BET_LINE · 예약 없으면 거부 | `RESERVE_DEBIT` 정보 행 · `sports_bet` + `sports_bet_selection` · 예약 없어도 오류 0 + 운영 큐(BTi는 오류 불가) |
| CANCEL_RESERVE | 차감 반환 · 취소 | `RESERVE_CANCEL`(+reserve, CANCEL) · DebitReserve 있으면 오류 |
| COMMIT_RESERVE | 예약 확정 · 금액 변동 시 차액 처리 | `RESERVE_COMMIT`(+refund, RESETTLE_REFUND · 차액은 원금보다 작음, 그대로) · 심리스 resettlement(refund) · Commit 선행 시 보류 |
| CREDIT/DEBIT_CUSTOMER | Credit 처리 · 결과 정정은 REFUND/RECOVERY | 첫 정산 `SETTLE`(+, WIN/BONUS) · 정정 `SETTLE`(+, RESETTLE_REFUND)·`SETTLE_DEBIT`(−, RESETTLE_RECOVERY) — 금액은 원금과 무관하게 게임사 값 그대로 · Change마다 `sports_settlement_change` |
| TRANS_TYPE BET_R/BET_D/BET_C/WIN_C | | RESERVE / RESERVE_DEBIT / RESERVE_CANCEL / SETTLE_DEBIT (+ RESERVE_COMMIT·SETTLE 신설) |
