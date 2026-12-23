# 0165 — 캠페인(프리 라운드)의 에이전트 API

상태: done(줄을 적는 데까지 — 게임사 전달은 없다) · 담당: 계약 · 서버 Claude · 이슈: — · 마스터플랜: §에이전트 API · ERD: §캠페인(`campaign` · `campaign_game` · `campaign_registration` — V0010) · 계획서 0069의 14번 줄 · 레거시 분석 `docs/reference/api-analysis.md`(캠페인)

## 목적 (두 문장)

레거시 에이전트 API에는 에이전트가 프리 스핀 · 프리 칩 캠페인을 만들고 게임과 회원을 등록하는 열 오퍼레이션이 있었고, V2에는 표(V0010)만 있고 API가 없었다.
그 열 오퍼레이션을 레거시의 주소 그대로 받아 **캠페인 · 올린 게임 · 등록 건을 적는 데까지** 만든다 — 게임사에 프리 라운드를 전달하는 것은 게임사별 어댑터의 일로 남긴다.

## 결정

- **사용자 결정 2026-12-23**: 계획서 0069의 남은 C 줄을 게임사 등록 → 게임 등록 → **캠페인** → 메일 발송 순서로 한다.
- 이 계획서의 범위와 모양은 **사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23):

1. **줄만 적는다 — 게임사에 전달하지 않는다.** 등록 건은 `REGISTERED`로 남고 회원에게 프리 라운드가 주어지지 않는다. 등록 건의 상태 전이 · 만료 잡 · 보너스 콜백과 등록 건을 잇는 것(`campaign_registration_id`)도 없다. 게임사의 프리 라운드 API는 게임사 매뉴얼에서만 만든다(지어내지 않는다) — 스웨거의 설명과 관리자 화면이 그렇게 적는다.
2. **주소는 레거시 v1의 것이다** — `POST /api/v1/campaign` · `PATCH …/{id}` · `GET /api/v1/campaign` · `GET …/{id}` · `DELETE …/{id}` · `PATCH …/{id}/status` · `POST · GET …/{id}/user` · `POST · GET …/{id}/game`.
3. **에이전트는 자기 캠페인만 다룬다** — 에이전트 ID는 인증에서만 오고, 남의 것 · 지운 것 · 없는 것은 모두 422 + 10005다(하부 에이전트의 것도 없다).
4. **종류와 통화는 만든 뒤 바뀌지 않는다.** 고치기(PATCH)는 준 값만 바꾼다(이름 · 지급 방식 · 기간 · 라운드 수 · 금액). 이미 등록된 건의 라운드 수는 소급하지 않는다.
5. **상태**는 만들면 `PENDING`이고 1 = 켜기 · 2 = 끄기만 받는다(대기로 되돌리지 못한다). 켜려면 라운드 수 ≥ 1이고 게임이 하나는 있어야 한다(아니면 10005). 이미 그 상태면 그대로 200.
6. **지우기는 표시다**(`deleted_at`) — 진행 중(`IN_PROGRESS`)인 등록 건이 있으면 10005. 지운 캠페인은 어떤 조회에도 없다.
7. **회원 등록**: 그 에이전트의 회원이 아니면 404 + 10001 · **라운드 수를 아직 정하지 않은 캠페인(0)은 10005**(점검에서 더했다 2026-12-23 · PR #174 — 0라운드짜리 등록 건은 나중에 라운드 수를 정해도 채워지지 않는다) · 기간이 끝난 캠페인은 10005 · **같은 회원을 여러 번 등록할 수 있고 그때마다 새 줄이다**(회원의 차단 · 캠페인의 상태는 보지 않는다).
8. **게임 올리기**: 공개된 게임사의 게임이 아니거나 캠페인을 지원하지 않는 게임(`supports_campaign`)이면 403 + 10008 · 이미 올린 게임과 게임사가 다르면 403 + 10009 · 이미 올라 있으면 그대로 200. 처음 올린 게임의 분류가 캠페인의 분류가 된다. 내리는 길은 없다.
9. **쓰기 여섯은 `X-Idempotency-Key`가 필수다** — 선택인 레거시 쓰기 일곱에 넣지 않았다(주소에 번호가 실려 "메서드 경로" 전체 일치의 예외 목록으로 풀 수 없고, 회원 등록은 다시 보내면 줄이 하나 더 생긴다). **레거시 에이전트에게는 바뀐 점이다.**
10. **응답은 레거시의 틀이다** — 종류 · 지급 방식 · 상태는 숫자 코드(상태 1 켜짐 · 2 꺼짐 · 3 대기), `startDate` · `endDate`는 에이전트 타임존의 글자(`yyyy-MM-dd HH:mm:ss` — 요청은 오프셋 있는 ISO 8601도 받는다), `createAt` · `updateAt`은 UTC. **금액 둘(`betAmountPerRounds` · `campaignWinAmount`)은 JSON number · 에이전트 표현이다**(이름 붙은 예외 — 요청 둘 · 응답 둘).
11. **CORS의 허용 메서드에 `PATCH` · `DELETE`가 늘었다**(API 문서 화면의 시험 호출이 캠페인을 부를 수 있게).

## 매뉴얼 원문 없이 정한 것 (레거시 에이전트를 옮기기 전에 원문과 맞춰 볼 것)

레포에 레거시 매뉴얼의 원문이 없어 `docs/reference/api-analysis.md`의 분석에 없던 것은 우리가 정했다.

- 응답의 필드 가운데 분석에 없던 것: `registrationId` · `userId` · `providerCode` · `gameCategory` · `numOfRounds` · `payMethod` · `totalCount`
- 등록 건의 상태를 이름(`REGISTERED` …)으로 내는 것
- 레거시의 `gameType` 숫자 코드와 `loginId` · `name` · `opApiId`를 싣지 않는 것
- 만들기의 응답이 캠페인 한 줄 전부인 것 · 캠페인 코드의 모양(접두 `CFS` | `CFC` + 번호 8자리)
- 목록의 파라미터(`pageStart` 쪽 번호 · `pageSize` 1~100 · 기본 20 · `order` 1 = 먼저 만든 것부터 | 2 = 나중 것부터 · 기본 2) · 등록 건 목록의 1000줄 상한

## 계약 변경 — xgs-api-v2

- [x] 에이전트 API 오퍼레이션 열: `createCampaign` · `updateCampaign` · `listCampaigns` · `getCampaign` · `deleteCampaign` · `setCampaignStatus` · `addCampaignUser` · `listCampaignUsers` · `addCampaignGame` · `listCampaignGames`
- [x] 스냅샷 `openapi/agent-api.json`(더하기만) · 계약 테스트의 `LEGACY_NUMBERS`에 넷

## 서버 — xgs-api-v2 (PR #172)

- [x] `domain/campaign`(`CampaignService` · `CampaignRepository` · `Campaign`) · 에이전트 API `CampaignController` · DTO
- [x] `AgentCorsFilter`의 허용 메서드
- [x] 테스트: `CampaignApiTest`(7) · `CampaignIT`(9) · `AgentCorsApiTest` · 계약 테스트
- [x] 점검(2026-12-23 · PR #174): 라운드 수를 정하지 않은 캠페인의 회원 등록은 10005 · 시작 · 끝 시각이 1970년 앞이나 9999년 뒤면 10013(전에는 저장에서 500) · 프론트의 스냅샷 사본 동기화(PR #189)
- [x] 마이그레이션 · 새 인덱스 없음(표는 V0010) · `CLAUDE.md`

## 프론트 — admin-frontend-v2

- [x] 에이전트 API 스냅샷의 사본만 받았다(`pnpm api:sync` — API 문서 화면에 캠페인이 나온다 · PR #188). 화면은 계획서 0166.

## 완료 조건

- [x] 백엔드: `updateOpenApi` · `build` · `CampaignApiTest`(7) · `CampaignIT`(9) · 에이전트 API 계약 테스트 통과

## 하지 않은 것 · 확인하지 못한 것

- **게임사 전달이 없다** — 캠페인을 켜고 회원을 등록해도 게임에서 프리 라운드가 주어지지 않는다. 게임사별 어댑터가 그 게임사의 매뉴얼로 만들 일이다(어느 게임사부터 할지는 정하지 않았다 — 게임사별 문서 `docs/providers/`에 프리 라운드의 내용이 아직 없다).
- 등록 건의 상태 전이 · 만료 · 등록 건의 취소 · 올린 게임 내리기 · 하부 에이전트의 캠페인 · 에이전트 API의 감사 로그는 없다.
- 레거시 매뉴얼 원문과 맞춰 보지 못했다(위 절).
- 전체 통합 테스트 묶음 · 실제 에이전트의 호출로는 확인하지 않았다.
