# 0058 — 에이전트별 게임 ON/OFF API

상태: done(2026-12-16 · xgs-api-v2 PR #89 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0056(게임 ON/OFF — 같은 틀) · 0022 · 0021(읽는 판정) · 로드맵 R7

## 목적 (두 문장)
에이전트별 게임 끄기(`agent_game_disabled` — 행 존재 = 그 에이전트에서 그 게임 OFF)는 실행과 콜백의 판정이 이미 읽지만 행을 넣고 지울 길이 DB뿐이다. 관리자 API로 한 에이전트의 꺼진 게임을 보고, 게임 하나를 끄고 켠다.

## 결정
1. 오퍼레이션 둘 — 새 컨트롤러 `AgentGameController`(`/admin/agents/{agentId}`).
   - `GET /admin/agents/{agentId}/disabled-games`(`listAgentDisabledGames` · 권한 `AGENT_READ` · page 방식 · 게임사 코드 → 게임 ID 오름차순): 그 에이전트에서 꺼진 게임. 한 줄 = 게임 ID · 게임사 코드 · 이름(+ 번역) · 카테고리 · 그 게임의 전체 스위치(`enabled`) · `launchable` · 끈 사유 · 끈 관리자(ID · 로그인 ID) · 끈 시각.
   - `PUT /admin/agents/{agentId}/games/{gameId}/enabled`(`setAgentGameEnabled` · 본문 `enabled` · `reason` 필수 1~500자 · 응답 = 바뀐 스위치 `AgentGameSwitch`).
2. **여기서는 행만 넣고 지운다** — 효과는 행을 읽는 판정들이 다음 호출부터 낸다(0022 · 0021 · 0023): 그 에이전트의 게임 실행 10008 · 그 게임 세션의 세션 인증과 새 차감 10008. 나오는 길(진행 중인 라운드의 지급 · 취소 · `end_round` · 포인트 회수 · 세션 종료)은 그대로다. 잔액 · 세션 · 게임사 호출 없음. 다른 에이전트 · 하부 에이전트 · 게임의 전체 스위치(`game.enabled`)는 건드리지 않는다.
3. **끄기 = 행 넣기**(`INSERT … ON CONFLICT DO NOTHING` — 동시에 와도 하나) · **켜기 = 행 지우기**(ERD §02 — 물리 삭제 · 이력은 감사 로그). 이미 그 값이면 422 `AGENT_GAME_ENABLED_UNCHANGED`. 없는 에이전트 · 없는 게임은 404 + 10005.
4. 끌 때 사유 · 끈 관리자(`disabled_by` = 세션의 관리자 ID) · 시각(DB 시각)을 행에 적는다. 켜면 행과 함께 사라지고 지난 값은 감사 로그의 앞 상태에 남는다.
5. 전체 스위치가 꺼진 게임 · `launchable`이 아닌 게임도 에이전트별로 끌 수 있다(따로 도는 스위치다). 비활성 에이전트의 것도 바꿀 수 있다.
6. 권한은 있는 **`AGENT_WRITE`**("에이전트 생성·수정" — `SUPER` · `OPERATOR` · 지금까지 쓰는 오퍼레이션이 없었다)다 — 한 에이전트 안에만 닿는 설정이라 전체 스위치(`CONFIG_WRITE` — `SUPER`만)보다 넓게 연다. 조회는 `AGENT_READ`.
7. 감사 로그는 인터셉터가 쓴다(대상 종류 `agent_game_disabled` · 대상 ID = 에이전트 ID · 앞뒤 상태에 `agentId` · `gameId` · `enabled` · `disabledReason` · `disabledBy` · `disabledAt`).
8. **마이그레이션 · 새 인덱스가 없다**(테이블은 V0003 · 읽기는 PK `(agent_id, game_id)`의 앞 열).
9. 넣지 않는 것: 여러 게임 한 번에 · 게임사 단위로 전부 · 하부 에이전트에 물려주기 · Redis `goff:{agent}`(판정이 아직 DB를 읽는다) · 게임 목록에 에이전트별 상태를 섞는 조건 · 에이전트 쪽 관리자의 쓰기.

## 계약 변경 — xgs-api-v2
- [x] `listAgentDisabledGames` · `setAgentGameEnabled` · `AgentDisabledGame` · `AgentGameEnabledRequest` · `AgentGameSwitch` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [x] `domain/provider`(`AgentGameSwitchService` · `AgentGameSwitchRepository`) · `AgentGameController`
- [x] 테스트: 서비스 규칙 · 실제 DB(IT — 넣은 행이 실행 · 콜백의 판정에 읽히는지 · 다른 에이전트는 그대로) · API(입력 · 권한)
- [x] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(에이전트 상세의 꺼진 게임 구역).

## 통합 검증 (상위 폴더)
- [x] 실제 DB + 관리자 API + 에이전트 API(기준 실행기): 끄기 → 그 에이전트의 실행 10008 → 켜기 → 200
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성.
- 2026-12-16 xgs-api-v2 PR #89 머지(main `c925d39`) — 시그니처와 구현을 한 PR로. 마이그레이션 없음.
  - **확인한 것**: `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` BUILD SUCCESSFUL — `AgentGameSwitchIT` 4 · `AgentGameSwitchServiceTest` 5 · `AgentGameSwitchApiTest` 6 · `GameSwitchIT` 5 · `ContractConformanceTest` 2 · `MigrationIT` 1, 실패 0. 실제 DB + 관리자 API + 에이전트 API(기준 실행기 · 에이전트 1 · `dev-slot-fruits`): 실행 200 → `viewer` 쓰기 403 + 10003 · 조회 200(빈 목록) → 빈 본문 400 + 10013 → 이미 켜진 것을 켜기 422 `AGENT_GAME_ENABLED_UNCHANGED` → `ops1`(`OPERATOR`) 끄기 200(사유의 앞뒤 공백을 뗀다 · `disabledBy` = ops1의 ID) · 같은 멱등 키 재생 200 → **실행 403 + 10008** → 목록에 한 줄(`disabledByLoginId` · 전체 스위치 `enabled: true`) · 에이전트 2의 목록은 빔 · 게임 목록의 전체 스위치는 그대로 → 다시 끄기 422 → 없는 게임 · 없는 에이전트 404 + 10005(조회도) → 켜기 200(사유 · 관리자 · 시각 null) → 실행 200. 감사 로그 `DENIED` 1 · `FAILED` · `SUCCESS`(대상 `agent_game_disabled:1` · 앞뒤 상태). 두 앱의 ERROR 로그 0. 확인 뒤 로컬 DB를 되돌렸다(감사 948 / 로그인 25 · 꺼진 행 0).
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 콜백 앱을 띄운 세션 인증 · 새 차감의 10008(읽는 자리는 IT가 봤다 — `GameSessionRepository`) · 동시에 온 두 요청(PK가 막는 것은 리포지토리 테스트로만) · 한글 사유(curl 제약으로 영문).
  - **알아 둘 것**: `AGENT_WRITE`를 쓰는 첫 오퍼레이션이다 — `OPERATOR`가 이 권한을 갖고 있어 운영 담당자가 에이전트별 스위치를 바꿀 수 있다(전체 스위치는 `SUPER`만). 없는 에이전트로 온 쓰기의 감사 줄에도 대상 ID(그 번호)가 적힌다.
  - **남은 것**: 에이전트 상세의 꺼진 게임 구역(프론트 — 다음 계획서 · `pnpm api:sync` 필요) · 여러 게임 한 번에 · 게임사 단위 · 하부 에이전트에 물려주기 · Redis `goff:{agent}` · `AGENT_WRITE`로 여는 것이 맞는지(사용자 확인).
