# 0149 — Pragmatic Play 게임사 등록과 실행기

상태: done (2026-12-22 — 남긴 것은 아래) · 담당: 백엔드 @minjongi · 앞선 계획서: 0148(콜백 어댑터 ①) · 0147(1차 게임사 3사) · 0022(실행 URL — 실행기의 자리)
근거 문서: `docs/provider-manual/L_PPs/`(= `R_PPs/`)의 "Integration API specification" 3.254 — 3.1.2 GameURL API · 3.2 hash. 매뉴얼 파일은 git에 올리지 않는다.

## 무엇을 · 왜
0148이 남긴 것 1 · 2다. 콜백 어댑터는 있지만 `provider` 표에 `L_PPs` · `R_PPs`의 행이 없어 원문 로그가 FK로 실패했고, 실행기가 없어 그 게임사의 세션이 생기지 않았다(실행기가 없는 게임사는 10009).

## 사용자가 정한 것 (2026-12-22)
- **모든 메서드에 세션 토큰을 싣는 설정은 Pragmatic Play에 요청한다**(0148의 가정 그대로 간다 — 회원 ID로 찾는 길을 도메인에 더하지 않는다).

## 내가 정한 것 (묻지 않았다 — 가장 좁게)
- **게임사 행은 마이그레이션(V0071)으로 넣는다** — 두 줄뿐이고 운영에도 있어야 하는 값이다(게임사를 만드는 관리자 쓰기가 없다).
- **중지(`DISABLED` · 사유 "연동 준비 중")로 넣는다.** 연동(계정 · 콜백 주소 등록 · 통화 · 게임)을 마친 뒤 운영자가 게임사 상태 변경(`PUT /admin/providers/{providerCode}/status`)으로 연다. 공개(`is_public`)는 켜 둔다(공개 여부를 바꾸는 관리자 쓰기가 없다 — 에이전트의 게임사 목록에 "실행할 수 없음"으로 보인다).
- **이름은 `docs/provider-manual/provider-code.md`의 것**(`PragmaticPlay LIVE` · `PragmaticPlay Slot`)이고 번역은 넣지 않는다(정해진 것이 없다).
- **능력 축은 매뉴얼에서 읽은 넷만 켠다**: 라운드 종료 통지(`endRound`) · 취소가 원 거래를 가리킨다(`refund`의 `reference`) · 게임사가 콜백을 다시 보낸다 · 회원의 통화가 첫 인증에서 고정된다. 낙첨에도 지급이 오는지 · 미종결 라운드 조회 · 그 밖은 끈 채다.
- **통화 · 게임 · 변형 · 베팅라인 · 월렛 할당은 넣지 않는다.** 계약에 따라 정해지는 값이고 실제 게임 목록이 우리 손에 없다. 없으면 실행은 통화 10005 · 게임 10008로 막힌다.
- **로컬 값은 개발 시드와 따로 둔 시드**(`docker/postgres/seed/pragmatic-dev-seed.sql`)에 둔다 — 개발 시드의 게임사 · 게임 목록을 글자 그대로 견주는 통합 테스트들이 있다. 게임 ID 둘은 매뉴얼의 예시이지 실제 목록이 아니다.
- **실행기의 파라미터**: 필수 여섯(`secureLogin` · `symbol` · `language` · `token` · `externalPlayerId` · `country`)에 `currency` · `platform` · `technology=H5`를 더하고, 실행 URL의 `limit`이 있을 때만 `ctlgroup`(라이브의 테이블 한도 그룹)을 보낸다. 그 밖의 선택 파라미터(`lobbyUrl` · `cashierUrl` · `stylename` · `playMode` …)는 보내지 않는다.
- **`externalPlayerId`는 `walletId`다** — 콜백 어댑터가 `authenticate`에 답하는 `userId`와 같아야 한다(매뉴얼의 요구).
- **`country`는 설정의 한 값이다**(`XS_PRAGMATIC_COUNTRY`). 매뉴얼의 필수 값인데 우리 실행 API(레거시 형식)에 회원의 국가가 없다.
- **`language`가 없으면 `en`** · `isMobile` 0 → `MOBILE` · 1 → `WEB`.
- **secret key는 콜백의 것과 같은 환경 변수**(`XS_PRAGMATIC_SECRET_KEY_<코드>`)를 쓴다(매뉴얼의 hash 절차가 하나다). `secureLogin`은 코드마다 따로(`XS_PRAGMATIC_SECURE_LOGIN_<코드>`).
- **주소가 없으면 꺼진 채다**(`XS_PRAGMATIC_PROVIDERS`만 있고 `XS_PRAGMATIC_API_URL`이 없는 것 — 루트 `.env`를 콜백 앱과 함께 읽는 로컬). 둘 다 있으면 나머지가 빠졌을 때 앱이 뜨지 않는다.
- **`maxWinningAmount`는 Pragmatic에 넘기지 않는다** — 우리 당첨 한도(0111)가 지급에서 건다.
- 통화마다의 회원 ID(능력 축 `currencyBoundPlayer`)는 만들지 않았다 — 도메인의 `walletId`가 회원마다 하나다(아래 남긴 것 2).

## 한 것 (xgs-api-v2 PR #153)
- `V0071__pragmatic_play_providers.sql` — `provider` 두 줄. 테이블 수 변화 없음.
- `app-agent-api/launch/pragmatic/PragmaticPlayLauncher` · `PragmaticPlayLauncherSource` — `POST {API 주소}/game/url/` · form 본문 · hash(MD5 · 키 순서 · 콜백과 같은 절차) → 응답 `gameURL`을 그대로 준다. `error`가 0이 아님 · http(s) 주소 없음 · HTTP 2xx 아님 · 제한 시간(연결 2초 · 전체 5초) 초과는 예외 → 0022의 규칙대로 세션을 닫고 500 + 10000. 리다이렉트를 따라가지 않는다. 토큰 · 받은 주소 · secret key는 예외와 로그에 없다(거절은 `error` 숫자만).
- 설정: `XS_PRAGMATIC_API_URL` · `XS_PRAGMATIC_COUNTRY` · `XS_PRAGMATIC_SECURE_LOGIN_<코드>` · `XS_PRAGMATIC_CONNECT_TIMEOUT_MS` · `XS_PRAGMATIC_TIMEOUT_MS`(`.env.example` · `application.yml`).
- 도메인 · 스웨거 스냅샷 · 프론트 변경 없음. 관리자 화면에는 게임사 목록에 두 줄이 "중지"로 나타난다.

## 확인
- `gradle build` 통과. `PragmaticPlayLauncherTest` 7개(가짜 HTTP 서버 — 보낸 파라미터와 hash를 따로 계산해 견줌 · 거절과 읽을 수 없는 응답 · HTTP 오류 · 제한 시간 · 설정의 켜짐과 반쯤 맞는 설정).
- 통합 테스트: 전체를 한 번 돌렸을 때 다섯이 실패했다 — 개발 시드에 넣은 Pragmatic 값과 지어 넣은 한국어 이름이 목록 · 검색 단언에 걸린 것. 시드를 따로 떼고 번역을 뺀 뒤 `MigrationIT` · 카탈로그 둘 · `ProviderStatusIT` · `LaunchIT`를 다시 돌려 통과(`AgentCatalogIT`의 게임사 목록에는 V0071의 두 줄을 더했다). **고친 뒤 domain 통합 테스트 전체를 다시 돌리지는 않았다.**
- 실제 앱(에이전트 API jar + 로컬 PG · Redis + 가짜 GameURL 서버 · 로컬 DB에 V0071과 두 시드 적용):
  - 실행 200 — 웹 · 언어 ko · KRW / 모바일 · 언어 없음 · USD. 가짜 서버가 받은 것: `POST …/CasinoGameAPI/game/url/` · form · hash 맞음 · `externalPlayerId` = 그 회원의 `walletId` · 받은 토큰이 그 실행의 세션 토큰.
  - 게임사가 거절(`error` 7) → 500 + 10000 · 세션 닫힘 / 틀린 secret key(가짜 서버가 `error` 2) → 10000 / 닿지 않는 주소 → 10000(1.3초).
  - 게임사가 받지 않는 통화 → 10005이고 게임사를 부르지 않는다 / 기준 실행기(DEV_SLOT)는 그대로 / 국가 설정 없이 → 앱이 뜨지 않는다.
  - 앱 로그에 세션 토큰 0번 · secret key 0번.
- **확인하지 못한 것**: 실제 Pragmatic Play 호출(API 주소 · `secureLogin`이 없다) — hash와 요청 형식은 매뉴얼을 읽고 만든 가짜 서버로만 맞춰 봤다. 실행 → 콜백 `authenticate`까지의 한 바퀴(로컬에서 키를 쓸 수 있는 에이전트가 심리스라 콜백 URL이 필요하다).
- 로컬 DB에 남은 것: V0071 · 두 시드 · 확인에서 만든 `R_PPs` 세션 여섯(둘 열림 · 넷 닫힘).

## 운영에서 열기까지 (순서)
1. Pragmatic Play에서 받는다: API 호스트 · 코드마다 `secureLogin`과 secret key · 받는 통화 · 게임 목록. 요청한다: **모든 메서드에 `token`** · `refund`에 `roundId` · 콜백 주소 둘(`…/callback/l-pps/` · `…/callback/r-pps/`) 등록.
2. 환경 변수: 콜백 앱(`XS_PRAGMATIC_PROVIDERS` · `XS_PRAGMATIC_SECRET_KEY_*`) · 에이전트 API(거기에 `XS_PRAGMATIC_API_URL` · `XS_PRAGMATIC_COUNTRY` · `XS_PRAGMATIC_SECURE_LOGIN_*`).
3. DB: `provider_currency`(통화와 비율) · `game`(게임사 쪽 ID = `symbol`) · 필요하면 `bet_limit`의 프리셋(= `ctlgroup`) — 지금은 SQL로 넣는다.
4. 관리자 사이트: 월렛 그룹에 게임사 할당 → 게임사 상태를 운영 중으로.

## 남긴 것 (다음 단계)
1. **게임 목록 동기화** — 계획서 0153이 했다(2026-12-22 · 워커 잡 · 기본 꺼짐). 그때의 글: 매뉴얼에 게임 목록 API가 있다(읽지 않았다). 지금은 게임을 SQL로 넣는다. 통화 · 게임을 넣는 관리자 쓰기도 없다.
2. **통화마다의 회원 ID** — Pragmatic은 회원의 통화를 첫 인증에서 고정한다. 한 회원이 두 통화로 실행하면 Pragmatic 쪽 통화는 처음 것이다(우리 콜백은 세션의 통화로 답한다). 통화가 하나인 에이전트에는 문제가 없다.
3. **회원의 국가** — 지금은 설정의 한 값. 에이전트별 · 회원별 값이 필요한지는 Pragmatic의 요구(규제 지역)에 달렸다.
4. 0148이 남긴 3–6(`promoWin` · `adjustment` · 모르는 베팅의 `refund` · 능력 축 확인)은 그대로다.
5. `deploy/env.example`에는 Pragmatic 변수를 적지 않았다(0148도 같다) — 운영 값이 정해질 때 함께.

## 세션 로그
- 2026-12-22 xgs-api-v2 — 마이그레이션 · 실행기 · 설정 · 테스트 · 실제 앱 확인 · PR #153 머지.
- 2026-12-22 workspace — 이 계획서 · README · 0147 · 0148 · CLAUDE.md.
