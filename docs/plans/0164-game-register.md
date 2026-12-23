# 0164 — 게임 등록 · 정보 수정

상태: done · 담당: 계약 · 서버 · 프론트 Claude · 이슈: — · 마스터플랜: §관리자 사이트 · ERD: §04(게임사 · 게임) · 계획서 0069의 13번 줄

## 목적 (두 문장)

게임 한 줄(`game`)은 지금까지 마이그레이션 · 시드와 게임 목록 동기화(Pragmatic Play)로만 들어왔다 — 동기화가 없는 게임사의 게임은 DB를 직접 고쳐야 했다.
관리자가 게임을 한 건씩 등록하고 이름 · 번역 · 세부 종류를 고치게 한다.

## 결정

- **사용자 결정 2026-12-23**: 계획서 0069의 남은 C 줄을 게임사 등록 → **게임 등록** → 캠페인 → 메일 발송 순서로 한다(계획서 0163).
- 이 계획서의 범위와 모양은 **사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23):

1. **쓰기 둘뿐이다** — 만들기 · 정보 수정. 새 표 · 마이그레이션 · 새 권한이 없다(권한은 게임 ON/OFF와 같은 `CONFIG_WRITE` — `SUPER`만).
2. **게임 ID는 서버가 만든다** — 게임 목록 동기화와 같은 규칙(게임사 코드를 소문자로 · `_`를 `-`로 + `-` + 게임사 쪽 게임 ID)이라 나중에 동기화가 같은 게임을 받아도 같은 줄이다. 만들어지는 ID가 100자를 넘으면 422 `GAME_ID_TOO_LONG`.
3. **만든 게임은 꺼져 있다**(운영 스위치 OFF) — 등록의 사유가 끈 사유로 적히고, 켜는 것은 게임 ON/OFF(계획서 0056)가 따로 한다.
4. **게임사 · 게임사 쪽 게임 ID · 분류는 만든 뒤 바뀌지 않는다** — 분류는 한도 · 집계 · 커미션이 읽는 값이다. 없는 게임사는 422 `GAME_PROVIDER_NOT_FOUND` · 그 게임사에 그 게임사 쪽 ID의 게임이 이미 있으면 422 `GAME_ALREADY_EXISTS`.
5. **정보 수정은 이름 · 번역 · 세부 종류를 통째로 받는다** — 없는 번역 · 세부 종류는 지워진다. 같은 값이면 422 `GAME_UNCHANGED` · 없는 게임은 404 + 10005. **게임 목록 동기화가 있는 게임사의 게임은 다음 동기화가 이름 · 세부 종류를 게임사의 값으로 다시 맞춘다**(막지 않는다 — 화면이 그렇게 적는다).
6. **넣지 않는 것** — 게임 지우기(막는 것은 스위치) · 분류 바꾸기 · 변형 유형 · 실행 가능(`launchable`) · 능력 값(`supportsMinMax` · `supportsCampaign` — 게임사가 준 사실)의 쓰기 · 여러 게임 한 번에 넣기(파일 올리기). **게임 줄이 있어도 그 게임사의 어댑터 · 실행기가 앱에 없으면 실행되지 않는다.**
7. **화면은 이미 있는 화면의 버튼이다** — 게임 목록(`/provider/game` — 백엔드 모드)의 표 위 "게임 등록"과 줄의 "정보 수정". 새 주소 · 메뉴 · 목이 없고 레거시 `/config/games`(목 모드)는 그대로다.

## 계약 변경 — xgs-api-v2

- [x] `createGame` `POST /admin/games`(201) — 본문 `providerCode` · `providerGameId`(영문자 · 숫자 · 밑줄 · 하이픈 · 점 60자) · `category`(일곱 가운데 하나) · `gameType?`(50자) · `name`(1~200자) · `nameI18n?`(`ko` · `zh` · `ja`) · `reason`
- [x] `updateGame` `PUT /admin/games/{gameId}` — 본문 `name` · `nameI18n?` · `gameType?` · `reason`
- [x] 둘 모두 권한 `CONFIG_WRITE` · `X-Idempotency-Key` · 사유 필수 · 응답은 그 게임(`GameSummary`) · 감사 대상 `game`
- [x] 스냅샷 `openapi/admin-api.json`(더하기만)

## 서버 — xgs-api-v2 (PR #171)

- [x] 게임 쓰기 서비스(`GameWriteService`) · 컨트롤러 메서드 둘 · DTO
- [x] 테스트: `GameWriteApiTest`(6) · `GameWriteIT`(4) · 계약 테스트
- [x] `CLAUDE.md`

## 프론트 — admin-frontend-v2 (PR #187)

- [x] `pnpm api:sync`(생성 타입)
- [x] `features/game-list` — `register.ts`(규칙 · 폼 · 요청 만들기) · `api.ts` · `queries.ts`(쓰기 뒤 게임 목록을 다시 받는다)
- [x] `game-create-dialog.tsx`(분류는 처음에 골라져 있지 않다) · `game-edit-dialog.tsx` · `game-info-fields.tsx`
- [x] 게임 목록의 버튼 둘(권한 `CONFIG_WRITE`가 있을 때만)
- [x] 다섯 사전(`gameCatalog.register`) · 테스트 셋 · README · CLAUDE.md

## 완료 조건

- [x] 백엔드: `updateOpenApi` · `build` · `GameWriteApiTest`(6) · `GameSwitchApiTest`(5) · `AgentGameSwitchApiTest`(6) · `GameWriteIT`(4) · `GameSwitchIT`(6) · `AgentGameSwitchIT`(5) · `GameCatalogSyncIT`(1) · 계약 테스트 통과
- [x] 프론트: `format:check` · `typecheck` · `lint` · `vitest`(436 파일 · 3280 테스트) · `build` 통과

## 하지 않은 것 · 확인하지 못한 것

- 백엔드 모드의 실제 앱 확인(브라우저) · 전체 통합 테스트 묶음은 돌리지 않았다(로드맵의 5번).
- 게임 지우기 · 분류 바꾸기 · 실행 가능과 능력 값의 쓰기 · 여러 게임 한 번에 넣기는 없다.
- 손으로 등록한 게임과 동기화가 받은 게임이 같은 줄로 만나는지는 ID 규칙이 같다는 것까지만 보았다(실제 게임사의 목록으로 맞춰 보지 않았다).
