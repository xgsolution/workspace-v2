# 0134 — 새 알림 배지 (확인 전인 운영 알림의 수)

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R6 · 앞선 계획서: 0123 · 0124(운영 알림 — "새 알림 배지는 없다") · 0125(알림의 보존)

## 무엇을 · 왜
운영 알림(0123)은 관리자 사이트의 `/report/alert` 화면을 열어야 보인다 — 웹훅을 쓰지 않는 운영자는 그 화면을 일부러 열지 않으면 점검이 어긋났는지 · 콜백이 끝내 실패했는지를 모른다. 어느 화면에 있든 **확인 전인 알림이 몇 건인지**를 헤더의 종과 메뉴의 "알림" 줄에 적는다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 남은 작은 것 가운데 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **"새 알림" = 확인 전인 알림이다.** 사람마다의 "읽음"을 따로 두지 않았다 — 확인(`SUPER`만)이 곧 읽음이고 수는 모두에게 같다. 그래서 확인 권한이 없는 `OPERATOR` · `VIEWER`의 배지는 `SUPER`가 확인하기 전에는 줄지 않는다.
- **수는 서버가 센다**: 새 조회 `GET /admin/alerts/open-count` → `openCount`(확인 전 전부) · `criticalCount`(그 가운데 `CRITICAL`). 권한은 목록과 같은 `ALERT_READ` — 새 권한 · 마이그레이션 · 새 인덱스 없음.
- **주기로 되풀이해 부르지 않는다.** 관리자 API의 조회는 호출마다 감사 로그 한 줄이라, 화면을 옮기거나 창으로 돌아왔을 때 받은 지 1분이 지났으면 다시 받는다(가만히 띄워 둔 화면의 수는 그대로다). 확인 처리를 하면 바로 다시 받는다.
- **자리는 둘이다**: 헤더의 종(자리만 있던 것 — 알림 화면을 열 수 있는 사람에게는 "확인 전만 보는 알림 화면"으로 가는 링크가 된다)과 사이드바의 "알림" 줄. 조회는 하나를 함께 쓴다.
- **색은 서버 값으로만 고른다** — `criticalCount`가 0보다 크면 즉시(빨강), 아니면 경고. 99를 넘는 수는 "99+"로 자리만 줄인다. 0이면 그리지 않는다.
- 에이전트 세션 · 알림 화면을 열 수 없는 계정에는 그리지 않고 수를 묻지도 않는다(종은 예전의 빈 자리 그대로).
- 수의 상한을 두지 않았다(알림은 90일 뒤에 지워지고 확인 전인 줄만 부분 인덱스로 읽는다).

## 계약 변경 (`openapi/admin-api.json`)
- `countOpenAlerts` `GET /admin/alerts/open-count` — 권한 `ALERT_READ` · 조건 없음 → `AlertOpenCount{openCount, criticalCount}`.

## 백엔드 — xgs-api-v2 (PR #140)
- [x] `AlertRepository.countOpen`(한 문장 · `ops_alert_open_ix`) · `AlertService.openCounts` · `AlertOpenCounts` · `AlertController.openCount` · `AlertOpenCount`
- [x] 테스트: `AlertApiTest` +1 · `AlertIT`(목록의 확인 전 줄과 같은 수 · 확인하면 준다 — 앱 계정)
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #167)
- [x] `pnpm api:sync` · `features/alerts`: `alertApi.openCount` · `useAlertOpenCount` · `AlertCountBadge` · 목(`app/api/alerts/open-count` · `alertDb.openCount`)
- [x] 헤더의 종(`components/layout/notifications.tsx`) · 사이드바의 "알림" 줄 · 사전 다섯
- [x] 테스트 · README

## 완료 조건
- [x] 수가 목록의 `state=OPEN` · `state=OPEN&severity=CRITICAL`과 같다
- [x] 화면에서 종과 메뉴에 수가 보이고, 확인하면 준다
- [x] 권한이 없는 계정 · 에이전트 세션에는 그리지 않고 부르지 않는다

## 하지 않는 것 · 알려진 한계
- 사람마다의 읽음 표시 · 소리 · 브라우저 알림 · 종을 눌렀을 때의 미리 보기 목록은 없다.
- 실시간이 아니다 — 가만히 띄워 둔 화면의 수는 화면을 옮기거나 창으로 돌아올 때까지 그대로다.
- 이 조회도 감사 로그에 남는다(사람마다 많아야 1분에 한 줄).
- 종류 · 에이전트로 나눈 수는 없다.
- 줄이 쌓인 표에서 수를 세는 문장이 부분 인덱스를 고르는지 · 걸리는 시간은 재지 않았다(로컬의 9줄에서는 순차 탐색).

## 세션 로그
- 2026-12-21 백엔드 PR #140 · 프론트 PR #167. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker — 1,472건 · 실패 0) · 프론트 `format:check` · `typecheck` · `lint` · `test`(420 파일 · 3,138건 — 처음에는 목 라우트의 가드 표와 README의 테스트 표에 새 파일이 빠져 두 테스트가 실패했고 더했다).
- 2026-12-21 실제 앱(관리자 API jar · 로컬 PG — 알림 9줄 · 확인 전 7 · 그 가운데 `CRITICAL` 3): `{"openCount":7,"criticalCount":3}` · 같은 세션의 목록 `state=OPEN`이 7줄(즉시 3) · `VIEWER` 계정도 200 · 세션 없음 401.
- 2026-12-21 브라우저(프론트 백엔드 모드 · 운영자 계정): 종의 배지 "7"(빨강 · "확인 전 알림 7건 · 즉시 3건") → 종을 누르면 `/report/alert?state=OPEN`(7줄) · 사이드바의 "알림" 줄에도 "7" → 한 건을 확인하면 두 배지가 "6".
- 보지 않은 것: 경고만 있을 때의 색 · 0건일 때 · 권한이 없는 계정 · 에이전트 세션의 실제 화면(모두 단위 테스트로만) · 받은 지 1분 뒤 화면을 옮겼을 때의 다시 받기 · 목 모드의 실제 화면 · 한국어 밖의 네 언어.
- 로컬 DB: 브라우저 확인에서 확인 처리한 알림 #3은 확인 전으로 되돌렸다(소유자 계정의 UPDATE). 감사 로그 줄은 남았다.
