# 0161 — 스포츠 베팅 상세의 에이전트 API

상태: done · 담당: 계약 · 서버 · 프론트 Claude · 이슈: — · 마스터플랜: §대외 API · ERD: §07(스포츠)

## 목적 (두 문장)

스포츠북이 콜백의 본문에 실어 보낸 베팅의 내용(계획서 0158이 저장한 것)을 에이전트가 API로 읽게 한다.
사용자 결정(2026-12-23): "스포츠는 게임사에서 보내주는 게임의 상세 내역을 저장하고 에이전트에게 제공해야 합니다" — 저장은 0158, 제공이 이 계획서다.

## 결정

사용자 결정은 "에이전트에게 제공한다"까지다. 아래는 **사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23).

1. **주소는 레거시의 것** — `GET /api/v1/transactions/detail`(`docs/reference/api-analysis.md` §거래 상세: `currency` · `providerCode` 필수 · `transactionId` 또는 `roundId` 가운데 하나). 레거시의 `…/detail/rawdata`는 만들지 않는다.
2. **단위는 한 예약(= 스포츠의 라운드)** — 에이전트가 콜백 · 거래 이력에서 받는 `roundId`가 스포츠에서는 게임사의 예약 ID다. 어느 거래 ID로 물어도 그 거래가 속한 예약 전체의 상세가 나온다.
3. **게임 거래를 뒤지지 않는다** — 스포츠의 거래 ID는 우리가 붙인 것이다(`reserve-` · `cancel-` · `commit-` + 예약 ID · `credit-` · `creditr-` · `debitc-` + 정산의 req_id). 머리말로 예약이나 정산의 변경 줄에 바로 닿는다(일 파티션 60개를 탐침하지 않는다).
4. **둘 다 있으면 `roundId`로 찾는다** · 둘 다 없으면 10013.
5. **판정 순서**: 모양 10013 → 통화 10005 → 게임사 10009 → 상세 없음 10005. 문을 보지 않는다(읽기). "상세 없음"에 새 코드를 만들지 않았다(오류 코드 체계는 레거시 14종 + 셋).
6. **상세 없음인 것**: 모르는 예약 · 다른 에이전트 · 다른 통화의 것 · 성립하지 않은 예약(`VOID`) · 스포츠북이 아닌 게임사의 거래 · 본문의 상세 없이 온 정산의 거래 ID(변경 줄이 없다) · 머리말이 없는 거래 ID.
7. **자기 회원만** — 하부 에이전트의 회원의 것은 찾지 않는다(거래 이력 · 미종결 라운드와 같다). 두 모드 공통.
8. **돈의 금액은 JSON number · 에이전트 표현**(÷ `agent_wire_scale` · 8자리에서 버림) — 포인트 · 거래 이력 · 베팅라인 · 미종결 라운드에 이은 이름 붙은 예외. 배당 · 기준점은 게임사가 준 수 그대로. 상태의 글자(Opened · Won · Half Won …)도 게임사의 것 그대로(우리 말로 바꾸지 않는다).
9. **상한**: 베팅 200개 · 정산의 변경 500줄 — 넘치면 `betsTruncated` · `settlementsTruncated`.
10. **응답의 필드 이름은 레거시 매뉴얼 원문 없이 정했다** — 레거시의 상세는 "URL · Img URL · JSON · HTML · TEXT 가운데 하나"였다는 것만 안다. 여기는 `detailType: "JSON"` 하나다. **레거시 에이전트를 옮기기 전에 원문과 맞춰 볼 것.**
11. 기준점의 이름은 `lineValue`다 — 게임사의 이름은 Points지만 계약 테스트가 "point"를 금액 이름으로 본다(금액이 아니다).

## 계약 변경 — xgs-api-v2

- [x] `getTransactionDetail` `GET /api/v1/transactions/detail?providerCode=&currency=&roundId=|transactionId=`
- [x] 응답 `{"status":200,"data":{"detailType":"JSON","detail":{…}}}`
  - `detail`: `roundId` · `userId` · `currency` · `providerCode` · `status`(`OPEN`|`DEBITED`|`COMMITTED`|`CANCELLED`) · `reserveAmount` · `betAmount`(확정된 베팅의 합) · `refundAmount`(마감 때 돌려준 금액) · `createdDate?` · `closedDate?` · `bets[]` · `betsTruncated` · `settlements[]` · `settlementsTruncated`
  - `bets[]`: `betId` · `purchaseId?` · `betTypeId?` · `betTypeName?` · `stake` · `odds?` · `expectedReturn?` · `status` · `freeBet` · `live` · `comboLines?` · `combinations?` · `actionType?` · `placedDate?` · `settledDate?` · `selections[]`
  - `selections[]`: `lineId?` · `sportName?` · `leagueName?` · `eventName?` · `homeTeam?` · `awayTeam?` · `eventDate?` · `marketName?` · `lineTypeName?` · `lineValue?` · `odds?` · `pick?` · `live` · `liveScore?` · `score?` · `status`
  - `settlements[]`: `changeId` · `betId?` · `lineId?` · `type`(`credit`|`debit`) · `oldStatus?` · `newStatus?` · `amount?` · `correction`(이미 결과가 난 베팅의 정정 — 돈은 재정산으로 움직였다) · `actionType?` · `changedDate?`
- [x] 스냅샷 `openapi/agent-api.json`(더하기만 — 파괴적 변경 없음) · 계약 테스트의 `LEGACY_NUMBERS`에 다섯

## 서버 — xgs-api-v2 (PR #168)

- [x] V0074 `sports_bet_purchase_ix (purchase_pk)` — 근거 쿼리: 한 예약의 구매들에 확정된 베팅 읽기(`sports_bet`에는 구매로 가는 인덱스가 없었다)
- [x] `domain/sports`의 `AgentSportsDetailService`(판정 · 에이전트 표현) · `AgentSportsDetailRepository`(읽기 넷 — 한 스냅샷) · `AgentSportsDetail`
- [x] `TransactionController.detail` · `TransactionDetailResponse`
- [x] 테스트: `SportsReserveIT.theAgentReadsTheBetsTheLinesAndTheSettlementsOfAReservation`(앱 계정 — 확정 전 · 마감 · 지급 · 정정 · 거래 ID 넷 · 판정 · 다른 에이전트) · `TransactionApiTest` 넷
- [x] `gradle build` exit=0 · `SportsReserveIT` 13/0/0 · `TransactionApiTest` 14/0/0 · `MigrationIT` 통과

## 프론트 — admin-frontend-v2 (PR #184)

- [x] `pnpm api:sync` — 에이전트 API 스냅샷의 사본. API 문서 화면(`/api-docs`)에 새 오퍼레이션이 나온다. 화면 코드 변경 없음
- [x] `format:check` · `typecheck` · `lint` · `vitest`(3215) · `build`

## 통합 검증 (상위 폴더)

- [x] 계약 ↔ 서버: 스냅샷 검사 통과
- [x] 실제 앱(백엔드 모드)에서 호출해 보지 않았다 — 로컬 스택을 띄우지 않았다 **→ 2026-12-26 개발환경의 에이전트 API로 확인: `roundId` · 거래 ID 다섯 종류 · 베팅과 줄과 정산의 변경 · 거절(10013 · 10005 · 10009 · 10002) · 다른 에이전트의 것은 10005**
- [x] 전체 통합 테스트 묶음은 돌리지 않았다(이 PC의 메모리) **→ 2026-12-25 전체 1,254개 통과**
- [ ] 레거시 매뉴얼 원문과 응답 형식 맞춰 보기

## 없는 것

- 레거시의 `…/detail/rawdata` · URL · 이미지 · HTML 형식의 상세
- 스포츠북이 아닌 게임사의 거래 상세(저장하는 것이 없다)
- 관리자 사이트의 베팅 상세 화면 · 관리자 API
- 본문의 상세 없이 온 정산을 거래 ID로 찾는 길(`roundId`로는 찾는다)

## 세션 로그

- 2026-12-23 xgs-api-v2 — #168 머지. 조회 · 인덱스 · 테스트 · 스냅샷
- 2026-12-23 admin-frontend-v2 — #184 머지. 스냅샷 사본
- 2026-12-23 workspace — 이 계획서 · `docs/providers/bti.md` · `CLAUDE.md` · 로드맵
