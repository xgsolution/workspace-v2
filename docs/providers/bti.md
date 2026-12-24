# BTi — 스포츠북 (`S_BTIs`)

계획서 0154 · 0155 · 0156 · 0157 · 0158 · 0159 · 0160 · 0161 · 0162. 매뉴얼은 `docs/provider-manual/S_BTIs/`(Seamless API (NBS) 4.4.3 · Test Cases 1.1.2 · JavaScript API 4.1.2 · Gamification Appendix · Flows 2.0 · `whl_v6.js`). 구현 메모는 `xgs-api-v2/docs/providers/bti.md`.

**매뉴얼의 "엔드포인트 일곱 + 잔액 API 하나"를 전부 지었다. 실제 BTi 호출은 확인하지 못했다.**

## 한눈에

| 항목 | 값 |
|---|---|
| 코드 · 주소 | `S_BTIs` · `/callback/s-btis/{operation}` |
| 게임사 인증 | **호출 IP뿐이다**(매뉴얼에 서명이 없다) |
| 응답 형식 | `text/plain`의 `key=value` 줄(잔액 갱신만 JSON) |
| 회원 ID | `cust_id` = 우리 `walletId` |
| 세션 | `extSessionID`로 세션 토큰을 되돌려 싣는다 |
| 게임사 등록 | V0072 — `provider` 한 줄(**중지 상태**) + 스포츠북 게임 한 줄(`s-btis-sportsbook`) · 통화 · 월렛 할당은 넣지 않았다 |
| 실행기 | 게임사를 부르지 않는다 — `<XS_BTI_SPORTSBOOK_URL>/?operatorToken=<세션 토큰>` |

## 환경 변수 (이름만)

- 콜백 앱: `XS_BTI_PROVIDERS`(켤 코드) · 코드마다 `XS_BTI_ALLOWED_IPS_<코드 대문자>`(**없으면 앱이 뜨지 않는다**) · `XS_BTI_COUNTRY` · `XS_BTI_CITY` · `XS_BTI_REFRESH_ORIGINS`(잔액 갱신의 CORS 출처)
- 콜백 앱도 프록시 뒤에서는 `XS_FORWARD_HEADERS=native`여야 호출 IP를 읽는다.
- 실행기(에이전트 API 앱): `XS_BTI_SPORTSBOOK_URL`
- 워커: `XS_ALERT_SPORTS_ORPHAN_MINUTES`(고아 예약 알림의 기준 · 기본 60분)

## 오퍼레이션

새 거래 종류를 만들지 않고 **있는 판정에 얹었다.**

### ① 로그인 흐름 (계획서 0154)

- `ValidateToken` — 세션 인증. 판정은 공통의 세션 인증 그대로(게이트 포함).

### ② 예약 흐름 (계획서 0155) — `reserve` · `debitreserve` · `cancelreserve` · `commitreserve`

- **예약 = 차감**(`BET` · 라운드 = 예약 ID). 세션 토큰 `extsessionID`가 있어야 한다(없으면 -23). 예약액 0은 프리 베팅.
- **베팅 확정(`debitreserve`)은 돈이 움직이지 않는다** — 예약의 확정 합만 는다(`req_id`마다 한 번).
- **취소 = 그 차감의 취소**(확정이 없는 예약만). **모르는 예약의 취소는 실패(-1)다**(사용자 결정 2026-12-24 · 다시 온 취소도 같다). 표식을 남겨 늦게 온 그 예약을 받지 않는다. **매뉴얼과 다르다**: 매뉴얼은 `CancelReserve`에 언제나 0으로 답하라고 하고 0을 받을 때까지 다시 보낸다(길게는 7일) — 우리에게 닿지 않은 예약의 취소는 그동안 되풀이해 오고, BTi의 시험 항목에서 걸릴 수 있다.
- **베팅이 확인되지 않는 확정 · 마감 · 0원 정산은 실패(-1)다**(사용자 결정 2026-12-24 — 모든 게임사 공통): 모르는 · 취소된 · 성립하지 않은 예약. 차감이 처리 중이면 -1로 답해 다시 오게 한다. 이미 마감한 예약의 마감은 성공이다.
- **마감 = 쓰지 않은 예약액(0.01 초과)을 재정산 환불로 돌려주고 라운드를 닫는다.** 확정 없이 온 마감은 첫 확정을 기다린다.
- 응답은 `balance`와 `trx_id`(재전송에 같은 값). 잔액 부족은 -4 + 지금 잔액.
- 리포트의 베팅 금액은 예약액이고 쓰지 않은 몫은 재정산 환불이다.

### ③ 정산 (계획서 0156) — `creditcustomer` · `debitcustomer`

- **CreditCustomer = 지급(`WIN`)** — 세션도 열린 라운드도 없이 온다: 회원은 `cust_id` · 원 거래는 그 예약의 차감 · 월렛은 그 차감이 쓴 것. 게이트를 보지 않고 라운드 합계를 건드리지 않는다. 심리스는 원장이 먼저이고 에이전트 `credit`.
- **DebitCustomer = 재정산의 회수**(트랜스퍼에서 지갑이 모자라면 -4).
- `req_id`마다 한 번 · **금액 0은 거래 없이 잔액만.**
- 예약은 **본문의 `Purchase ReserveID`**로 찾는다(계획서 0171 — 구매가 여럿이면 주소의 `purchase_id`와 같은 것). 본문이 없거나 예약 ID를 하나로 정할 수 없으면 돈을 움직이지 않고 ERROR 로그 + -1, 우리가 모르는 예약 · 취소된 예약도 -1이다(BTi가 다시 보낸다 · 짐작으로 다른 예약에 붙이지 않는다). `ReserveID`는 정산 본문에 언제나 온다(사용자 확인 2026-12-24). 여러 구매를 묶은 정산은 한 예약에 적힌다.

### ④ 브라우저의 잔액 갱신 (계획서 0157)

- `GET /callback/s-btis/refresh?token=<세션 토큰>` → JSON `{"status":"success"|"failure","balance"}`. 스포츠북 화면의 `whl.js`가 30초쯤마다 부른다.
- **회원의 브라우저가 부르므로 이 오퍼레이션만 호출 IP를 보지 않고**(세션 토큰이 인증) **원문 로그에 남기지 않는다.**
- 판정은 잔액 조회 그대로 — 게이트를 보지 않고 끝난 세션은 `failure`(화면이 회원을 로그아웃시킨다).
- CORS는 `XS_BTI_REFRESH_ORIGINS`의 출처에만. 호출 횟수 제한 · 잔액 캐시는 없다.

### ⑤ 본문의 XML · 베팅 상세 · 결과의 정정 (계획서 0158 — 사용자 결정 2026-12-23)

- **돈의 금액은 여전히 주소의 파라미터다.** 본문의 XML은 상세를 적고 정정을 가르는 데만 쓴다. 읽지 못한 본문 · DTD가 든 본문은 "상세 없음"으로 예전처럼 판정한다.
- **이미 결과가 난 베팅의 상태나 준 금액이 바뀐 변경으로 더 주는 CreditCustomer는 지급이 아니라 재정산의 돌려주기다**(`RESETTLE` `REFUND` · `creditr-<req_id>` · 심리스는 에이전트 `resettlement` `refund`). 첫 정산과 정정이 한 요청에 섞여 오고 합이 금액과 맞으면 거래 둘. Combo Bonus는 지급.
- **상세 저장**: 베팅 확정의 베팅 · 줄(종목 · 경기 · 배당 · 선택) → `sports_bet` · `sports_bet_selection`, 정산의 변경(앞 · 뒤 상태 · 금액) → `sports_settlement_change`, 구매의 최신 상태 → `sports_purchase`. 돈이 움직인 뒤 따로 적고, 적지 못해도 콜백의 답은 그대로다. 구매 ID가 주소에 없으면 본문의 것으로 예약에 잇는다.

## 스포츠의 당첨 한도 (계획서 0159 — 사용자 결정 2026-12-23)

- CreditCustomer의 지급에 **당첨 한도를 건다.** 출처는 카지노와 같다 — 그 예약을 연 세션의 최대 당첨 금액 + 한도 표 가운데 더 작은 쪽.
- **누적은 예약 단위다**(카지노의 "라운드 누적"에 해당). 돈 · 원장 · 에이전트 credit의 금액은 지급액.
- 정정의 돌려주기 · 거두기 · 마감의 환불에는 걸지 않는다.

## 고아 예약 — 알림 · 조회 · 관리자의 처리 (계획서 0160 — 사용자 결정 2026-12-23)

마감도 취소도 오지 않아 열린 채 남은 예약이다(예약액이 회원에게 돌아가지 않는다).

- **BTi에는 예약의 상태를 묻는 API가 없다** — "게임사에 확인"은 운영자가 BTi에 직접 묻는 수동 단계다. 시스템은 찾고 · 알리고 · 보여 주고, **처리는 관리자가 확인한 뒤 한다**(자동으로 돌려주지 않는다).
- **알림**: 워커의 알림 훑기가 마지막 사건이 기준(기본 60분)보다 앞인 열린 예약을 `SPORTS_RESERVE_ORPHAN` 알림으로 적는다(예약마다 한 번 · V0073).
- **조회**: `GET /admin/sports-reservations`(커서 · 권한 `TXN_READ` · 조건 `agentId` · `memberId` · `providerCode` · `providerReserveId` · `status` · `open` · `idleSince`). 세션 토큰은 싣지 않는다.
- **처리**: `POST /admin/sports-reservations/{reservationId}/resolve`(권한 `TXN_ERROR_RESOLVE` · 본문 `action` `CANCEL`|`COMMIT` · 사유 필수 · 감사 대상 `sports_reservation`) — 콜백의 취소 · 마감과 **같은 판정**을 탄다(실제로 돈이 움직이고 심리스는 에이전트 콜백이 나간다). 422: `SPORTS_RESERVATION_NOT_OPEN` · `_HAS_BETS`(확정이 있으면 취소 불가) · `_NO_BETS`(확정이 없으면 마감 불가) · `_RESOLVE_FAILED`.
- **화면**: `/transaction/sports-reservation`(메뉴 "스포츠 예약" · 목까지 · 운영자만) — 목록 + 처리 대화상자. 알림의 링크는 열린 예약의 목록으로 간다.

## 베팅 상세의 에이전트 조회 (계획서 0161)

- 에이전트 API `GET /api/v1/transactions/detail?providerCode=&currency=&roundId=|transactionId=`(레거시의 주소 · `getTransactionDetail`) — 한 예약(= 스포츠의 라운드)의 베팅 · 줄(종목 · 경기 · 배당 · 선택 · 점수) · 정산의 변경을 준다. 읽기만 · 게임사를 부르지 않는다 · 자기 회원만 · 두 모드 공통.
- `roundId`는 콜백 · 거래 이력의 것(게임사의 예약 ID)이고 `transactionId`는 콜백 · 거래 이력의 거래 ID다 — 적어도 하나 · 둘 다면 `roundId`. 어느 거래 ID로 물어도 그 예약 전체가 나온다.
- 판정 순서: 모양 10013 → 통화 10005 → 게임사 10009 → 상세 없음 10005(모르는 예약 · 성립하지 않은 예약 · 본문의 상세 없이 온 정산의 거래 ID).
- **돈의 금액은 JSON number · 에이전트 표현이다**(이름 붙은 예외). 배당 · 기준점 · 상태의 글자는 게임사가 준 그대로.
- 베팅 200개 · 변경 500줄까지(넘치면 표시). **응답의 필드 이름은 레거시 매뉴얼 원문 없이 정했다**(원문과 맞춰 볼 것). 레거시의 raw data 조회는 없다.

## 예약 한 건의 관리자 조회 (계획서 0162 — 묻지 않고 가장 좁게 정했다 2026-12-23)

- 관리자 API `GET /admin/sports-reservations/{reservationId}`(`getSportsReservation` · 권한 `TXN_READ` · 운영자만) — 예약 한 줄 + 확정된 베팅(줄 포함) + 정산의 변경. 읽는 것 · 상한(베팅 200개 · 변경 500줄)은 에이전트 조회(0161)와 같다.
- **금액은 실제 금액의 십진 문자열이다**(에이전트 API는 JSON number · 에이전트 표현). 정산의 방향은 `direction`(`CREDIT`|`DEBIT`). 성립하지 않은 예약(`VOID`)도 준다(빈 목록) · 없는 예약만 404 + 10005.
- **화면**: `/transaction/sports-reservation/{reservationId}`(목록의 예약 번호가 링크 · 메뉴 없음 · 목까지) — 값은 서버 값 그대로이고 처리는 목록의 버튼 그대로다.

## 없는 것 · 확인하지 못한 것

- **실제 BTi 호출은 확인하지 못했다**(시험 환경에 붙여 보지 않았다). 게임사 줄은 중지 상태로 들어가 있다 — 통화 · 월렛 할당 · 상태 변경은 운영자가 한다.
- 고아 예약의 자동 환불 · 처리의 되돌리기 · 스포츠 예약의 에이전트 세션 화면은 없다.
- Gamification(Appendix)의 연동 · 캠페인 연결은 없다.
