# 0126 — 노출액의 에이전트별 기록과 급증 알림

상태: done (2026-12-21) · 담당: 백엔드 @minjongi · 로드맵 R6 · 앞선 계획서: 0010(노출액 — "에이전트별 보고는 R6"으로 미뤘던 것) · 0123(운영 알림 — 신호 하나를 더한다) · 화면은 0127

## 무엇을 · 왜
노출액(D05)은 마스터 · 통화 단위의 값이다. 한 마스터에 에이전트 여럿이 소속해 포인트를 함께 쓰므로, 노출액이 늘었을 때 **어느 에이전트가 그만큼 썼는지**는 노출액 화면에서 알 수 없었다. 원장(`asset_log`)의 줄마다 행위 에이전트가 적혀 있으므로, 그 값으로 월렛의 움직임을 에이전트별로 나눠 하루 한 번 기록한다. 함께, 노출액이 하루 사이에 크게 뛰면 알림으로 알린다.

## 사용자 결정 (2026-12-21)
1. "에이전트별"은 **원장의 행위 에이전트별로 쪼갠다**(소유자 에이전트로 묶어 보는 안이 아니다).
2. 보고는 **둘 다** — 하루를 골라 전체 줄을 보는 표(앞 기록 대비 증감)와 한 에이전트의 기간 추이.
3. **증가 속도 알림을 함께 넣는다** — 스냅샷이 전날의 3배 이상이면 경고 · 전날이 0이면 알리지 않는다 · 배수는 워커의 환경 변수.
4. 전달은 **화면만** — 권한은 기존 `WALLET_READ` · 에이전트 세션에는 열지 않는다(메일 · 내려받기 파일 없음).

## 내가 정한 것 (묻지 않았다)
- **값은 "누적 순액"이다.** 그 마스터 · 통화의 월렛 줄(`asset_kind = 'WALLET'`) 가운데 그 에이전트가 일으킨 줄의 금액을 부호 그대로 전부 더한다 — 종류를 가리지 않는다(충전 · 회수 · 베팅 · 지급 · 취소 · 포인트 이동 · 이월). 음수면 넣은 것보다 더 쓴 것이고 그 절댓값을 "에이전트 몫"으로 적는다(양수면 0).
- **한 마스터 · 통화의 줄을 다 더하면 잔액 합이지 노출액이 아니다.** 마스터의 노출액은 음수인 그룹만 세고 상계하지 않는다. 그래서 응답에 같은 날의 마스터 노출액 · 한도를 따로 붙이고 화면이 그 차이를 적는다.
- **이어 적는다.** 가장 최근에 적힌 날의 줄 + 그 날 00:00부터 오늘 00:00(UTC) 앞까지의 월렛 줄 = 오늘 줄. 처음에는 원장에 남은 줄 전부를 더한다. 움직임이 없던 줄도 이어 적는다(줄이 없는 것은 "잡이 돌지 않았다").
- **값은 00:00(UTC) 기준이다.** 마스터 스냅샷은 잡이 돈 순간(00:10쯤)의 잔액이라 몇 분의 차이가 있다.
- **급증 알림은 마스터 단위다**(`exposure_snapshot`의 오늘 줄 ↔ 정확히 하루 전 줄) — 에이전트별 기록으로 판정하지 않는다. 한도가 없어도 알린다.
- **새 표에 보존 정책 행을 두지 않았다.** 마스터 × 통화 × 에이전트 × 날이라 작다 — 자라는 속도를 본 뒤 정한다. → 2026-12-22 계획서 0143이 넣었다(400일 · 가장 최근 날은 남긴다).
- 추이의 날 수는 1~90(마스터 스냅샷 조회와 같은 상한).

## 계약 변경 (`openapi/admin-api.json`)
- `listAgentExposures` `GET /admin/exposures/agents` — 권한 `WALLET_READ` · page 방식 · 쿼리 `date?`(UTC 날짜 — 없으면 가장 최근에 기록된 날) · `agentId?` · `masterId?` · `currency?` · `exposedOnly?` · 응답 `AgentExposureDaily`(`items` · `total` · `page` · `pageSize` · `date` — 읽은 날 · 기록이 하나도 없으면 null). 순서는 누적 순액이 작은 것부터.
- `listAgentExposureSnapshots` `GET /admin/exposures/agents/{agentId}/snapshots?currency=&days=30` — 응답 `AgentExposureHistory`(`agentId` · `agentName` · `currency` · `items` — 최신 순). 없는 에이전트 404 + 10005 · 날 수가 1~90 밖이면 400 + 10013.
- 한 줄 `AgentExposureEntry`: `snapshotAt` · `masterId` · `masterName` · `agentId` · `agentName` · `currency` · `netAmount` · `exposure` · `changeAmount` · `previousSnapshotAt?` · `masterExposure?` · `creditLimit?` — 금액은 십진 문자열.
- 알림 종류의 열거에 `EXPOSURE_SURGE`(`subject` = 전날의 노출액).

## 백엔드 — xgs-api-v2 (PR #133)
- [x] V0063: `exposure_agent_snapshot`(PK 마스터 · 통화 · 에이전트 · 날) · 인덱스 `exposure_agent_snapshot_day_ix (snapshot_at)` · `exposure_agent_snapshot_agent_ix (agent_id, currency, snapshot_at)` · 앱 계정은 SELECT · INSERT만 · `ops_alert_kind_chk`에 `EXPOSURE_SURGE`
- [x] `ExposureRepository.writeTodayAgentSnapshots`(문장 하나 · `ON CONFLICT DO NOTHING`) · `searchAgentDaily` · `agentSnapshots` · `ExposureService.agentDaily` · `agentHistory` · `snapshotAgentsToday`
- [x] `ExposureSnapshotJob` — 마스터 줄 뒤에 에이전트별 줄(한쪽의 실패가 다른 쪽을 막지 않는다)
- [x] `AlertRepository.raiseExposureSurges` · `AlertScanService`(`XS_ALERT_EXPOSURE_SURGE_RATE` · 기본 3 · 1 이하면 워커가 뜨지 않는다) · `AlertMessage`
- [x] `ExposureController`의 두 오퍼레이션 · DTO 셋 · 스냅샷
- [x] 테스트: `ExposureRepositoryIT`(처음 적기 · 이어 적기 · 앱 계정은 고치지 못한다) · `AlertIT` · `AlertSettingsTest` · `ExposureApiTest` · `ExposureSnapshotJobTest` · `MigrationIT`(73)
- [x] `CLAUDE.md` · README · `.env.example` · `deploy/env.example` · `application.yml`

## 하지 않는 것 · 알려진 한계
- 지난 날의 줄은 다시 만들 수 없다(이어 적기라 고칠 길이 없다 — 마스터 스냅샷과 같다).
- 원장의 보존 기간(400일)보다 오래 잡이 서 있었으면 그 사이의 줄을 놓친다. 처음 적는 날은 원장의 모든 일 파티션을 읽는다.
- 에이전트가 마스터를 옮기면 옛 마스터의 줄이 그대로 이어진다(한 날에 마스터가 다른 줄이 둘).
- 그룹 교체의 이월 두 줄은 행위 에이전트가 같아 합이 0이다 — 에이전트별 값에 닿지 않는다.
- 에이전트별 한도 · 에이전트별 알림 · 내려받기 · 에이전트 세션은 없다.
- 급증 알림은 하루 한 번의 스냅샷 기준이다 — 전날 줄이 없으면(잡이 하루 쉬었으면) 그 날은 알리지 않는다.

## 세션 로그
- 2026-12-21 `gradle build -PintegrationTests=true` 통과(로컬 Docker) — `ExposureRepositoryIT` 9 · `AlertIT` 6 · `AlertSettingsTest` 4 · `ExposureApiTest` 7 · `ExposureSnapshotJobTest` 3 · `MigrationIT` 1.
- 2026-12-21 실제 앱(워커 jar · 관리자 API jar · 로컬 PG — 부하 측정 때의 원장 약 36만 줄): V0063 적용 → 처음 적기 22줄이 원장의 (마스터 · 통화 · 에이전트)별 합과 전부 일치 → 줄을 하루 앞으로 옮기고 다시 돌려 이어 적기(증감의 합 −4,415 = 그 날의 줄 합 · 앞 기록 날짜가 실린다). 급증 알림: 넣어 둔 스냅샷 100 → 400은 알림 한 줄(`key=2:KRW:2026-12-21` · `subject=100`), 100 → 290과 0 → 50은 없음, 다시 훑어도 한 줄. 조회: 200(조건 · 쪽 · 읽은 날) · 없는 날은 빈 목록 · 틀린 날짜와 91일은 400 + 10013 · 없는 에이전트 404 + 10005 · `VIEWER` 200 · 에이전트 세션 403 · 세션 없음 401. 워커 로그의 ERROR 0. 확인에 쓴 줄은 지웠다(알림 한 줄은 로컬에 남았다).
