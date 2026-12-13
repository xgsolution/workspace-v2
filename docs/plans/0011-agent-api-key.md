# 0011 — 에이전트 API 키 인증 (R5의 첫 조각)

상태: done(2026-12-13 · 결정 1~10은 작업하며 정한 기본값 — 다르게 원하면 고친다 · 결정 2는 구현하며 고쳤다) · 담당: 계약 · 서버 · 마스터플랜: §04 계약 전략 · D16(비활성) · G4("비활성 시 대외 API 전부 정지") · ERD: §02 `agent_api_credential` · 레거시: `reference/api-analysis.md`(헤더 `API-KEY` · 리턴 코드 14종)

## 목적 (두 문장)
에이전트 대외 API(`app-agent-api` · :8081)는 지금 오퍼레이션도 인증도 없다. 게이트웨이의 모든 오퍼레이션이 올라설 **"누가 부르는가"**(API 키 → 에이전트 · 허용 IP · 비활성 여부)를 먼저 만들고, 그것을 확인할 수 있는 첫 오퍼레이션 하나를 연다.

## 범위
- **하는 것**: `API-KEY` 헤더 인증 필터 · 허용 IP 판정 · 비활성 에이전트 거부 · 인증된 에이전트를 컨트롤러와 멱등 키 범위에 넘기기 · 첫 오퍼레이션(`GET /api/v1/agent` — 인증 확인) · 개발 시드의 연동 정보.
- **하지 않는 것**: 키 발급 · 교체 · 허용 IP · 콜백 URL을 **관리하는** 관리자 API와 화면(다음 계획서 — 그때까지 키는 DB에 직접 넣는다) · HMAC 서명 + 타임스탬프(개선 2) · 에이전트 단위 `429`(개선 6) · 레거시 오퍼레이션 옮기기(회원 · 포인트 · 게임 실행 · 이력) · 에이전트로 나가는 콜백의 `API-KEY` · 파괴적 변경 검사(oasdiff)의 CI 단계.

## 결정
1. **헤더는 레거시 그대로 `API-KEY`다.** 경로 접두도 레거시 그대로 `/api/v1`. 쿼리스트링으로는 받지 않는다(접근 로그에 남는다).
2. **인증은 이 포트의 모든 경로에 건다**(스웨거 문서 `/v3/api-docs` · `/swagger-ui`만 예외 — `XS_API_DOCS`로 켰을 때만 있다). 관리 포트(actuator · 9081)는 다른 컨텍스트라 대상이 아니다. 없는 경로도 키가 없으면 401이고, 키가 맞으면 지금처럼 400 + 10013이다. *(처음에는 "`/api/**`에만"이라고 썼다. 경로를 다르게 적어(`//api/…`) 필터를 비켜 가는 길을 만들지 않으려고 구현하며 고쳤다.)*
3. **판정 순서와 응답**(레거시 리턴 코드 그대로):
   - 키가 없다 · 빈 값 · 200자 초과 · 모르는 키 → `401` + `10002 Auth failed`(넷을 구별해 주지 않는다)
   - 호출 IP가 허용 목록에 없다 → `403` + `10007 IP not allowed`
   - 에이전트가 비활성(`SUSPENDED`) → `403` + `10015 Agent suspended`(D16 — 대외 API 전부 정지)
   - 본문은 다른 오류와 같은 `ErrorResponse`(`status` · `message` · `correlationId`)다.
4. **허용 IP가 비어 있으면 거부한다(fail-closed).** `allowed_ips`가 NULL · 빈 배열 · 배열이 아니면 어떤 IP도 통과하지 못한다(10007). 모두 허용하려면 `["0.0.0.0/0", "::/0"]`를 **명시**한다. 돈이 움직이는 API라서, 키 하나만 새어도 뚫리는 상태가 기본값이 되지 않게 한다.
5. **허용 목록의 항목은 IP 하나 또는 CIDR이다**(IPv4 · IPv6). 읽을 수 없는 항목은 아무것과도 맞지 않는다(무시). 호스트 이름은 받지 않는다 — DNS를 조회하지 않는다.
6. **호출 IP는 `request.getRemoteAddr()`다.** 프록시 뒤에 둘 때는 `XS_FORWARD_HEADERS=native`로 띄워 톰캣이 내부 프록시의 `X-Forwarded-For`만 믿게 한다(기본값 `none` — 헤더를 믿지 않는다). 프록시가 있는데 이 값을 켜지 않으면 모든 호출의 IP가 프록시 것이 된다.
7. **키는 `agent_api_credential.api_key`에 평문으로 있다(ERD 그대로 · 마이그레이션 없음).** 같은 키를 우리가 에이전트를 부를 때도 쓰므로("양방향 동일 키") 해시로 바꿀 수 없다. 조회는 UK(`api_key`) 한 줄이다. 키는 로그에 적지 않는다(접근 로그는 헤더를 적지 않는다 — 그대로 둔다).
8. **요청마다 DB를 한 번 읽는다**(키 → 에이전트 · 상태 · 허용 IP). 캐시는 두지 않는다 — 비활성화 · 키 교체 · IP 변경이 다음 요청부터 바로 먹는다. 콜백 경로의 `agent:{id}:status`(Redis)는 게임사 콜백을 받을 때(R5 본편) 붙인다.
9. **첫 오퍼레이션은 새 것이다** — `GET /api/v1/agent`(`getAgent`): 인증된 에이전트의 ID · 이름 · 모드 · 타임존. 레거시에 없던 것이고(additive), 연동하는 쪽이 "키와 IP가 맞는지"를 돈을 움직이지 않고 확인하는 데 쓴다. 성공 응답에도 레거시처럼 `status: 200`을 싣는다. **레거시 오퍼레이션의 응답 형태는 매뉴얼 원문으로 하나씩 맞춘다 — 이 오퍼레이션이 그 형태를 미리 정하지 않는다.**
10. **스웨거에는 보안 스킴 `ApiKey`(헤더 `API-KEY`)를 문서 전체에 싣는다.** 인증 실패 세 가지(401 · 403)는 오퍼레이션마다 같으므로 문서 설정에서 한 번에 싣는다(멱등 키의 409와 같은 방식).

## 알고 있는 한계
- 키가 평문이라 DB를 읽을 수 있으면 키를 안다(결정 7). HMAC 서명(개선 2)이 들어오면 키만으로는 호출할 수 없게 된다.
- 요청마다 DB 한 번(결정 8) — 게임 실행 · 이력 조회의 호출량에서는 문제가 없지만 콜백 경로(초당 수천)에는 쓰지 않는다.
- 호출 횟수 제한이 없다 — 틀린 키를 계속 넣어 보는 것을 막지 않는다(개선 6과 함께).

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `GET /api/v1/agent` — `getAgent`. 응답 `AgentInfo`: `status`(200) · `agentId` · `name` · `mode`(SEAMLESS|TRANSFER) · `timezone`(IANA). 본문 501.
- [x] 보안 스킴 `ApiKey` · 공통 오류 응답(401 `10002` · 403 `10007` | `10015`)을 문서 설정으로
- [x] `openapi/agent-api.json` 스냅샷 갱신(첫 오퍼레이션 — 파괴적 변경 아님) → 머지

## 서버 — xgs-api-v2
- [x] `domain/agent` — `AgentCredentialRepository`(키 → 에이전트 · 상태 · 허용 IP) · `AgentAuthService`(판정) · `IpAllowlist`(IP · CIDR) · 단위 테스트
- [x] 리포지토리의 실 DB 테스트(Testcontainers · `integration` 태그) — `jsonb` 배열 읽기 · 배열이 아닌 값 · NULL
- [x] `app-agent-api` — `ApiKeyAuthFilter`(`/api/**`) · 인증된 에이전트를 요청 속성으로 · `AgentIdempotencyActor`(`agent:{id}`) · `XS_FORWARD_HEADERS` · 컨트롤러 구현 · API 테스트
- [x] 개발 시드 — 에이전트 1(활성 · 모두 허용) · 2(활성 · 특정 대역만) · 4(비활성)의 연동 정보
- [x] 완료 조건: `gradle updateOpenApi build`(시그니처 PR 뒤 스냅샷 변화 없음) · 통합 테스트 · 로컬 실 DB에서 에이전트 API jar로 호출

## 프론트 — admin-frontend-v2
- 없음(관리자 API가 바뀌지 않는다). `features/api-docs`를 `agent-api.json`에 잇는 것은 0005의 결정 대기 항목 그대로다.

## 통합 검증 (상위 폴더)
- [x] 실 DB: 맞는 키 200 · 키 없음 / 틀린 키 401 · 허용되지 않은 IP 403(10007) · 비활성 에이전트 403(10015) · 관리자 화면에서 에이전트를 비활성화하면 다음 호출부터 10015 — 비활성화 API가 아직 없으면 DB에서 바꿔 확인하고 그렇게 적는다
- [x] ERD §02 · 로드맵 · `CLAUDE.md`

## 세션 로그
- 2026-12-13 워크스페이스 — 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-13 xgs-api-v2 — 시그니처 PR #31(`getAgent` 501 · `AgentInfo` · 보안 스킴 `ApiKey` · 공통 401/403 · `agent-api.json` 첫 내용) → 구현 PR #32(`AgentAuthService` · `IpAllowlist` · `AgentCredentialRepository` · `ApiKeyAuthFilter` · `AgentIdempotencyActor` · `XS_FORWARD_HEADERS` · 개발 시드의 연동 정보 셋). 마이그레이션 · 새 인덱스 없음.
  - 빌드: `gradle updateOpenApi build :persistence:test :domain:test -PintegrationTests=true` 통과, 스냅샷은 시그니처 그대로. `IpAllowlistTest` 8 · `AgentAuthServiceTest` 7 · `AgentCredentialRepositoryIT` 5(실 PG16) · `AgentApiTest` 11.
  - 로컬 실 DB + 에이전트 API jar(:8081): 맞는 키 200 · 키 없음 / 틀린 키 / 쿼리스트링에 넣은 키 401(10002) · 허용 밖 IP 403(10007 — `X-Forwarded-For`를 꾸며도 같다) · 비활성 에이전트 403(10015) · 없는 경로는 키 없이 401, 키 있으면 400(10013) · 인증된 POST는 멱등 키가 없어 400. 로그에 키 0줄 · ERROR 0줄.
  - **비활성화의 즉시 반영은 DB에서 바꿔 확인했다**(에이전트 비활성화 API가 아직 없다): `agent.status`를 SUSPENDED로 → 다음 호출 10015, 허용 목록을 `[]`로 → 10007, 되돌리면 200.
  - 확인하지 못한 것: 프록시 뒤(`XS_FORWARD_HEADERS=native`)에서의 호출 IP · IPv6로 들어오는 실제 호출(단위 테스트로만) · GitHub Actions.
- **다음 사람에게**: 키를 발급 · 교체하고 허용 IP · 콜백 URL을 고치는 관리자 API와 화면이 없다 — 그때까지 에이전트를 붙이려면 `agent_api_credential`에 직접 넣어야 한다. 레거시 오퍼레이션을 옮길 때는 매뉴얼 원문의 요청 · 응답 형태가 필요하다. 배포할 때 프록시가 있으면 `XS_FORWARD_HEADERS=native`를 켠다 — 안 켜면 모든 호출이 프록시 IP로 판정된다.
