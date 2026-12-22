# 0153 — Pragmatic Play 게임 목록 동기화

상태: done (2026-12-22 — 남긴 것은 아래) · 담당: 백엔드 @minjongi · 앞선 계획서: 0149(게임사 등록 · 실행기 — 남긴 것 1) · 0147(1차 게임사 — 읽어야 할 것 9)
근거 문서: `docs/provider-manual/L_PPs/`의 "Integration API specification" 3.254 — II. Integration API · 2.1 GetCasinoGames. 매뉴얼 파일은 git에 올리지 않는다.

## 무엇을 · 왜
0149가 남긴 것이다. 지금 Pragmatic Play의 게임은 SQL로 넣어야 하고(관리자 쓰기가 없다) 게임사가 게임을 더하거나 내려도 우리는 모른다. ERD §04는 "게임 목록 동기화"가 `game.launchable`을 맞춘다고 적어 두었다 — 그 첫 구현이다.

## 내가 정한 것 (묻지 않았다 — 가장 좁게)
- **워커의 잡이다 · 기본은 꺼짐.** `XS_PRAGMATIC_GAME_SYNC_ENABLED=true`일 때만 돈다(뜬 뒤 30초 · 그 뒤 6시간마다). 켜면 실행기와 같은 값(`XS_PRAGMATIC_PROVIDERS` · `XS_PRAGMATIC_API_URL` · 코드마다 secure login · secret key)이 있어야 워커가 뜬다. 관리자가 시키는 쓰기 · 화면은 없다.
- **코드의 머리글자가 받는 포트폴리오를 정한다**(`provider-code.md`의 규칙): `L_PPs` = 라이브 카지노(`dataType` `LC`) → 분류 `LIVE` · `R_PPs` = 그 밖(`RNG`) → 분류 `RNG`. 게임 하나는 한 코드에만 들어간다.
- **게임 ID** = 게임사 코드를 소문자로 · 밑줄을 하이픈으로 + `-` + 게임사 쪽 ID(`r-pps-vs20olympgate` — 콜백 주소의 게임사 자리와 같은 글자 · 로컬 시드의 예시와 같은 모양). 에이전트에게 나가는 값이라 한 번 들어가면 바뀌지 않는다.
- **새 게임은 켜진 채 들어온다**(`enabled`의 기본값). 게임사 단위의 문(게임사 상태 · 월렛 할당)이 그 앞에 있고, 끄는 것은 게임 ON/OFF다. 꺼서 넣으면 첫 동기화 뒤에 수백 게임을 손으로 켜야 한다.
- **있던 게임은 이름 · 종류 · 속성과 실행 가능만 맞춘다.** 운영 스위치 · 끈 사유 · 분류 · 번역 · 변형 축 · 게임 ID는 건드리지 않는다(ERD — `enabled`는 우리 운영 결정).
- **목록에서 빠진 게임은 실행 가능을 내리고 지우지 않는다**(ERD — 거래 이력이 게임을 가리킨다). 다시 나타나면 올린다.
- **빈 목록 · 실패한 호출은 아무것도 바꾸지 않는다.** 게임사의 장애를 "게임이 전부 사라졌다"로 읽지 않는다.
- 도메인의 서비스는 게임사를 모른다(`sync(게임사 코드, 목록)`) — 다른 게임사의 동기화가 같은 서비스를 부른다.

## 한 것 (xgs-api-v2 PR #157)
- 도메인 `domain/provider`: `GameCatalogSyncService` · `GameCatalogSyncRepository` · `GameCatalogEntry` · `GameCatalogSyncResult`. 한 번이 트랜잭션 하나 · 같은 게임사끼리는 자문 잠금으로 줄을 선다.
- 워커 `app-worker/game/pragmatic`: `PragmaticGameListClient`(`POST …/getCasinoGames/` · `secureLogin` · `options=GetDataTypes` · `hash`) · `PragmaticGameSyncJob`.
- 설정: `XS_PRAGMATIC_GAME_SYNC_ENABLED` · `_POLL_MS` · `_INITIAL_DELAY_MS` · `_TIMEOUT_MS`(`.env.example` · 워커 `application.yml`).
- 마이그레이션 · 새 인덱스 · 스웨거 스냅샷 · 프론트 변경 없음.

## 확인
- `gradle build` 통과(단위 테스트: 서비스의 판정 · 클라이언트의 요청과 hash · 포트폴리오 고르기 · 실패 · 잡의 설정).
- 통합 테스트 `GameCatalogSyncIT`(앱 계정 `xs_app`): 새 게임 · 이름 변경 · 돌아온 게임 · 빠진 게임 · 꺼 둔 게임은 그대로 · 같은 목록 다시(0건) · 빈 목록과 모르는 게임사는 예외. `AgentCatalogIT` · `GameSwitchIT`도 통과.
- 실제 워커 jar + 가짜 게임 목록 서버(로컬 PG · `pragmatic-dev-seed.sql`): 꺼진 채에서는 부르지 않는다 → 켜면 `R_PPs`에 새 게임 1 · 이름 변경 1 · 내려간 게임 1, `L_PPs`에 라이브 1 → 운영자가 끈 게임은 다시 돌아도 꺼진 채 → 빈 목록 · 틀린 secret은 아무것도 바꾸지 않는다(로그에 secret 0회) → 켰는데 주소가 없으면 워커가 뜨지 않는다.
- **확인하지 못한 것**: 실제 Pragmatic Play 호출(요청 형식 · hash · 실제 목록의 크기와 응답 시간).

## 켜는 법 (연동 때)
1. 워커에 `XS_PRAGMATIC_PROVIDERS=L_PPs,R_PPs` · `XS_PRAGMATIC_API_URL` · 코드마다 `XS_PRAGMATIC_SECURE_LOGIN_…` · `XS_PRAGMATIC_SECRET_KEY_…` · `XS_PRAGMATIC_GAME_SYNC_ENABLED=true`.
2. 워커의 IP를 Pragmatic Play에 알려 허용 목록에 넣는다(매뉴얼 — Integration API는 허용한 IP만 받는다).
3. 첫 동기화의 로그(`pragmatic play game sync: provider=… added=…`)와 관리자 사이트의 게임 목록을 본다. 게임사는 0149대로 중지 상태라 게임이 들어와도 실행되지 않는다 — 통화 · 월렛 할당을 넣고 게임사 상태를 연다.

## 남긴 것
1. RNG 포트폴리오의 게임은 분류가 전부 `RNG`다(크래시 · 아케이드 · 피싱을 가르지 않는다 — 리포트 · 커미션의 분류에 닿는다). 실제 목록의 `gameTypeID`를 보고 옮김표를 정한다 — **사용자가 정할 것**.
2. 번역된 이름 · 썸네일(매뉴얼 2.1.1) · 프리 스핀 가능 여부(`supports_campaign`) · 지원 통화 · 베팅라인은 맞추지 않는다.
3. 목록이 일부만 온 것은 가르지 못한다(빠진 게임이 내려갔다가 다음 동기화에 올라온다). "한 번에 절반 넘게 사라지면 멈춘다" 같은 문턱은 두지 않았다.
4. 관리자의 "지금 동기화" · 실행 이력 표 · 알림이 없다(워커 로그뿐 — 바로 돌리려면 워커를 다시 띄운다).
5. 다른 게임사(Evolution · BTi)의 동기화는 그 어댑터와 함께.

## 세션 로그
- 2026-12-22 xgs-api-v2 — 도메인 · 워커 · 테스트 · 실제 워커 확인 · PR #157 머지.
- 2026-12-22 workspace — 이 계획서 · README · 0147 · 0149 · CLAUDE.md.
