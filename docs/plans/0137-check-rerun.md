# 0137 — 점검 다시 돌리기

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0009(일일 원장 점검) · 0042(집계 대조 점검) · 0043 · 0044(점검 결과 조회 · 화면)

## 무엇을 · 왜
두 점검(일일 원장 점검 · 집계 대조 점검)은 워커가 하루에 한 번 돌린다. 놓친 날을 보거나 고친 뒤 · 재집계한 뒤에 다시 확인하려면 워커를 `XS_LEDGER_CHECK_DATE` · `XS_AGG_CHECK_DATE`와 함께 다시 띄워야 했다 — 운영자가 할 수 없는 일이다. 점검 결과 화면에서 지난 날 하나를 한 번 더 돌린다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 정할 것이 남은 후보 셋(보존 정책 행 · 재집계와 점검 다시 돌리기 · 알림 설정의 쓰기) 가운데 **데이터를 지우지도 고치지도 않는 이것만** 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **점검만이다 — 재집계의 관리자 쓰기는 하지 않았다.** 점검은 읽고 적을 뿐이지만 재집계는 버킷을 지우고 다시 쌓는다(리포트 · 정산서의 숫자가 달라질 수 있다). 그것은 누구에게 열지 · 기간을 얼마까지 받을지를 정해 주어야 한다.
- **권한은 새 코드 `RECON_RUN`이고 `SUPER` · `OPERATOR`에게 준다**(V0066). 조회(`RECON_READ` — `VIEWER`까지)와 나눴다.
- **호출 안에서 돈다**(비동기 큐를 두지 않았다). 응답은 끝난 실행이다. 로컬의 작은 원장에서는 2초쯤이었고, 큰 원장에서 얼마나 걸리는지는 재지 않았다.
- **점검이 실패하거나 견주지 못해도 201이다** — 그 실행의 상태가 `FAILED` · `SKIPPED`다(실행은 만들어졌다).
- 날은 끝난 UTC 하루여야 하고(오늘은 안 된다) **92일 전까지**다(일별 리포트의 기간 상한과 같은 수).
- 한 번에 날 하나다. 같은 날을 동시에 여러 번 돌리는 것은 막지 않았다(읽기뿐이라 무해하다).
- 에이전트 세션에는 열지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `runLedgerCheck` `POST /admin/ledger-checks` · `runAggregationCheck` `POST /admin/aggregation-checks` — 권한 `RECON_RUN` · 본문 `CheckRunRequest{date, reason}` → 201 `LedgerCheckRunSummary` | `AggregationCheckRunSummary` · 422 `CHECK_DATE_NOT_FINISHED` · `CHECK_DATE_TOO_OLD`.

## 백엔드 — xgs-api-v2 (PR #143)
- [x] `domain/check/CheckRunService`(워커와 같은 `LedgerCheckService.run` · `AggregationCheckService.run`을 부른다) · `CheckController.runLedger` · `runAggregation` · `CheckRunRequest` · V0066
- [x] 감사 로그: 대상 종류 `ledger_check_run` | `agg_check_run` · 대상 ID = 새 실행 · 뒤 상태에 결과
- [x] 테스트: `CheckRunServiceTest` · `CheckRunApiTest` · `MigrationIT`
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #170)
- [x] `pnpm api:sync` · `features/checks`: `checksApi.run` · `useRunCheck` · `write-error.ts` · `CheckRunDialog`
- [x] 실행 목록의 "점검 다시 돌리기" · 실행 한 건의 "이 날 다시 점검"(그 날짜로 채운다) — `RECON_RUN`이 있을 때만 · 끝나면 새 실행의 상세로
- [x] 목 API의 `POST` 둘(같은 규칙 — 목의 점검은 언제나 "이상 없음") · 사전 다섯 · 테스트 · README

## 완료 조건
- [x] 지난 날을 다시 돌리면 실행이 하나 더 쌓이고 그 결과가 응답 · 화면에 서버 값 그대로 나온다
- [x] 끝나지 않은 날 · 92일보다 앞선 날은 거절된다
- [x] 화면에서 돌리고 새 실행의 상세로 간다

## 하지 않는 것 · 알려진 한계
- **재집계의 관리자 쓰기는 없다**(여전히 워커의 `XS_AGG_REBUILD_FROM` · `_TO`).
- 원장이 큰 날은 호출이 프록시의 시간 제한을 넘을 수 있다 — 점검은 끝까지 돌고 실행은 목록에 남지만 응답을 못 받는다(화면은 "돌았는지 실행 목록에서 확인하세요"로 안내한다).
- 어긋나거나 실패한 실행은 다시 돌릴 때마다 운영 알림이 한 줄 더 생긴다(날마다 도는 점검과 같은 규칙).
- 여러 날을 한 번에 · 예약 · 도는 중인 실행의 취소는 없다.

## 세션 로그
- 2026-12-22 백엔드 PR #143 · 프론트 PR #170. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker — 1,493건 · 실패 0). 프론트 `format:check` · `typecheck` · `lint` · `test`(423 파일 · 3,165건).
- 2026-12-22 실제 앱(관리자 API jar · 로컬 PG · V0066 적용): 원장 점검 어제 → 201 `CLEAN`(검사한 줄 23) / 같은 멱등 키로 다시 → 같은 실행(다시 돌지 않았다) / 집계 대조 점검 어제 → 201 `SKIPPED`(집계가 덜 된 날 — 까닭이 `note`에) / 오늘 → 422 `CHECK_DATE_NOT_FINISHED` / 93일 전 → 422 `CHECK_DATE_TOO_OLD` / 없는 날짜 · 사유 없음 → 400 + 10013 / `OPERATOR` 계정 → 201 / 감사 로그의 대상 · 뒤 상태.
- 2026-12-22 브라우저(프론트 백엔드 모드 · 운영자 계정): 원장 점검에서 오늘을 넣으면 규칙의 문구(대화상자 그대로) → 어제로 돌리면 "실행 #35 — 이상 없음" + 상세로 이동 → 상세의 "이 날 다시 점검"이 그 날짜로 채워져 열림 → 집계 대조 점검의 어제 → 건너뜀으로 끝난 실행 #18의 상세로 이동.
- 보지 않은 것: `DIFF`로 끝나는 다시 돌리기와 그 알림(로컬에 그런 날이 없었다) · `RECON_READ`만 있는 계정의 403과 화면(로컬에 그런 계정이 없다 — 테스트로만) · 큰 원장에서 걸리는 시간 · 목 모드의 화면 · 한국어 밖의 네 언어.
- 로컬 DB: V0066을 올렸고, 확인에서 돌린 실행(원장 점검 #34 · #35 · 집계 대조 점검 #16–#18)과 감사 로그 줄이 남았다. 로컬의 "오늘"은 컨테이너 시계 기준 2026-12-21(UTC)이었다.
