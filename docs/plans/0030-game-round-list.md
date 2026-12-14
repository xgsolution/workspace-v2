# 0030 — 라운드 목록의 관리자 조회

상태: agreed(2026-12-14 · 작업하며 정한 기본값 — 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0023 · 0024(라운드를 열고 닫는 길) · 0029(게임 거래 목록 — 같은 틀)

## 목적 (두 문장)
게임의 라운드(한 판 — `game_round_open` · `game_round`)를 운영자가 관리자 화면에서 찾아볼 수 있게 한다.
"이 판에 얼마를 걸고 얼마를 받았나 · 어떤 거래들로 이루어졌나 · 닫히지 않고 남은 판이 있나"를 바로 답할 수 있어야 한다.

## 범위
- 관리자 API 셋(끝난 라운드 목록 · 진행 중 라운드 목록 · 상세) · 관리자 화면 `/transaction/round`(끝난 라운드) · `/transaction/round/open`(진행 중) · `/transaction/round/[roundId]`(상세) · 게임 거래 상세에서 라운드로 가는 링크.
- **하지 않는 것**: 라운드를 닫거나 무효로 하는 쓰기(정리 잡 · end_round는 따로) · 합계 줄 · 내보내기 · 게임 이름 · 지급액 · 초과액(`sum_paid` · `sum_excess` — 당첨 한도(D06)가 생길 때 싣는다. 지금은 `sum_paid = sum_win` · `sum_excess = 0`뿐이다) · 스포츠(라운드를 쓰지 않는다).

## 결정
1. **라운드는 두 표에 있다** — 진행 중은 `game_round_open`(파티션 없음 · 작다), 끝난 것은 `game_round`(일 파티션 · `finished_at` · 60일 보존). 라운드 ID는 둘이 같다(닫을 때 같은 ID로 옮긴다). **목록은 둘로 나눈다** — 끝난 것은 기간이 필수이고 진행 중은 기간이 없어 한 오퍼레이션으로 묶으면 파라미터의 뜻이 상태마다 달라진다.
2. **끝난 라운드** `listGameRounds` `GET /admin/game-rounds` — `CursorResponse` · `limit` 1~100(기본 50). **기간이 필수다**(`from` 이상 · `to` 미만 · UTC · 끝난 시각 `finished_at` · `from < to` · **7일까지** — 어기면 400 + 10012). 조건(전체 일치): `agentId` · `memberId` · `providerCode` · `gameId` · `currency` · `status`(`FINISHED|VOID`) · `providerRoundId`.
3. **진행 중 라운드** `listOpenGameRounds` `GET /admin/game-rounds/open` — `CursorResponse` · 기간 없음. 조건(전체 일치): `agentId` · `memberId` · `providerCode` · `gameId` · `currency` · `providerRoundId` + **`idleSince`**(마지막 사건이 이 시각보다 앞인 것 — 닫히지 않고 남은 라운드를 찾는다 · 기존 인덱스 `game_round_open_last_event_ix`).
4. **순서는 라운드 ID의 역순이다**(나중에 열린 것부터) — 두 목록 모두. 커서는 그 값 하나다. 끝난 라운드는 파티션마다 PK `(round_id, finished_at)`를 뒤에서부터 읽어 합치고, 진행 중은 PK다. 끝난 시각의 순서와는 다를 수 있다(오래 열려 있다 닫힌 라운드는 뒤쪽에 나온다). **새 인덱스 · 마이그레이션은 없다**(0029와 같은 선택).
5. **한 줄의 값**(두 목록이 같은 형태 `GameRoundSummary`): 라운드 ID · **상태 `state`**(`OPEN|FINISHED|VOID` — 진행 중 목록은 언제나 `OPEN`) · 시작 시각 · 마지막 사건 시각(진행 중만) · 끝난 시각(끝난 것만) · 에이전트(ID · 이름) · 회원(ID · `externalUserId` · `walletId`) · 게임사 코드 · 게임 ID · 통화 · 게임사의 라운드 ID · **베팅 합 `betAmount` · 당첨 합 `winAmount`**(십진 문자열 · 실제 금액 — 라운드에 적힌 합계 그대로. 취소된 베팅은 베팅 합에서 빠져 있다).
6. **상세** `getGameRound` `GET /admin/game-rounds/{roundId}` — 한 줄의 값 + **그 라운드의 거래들**(`transactions` — `GameTransactionSummary` · 적힌 순서 · 200줄까지 · 넘치면 `transactionsTruncated`). 진행 중 표를 먼저 보고 없으면 끝난 표를 본다(ID만으로 — 파티션마다 PK를 탐침). 거래는 `game_transaction_round_ix (round_id)`로 찾고 **라운드의 시작 ~ 끝(진행 중이면 지금)의 앞뒤 하루로 파티션을 좁힌다**(지급 · 취소는 열린 라운드에만 붙으므로 거래는 그 사이에 있다). 쿼리가 둘 · 셋이라 한 스냅샷에서 읽는다. 없는 라운드는 404 + 10005.
7. **화면은 새 주소다**(레거시에 라운드 화면이 없다) — `/transaction/round`(메뉴 "라운드" · 권한 `TXN_READ`). 끝난 라운드와 진행 중은 탭(링크)으로 오간다 — 진행 중은 하위 경로라 `config/backend-screens.ts`에 한 줄이다. **목까지 갖춘다**(새 화면의 규칙 — 포인트 이동 내역과 같은 방식 · 목이 백엔드와 같은 규칙으로 답한다). 목 모드에서 거래 ID는 링크가 아니다(목 모드의 거래 화면은 레거시 형태다).
8. 게임 거래 상세(0029)의 라운드 ID에 라운드 상세로 가는 링크를 건다. 회원 · 에이전트 링크는 `AGENT_READ`가 있을 때만.
9. 권한은 `TXN_READ`. 새 권한 코드는 없다. 금액은 서버의 십진 문자열 그대로 적고 더하지 않는다(당첨 − 베팅 같은 계산도 하지 않는다). 시각은 UTC + 라벨.
10. 시그니처 PR 먼저.

## 알고 있는 한계
- 끝난 라운드의 조건 없는 목록은 파티션마다 PK를 뒤에서부터 읽어 합친다. 에이전트 · 회원 조건은 기존 인덱스(`game_round_agent_ix` · `game_round_member_ix`)가 있지만 라운드 ID 순서가 아니다 — 플래너가 고른다. `providerRoundId`만 준 목록은 기간 전체를 읽는다(줄이 쌓인 뒤 측정).
- 끝난 시각의 순서가 아니다. 날짜를 모르는 라운드는 7일씩 나눠 찾는다(라운드 ID를 알면 상세로 바로 간다).
- 실패한 차감만 있던 라운드는 합계 0으로 열린 채 남는다(0023의 한계 — 이 화면의 `idleSince`로 찾을 수 있지만 닫는 길은 아직 없다).
- 닫힌 뒤에는 합계가 다시 쓰이지 않는다.

## 계약 변경
`openapi/admin-api.json`에 오퍼레이션 셋(`listGameRounds` · `listOpenGameRounds` · `getGameRound`)과 스키마(`GameRoundSummary` · `GameRoundDetail`)가 더해진다. 기존 오퍼레이션은 바뀌지 않는다. `agent-api.json`은 바뀌지 않는다.

## 서버 — xgs-api-v2
- [ ] 시그니처 PR — 컨트롤러(본문 501) · DTO · 스냅샷
- [ ] `domain/callback`: 조회 서비스 · 리포지토리 · 커서
- [ ] 테스트: 기간 · 커서 이어 읽기 · 조건 · `idleSince` · 상세(진행 중 · 끝난 것 · 거래들 · 넘침)
- [ ] 완료 조건: `./gradlew build`(통합 테스트 포함) · 실 DB에서 콜백 앱으로 라운드를 열고 닫은 뒤 관리자 API로 두 목록 · 상세

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `features/game-rounds/{schema,list-params,api,queries,search-fields,mock-db}.ts` · `app/api/game-rounds` 목 라우트
- [ ] 화면 셋 · 탭 · `config/nav.ts` · `config/backend-screens.ts` · 게임 거래 상세의 링크 · 사전 5개 언어 · 테스트
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 백엔드 모드에서 두 목록 · 상세

## 통합 검증 (상위 폴더)
- [ ] 화면에서 본 줄이 DB의 줄과 같은지
- [ ] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 스키마(V0006 — 두 표 · 기존 인덱스)와 라운드를 쓰는 코드(`GameTxnRepository`)를 읽고 결정을 적었다. 사용자에게 따로 묻지 않고 0029의 선례를 따랐다(커서 = ID · 새 인덱스 없음 · 상세 포함). 목록을 둘로 나눈 것 · `idleSince` · 새 메뉴 항목은 이 계획서가 새로 정한 것이다.
