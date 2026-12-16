# 0060 — 자산 로그(원장) 조회 API

상태: done(2026-12-16 · xgs-api-v2 PR #90 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0028(포인트 이동 내역 — 같은 틀) · 0029(게임 거래 조회 — 파티션 + 키셋) · 로드맵 R7

## 목적 (두 문장)
원장(`asset_log`)의 줄은 지금 포인트 이동 · 게임 거래의 상세에 딸려서만 보이고, 충전 · 회수 · 그룹 교체 · 시작 잔액의 줄과 "한 월렛 통화 · 한 회원 자산의 잔액이 어떻게 여기까지 왔는가"는 DB에서만 읽을 수 있다. 관리자 API로 원장의 줄을 기간과 조건으로 읽는다.

## 결정
1. 오퍼레이션 하나 — 새 컨트롤러 `AssetLogController`. `GET /admin/asset-logs`(`listAssetLogs` · 커서 방식 · 권한 `TXN_READ`).
   - 한 건 조회는 두지 않는다 — 줄이 가진 것을 목록의 한 줄에 다 싣는다(로그인 이력과 같은 모양). 내부 이동의 상대 줄은 `transferId` 조건으로 찾는다.
2. **기간이 필수다** — `from`(이상) · `to`(미만) · 적힌 시각(`created_at`) · UTC · **7일까지**(게임 거래와 같다 — 일 파티션이고 베팅마다 줄이 생긴다). 틀리면 400 + 10012.
3. **순서와 커서는 `log_id`다**(나중에 적힌 것부터 · 커서 = 앞 묶음 마지막 줄의 `log_id`). 기간이 파티션을 좁히고 파티션마다 PK를 뒤에서부터 읽어 합친다 — **새 인덱스가 없다.** 조건이 있으면 플래너가 있는 인덱스(`asset_log_wallet_ix` · `_agent_ix` · `_member_ix` · `_ref_ix` · `_transfer_ix`)를 고른다.
4. 조건(전체 일치 · 함께 주면 모두 만족): `assetKind`(`WALLET` · `HOLDING` · `GAME_WALLET`) · `agentId` · `walletCurrencyId` · `memberId` · `providerCode` · `currency` · `kind`(원장의 종류 18가지) · `transferId` · `refType` + `refId`(**`refId`는 `refType`과 함께만** — 근거 ID는 종류 안에서만 뜻이 있다 · 아니면 400 + 10013).
5. 한 줄 = `logId` · `createdAt` · `assetKind` · `agentId` · `agentName` · 월렛 줄이면 `walletCurrencyId` · `masterId` · `groupId` · 회원 줄이면 `memberId` · `externalUserId` · `walletId` · `providerCode` · `currency` · `assetSeq` · `kind` · `amount`(부호 있음) · `balanceBefore` · `balanceAfter` · `transferId` · `refType` · `refId` · `correlationId` · `actorAdminId`. **금액은 실제 금액의 십진 문자열**(에이전트 표현이 아니다)이고 서버는 더하지 않는다(합계 없음).
6. 멱등 키(`idempotency_key`)는 싣지 않는다(부르는 쪽이 만든 값이고 조회에 쓰임이 없다).
7. 권한은 있는 **`TXN_READ`**다 — 포인트 이동 · 게임 거래의 상세가 이미 같은 권한으로 원장의 줄을 내보낸다. 새 권한 · 마이그레이션이 없다.
8. 넣지 않는 것: 한 건 조회 · 합계 · 내보내기 · 기간 없는 조회 · 7일을 넘는 기간 · 잔액 시점 조회("그 시각의 잔액") · 에이전트 쪽 관리자의 "자기 것만".

## 계약 변경 — xgs-api-v2
- [x] `listAssetLogs` · `AssetLog` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [x] `domain/ledger`(`AssetLogQueryService` · `AssetLogQueryRepository` · 커서) · `AssetLogController`
- [x] 테스트: 서비스 규칙(기간 · `refId` · 커서) · 실제 DB(IT — 세 자산의 줄 · 키셋 · 조건) · API(입력 · 권한)
- [x] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(원장 화면).

## 통합 검증 (상위 폴더)
- [x] 실제 DB + 관리자 API: 시드의 시작 잔액 줄 · 조건 · 커서 · 권한
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
- 2026-12-16 xgs-api-v2 PR #90 머지(main `772b52e`) — 시그니처와 구현을 한 PR로. 마이그레이션 · 새 인덱스 없음.
  - **확인한 것**: `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` BUILD SUCCESSFUL — `AssetLogQueryIT` 5(세 자산의 줄 · 붙인 값 · 키셋 · 조건 · 내부 이동의 두 줄과 근거) · `AssetLogQueryTest` 4 · `AssetLogApiTest` 4 · `ContractConformanceTest` 2, 실패 0. 실제 DB + 관리자 API(로컬 DB의 줄 9 — 전부 시드의 시작 잔액): 세션 없음 401 · `viewer` 200 · 자산의 종류별 건수가 DB와 같음(월렛 4 · 대기 잔액 3 · 게임사 지갑 2) · 에이전트 · 종류 · 통화 · 근거 조건 · 월렛 줄의 마스터 · 그룹과 회원 줄의 두 ID · 커서로 끝까지(7줄씩 2쪽 · 겹침 · 빠짐 없음 · 내림차순) · 7일 + 1초와 거꾸로 된 기간 400 + 10012 · `refType` 없는 `refId` · 다른 목록의 커서 · 없는 자산 종류 · 기간 없음 400 + 10013 · 감사 로그에 성공 · 실패 · 거절 · 관리자 API 오류 로그 0. 확인 뒤 감사 로그 · 로그인 이력을 되돌렸다.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 로컬 DB에는 내부 이동 · 게임 거래의 줄이 없어 `transferId` · `refId`로 찾는 것은 IT로만 봤다 · 줄이 많은 파티션에서의 실행 계획(줄 9개로는 플래너의 선택을 볼 수 없다).
  - **알아 둘 것**: 권한이 `TXN_READ`라 `VIEWER`도 모든 월렛 · 회원 자산의 줄을 읽는다(포인트 이동 · 게임 거래 상세와 같은 범위). `agentId`는 행위 에이전트다 — 월렛을 함께 쓰는 소속 에이전트의 줄은 그 에이전트의 것으로 나온다.
  - **남은 것**: 원장 화면(프론트 — 다음 계획서 · `pnpm api:sync` 필요) · 한 건 조회 · 합계 · 내보내기 · "그 시각의 잔액" · 줄이 쌓인 뒤의 실행 계획 확인.
