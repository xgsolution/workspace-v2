# 0143 — 포인트 이동 내역 · 노출액의 에이전트별 기록의 보존

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0036(행 보존 정리 잡 — 같은 잡에 대상을 둘 더한다) · 0125(알림의 보존 — 같은 틀) · 0028(포인트 이동 내역 — "보존 정책은 여전히 없다"를 닫는다) · 0126(노출액의 에이전트별 기록 — "보존 정책 행을 두지 않았다"를 닫는다)

## 무엇을 · 왜
`point_transfer`와 `exposure_agent_snapshot`은 파티션이 없고 보존 정책 줄도 없어 지워지지 않고 자랐다. 이미 있는 행 보존 정리 잡(계획서 0036)이 두 표의 줄도 지우게 한다.

## 사용자 결정 (2026-12-22)
1. **포인트 이동 내역은 적힌 지 400일** 뒤에 지운다(원장과 같게).
2. **노출액의 에이전트별 기록은 기록의 날에서 400일** 뒤에 지운다.

## 내가 정한 것 (묻지 않았다)
- **`point_transfer`의 하한 400일.** 원장(`asset_log` · 400일)의 줄이 이 표를 근거로 가리킨다 — 원장 줄이 남아 있는 동안 근거를 지우지 않게 한다. 원장의 보존을 늘리면 이 하한도 함께 올린다(코드로 묶여 있지 않다).
- **`exposure_agent_snapshot`의 하한 90일.** 추이 조회가 90일까지 읽는다.
- **가장 최근 날의 기록은 일수와 관계없이 남긴다**(질문에서 미리 알렸다). 다음 날의 기록이 그 줄에 이어 적는다 — 잡이 보존 일수보다 오래 멈췄어도 누적이 끊기지 않는다.
- **두 표는 줄을 잠그지 않고 지운다.** 다른 세 대상은 `FOR UPDATE SKIP LOCKED`로 잡는데, 행 잠금은 UPDATE 권한이 필요하고 앱 계정은 이 두 표를 고치지 못한다. UPDATE를 주는 대신 잠금을 뺐다 — 적힌 뒤 고치는 이가 없어 건너뛸 잠금이 없고, 워커가 둘이면 뒤의 것이 앞의 삭제를 기다린다.
- 출처(API · 전부 회수 · 자동 이동)를 가리지 않고 지운다. 원장의 줄은 건드리지 않는다(제 파티션 보존으로 지워진다).
- 새 인덱스 없음 — `point_transfer_created_ix`(V0032) · `exposure_agent_snapshot_day_ix`(V0063).
- 마스터 단위의 노출액 스냅샷(`exposure_snapshot`)은 대상이 아니다(묻지 않은 표다 — 여전히 지워지지 않는다).
- 화면의 문구는 바꾸지 않았다(일수는 보존 정책 화면의 줄이다).

## 알아 둘 것
**`point_transfer`의 줄이 에이전트의 `txId` 중복 판정이다.** 지운 뒤에 같은 `txId`가 오면 새 이동으로 처리되어 포인트가 한 번 더 움직인다 — 400일이 그 위험의 크기다.

## 계약 변경
없다(스냅샷 그대로). `GET /admin/retention-policies`의 줄이 둘 는다.

## 백엔드 — xgs-api-v2 (PR #148)
- [x] V0068: `retention_policy` 두 줄(`point_transfer` 400 · 하한 400 / `exposure_agent_snapshot` 400 · 하한 90) · 앱 계정에 두 표의 DELETE(UPDATE는 주지 않는다) · 표 주석
- [x] `RowRetentionRepository.deleteOldPointTransfers` · `deleteOldAgentExposureSnapshots` · `RowRetentionService.Target.POINT_TRANSFERS` · `AGENT_EXPOSURE_SNAPSHOTS` — 잡의 순서는 중복 제거 키 → 게임 세션 → 운영 알림 → 포인트 이동 내역 → 노출액의 에이전트별 기록
- [x] 테스트: `RowRetentionIT`(정책 줄 · 하한의 CHECK · 오래된 것부터 · 지워진 `txId`는 다시 들어간다 · 앱 계정은 고치지 못한다 · 기록의 날 기준 · 가장 최근 날은 남는다) · `RowRetentionServiceTest` · `RowRetentionJobTest` · `ExposureRepositoryIT`("앱 계정은 지우지 못한다" 단언을 뺐다)
- [x] `CLAUDE.md` · README

## 프론트 — admin-frontend-v2 (PR #179)
- [x] 보존 정책 목에 두 줄

## 하지 않는 것 · 알려진 한계
- 보존 일수를 바꾸는 관리자 쓰기는 없다(다른 줄과 같다 — 마이그레이션으로만).
- 지운 줄은 남기지 않는다(`archive = NONE`).
- `exposure_snapshot`(마스터 단위)의 보존은 없다. → 2026-12-22 계획서 0144가 넣었다(400일).
- 큰 표에서의 삭제 시간은 재지 않았다.

## 세션 로그
- 2026-12-22 첫 빌드는 실패했다(테스트 4) — 정리 쿼리의 `FOR UPDATE`가 앱 계정의 권한 부족으로 거절됐고, `ExposureRepositoryIT`가 "앱 계정은 스냅샷을 지우지 못한다"를 보고 있었다. 잠금을 빼고 그 단언을 뺐다.
- 2026-12-22 백엔드 `gradle build -PintegrationTests=true` 통과(로컬 Docker) — `RowRetentionIT` 11 · `ExposureRepositoryIT` 9 · `RowRetentionServiceTest` 5 · `RowRetentionJobTest` 6 · `MigrationIT` 1.
- 2026-12-22 로컬 PG: V0068 적용 → 정책 두 줄 · 앱 계정의 권한(`DELETE,INSERT,SELECT`) 확인. 앱 계정 역할로 두 삭제 쿼리를 돌렸다(트랜잭션 안 · 되돌림) — 401일 된 이동만 지우고 399일 된 것은 남긴다 · 450일 된 기록의 날을 지우고 가장 최근 날은 남긴다. 실행 계획은 두 인덱스를 쓴다(순차 읽기를 끄고 본 것 — 이 크기에서는 순차 읽기를 고른다).
- 2026-12-22 프론트 `format:check` · `typecheck` · `lint` · 그 기능의 테스트(3 파일 · 13건) 통과. 전체 테스트는 다시 돌리지 않았다.
- 확인하지 않은 것: 워커를 실제로 띄워 잡이 도는 것 · 브라우저의 보존 정책 화면.
