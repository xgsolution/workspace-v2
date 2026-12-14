# 0029 — 게임 거래 목록의 관리자 조회

상태: done(2026-12-14 · 결정은 작업하며 정한 기본값 — 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0023 · 0024(게임 거래를 적는 길) · 0020 · 0028(커서 목록의 본보기)

## 목적 (두 문장)
게임에서 일어난 거래(차감 · 지급 · 취소 — `game_transaction`)를 운영자가 관리자 화면에서 찾아볼 수 있게 한다.
"이 베팅이 성립했나 · 잔액이 어떻게 바뀌었나 · 원장에 무엇이 적혔나"를 문의 대응 때 바로 답할 수 있어야 한다.

## 범위
- 관리자 API 둘(목록 · 상세) · 관리자 화면 `/transaction/history`의 백엔드 모드(목록 · 상세).
- **하지 않는 것**: 거래를 고치는 쓰기(레거시 화면의 "처리" · 재생) · 내보내기(CSV) · 합계 줄 · 라운드 목록 · 게임사 원문(`provider_callback_log`)의 조회 · 게임 이름(게임 ID만 적는다) · 포인트 이동(계획서 0028의 화면에 있다 — 레거시 화면은 둘을 한 목록에 섞었다).

## 결정
1. **화면은 레거시 화면과 같은 주소다** — `/transaction/history`(권한 `TXN_READ`). 목 모드에서는 레거시 형태의 화면(`features/game-transactions`)이 그대로 열리고, 백엔드 모드에서는 새 feature(`features/game-txn-list` — 목 없음)가 열린다. 콜백 내역과 같은 방식이다(레거시 목 API `/api/game-transactions`가 다른 형태라 목을 두지 않는다). 상세 `/transaction/history/[txnId]`는 목 모드에서 `notFound()`.
2. **목록** `listGameTransactions` `GET /admin/game-transactions` — `CursorResponse` · `limit` 1~100(기본 50). **기간이 필수다**(`from` 이상 · `to` 미만 · UTC 시각 · 거래 시각 `settled_at` · `from < to` · **7일까지** — 어기면 400 + 10012). 일 파티션이고 줄이 가장 많은 표라 콜백 로그와 같은 7일이다.
3. **순서는 적힌 순서의 역순이다**(`seq` 내림차순) — ERD가 이 표의 커서로 둔 열이고(전역 시퀀스 · 파티션마다 `game_transaction_seq_ix`) 커서는 그 값 하나다. 거래 시각(`settled_at` — 트랜잭션이 시작한 시각)과 거의 같은 순서지만 동시에 처리된 거래끼리는 앞뒤가 바뀔 수 있다. **새 인덱스 · 마이그레이션이 없다.**
4. **조건은 모두 전체 일치다**: `agentId` · `memberId` · `providerCode` · `gameId` · `currency` · `type` · `status`(`PENDING|SETTLED|FAILED`) · `roundId`(우리 라운드 ID) · `providerTxnId`(게임사의 거래 ID). 함께 주면 모두 만족하는 것만.
5. **한 줄의 값**: 거래 ID · 거래 시각 · 에이전트(ID · 이름) · 회원(ID · `externalUserId` · `walletId`) · 게임사 코드 · 게임 ID · 통화 · 종류 · 상태 · 실패 상태(`fail_state`) · **금액**(십진 문자열 · 실제 금액 · 양수 — 베팅은 스테이크, 지급은 당첨, 취소는 되돌린 스테이크) · 함께 실린 당첨(`winAmount` — 없으면 null) · 회원 잔액의 앞 · 뒤(없으면 null — 답을 못 받은 심리스 거래 · 실패한 거래)와 그 출처(`OUR_WALLET|AGENT_REPORTED`) · 라운드 ID · 게임사 거래 ID · 원 거래 ID(취소일 때) · 라운드를 닫았는지(`finished`) · 상관관계 ID.
6. **종류의 값은 DB의 CHECK 그대로 열한 가지다**(`BET` · `WIN` · `CANCEL` · `BONUS` · `RESETTLE` + 스포츠 여섯) — 지금 적히는 것은 앞의 셋뿐이다.
7. **상세** `getGameTransaction` `GET /admin/game-transactions/{txnId}` — 한 줄의 값 + 받은 시각 · `refId` + `ledgerLines`(그 거래가 원장에 적은 줄: 원장의 종류 `BET|WIN|CANCEL` · 자산 종류 · 게임사 코드 · 월렛 통화 ID · 부호 있는 금액 · 전 · 후 잔액 · 순번). 심리스는 종류마다 한 줄(월렛), 트랜스퍼는 종류마다 두 줄(게임사 지갑 · 월렛)이고 실패한 거래 · 금액 0은 줄이 없다. 원장 줄은 `asset_log_ref_ix (ref_type, ref_id)`로 찾고 거래 시각 앞뒤 하루로 파티션을 좁힌다. 없는 거래는 404 + 10005. `txnId`만으로 찾아 파티션마다 PK를 탐침한다(콜백 로그 상세와 같다).
8. 화면의 상세에서 그 거래의 에이전트 콜백으로 가는 링크를 건다(`/transaction/callback?txnId=…` · 거래 시각이 든 UTC 하루 — 콜백 내역의 조건에 `txnId`가 이미 있다). 회원 · 에이전트 링크는 `AGENT_READ`가 있을 때만.
9. 권한은 `TXN_READ`. 새 권한 코드는 없다. 금액은 서버의 십진 문자열 그대로 적고 더하지 않는다. 시각은 UTC + 라벨.
10. 시그니처 PR 먼저(자리만 있던 `GameTransactionController`를 채운다).

## 알고 있는 한계
- 조건 없이 기간만 준 목록은 `seq` 인덱스를 파티션마다 뒤에서부터 읽어 합친다. 에이전트 · 회원 · 게임사 조건은 기존 인덱스(`…_agent_ix` · `…_member_ix` · `…_provider_ix`)가 있지만 `seq` 순서가 아니라서, 플래너가 `seq`를 읽으며 거르는 쪽을 고를 수 있다 — 드문 조건(`providerTxnId` · `roundId`)은 기간 전체를 읽는다. 줄이 쌓인 뒤 측정한다.
- 날짜를 모르는 거래는 7일씩 나눠 찾아야 한다(보존은 60일).
- 재시도로 뒤늦게 성공한 심리스 지급의 잔액은 NULL로 남는다(계획서 0023의 한계 그대로).
- 게임 이름 · 라운드 합계 · 게임사 원문은 이 화면에 없다.

## 계약 변경
`openapi/admin-api.json`에 오퍼레이션 둘(`listGameTransactions` · `getGameTransaction`)과 스키마(`GameTransactionSummary` · `GameTransactionDetail` · `GameTransactionLedgerLine`)가 더해진다. 기존 오퍼레이션은 바뀌지 않는다. `agent-api.json`은 바뀌지 않는다.

## 서버 — xgs-api-v2
- [x] 시그니처 PR — 컨트롤러(본문 501) · DTO · 스냅샷
- [x] `domain/callback`(거래를 적는 곳 옆): 조회 서비스 · 리포지토리 · 커서
- [x] 테스트: 기간 · 커서 이어 읽기 · 조건 · 상세의 원장 줄(심리스 한 줄 · 트랜스퍼 두 줄 · 실패는 없음)
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 실 DB에서 콜백 앱으로 차감 · 지급 · 취소를 만든 뒤 관리자 API로 목록 · 상세

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/game-txn-list/{schema,list-params,api,queries,search-fields}.ts` · 표 · 상세
- [x] `/transaction/history` 페이지가 모드로 가른다 · 상세 `/transaction/history/[txnId]` · `config/backend-screens.ts` · 사전 5개 언어 · 테스트
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 백엔드 모드에서 목록 · 상세

## 통합 검증 (상위 폴더)
- [x] 화면에서 본 줄이 DB의 줄과 같은지
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 스키마(V0006 · `seq` 커서 · 기존 인덱스)와 레거시 화면을 읽고 결정을 적었다. 사용자에게 따로 묻지 않고 0020 · 0028의 선례를 따랐다(상세 포함 · 레거시 주소 재사용).
- 2026-12-14 xgs-api-v2 — 시그니처 PR #63 → 구현 PR #64(`domain/callback`의 `GameTxnQueryService` · `GameTxnQueryRepository` · `GameTxnCursor` · 컨트롤러 본문 · DTO 매퍼). 마이그레이션 · 새 인덱스 없음. 스냅샷은 `winAmount`의 설명만 바뀌었다(지급 행에서는 금액과 같은 값이다 — DB가 그렇게 적는다).
  - **확인한 것**: 전체 빌드 + 통합 테스트 통과(`GameTxnQueryIT` 6 · `GameTxnQueryTest` 3 · `GameTransactionApiTest` 5). 실 DB(`xs_app`) + 콜백 앱 · 관리자 API · 워커 jar: 기준 어댑터로 트랜스퍼 차감 · 잔액 부족(10014) · 지급 · 당첨을 실은 차감 · 취소와 심리스 차감 · 지급을 만든 뒤 관리자 API로 — 목록이 적힌 순서의 역순 · 조건(에이전트 · 회원 · 종류 · 상태 · 게임사 거래 ID · 게임사 · 라운드) · 3줄씩 두 쪽(겹침 · 빠짐 없음) · 8일 기간 400 + 10012 · 기간 없음 · 틀린 커서 · 모르는 종류 400 + 10013 · 없는 거래 404 + 10005 · 상세의 원장 줄(트랜스퍼 두 줄 · 당첨을 실은 차감 네 줄 · 심리스 한 줄 · 실패한 차감은 없음 · 취소는 원 거래를 가리킴). `EXPLAIN`은 파티션마다 `seq` 인덱스를 뒤에서부터 읽어 Merge Append(줄이 적어 `enable_seqscan = off`로 봤다). 일일 원장 점검 `CLEAN` · 로그에 ERROR · 세션 토큰 없음.
  - **확인하지 못한 것**: 줄이 많을 때의 실제 계획과 속도(조건이 붙은 목록 — 특히 `providerTxnId`만 준 것) · 보존 기간(60일)이 지난 거래와 원장 줄 · GitHub Actions(조직에서 막혀 있음).
- 2026-12-14 admin-frontend-v2 — PR #107 머지(`features/game-txn-list` · `/transaction/history`가 모드로 갈린다 · 상세 `/transaction/history/[txnId]` · `config/backend-screens.ts`). **계획에 더한 것**: 에이전트 콜백으로 가는 버튼은 에이전트를 부른 거래(잔액의 출처가 우리 지갑이 아닌 것)에만 그린다 — 트랜스퍼 거래는 콜백이 없다. 콜백 내역의 기간이 필수라 거래 시각이 든 UTC 이틀을 싣는다. `proxy.test.ts`의 "API 없는 화면" 예시를 `/transaction/error`로 바꿨다.
  - **확인한 것**: 형식 · 타입 검사 · 린트 · 테스트(295 파일 · 2178) · 빌드. 백엔드 모드(로컬 관리자 API + 시드 관리자)에서 브라우저로: 화면의 8줄이 DB의 8줄과 같다(ID · 종류 · 상태 · 금액 · 전 · 후 잔액 · 라운드 · 게임사 거래 ID — 실패한 차감의 잔액은 비어 있다) · `status=FAILED` 1줄 · `memberId=3&type=WIN` 1줄 · 13일 기간은 조회하지 않고 안내 · 상세 #32(당첨을 실은 차감 — 원장 네 줄) · #33(심리스 — 한 줄 · 잔액의 출처 "에이전트가 답한 값" · 콜백 버튼이 그 거래의 콜백 1건으로) · #36(취소 — 두 줄 · 원 거래 #35 링크) · 없는 거래 안내 · 메뉴에 항목.
  - **확인하지 못한 것**: 백엔드 모드에서 한 묶음(50줄)을 넘는 목록의 이전 / 다음(줄이 8개뿐 — 커서는 백엔드 API(3줄씩)와 컴포넌트 테스트로 확인) · 실제 마우스 조작(자동화가 스크립트로 눌렀다) · 목 모드 화면(브라우저 — 레거시 코드를 건드리지 않았고 빌드 · 테스트로만 봤다).
  - **남은 것**: 라운드 목록 · 게임사 원문 로그 조회 · 거래 오류 화면 · 게임 이름(API에 없다) · 조건이 붙은 목록의 인덱스(줄이 쌓인 뒤 측정) · end_round · 보너스 · 재정산 · 당첨 한도(D06) · 정리 잡.
