# 0135 — 여러 게임 한 번에 켜고 끄기

상태: done (2026-12-21) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0056 · 0057(게임 ON/OFF — "여러 게임 한 번에는 없다")

## 무엇을 · 왜
게임의 운영 스위치(0056)는 한 건씩만 바뀐다. 게임사가 여러 게임을 한꺼번에 내리거나 심의로 한 묶음을 멈춰야 할 때 운영자가 줄마다 대화상자를 열고 같은 사유를 되풀이해 적는다. 게임 목록에서 줄을 골라 **한 번에** 끄고 켠다.

## 내가 정한 것 (묻지 않았다)
"다음 작업 이어서 진행"을 청해, 남은 작은 것 가운데 이것을 골랐고 아래도 추천안으로 정했다. 바꾸려면 알려 주면 된다.
- **고른 게임 ID를 받는다**(조건 — 게임사 · 분류 — 으로 "전부"가 아니다). 한 번에 1~200개 — 목록의 쪽 크기(최대 100)의 두 쪽이다.
- **전부 되거나 아무것도 안 된다.** 모르는 게임이 하나라도 섞였으면 아무것도 바꾸지 않는다(422 `GAME_BULK_UNKNOWN_GAME` — 404가 아니다: 주소가 아니라 본문의 값이다).
- **이미 그 값인 게임은 건드리지 않고 넘어간다**(꺼져 있던 게임의 끈 사유 · 시각을 덮지 않는다) — 그 수를 응답에 싣는다. 바꿀 것이 하나도 없을 때만 거절한다(422 `GAME_BULK_UNCHANGED`). 서브트리 일괄 비활성(0131)과 같은 규칙이다.
- 권한은 한 건과 같은 `CONFIG_WRITE`(`SUPER`만) · 사유 필수 · 끄면 바뀐 게임 모두에 같은 사유 · 같은 시각.
- 감사 로그는 **한 줄**이다(앞 상태에 바뀐 게임마다의 앞 값 · 뒤 상태에 바뀐 게임 ID 전부). 응답에는 수만 싣는다.
- 화면은 고른 게임이 지금 켜져 있는지 **가리지 않는다** — 끄기 · 켜기 두 버튼을 다 주고 고른 ID를 그대로 보내며, 바뀐 수 · 그대로인 수는 서버 값으로 알린다.
- 에이전트별 스위치(0058)의 일괄 쓰기는 하지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `setGamesEnabled` `PUT /admin/games/enabled` — 권한 `CONFIG_WRITE` · 본문 `GamesEnabledRequest{gameIds[1..200], enabled, reason}` → `GamesEnabledResult{enabled, requestedCount, changedCount, unchangedCount}` · 422 `GAME_BULK_UNKNOWN_GAME` · `GAME_BULK_UNCHANGED`.

## 백엔드 — xgs-api-v2 (PR #141)
- [x] `GameSwitchService.changeAll` · `GameRepository.lockSwitches`(게임 ID 순서로 잡는다) · `enableAll` · `disableAll` · `GameBulkSwitchChange` · `GameController.setEnabledInBulk` · DTO 둘
- [x] 테스트: `GameSwitchServiceTest` +3 · `GameSwitchIT` +1(앱 계정) · `GamesBulkSwitchApiTest`
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #168)
- [x] `pnpm api:sync` · `features/game-list`: `setEnabledInBulk` · `useGamesBulkSwitchWrite` · 규칙 코드 · `GameBulkSwitchDialog`
- [x] 게임 목록의 선택 칸(그 권한이 있을 때만 · 게임 ID로 기억해 쪽을 넘겨도 남는다)과 표 위의 "선택한 게임 끄기 · 켜기" · 사전 다섯
- [x] 테스트 · README

## 완료 조건
- [x] 고른 게임 가운데 다른 상태인 것만 바뀌고 수가 맞다 · 이미 꺼진 게임의 사유는 그대로다
- [x] 모르는 게임이 섞이면 아무것도 바뀌지 않는다
- [x] 화면에서 골라 끄고 켠다 · 결과의 수는 서버 값이다

## 하지 않는 것 · 알려진 한계
- 조건(게임사 · 분류 · 검색어)에 맞는 게임 전부를 한 번에 바꾸는 길은 없다 — 쪽을 넘기며 고른다(200개까지).
- 어느 게임이 바뀌고 어느 게임이 그대로였는지는 응답에 없다(감사 로그의 뒤 상태와 다시 받은 목록으로 본다).
- 에이전트별 게임 스위치의 일괄 쓰기 · 예약은 없다.
- 목 모드에는 없다(게임 목록의 백엔드 모드 화면에만).

## 세션 로그
- 2026-12-21 백엔드 PR #141 · 프론트 PR #168. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker — 1,480건 · 실패 0). 첫 실행은 내가 쓴 테스트의 실수 둘(서비스가 리포지토리에 넘기는 인자의 타입 · 목 스텁이 서로 걸림)로 실패했고 고쳤다. 그 뒤 배열의 `minItems: 1`을 계약에 싣느라 `updateOpenApi :app-admin-api:test`를 한 번 더 돌렸다(통과 — 전체 통합 테스트는 그 한 줄 뒤에 다시 돌리지 않았다). 프론트 `format:check` · `typecheck` · `lint` · `test`(421 파일 · 3,149건).
- 2026-12-21 실제 앱(관리자 API jar · 로컬 PG · 개발 시드): 켜진 둘 + 이미 꺼진 하나(+ 같은 ID 한 번 더)를 끄기 → `requestedCount 3 · changedCount 2 · unchangedCount 1` · 두 게임에 같은 사유 · 같은 시각 · 이미 꺼져 있던 게임은 사유 없이 그대로 / 전부 이미 그 값 → 422 `GAME_BULK_UNCHANGED` / 모르는 게임 섞임 → 422 `GAME_BULK_UNKNOWN_GAME`이고 함께 보낸 게임은 켜진 채 / 빈 목록 · 틀린 ID 모양 · 사유 없음 → 400 + 10013 / `OPERATOR` → 403 / 감사 로그 한 줄씩(앞 상태에 게임마다의 앞 값 · 뒤 상태에 바뀐 게임 ID). 호출 하나가 연결 실패(HTTP 000)로 떨어져 그 경우만 다시 불렀다(까닭은 보지 않았다 — 앱 로그에 ERROR는 없었다).
- 2026-12-21 브라우저(프론트 백엔드 모드 · 운영자 계정): 셋을 골라 끄기 → "게임 2개를 껐습니다. 이미 꺼져 있던 1개는 그대로입니다." · 선택이 비워짐 → 꺼진 둘을 다시 끄기 → "고른 게임이 모두 이미 그 상태입니다."(대화상자 그대로) → 켜기 → "게임 2개를 켰습니다."
- 보지 않은 것: 200개 묶음의 실행 시간 · 한 건 쓰기와 일괄 쓰기가 동시에 올 때의 줄 서기(잡는 순서로만 따졌다) · 쪽을 넘겨 고른 선택 · 200개를 넘겼을 때의 안내 · 권한 없는 계정의 실제 화면 · 모르는 게임이 섞인 거절의 화면 · 한국어 밖의 네 언어.
- 로컬 DB: 확인에서 끈 게임은 모두 켜기로 되돌렸다(시드와 같다 — 꺼진 게임은 `dev-slot-olympus` 하나). 감사 로그 줄은 남았다.
