# 0003 — 에이전트 월렛 (포인트 그룹 전면 개정 · D22)

상태: done (2026-12-26 — C10·C11·C12의 답은 0174로 반영) · 담당: 계약 TL / 서버 / 프론트 · 마스터플랜: §02 D02·D03·D04·D05·D22 · §03 · §14 C10–C12 · ERD: §02 · §03 · §05 · §07 · §08 · §11

> **2026-12-26**: C10 · C11 · C12의 선택지를 구현과 맞춰 정리했다(답 대기). 정리하면서 함께 정할 것 둘을 더 찾았다 — ① 충전의 입금 금액은 소수 8자리까지 남는데(12,345 포인트 × 5.5% = 678.975) 정산서(0168)는 통화의 최소 단위에서 버린다. ② 충전(포인트 × 요율)과 정산서(GGR × 요율)가 같은 요율로 각각 입금 금액을 낸다 — 둘 다 받는 것인지 확인이 필요하다. C11은 지금 방식대로면 선불 트랜스퍼에서 게임사 그룹에 쌓인 포인트를 회원 지급에 쓸 길이 없다(그룹 사이의 이동이 없다).
>
> **2026-12-13**: **그룹 교체**가 API와 화면까지 끝났다(`0008-group-replace.md`). 아래 "서버" 절에서 남은 것은 **라우팅(`resolveWalletCurrency`) · 게임 실행 · Redis `wal:`**이다. 교체 뒤 진행 중 세션의 처리는 세션이 생길 때 본다.
>
> **2026-12-11**: 월렛의 **설정 쓰기**(마스터 생성 · 소속 · 그룹 생성 · 게임사 할당 · 여신)는 API와 화면까지 끝났다(`0006-wallet-write.md`). 아래 "서버" 절의 `WalletService` 항목 가운데 남은 것은 **그룹 교체 · 라우팅(`resolveWalletCurrency`) · 게임 실행**이다. 거절의 형태가 바뀌었다 — 아래 테스트 항목의 "409"(소유자 중복 · 비하부 소속 · 게임사 중복 할당)는 실제로 `422` + `rule` 코드다(0006 결정 4). 통화 행을 만들고 `asset_log`를 쓰는 경로의 최소판은 충전(`0007-charge.md`)에서 먼저 짓는다.
>
> **2026-12-09**: 월렛 **조회** 시그니처가 Swagger 기준으로 새로 머지됐다(xgs-api-v2 PR #6 — `GET /admin/wallets` · `GET /admin/wallets/{masterId}`)고 구현도 머지됐다(PR #7 · `domain/wallet`). 프론트의 조회 화면도 열렸다(admin-frontend-v2 PR #84 — `/agent/wallet` 마스터 목록 · `/agent/wallet/{masterId}` 상세, `features/wallets`, 조회 전용). 쓰기(마스터 생성 · 소속 지정 · 그룹 · 게임사 할당 · 교체 · 여신)는 API도 화면도 아직 없다. 아래 "계약 변경" 절의 7 오퍼레이션은 만들어지지 않은 계약 레포의 것이라 남아 있지 않다. 지금의 형태와 정할 것은 `0005-two-repo-alignment.md`.
>
> **2026-12-08**: 옛 레포 이름으로 쓰였다(`xsolution-api` = `xgs-api-v2`, `admin-web` = `admin-frontend-v2`). 계약 레포는 만들어지지 않았다. 남은 미완료 항목은 `0005-two-repo-alignment.md`에서 이어간다 — 아래 "프론트" 절의 완료 표시는 이 워크스페이스에 없는 코드(`admin-web`)에 대한 것이다.

> **2026-12-26 정리**: 남은 것은 **C10 · C11 · C12의 답**뿐이다. Redis `wal:` · `wres:`는 이 계획서가 아니라 로드맵 R3에서 정한다(사용자 결정 2026-12-18 — 실제 인프라의 측정 뒤). 태그 · `CONTRACT_REF` · `pnpm generate` · `npm run ci`의 빈 칸은 폐기한 3-레포의 것이다.

## 목적 (두 문장)
포인트의 주인을 에이전트에서 **에이전트 월렛**으로 옮긴다 — 월렛 마스터(소유자 1 · 소속 에이전트 N · 포인트 공유) → 월렛 그룹(게임사 할당 · 요율) → 월렛 통화(통화별 잔액). 거래는 회원 → 에이전트 → 마스터 → 게임사의 그룹 → 통화로 풀려 실행 시 세션에 고정된다.

## 결정
- 소속은 소유자의 **하부 에이전트**만, 에이전트는 마스터 하나(`agent.wallet_master_id`), 소유자도 자기 마스터에만. 모드는 소유자와 동일(C12).
- 게임사는 마스터 안에서 **한 그룹**(`wallet_group_provider UK (master_id, provider_code)`). 트랜스퍼 "활성 그룹 하나"는 폐기(C11) — 회원 지급은 기본 그룹(또는 지정 그룹).
- 여신(선불/후불/한도)은 **마스터·통화** 단위(`wallet_credit`). 노출액도 마스터 단위.
- 세 층은 **필요할 때 생성** — 마스터·그룹은 운영자가, 통화는 첫 충전(후불은 첫 거래)이. 에이전트 생성 시 자동 생성 없음.
- 요율 정의는 유지: 결제 금액 ÷ 충전 포인트 (100,000 포인트 · 0.10 → 10,000). 지시문 예시("10%면 100만 포인트에 1만원")는 1%에 해당 → **C10 확인 요청**.
- `asset_log.asset_kind = WALLET`, 자산키 = `wallet_currency_id`. `agent_id`는 행위 에이전트(에이전트별 GGR·정산 축). Redis `wal:{walletCurrencyId}` + 라우팅 캐시 `wres:{agent}:{provider}:{cur}`.

## 계약 변경 — xsolution-contract (0.2.0 · 완료)
- [x] `admin-api.yaml`: `/admin/wallets*` 7 오퍼레이션 + `/admin/agents/{agentId}/wallet`. `PointGroup*`·`AgentCredit*` 제거 → `WalletMaster*`·`WalletGroup*`·`WalletCredit*`. `Agent.walletMasterId`, `Charge.walletGroupId`, `ExposureRow` 마스터 단위. 권한 `WALLET_READ`·`WALLET_MASTER_WRITE`.
- [x] `agent-api.yaml`: `AgentPoint.masterId·masterName`, 그룹 `providerCodes`.
- [x] `examples/admin/wallet.master.detail.json` · 기존 예시 갱신 · `scripts/validate.py` 통과(69 오퍼레이션).
- [ ] 태그 `v0.2.0` → 두 CI의 `CONTRACT_REF`

## 서버 — xsolution-api
- [x] `V0003__agent.sql` 월렛 5테이블 · `V0002/V0004/V0005/V0007/V0008/V0011/V0012` 참조 수정 · 로컬 PG16 적용(61 테이블, UK 3종 확인)
- [x] `WalletController` 스텁(구 `PointGroupController`)
- [x] `WalletService`: 마스터 생성(소유자 UK · 소유자 자동 소속) · 소속 지정(하부 검사 · 모드 검사 · 타 마스터 검사) · 그룹 생성/게임사 할당(UK 409) · 교체(한 트랜잭션: 할당 이동 + 통화별 GROUP_CARRY + soft delete) · 라우팅(`resolveWalletCurrency(agentId, providerCode, currency)` → 캐시 `wres:`) **→ 설정 쓰기 0006 · 그룹 교체 0008 · 라우팅 0022(캐시 없이 DB에서 푼다)**
- [x] 게임 실행: 라우팅 결과를 `game_session.wallet_currency_id`에 고정. 콜백은 세션 값만. 통화 행 없으면 후불 생성 / 선불 10014. 미소속·미할당 10008. **→ 0022**
- [ ] 테스트: 소유자 중복 409 · 비하부 소속 409 · 게임사 중복 할당 409 · 같은 마스터 두 에이전트가 같은 `wallet_currency`를 움직이고 `asset_log.agent_id`가 갈림 · 교체 후 진행 중 세션은 옛 월렛
- [ ] 완료 조건: G2 — 같은 마스터 게임사 중복 할당 거부 · 소유자 하부 아닌 소속 거부 · 교체 전후 통화별 총합 보존

## 프론트 — admin-web
- [x] `generated/fixtures.ts` 재생성(`walletMasterDetail`) · 에이전트 상세 월렛 표(미소속 = 상태) · 목 `/admin/agents/{id}/wallet`·`/admin/wallets/*`
- [ ] `pnpm install && pnpm generate` 실행 후 `generated/admin-api.d.ts`·`pnpm-lock.yaml` 커밋(네트워크 되는 환경)
- [x] 월렛 화면 골격(0004): 마스터 목록/생성 · 소속 지정(ID 목록 — 하부 트리 체크 UI 는 미정) · 그룹 생성·게임사 할당 · 교체(`ConfirmDestructive`) · 여신
- [ ] 완료 조건: `npm run ci` · 시나리오 `postpaid-negative`가 월렛 통화 잔액에 적용

## 통합 검증 (상위 폴더)
- [x] C10·C11·C12 답변 반영 — 0174 (답이 달라도 수정 범위는 각 한 곳: `payment_amount` 계산 / MEMBER_DIST 기본 그룹 / 모드 검사)
- [x] 마스터플랜 v2.11 · ERD v2.7 갱신

## 세션 로그
- 2026-10-29 workspace — 설계·계약·DDL·화면 골격 반영. 서비스 구현과 월렛 화면은 미착수. C10 산식 불일치를 사용자에게 확인 요청.
