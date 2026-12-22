# 0144 — 노출액 스냅샷(마스터 단위)의 보존

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0036(행 보존 정리 잡 — 같은 잡에 대상을 하나 더한다) · 0143(에이전트별 기록의 보존 — "`exposure_snapshot`의 보존은 없다"를 닫는다) · 0010(노출액 — 스냅샷 표)

## 무엇을 · 왜
`exposure_snapshot`(마스터 · 통화 · 날마다 한 줄)은 파티션이 없고 보존 정책 줄도 없어 지워지지 않고 자랐다. 계획서 0143이 에이전트별 기록에만 보존을 넣고 이 표를 남겼다. 같은 잡이 이 표의 줄도 지우게 한다.

## 사용자 결정 (2026-12-22)
1. **노출액 스냅샷은 기록의 날에서 400일** 뒤에 지운다(에이전트별 기록과 같게).

## 내가 정한 것 (묻지 않았다)
- **하한 90일.** 추이 조회(`GET /admin/exposures/{masterId}/snapshots`)가 90일까지 읽는다. 알림 잡이 훑는 구간(30일까지)과 증가 알림이 읽는 전날 줄도 그 안이다.
- **가장 최근 날을 따로 남기지 않는다.** 마스터 줄은 날마다 그때의 값을 새로 적는다(앞 줄에 이어 적지 않는다) — 에이전트별 기록에서 그 규칙이 필요했던 까닭이 여기에는 없다. 스냅샷 잡이 400일 넘게 멈춰 있었다면 남은 줄이 전부 지워지고, 노출액 화면의 "가장 최근 스냅샷"은 다음 기록까지 빈다.
- **새 인덱스 `exposure_snapshot_day_ix (snapshot_at)`.** PK가 (마스터 · 통화 · 날)이라 날로 훑지 못한다.
- **다른 대상처럼 줄을 잠가 지운다**(`FOR UPDATE SKIP LOCKED`). 앱 계정은 V0013부터 이 표의 UPDATE도 갖고 있다 — 권한을 바꾸지 않았다.
- **잡의 순서는 에이전트별 기록 뒤.** 에이전트별 기록의 조회가 같은 날의 마스터 줄을 붙여 읽는다.
- 화면의 문구는 바꾸지 않았다(일수는 보존 정책 화면의 줄이다).

## 계약 변경
없다(스냅샷 그대로). `GET /admin/retention-policies`의 줄이 하나 는다.

## 백엔드 — xgs-api-v2 (PR #149)
- [x] V0069: `retention_policy` 한 줄(`exposure_snapshot` 400 · 하한 90) · 인덱스 · 표 주석
- [x] `RowRetentionRepository.deleteOldExposureSnapshots` · `RowRetentionService.Target.EXPOSURE_SNAPSHOTS` — 잡의 순서는 중복 제거 키 → 게임 세션 → 운영 알림 → 포인트 이동 내역 → 노출액의 에이전트별 기록 → 노출액 스냅샷
- [x] 테스트: `RowRetentionIT` 12–14(정책 줄 · 하한의 CHECK · 인덱스 / 오래된 날부터 · 기준 안의 날은 그대로 / 가장 최근 날을 남기지 않는다) · `RowRetentionServiceTest` · `RowRetentionJobTest`
- [x] `CLAUDE.md` · README

## 프론트 — admin-frontend-v2 (PR #180)
- [x] 보존 정책 목에 한 줄

## 하지 않는 것 · 알려진 한계
- 보존 일수를 바꾸는 관리자 쓰기는 없다(다른 줄과 같다 — 마이그레이션으로만).
- 지운 줄은 남기지 않는다(`archive = NONE`) · 지운 날의 스냅샷은 다시 만들 수 없다.
- 큰 표에서의 삭제 시간은 재지 않았다(이 표는 마스터 × 통화 × 날이라 작다).

## 세션 로그
- 2026-12-22 백엔드 `gradle build -PintegrationTests=true` 통과(로컬 Docker · 첫 빌드) — `RowRetentionIT` 14 · `RowRetentionServiceTest` 5 · `RowRetentionJobTest` 6 · `ExposureRepositoryIT` 9 · `AlertIT` 6 · `MigrationIT` 1.
- 2026-12-22 로컬 PG: V0069 적용 → 정책 줄(400 · 90) · 인덱스 확인. 앱 계정 역할로 삭제 쿼리를 돌렸다(트랜잭션 안 · 되돌림) — 401 · 450일 된 줄을 지우고 399일 된 줄은 남긴다. 실행 계획은 새 인덱스를 쓴다(순차 읽기를 끄고 본 것). 앞뒤의 줄 수는 같다(22줄 · 3일).
- 2026-12-22 프론트 `format:check` · `typecheck` · `lint` · 그 기능과 목 라우트의 테스트(4 파일 · 16건) 통과. 전체 테스트는 다시 돌리지 않았다.
- 확인하지 않은 것: 워커를 실제로 띄워 잡이 도는 것 · 브라우저의 보존 정책 화면.
