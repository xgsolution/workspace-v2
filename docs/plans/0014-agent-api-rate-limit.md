# 0014 — 에이전트 API 호출 횟수 제한 (에이전트 단위 429)

상태: done(2026-12-14 · 결정 1 · 2 · 3 · 4는 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0011(API 키 인증) · 0012(키 · 허용 IP 관리) · 0013(요청 서명) · ERD: §02 `agent_api_credential` · 마스터플랜: 대외 API 개선 ⑥

## 목적 (두 문장)
레거시는 같은 URL을 초당 100회 넘게 부른 **IP를 24시간 차단**했다 — 정상 트래픽이 하루 동안 끊길 수 있고, 지금 V2에는 호출 횟수 제한이 아예 없다. 에이전트 단위로 세어 넘친 호출만 `429 + Retry-After`로 돌려보내고, 창이 지나면 저절로 풀리게 한다.

## 범위
- **하는 것**: 에이전트 API의 호출 횟수 제한(에이전트 단위 · 초당) · 키가 틀린 호출의 IP 단위 제한(분당) · 오류 코드 `10016 Too many requests` 신설 · 에이전트별 한도(관리자 API 하나 + 조회 응답 필드 둘) · 에이전트 상세 "API 연동" 카드의 호출 한도 구역 · V0023(열 하나).
- **하지 않는 것**: 경로 · 오퍼레이션별 한도 · 분/일 단위 할당량(쿼터) · IP 차단 목록 · 관리자 API(:8082) · 게임사 콜백(:8083)의 제한 · 남은 횟수 헤더(`X-RateLimit-*`) · 한도에 걸린 횟수의 통계 화면 · 기본 한도를 화면에서 바꾸기(환경 설정이다).

## 결정
1. **오류 코드 `10016 Too many requests`를 신설한다(사용자 결정).** HTTP 429 + 본문 `{ status: 10016, message, correlationId }` + 헤더 `Retry-After`(초 · 1 이상의 정수). 10014 · 10015처럼 additive다 — 공통 규칙의 오류 코드 목록이 "레거시 14종 + 10014 + 10015 + 10016"이 된다.
2. **한도는 기본값 + 에이전트별 조정이다(사용자 결정).** 기본값은 환경 설정(`XS_AGENT_RATE_LIMIT` · 기본 100)이고, 에이전트별 값은 `agent_api_credential.rate_limit_per_second`(NULL = 기본값을 따른다 · 1~10000)에 둔다.
3. **에이전트 전체를 초 단위로 센다(사용자 결정 · 기본 초당 100회).** 그 에이전트의 모든 오퍼레이션을 합쳐 1초 창에 한도까지. 경로별로 나누지 않는다.
4. **키가 틀린 호출은 IP 단위로 센다(사용자 결정).** 인증 실패(401 + 10002 — 키 없음 · 틀린 키 · 서명 실패)를 호출 IP별로 분 단위 창에 세고, 한도(환경 설정 `XS_AUTH_FAILURE_LIMIT` · 기본 60)를 넘으면 그 창이 끝날 때까지 **인증에 실패한 호출을 401 대신 429 + 10016으로** 답한다. **키가 맞는 호출은 이 제한에 걸리지 않는다** — 같은 NAT 뒤의 정상 에이전트를 끊지 않는다.
5. **고정 창이다.** 에이전트는 Unix 시각의 초, IP는 분이 창이다. `Retry-After`는 그 창이 끝날 때까지 남은 초(에이전트 제한은 항상 1). 창의 경계에서는 짧게 한도의 두 배까지 지나갈 수 있다 — 한계로 둔다(미끄러지는 창 · 토큰 버킷은 하지 않는다).
6. **판정 순서(0013 사이에 들어간다)**: 키(401 + 10002) → 허용 IP(403 + 10007) → 비활성(403 + 10015) → **호출 횟수(429 + 10016)** → 서명(401 + 10002). 서명보다 앞이다 — 넘친 호출의 본문을 읽고 HMAC을 계산하지 않는다. 허용 IP · 비활성으로 거절된 호출은 에이전트의 횟수에 세지 않는다. 429로 거절된 호출도 횟수에 센다(계속 두드리면 계속 넘친다).
7. **카운터는 Redis다** — 키 `rl:agent:{agentId}:{초}`(TTL 2초) · `rl:authfail:{ip}:{분}`(TTL 120초) · `INCR` + 첫 증가 때 `EXPIRE`. 앱이 여러 대여도 한 한도다.
8. **Redis에 닿지 못하면 통과시킨다(fail-open).** 제한이 없던 지금과 같아질 뿐이고, 카운터 장애로 에이전트의 모든 호출이 끊기는 쪽이 더 나쁘다. WARN 로그를 남긴다. 에이전트 API의 Redis 명령 제한 시간을 짧게 둔다(1초) — Redis가 죽었을 때 호출이 오래 매달리지 않게.
9. **관리자 API는 하나다** — `PUT /admin/agents/{agentId}/api-credential/rate-limit`(`setAgentRateLimit` · 본문 `limitPerSecond`(정수 1~10000 또는 `null` = 기본값으로 되돌림) · `reason` 필수) → `AgentApiCredential`. 연동 정보 행이 없으면 만든다(0012 · 0013과 같다). 범위 밖 값은 400이다(규칙 코드는 없다).
10. **조회 응답(`AgentApiCredential`)에 필드 둘을 더한다** — `rateLimitPerSecond?`(에이전트별 값 · 없으면 null)와 `effectiveRateLimitPerSecond`(지금 적용되는 값 = 에이전트별 값 또는 기본값 · **서버가 정한 값**). 화면은 기본값을 모른다 — 이 값을 그대로 적는다.
11. **권한은 `AGENT_API_KEY` 그대로다.** 새 권한 코드는 없다. 감사 로그의 앞뒤에 `rateLimitPerSecond`를 더한다.
12. **기본 한도 · 인증 실패 한도에 0 이하를 주면 그 제한을 끈다**(로컬 · 부하 시험용). 에이전트별 값에는 0을 둘 수 없다 — 호출을 모두 막는 것은 비활성(D16)으로 한다.
13. **스웨거** — 에이전트 API의 모든 오퍼레이션에 429 응답(10016 · `Retry-After`)을 싣는다.

## 알고 있는 한계
- 창의 경계에서 짧게 한도의 두 배까지 지나간다(결정 5).
- 한 오퍼레이션에 몰린 호출이 그 에이전트의 다른 오퍼레이션도 막는다(결정 3).
- IP 제한은 키 대입을 "막는" 것이 아니다 — 한도를 넘은 IP도 맞는 키를 넣으면 통과한다(결정 4). 키 대입의 방어는 키의 길이(160비트)이고, 이 제한은 틀린 키로 계속 두드리는 호출자에게 물러나라고 알리는 것이다. 한도를 넘은 뒤에도 틀린 키마다 DB 조회가 한 번 든다.
- 기본 한도는 관리자 API(조회 응답의 `effectiveRateLimitPerSecond`)와 에이전트 API(실제 판정)가 각자의 환경 설정에서 읽는다 — 두 앱에 다른 값을 주면 화면에 적힌 값과 실제가 달라진다.
- Redis가 죽어 있는 동안에는 제한이 없고(결정 8), **호출마다 Redis 제한 시간(1초)만큼 늦어진다** — 로컬에서 1.01초였다. 더 줄이려면 연결이 끊긴 동안 카운터를 건너뛰는 차단기가 필요하다(하지 않았다).
- 키 없이 에이전트 API를 두드리는 헬스 체크는 그 IP의 인증 실패로 세어진다(그 IP의 인증 실패가 401 → 429로 바뀔 뿐이다).
- 프록시 뒤에서 `XS_FORWARD_HEADERS`가 맞지 않으면 모든 호출의 IP가 프록시 것이 되어, 한 호출자의 틀린 키가 모두의 인증 실패를 429로 바꾼다(0011의 한계와 같은 뿌리).

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `ErrorCode.TOO_MANY_REQUESTS(10016, 429, "Too many requests")`
- [x] `PUT /admin/agents/{agentId}/api-credential/rate-limit` — `setAgentRateLimit` · `AGENT_API_KEY` · 본문 `SetAgentRateLimitRequest`(`limitPerSecond?` · `reason`) → `AgentApiCredential` · 400 · 404
- [x] `AgentApiCredential`에 `rateLimitPerSecond?` · `effectiveRateLimitPerSecond`
- [x] 에이전트 API 스냅샷(`agent-api.json`) — 모든 오퍼레이션에 429(10016 · `Retry-After`)
- [x] 본문 501 · `openapi/*.json` 갱신 → 프론트 리뷰 → 머지

## 서버 — xgs-api-v2
- [x] V0023 — `agent_api_credential.rate_limit_per_second integer` · CHECK(NULL 또는 1~10000). 새 인덱스 없음
- [x] `domain` — 판정(`AgentRateLimiter` — 한도 · 창 · fail-open)과 카운터 포트 · `AgentAuthService`의 순서 · `AgentCredentialService.setRateLimit`
- [x] `web-common` — Redis 카운터 · 메모리 카운터(테스트용)
- [x] `app-agent-api` — 필터가 429에 `Retry-After`를 싣는다 · Redis 제한 시간 · API 테스트
- [x] `app-admin-api` — 컨트롤러 구현 · 감사 로그 · API 테스트
- [x] `.env.example` · `application.yml`(`XS_AGENT_RATE_LIMIT` · `XS_AUTH_FAILURE_LIMIT`) · `CLAUDE.md` · `README.md`
- [x] 완료 조건: 통합 테스트 포함 빌드 · 로컬 실 DB + Redis에서 **기본 한도를 넘긴 호출이 429 + 10016 + `Retry-After` → 1초 뒤 200 → 에이전트별 한도를 낮추면 그 값에서 429 → null로 되돌리면 기본값 → 틀린 키를 한도 넘게 넣으면 429, 같은 IP의 맞는 키는 200 → Redis를 멈추면 200**

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-credentials`(api · write-schema에 추가)
- [x] "API 연동" 카드에 호출 한도 구역 — 지금 적용되는 값(서버 값) · 기본값을 따르는지 에이전트별 값인지 · 한도 바꾸기(숫자 또는 비워서 기본값으로 · 사유)
- [x] 다섯 사전 · 테스트 · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `format:check` · `typecheck` · `lint` · `test` · `build` · 브라우저(백엔드 모드)에서 한도 저장 → 기본값으로 되돌리기

## 통합 검증 (상위 폴더)
- [x] 화면에서 낮춘 한도로 에이전트 API가 429를 낸다
- [x] ERD · 로드맵 · `CLAUDE.md`(공통 규칙의 오류 코드 목록)

## 세션 로그
- 2026-12-14 워크스페이스 — 오류 코드 · 한도 설정 범위 · 세는 단위 · 인증 실패 제한을 사용자에게 묻고 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #37(`ErrorCode.TOO_MANY_REQUESTS` · `setAgentRateLimit` 501 · `AgentApiCredential` 필드 둘 · 에이전트 API 스냅샷의 429) 머지.
- 2026-12-14 xgs-api-v2 — 구현 PR #38 머지. V0023 · `AgentRateLimiter` · `CallCounter`(Redis · 메모리) · `AgentAuthService`의 순서 · 필터의 `Retry-After` · 관리자 컨트롤러. 통합 테스트 포함 빌드 489건 실패 0, 스냅샷 변화 없음. **계획에 없던 변경 하나**: `StrictJsonConfig`가 정수 자리의 JSON 소수를 400으로 거절한다(`limitPerSecond: 1.5`가 1로 저장되는 것을 테스트가 잡았다 — 모든 앱의 정수 필드에 적용된다). 로컬 실 DB + Redis(두 앱을 기본 한도 10 · 인증 실패 한도 8로 띄움 · 에이전트 3): 40회 연속 → 200 10건 · 429 30건(`Retry-After: 1` · 본문 10016) → 1.3초 뒤 200 → 한도 3이면 200 3건 → 1000이면 40건 모두 200 → null이면 다시 10건. 틀린 키 30회 → 401 8건 · 429 22건(`Retry-After` 57) → 같은 IP의 맞는 키 200. 0 · 10001 · 1.5 · 사유 없음 400 · 없는 에이전트 404 · `ops1` 403 · 감사 로그에 앞뒤 값. Redis를 멈추면 200(1.01초) + WARN, 다시 띄우면 제한이 돌아온다. 두 앱 ERROR 0.
- 2026-12-14 admin-frontend-v2 — PR #100 머지. 카드 안의 호출 한도 구역(`agent-rate-limit-section.tsx`). 검사 다섯 통과(275 파일 · 1998건).
- 2026-12-14 워크스페이스 — 통합 검증(에이전트 3 하나로 이어서): 화면에 "초당 10회 · 기본값" → 0은 폼이 막음 → 2로 저장 → "초당 2회 · 에이전트별 값" → 에이전트 API 20회 중 200 4건 · 429 16건(창 둘에 걸침 — 결정 5의 한계 그대로) → 비워 저장 → "초당 10회 · 기본값" → 40회 중 200 10건. 마감. **확인하지 못한 것**: 실제 마우스 클릭(스크립트 `click()`으로 몰았다) · 앱 여러 대에서 한 한도인지(로컬은 한 대) · 프록시 뒤에서의 호출 IP · 초당 100회를 넘는 실제 부하(한도를 10으로 낮춰 봤다) · GitHub Actions(조직에서 막힘).
