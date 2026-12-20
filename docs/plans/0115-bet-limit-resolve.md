# 0115 — 한도 풀어 보기 조회

상태: done (2026-12-20) · 담당: 서버 @minjongi · 로드맵 R5 · ERD: §04(한도 한 테이블) · 앞선 계획서: 0070(베팅 한도 조회) · 0111(당첨 한도) · 0113(한도 표의 쓰기)

## 무엇을 · 왜
한도 표의 목록(0070)은 조건이 열과 전체 일치라 "이 회원이 이 게임을 하면 어느 줄이 걸리는가"에 답하지 못한다 — 운영자가 축의 우선순위(회원 > 게임 > 분류 > 게임사 > 에이전트 > 전역)를 손으로 따져야 한다. 회원 · 게임 · 통화를 주면 **당첨 한도가 읽는 것과 같은 규칙으로** 맞는 줄을 풀어 답하는 조회 하나를 만든다. 화면은 계획서 0116.

## 계약 변경
관리자 API(스냅샷) — 새 오퍼레이션 하나 · 권한 `CONFIG_READ`(새 권한이 아니다).
- `resolveBetLimits` `GET /admin/bet-limits/resolved?memberId=&gameId=&currency=`(셋 다 필수) → `ResolvedBetLimits`
  - 풀어 본 대상: `memberId` · `externalUserId` · `walletId` · `agentId` · `agentName` · `providerCode` · `gameId` · `gameCategory` · `currency`
  - `matches`: 축이 전부 맞는 우리 한도(`PLATFORM`)의 줄 전부 — 좁은 축부터 · 한 줄은 `axis`(`MEMBER` · `GAME` · `CATEGORY` · `PROVIDER` · `AGENT` · `GLOBAL`) + `limit`(`BetLimit` — 목록의 한 줄과 같은 형태)
  - `winCap`: 당첨 한도가 읽는 줄(`matches` 가운데 최대 당첨이 있는 첫 줄 — 같은 `axis` + `limit`) · 없으면 null

## 결정
1. **규칙은 당첨 한도(0111)와 같다** — 그 통화의 `PLATFORM` 줄 가운데 축이 전부 맞는(빈 축 = 전체) 것 · 에이전트는 회원의 에이전트(상위의 한도를 물려받지 않는다) · 게임사 · 분류는 게임의 것. 축 이름도 같은 글자다. 통합 테스트가 `winCap`과 `findPlatformWinCap`이 같은 줄을 고르는지 견준다.
2. **최대 당첨이 없는 줄도 `matches`에 싣는다**(최소 · 최대 베팅만 있는 줄 — 지금 판정이 읽지 않지만 걸려 있는 줄이다). `winCap`은 그 가운데 최대 당첨이 있는 가장 좁은 줄이다.
3. **세션의 한도는 여기에 없다** — 실행 URL의 `maxWinningAmount`는 세션마다의 값이고, 실제 지급의 한도는 그것과 `winCap` 가운데 더 작은 쪽이다. 설명에 적는다.
4. 없는 회원은 404 + 10001 · 없는 게임은 404 + 10005. 통화는 모양만 본다(모르는 통화는 맞는 줄이 없다).
5. 게임사의 베팅라인 프리셋(`PROVIDER_CODE`)은 싣지 않는다(실행 URL의 `limit`이 고르는 것이다).
6. 읽기 전용 · 마이그레이션 · 새 인덱스 없음(표가 작아 읽으며 거른다 — 0111과 같다). 에이전트 세션에는 열지 않는다.

## 서버 — xgs-api-v2
- [x] 시그니처 PR: `BetLimitController.resolveBetLimits`(501) · `ResolvedBetLimits` · 스냅샷 (xgs-api-v2 #120)
- [x] `BetLimitQueryService.resolve` · `BetLimitRepository.findMatching` · 컨트롤러 본문 (xgs-api-v2 #121)
- [x] 테스트: 통합(축의 순서 · `findPlatformWinCap`과 같은 줄 — `BetLimitResolveIT` · 앱 계정) · API
- [x] 문서: 백엔드 `CLAUDE.md`
- [x] 완료 조건: Docker 빌드(통합 테스트 포함) — **한 번에 전체가 초록인 빌드는 얻지 못했다**(아래 세션 로그)

## 프론트 — admin-frontend-v2
계획서 0116.

## 하지 않는 것
세션의 한도까지 합친 "이 세션의 실제 한도" · 에이전트만 주는 조회(회원 없이) · 프리셋 풀어 보기 · 베팅 한도의 판정.

## 세션 로그
- 2026-12-20 워크스페이스 — 계획서 작성(사용자 선택: "한도 풀어 보기 조회").
- 2026-12-20 xgs-api-v2 — 시그니처 #120 · 구현 #121 머지. 응답은 풀어 본 대상 + `matches`(맞는 줄 전부 · 좁은 축부터) + `winCap`(최대 당첨이 있는 첫 줄). `findMatching`은 `findPlatformWinCap`과 조건 · 순서 · 축 이름이 같아야 한다(쿼리가 둘이다 — IT가 조합마다 견준다). 마이그레이션 · 새 인덱스 없음.
- 2026-12-20 확인 — 전체 빌드(통합 테스트 포함): 1326개 가운데 `WalletApiTest` 23개만 실패했고 원인은 **이 PC의 메모리 부족**이다(`java.io.IOException: Cannot allocate memory` — 컨테이너가 Windows 폴더 마운트의 클래스 파일을 읽다 실패 → 컨텍스트가 뜨지 못함). 나머지 모듈(도메인 통합 테스트 포함)은 실패 0. 같은 마운트에서 `:app-admin-api:test`를 다시 돌린 두 번은 매번 다른 클래스 하나가 같은 원인으로 실패했다(컴포넌트 스캔 실패가 WARN으로 넘어가 컨트롤러 없이 뜬 컨텍스트 → 로그인이 403). **소스를 컨테이너 안으로 복사해**(마운트를 거치지 않고) 돌리니 337개 · 실패 0이다. #120에 "재현되지 않는 순서 의존 실패"로 적은 `ReceivableLimitApiTest`의 로그인 403도 같은 원인으로 보인다(그때의 결과 파일은 없어 확인하지 못했다).
- **다음 세션이 알 것**: 관리자 API 테스트에서 한 클래스 전체가 로그인 403으로 실패하면 먼저 테스트 결과 XML에서 `Cannot allocate memory`를 찾는다 — 코드가 아니라 마운트 읽기 실패다. 그때는 소스를 컨테이너 안으로 복사해 돌린다(`-v 레포:/w:ro` → `tar`로 `/b`에 풀고 거기서 `gradle`). 백엔드 빌드와 프론트 검사를 동시에 돌리지 않는다.
