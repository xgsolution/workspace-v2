# 0032 — 거래 오류의 환불

상태: done(2026-12-14 · xgs-api-v2 #69 · #70 · admin-frontend-v2 #110 · 환불의 뜻은 0031이 적어 둔 그대로다 — "에이전트에게 취소 credit을 보내 에이전트 쪽 차감을 되돌린다") · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0023(답 없는 차감 · credit 본문) · 0019(콜백 재시도) · 0031(거래 오류의 조회와 정리 표시)

## 목적 (두 문장)
에이전트가 답하지 않은 심리스 차감은 우리 쪽에서는 미성립이지만 에이전트 쪽에서는 회원의 돈이 빠졌을 수 있다. 운영자가 그런 거래를 골라 **에이전트에게 취소 credit을 보내** 돌려주게 하고, 거래에 "환불"(`fail_state = REFUND`)로 표시한다.

## 범위
- **하는 것**: 관리자 API 쓰기 하나(`refundGameTransactionError`) · 거래 오류 화면의 "환불" 버튼과 대화상자(결과를 그 자리에 적는다) · 콜백 내역으로 가는 길.
- **하지 않는 것**: 우리 원장의 줄(아래 결정 2) · 환불 되돌리기 · 정리된(`CLEAR`) 거래의 환불 · 당첨을 함께 실은 차감의 환불(결정 5) · 일부 환불 · 여러 건을 한 번에 · 환불한 사람 / 시각의 화면 표시(감사 로그에만).

## 결정
1. **환불은 에이전트에게 보내는 취소 credit 한 건이다** — 게임사가 베팅을 취소했을 때 에이전트에게 가는 것과 같은 콜백이다(0023 · 레거시 매뉴얼의 credit 형식 그대로): `isCancel = "1"` · `amount` = 원 차감의 스테이크(에이전트 표현) · `refId` = 원 차감의 `transactionId`(게임사 거래 ID) · `roundId` = 게임사 라운드 ID · `userId` · `providerCode` · `gameId` · `currency`는 원 거래의 것.
2. **우리 원장은 움직이지 않는다.** 그 차감은 우리 쪽에서 성립하지 않아 원장 줄이 없다 — 돌려줄 것이 우리 장부에는 없다. 게임 거래 행도 더하지 않는다(게임사가 일으킨 사건이 아니다) — 흔적은 원 거래의 `fail_state = REFUND` · 콜백 로그(`agent_callback.txn_id` = 원 거래) · 감사 로그다.
3. **콜백의 `transactionId`는 `xs-refund-{txnId}`다**(우리 거래 ID) — 게임사가 준 취소 ID가 없어서 우리가 짓는다. 에이전트에게 나가는 값이라 **한 번 정하면 바꾸지 않는다.** 재시도 · 수동 재전송은 저장된 본문을 다시 보내므로 같은 ID가 간다(에이전트가 중복을 걸러 낼 수 있다). `isFinished`는 `"0"`이다 — 우리는 그 라운드가 끝났는지 모른다.
4. **표시가 먼저, 전송이 다음이다**(지급 · 취소의 "원장이 먼저"와 같은 순서) — 조건부 UPDATE 한 번으로 `ERROR → REFUND`를 잡은 뒤(동시에 와도 하나만 · 같은 거래에 환불이 두 번 나가지 않는다) 트랜잭션 밖에서 콜백을 **재시도를 청해** 보낸다. 답을 받지 못하면 워커가 0019의 일정으로 다시 보내고, 끝내 실패하면 콜백 내역에서 수동 재전송한다. **전송이 실패해도 요청은 200이다** — 결과는 응답의 `outcome`이다(재전송과 같다).
   - 에이전트가 거절 코드로 답하면(`REJECTED` — 예: 그런 거래를 모른다 = 애초에 차감하지 않았다) 재시도하지 않는다. 거래는 `REFUND`로 남고 콜백은 `FAILED`다 — 운영자가 결과를 보고 판단한다(돌려줄 것이 없었다는 뜻일 수 있다).
   - 콜백 URL이 없어 **아무것도 보내지 못했으면**(`NOT_CONFIGURED` — 콜백 로그도 없다) 표시를 `ERROR`로 되돌리고 422 `CALLBACK_URL_NOT_SET`이다.
5. **환불할 수 있는 것**: 확인을 기다리는 오류(`FAILED` + `ERROR`)인 `BET`이고 · 당첨을 함께 싣지 않았고(`win_amount`가 없거나 0 — 에이전트가 스테이크를 빼고 당첨을 더했을 수 있어 스테이크만 돌려주면 틀린다. 게임사의 취소도 이런 베팅은 받지 않는다) · 게임사 거래 ID와 게임사 라운드 ID를 알고 · 스테이크가 에이전트 표현에 담기는 것. 아니면 422 — 오류가 아니거나 이미 처리됐으면 `TXN_ERROR_NOT_OPEN`, 그 밖은 `TXN_ERROR_NOT_REFUNDABLE`. 없는 거래는 404 + 10005.
6. **계약** — `refundGameTransactionError` `POST /admin/game-transaction-errors/{txnId}/refund` · 본문 `{reason}`(필수 · 500자) · `X-Idempotency-Key` · 권한 **`TXN_ERROR_RESOLVE`**(0031 결정 5 — 새 권한 없음). 응답 `GameTransactionErrorRefundResult`: `txnId` · `failState`(`REFUND`) · `outcome` · `httpStatus` · `agentStatus` · `durationMs` · `signed` · `sentAt` · **`retrying`**(답을 받지 못해 재시도 큐에 들었는가 — 도메인이 판정한다). 에이전트의 응답 본문 · 잔액은 싣지 않는다.
7. **감사** — 대상 `GAME_TRANSACTION` + 거래 ID · 사유 · 앞 `failState: ERROR` → 뒤 `failState: REFUND` + 에이전트 ID · 전송 결과(`outcome`). 응답 뒤에 인터셉터가 쓴다(우리 원장이 움직이지 않는다).
8. **프론트** — 거래 오류 표의 미처리 줄에 "환불" 버튼(정리 옆 · `TXN_ERROR_RESOLVE`) → 대화상자: 무엇이 나가는지(에이전트에게 실제로 취소 credit이 간다 · 금액은 서버가 원 거래에서 읽는다 — 화면이 금액을 보내지 않는다) · 사유 · 결과(재전송 대화상자와 같은 틀 — 성공 토스트 없이 그 자리에 `outcome` · 재시도 중인지). 결과에서 **그 거래의 콜백 내역**(`/transaction/callback?txnId=…` + 거래 시각이 든 기간)으로 간다(`TXN_READ`가 열어 준다). 상태 문구는 "환불 보냄"이다 — 돈이 돌아갔는지는 콜백의 결과가 말한다.
9. 마이그레이션 · 새 인덱스 · 새 권한이 없다(`fail_state`의 `REFUND` 값 · 앱 계정의 UPDATE 권한 · 콜백 로그의 `txn_id` 조건은 이미 있다). 시그니처 PR 먼저.

## 알고 있는 한계
- **에이전트가 실제로 차감했는지 우리는 모른다.** 차감하지 않은 거래를 환불하면 에이전트가 거절해야 맞지만, 에이전트의 구현이 `refId`를 보지 않고 금액을 더하면 회원에게 돈이 더 간다 — 그래서 사유가 필수이고 대화상자가 "에이전트와 확인한 뒤"를 적는다.
- 표시(`REFUND`)는 "보냈다"이지 "돌아갔다"가 아니다 — 끝내 실패한 환불 콜백은 콜백 내역에서 찾아 다시 보낸다(거래 오류 목록의 상태만으로는 구분되지 않는다).
- 콜백을 보내기 직전에 앱이 죽으면 `REFUND`인데 콜백이 없는 거래가 남는다(되돌리는 쓰기가 없다 — DB에서 고친다 · ERROR 로그도 남지 않는다).
- 에이전트 쪽 라운드가 그 차감으로 열렸다면 환불 뒤에도 열린 채일 수 있다(`isFinished = "0"`).

## 계약 변경
`openapi/admin-api.json`에 오퍼레이션 하나(`refundGameTransactionError`)와 스키마 둘(`RefundGameTransactionErrorRequest` · `GameTransactionErrorRefundResult`)이 더해진다. 기존 오퍼레이션은 바뀌지 않는다. `agent-api.json`은 바뀌지 않는다(에이전트가 받는 credit의 형식은 그대로다 — `transactionId`의 값 규칙만 더해진다).

## 서버 — xgs-api-v2
- [x] 시그니처 PR — 컨트롤러(본문 501) · DTO · 스냅샷
- [x] `domain/callback`: 환불(판정 · 조건부 UPDATE · credit 본문 · 재시도를 청한 전송 · `NOT_CONFIGURED` 되돌리기)
- [x] 테스트: 본문(매뉴얼 형식 · `xs-refund-{txnId}`) · 성공 · 답 없음(재시도 큐) · 거절 · 콜백 URL 없음 · 다시 누름 · 환불할 수 없는 거래 · 없는 거래 · 권한
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 실 DB에서 답 없는 차감을 만든 뒤 관리자 API로 환불 → 가짜 에이전트가 받은 본문 · 콜백 로그 · 감사 로그 · 원장 점검

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/game-txn-errors`: 환불 API · 훅 · 대화상자 · 규칙 문구 · 사전 5개 언어 · 테스트
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 백엔드 모드에서 환불 → 결과 → 콜백 내역

## 통합 검증 (상위 폴더)
- [x] 화면에서 환불한 거래가 DB에서 `REFUND`이고 에이전트가 취소 credit을 받았는지
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 환불의 뜻은 0031이 미뤄 두며 적은 대로다(취소 credit · 같은 권한). 사용자에게 따로 묻지 않고 기존 선례를 따랐다: 본문은 0023의 취소 credit, 순서는 "표시가 먼저"(0023의 원장이 먼저), 실패의 처리는 0019의 재시도 · 수동 재전송, 응답은 재전송의 결과 틀. 이 계획서가 새로 정한 것: 원장 · 거래 행을 더하지 않는다 · `transactionId = xs-refund-{txnId}` · `isFinished = "0"` · 당첨을 실은 차감은 환불하지 않는다 · 정리된 거래는 환불하지 않는다.
- 2026-12-14 xgs-api-v2 — 시그니처 #69 · 구현 #70. 환불은 따로 둔 서비스 `GameTxnErrorRefundService`다(트랜잭션을 열지 않는다 — 에이전트 콜백을 보낸다). 계획에 더한 것: 보내다 예외가 나도(서명 키를 풀지 못함 등) `ERROR`로 되돌린다 · 감사 로그의 뒤 상태에 `retrying`도 싣는다 · 응답의 `outcome`에는 `NOT_CONFIGURED`가 없다(그 경우는 422).
  - 확인한 것: 전체 빌드 + 통합 테스트(`GameTxnErrorRefundServiceTest` 8 · `GameTxnErrorIT` 7 · `GameTransactionErrorApiTest` 7). 실 DB(콜백 앱 → 관리자 API jar + 가짜 에이전트): 환불 200 `SUCCESS` — 가짜 에이전트가 받은 본문 `{"userId":"krplayer01","providerCode":"DEV_SLOT","gameId":"dev-slot-fruits","currency":"KRW","roundId":"r-s1","transactionId":"xs-refund-52","amount":"1000","isCancel":"1","isFinished":"0","refId":"silent-1"}` · 콜백 로그 `CREDIT` `SUCCESS`(`txn_id` = 원 거래) · 같은 키 재생 · 새 키 422 `TXN_ERROR_NOT_OPEN` · 당첨을 실은 차감 422 `TXN_ERROR_NOT_REFUNDABLE` · 성립한 거래 422 · 없는 거래 404 · `viewer` 403 · 사유 없음 400. 에이전트를 내린 채 환불 → 200 `CONNECT_FAILED` · `retrying: true` · 콜백 로그 `RETRYING`(다음 시각 있음). 콜백 URL을 지운 채 환불 → 422 `CALLBACK_URL_NOT_SET` · 거래는 `ERROR` 그대로. 원장 줄 · 게임 거래 행 수 그대로 · 감사 로그(앞 `ERROR` → 뒤 `REFUND` + `outcome`) · 원장 점검 `CLEAN` · 앱 로그 ERROR 0 · API 키가 로그에 없음.
  - 확인하지 못한 것: 워커가 큐에 든 환불 콜백을 실제로 다시 보내는 것(워커를 띄우지 않았다 — 큐에 든 것까지) · 에이전트의 거절(`REJECTED`)을 실 DB에서(단위 테스트로만) · 동시에 온 두 환불(조건부 UPDATE에 맡겼다) · 서명 키가 있는 에이전트의 환불(서명은 전송기의 일이라 따로 보지 않았다).
- 2026-12-14 admin-frontend-v2 — #110. 미처리 줄의 "환불" 버튼 + 대화상자(사유만 보냄 · 결과를 대화상자에 · 콜백 내역 링크) · 규칙 문구 둘 · `REFUND` 상태 이름 "환불 보냄". 검사 체인 통과(304 파일 / 2252 테스트).
  - 확인한 것(백엔드 모드 브라우저): 환불 → "에이전트가 환불을 받았습니다. 성공" + HTTP 200 · 응답 코드 200 → 줄이 "환불 보냄"이 되고 버튼이 사라짐 → 콜백 내역 링크가 그 거래의 지급(성공) · 차감(실패) 두 줄을 엶. 사유 없이는 보내지 않음. 당첨을 실은 차감 → 규칙 문구 토스트 + 대화상자 유지. DB `REFUND` · 감사 로그(한글 사유) · 가짜 에이전트가 `xs-refund-54`를 받음.
  - 확인하지 못한 것: 재시도 중 · 콜백 URL 없음의 화면 문구를 브라우저에서(테스트로만) · 권한 없는 계정의 화면(테스트로만) · 실제 마우스 클릭(스크립트로 눌렀다).
- 2026-12-14 워크스페이스 — 마감. 로컬 시험 데이터는 지웠다(시드 상태).
  - 남은 것: 환불 · 정리 되돌리기 · 누가 처리했는지의 표시 · 정리된 거래의 환불 · 표시와 전송 사이에 앱이 죽어 생긴 "콜백 없는 `REFUND`"를 찾는 길 · `PENDING` 거래 · 닫히지 않은 라운드의 정리 잡.
