# 0101 — 에이전트 쪽 관리자 로그인 ⑤ 에이전트 관리자의 계정 관리 (API)

상태: agreed(2026-12-18 · 사용자 결정 2026-12-17 · 2026-12-18) · 담당: 서버 @minjongi · 앞선 계획서: 0093(계정 · 계정 관리) · 0095(`AgentScope`) · 0099(자기 에이전트만의 쓰기)

## 목적 (두 문장)
에이전트 쪽 관리자(`AGENT_ADMIN`)가 자기 에이전트와 그 모든 하부의 관리자 계정을 보고 관리하며, **자기 에이전트의** 계정을 만들게 한다. 운영자 세션의 동작은 바뀌지 않는다.

## 사용자 결정
- (2026-12-17) 에이전트 관리자도 자기 에이전트의 계정을 관리한다.
- (2026-12-18) **계정 만들기는 자기 에이전트 소속만**이다. **자기 + 모든 하부의 계정은 조회하고 관리한다**(비활성 · 활성 · 역할 · 잠금 풀기 · 비밀번호 초기화).
- (2026-12-18) 에이전트 관리자가 줄 수 있는 역할은 **둘 다**(`AGENT_ADMIN` · `AGENT_STAFF`).
- (2026-12-18) **보호 규칙은 두지 않는다** — 자기 자신에 대한 쓰기 · 마지막 관리자의 비활성도 막지 않는다(관리자가 없어진 에이전트는 상위 에이전트의 관리자나 운영자가 푼다).
- (2026-12-18) 화면은 새 메뉴 화면이다(계획서 0102).

## 결정 (구현)
1. **이미 있는 일곱을 연다**(`@AgentScoped` · 주소 · 권한 · 본문 그대로 — `/admin/agents/{agentId}/admin-users`): `listAgentAdminUsers`(`AGENT_ACCOUNT_READ`) · `createAgentAdminUser` · `disableAgentAdminUser` · `enableAgentAdminUser` · `setAgentAdminUserRole` · `unlockAgentAdminUser` · `resetAgentAdminUserPassword`(`AGENT_ACCOUNT_WRITE`). 두 권한은 V0054부터 `AGENT_ADMIN`에게 있다 — **마이그레이션이 없다.** `AGENT_STAFF`에게는 없어 그 계정은 403이다.
2. **범위는 주소의 에이전트에 건다**: 주소의 `agentId`가 세션의 범위(자기 + 하부 · `AgentScope`) 밖이면 404 + 10005(없는 에이전트와 가르지 않는다). 계정은 지금처럼 주소의 에이전트와 함께 찾는다.
3. **만들기는 자기 에이전트만**: 에이전트 세션은 주소의 `agentId`가 세션의 에이전트 자신일 때만 된다 — 하부(범위 안)는 403 + 10003, 범위 밖은 404 + 10005(0099의 충전 요청과 같은 규칙 · 같은 예외).
4. **관리 다섯은 범위 안이면 된다** — 하부 에이전트의 계정도 비활성 · 활성 · 역할 변경 · 잠금 풀기 · 비밀번호 초기화를 한다. **하부 계정을 초기화하면 임시 비밀번호가 상위의 관리자에게 보인다**(운영자가 초기화할 때와 같다 — 감사 로그에 남는다).
5. **보호 규칙이 없다**: 자기 자신을 비활성 · 초기화 · 직원으로 내릴 수 있다(그 세션은 세션 세대가 올라 다음 호출에서 끊긴다). 줄 수 있는 역할은 범위가 `AGENT`인 것 전부다(지금 판정 그대로).
6. **새 조회 둘**(권한 `AGENT_ACCOUNT_READ` · `@AgentScoped` · 화면이 쓴다):
   - `listAgentAdminAccounts` `GET /admin/agent-admin-users` — 에이전트를 가로지르는 계정 목록(page 방식 · 계정 ID 오름차순 · 조건 `agentId` · `status` · `roleCode` — 전체 일치). 세션의 범위를 SQL의 조건으로 건다(운영자는 전체). 범위 밖을 가리키는 `agentId`는 빈 목록.
   - `listAgentAccountRoles` `GET /admin/agent-admin-roles` — 에이전트 쪽 계정에 줄 수 있는 역할(범위가 `AGENT`인 것 · 코드 · 이름 · 쪽 없음). 역할은 에이전트의 데이터가 아니라 좁힐 것이 없다 — 운영자용 `listAdminRoles`(`ADMIN_READ`)를 에이전트 세션에 열지 않으려고 따로 둔다.
7. **계정 한 줄에 `agentName`이 는다**(`AgentAdminUserSummary` · 필수 — 여러 에이전트의 계정이 한 표에 나온다).
8. 감사 로그는 인터셉터가 쓰는 그대로다(행위자 종류 `AGENT_ADMIN` · 대상 `agent_admin_user`). 임시 비밀번호의 규칙(응답에 한 번 · 멱등 저장 없음)은 그대로다. 새 인덱스 없음 — 표가 작고 범위의 조건은 `agent_admin_user_agent_ix`를 탄다.

## 계약 변경
- 일곱 오퍼레이션에 `x-agent-scoped: true` · `createAgentAdminUser`의 403 설명.
- 새 오퍼레이션 `listAgentAdminAccounts` · `listAgentAccountRoles`와 그 응답.
- `AgentAdminUserSummary.agentName`(필수) 추가.

## 서버 — xgs-api-v2
- [ ] `domain`: 계정 서비스 · 리포지토리에 범위(주소의 에이전트 · 가로지르는 목록) · 자기 에이전트만의 만들기 · 줄 수 있는 역할 목록 · `agentName`
- [ ] `app-admin-api`: 컨트롤러 일곱 메서드 · 새 조회 둘 · `@AgentScoped` · DTO · 스냅샷
- [ ] 테스트: API(열린 오퍼레이션 목록 · 범위 전달 · 하부 만들기 403 · 직원 403) · IT(범위의 SQL · 범위 밖 404)
- [ ] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에서 에이전트 계정으로 조회 · 만들기 · 관리

## 통합 검증 (상위 폴더)
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 하지 않는 것
보호 규칙(자기 자신 · 마지막 관리자) · 계정 지우기 · 로그인 ID 바꾸기 · 에이전트 계정의 2단계 인증 · 하부 에이전트를 대신한 계정 만들기 · 에이전트 세션의 감사 로그 · 로그인 이력 조회.

## 세션 로그
- 2026-12-18 워크스페이스 — 계획서 작성.
