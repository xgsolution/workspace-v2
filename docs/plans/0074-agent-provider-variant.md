# 0074 — 에이전트별 변형 조회 · 쓰기 API

상태: done(2026-12-17 · 계획서 0069의 순서 2 · 3 — 쓰기의 권한 `AGENT_WRITE`는 2026-12-17 사용자 결정) · 담당: 서버 @minjongi · 앞선 계획서: 0069 · 0022(실행 URL — 변형 해석) · 0058(에이전트별 게임 ON/OFF — 같은 틀) · ERD §04 `agent_provider_variant` · 로드맵 R7

## 목적 (두 문장)
에이전트는 게임사마다 변형 유형(RTP · SKIN)별로 코드 하나를 고를 수 있고 실행 URL이 그것을 읽지만, 고르는 길이 DB뿐이다(지금 0줄). 한 에이전트의 변형을 읽고 바꾸는 관리자 API 둘을 낸다(화면은 0075).

## 결정
1. **조회 `GET /admin/agents/{agentId}/provider-variants`** — `listAgentProviderVariants` · 권한 `AGENT_READ` · 응답 `{ items }`(쪽 없음 — 변형 코드가 있는 (게임사 · 유형)마다 한 줄 · 게임사 코드 → 유형 오름차순). 없는 에이전트는 404 + 10005.
2. **한 줄** = `agentId` · `providerCode` · `providerName` · `variantType` · `selectedCode`(에이전트가 고른 코드 · 고르지 않았으면 null) · `defaultCode`(게임사의 기본 코드 · 없으면 null) · `effectiveCode`(실행이 쓰는 코드 = 고른 것, 없으면 기본 — 서버가 정한다) · `updatedAt`(고른 시각 · 없으면 null) · `options`(그 게임사 · 유형의 코드 전부 — 게임사 상세의 `ProviderVariant`와 같은 형태).
3. **쓰기 `PUT /admin/agents/{agentId}/provider-variants/{providerCode}/{variantType}`** — `setAgentProviderVariant` · 권한 **`AGENT_WRITE`** · 본문 `variantCode`(글자 · **null이면 고른 것을 지워 게임사 기본으로**) + `reason`(필수 · 500자) · `X-Idempotency-Key` · 응답은 바뀐 한 줄.
4. **규칙**: 없는 에이전트 · 게임사 404 + 10005 · 그 게임사 · 유형에 없는 코드 422 `AGENT_VARIANT_CODE_UNKNOWN` · 꺼진 코드(`provider_variant.enabled = false`) 422 `AGENT_VARIANT_CODE_DISABLED`(그 코드로는 어떤 게임도 실행되지 않는다) · 지금과 같은 값 422 `AGENT_VARIANT_UNCHANGED`(고르지 않은 것을 다시 지우는 것 포함). **기본 코드를 고르는 것은 바뀌는 것이다**(게임사가 기본을 바꿔도 따라가지 않게 못 박는다).
5. **행만 넣고 · 고치고 · 지운다.** 효과는 실행 URL의 변형 해석(0022)이 다음 실행부터 낸다 — **그 에이전트만**(하부 에이전트 · 다른 에이전트는 그대로) · **진행 중인 세션은 실행 때 고정한 변형 그대로** · 잔액은 움직이지 않고 게임사를 부르지 않는다. 고른 코드가 어떤 게임에 없으면 그 게임의 실행은 10008이다(다른 코드로 바꿔 주지 않는다 — 0022 그대로 · 게임별 가능 여부는 이 API가 보지 않는다).
6. 같은 에이전트의 변형 쓰기는 에이전트 행의 잠금(`FOR NO KEY UPDATE`)으로 줄을 선다. 사유 · 바꾼 관리자는 감사 로그에만 남는다(대상 종류 `agent_provider_variant` · 대상 ID = 에이전트 ID · 표에는 열이 없다). **마이그레이션 · 새 인덱스 없음**(PK `(agent_id, provider_code, variant_type)`).
7. 비활성 에이전트 · 점검 중인 게임사의 것도 바꿀 수 있다(따로 도는 값이다).

## 계약 변경 · 서버 — xgs-api-v2
- [x] `AgentVariantController` · DTO `AgentProviderVariant` · `AgentProviderVariantList` · `AgentProviderVariantRequest` · 스냅샷
- [x] `domain/provider`: `AgentProviderVariant` · `AgentProviderVariantChange` · `AgentProviderVariantRepository` · `AgentProviderVariantService`
- [x] 테스트: `AgentProviderVariantApiTest` · `AgentProviderVariantIT`(쓴 값을 실행의 변형 해석이 읽는지까지)
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에 붙여 확인

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 xgs-api-v2 — PR #95 머지(시그니처와 구현을 한 PR로).
  - 확인한 것: Docker(JDK 25) 빌드 + 통합 테스트 통과(`AgentProviderVariantIT` 4 — 쓴 값을 실행의 변형 해석이 읽는지 · 다른 에이전트는 그대로인지 · 고른 코드가 없는 게임은 풀리지 않는지 포함 · `AgentProviderVariantApiTest` 6 · `ContractConformanceTest` 2 · 실패 0). 로컬 실제 DB + 관리자 API: 조회 두 줄 · 고르기 → DB 한 줄 · 같은 값 · 없는 코드 · 꺼진 코드 · 다른 유형의 코드 422(규칙 코드) · 없는 게임사 · 에이전트 404 · 사유 없음 400 · 지우기 → DB 0줄 · 다시 지우기 422 · 세션 없음 401 · `viewer` 조회 200 / 쓰기 403 · 감사 로그(대상 · 사유 · 앞뒤 상태 · 거절된 쓰기도) · 오류 로그 0.
  - 확인하지 못한 것: GitHub Actions(조직 설정) · 에이전트 API의 실행 URL을 실제로 불러 본 것은 아니다(변형 해석의 SQL까지 — 통합 테스트) · 같은 에이전트에 동시에 온 두 쓰기(잠금은 코드로만).
  - 남은 것: 게임마다 그 코드로 실행되는지를 보여 주는 조회 · 하부 에이전트에 한 번에 적용은 만들지 않았다.
