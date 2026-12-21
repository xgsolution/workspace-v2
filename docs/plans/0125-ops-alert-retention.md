# 0125 — 알림의 보존 정책

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R6 · 앞선 계획서: 0123(운영 알림 — "보존 정책이 없다"는 한계를 이 계획서가 닫는다) · 0036(행 보존 정리 잡 — 같은 잡에 대상을 하나 더한다) · 0072 · 0073(보존 정책 조회 · 화면)

## 무엇을 · 왜
운영 알림(`ops_alert`)은 지워지지 않고 자랐다. 거래 오류나 콜백 실패가 쏟아지면 그만큼 는다. 파티션이 없는 표라 파티션 drop으로 지워지지 않으므로, 이미 있는 행 보존 정리 잡(계획서 0036)이 지우게 한다.

## 사용자 결정 (2026-12-21)
1. 이 일을 알림 다음 작업으로 한다.
2. **적힌 지 90일**이 지나면 지운다(적힌 시각 기준).
3. **확인하지 않은(OPEN) 알림도 함께 지운다.**

## 내가 정한 것 (묻지 않았다)
- **하한 31일.** 알림 잡이 훑는 구간(`XS_ALERT_LOOKBACK_HOURS`)의 상한이 720시간(30일)이다. 보존 일수가 그보다 짧으면 지운 알림의 사건이 아직 훑는 구간 안에 있어 같은 사건이 다시 알림으로 적힌다(유일 제약 `(kind, source_key)`는 남은 줄만 본다). `retention_policy`의 CHECK(`retain_days >= min_days`)가 그보다 짧게 줄이는 것을 막는다.
- 웹훅 상태도 보지 않는다(보내지 못한 채 90일이 지난 줄도 지운다 — 웹훅은 다섯 번이면 끝나므로 90일 뒤에 보낼 것은 없다).
- 화면은 일수를 적지 않는다("보존 일수가 지난 알림은 지워진다"만 — 일수는 보존 정책 화면의 줄이다).

## 계약 변경
없다(스냅샷 그대로). `GET /admin/retention-policies`의 줄이 하나 는다.

## 백엔드 — xgs-api-v2 (PR #132)
- [x] V0062: `retention_policy`에 `ops_alert`(90일 · 하한 31일 · `NONE`) · 인덱스 `ops_alert_created_ix (created_at)` · 앱 계정에 `ops_alert`의 DELETE(V0061은 주지 않았다)
- [x] `RowRetentionRepository.deleteOldAlerts` · `RowRetentionService.Target.ALERTS` — 잡의 순서는 중복 제거 키 → 게임 세션 → 운영 알림
- [x] 테스트: `RowRetentionIT`(정책 줄 · 인덱스 · 하한의 CHECK · 오래된 것부터 · 확인 여부와 무관 · 잠긴 줄 건너뛰기 · 앱 계정으로 지운다) · `RowRetentionServiceTest` · `RowRetentionJobTest` · `AlertIT`("앱 계정은 지우지 못한다" 단언을 뺐다)
- [x] `CLAUDE.md` · README · `.env.example` · `application.yml`의 주석

## 프론트 — admin-frontend-v2 (PR #159)
- [x] 알림 화면의 안내 문구(`alert.listHint`)에 한 문장 — 다섯 언어
- [x] 보존 정책 목에 `ops_alert` 줄
- [x] README · `CLAUDE.md`

## 하지 않는 것 · 알려진 한계
- 보존 일수를 바꾸는 관리자 쓰기는 없다(다른 줄과 같다 — 마이그레이션으로만).
- `XS_ALERT_LOOKBACK_HOURS`의 상한(720)과 하한 31일은 코드로 묶여 있지 않다 — 상한을 올리려면 하한도 함께 올린다(백엔드 `CLAUDE.md`에 적었다).
- 지운 알림은 남기지 않는다(`archive = NONE`). 확인 표시의 기록은 감사 로그에 남는다.

## 세션 로그
- 2026-12-21 백엔드 `gradle build -PintegrationTests=true` 통과(로컬 Docker) — `RowRetentionIT` 7 · `AlertIT` 6 · `RowRetentionServiceTest` 5 · `RowRetentionJobTest` 6 · `MigrationIT` 1.
- 2026-12-21 프론트 `format:check` · `typecheck` · `lint` · `test`(412 파일 · 3,077건 전부 통과 — 0124 때 다시 돌리지 않았던 전체 테스트를 여기서 돌렸다) · `build`.
- 2026-12-21 실제 앱(워커 jar + 로컬 PG · 0123의 확인 때 남은 여덟 줄): V0062 적용 → 정책 줄 `ops_alert retain=90 min=31` · 인덱스 · 앱 계정의 DELETE 확인. 알림 네 줄의 적힌 시각을 100일(확인됨) · 95일 · 91일 · 89일 전으로 돌리고 워커를 띄웠다(보존 잡 5초 간격) — 90일이 넘은 셋만 지워지고 89일 줄과 나머지 넷은 그대로, 로그 `row retention: deleted 3 row(s) from ops_alert older than 90 day(s)` 한 줄, ERROR 0.
- 확인하지 않은 것: 그 확인은 알림 잡을 끄고 했다(`XS_ALERT_ENABLED=false` — 손으로 시각만 옛날로 돌린 줄이라 원본 사건이 아직 훑는 구간 안에 있어 켜 두면 다시 적힌다). 실제로 90일이 흐른 뒤의 동작 · 알림이 아주 많을 때의 삭제 시간 · 워커 둘이 함께 지우는 경우는 통합 테스트(잠긴 줄 건너뛰기)까지만 봤다. 화면의 새 문구와 보존 정책 화면의 새 줄은 브라우저로 열어 보지 않았다(테스트와 빌드만).
