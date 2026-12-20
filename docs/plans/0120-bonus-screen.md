# 0120 — 보너스를 화면에 적기

상태: done (2026-12-21) · 담당: 프론트 @minjongi · 로드맵 R5 · 앞선 계획서: 0119(보너스 받기 — 이 계획서의 근거) · 0029(게임 거래 화면) · 0044(점검 결과 화면) · 0110(재정산을 화면에 적기 — 같은 틀)

## 무엇을 · 왜
백엔드가 보너스 거래(`type = BONUS`)와 그 원장 줄(`BONUS`)을 적기 시작한다(계획서 0119). 게임 거래 상세는 원장 줄의 종류를 제 사전(`gameTxn.ledgerKinds`)으로 적는데 `BONUS`가 없고, 집계 대조 점검의 새 값 이름(`BONUS_AMOUNT`)도 사전에 없다.

## 계약 변경
백엔드 스냅샷의 사본을 받는다(`pnpm api:sync`): `GameTransactionLedgerLine.ledgerKind`의 열거에 `BONUS` · `AggregationCheckIssueEntry.metric`의 열거에 `BONUS_AMOUNT`. 새 오퍼레이션 · 권한 · 필드 없음.

## 결정
1. 종류 `BONUS`의 라벨은 이미 있다("보너스") — 그대로 쓴다. 보너스에는 라운드가 없어 라운드 ID가 비어 온다(이미 없을 수 있는 값이다 — 화면이 비워 적는지 확인한다).
2. 원장 줄의 종류 사전에 `BONUS`, 점검의 값 이름 사전에 `BONUS_AMOUNT`(다섯 언어).
3. 새 주소 · 메뉴 · 목 없음. 조회 조건은 그대로다(종류 `BONUS`는 이미 선택지에 있다).

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync`
- [x] 사전 다섯 언어 · 라운드 없는 거래의 표시 확인
- [x] `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check` · `pnpm typecheck` · `pnpm lint` · `pnpm test`

## 하지 않는 것
보너스만 모아 보는 화면 · 리포트의 보너스 열(이미 있다).

## 세션 로그
- 2026-12-21 admin-frontend-v2 #154(main `3eee77c`) — 스냅샷 사본 · 다섯 사전 · 상세 테스트(보너스는 라운드 ID가 비고 원장 줄을 "보너스"로). `format:check` · `typecheck` · `lint` · `test`(3,006건) 통과. `pnpm build` · 브라우저 확인은 하지 않았다.
- 2026-12-21 — 작성.
