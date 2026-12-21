# 0129 — 에이전트 API의 카탈로그 조회 (게임사 목록 · 게임 목록 · 베팅라인)

상태: done (2026-12-21) · 담당: 백엔드 @minjongi · 로드맵 R5 · 앞선 계획서: 0022(실행 URL — `gameId` · `limit`을 받는 쪽) · 0128(거래 이력 — 같은 레거시 틀) · 참조 `docs/reference/api-analysis.md`

## 무엇을 · 왜
에이전트는 실행 URL(`/api/v1/game/launch`)에 `gameId`와 `limit`(베팅라인)을 넣는다. V2에는 그 값을 받는 API가 없었다 — 게임 ID와 베팅라인 코드를 사람이 따로 건네야 했다. 레거시의 세 조회를 더한다.

## 사용자 결정 (2026-12-21)
1. **주소는 레거시의 것이다** — 게임사 목록 `GET /api/v1/game/providers` · 게임 목록 `GET /api/v1/games`(작업 중에 사용자가 알려 준 주소 — 처음 지은 `/provider/list` · `/game/list`를 머지 전에 바꿨다). 베팅라인은 분석 문서의 `GET /api/v1/game/limits`.

## 내가 정한 것 (묻지 않았다)
작업을 고르는 질문을 사용자가 닫고 "이어서 진행"을 청해, 앞서 추천으로 적었던 안으로 정했다. 레포에 레거시 매뉴얼 원문이 없어 **응답의 필드 이름과 게임 목록의 파라미터는 실제 레거시와 다를 수 있다** — 레거시 에이전트를 옮기기 전에 원문과 맞춰 본다.
- **이 작업을 다음으로 골랐다**(다른 후보: 게임 세션 강제 종료 · 에이전트 일괄 비활성).
- **목록은 전부 싣고 실행 가능 여부는 줄의 `enabled`로 알린다** — 꺼진 게임 · 점검 중인 게임사를 목록에서 빼지 않는다(에이전트의 화면이 "점검 중"으로 보여 줄 수 있게). 싣는 것은 공개된 게임사(`is_public`)의 것뿐이다.
- **`enabled`의 뜻**: 게임사 = 그 에이전트의 월렛에 켜진 채 할당 ∧ 운영 중 · 게임 = 그것 ∧ 게임의 전체 스위치 ∧ 게임사가 준 실행 가능 ∧ 에이전트별 OFF가 아님. 실행 URL의 판정과 같은 조건이다. 통화 · 변형 · 잔액처럼 실행할 때에만 아는 것은 들어 있지 않다(true여도 실행이 거절될 수 있다).
- **응답의 틀과 이름**: `{"status":200,"data":{…}}` · `data.providers[]` / `data.page` · `perPage` · `totalCount` · `games[]` / `data.limits[]`. 게임의 필드 이름은 거래 이력(0128)과 맞췄다(`gameTitle` · `gameCategory` · `gameType`).
- **게임 목록의 파라미터**: `providerCode` · `gameCategory`(전체 일치) · `page` · `perPage`(1~5000 · 기본 100).
- **베팅라인의 금액(`minBet` · `maxBet`)은 JSON number · 에이전트 표현이다** — 에이전트 API의 다른 금액(포인트 · 거래 이력)과 맞췄다. "십진 문자열" 규칙의 이름 붙은 예외가 둘 늘었다.
- 맞는 것이 없는 조건(모르는 게임사 · 통화)은 오류가 아니라 빈 목록이다.
- 이름은 영어 기본 표시명만 싣는다(번역 `name_i18n`은 싣지 않았다).

## 계약 변경 (`openapi/agent-api.json`)
- `listProviders` `GET /api/v1/game/providers` → `ProviderListResponse` → `ProviderListEntry`(`providerCode` · `providerName` · `status` `ACTIVE|MAINTENANCE|DISABLED` · `maintenanceEndDate?` · `gameCategories[]` · `currencies[]` · `enabled`).
- `listGames` `GET /api/v1/games` — 쿼리 `providerCode?` · `gameCategory?` · `page?` · `perPage?` → `GameListResponse` → `GameListEntry`(`gameId` · `gameTitle` · `providerCode` · `gameCategory` · `gameType?` · `enabled`).
- `listGameLimits` `GET /api/v1/game/limits` — 쿼리 `providerCode?` · `currency?` → `GameLimitsResponse` → `GameLimitEntry`(`providerCode` · `currency` · `limitCode` · `minBet?` · `maxBet?` — number).
- 오류: 400 + 10013(모양 · 쪽의 범위) · 401 + 10002. 두 모드 공통 · 멱등 키 없음(조회).

## 백엔드 — xgs-api-v2
- [x] `domain/provider`: `AgentCatalogService` · `AgentCatalogRepository` · `AgentCatalog`(줄의 record)
- [x] `app-agent-api`: `ProviderController.list` · `GameController.list` · `limits` · DTO 셋
- [x] 마이그레이션 · 새 인덱스 없음(게임사 · 게임 · 베팅라인은 작은 표다 — 게임 목록은 `game_provider_category_ix`나 순차 탐색)
- [x] 테스트: `AgentCatalogServiceTest` 3 · `AgentCatalogIT` 6 · `CatalogApiTest` 6 · 계약 테스트
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` — 에이전트 API 스냅샷의 사본. API 문서 화면이 그대로 그린다(코드 변경 없음)

## 하지 않는 것 · 알려진 한계
- `enabled`의 조건과 실행 URL의 판정은 쿼리가 따로다 — 한쪽만 바꾸면 목록이 실행과 다른 말을 한다(백엔드 `CLAUDE.md`에 적었다).
- 번역된 이름 · 썸네일 · 변형(RTP · SKIN)별 정보 · 게임 한 건 조회 · 에이전트가 고른 기본 베팅라인(레거시의 "에이전트 설정 → 게임 기본값")은 없다.
- 게임 수가 설계 규모(수천~수만)일 때의 응답 시간은 재지 않았다(로컬은 게임 7개).
- 거래 상세 · 미완료 라운드 조회는 여전히 없다.

## 세션 로그
- 2026-12-21 백엔드 PR #135 · 프론트 동기화 PR #162. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker).
- 2026-12-21 실제 앱(에이전트 API jar · 로컬 PG · 개발 시드의 에이전트 1): 세 조회의 응답 · 게임 7건 = DB · 틀린 분류와 쪽 크기 400 + 10013 · 키 없음 401 + 10002 · 옛 주소(`/provider/list` · `/game/list`)는 없다.
- 2026-12-21 기준 실행기를 켜고 일곱 게임을 실제로 실행해 `enabled`와 견줬다 — true인 둘(fish · fruits) 200 · false인 다섯 10008(할당되지 않은 게임사 · 꺼진 게임 · 실행할 수 없는 게임) · 10011(점검). 주소를 바꾸기 전의 빌드에서 본 것이다(그 뒤 바뀐 것은 주소뿐).
- 보지 않은 것: 비율이 1이 아닌 통화의 베팅라인을 실제 앱에서(통합 테스트가 본다) · 게임이 많을 때의 응답 시간 · 브라우저의 API 문서 화면.
- 2026-12-21 프론트 `format:check` · `typecheck` · `lint` · `test`(416 파일 · 3,100건).
