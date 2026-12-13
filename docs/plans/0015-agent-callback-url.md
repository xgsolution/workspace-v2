# 0015 — 에이전트 콜백 URL 관리

상태: done(2026-12-14 · xgs-api-v2 #39 · #40 · admin-frontend-v2 #101 — 합의 2026-12-14 · 결정 1 · 2 · 3은 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0012(키 · 허용 IP 관리) · 0013(요청 서명) · 0014(호출 횟수 제한) · ERD: §02 `agent_api_credential.callback_url` · 레거시: `docs/reference/api-analysis.md` MODE A

## 목적 (두 문장)
심리스 모드에서 우리는 에이전트의 콜백 주소(`[AgentCallbackUrl]/balance` · `/debit` · `/credit` …)를 부르는데, 그 주소를 넣고 고치는 길이 없어 DB에 직접 넣어야 한다. 관리자 API와 에이전트 상세의 카드에서 콜백 URL을 저장 · 변경 · 삭제할 수 있게 하고, 우리 서버가 부를 주소로서 받아도 되는 모양인지 저장할 때 검사한다.

## 범위
- **하는 것**: 콜백 URL 저장(관리자 API 하나 + 조회 응답 필드 둘) · 주소 검사(모양 · 내부 주소 거부) · 에이전트 상세 "API 연동" 카드의 콜백 구역.
- **하지 않는 것**: **콜백을 실제로 보내는 코드**(심리스 본편 — balance · debit · credit · end_round · bonus · resettlement) · 연결 시험(결정 3) · 나가는 콜백의 서명 · 타임아웃 · 재시도 · 콜백 로그 · `seamless_assist_on` · 오퍼레이션별로 다른 주소 · 로컬 개발용으로 내부 주소를 푸는 설정(보내는 코드가 생길 때 함께).

## 결정
1. **`http`와 `https`를 모두 받는다(사용자 결정).** 레거시 에이전트의 http 주소를 그대로 붙일 수 있다. http이면 콜백 본문과 `API-KEY` 헤더가 평문으로 오간다 — 화면이 http 주소에 그 사실을 적는다.
2. **심리스 에이전트만 저장할 수 있다(사용자 결정).** 트랜스퍼 에이전트에 주소를 넣으려 하면 422 + `CALLBACK_URL_NOT_SEAMLESS`. 모드는 바뀌지 않으므로(용어집) 쓰이지 않을 값이 쌓이지 않는다. 지우는 것(null)은 모드와 상관없이 된다.
3. **연결 시험은 넣지 않는다(사용자 결정).** 저장은 주소의 모양만 본다 — 그 주소가 응답하는지, 도메인이 어디로 풀리는지는 보지 않는다.
4. **받는 모양** — 절대 주소 · 스킴 `http`/`https` · 호스트 필수 · 포트는 선택(1~65535) · 경로는 선택 · **사용자 정보(`user:pass@`) · 쿼리스트링 · 프래그먼트는 받지 않는다**(주소에 비밀 값이 실리지 않게 — 이 값은 조회 응답과 감사 로그에 그대로 나간다) · 500자까지 · ASCII만(국제화 도메인은 퓨니코드로 적는다). 어기면 422 + `CALLBACK_URL_INVALID`.
5. **내부 주소는 받지 않는다** — 422 + `CALLBACK_URL_INTERNAL_HOST`. 저장 때 글자로 알 수 있는 것만 본다:
   - IP를 글자로 적은 호스트가 루프백 · 사설(10/8 · 172.16/12 · 192.168/16) · 링크 로컬(169.254/16 · fe80::/10) · CGNAT(100.64/10) · 고유 로컬(fc00::/7) · 미지정(0.0.0.0 · ::) · 멀티캐스트 · IPv4 매핑 IPv6의 같은 범위
   - 이름이 `localhost` · `.localhost` · `.local` · `.internal`로 끝남
   - 점이 없는 한 마디 이름(`redis` · `postgres` 같은 내부 이름)
   - 도메인은 마디가 `[a-z0-9-]`이고 **마지막 마디가 글자로 시작해야 한다**(구현하며 좁힘 — "글자가 있어야"로는 `0x7f.0x0.0x0.0x1`이 지나갔다) — `2130706433` · `0x7f.1`처럼 숫자로 IP를 돌려 적은 것은 모양 오류(`CALLBACK_URL_INVALID`)다.
6. **도메인이 내부 IP로 풀리는지는 저장 때 보지 않는다.** DNS는 저장 뒤에 바뀔 수 있어 저장 때의 검사는 방어가 못 된다 — **콜백을 보내는 코드가 연결할 때마다 풀린 주소를 다시 검사해야 한다**(심리스 본편의 요구 사항으로 넘긴다).
7. **저장하는 값은 정돈한 것이다** — 스킴 · 호스트는 소문자, 끝의 `/`는 뗀다(뒤에 `/balance/…`를 붙여 부른다). 경로의 대소문자 · 포트는 적은 그대로다. 응답과 화면은 저장된 값을 적는다.
8. **관리자 API는 하나다** — `PUT /admin/agents/{agentId}/api-credential/callback-url`(`setAgentCallbackUrl` · 본문 `callbackUrl`(글자열 또는 `null` = 지움) · `reason` 필수) → `AgentApiCredential`. 연동 정보 행이 없으면 만든다. 권한은 `AGENT_API_KEY` 그대로다.
9. **조회 응답(`AgentApiCredential`)에 필드 둘을 더한다** — `agentMode`(`SEAMLESS`|`TRANSFER` — 화면이 콜백 구역을 열지 정한다)와 `callbackUrl?`. 콜백 URL은 비밀 값이 아니다(결정 4가 비밀 값이 실릴 자리를 막는다) — `AGENT_READ`로 보이고 감사 로그의 앞뒤에 실린다.
10. **DB는 바꾸지 않는다** — `callback_url text`가 V0003부터 있다. 마이그레이션이 없다.
11. **콜백 URL이 없는 심리스 에이전트**는 지금은 아무 일도 없다(보내는 코드가 없다). 화면은 "미설정"이라고만 적는다 — 게임 실행을 막을지는 심리스 본편이 정한다.

## 알고 있는 한계
- 도메인이 내부 IP로 풀리는 주소는 저장된다(결정 6). 보내는 코드가 막아야 한다.
- http 주소를 받는다(결정 1) — 평문 구간에서 `API-KEY`가 노출될 수 있다.
- 주소가 살아 있는지 모른 채 저장한다(결정 3) — 오타는 첫 콜백이 실패할 때 드러난다.
- 관리자 권한(`AGENT_API_KEY`)이 있는 사람은 콜백이 향할 곳을 바꿀 수 있다 — 주소를 바꾸면 그 에이전트 회원의 잔액 판정이 다른 서버로 간다. 사유 필수 + 감사 로그로 남긴다.

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `PUT /admin/agents/{agentId}/api-credential/callback-url` — `setAgentCallbackUrl` · `AGENT_API_KEY` · 본문 `SetAgentCallbackUrlRequest`(`callbackUrl?` · `reason`) → `AgentApiCredential` · 400 · 404 · 422(`CALLBACK_URL_INVALID` · `CALLBACK_URL_INTERNAL_HOST` · `CALLBACK_URL_NOT_SEAMLESS`)
- [x] `AgentApiCredential`에 `agentMode` · `callbackUrl?`
- [x] 본문 501 · `openapi/admin-api.json` 갱신 → 프론트 리뷰 → 머지

## 서버 — xgs-api-v2
- [x] `domain` — 주소 검사와 정돈(`CallbackUrl` — 순수 함수) · `AgentCredentialService.setCallbackUrl` · 리포지토리(조회에 `mode` · `callback_url` · upsert)
- [x] `app-admin-api` — 컨트롤러 구현 · 감사 로그 · API 테스트
- [x] `CLAUDE.md` · `README.md`
- [x] 완료 조건: 통합 테스트 포함 빌드 · 로컬 실 DB에서 **심리스 에이전트에 https · http 주소 저장(정돈된 값) → 내부 주소 · 모양 오류 422(값 그대로) → 트랜스퍼 에이전트 422 → null로 지움 → 감사 로그에 앞뒤 값**

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-credentials`(api · write-schema · write-error에 추가)
- [x] "API 연동" 카드에 콜백 구역 — 심리스: 저장된 주소 또는 미설정 · http 경고 · 변경(주소 또는 비워서 지움 · 사유) / 트랜스퍼: 쓰지 않는다는 안내만
- [x] 다섯 사전 · 테스트 · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `format:check` · `typecheck` · `lint` · `test` · `build` · 브라우저(백엔드 모드)에서 저장 → 내부 주소 거절 → 지움 · 트랜스퍼 에이전트의 안내

## 통합 검증 (상위 폴더)
- [x] 화면에서 저장한 주소가 DB에 정돈된 값으로 들어간다
- [x] ERD · 로드맵 · `CLAUDE.md`

## 세션 로그
- 2026-12-14 워크스페이스 — 주소 규칙 · 대상 모드 · 연결 시험을 사용자에게 묻고 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 #39, 구현 #40. 통합 테스트 포함 빌드 505 테스트 · 실패 0. 테스트가 구멍 하나를 잡았다 — 16진으로 돌려 적은 IP(`0x7f.0x0.0x0.0x1`)가 도메인으로 통과 → 마지막 마디가 글자로 시작해야 도메인으로 본다. NAT64(`64:ff9b::/96`)에 싸인 내부 IPv4도 거절한다(계획에 없던 추가). 빈 글자열 `""`은 지움이 아니라 `CALLBACK_URL_INVALID`다(지움은 null). 실 DB(에이전트 3 심리스 · 2 트랜스퍼): 저장 3종이 정돈된 값으로 · 내부 주소 9종과 모양 오류 8종 422 · 거절 뒤 값 그대로 · 트랜스퍼 422(null은 200) · 사유 없음 400 · 없는 에이전트 404 · `ops1` 쓰기 403 / 조회 200 · 감사 로그에 앞뒤 값 · ERROR 0.
- 2026-12-14 admin-frontend-v2 — #101. 276 파일 / 2009 테스트 · build 통과. 브라우저(백엔드 모드 · 스크립트 클릭): 미설정 → 사유 없으면 막힘 → 저장(정돈된 값 표시) → 내부 주소 거절 문구 · 값 그대로 → http 주소의 평문 안내 → 비워 저장하면 미설정 → 트랜스퍼 에이전트는 안내만 · 버튼 없음.
- 2026-12-14 워크스페이스 — 통합: 화면에서 넣은 `HTTPS://Agent.Example.com:8443/Integration/`이 DB에 `https://agent.example.com:8443/Integration`으로 들어갔다. 확인 뒤 로컬 DB의 시험 행은 지웠다. **확인하지 못한 것**: 실제 마우스 클릭 · GitHub Actions. **심리스 본편에 넘기는 것**: 연결할 때마다 풀린 IP 재검사(결정 6) · 리다이렉트를 따라가지 않기 · 타임아웃 · 콜백 URL이 없는 심리스 에이전트의 처리(결정 11) · 나가는 콜백의 서명.
