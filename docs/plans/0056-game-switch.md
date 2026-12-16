# 0056 — 게임 ON/OFF API

상태: agreed(2026-12-16 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0054(게임사 상태 변경 — 같은 틀) · 로드맵 R7("게임사 설정")

## 목적 (두 문장)
게임의 운영 스위치(`game.enabled` — 모든 에이전트에 걸린다)는 게임 실행 · 세션 인증 · 새 차감의 판정이 이미 읽지만(꺼진 게임 10008), 그 스위치를 바꾸는 길이 DB뿐이다. 운영자가 게임 하나를 끄고 켜는 관리자 쓰기 하나를 만든다.

## 결정
1. `PUT /admin/games/{gameId}/enabled`(`setGameEnabled`). 본문은 `enabled`(필수 · boolean) · `reason`(필수 · 1~500자)이고 응답은 바뀐 게임(`GameSummary` — 게임 한 건의 조회가 없어 목록의 한 행과 같은 형태)이다. `X-Idempotency-Key` 필수. 게임 ID는 주소에 실리므로 영문자 · 숫자 · 밑줄 · 하이픈 · 점 100자까지만 받는다.
2. **여기서는 스위치만 바꾼다** — 효과는 스위치를 읽는 판정들이 다음 호출부터 낸다: 게임 실행 10008 · 그 게임 세션의 세션 인증과 새 차감 10008. **나오는 길은 그대로다** — 진행 중인 라운드의 지급 · 취소 · `end_round`, 포인트 회수, 세션 종료. 포인트 이동은 게임이 아니라 게임사 단위라 닿지 않는다. 잔액은 움직이지 않고 진행 중인 게임 세션을 끊지 않으며 게임사를 부르지 않는다.
3. 게임 행을 잡고(`FOR UPDATE`) 읽어 판정한다: 없는 게임 404 + 10005 · 이미 그 값이면 422 `GAME_ENABLED_UNCHANGED`.
4. **끈 사유 · 시각을 게임 행에 적는다**(V0045 — `game.disabled_reason` · `disabled_at` · 켜져 있으면 둘 다 NULL이라는 CHECK). 켜면 둘을 지운다(지난 값은 감사 로그의 앞 상태에). `GameSummary`에 `disabledReason` · `disabledAt`(없을 수 있다)이 실린다. 예전에 꺼진 게임(시드 포함)은 둘 다 없다.
5. **`launchable`은 건드리지 않는다** — 게임사가 준 사실이고 동기화가 덮어쓴다. 게임사 목록에서 빠진 게임(`launchable = false`)도 스위치는 바꿀 수 있다(둘은 따로다).
6. 권한은 있는 **`CONFIG_WRITE`**(`SUPER`만 — 게임사 상태 변경과 같다 · 모든 에이전트에 닿는다). V0045가 권한의 설명만 고친다.
7. 감사 로그는 인터셉터가 쓴다(대상 종류 `game` · 대상 ID 없음 — 게임 ID가 글자열이다 · 앞뒤 상태에 `gameId` · `enabled` · `disabledReason` · `disabledAt`).
8. 넣지 않는 것: 에이전트별 켜고 끄기(`agent_game_disabled`) · 여러 게임 한 번에 · 게임사 단위로 전부 끄기(게임사 상태 변경이 있다) · 게임의 이름 · 카테고리 쓰기 · 게임 한 건의 조회.

## 계약 변경 — xgs-api-v2
- [ ] `setGameEnabled` · `GameEnabledRequest` · `GameSummary.disabledReason` · `disabledAt` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [ ] V0045(열 둘 + CHECK + 권한 설명) · `domain/provider`(`GameSwitchService` · 리포지토리의 잠금 · UPDATE · 한 건 읽기) · `GameController`
- [ ] 테스트: 서비스 규칙 · 실제 DB(IT — 바꾼 스위치가 실행 · 콜백의 판정에 읽히는지) · API(입력 · 권한)
- [ ] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(게임 목록의 행 동작).

## 통합 검증 (상위 폴더)
- [ ] 실제 DB + 관리자 API + 에이전트 API: 끄기 → 실행 10008 → 켜기 → 게임의 문 통과
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
