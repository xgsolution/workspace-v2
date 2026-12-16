# 0070 — 베팅 한도 조회 API

상태: done(2026-12-17 · xgs-api-v2 PR #93 · 계획서 0069의 순서 1 — 사용자가 시작을 승인 · 형태는 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 서버 @minjongi · 앞선 계획서: 0069(R7의 남은 화면) · 0022(실행 URL의 베팅라인) · ERD §02 `bet_limit` · 로드맵 R7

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
- [x] `BetLimitController` · DTO `BetLimit` · `openapi/admin-api.json` 스냅샷(시그니처와 구현을 한 PR로 — 읽기 하나)

## 서버 — xgs-api-v2
- [x] `domain/provider`: `BetLimitSearch` · `BetLimit` · `BetLimitRepository` · `BetLimitQueryService`
- [x] 테스트: `BetLimitApiTest` · `BetLimitQueryIT`
- [x] 완료 조건: Docker `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` · 로컬 실제 DB에 붙여 확인

## 프론트 — admin-frontend-v2
- 없음(다음 계획서 — `/provider/limit`의 백엔드 모드).

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 xgs-api-v2 PR #93 머지(main `2a14ddd` · 브랜치 커밋 `0bf70db`).
  - **함께 고친 것**: 첫 빌드에서 `:app-admin-api:test`가 `OutOfMemoryError: Java heap space`로 멈췄다 — 앱 테스트는 클래스마다 `@MockitoBean` 조합이 달라 Spring 컨텍스트를 나눠 쓰지 못하는데 기본 캐시(32개)대로 쌓이다가 클래스가 33개가 되며 힙(512MB)이 찼다. 루트 `build.gradle.kts`의 테스트 태스크에 `spring.test.context.cache.maxSize = 8`을 주었다(힙은 키우지 않았다).
  - **확인한 것**: Docker(JDK 25) `gradle updateOpenApi` · `gradle build :persistence:test :domain:test -PintegrationTests=true` 통과 — `BetLimitQueryIT` 4 · `BetLimitApiTest` 4 · `ContractConformanceTest` 2 · 실패 0. 로컬 실제 DB + 관리자 API(시드의 프리셋 둘 + 넣은 우리 한도 셋 · 끝에 지웠다): 조건 없음 5줄(줄 ID 순서) · `source` 3 / 2 · `currency=USD` 1 · `providerCode` DEV_LIVE 1 / DEV_SLOT 3(전체에 걸린 줄은 안 나옴) · `agentId=3` 1 · `agentId=2&memberId=4` 1 · `gameId` 1 · 없는 에이전트 0 — 모두 DB와 같음. 쪽 2줄씩 2 · 2 · 1 · 0(전체 5). 금액은 글자열(`"100"` · `"250.5"` · `"1000000.25"`) · 미지정 null. 세션 없음 401 · 틀린 입력 여섯 가지 400 + 10013. 관리자 API 오류 로그 0.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · `CONFIG_READ`가 없는 계정의 403(시드의 세 계정이 모두 갖고 있다 — 테스트로만) · 줄이 많을 때의 속도(설정 표라 작다고 보았다).
  - **남은 것**: 쓰기(계획서 0069의 정할 것 ③ 뒤) · "이 에이전트 · 이 게임에 적용되는 한도"를 풀어 주는 조회(그 판정이 생긴 뒤).
