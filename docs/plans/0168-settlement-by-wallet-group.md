# 0168 — 정산을 월렛 그룹 단위로 (에이전트 커미션 요율 삭제)

상태: done · 담당: 계약 · 서버 · 프론트 Claude · 이슈: — · 마스터플랜: D22(월렛 마스터 → 그룹 → 통화) · 앞 계획서 [0167](0167-detail-layers-and-pickers.md) · 대체하는 계획서 0085–0092(실적 정산서 · 실적 범위 · 에이전트 커미션 요율 · 정산서의 커미션)

## 목적 (두 문장)

요율은 월렛 그룹이 갖는데(D22 — 그룹의 요율은 불변 · 교체로 바꾼다) 정산서는 에이전트 · 게임 분류별 커미션 요율로 계산하고 있었다.
에이전트의 게임 분류별 요율과 정산서의 커미션을 지우고, 정산을 월렛 그룹 단위로 다시 만든다.

## 결정

**사용자 결정 2026-12-23**:

- 에이전트의 게임 분류별 요율 설정은 삭제한다. 요율은 월렛 그룹별로 설정하고 관리한다.
- 정산은 월렛 그룹 단위로 한다 — 월렛 그룹별로 GGR을 계산하고 그 그룹의 요율에 따라 실제 입금 금액이 정해진다. 정산서의 커미션까지 지우고 다시 만든다.

**사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23):

- 정산서 한 장 = **월렛 마스터 · 통화 · 기간**. 그 안의 한 줄 = 그 기간에 게임 거래의 원장 줄이 있는 **월렛 그룹** 하나(교체로 닫힌 그룹 포함) — 금액 여덟(베팅 · 취소 · 유효 베팅 · 지급 · 보너스 · 재정산 환불 · 회수 · GGR) · 그 그룹의 요율(`charge_rate` — 불변) · 입금 금액.
- 입금 금액 = GGR × 그룹의 요율을 통화의 최소 단위에서 0 쪽으로 버린 값. 정산서의 입금 금액 = 줄의 합(음수 줄도 그대로 더한다) · **합이 음수면 0**. 그룹에는 요율이 언제나 있어 "요율 없음"이 없다.
- 숫자의 출처는 **원장**이다(`asset_log`의 월렛 줄 가운데 근거가 게임 거래인 것 · 줄이 적힌 시각 기준) — 15분 버킷이 아니다(버킷에는 월렛 그룹이 없다). 그래서 당첨 · 초과 금액 · 베팅 건수 · 라운드 수 · 게임사별 줄 · 집계의 진행 표시는 없다.
- 날짜(양끝 포함 · 366일까지)는 **마스터의 소유자 에이전트의 타임존**으로 읽는다(읽을 수 없으면 UTC). 쓴 타임존과 UTC 구간이 정산서에 굳는다.
- 실적 범위(자신만 · 하부 포함)는 없앴다 — 단위가 에이전트가 아니다.
- 상태와 쓰기는 그대로다(`DRAFT` → `CONFIRMED` → `PAID` · `DRAFT` → `DISCARDED` · 다시 계산 · 확정은 다시 계산한 값이 같을 때만 · 지급은 표시일 뿐). 권한도 그대로다(`SETTLEMENT_READ` · `SETTLEMENT_WRITE`).
- 겹침은 같은 (마스터 · 통화)에서 본다(버린 초안은 뺀다). 기간이 끝난 뒤 5분이 지나야 만들 수 있다.
- **옛 정산서와 에이전트 커미션 요율의 표는 마이그레이션(V0075)이 지우고 정산서 표를 새로 만든다**(권한 `COMMISSION_WRITE`도 지운다) — 옛 형태(에이전트 · 범위 · 커미션)를 새 형태로 옮길 수 없다. 운영 데이터가 생기기 전이라 그렇게 했다.

## 계약 변경 — xgs-api-v2 시그니처 PR

- 지움: `GET · POST /admin/agents/{agentId}/commission-rates`(`listAgentCommissionRates` · `addAgentCommissionRate`).
- `POST /admin/settlements` 본문: `masterId` · `currency` · `from` · `to` · `reason`(`agentId` · `scope` 없음).
- `GET /admin/settlements` 조건: `masterId` · `currency` · `status`(`agentId` · `scope` 없음).
- 정산서 한 줄(`SettlementSummary`): `masterId` · `masterName?` · `ownerAgentId?` · `ownerAgentName?` · `amounts`(여덟) · `paymentAmount` — `agentId` · `scope` · `commissionAmount` · `netAmount` · `aggregatedUntil` 없음.
- 한 건(`SettlementDetail`): `statement` + `groups[]`(`groupId` · `groupName` · `chargeRate` · `amounts` · `paymentAmount`) — `lines` · `commissionLines` · `missingRateCategories` 없음.
- 422 `rule`: `SETTLEMENT_WALLET_NOT_FOUND` · `SETTLEMENT_CURRENCY_UNKNOWN` · `SETTLEMENT_PERIOD_NOT_FINISHED` · `SETTLEMENT_PERIOD_OUT_OF_WINDOW` · `SETTLEMENT_PERIOD_OVERLAP` · `SETTLEMENT_NOT_DRAFT` · `SETTLEMENT_NOT_CONFIRMED` · `SETTLEMENT_DRAFT_STALE`. 뒤집히거나 긴 기간은 400 + 10012 · 없는 정산서는 404 + 10005.

## 서버 — xgs-api-v2

- [x] V0075 — 옛 정산서 표 셋 · 커미션 요율 표 둘 · 권한 `COMMISSION_WRITE` 삭제 · 정산서 표를 월렛 마스터 · 그룹 형태로 새로
- [x] `SettlementService` 다시 쓰기(원장에서 그룹별 합 · 입금 금액 · 겹침 · 낡은 초안)
- [x] 에이전트 커미션 요율의 컨트롤러 · 서비스 삭제 · 스냅샷 갱신
- [x] 테스트(`SettlementIT` · `SettlementApiTest` · `MigrationIT` 등) — PR #176

## 프론트 — admin-frontend-v2

- [x] `features/agent-commission` 삭제 · 에이전트 상세의 "커미션 요율" 카드 삭제
- [x] `features/settlements` 다시 쓰기 — 조건(월렛 마스터) · 만들기(월렛 검색 레이어) · 목록(월렛 마스터 · 소유자 에이전트 · 입금 금액) · 한 건(월렛 그룹별 줄)
- [x] 목(`mock-db.ts`)을 월렛 목의 마스터 · 그룹 · 요율로 · 사전 다섯 · README · CLAUDE.md — PR #191

## 통합 검증 (상위 폴더)

- [x] 백엔드: `build` + `SettlementIT`(10) · `MigrationIT`(1) · `SettlementApiTest`(7) 통과
- [x] 프론트: `format:check` · `typecheck` · `lint` · `vitest`(439 파일 · 3288 테스트) · `build` 통과
- [x] 백엔드 통합 테스트 전체(돌리지 않았다 — 정산과 마이그레이션의 것만 돌렸다) **→ 2026-12-25 전체 1,254개 통과**
- [x] 실제 브라우저 · 실제 DB에서 정산서 만들기(하지 않았다) **→ 2026-12-23 만들기 · 다시 계산 · 확정 · 지급 표시(정산서 1 — 감사 로그) · 2026-12-26 끝나지 않은 기간의 거절 · 만들기 · 다시 계산 · 버리기(정산서 2 — 숫자가 원장에서 따로 낸 합과 같다 · GGR −3,275 · 그룹 −327 · 합계 0). **입금 금액이 양수인 정산서는 화면으로 보지 못했다**(개발 데이터의 GGR이 0 이하 — `SettlementIT`가 다룬다)**

## 세션 로그

- 2026-12-23: 사용자 결정으로 범위를 정하고 구현 · 머지(xgs-api-v2 #176 · admin-frontend-v2 #191).
- 남은 것: 정산서의 주기 자동 생성 · 입금 금액의 원장 반영 · 확정과 지급의 되돌리기는 없다(예전과 같다).
- 2026-12-26: 화면 확인에서 찾은 것 — 날짜를 골라도 달력이 닫히지 않아 버튼을 가린다 · "다시 계산"의 문구가 집계라고 적혀 있다(admin-frontend-v2 #199).
