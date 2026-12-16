# 0063 — 게임 세션 조회 API

상태: done(2026-12-16 · xgs-api-v2 PR #91 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0022(실행 URL — 세션을 만든다) · 0030(라운드 조회 — 진행 중 라운드와 같은 틀) · 0035(세션 종료) · 0036(행 보존 정리) · 로드맵 R7

## 목적 (두 문장)
게임 세션(`game_session`)은 실행 URL이 만들고 모든 게임사 콜백이 믿는 값인데, "이 회원이 지금 어느 게임에 들어가 있는가 · 그 세션이 왜 10002를 받는가(종료 · 만료)"는 DB에서만 읽을 수 있다. 관리자 API로 세션을 조건으로 읽는다.

## 결정
1. 오퍼레이션 하나 — 새 컨트롤러 `GameSessionController`. `GET /admin/game-sessions`(`listGameSessions` · 커서 방식 · 권한 `TXN_READ`).
   - 한 건 조회는 두지 않는다 — 세션이 가진 것을 목록의 한 줄에 다 싣는다(원장 · 로그인 이력과 같은 모양).
2. **기간이 없다** — `game_session`은 파티션이 없고 행 보존 정리(계획서 0036 — 만료 뒤 30일)가 크기를 묶는다(진행 중 라운드 목록과 같다).
3. **순서와 커서는 `session_id`다**(나중에 만든 것부터 · 커서 = 앞 묶음 마지막 줄의 `session_id`). PK를 뒤에서부터 읽고, 회원 조건이면 플래너가 `game_session_member_ix`를 고를 수 있다 — **새 인덱스가 없다.**
4. 조건(전체 일치 · 함께 주면 모두 만족): `agentId`(회원의 에이전트) · `memberId` · `providerCode` · `gameId` · `currency` · `state`.
5. **상태(`state`)는 서버가 DB 시각으로 판정한다** — 콜백이 세션을 믿는 조건과 같은 순서다: 종료 시각이 있으면 `TERMINATED`(세션 종료 API) · 닫힌 시각이 있으면 `CLOSED`(실행 URL을 받지 못한 세션) · 만료 시각이 지났으면 `EXPIRED` · 아니면 `LIVE`. `LIVE`가 아닌 세션의 세션 인증 · 잔액 조회 · 새 차감은 10002다.
6. 한 줄 = `sessionId` · `state` · `launchedAt` · `expiresAt` · `terminatedAt` · `closedAt` · `agentId` · `agentName` · `memberId` · `externalUserId` · `walletId` · `providerCode` · `gameId` · `currency` · `walletCurrencyId`(실행 때 고정한 월렛 통화 — D22) · `masterId` · `groupId` · `variantType` · `variantCode` · `language` · `mobile` · `providerLimitCode` · `maxWinningAmount`(십진 문자열 · 없으면 null).
7. **세션 토큰은 싣지 않는다** — 게임사 콜백의 인증에 쓰이는 값이다(마스킹 대상). 토큰으로 찾는 조건도 두지 않는다.
8. 권한은 있는 **`TXN_READ`**다(라운드 · 게임 거래와 같은 범위). 새 권한 · 마이그레이션이 없다.
9. 넣지 않는 것: 한 건 조회 · 관리자의 세션 강제 종료(쓰기) · 토큰 조회 · 기간 조건 · 세션의 라운드 · 거래 묶음 · 에이전트 쪽 관리자의 "자기 것만".

## 계약 변경 — xgs-api-v2
- [x] `listGameSessions` · `GameSession` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [x] `domain/launch`(`GameSessionQueryService` · `GameSessionQueryRepository` · 커서) · `GameSessionController`
- [x] 테스트: 서비스 규칙(커서) · 실제 DB(IT — 네 상태 · 붙인 값 · 키셋 · 조건) · API(입력 · 권한 · 토큰이 나가지 않는다)
- [x] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(게임 세션 화면).

## 통합 검증 (상위 폴더)
- [x] 실제 DB + 관리자 API: 시드의 세션 · 조건 · 커서 · 권한
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
- 2026-12-16 xgs-api-v2 PR #91 머지(main `73b323c`) — 시그니처와 구현을 한 PR로. 마이그레이션 · 새 인덱스 없음.
  - **확인한 것**: `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` BUILD SUCCESSFUL — `GameSessionQueryIT` 4(네 상태 · 붙인 값 · 키셋 · 조건) · `GameSessionQueryTest` 3 · `GameSessionApiTest` 5(토큰이 나가지 않는다 포함) · `ContractConformanceTest` 2, 실패 0. 실제 DB + 관리자 API(로컬 DB의 세션 3 — 시드): 세션 없음 401 · `viewer` 200 · 응답 전체에 토큰 없음 · 상태 · 에이전트 · 회원 · 게임사 · 게임 · 통화 조건의 건수가 DB와 같음 · 커서로 끝까지(1줄씩 3쪽 · 겹침 · 빠짐 없음 · 내림차순) · 다른 목록의 커서 · 없는 상태 · `limit=101` 400 + 10013 · 감사 로그에 성공 · 실패 · 거절 · 관리자 API 오류 로그 0. 확인 뒤 감사 로그 · 로그인 이력을 되돌렸다.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 로컬 DB에는 닫힌 · 만료된 세션이 없어 그 두 상태는 IT로만 봤다 · 세션이 많은 표에서의 실행 계획(에이전트 · 상태 조건은 PK를 읽으며 거른다).
  - **알아 둘 것**: 첫 빌드는 SQL 문법 오류(텍스트 블록의 앞 공백이 잘려 `ENDAS`)로 IT 4개가 실패했고 고친 뒤 통과했다. 확인 스크립트의 호출 하나(`currency=KRW`)가 한 번 서버에 닿지 않아 0건으로 찍혔다 — 다시 불러 여섯 번 모두 DB와 같은 3건이었다. 권한이 `TXN_READ`라 `VIEWER`도 모든 세션을 읽는다.
  - **남은 것**: 게임 세션 화면(프론트 — 다음 계획서 · `pnpm api:sync` 필요) · 한 건 조회 · 관리자의 세션 강제 종료 · 세션이 쌓인 뒤의 실행 계획 확인.
