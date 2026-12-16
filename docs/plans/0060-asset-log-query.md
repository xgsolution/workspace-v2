# 0060 — 자산 로그(원장) 조회 API

상태: agreed(2026-12-16 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0028(포인트 이동 내역 — 같은 틀) · 0029(게임 거래 조회 — 파티션 + 키셋) · 로드맵 R7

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
- [ ] `listAssetLogs` · `AssetLog` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [ ] `domain/ledger`(`AssetLogQueryService` · `AssetLogQueryRepository` · 커서) · `AssetLogController`
- [ ] 테스트: 서비스 규칙(기간 · `refId` · 커서) · 실제 DB(IT — 세 자산의 줄 · 키셋 · 조건) · API(입력 · 권한)
- [ ] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(원장 화면).

## 통합 검증 (상위 폴더)
- [ ] 실제 DB + 관리자 API: 시드의 시작 잔액 줄 · 조건 · 커서 · 권한
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
