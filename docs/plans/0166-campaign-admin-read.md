# 0166 — 캠페인의 관리자 조회와 화면

상태: done · 담당: 계약 · 서버 · 프론트 Claude · 이슈: — · 마스터플랜: §관리자 사이트 · ERD: §캠페인 · 계획서 0069의 14번 줄 · 앞 계획서 [0165](0165-campaign-agent-api.md)

## 목적 (두 문장)

에이전트들이 에이전트 API(계획서 0165)로 만든 캠페인을 운영자가 볼 길이 없었다 — 관리자 사이트의 `/campaign/list`는 목 모드의 레거시 화면뿐이었다.
관리자 API에 캠페인의 조회 둘을 두고 그 화면을 백엔드 모드로 연다.

## 결정

이 계획서의 범위와 모양은 **사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23):

1. **읽기만이다** — 관리자의 쓰기(만들기 · 상태 바꾸기 · 지우기 · 등록)는 없다. 캠페인은 에이전트가 만든 그 에이전트의 것이고 쓰는 길은 에이전트 API다. 레거시 화면의 쓰기는 목 모드에만 남는다.
2. **권한은 `AGENT_READ`다**(새 권한 없음 — 마이그레이션 없음). 플랫폼 역할 셋이 모두 가진 코드다.
3. **에이전트 세션에는 열지 않았다**(`@AgentScoped` 없음 — 좁히지 않는다). 에이전트는 에이전트 API로 자기 캠페인을 본다.
4. **에이전트가 지운 캠페인은 나오지 않는다**(한 건은 404 + 10005).
5. **에이전트 API와 달리 이름으로 낸다** — 종류 · 지급 방식 · 상태는 이름 그대로, 금액은 실제 금액의 십진 문자열(공통 규칙), 시각은 UTC.
6. **한 건의 등록 건은 나중 것부터 200줄까지**(넘치면 `registrationsTruncated`). 등록 건의 쪽 · 회원이나 게임으로 찾는 조건은 없다.
7. **화면은 같은 주소의 백엔드 모드다** — `/campaign/list`(목록) · `/campaign/list/{campaignId}`(한 건). 메뉴 항목은 이미 있던 "캠페인"이고 목은 없다(목 모드는 레거시 화면 그대로).
8. **화면은 "지금은 게임사에 전달하지 않는다"고 적는다**(계획서 0165 — 등록 건은 "등록됨"으로 남는다).

## 계약 변경 — xgs-api-v2

- [x] `listCampaigns` `GET /admin/campaigns` — page 방식 · 나중에 만든 것부터 · 조건 `agentId` · `status`(`PENDING` | `ACTIVE` | `INACTIVE`) · `type`(`FREE_SPIN` | `FREE_CHIP`) · `currency`(전체 일치) → `CampaignSummary`(`campaignId` · `campaignCode` · `agentId` · `agentName` · `name` · `type` · `payMethod` · `status` · `currency` · `gameCategory?` · `numOfRounds` · `betAmountPerRound?` · `startAt` · `endAt` · `gameCount` · `registrationCount` · `createdAt`)
- [x] `getCampaign` `GET /admin/campaigns/{campaignId}` → `CampaignDetail`(`campaign` · `games[]` — `providerCode` · `gameId` · `name` · `nameKo?` · `createdAt` · `registrations[]` — `registrationId` · `memberId` · `externalUserId` · `campaignRounds` · `remainingRounds` · `status` · `winAmount` · `createdAt` · `updatedAt?` · `registrationsTruncated`)
- [x] 권한 `AGENT_READ` · 스냅샷 `openapi/admin-api.json`(더하기만)

## 서버 — xgs-api-v2 (PR #173)

- [x] `domain/campaign`의 `CampaignQueryService` · `CampaignQueryRepository` · `CampaignOverview` · 관리자 API `CampaignController` · DTO
- [x] 테스트: 관리자 `CampaignApiTest`(5) · `CampaignIT`(10) · 계약 테스트
- [x] 마이그레이션 · 새 인덱스 · 새 권한 없음 · `CLAUDE.md`

## 프론트 — admin-frontend-v2 (PR #188)

- [x] `pnpm api:sync`(관리자 · 에이전트 API 스냅샷의 사본 · 생성 타입)
- [x] `features/campaign-list` — `schema.ts` · `list-params.ts` · `search-fields.ts` · `api.ts` · `queries.ts` · `campaign-list-table.tsx` · `campaign-detail-view.tsx`(폴더와 사전의 이름이 `campaigns` · `campaignList`가 아니다 — 레거시 화면이 쓰고 있다 · 사전은 `campaignDirectory`)
- [x] 두 페이지가 모드로 갈린다(목 모드 = 레거시 `features/campaigns`) · `config/backend-screens.ts`에 `/campaign/list` → `AGENT_READ`(에이전트 세션에는 닫혀 있다)
- [x] 값은 서버 값 그대로(금액은 십진 문자열 · 시각은 UTC · 게임 수와 등록 건 수는 서버가 센 값) · 종류 · 방식 · 상태는 사전의 이름 · 링크는 열 수 있는 화면에만
- [x] 다섯 사전 · 테스트 넷 · README · `CLAUDE.md`

## 완료 조건

- [x] 백엔드: `updateOpenApi` · `build` · 관리자 `CampaignApiTest`(5) · `CampaignIT`(10) · 관리자 API 계약 테스트 통과
- [x] 프론트: `format:check` · `typecheck` · `lint` · `vitest`(440 파일 · 3301 테스트) · `build` 통과

## 하지 않은 것 · 확인하지 못한 것

- 백엔드 모드의 실제 앱 확인(브라우저) · 전체 통합 테스트 묶음은 돌리지 않았다(로드맵의 5번).
- 관리자의 쓰기 · 지운 캠페인의 조회 · 등록 건의 쪽과 조건 · 에이전트 세션의 화면은 없다.
- 운영자가 캠페인을 끄거나 지워야 하는 일이 생기면 쓰기를 따로 정한다(권한 · 사유 · 감사 로그).
