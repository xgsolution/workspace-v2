# 0016 — 에이전트 API 키 · 서명 키의 교체 유예 기간

상태: done(2026-12-14 · xgs-api-v2 #41 · #42 · admin-frontend-v2 #102 — 합의 2026-12-14 · 결정 1 · 2 · 3은 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0012(키 발급 · 교체) · 0013(서명 키) · ERD: §02 `agent_api_credential`

## 목적 (두 문장)
지금은 API 키도 서명 키도 교체하는 순간 옛 값이 죽어서, 에이전트가 같은 순간에 새 값으로 바꿔 배포하지 못하면 호출이 끊긴다. 교체할 때 유예 시간을 고르면 그동안 옛 값과 새 값이 함께 통하게 하고, 필요하면 유예를 일찍 끊을 수 있게 한다.

## 범위
- **하는 것**: API 키 · 서명 키 교체의 유예(교체 요청에 `graceHours`) · 유예 중인 옛 값을 일찍 끊는 관리자 API 둘 · 인증이 유예 중인 옛 값을 받음 · 카드에 유예 상태와 끊기 버튼.
- **하지 않는 것**: 옛 값 원문 다시 보기(옛 값은 에이전트가 이미 갖고 있다) · 유예 연장 · 옛 값이 마지막으로 쓰인 시각(에이전트가 넘어왔는지는 에이전트에게 확인한다) · 옛 값을 둘 이상 겹쳐 두기 · 유예가 끝난 값을 지우는 배치 · 정기 교체 알림 · `XS_SECRET_KEY` 교체.

## 결정
1. **API 키와 서명 키 둘 다에 유예를 둔다(사용자 결정).** 같은 방식이다.
2. **유예는 교체할 때마다 고르고 기본은 즉시다(사용자 결정).** 교체 요청의 `graceHours`(정수 1~168 = 최대 7일 · 없거나 null이면 즉시 — 지금과 같다). 아무것도 고르지 않으면 동작이 바뀌지 않으므로 유출 대응 때 실수로 옛 값을 살려 두지 않는다.
3. **유예 중인 옛 값을 일찍 끊을 수 있다(사용자 결정).** `POST …/key/revoke-previous` · `POST …/signing-secret/revoke-previous`(사유 필수 · 감사 로그). 유예 중인 옛 값이 없으면 422(`PREVIOUS_API_KEY_NOT_ACTIVE` · `PREVIOUS_SIGNING_SECRET_NOT_ACTIVE`).
4. **옛 값은 하나만 둔다.** 유예 중에 다시 교체하면 그 전의 옛 값은 그 순간 죽는다 — 직전 값만 (새 유예가 있으면) 옛 값이 된다. 유예 없이 다시 교체하면 옛 값이 모두 죽는다(유출 대응의 길).
5. **처음 발급(옛 값이 없음)의 `graceHours`는 무시한다** — 살려 둘 값이 없다. 오류가 아니다.
6. **유예 중인 옛 API 키는 새 키와 똑같이 판정한다** — 같은 에이전트 · 같은 허용 IP · 같은 한도(호출 횟수는 에이전트 단위로 합쳐 센다) · 같은 서명 규칙. 판정 순서는 그대로다. 유예가 끝난 키는 모르는 키와 같다(401 + 10002).
7. **유예 중인 옛 서명 키**: 서명을 새 서명 키로 먼저 맞춰 보고, 틀리면 옛 서명 키로 한 번 더 본다. API 키와 서명 키의 유예는 서로 독립이다(옛 API 키 + 새 서명 키도 통한다).
8. **만료는 DB 시각으로 본다**(`expires_at > now()`) — 조회하는 SQL이 유예가 끝난 값을 싣지 않는다. 앱 서버 시계에 기대지 않는다. 유예가 끝난 값은 행에 남아 있다가 다음 교체 · 끊기 때 덮이거나 지워진다(읽히지 않는다).
9. **조회 응답(`AgentApiCredential`)에 셋을 더한다** — `previousKeyHint?`(옛 키의 끝 4자) · `previousKeyExpiresAt?` · `previousSigningSecretExpiresAt?`. 유예 중일 때만 값이 있다. 옛 값의 원문은 어디로도 나가지 않는다("키 보기"는 새 값만).
10. **DB — V0024**: `previous_api_key text UNIQUE` · `previous_api_key_expires_at` · `previous_hmac_secret`(암호문 그대로 옮긴다 — 같은 에이전트의 행이라 풀린다) · `previous_hmac_secret_expires_at`. 값과 만료 시각은 함께 있거나 함께 없다(CHECK). 새 인덱스는 `previous_api_key`의 UK 하나 — 인증의 조회 `WHERE api_key = :k OR (previous_api_key = :k AND previous_api_key_expires_at > now())`가 쓴다.
11. **감사 로그의 앞뒤**에 `previousKeyHint` · `previousKeyExpiresAt` · `previousSigningSecretExpiresAt`를 싣는다(원문 없음).
12. 화면은 유예가 끝났는지 **브라우저 시계로 판정하지 않는다** — 서버가 준 값이 있으면 유예 중이라고 적고 끝나는 시각(UTC)을 적는다.

## 알고 있는 한계
- 유예 중에는 유출된 옛 값도 통한다 — 유출 대응은 유예 없이 교체하거나 "끊기"를 누른다.
- 에이전트가 새 값으로 넘어왔는지 화면에서 알 수 없다(옛 값의 사용 기록이 없다).
- 옛 API 키는 유예가 끝난 뒤에도 다음 교체까지 DB에 평문으로 남는다(새 키도 평문이다 — 0012의 결정).

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `IssueAgentApiKeyRequest` · `IssueAgentSigningSecretRequest`에 `graceHours?`(1~168)
- [x] `POST /admin/agents/{agentId}/api-credential/key/revoke-previous` — `revokeAgentPreviousApiKey` · `AGENT_API_KEY` · 본문 `reason` → `AgentApiCredential` · 404 · 422 `PREVIOUS_API_KEY_NOT_ACTIVE`
- [x] `POST …/signing-secret/revoke-previous` — `revokeAgentPreviousSigningSecret` · 같은 형태 · 422 `PREVIOUS_SIGNING_SECRET_NOT_ACTIVE`
- [x] `AgentApiCredential`에 `previousKeyHint?` · `previousKeyExpiresAt?` · `previousSigningSecretExpiresAt?`
- [x] 본문 501 · `openapi/admin-api.json` 갱신 → 프론트 리뷰 → 머지

## 서버 — xgs-api-v2
- [x] `persistence` — V0024 · `MigrationIT`
- [x] `domain` — 리포지토리(교체가 옛 값을 옮김 · 조회가 유예 중인 값만 실음 · 끊기) · `AgentCredentialService`(교체의 유예 · 끊기 둘) · `AgentAuthService`(옛 서명 키로 한 번 더)
- [x] `app-admin-api` — 컨트롤러 구현 · 감사 로그 · API 테스트 / `app-agent-api` — 유예 중인 값의 API 테스트
- [x] `CLAUDE.md` · `README.md`
- [x] 완료 조건: 통합 테스트 포함 빌드 · 로컬 실 DB + 두 앱에서 **유예 교체 → 옛 키 · 새 키 둘 다 200 → 끊기 → 옛 키 401 · 새 키 200 / 유예 없는 교체 → 옛 키 즉시 401 / 유예 중 재교체 → 그 전 키 401 / 만료 시각을 과거로 돌리면 401 / 서명 키도 같은 흐름**

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-credentials`(api · write-schema · write-error)
- [x] 키 교체 · 서명 키 교체 대화상자에 유예 시간(교체일 때만 · 비우면 즉시) · 카드와 서명 구역에 "옛 값이 …까지 통함" + 끊기 버튼(사유)
- [x] 다섯 사전 · 테스트 · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `format:check` · `typecheck` · `lint` · `test` · `build` · 브라우저(백엔드 모드)에서 유예 교체 → 유예 표시 → 끊기

## 통합 검증 (상위 폴더)
- [x] 화면에서 유예 교체한 뒤 옛 키와 새 키가 에이전트 API에서 함께 통하고, 화면에서 끊으면 옛 키가 401이다
- [x] ERD · 로드맵 · `CLAUDE.md`

## 세션 로그
- 2026-12-14 워크스페이스 — 적용 대상 · 기간을 정하는 방식 · 조기 종료를 사용자에게 묻고 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 #41, 구현 #42(V0024). 통합 테스트 포함 빌드 실패 0. 실 DB + 두 앱(에이전트 3): 처음 발급의 유예는 무시 · 24시간 유예 교체 뒤 옛 키와 새 키 200 · 유예 중 재교체로 그 전 키 401 · 만료를 과거로 돌리면 401이고 조회에도 없음 · 끊을 것이 없으면 422 · 끊기 200 뒤 옛 키 401 · 유예 없는 교체로 옛 키 모두 401 · `graceHours` 0 / 169 / 1.5 / -3 은 400 · 서명 키도 같은 흐름(옛 서명 키는 `v1:` 암호문) · `ops1` 403 · 감사 로그 앞뒤에 힌트와 만료 시각 · 원문은 감사 로그 · 두 앱 로그 · Redis에 0건 · ERROR 0.
- 2026-12-14 admin-frontend-v2 — #102. 277 파일 / 2021 테스트 · build 통과. 교체 대화상자의 설명을 다섯 사전에서 고쳤다(예전 문구는 "옛 값이 바로 죽는다"고만 했다).
- 2026-12-14 워크스페이스 — 통합(브라우저 · 스크립트 클릭 + 에이전트 API): 폼이 169를 막음 → 24시간으로 교체 → 카드에 옛 키 끝 4자와 끝나는 시각 → 에이전트 API에서 옛 키 200 · 새 키 200 → 화면에서 끊기(사유 필수) → 옛 키 401 → 서명 키 48시간 교체 · 안내 · 끊기 → 유예 없이 교체하면 안내 없음 · 바뀐 키 401 · 지금 키 200. 확인 뒤 로컬 DB의 시험 행은 지웠다(로컬 DB는 V0024). **확인하지 못한 것**: 실제 마우스 클릭 · 유예가 시간이 흘러 저절로 끝나는 것(만료 시각을 DB에서 과거로 돌려 확인했다) · GitHub Actions.
