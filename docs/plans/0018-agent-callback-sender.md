# 0018 — 에이전트 콜백 전송기 + 연결 시험

상태: done(2026-12-14 · 결정 1 · 2 · 3은 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0015(콜백 URL) · 0017(콜백 서명) · ERD: §06 `agent_callback` · `agent_callback_attempt`

## 목적 (두 문장)
심리스 에이전트의 콜백 URL과 서명 규칙은 있지만 콜백을 실제로 보내는 코드가 없다. 게임사 콜백 파이프라인(어댑터 · 세션 · 게임 거래)보다 먼저, **콜백 한 건을 안전하게 보내고 응답을 읽고 기록하는 전송기**를 만들고, 관리자가 화면에서 그 길을 끝까지 확인하는 "연결 시험"을 붙인다.

## 범위
- **하는 것**: 전송기(여섯 종류의 경로 · `API-KEY` · 서명 · 타임아웃 · 리다이렉트 안 따름 · 연결할 때마다 풀린 IP 재검사 · 응답 읽기) · 콜백 로그(`agent_callback` · `agent_callback_attempt`) · 내부 주소를 푸는 설정 · 관리자 API 하나(연결 시험) · 카드의 콜백 구역에 버튼.
- **하지 않는 것**: **게임사 콜백 파이프라인**(어댑터 · 세션 · 선불 판정 · 게임 거래 · 원장 — 그것이 이 전송기를 부른다) · **POST 콜백의 본문 만들기**(debit · credit · end_round · bonus · resettlement — 레거시 매뉴얼의 필드 형식 원문이 필요하다. 전송기는 부르는 쪽이 만든 본문 바이트를 그대로 보낸다) · 자동 재시도와 그 워커(결정 1 — 무엇을 재시도할지는 파이프라인이 정한다) · 콜백 로그 조회 API와 화면 · 응답 서명 · 에이전트별 타임아웃 · `seamless_assist_on` · 회로 차단기.

## 결정
1. **전송기 + 콜백 로그까지다(사용자 결정).** 자동 재시도는 없다 — 한 번 보내고 결과를 돌려준다. 로그의 `status`는 `SUCCESS` 또는 `FAILED`, `attempt_count`는 1, `next_retry_at`은 비운다.
2. **연결 시험을 넣는다(사용자 결정).** `POST /admin/agents/{agentId}/api-credential/callback-test` — 회원 ID를 받아 `GET [콜백 URL]/balance/{userId}`를 실제로 한 번 보내고 결과를 답한다. 권한 `AGENT_API_KEY`.
3. **내부 주소는 환경 변수로만 푼다(사용자 결정).** `XS_CALLBACK_ALLOW_INTERNAL=true`일 때만 내부 주소로도 보낸다. 기본값은 거부이고, 켠 채 뜨면 WARN 로그를 남긴다. 저장 규칙(0015 — 내부 주소 URL 저장 거부)은 그대로다.
4. **종류와 경로**(레거시 그대로): `BALANCE` `GET /balance/{userId}` · `DEBIT` `POST /debit` · `CREDIT` `POST /credit` · `END_ROUND` `POST /end_round` · `BONUS` `POST /bonus` · `RESETTLEMENT` `POST /resettlement`. 콜백 URL 뒤에 붙인다. 회원 ID는 `^[a-z0-9]{6,30}$`라 인코딩할 글자가 없다.
5. **헤더**: `API-KEY`(지금의 API 키 — 레거시의 양방향 동일 키. 미발급이면 싣지 않는다) · POST면 `Content-Type: application/json` · 서명 키가 있으면 서명 헤더(0017 — `AgentCallbackSigner`). 유예 중인 옛 API 키는 보내지 않는다(헤더 하나에 값 하나 — 에이전트가 새 키로 넘어온 뒤에 교체를 마친다는 0016의 흐름과 같다: 콜백의 `API-KEY`를 검사하는 에이전트는 교체 순간 새 키를 알아야 한다 — 알고 있는 한계).
6. **연결할 때마다 풀린 주소를 검사한다.** 호스트 이름을 우리가 풀고, 풀린 주소 가운데 **하나라도** 내부 주소(0015의 범위 — 루프백 · 사설 · 링크 로컬 · CGNAT · 고유 로컬 · NAT64에 싸인 것 등)면 보내지 않는다(`BLOCKED_ADDRESS`). 검사한 그 주소로 연결한다(검사와 연결 사이에 DNS를 다시 묻지 않는다). TLS는 호스트 이름으로 검증한다. 리다이렉트는 따라가지 않는다(3xx는 실패).
7. **시간 제한**: 연결 2초 · 한 건 전체 5초(기본값 — `XS_CALLBACK_CONNECT_TIMEOUT_MS` · `XS_CALLBACK_TIMEOUT_MS`). 전체 제한은 응답을 조금씩 흘리는 서버에도 걸린다. 응답 본문은 64KiB까지만 읽는다. HTTP 클라이언트의 자동 재시도는 끈다.
8. **응답 읽기**(레거시: 성공 `{"status":200,"balance":…}` · 실패 `{"status":10000}`). 결과는 일곱 가지다:
   - `SUCCESS` — HTTP 2xx이고 본문의 `status`가 200. `balance`가 있으면 싣는다(숫자 또는 숫자 글자열 · 소수 8자리까지).
   - `REJECTED` — 본문의 `status`가 200이 아닌 정수(HTTP 상태와 무관 — 레거시 코드는 HTTP 4xx · 5xx와 함께 오기도 한다). 그 코드를 싣는다.
   - `INVALID_RESPONSE` — 본문이 JSON 객체가 아님 · `status`가 정수가 아님 · HTTP가 2xx가 아닌데 `status`는 200 · `balance`를 읽을 수 없음 · 64KiB 초과.
   - `HTTP_ERROR` — 읽을 본문 없이 HTTP 2xx 밖(3xx 포함).
   - `TIMEOUT` · `CONNECT_FAILED`(DNS 실패 · 연결 거부 · TLS 실패 등) · `BLOCKED_ADDRESS`.
   콜백 URL이 없으면 보내지 않는다(`NOT_CONFIGURED` — 로그도 없다).
9. **전송기는 판단하지 않는다.** 에이전트의 상태(비활성) · 모드 · 잔액은 보지 않는다 — 비활성 에이전트의 진행 중 라운드는 끝나야 하고(마스터플랜 G4), 그 판단은 파이프라인의 것이다. 결과를 어떻게 다룰지(베팅 미성립 · 재시도)도 부르는 쪽이 정한다.
10. **콜백 로그는 보낸 것마다 한 줄씩이다** — `agent_callback`(종류 · 본문 · 에이전트가 답한 `status` · `balance` · `SUCCESS|FAILED` · 상관관계 ID · 거래 · 라운드 ID는 부르는 쪽이 주면)와 `agent_callback_attempt`(HTTP 상태 · 걸린 시간 · 실패 이름). 연결 시험도 남는다(`BALANCE` · 거래 없음). **로그를 쓰지 못해도 전송 결과는 돌려준다**(WARN) — 로그는 부르는 쪽의 트랜잭션과 별개다. `API-KEY` · 서명 · 응답 본문 원문은 로그에 두지 않는다. 마이그레이션은 없다(V0006의 테이블 그대로).
11. **연결 시험의 응답**(`AgentCallbackTestResult`): `agentId` · `url`(부른 주소) · `outcome` · `httpStatus?` · `agentStatus?`(에이전트가 답한 코드) · `balance?`(십진 문자열) · `durationMs` · `signed`(서명을 붙였는가) · `sentAt`. 전송이 실패해도 HTTP 200이다(시험은 한 것이다 — 결과가 `outcome`에 있다). 에이전트의 응답 본문 · 오류 문구는 싣지 않는다(내부 주소 탐색에 쓰이지 않게 — 결과 이름만 준다).
12. **연결 시험의 거절**: 404(에이전트 없음) · 422 `CALLBACK_URL_NOT_SET`(콜백 URL이 없다) · 400(회원 ID 모양). 회원이 우리 DB에 있는지는 보지 않는다 — 없는 회원이면 에이전트가 `10001`로 답하고, 그것도 "연결은 된다"는 결과다(`REJECTED`). 사유는 받지 않는다(바꾸는 것이 없다). 감사 로그에는 남는다(누가 어느 에이전트로 시험을 보냈는지).
13. **화면**: 콜백 구역(콜백 URL이 있고 권한이 있을 때)에 "연결 시험" 버튼 → 회원 ID를 넣는 대화상자 → 결과(결과 이름의 설명 · HTTP 상태 · 에이전트 코드 · 잔액 · 걸린 시간 · 서명 여부)를 그 자리에 보여 준다. 잔액은 서버가 준 십진 문자열 그대로다.
14. **전송기는 `domain`에 둔다**(관리자 API와 콜백 앱이 함께 쓴다). HTTP 클라이언트는 Apache HttpClient 5다 — 이름 풀기를 갈아 끼울 수 있어야 결정 6을 지킬 수 있다(JDK 클라이언트는 검사한 주소로 연결하게 할 길이 없다). 콜백 앱에도 `XS_SECRET_KEY`를 받는 설정을 둔다.

## 알고 있는 한계
- 재시도가 없다(결정 1). 실패한 콜백은 로그에 `FAILED`로 남을 뿐이다.
- POST 콜백은 본문을 만드는 코드가 없어 아직 아무도 보내지 않는다 — 실제로 나가는 것은 연결 시험의 balance뿐이다.
- 콜백의 `API-KEY`는 지금의 키 하나다(결정 5) — 그 헤더를 검사하는 에이전트는 API 키 교체 순간부터 새 키를 알아야 한다. 서명은 유예 중 둘을 보내므로 이 문제가 없다.
- 연결 시험은 에이전트의 회원 잔액 조회를 실제로 부른다 — 에이전트 쪽에 호출 기록이 남고, 결과의 잔액이 관리자에게 보인다(권한 `AGENT_API_KEY`).
- 연결 시험으로 운영자가 콜백 URL의 서버에 요청을 보낼 수 있다 — 경로는 `/balance/{회원 ID}`로 고정이고 내부 주소는 막지만, 외부 주소로의 GET 한 번은 나간다.
- `XS_CALLBACK_ALLOW_INTERNAL`을 운영에서 켜면 결정 6이 꺼진다.
- HTTPS(실제 인증서)로의 전송은 자동 테스트로 확인하지 못한다.

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `POST /admin/agents/{agentId}/api-credential/callback-test` — `testAgentCallback` · `AGENT_API_KEY` · 본문 `TestAgentCallbackRequest`(`userId`) → `AgentCallbackTestResult` · 404 · 422 `CALLBACK_URL_NOT_SET`
- [x] 본문 501 · `openapi/admin-api.json` 갱신 → 머지

## 서버 — xgs-api-v2
- [x] `domain/agent`: `AgentCallbackKind` · `AgentCallbackRequest` · `AgentCallbackResult` · `AgentCallbackSender`(전송 · 응답 읽기 · 로그) · `AgentCallbackHttp`(Apache HttpClient 5 · 이름 풀기 검사) · `AgentCallbackLogRepository`
- [x] `CallbackUrl.isInternal(InetAddress)` — 저장 규칙과 같은 범위를 풀린 주소에
- [x] 설정 `xs.agent-callback.*`(관리자 API · 콜백 앱) · `.env.example` · 콜백 앱의 `xs.secret-key`
- [x] 컨트롤러 본문 · 서비스
- [x] 테스트: 가짜 HTTP 서버로 결과 일곱 가지 · 헤더(키 · 서명 되검증) · 내부 주소 차단 · 리다이렉트 · 시간 제한 · 실 DB의 로그 두 테이블
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 스냅샷 일치 · 실 DB + 실제 HTTP로 연결 시험

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `agentCredentialApi.testCallback` · 폼 스키마 · 콜백 구역의 버튼과 대화상자 · 사전 5개 언어 · 테스트 · README · `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [x] 화면 → 관리자 API → 가짜 에이전트 서버: 헤더 · 서명 · 결과 표시 · 콜백 로그
- [x] 로드맵 · `CLAUDE.md` 갱신(ERD는 바뀐 것이 없다 — V0006의 테이블 그대로)

## 세션 로그
- 2026-12-14 워크스페이스 — 범위 · 연결 시험 · 내부 주소 설정을 사용자에게 묻고 계획서를 썼다. POST 콜백의 본문은 레거시 매뉴얼 원문이 없어 범위에서 뺐다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #44(본문 501) → 구현 PR #45. 빌드(통합 테스트 포함) 실패 0 · 551 테스트 · `openapi/`는 #44 그대로. `domain`에 의존성 둘(`httpclient5` · `jackson-databind` — 버전은 Boot BOM). 마이그레이션 · 새 인덱스 없음.
- 2026-12-14 xgs-api-v2 로컬 확인(실 DB + 관리자 API jar + 호스트의 가짜 에이전트 서버 · 콜백 URL은 DB에 직접 넣음 — 저장 규칙이 내부 주소를 받지 않는다): `SUCCESS`(잔액 `1234.50000000`) · `REJECTED`(HTTP 404 + 10001 · HTTP 200 + 10000) · `INVALID_RESPONSE` · `HTTP_ERROR`(500 · 302 — 리다이렉트를 따라가지 않아 가짜 서버가 받은 요청 수가 그대로) · `TIMEOUT`(9초 뒤 답 → 5초에 끊김). 가짜 서버가 받은 일곱 건 모두 서명 되검증 OK · `API-KEY` 끝 4자 일치 · 유예 중 교체 뒤 `X-Signature-Previous`가 옛 서명 키와 일치. 422 `CALLBACK_URL_NOT_SET`(URL 없음 · 트랜스퍼) · 404 · 400(모양) · `ops1` 403. 콜백 로그 두 테이블에 한 줄씩 · 감사 로그 한 줄 · 키 · 서명 키 원문은 콜백 로그 · 감사 로그 · 앱 로그에 0건. 기본값(내부 주소 거부)으로 다시 띄우면 `BLOCKED_ADDRESS`이고 가짜 서버에 요청 0건 · 밖의 HTTPS 주소(`example.com`)로는 나가서 `HTTP_ERROR` 404.
- 2026-12-14 admin-frontend-v2 — PR #103. 278 파일 / 2032 테스트 · 빌드 성공. 브라우저(백엔드 모드 · 스크립트로 누름)에서 성공 · 거절 · 읽을 수 없는 응답 · HTTP 오류 · 리다이렉트가 대화상자에 서버 값 그대로 적히는 것, 모양이 틀린 회원 ID는 보내지 않는 것, 결과에 토스트가 없는 것을 확인.
- 2026-12-14 워크스페이스 — 마감. **확인하지 못한 것**: POST 콜백의 실제 전송(부르는 코드가 없어 단위 · 통합 테스트로만) · 브라우저 확인 때는 키 · 서명 키가 없는 에이전트였다(헤더 · 서명은 curl 확인으로만) · 실제 마우스 클릭 · GitHub Actions. **알게 된 것**: 풀리지 않는 호스트 이름은 컨테이너에서 이름 풀기가 5초를 넘겨 `CONNECT_FAILED`가 아니라 `TIMEOUT`으로 나왔다(빨리 실패하는 환경에서는 `CONNECT_FAILED`) — 화면 문구는 둘 다 주소 확인을 권한다. **남은 것**: POST 콜백의 본문(레거시 매뉴얼의 필드 형식 원문 필요) · 자동 재시도 · 게임사 콜백 파이프라인 · 콜백 로그 조회 화면.
