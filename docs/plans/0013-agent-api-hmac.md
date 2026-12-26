# 0013 — 에이전트 API 요청 서명 (HMAC + 타임스탬프)

상태: done(2026-12-14 · 결정 1 · 2 · 3은 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0011(API 키 인증) · 0012(키 · 허용 IP 관리) · ERD: §02 `agent_api_credential.hmac_secret` · 마스터플랜: 대외 API 개선 ②

## 목적 (두 문장)
지금 에이전트 API는 공유 키 하나와 허용 IP만 본다 — 키가 새면 허용 IP 안에서는 누구나 호출할 수 있고, 가로챈 요청을 그대로 다시 보낼 수 있다. 요청마다 비밀키로 만든 서명과 시각을 함께 받아, 비밀키를 가진 쪽이 방금 만든 요청인지 확인한다 — 기존 에이전트의 호출을 끊지 않으면서(additive).

## 범위
- **하는 것**: 에이전트 API의 서명 검증(`X-Timestamp` · `X-Signature`) · 비밀키 암호화 저장 · 관리자 API 셋(서명 키 발급 = 교체 · 원문 보기 · 서명 필수 켜기/끄기) · 에이전트 상세 "API 연동" 카드의 서명 구역 · V0022(열 둘).
- **하지 않는 것**: nonce(한 번만 쓰는 값 — 결정 3) · 응답 서명 · 에이전트로 나가는 콜백의 서명(심리스 본편) · 게임사 콜백 서명(`app-callback/adapter`) · 서명 키 없애기(끄려면 "필수"를 끈다) · 옛 서명 키와 새 서명 키가 함께 먹는 유예 기간 · 암호화 키(`XS_SECRET_KEY`)의 교체 절차 · 에이전트 단위 429(개선 ⑥) · 에이전트에게 주는 연동 문서(매뉴얼).

## 결정
1. **에이전트별 단계 적용이다(사용자 결정).** 상태는 셋이다:
   - 서명 키 없음 → 지금처럼 키 + IP만 본다.
   - 서명 키 있음 · 필수 아님 → 서명 헤더를 **보내면 검증하고**(틀리면 거부), 안 보내면 통과한다. 에이전트가 구현을 배포해 보는 기간이다.
   - 서명 필수 → 서명이 없거나 틀린 호출을 거부한다. 운영자가 에이전트별로 켠다.
2. **비밀키는 AES-256-GCM으로 암호화해 저장한다(사용자 결정 · ERD 주석대로).** 암호화 키는 환경 변수 `XS_SECRET_KEY`(base64 · 32바이트)이고 관리자 API와 에이전트 API가 같은 값을 갖는다. 저장 형태는 `v1:` + base64(IV 12바이트 + 암호문 + 태그), AAD는 `agent_api_credential.hmac_secret:{agentId}`(다른 에이전트의 행으로 옮겨 붙일 수 없다). `XS_SECRET_KEY`가 없으면 앱은 뜨지만 서명 키를 쓰는 순간 실패한다(발급 500 · 서명 키가 있는 에이전트의 호출 500) — 값이 있는데 32바이트가 아니면 뜨지 않는다.
3. **재전송은 타임스탬프 ±5분으로만 막는다(사용자 결정).** nonce 저장소는 두지 않는다. 5분 안에 다시 보낸 쓰기는 멱등 키가 한 번만 실행되게 하고(0006), 조회의 재전송은 막지 않는다.
4. **헤더는 둘이다** — `X-Timestamp`(Unix 시각 · **초** · 10진 숫자)와 `X-Signature`(HMAC-SHA256의 16진 64자 · 대소문자 무관). 키는 서명 키 글자열 전체의 UTF-8 바이트다.
5. **서명하는 바이트** — `{X-Timestamp}\n{METHOD}\n{요청 대상}\n` 뒤에 본문 바이트를 그대로 붙인다. 요청 대상은 서버가 받은 경로 그대로(`getRequestURI()` — 퍼센트 인코딩을 풀지 않는다)에 쿼리스트링이 있으면 `?` + 받은 그대로. 본문이 없으면 마지막 줄바꿈까지만. 본문은 다시 직렬화하지 않고 받은 바이트로 본다.
6. **판정 순서(0011 뒤에 붙는다)**: 키(401 + 10002) → 허용 IP(403 + 10007) → 비활성(403 + 10015) → **서명(401 + 10002)**. 서명 실패는 전부 `10002 Auth failed`다 — 헤더 없음(필수일 때) · 둘 중 하나만 옴 · 시각을 읽을 수 없음 · ±5분 밖 · 서명 불일치 · 서명 키가 없는 에이전트가 서명을 보냄. 이유를 구별해 주지 않는다(레거시 코드 체계에 맞는 코드도 없다). 서명 비교는 상수 시간이다.
7. **서명을 볼 때만 본문을 읽는다**(서명 헤더가 왔거나 필수일 때). 256KiB를 넘는 본문은 400 + 10013(멱등 필터의 한도와 같다). 읽은 본문은 뒤의 필터 · 컨트롤러가 다시 읽을 수 있게 돌려준다.
8. **서명 키는 서버가 만든다** — `xss_` + 무작위 256비트의 16진 64자. 발급과 교체는 같은 오퍼레이션(`POST …/api-credential/signing-secret` · 사유 필수)이고 **옛 서명 키는 그 순간부터 틀린 서명이 된다.** 응답에 원문을 싣지 않는다(0012 결정 4와 같은 이유).
9. **원문 보기는 별도 조회다** — `GET …/api-credential/signing-secret` · `Cache-Control: no-store` · 볼 때마다 감사 로그 · 미발급이면 422 + `SIGNING_SECRET_NOT_ISSUED`.
10. **서명 필수는 따로 켠다** — `PUT …/api-credential/signature-policy`(`required` · 사유 필수). 서명 키가 없는데 켜면 422 + `SIGNING_SECRET_NOT_ISSUED`. DB도 막는다(CHECK — 필수이면 서명 키가 있다).
11. **조회 응답(`AgentApiCredential`)에 필드 셋을 더한다** — `signingSecretIssued` · `signingSecretRotatedAt?` · `signatureRequired`. 끝 4자 같은 힌트는 두지 않는다(API 키와 달리 헤더로 오가지 않아 맞춰 볼 일이 없다).
12. **권한은 `AGENT_API_KEY` 그대로다**(발급 · 원문 · 필수 전환). 새 권한 코드는 없다.
13. **감사 로그의 앞뒤**에 `signingSecretIssued` · `signingSecretRotatedAt` · `signatureRequired`를 더한다. 원문 · 암호문은 싣지 않는다.
14. **서버 시각은 UTC 시계 하나다.** 허용 폭 300초는 상수다(설정으로 빼지 않는다 — 에이전트에게 주는 계약이다).

## 알고 있는 한계
- 5분 안의 조회 재전송은 통과한다(결정 3).
- 프록시가 경로나 쿼리스트링을 바꿔 넘기면 서명이 틀린다(결정 5 — 서버가 받은 그대로 본다). 배포 구성(ALB → 앱)이 경로를 바꾸지 않아야 한다.
- 관리자 API 권한(`AGENT_API_KEY`)이 있는 사람은 서명 키 원문도 본다. DB만 읽어서는 못 본다(결정 2).
- `XS_SECRET_KEY`를 잃으면 저장된 서명 키를 모두 다시 발급해야 한다. 교체 절차(두 키로 읽기)는 없다.
- 서명 실패의 이유를 응답으로 알 수 없어(결정 6) 에이전트의 연동 디버깅은 서버 로그(상관관계 ID)로 한다 — 로그에는 실패 이유만 적고 서명 · 키는 적지 않는다.

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `POST /admin/agents/{agentId}/api-credential/signing-secret` — `issueAgentSigningSecret` · `AGENT_API_KEY` · 본문 `IssueAgentSigningSecretRequest`(`reason`) → `AgentApiCredential` · 404
- [x] `GET …/api-credential/signing-secret` — `revealAgentSigningSecret` · `AGENT_API_KEY` → `AgentSigningSecret`(`agentId` · `signingSecret`) · 404 · 422 `SIGNING_SECRET_NOT_ISSUED`
- [x] `PUT …/api-credential/signature-policy` — `setAgentSignaturePolicy` · `AGENT_API_KEY` · 본문 `SetAgentSignaturePolicyRequest`(`required` · `reason`) → `AgentApiCredential` · 404 · 422 `SIGNING_SECRET_NOT_ISSUED`
- [x] `AgentApiCredential`에 `signingSecretIssued` · `signingSecretRotatedAt?` · `signatureRequired`
- [x] 에이전트 API 스냅샷(`agent-api.json`) — 선택 헤더 `X-Timestamp` · `X-Signature`와 서명 규칙의 설명
- [x] 본문 501 · `openapi/*.json` 갱신 → 프론트 리뷰 → 머지

## 서버 — xgs-api-v2
- [x] V0022 — `agent_api_credential`에 `signature_required boolean NOT NULL DEFAULT false` · `hmac_rotated_at timestamptz` · CHECK(필수이면 서명 키가 있다). 테이블 · 인덱스 변화 없음
- [x] `domain` — 암호화(`SecretCipher` · AES-256-GCM) · 서명 계산과 검증(`RequestSignature` — 순수 함수) · `AgentAuthService`의 네 번째 판정 · `AgentCredentialService`의 발급 · 원문 · 필수 전환 · 단위 테스트 + 통합 테스트
- [x] `app-agent-api` — 필터가 본문을 읽어 판정에 넘기고 다시 읽을 수 있게 돌려준다 · API 테스트
- [x] `app-admin-api` — 컨트롤러 구현 · 감사 로그 · `no-store` · API 테스트
- [x] `.env.example` · `application.yml`(`XS_SECRET_KEY`) · `CLAUDE.md` · `README.md`
- [x] 완료 조건: 통합 테스트 포함 빌드 · 로컬 실 DB에서 **서명 키 발급 → 서명 없이 200 · 맞는 서명 200 · 틀린 서명 401 → 필수로 바꾸면 서명 없는 호출 401 → 5분 넘은 시각 401 → 교체하면 옛 서명 키 401** · DB의 `hmac_secret`이 암호문 · 감사 로그와 Redis와 로그에 원문 없음

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-credentials`(api · queries · write-schema · write-error에 셋 추가)
- [x] "API 연동" 카드에 요청 서명 구역 — 상태(미발급 / 선택 / 필수) · 마지막 발급 시각 · 서명 키 발급(교체) · 서명 키 보기 · 서명 필수 켜기/끄기(사유)
- [x] 다섯 사전 · 테스트 · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `format:check` · `typecheck` · `lint` · `test` · `build` · 브라우저(백엔드 모드)에서 발급 → 보기 → 필수 켜기 → 끄기 → 교체

## 통합 검증 (상위 폴더)
- [x] 화면에서 발급한 서명 키로 서명한 호출 200 → 화면에서 필수를 켜면 서명 없는 호출 401
  - **2026-12-26에 한 에이전트(1)로 이어서 했다**(개발환경 · 화면에서 발급 → 필수 켜기). 필수 전: 서명 없음 200 · 맞는 서명 200(쿼리스트링이 있는 GET · 본문이 있는 POST) · 틀린 서명 · 6분 전 시각 · 서명 뒤에 바뀐 본문 401. 필수 뒤: 서명 없는 GET · POST 401 · 맞는 서명은 그대로 200. 아래는 그 전의 기록이다.
  - **한 에이전트로 이어서는 하지 않았다.** 화면 → 관리자 API(에이전트 5 · 브라우저)와 관리자 API → 에이전트 API 판정(에이전트 3 · 스크립트)을 따로 확인했다. 화면은 같은 관리자 API 셋을 부른다.
- [x] ERD · 로드맵 · `CLAUDE.md`

## 세션 로그
- 2026-12-14 워크스페이스 — 적용 방식 · 저장 · 재전송 방지를 사용자에게 묻고 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #35(관리자 오퍼레이션 셋 501 · `AgentApiCredential` 필드 셋 · 에이전트 API 스냅샷의 선택 헤더 둘) 머지.
- 2026-12-14 xgs-api-v2 — 구현 PR #36 머지. V0022 · `SecretCipher` · `RequestSignature` · `AgentAuthService` 네 번째 판정 · `CachedBodyRequest`(멱등 필터와 공유) · 관리자 컨트롤러. 통합 테스트 포함 빌드 463건 실패 0, 스냅샷 변화 없음. 로컬 실 DB(에이전트 3): 미발급(서명 없이 200 · 서명을 보내면 401 · 필수 켜기 422) → 발급(서명 없이 200 · 맞는 서명 200 · 틀린 서명 401 · 헤더 하나만 401) → 필수(서명 없이 401 · 시각 ±400초 401 · −200초 200 · 밀리초 401 · 쿼리스트링은 받은 그대로 서명해야 200 · 다른 경로에 붙인 서명 401) → 교체(옛 서명 401 · 새 서명 200) → API 키 교체 후에도 서명 키 · 필수 유지 → 필수 끄기. `hmac_secret`은 `v1:` 암호문, 서명 키 원문은 `audit_log` · Redis `idem:*` · 두 앱 로그에 0건. `ops1`은 조회 200 · 나머지 셋 403.
- 2026-12-14 admin-frontend-v2 — PR #99 머지. 카드 안의 요청 서명 구역(`agent-signature-section.tsx`). 검사 다섯 통과(274 파일 · 1985건). 브라우저(백엔드 모드 · 에이전트 5): 발급(빈 사유 막힘) → "선택" → 필수 켜기 → "필수" → 서명 키 보기(읽기 전용 · 닫으면 DOM에 없음) → 교체(값이 바뀌고 필수 유지) → 끄기.
- 2026-12-14 워크스페이스 — 마감. **확인하지 못한 것**: 실제 마우스 클릭(도구의 클릭이 페이지에 닿지 않아 스크립트 `click()`으로 몰았다) · 클립보드 복사 · 본문이 있는 서명 요청을 실제 서버로(에이전트 API에 POST 오퍼레이션이 아직 없다 — `AgentSignatureApiTest`의 테스트용 컨트롤러로만 확인) · GitHub Actions(조직에서 막힘) · 운영 프록시가 경로 · 쿼리스트링을 그대로 넘기는지. **운영에 필요한 것**: 두 앱에 같은 `XS_SECRET_KEY`(로컬은 `.env.example`의 개발용 값을 `.env`에 더한다).
