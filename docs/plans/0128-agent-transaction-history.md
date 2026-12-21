# 0128 — 에이전트 API의 거래 이력 조회

상태: done (2026-12-21) · 담당: 백엔드 @minjongi · 로드맵 R5 · 앞선 계획서: 0029(관리자 API의 게임 거래 조회 — 같은 표) · 0025(레거시 형식의 number 금액) · 참조 `docs/reference/api-analysis.md`("이력 조회 `/api/v1/transactions`")

## 무엇을 · 왜
에이전트는 자기 회원의 게임 거래를 API로 가져가 자기 장부와 맞춘다(레거시 `GET /api/v1/transactions`). V2의 에이전트 API에는 이 조회가 없었다 — 거래는 관리자 사이트에서만 볼 수 있었다. 에이전트 API에 남은 가장 큰 조회다.

## 사용자 결정 (2026-12-21)
1. 다음 작업으로 **에이전트 API 거래 이력 조회**를 한다.
2. 형식은 **레거시 그대로** — page · perPage · startDate · endDate · 최대 1시간 · 분석 문서의 필드 이름 · 금액은 JSON number. 원문에만 있는 세부는 구현하며 정하고 여기에 적는다.

## 내가 정한 것 (묻지 않았다 — 레포에 레거시 매뉴얼 원문이 없다)
분석 문서의 요약에는 파라미터와 필드의 이름만 있다. 아래는 그 이름에 뜻을 붙인 것이라 **실제 레거시 응답과 다를 수 있다** — 레거시 에이전트를 옮기기 전에 원문과 맞춰 본다.
- **한 줄 = 게임 거래 한 건**(라운드가 아니다)이고 **성립한(`SETTLED`) 거래만** 싣는다. 그 에이전트 자신의 회원만이다(하부 에이전트의 거래는 없다).
- **조회 기준은 거래 시각(`settled_at`)이다.** 레거시는 데이터 입력 시각(`dataInsDate`) 기준이었다 — V2의 파티션 키와 인덱스가 거래 시각이라 바꿨고, 받은 시각은 `dataInsDate`로 싣기만 한다.
- **시각 형식**: 오프셋이 있는 ISO 8601, 또는 오프셋 없는 `yyyy-MM-dd HH:mm:ss`(에이전트 타임존의 시각 — 공통 규칙 "날짜 파라미터는 에이전트 타임존"). 시작 포함 · 끝 제외. 응답은 UTC.
- **응답의 틀**: `{"status":200,"data":{"page","perPage","totalCount","transactions":[…]}}` — `totalCount`와 `transactions`라는 이름은 내가 붙였다.
- **`transferType`의 값**: `BET` · `WIN` · `CANCEL` · `BONUS` · `RESETTLE_REFUND` · `RESETTLE_RECOVERY`.
- **금액을 싣는 자리**: `betAmount` = 회원이 낸 쪽(스테이크 · 취소가 되돌린 스테이크 · 재정산이 거둔 금액) · `winAmount` = 회원이 받은 쪽(**지급액** — 한도가 걸렸으면 한도까지 · 보너스 · 재정산이 돌려준 금액). 취소 줄의 스테이크가 `betAmount`에 양수로 실리므로 합을 낼 때는 `transferType`을 봐야 한다.
- **`status`**: `progress` = 그 거래의 라운드가 아직 열려 있다 · `completed` = 그 밖(라운드가 없는 보너스 포함).
- **`order`**: `asc`(기본) · `desc` — 순서는 적힌 순서(`seq`)다. `perPage` 기본 100.
- `txId` · `roundId`는 게임사의 ID다(심리스 콜백의 `transactionId` · `roundId`와 같은 값).
- 싣지 않은 레거시 필드: `gameData` · `addedTransaction` · 베팅 시작 · 종료 시각(`startDate` · `endDate`).

## 계약 변경 (`openapi/agent-api.json`)
- `listTransactions` `GET /api/v1/transactions` — 쿼리 `startDate` · `endDate` · `currency`(이상 필수) · `status?` · `providerCode?` · `userId?` · `order?` · `page?` · `perPage?`(1~5000).
- 응답 `TransactionHistoryResponse` → `TransactionHistory` → `TransactionHistoryEntry`(`txId` · `roundId?` · `transferType` · `betAmount` · `winAmount` · `beforeAmount?` · `afterAmount?` · `status` · `agentId` · `userId` · `currency` · `providerCode` · `providerName?` · `gameId` · `gameTitle?` · `gameCategory?` · `gameType?` · `maxWinningAmountExceeded` · `settledDate` · `dataInsDate`).
- **금액 넷은 JSON number · 에이전트 표현이다**("십진 문자열" 규칙의 이름 붙은 예외가 포인트의 것에 더해 넷 늘었다 — 계약 테스트의 `LEGACY_NUMBERS`).
- 오류: 400 + 10013(모양) · 400 + 10012(기간이 뒤집혔거나 1시간 초과) · 422 + 10005(모르는 통화) · 401 + 10002.

## 백엔드 — xgs-api-v2 (PR #134)
- [x] `domain/callback`: `AgentTxnHistoryService`(기간 · 쪽 · 통화 · 줄 옮기기 · 에이전트 표현) · `AgentTxnHistoryRepository` · `AgentTxnHistorySearch` · `Entry` · `Page`
- [x] `app-agent-api`: `TransactionController.list` · `TransactionHistoryResponse`
- [x] 마이그레이션 · 새 인덱스 없음 — 목록과 건수는 `game_transaction_agent_ix (agent_id, settled_at)` · 닫힌 라운드의 게임사 라운드 ID는 그 쪽의 라운드 ID들로 `game_round`의 PK
- [x] 테스트: `AgentTxnHistoryServiceTest` 7 · `AgentTxnHistoryIT` 6 · `TransactionApiTest` 6 · 계약 테스트
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #161)
- [x] `pnpm api:sync` — 에이전트 API 스냅샷의 사본(`xgs-api-v2@4129488`). API 문서 화면이 그대로 그린다(코드 변경 없음)

## 하지 않는 것 · 알려진 한계
- **이 표를 건수 세기 + OFFSET으로 읽는 유일한 조회다**(다른 목록은 커서). 한 에이전트 · 한 시간으로 묶여 있어서 둔 것이고, 기간 상한을 늘리려면 다시 잰다. 설계 규모(하루 2,000만 거래)의 한 시간은 재지 않았다.
- 쪽을 넘기는 사이 새 거래가 적히면 내림차순은 줄이 밀린다 — 끝난 기간을 오름차순으로 읽으라고 스웨거에 적었다.
- 거래 상세(`/transactions/detail` · raw data · tie 목록) · 미완료 라운드(`getIncompleteRounds`) · 베팅라인(`/game/limits`) · 게임 목록은 없다.
- 실패한 거래 · 하부 에이전트의 거래 · 포인트 이동 내역은 나오지 않는다.
- 레거시 에이전트의 이관 안내에 적을 것: 조회 기준이 거래 시각으로 바뀌었다 · 위 "내가 정한 것"의 필드 뜻.

## 세션 로그
- 2026-12-21 `gradle build -PintegrationTests=true` 통과(로컬 Docker). 처음 돌렸을 때 `100`이 `1E+2`로 남는 것을 단위 테스트가 잡아 고쳤다(뒤쪽 0을 뗀 뒤 음수 자릿수를 0으로).
- 2026-12-21 실제 앱(에이전트 API jar · 로컬 PG — 부하 측정 때의 거래 · 에이전트 6에 시험용 키를 넣었다가 지웠다): 한 시간의 `totalCount` 95,301 = DB의 건수 · 2줄 쪽의 값(게임사 거래 ID · 닫힌 라운드의 게임사 라운드 ID · 잔액 앞뒤 · 이름) · 5,000줄 한 쪽 0.29초 · 서울 시각 `2026-12-18 18:00:00`~`19:00:00`이 같은 구간 · 1시간 + 1초 400 + 10012 · 모르는 통화 422 + 10005 · 기간 없음 400 + 10013 · 키 없음 401 + 10002. 보지 않은 것: `progress`인 줄(그 에이전트의 열린 라운드가 없었다 — 통합 테스트가 본다) · 비율이 1이 아닌 통화 · 브라우저의 API 문서 화면.
- 2026-12-21 프론트 `format:check` · `typecheck` · `lint` · `test`(416 파일 · 3,100건).
