# 0070 — 베팅 한도 조회 API

상태: agreed(2026-12-17 · 계획서 0069의 순서 1 — 사용자가 시작을 승인 · 형태는 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 서버 @minjongi · 앞선 계획서: 0069(R7의 남은 화면) · 0022(실행 URL의 베팅라인) · ERD §02 `bet_limit` · 로드맵 R7

## 목적 (두 문장)
`bet_limit`에 무엇이 들어 있는지 관리자가 볼 길이 없다 — 실행 URL이 10010으로 거절해도 어떤 베팅라인 코드가 맞는 값인지 DB를 열어야 안다. 그 표를 읽는 관리자 API 하나를 낸다(화면은 다음 계획서).

## 결정
1. **`GET /admin/bet-limits`** — `listBetLimits` · page 방식(`{ items, total, page, pageSize }` · 설정 표라 작다) · 권한 **`CONFIG_READ`**(게임사 · 게임 조회와 같은 급 — 새 권한 코드 없음).
2. **순서는 줄 ID 오름차순**(넣은 순서). 정렬 조건은 받지 않는다.
3. **조건은 여섯이고 그 열과 전체 일치다** — `source`(`PLATFORM` · `PROVIDER_CODE`) · `agentId` · `memberId` · `providerCode` · `gameId` · `currency`. **빈 축(전체)의 줄은 조건에 걸리지 않는다** — `agentId = 3`은 에이전트 3이 적힌 줄만 고른다. "이 에이전트 · 이 게임에 실제로 적용되는 한도"를 풀어 주는 조회가 아니다(그 판정이 아직 없다 — 아래 5).
4. **한 줄** = `bet_limit`의 줄 + 에이전트 이름 + 회원의 두 ID(`externalUserId` · `walletId`). 금액 셋(`minBet` · `maxBet` · `maxWin`)은 실제 금액의 십진 문자열이고 미지정이면 null. 게임사의 베팅라인 코드는 `limitCode`로 낸다(열 이름 `provider_limit_code`).
5. **지금 판정에 쓰이는 것은 프리셋(`PROVIDER_CODE`)뿐이라고 API 설명에 적는다** — 실행 URL의 `limit`이 그 게임사 · 통화의 프리셋 코드여야 한다(아니면 10010 · `LaunchRepository.limitExists`). `PLATFORM` 줄과 최대 당첨은 어떤 판정도 읽지 않는다(당첨 한도 D06은 미구현).
6. 한 건 조회 · 쓰기 · 마이그레이션 · 새 인덱스는 없다. 쓰기는 계획서 0069의 정할 것 ③ 뒤다.

## 계약 변경 — xgs-api-v2
- [ ] `BetLimitController` · DTO `BetLimit` · `openapi/admin-api.json` 스냅샷(시그니처와 구현을 한 PR로 — 읽기 하나)

## 서버 — xgs-api-v2
- [ ] `domain/provider`: `BetLimitSearch` · `BetLimit` · `BetLimitRepository` · `BetLimitQueryService`
- [ ] 테스트: `BetLimitApiTest` · `BetLimitQueryIT`
- [ ] 완료 조건: Docker `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` · 로컬 실제 DB에 붙여 확인

## 프론트 — admin-frontend-v2
- 없음(다음 계획서 — `/provider/limit`의 백엔드 모드).

## 통합 검증 (상위 폴더)
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
