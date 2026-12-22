# 0146 — 운영 알림의 임계를 관리자가 정한다

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0123 · 0124(운영 알림 — "웹훅 설정과 임계의 관리자 쓰기"를 남겼다) · 0126(노출액 급증 알림)

## 무엇을 · 왜
노출액 알림의 임계 셋(한도 대비 경고 · 즉시의 비율 · 전날 대비 급증의 배수)은 워커의 환경 변수(`XS_ALERT_EXPOSURE_*`)였다 — 바꾸려면 워커를 다시 띄워야 했고 지금 값이 무엇인지 화면에서 알 수 없었다. 그 셋을 관리자가 읽고 정하게 한다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 다시 청해, 남겨 둔 "알림 웹훅 · 임계의 관리자 쓰기" 가운데 **결정이 필요 없는 절반만** 했다. **가장 좁게** 정했다.
- **임계 셋만이다. 웹훅 주소는 하지 않았다** — 주소 자체가 비밀 값이라 어디에 어떻게 둘지(DB에 암호화 · 환경 변수 그대로)가 사용자 결정이다. 훑는 구간 · 간격 · 웹훅 묶음 크기도 환경 변수 그대로다(운영 값이 아니라 배포 값이다).
- **한 줄뿐인 표**(`ops_alert_setting` · V0070). 이력 표를 두지 않았다 — 앞 · 뒤 값과 사유는 감사 로그에 남는다.
- **줄이 없으면 워커의 환경 변수 값이 쓰인다**(지금까지와 같다 — 마이그레이션이 줄을 넣지 않는다). 한 번 정하면 그 값이 쓰이고 환경 변수는 쓰이지 않는다.
- **환경 변수 값으로 되돌리는 API는 없다**(같은 값을 다시 넣으면 된다 · 꼭 되돌리려면 DB에서 그 줄을 지운다 — 앱 계정은 지우지 못한다).
- **관리자 API는 워커의 환경 변수 값을 모른다** — 정한 적이 없으면 값을 null로 주고, 화면은 기본값(0.8 · 1.2 · 3)만 안내한다.
- 세 값을 **통째로** 받는다(값끼리의 규칙이 있어 하나씩 받으면 중간 상태가 생긴다). 십진 문자열 · `numeric(8,4)`.
- 권한: 읽기는 알림을 보는 `ALERT_READ`(플랫폼 역할 셋) · 쓰기는 이미 있는 `CONFIG_WRITE`(`SUPER`만) — 새 권한 코드를 만들지 않았다.
- 화면은 새 주소 없이 알림 화면(`/report/alert`)의 표 위 구역이다. 값은 서버 글자 그대로("한도의 0.8배") — 백분율로 바꾸지 않는다.
- 에이전트 세션에는 열지 않았다.

## 계약 변경 (`openapi/admin-api.json` · 157줄이 늘고 지운 줄 없음)
- `GET /admin/alert-settings`(`getAlertSetting` · `ALERT_READ`) → `AlertSetting` — `exposureWarningRate?` · `exposureCriticalRate?` · `exposureSurgeRate?`(십진 문자열 · 정한 적이 없으면 전부 null) · `updatedAt?` · `updatedBy?` · `updatedByLoginId?`.
- `PUT /admin/alert-settings`(`setAlertSetting` · `CONFIG_WRITE`) — 본문 `SetAlertSettingRequest`(세 값 — `^\d{1,4}(\.\d{1,4})?$` · `reason` 필수 1~500자) → 바뀐 `AlertSetting`.
  - 400 + 10013: 모양 · 값끼리 맞지 않는다(경고 0 이하 · 즉시 < 경고 · 급증 1 이하).
  - 422 `ALERT_SETTING_UNCHANGED`: 지금 값과 같다.
  - 감사 대상 `ops_alert_setting` · 대상 ID 없음 · 앞 · 뒤 상태에 세 값.

## 동작
- 워커의 `AlertScanService`가 **훑을 때마다**(1분) 그 줄을 읽는다 — 있으면 그 값, 없거나 읽지 못하면 환경 변수 값(읽지 못한 것은 ERROR 한 줄 · 다른 신호는 계속 훑는다).
- **이미 적힌 알림은 바뀌지 않는다.** 임계를 낮추면 훑는 구간(기본 72시간) 안의 지난 노출액 기록 가운데 새로 걸리는 것이 다음 훑기에서 알림이 된다 — 경고로 이미 적힌 기록이 즉시의 기준에도 걸리게 되면 즉시 알림이 한 줄 더 적힌다(종류가 달라 다른 사건이다). 올리면 아무 일도 없다(적힌 알림은 남는다).
- 워커의 시작 때 환경 변수 값의 검사는 그대로다(틀리면 뜨지 않는다). 표의 CHECK도 같은 규칙이다.

## 백엔드 — xgs-api-v2 (PR #151)
- V0070 `ops_alert_setting`(한 줄 — `setting_id = 1` · 값 셋 · `updated_by` · `updated_at` · CHECK 셋) · 앱 계정은 SELECT · INSERT · UPDATE.
- `domain/alert`: `AlertSetting` · `AlertSettingChange` · `AlertSettingRepository`(`find` · `save` — upsert) · `AlertSettingService`(`find` · `set`) · `AlertScanService`가 그 줄을 읽는다.
- `AlertSettingController`(`/admin/alert-settings`) · DTO `AlertSettingView`(스키마 이름 `AlertSetting`) · `SetAlertSettingRequest`.
- 테스트: `AlertSettingsTest`(+2 — 훑기가 정한 값을 쓰고 없거나 읽지 못하면 설정 값 · 정하기의 규칙) · `AlertSettingApiTest`(새 파일 · 5) · `AlertIT`(+1 — 낮춘 임계가 다음 훑기에서 지난 기록 둘을 새로 알린다 · 줄은 하나 · 앱 계정은 지우지 못한다 · 표의 CHECK) · `MigrationIT`(표 74).

## 프론트 — admin-frontend-v2 (PR #182)
- `features/alerts`: `schema.ts`(`AlertSetting` · `SetAlertSettingRequest` · `ALERT_SETTING_WRITE_PERMISSION`) · `api.ts`(`setting` · `setSetting`) · `queries.ts`(`useAlertSetting` · `useSetAlertSetting` — 응답으로 캐시를 갈아 끼운다) · `write-error.ts`(규칙 `ALERT_SETTING_UNCHANGED` · 폼 — 모양만) · `components/alert-setting-panel.tsx` · `alert-setting-dialog.tsx`.
- 페이지(`/report/alert`)가 표 위에 구역을 그린다(표 컴포넌트는 그대로).
- 목: `alertDb.setting` · `setSetting`(백엔드와 같은 규칙 · 값만 바뀐다) · `app/api/alert-settings`(GET · PUT).
- 다섯 사전: `alert.setting.*` · `alert.errors.rules.ALERT_SETTING_UNCHANGED` · 머리말(`alert.intro`)의 "80% · 120%"를 고정값처럼 적던 문구를 고쳤다.
- 테스트: `alert-setting-panel.test.tsx`(새 파일 · 6) · `api.test.ts` · `write-error.test.ts` · `mock-db.test.ts`에 덧붙임.

## 확인한 것
- 백엔드: Docker의 `gradle updateOpenApi build -PintegrationTests=true` 통과 — `AlertIT` 7 · `AlertSettingsTest` 6 · `AlertSettingApiTest` 5 · `AlertApiTest` 6 · `ContractConformanceTest` 2 · `MigrationIT` 1 · `AlertJobTest` 3(실패 0). 처음 빌드는 둘이 실패했다(테스트의 unchecked 경고 · `MigrationIT`의 표 수 73 → 74) — 고쳐 통과.
- 프론트: `format:check` · `typecheck` · `lint` 통과 · `pnpm test` 424 파일 / 3,183 테스트 통과.
- **실제 앱**(로컬 DB에 V0070 적용 · 관리자 API를 jar로): 정한 적 없음 → 값 전부 null · 정하기 200(값은 뒤쪽 0 없는 글자 · 정한 사람 · 시각) · 같은 멱등 키 → 같은 응답 · 새 키로 같은 값 → 422 `ALERT_SETTING_UNCHANGED` · 즉시 < 경고 · 급증 1 · JSON number · 사유 없음 → 400 + 10013 · 다시 정해도 줄은 하나 · `OPERATOR`는 읽기 200 · 쓰기 403 + 10003 · 감사 로그에 사유와 앞 · 뒤 값 · 오류 로그 0줄. 확인이 남긴 줄(임계 · 감사 로그 · 로그인 이력)은 지웠다 — 로컬 DB의 임계는 다시 "정한 적 없음"이다.

## 확인하지 못한 것
- **브라우저의 화면**(구역 · 대화상자 — 컴포넌트 테스트까지다).
- **실제 워커가 정한 값으로 훑는 것**(워커를 띄우지 않았다 — `AlertIT`가 같은 서비스 · 같은 SQL을 실제 PostgreSQL에서 본 것까지다).
- 한국어 밖 네 언어의 문구(기계적으로 옮겼다).

## 남긴 것
- **웹훅 주소의 관리자 쓰기**(사용자 결정 — 저장 방식) · 웹훅 다시 보내기.
- 환경 변수 값으로 되돌리는 API · 임계의 이력 화면(감사 로그에는 있다) · 훑는 구간과 간격의 쓰기.
- 에이전트별 · 마스터별 임계 · 다른 신호(콜백 실패 · 거래 오류)의 임계.
- 워커의 환경 변수 값을 화면에 보여 주기(관리자 API가 워커의 설정을 모른다).

## 뒤에 한 확인 (2026-12-22)
- **워커**: 실제 워커 jar를 로컬 DB에 붙여 띄우고 한도의 50%인 노출액 기록 하나를 넣었다 — 줄이 없을 때(환경 변수 0.8)는 알림이 없고, 경고를 0.4로 정하자 워커를 다시 띄우지 않고도 다음 훑기에서 `EXPOSURE_WARNING`이 적혔으며, 즉시를 0.45로 낮추자 `EXPOSURE_CRITICAL`이 더 적혔다. 넣은 줄은 지웠다.
- **화면(브라우저)**: 일부만 봤다 — 끝까지 다시 보지 않았다.
