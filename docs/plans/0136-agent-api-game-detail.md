# 0136 — 에이전트 API의 게임 한 건 조회

상태: done (2026-12-22) · 담당: 백엔드 @minjongi · 앞선 계획서: 0129(카탈로그 조회 — "게임 한 건 조회는 없다")

## 무엇을 · 왜
에이전트가 게임 하나의 지금 사정(실행할 수 있는가 · 게임사가 점검 중인가 · 어느 통화로 열 수 있는가)을 알려면 게임 목록을 쪽마다 받아 찾거나 게임사 목록과 맞춰 봐야 한다. 실행 버튼을 그리기 직전에 게임 ID 하나로 물을 수 있는 조회를 둔다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 남은 작은 것 가운데 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **주소는 `GET /api/v1/game?gameId=`다.** 레거시 v1은 값을 쿼리로 받는다(실행 URL `GET /api/v1/game/launch?gameId=`). **레거시에 이 조회가 있었는지 · 그 주소와 필드 이름은 레포에 매뉴얼 원문이 없어 확인하지 못했다** — 레거시 에이전트를 옮기기 전에 원문과 맞춰 본다(0128 · 0129 · 0132와 같은 처지).
- 응답은 게임 목록의 한 줄(이름 그대로)에 그 게임의 게임사 쪽 사정 넷을 붙인다 — `providerName` · `providerStatus` · `maintenanceEndDate?` · `currencies`. 게임사 목록의 이름을 따랐다.
- **`enabled`는 게임 목록의 그 줄과 같은 값이다**(같은 식). 꺼진 게임도 200으로 답한다 — 목록과 같다.
- **목록에 나오지 않는 게임 ID는 403 + 10008이다**(없는 게임 · 공개되지 않은 게임사의 게임). 실행 URL이 없는 게임에 하는 답과 같다 — 새 오류 코드도 404도 쓰지 않았다.
- 왜 실행할 수 없는지(게임 스위치인지 · 에이전트별 OFF인지 · 할당인지)는 가르지 않는다 — 끈 사유는 운영자의 것이고, 게임사의 상태만 따로 준다.
- 금액이 없어 "이름 붙은 number 예외"는 늘지 않는다.

## 계약 변경 (`openapi/agent-api.json`)
- `getGame` `GET /api/v1/game` — 쿼리 `gameId`(필수 · `[A-Za-z0-9_.-]{1,100}`) → `{"status":200,"data":{gameId, gameTitle, providerCode, providerName, gameCategory, gameType?, enabled, providerStatus, maintenanceEndDate?, currencies[]}}` · 400 + 10013 · 401 + 10002 · 403 + 10008.

## 백엔드 — xgs-api-v2 (PR #142)
- [x] `AgentCatalogService.game` · `AgentCatalogRepository.findGame`(PK 탐침 · 새 인덱스 없음) · `AgentCatalog.GameDetail` · `GameController.game` · `GameResponse`
- [x] 테스트: `AgentCatalogServiceTest` +1 · `AgentCatalogIT` +2(한 건의 `enabled`가 목록의 줄과 같다 — 두 에이전트 · 일곱 게임) · `CatalogApiTest` +2
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #168)
- [x] `pnpm api:sync` — 에이전트 API 스냅샷의 사본만 바뀐다(API 문서 화면 `/api-docs`가 그 사본을 그린다 · 코드 변경 없음)

## 완료 조건
- [x] 한 건의 `enabled`가 같은 에이전트의 목록 줄과 같다
- [x] 목록에 없는 게임 ID는 10008 · 모양이 틀리면 10013
- [x] 실제 앱에서 키로 불러 본다

## 하지 않는 것 · 알려진 한계
- 번역된 이름 · 썸네일 · 변형(RTP · SKIN)별 정보 · 베팅라인은 싣지 않는다(베팅라인은 `GET /api/v1/game/limits`).
- `enabled`가 true여도 통화 · 변형 · 잔액에 따라 실행이 거절될 수 있다(목록과 같다).
- 여러 게임 ID를 한 번에 묻는 길은 없다.

## 세션 로그
- 2026-12-22 백엔드 PR #142 · 프론트 PR #168(스냅샷 사본만). `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker — 1,485건 · 실패 0). 프론트 `format:check` · `typecheck` · `lint` · `test`(421 파일 · 3,149건).
- 2026-12-22 실제 앱(에이전트 API jar · 로컬 PG · 개발 시드 · 에이전트 1의 키): 켜진 게임 → `enabled true` + 통화 셋 / 꺼진 게임 · 점검 중인 게임사의 게임(`providerStatus MAINTENANCE` + 예정 종료) · 할당되지 않은 게임사의 게임 → 200 + `enabled false` / 없는 ID · 대소문자가 다른 ID → 403 + 10008 / 틀린 모양 · 없는 `gameId` → 400 + 10013 / 키 없음 → 401 + 10002. 일곱 게임의 `enabled`가 같은 키의 게임 목록과 같았다.
- 보지 않은 것: 다른 에이전트의 키(로컬에서 허용 IP에 걸린다 — 통합 테스트로만) · 공개되지 않은 게임사의 게임(시드에 없다 — 통합 테스트로만) · API 문서 화면에 새 오퍼레이션이 그려지는지(브라우저로 열지 않았다) · **레거시 매뉴얼 원문과의 대조**(원문이 레포에 없다).
