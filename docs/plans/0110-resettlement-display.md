# 0110 — 재정산을 화면에 적기

상태: done(2026-12-19) · 담당: 프론트 @minjongi · 로드맵 R5 · 앞선 계획서: 0109(재정산 받기 — 이 계획서의 근거) · 0029(게임 거래 화면) · 0030(라운드 화면) · 0044(점검 결과 화면)

## 무엇을 · 왜
백엔드가 재정산 거래(`type = RESETTLE` · `resettleType`)와 그 원장 줄(`RESETTLE_REFUND` · `RESETTLE_RECOVERY`)을 적기 시작했다(계획서 0109). 화면은 그 값을 적을 말이 없었다 — 종류는 "재정산"까지만 있었고, 게임 거래 상세는 원장 줄의 종류를 거래 종류의 사전으로 적어 재정산 줄이 빈칸이 된다. 집계 대조 점검의 새 값 이름 둘도 사전에 없었다.

## 계약 변경
백엔드 스냅샷의 사본을 받는다(`pnpm api:sync` — xgs-api-v2 #113 · #114): `GameTransactionSummary` · `GameTransactionDetail`의 `resettleType` · `GameTransactionLedgerLine.ledgerKind`의 열거 둘 · `AggregationCheckIssueEntry.metric`의 열거 둘. 새 오퍼레이션 · 권한 없음.

## 결정
1. **종류 뒤에 서버 값을 붙인다** — 종류가 `RESETTLE`인 거래는 "재정산 · 환불" / "재정산 · 회수"로 적는다(`features/game-txn-list/type-label.ts`의 `gameTxnTypeLabel` — 게임 거래 목록 · 내려받기 · 라운드 상세의 거래 표). 화면은 판정하지 않는다(서버가 준 `resettleType`이 없으면 종류만).
2. **상세에 "재정산 종류" 줄** — 재정산일 때만 그린다. 원 거래 ID는 이미 있는 줄이 그 거래의 상세로 잇는다.
3. **원장 줄의 종류는 제 사전으로** — `gameTxn.ledgerKinds`(BET · WIN · CANCEL · RESETTLE_REFUND · RESETTLE_RECOVERY).
4. 조회 조건은 그대로다(종류 `RESETTLE`은 이미 선택지에 있다 · `resettleType` 조건은 백엔드에 없다).
5. 새 주소 · 메뉴 · 목 없음(게임 거래의 백엔드 모드에는 목이 없다 · 라운드 목의 거래 줄에는 `resettleType: null`만 더했다).

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync`
- [x] `gameTxnTypeLabel` + 테스트 · 게임 거래 표 · 라운드 상세의 거래 표
- [x] 게임 거래 상세: 재정산 종류 줄 · `ledgerKinds`
- [x] 사전 다섯 언어: `gameTxn.resettleTypes` · `gameTxn.ledgerKinds` · `gameTxn.detail.resettleType` · 점검의 `RESETTLE_REFUND_AMOUNT` · `RESETTLE_RECOVERY_AMOUNT`
- [x] `CLAUDE.md` · `README.md`(테스트 목록)
- [x] 완료 조건: `pnpm typecheck` · `pnpm lint` · `pnpm test`(399 파일 · 2,972 테스트)

## 하지 않는 것
`resettleType` 조회 조건 · 재정산만 모아 보는 화면 · 리포트의 재정산 열(이미 있다 — 합계의 재정산 환불 · 회수).

## 세션 로그
- 2026-12-19 — 작성 · 구현 · 머지(admin-frontend-v2 #148). 실제 백엔드에 붙여 화면을 열어 보지는 않았다(재정산을 보내는 것이 기준 어댑터뿐이고, 이 PC의 메모리가 모자라 앱을 여럿 띄우지 않았다 — 타입 · 단위 테스트로 확인).
