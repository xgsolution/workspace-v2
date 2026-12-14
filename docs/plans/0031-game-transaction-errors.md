# 0031 — 거래 오류의 조회와 정리 표시

상태: done(2026-12-14 · 범위는 사용자가 정했다 — "조회 + 정리 표시") · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0023(답 없는 차감은 기록만 남긴다) · 0029(게임 거래 목록 — 같은 틀)

## 목적 (두 문장)
에이전트가 답하지 않은 심리스 차감(`game_transaction` — `FAILED` + `fail_state = ERROR`)을 운영자가 한 화면에서 찾아보고, 에이전트와 확인을 마친 것을 "정리됨"으로 표시할 수 있게 한다.
"아직 확인하지 않은 오류 거래가 무엇인가"를 바로 답할 수 있어야 한다.

## 범위
- 관리자 API 둘(오류 거래 목록 · 정리 표시) · 권한 코드 하나 · 부분 인덱스 하나(V0033) · 관리자 화면 `/transaction/error`의 백엔드 모드(목록 + 정리 대화상자). 상세는 게임 거래 상세(0029)를 그대로 쓴다.
- **하지 않는 것**: **환불**(에이전트에게 취소 credit을 보내 에이전트 쪽 차감을 되돌리는 것 — 사용자가 다음 계획서로 미뤘다. `fail_state = REFUND`는 값만 있고 적는 길이 없다) · 정리 취소(되돌리기) · 누가 언제 정리했는지의 화면 표시(감사 로그에만 남는다) · 레거시 화면의 "보유 포인트 · 게임사 잔액 조회"(V2는 게임사 지갑이 우리 원장의 값이고, 오류 거래는 원장을 움직이지 않았다) · 끝내 실패한 지급 · 취소 콜백(콜백 내역의 재전송 — 0019 · 0020) · 내보내기 · 합계.

## 결정
1. **"거래 오류"는 `fail_state`가 `NONE`이 아닌 게임 거래다** — 지금 생기는 것은 에이전트가 답하지 않은 심리스 차감뿐이다(0023 결정 4 — 게임사에는 거절로 답했고 우리 원장은 움직이지 않았으며 보정 콜백도 보내지 않았다. 에이전트 쪽에서는 차감됐을 수 있다). 에이전트가 코드로 거절한 차감 · 잔액이 부족한 트랜스퍼 차감은 `NONE`이라 오류가 아니다. 레거시 화면의 오류(회원 ↔ 게임사 포인트 이동 실패 · MB2TP · TP2MB)는 V2에 없다 — 포인트 이동이 게임사를 부르지 않는다(0025).
2. **목록** `listGameTransactionErrors` `GET /admin/game-transaction-errors` — `CursorResponse<GameTransactionSummary>`(0029의 한 줄 그대로 — 새 스키마 없음) · `limit` 1~100(기본 50). **기간이 필수다**(`from` 이상 · `to` 미만 · UTC · 거래 시각 · `from < to` · **31일까지** — 어기면 400 + 10012). 조건(전체 일치): `state`(`ERROR|CLEAR|REFUND` — 없으면 셋 다) · `agentId` · `memberId` · `providerCode`. 순서와 커서는 `seq`다(0029와 같다 — 나중에 적힌 것부터).
3. **부분 인덱스를 하나 더한다**(V0033) — `game_transaction_fail_ix ON game_transaction (seq) WHERE fail_state IN ('ERROR','CLEAR','REFUND')`. 이 인덱스를 쓰는 쿼리: `… WHERE t.fail_state IN ('ERROR','CLEAR','REFUND') AND t.settled_at >= :from AND t.settled_at < :to [AND t.fail_state = :state] [AND t.seq < :after] … ORDER BY t.seq DESC LIMIT :n`. 오류 거래는 드물어서 인덱스가 작고, 그래서 기간을 31일까지 받는다(인덱스 없이 `fail_state`로 거르면 기간의 거래를 모두 읽는다).
4. **정리 표시** `clearGameTransactionError` `POST /admin/game-transaction-errors/{txnId}/clear` — 본문 `{ "reason" }`(필수 · 1~500자) · `X-Idempotency-Key` · 응답은 바뀐 거래(`GameTransactionDetail`). `fail_state`를 `ERROR` → `CLEAR`로 바꾸는 것뿐이다 — **돈도 콜백도 움직이지 않는다**(운영자가 에이전트와 확인해 더 할 일이 없다는 표시). 조건부 UPDATE 한 번(`… WHERE status = 'FAILED' AND fail_state = 'ERROR'`)이라 동시에 눌러도 한 번만 된다. 없는 거래는 404 + 10005, 오류 상태(`ERROR`)가 아닌 거래는 422 + 규칙 `TXN_ERROR_NOT_OPEN`(이미 정리된 것 포함). `game_transaction`의 `fail_state`는 앱 계정이 고칠 수 있는 열이다(V0013) — append-only 규칙의 이름 붙은 예외(상태 열) 안이다.
5. **권한** — 조회는 `TXN_READ`, 정리는 새 코드 **`TXN_ERROR_RESOLVE`**(`SUPER` · `OPERATOR` — 끝내 실패한 건을 처리하는 운영 담당자의 일 · `CALLBACK_RESEND`와 같은 배정). 환불이 생기면 같은 코드를 쓴다. V0033이 넣는다.
6. **감사 로그** — 대상 `GAME_TRANSACTION` + 거래 ID · 사유 · 앞 `failState: ERROR` → 뒤 `CLEAR`. 누가 언제 정리했는지는 여기에만 있다(거래 행에 열을 더하지 않는다).
7. **화면** — `/transaction/error`의 백엔드 모드를 새 feature(`features/game-txn-errors`)로 연다. 목 모드는 레거시 화면(`features/transaction-errors`) 그대로다(목 API `/api/transaction-errors`가 레거시 형태라 목을 두지 않는다 — 게임 거래와 같은 방식). 커서 틀(이전 / 다음) · 기간 필수(31일 · 기본은 최근 이레) · **상태 조건의 기본은 "미처리(ERROR)"**(주소에 없으면 `ERROR`, "전체"는 `ALL`). 거래 ID는 게임 거래 상세로 가는 링크다. 미처리 줄에 "정리" 버튼(`TXN_ERROR_RESOLVE`가 있을 때만) → 사유를 받는 대화상자. 성공하면 목록과 그 거래의 상세 조회를 버린다.
8. 금액은 서버의 십진 문자열 그대로 · 시각은 UTC + 라벨. 시그니처 PR 먼저.

## 알고 있는 한계
- 정리는 표시일 뿐이다 — 에이전트 쪽에서 실제로 차감됐다면 되돌리는 것은 화면 밖(에이전트와의 협의)이다. 환불 콜백은 다음 계획서.
- 정리를 되돌릴 수 없다. 누가 정리했는지는 감사 로그 조회가 생겨야 화면에서 보인다.
- 거래의 보존 기간(60일)이 지나면 오류 거래도 사라진다 — 정리하지 않은 채 남아 있어도 알림은 없다.
- 31일보다 오래된 미처리 건은 기간을 옮겨 가며 찾는다.

## 계약 변경
`openapi/admin-api.json`에 오퍼레이션 둘(`listGameTransactionErrors` · `clearGameTransactionError`)과 요청 스키마 하나(`ClearGameTransactionErrorRequest`)가 더해진다. 기존 오퍼레이션 · 스키마는 바뀌지 않는다. `agent-api.json`은 바뀌지 않는다.

## 서버 — xgs-api-v2
- [x] 시그니처 PR — 컨트롤러(본문 501) · DTO · 스냅샷
- [x] V0033 — 부분 인덱스 · 권한 `TXN_ERROR_RESOLVE`
- [x] `domain/callback`: 오류 거래 조회 · 정리(조건부 UPDATE) · 감사
- [x] 테스트: 기간 · 커서 · 조건 · 정리(성공 · 다시 누름 · 오류가 아닌 거래 · 없는 거래) · 권한
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 실 DB에서 답 없는 차감을 만든 뒤 관리자 API로 목록 · 정리 · `EXPLAIN` · 감사 로그 · 원장 점검

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/game-txn-errors/{schema,list-params,api,queries,search-fields,write-error}.ts` · 표 · 정리 대화상자
- [x] `/transaction/error` 페이지의 모드 분기 · `config/backend-screens.ts` · 사전 5개 언어 · 테스트
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 백엔드 모드에서 목록 · 정리

## 통합 검증 (상위 폴더)
- [x] 화면에서 정리한 거래가 DB에서 `CLEAR`이고 감사 로그에 사유가 남는지
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 레거시 화면(`features/transaction-errors` — 포인트 이동 실패의 삭제 / 환불)과 V2의 `fail_state`(0023)를 견주어 "거래 오류"를 답 없는 심리스 차감으로 정했다. 범위는 사용자에게 물었다 — **조회 + 정리 표시**(환불은 다음 계획서). 목록의 틀(커서 = `seq` · 한 줄 = `GameTransactionSummary`)은 0029를 따랐고, 부분 인덱스 · 31일 기간 · 권한 코드 `TXN_ERROR_RESOLVE` · 상태 조건의 기본값은 이 계획서가 새로 정한 것이다.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #67 · 구현 PR #68. V0033(부분 인덱스 `game_transaction_fail_ix` · 권한 `TXN_ERROR_RESOLVE`) · `GameTxnErrorService`(`domain/callback`) · `GameTxnQueryRepository.searchErrors` · `GameTxnRepository.clearError`. 스냅샷은 시그니처 뒤로 그대로. 정한 것: 정리의 판정은 읽은 값이 아니라 조건부 UPDATE가 한다 · 감사 로그의 뒤 상태에 에이전트 ID를 함께 적는다 · 거절된 정리에도 대상 ID와 사유가 남는다.
  - 확인한 것: 전체 빌드 + 통합 테스트(`GameTxnErrorIT` 6 · `GameTxnErrorServiceTest` 6 · `GameTransactionErrorApiTest` 5 · `MigrationIT` · `SchemaRulesTest`). 실 DB + 콜백 앱 · 관리자 API jar + 가짜 에이전트 — 답 없는 차감 셋이 `FAILED` + `ERROR`(거절 · 잔액 부족 · 성립은 `NONE`) → 목록(순서 · 2줄씩 두 쪽 · 조건) · 400(32일 10012 · 기간 없음 / `state=NONE` / 틀린 커서 10013) · 정리 200 · 같은 키 재생 · 새 키 422 `TXN_ERROR_NOT_OPEN` · 오류가 아닌 거래 422 · 없는 거래 404 · `TXN_READ`만 있는 계정 403 · 감사 로그(대상 · 사유 · 앞뒤) · 정리 뒤 원장 · 콜백 줄 수 그대로 · 일일 원장 점검 `CLEAN` · 앱 로그 ERROR 0.
  - 확인하지 못한 것: 실제 규모에서의 계획 — 로컬 실 DB(거래 6줄)에서는 플래너가 기존 `seq` 인덱스를 골랐고, 부분 인덱스를 고르는 것은 통합 테스트(성립한 거래 3000줄을 쌓은 뒤)에서만 봤다 · 동시에 온 두 정리(조건부 UPDATE의 성질에 기댄다) · GitHub Actions(조직에서 막혀 있음).
  - 겪은 것: Git Bash의 curl로 한글 본문을 보내면 UTF-8이 아니어서 400이 난다(확인 스크립트의 사유를 ASCII로 바꿨다 — 화면에서 보낸 한글 사유는 그대로 저장됐다).
- 2026-12-14 admin-frontend-v2 — PR #109. `features/game-txn-errors`(목 없음) · `/transaction/error`의 모드 분기 · `config/backend-screens.ts`. 정한 것: 상세 화면을 따로 두지 않고 거래 ID가 게임 거래 상세로 간다 · 잔액 열을 두지 않는다(답을 받지 못해 모른다) · 주소의 "전체"는 `state=ALL`(백엔드에는 보내지 않는다) · 권한이 없으면 동작 열 자체가 없다.
  - 확인한 것: `format:check` · `typecheck` · `lint` · `test`(304 파일 / 2245개) · `build`. 백엔드 모드 브라우저 — 기본 화면에 미처리만(2줄) · `state=ALL`에 3줄(정리된 줄에는 버튼 없음) · 사유 없이 누르면 안내 · 사유를 넣고 정리 → 대화상자가 닫히고 그 줄이 미처리 목록에서 빠짐 · DB에서 `CLEAR` + 감사 로그에 한글 사유 · 31일 넘는 기간 400 + 10012 · 메뉴 항목.
  - 확인하지 못한 것: 50줄이 넘을 때의 이전 / 다음(브라우저에서) · 권한 없는 계정의 화면(테스트로만) · 실제 마우스 조작(스크립트로 눌렀다) · 목 모드 화면(바꾸지 않았다 — 테스트로만).
- 2026-12-14 워크스페이스 — 마감. 로컬 DB는 시드 상태로 되돌렸다(V0033은 적용된 채).
  - 남은 것: 환불(`REFUND` — 에이전트 쪽에서 실제로 차감된 건을 돌려주는 길 · 돈이 움직인다) · 정리 되돌리기 · 정리한 사람 / 시각을 화면에 보이기(지금은 감사 로그에만) · `PENDING`으로 남은 거래(에이전트가 차감한 뒤 우리 기록이 실패한 것)의 정리 잡 · 게임사 원문 로그 조회.
