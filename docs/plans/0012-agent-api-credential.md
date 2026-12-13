# 0012 — 에이전트 API 키 발급 · 교체 · 허용 IP 관리

상태: done(2026-12-14 · 결정 1~11은 작업하며 정한 기본값 — 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0011(API 키 인증) · ERD: §02 `agent_api_credential` · 마스터플랜: D16 · §04

## 목적 (두 문장)
0011로 에이전트 API가 키와 허용 IP를 판정하게 됐지만, 그 값을 넣는 길이 DB 직접 수정뿐이다. 관리자 사이트에서 키를 발급 · 교체하고 허용 IP를 고칠 수 있게 한다 — 무엇을 누가 왜 바꿨는지 감사 로그에 남기면서.

## 범위
- **하는 것**: 연동 정보 조회(키는 가려서) · 키 발급 = 교체(같은 오퍼레이션) · 키 원문 보기 · 허용 IP 저장 · 새 권한 · 에이전트 상세 화면의 "API 연동" 카드.
- **하지 않는 것**: 콜백 URL · `seamless_assist_on` · HMAC 비밀키(심리스 본편 · 개선 2와 함께) · 키 없애기(폐기 — 막으려면 허용 IP를 비우거나 에이전트를 비활성화한다) · 옛 키와 새 키가 함께 먹는 유예 기간 · 에이전트가 자기 키를 직접 바꾸는 길 · 레거시 키 가져오기(이관 R7 — DB로 옮긴다) · 레거시 형태의 목 화면(`/agent/ip` · `features/agent-api-keys` · `features/agent-ips` — 목 모드에서만 보이는 그대로 둔다).

## 결정
1. **주소는 에이전트 아래 한 자리다** — `/admin/agents/{agentId}/api-credential`. 에이전트 하나에 연동 정보 하나(PK = FK).
2. **조회 응답에는 키 원문이 없다.** 발급 여부(`keyIssued`) · 끝 4자(`keyHint`) · 마지막 발급 시각(`rotatedAt`) · 허용 IP(`allowedIps`)만 준다. 연동 정보 행이 없는 에이전트도 404가 아니라 "미발급 · 허용 IP 없음"이다(404는 에이전트가 없을 때만).
3. **발급과 교체는 같은 오퍼레이션이다** — `POST …/api-credential/key`. 키가 없으면 만들고 있으면 바꾼다. 사유 필수. **옛 키는 그 순간부터 401이다**(컬럼이 하나라 유예가 없다 — 에이전트와 시각을 맞춰서 바꿔야 한다). 허용 IP는 건드리지 않는다.
4. **발급 응답에도 키 원문을 싣지 않는다.** 쓰기 응답은 멱등 키 재생을 위해 Redis에 24시간 보관되고(0006), 거기에 키가 남으면 안 된다. 원문은 따로 본다(결정 5).
5. **키 원문 보기는 별도 조회다** — `GET …/api-credential/key`. 키가 DB에 평문으로 있으므로(0011 결정 7) "발급할 때 한 번만 보여 준다"는 약속은 지킬 수 없고 지킬 이유도 없다. 대신 **볼 때마다 감사 로그에 남고**(관리자 API의 모든 호출이 남는다 · 대상 = 그 에이전트), 응답은 `Cache-Control: no-store`다. 미발급이면 422 + `API_KEY_NOT_ISSUED`.
6. **키는 서버가 만든다** — `xsk_` + 무작위 160비트의 16진 40자(`SecureRandom`). 받아서 넣지 않는다(약한 키 · 다른 에이전트와 같은 키를 막는다).
7. **허용 IP는 목록을 통째로 바꾼다** — `PUT …/api-credential/allowed-ips`(`allowedIps` · 사유 필수). 항목은 IP 하나 또는 CIDR(IPv4 · IPv6) — 0011의 판정이 읽을 수 있는 것만 받는다. 읽을 수 없는 항목이 하나라도 있으면 아무것도 바꾸지 않고 422 + `ALLOWED_IP_INVALID`. 앞뒤 공백을 떼고 같은 항목은 한 번만 남긴다(순서 유지). 최대 50개. **빈 목록을 받는다 — 전부 거부가 된다**(키를 없애지 않고 호출을 막는 길). 키가 없어도 허용 IP를 먼저 넣을 수 있다.
8. **모두 허용(`0.0.0.0/0` · `::/0`)도 받는다.** 서버는 막지 않고, 화면이 그 상태를 눈에 띄게 적는다. 조회 응답의 `allowsAnyIp`가 그 판정이다(화면이 CIDR을 계산하지 않는다).
9. **권한은 새 코드 `AGENT_API_KEY` 하나다**(발급 · 원문 보기 · 허용 IP 저장). `SUPER`에만 준다(V0021) — 키 원문은 그 에이전트의 돈을 움직일 수 있는 값이다. 가려진 조회는 `AGENT_READ`. 운영자(OPERATOR)에게 허용 IP만 열어 줄지는 운영하며 정한다(권한을 나누면 된다).
10. **감사 로그의 앞뒤에는 키 원문이 없다** — `keyIssued` · `keyHint` · `rotatedAt` · `allowedIps`만. 요청 본문에도 키가 없다(사유뿐).
11. **비활성 에이전트의 연동 정보도 고칠 수 있다.** 인증이 어차피 10015로 막는다 — 다시 켜기 전에 키와 IP를 정리할 수 있어야 한다.

## 알고 있는 한계
- 무중단 교체가 안 된다(결정 3). 키 두 개를 함께 받으려면 스키마가 바뀐다.
- 키 원문을 볼 수 있는 사람이 SUPER 전원이다. 본 기록은 남지만 막지는 않는다.
- 에이전트 관리자(`AGENT_ADMIN`)가 자기 에이전트의 것만 보게 하는 행 단위 범위는 관리자 API 전체에 아직 없다 — 이 계획서도 만들지 않는다.

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `GET /admin/agents/{agentId}/api-credential` — `getAgentApiCredential` · `AGENT_READ` → `AgentApiCredential`(`agentId` · `agentName` · `agentStatus` · `keyIssued` · `keyHint?` · `rotatedAt?` · `allowedIps[]` · `allowsAnyIp`) · 404
- [x] `POST …/api-credential/key` — `issueAgentApiKey` · `AGENT_API_KEY` · 본문 `IssueAgentApiKeyRequest`(`reason`) → `AgentApiCredential` · 404
- [x] `GET …/api-credential/key` — `revealAgentApiKey` · `AGENT_API_KEY` → `AgentApiKey`(`agentId` · `apiKey`) · 404 · 422 `API_KEY_NOT_ISSUED`
- [x] `PUT …/api-credential/allowed-ips` — `setAgentAllowedIps` · `AGENT_API_KEY` · 본문 `SetAgentAllowedIpsRequest`(`allowedIps[]` ≤ 50 · `reason`) → `AgentApiCredential` · 404 · 422 `ALLOWED_IP_INVALID`
- [x] 본문 501 · `openapi/admin-api.json` 갱신 → 프론트 리뷰 → 머지

## 서버 — xgs-api-v2
- [x] V0021 — 권한 `AGENT_API_KEY`(SUPER). 테이블 · 인덱스 변화 없음
- [x] `domain/agent` — `AgentCredentialService`(조회 · 발급 · 원문 · 허용 IP) · 리포지토리 쓰기(행 잠금 → upsert) · `IpAllowlist`의 항목 검사 · 키 생성기 · 단위 테스트 · 실 DB 테스트
- [x] 컨트롤러 구현 · 감사 로그의 대상 · 사유 · 앞뒤 · `Cache-Control: no-store` · API 테스트
- [x] 완료 조건: 통합 테스트 포함 빌드 · 로컬 실 DB에서 **관리자 API로 발급한 키가 에이전트 API에서 먹고, 교체하면 옛 키가 401, 허용 IP를 바꾸면 다음 호출부터 판정이 바뀐다**

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-credentials/`(schema · api · queries · write-schema · write-error) — **목 DB · 목 라우트는 만들지 않았다**: 카드가 붙는 에이전트 상세가 백엔드 모드에서만 열린다(목 모드 `notFound()`)
- [x] 에이전트 상세 화면에 "API 연동" 카드 — 가려진 키 · 마지막 발급 시각 · 허용 IP · 모두 허용 / 전부 거부 안내 · 발급(교체) · 키 보기(복사) · 허용 IP 편집(한 줄에 하나). 쓰기 버튼은 `AGENT_API_KEY`가 있을 때만
- [x] 다섯 사전 · 테스트 · README 테스트 표
- [x] 완료 조건: `format:check` · `typecheck` · `lint` · `test` · `build` · 브라우저(백엔드 모드)에서 발급 → 보기 → 교체 → 허용 IP 저장

## 통합 검증 (상위 폴더)
- [x] 화면에서 발급한 키로 에이전트 API 200 → 교체 뒤 옛 키 401 · 새 키 200 → 허용 IP를 비우면 10007 → 감사 로그에 네 줄(원문 없음)
- [x] ERD · 로드맵 · `CLAUDE.md`

## 세션 로그
- 2026-12-14 워크스페이스 — 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #33(오퍼레이션 넷 · DTO 넷 · 스냅샷) → 구현 PR #34. `AgentCredentialService`(발급 = 교체 · 원문 · 허용 IP) · `IpAllowlist.isValidEntry` / `allowsAny`(저장할 때의 검사와 호출할 때의 판정이 같은 읽기) · V0021(`AGENT_API_KEY` — SUPER). 통합 테스트 포함 빌드 통과(`AgentCredentialServiceTest` 13 · `AgentCredentialServiceIT` 7 · `IpAllowlistTest` 10 · `AgentCredentialApiTest` 6). 스냅샷은 시그니처 그대로.
- 2026-12-14 xgs-api-v2 — 로컬 실 DB + 두 API jar(에이전트 3): 미발급 조회 200 · 원문 422 `API_KEY_NOT_ISSUED` → 발급 → 에이전트 API 10007(허용 IP 없음) → 허용 IP 저장(중복 · 공백 정리) → 200 → 읽을 수 없는 항목 422 `ALLOWED_IP_INVALID`(값 그대로) → 교체 → 옛 키 401 · 새 키 200 → **같은 멱등 키로 교체를 다시 보내면 재생**(키가 한 번만 바뀐다) → 허용 IP 비움 → 10007. 없는 에이전트 404 · 사유 없음 400 · 운영자(ops1)는 조회 200, 나머지 셋 403. 키 원문이 남은 곳: `audit_log` 0줄 · Redis `idem:*` 0건 · 관리자 API 로그 0줄. 원문 응답의 `Cache-Control: no-store` 확인.
- 2026-12-14 admin-frontend-v2 — PR #98. 에이전트 상세의 "API 연동" 카드(`features/agent-credentials`). 키 원문은 "키 보기"를 누를 때만 받고 캐시에 두지 않는다. 전체 검사 통과(273 파일 · 1971 테스트 · build). 브라우저(백엔드 모드 · 에이전트 5): 발급 → 틀린 항목은 서버가 거절(대화상자 유지) → 허용 IP 저장 → 키 보기(닫으면 DOM 에 남지 않음) → 교체 → **화면에 보인 키로 에이전트 API 200**.
- 2026-12-14 워크스페이스 — 마감. ERD §02 · 로드맵 · `CLAUDE.md` 를 고쳤다.

### 확인하지 못한 것 · 남긴 것
- 브라우저 확인은 요소의 `click()`으로 몰았다 — 이 세션에서 자동화 도구의 마우스 클릭이 페이지에 닿지 않았다. 실제 마우스 클릭과 클립보드 복사는 사람이 한 번 눌러 봐야 한다.
- GitHub Actions(조직에서 막혀 있다).
- 교체의 멱등은 Redis 재생에만 기댄다 — 재생이 비어 있을 때 같은 요청이 다시 오면 한 번 더 교체된다(돈은 움직이지 않고, "키 보기"가 지금 키를 보여 준다).
- 교체 유예 기간 · 키 폐기(발급 없이 지우기) · 콜백 URL · HMAC 은 범위 밖 그대로다.
- 로컬 DB 는 시드 상태로 되돌렸다(확인에 쓴 에이전트 3 · 5 의 연동 정보 행 삭제 · `idem:*` 삭제). `audit_log` 의 줄은 append-only 라 남아 있다.
