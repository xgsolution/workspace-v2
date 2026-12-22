# 0148 — Pragmatic Play 어댑터 ①: Seamless Wallet API의 콜백을 받는다

상태: done (2026-12-22 — ① 단계 · 남긴 것은 아래) · 담당: 백엔드 @minjongi · 앞선 계획서: 0147(1차 게임사 3사) · 0021(콜백 파이프라인 — 어댑터 키트) · 0023 · 0024 · 0033 · 0119(판정)
근거 문서: `docs/provider-manual/L_PPs/`(= `R_PPs/`)의 "Integration API specification" 3.254 — III 장 Seamless Wallet API(3.2 hash · 3.3–3.16 메서드 · 3.17 오류 코드). 매뉴얼 파일은 git에 없다.

## 무엇을 · 왜
첫 실제 게임사 어댑터다. 게임사 코드 `L_PPs`(라이브) · `R_PPs`(슬롯)의 콜백을 `xgs-api-v2`의 콜백 앱이 받아 이미 있는 판정(세션 인증 · 잔액 조회 · 차감 · 지급 · 취소 · 라운드 종료 · 보너스)에 잇는다. 어댑터 키트(0021)가 실제 게임사의 형식에 맞는지를 여기서 쟀다 — **도메인 · 진입점 · 마이그레이션 · 스웨거 스냅샷을 바꾸지 않고 들어갔다.**

## 사용자가 정한 것 (2026-12-22)
- `L_PPs` · `R_PPs`는 같은 프로바이더이고 연동 방식이 같다. **API 키(secret key)는 코드마다 따로 발급되고 콜백 경로도 코드마다 따로다.**
- 콜백 주소의 게임사 자리는 코드를 소문자로 · 밑줄을 하이픈으로 바꾼 것이다(`/callback/l-pps/…` · `/callback/r-pps/…`).

## 내가 정한 것 (묻지 않았다 — 가장 좁게)
- **세션 토큰이 모든 호출에 있어야 한다.** 우리 판정은 실행 때 고정한 게임 세션만 믿는다(0022 · D22). 매뉴얼의 기본 설정은 `authenticate`에만 토큰을 싣고 그 뒤의 호출은 `userId`로 온다 — 나머지 메서드의 `token`과 `refund`의 `roundId`는 매뉴얼이 "기술 지원에 요청하면 보내 준다"고 적은 선택 파라미터다. **그 설정을 Pragmatic Play에 요청해야 한다.** 없이 온 호출은 7(잘못된 파라미터) + WARN이다.
  - 다른 길: 회원 ID(`userId` = 우리 `walletId`)와 게임사 코드로 살아 있는 세션을 찾게 도메인을 넓힌다. 한 회원이 같은 게임사에 세션을 둘 가질 수 있어(통화 · 게임이 다르면) 어느 월렛 통화인지가 모호해진다 — 그래서 고르지 않았다. Pragmatic이 그 설정을 해 주지 않으면 이 길로 간다(사용자 결정).
- **아직 받지 못하는 메서드는 100(재시도 요청)으로 답한다** — `promoWin` · `adjustment` · `result`에 실린 프로모션 당첨(`promoWinAmount`). 성공으로 답해 돈을 잃어버리지도, 거절로 답해 Pragmatic 쪽에서 끝난 것으로 만들지도 않고 그쪽 대사 대기열에 남긴다. **`promoWin`은 매뉴얼의 필수 메서드다**(아래 "남긴 것").
- **모르는 베팅의 `refund`는 7이다.** 매뉴얼은 "아무 일도 하지 않고 성공으로 답하라"고 권한다 — 도메인의 취소가 "모르는 베팅"을 다른 10013과 같은 코드로 답해 어댑터가 가르지 못한다. 성립하지 않은(`FAILED`) 베팅의 환불은 성공이다(0023 그대로).
- **secret key는 환경 변수다** — `XS_PRAGMATIC_PROVIDERS`(코드의 쉼표 목록) + 코드마다 `XS_PRAGMATIC_SECRET_KEY_<코드를 대문자로>`. 목록에 든 코드의 키가 없으면 앱이 뜨지 않는다. DB(`provider_account`)에 암호화해 두는 길은 0147의 "정해야 할 것"에 그대로 남아 있다.
- **콜백 주소의 자리는 레지스트리가 푼다** — 대소문자와 하이픈 · 밑줄을 가리지 않고 찾는다(`l-pps` · `L_PPs` 모두). 그렇게 보아 같은 코드가 둘이면 앱이 뜨지 않는다. 도메인에 넘기는 코드는 글자 그대로(`L_PPs`)다. 기준 어댑터의 주소(`/callback/DEV_SLOT/…`)도 그대로 통한다.
- `refund`에는 자기 거래 ID가 없다 — 취소의 거래 ID를 `refund-` + 원 베팅의 `reference`로 만든다(같은 베팅의 재전송이 같은 ID가 된다).
- 금액이 0인 `bonusWin` · `jackpotWin`은 거래 없이 잔액만 답한다(매뉴얼: 0은 줄 것이 없다 · 우리 보너스는 0 이하를 10013으로 본다).
- `result`는 라운드 종료를 싣지 않는다 — 닫는 것은 `endRound`(선택 메서드)이고, 오지 않으면 정리 잡이 조용한 라운드를 닫는다.

## 형식 (요약)
- `POST /callback/{l-pps|r-pps}/{메서드}.html` · `application/x-www-form-urlencoded` · 응답은 언제나 HTTP 200 + JSON · 결과는 본문의 `error`(0 = 성공).
- **게임사 인증 = `hash`**: `hash`를 뺀 파라미터를 키 순서로 `k=v&k=v`로 잇고 secret key를 붙인 것의 MD5(16진). 풀어 읽은 값으로 계산하고 빈 값도 `k=`로 넣는다. **틀리면 언제나 5**(매뉴얼 2.9 — 키 교체 절차가 여기에 기댄다) · 원문 로그에 남기지 않는다.

| 메서드 | 우리 종류 | 읽는 값 | 응답 |
|---|---|---|---|
| `authenticate` | 세션 인증 | `token` | `userId` · `currency` · `cash` · `bonus` · `token` |
| `balance` | 잔액 조회 | `token` | `currency` · `cash` · `bonus` |
| `bet` | 차감 | `token` · `reference` · `roundId` · `amount` | `transactionId` · `currency` · `cash` · `bonus` · `usedPromo` |
| `result` | 지급 | 같다 | `transactionId` · `currency` · `cash` · `bonus` |
| `refund` | 취소 | `token` · `reference`(원 베팅) · `roundId` | `transactionId` |
| `endRound` | 라운드 종료 | `token` · `roundId` | `cash` · `bonus` |
| `bonusWin` · `jackpotWin` | 보너스 | `token` · `reference` · `amount` | `transactionId` · `currency` · `cash` · `bonus` |
| `promoWin` · `adjustment` | — | — | 100 |
| `getBalancePerGame` · `roundDetails` · `session/expired` | — | — | 7 |

- `cash`는 게임사 표현의 잔액을 **소수 2자리에서 버린 JSON number**다(매뉴얼의 Decimal(10,2)). `bonus` · `usedPromo`는 언제나 0(보너스 지갑이 없다). `transactionId`는 우리 거래 ID(없으면 `reference`).
- **오류 코드 옮기기**: 10014 → 1 · 10001 → 2 · 10009 · 10011 · 10015 · 10010 → 3 · 세션의 10002 → 4 · hash → 5 · 10003 → 6 · 10013 · 10005 → 7 · 10008 → 8 · 그 밖(처리 중 10004 · 10000 · 잔액 없는 성공) → 100. 실패를 0으로 답하는 일은 없다.
- 원문 로그의 본문은 파라미터의 JSON 객체이고 `token` · `hash`를 가린다.

## 서버 — xgs-api-v2 (PR #152)
- [x] `app-callback/adapter/pragmatic/PragmaticPlayAdapter` · `PragmaticPlayAdapterSource`
- [x] `AdapterRegistry` — 주소의 자리 → 코드
- [x] `application.yml`(`xs.callback.pragmatic.providers`) · `.env.example` · `CLAUDE.md`
- [x] 테스트 27건 — `PragmaticPlayAdapterTest`(hash · 메서드마다의 정규화 · 마스킹 · 응답 · 오류 코드) · `PragmaticPlayAdapterSourceTest`(설정 · 키 누락 · 주소의 자리) · `PragmaticPlayCallbackApiTest`(MockMvc — form 본문이 진입점을 지나는 길)
- [x] `./gradlew build` 통과(Docker · JDK 25)

## 확인 (실제 앱 · 2026-12-22)
콜백 앱 jar를 로컬 PG · Redis에 붙여 띄우고, 개발 시드의 트랜스퍼 세션(`DEV_SLOT`)을 이 어댑터로 받았다(`XS_PRAGMATIC_PROVIDERS=DEV_SLOT,L_PPs` · 기준 어댑터는 끔 · 시험용 키).
- authenticate → balance → bet 10(같은 것 다시 — 같은 답) → result 10 → endRound(두 번 — 둘 다 성공) → bet 7 → refund(두 번 — 같은 답) → 금액 0의 bonusWin(잔액만) — 전부 `error: 0`이고 **지갑 잔액이 처음 값으로 돌아왔다.**
- 틀린 hash 5 · 토큰 없는 bet 7 · 모르는 토큰 4 · 지갑보다 큰 bet 1 · promoWin 100 · 모르는 베팅의 refund 7.
- `/callback/l-pps/…`: 그 코드의 키면 판정까지 가고(모르는 토큰 4) 다른 코드의 키면 5 · 없는 자리(`x-pps`)는 403.
- 원문 로그에 호출마다 한 줄 — `token` · `hash`가 가려져 있고 앱 로그에 세션 토큰이 없다.
- **실제 톰캣에서 form 본문이 읽힌다**(서블릿이 본문을 파라미터로 먼저 읽어도 어댑터가 값을 얻는다) — MockMvc만으로는 확신할 수 없던 것이다.
- 겪은 것(코드와 무관): 로컬 DB에 오늘 일 파티션이 없어 처음에는 베팅이 100이었다(워커가 한동안 돌지 않았다) — 워커의 파티션 잡이 부르는 함수(`xs_partition_ensure`)로 일 파티션을 만든 뒤 통과했다. 이 확인이 로컬 DB에 게임 거래 넷 · 원장 줄 · 원문 로그 줄을 남겼다(잔액은 그대로).
- **확인하지 못한 것**: Pragmatic Play의 실제 호출. hash의 고정 값은 매뉴얼의 절차를 다른 구현으로 계산한 것이다(매뉴얼에 계산 예가 없다) — 스테이징 연동에서 맞춰 본다.

## 남긴 것 (다음 단계)
1. **게임사 등록** — `provider`(코드 `L_PPs` · `R_PPs` · 능력 축) · `provider_currency`(통화와 비율) · 게임 · 변형 · 베팅라인의 시드나 마이그레이션. **`provider` 행이 없으면 원문 로그가 FK로 실패한다**(ERROR — 응답은 나간다).
2. **실행기**(`app-agent-api` — 매뉴얼 3.1.2의 GameURL API: `secureLogin` · `symbol` · `language` · `token` · `externalPlayerId` · `country` + hash → `gameURL`). 정할 것: API 호스트 · `secureLogin`의 자리 · `country`(필수인데 우리 실행 URL에 없다) · 통화마다의 회원 ID(Pragmatic은 첫 인증의 통화를 회원에 고정한다 — 능력 축 `currencyBoundPlayer`). **실행기가 없어 운영에서는 아직 세션이 생기지 않는다.**
3. **`promoWin`**(필수 메서드) · `adjustment`(라이브) · `result`의 프로모션 당첨 — 세션 토큰 없이 회원 ID로 오는 돈이라 재정산처럼 "세션을 거치지 않는 보너스"가 도메인에 필요하다.
4. 모르는 베팅의 `refund`를 성공으로 답하기(도메인이 "모르는 베팅"을 따로 알려 줘야 한다).
5. Pragmatic Play에 요청할 것: **모든 메서드에 `token`** · **`refund`에 `roundId`** · `endRound`를 보내는지 · 콜백 주소 둘(`…/callback/l-pps/` · `…/callback/r-pps/`) 등록.
6. 능력 축의 `creditOnLoss`(낙첨에도 `result`가 오는가) · `incompleteRounds`는 모르는 채 `false`로 뒀다 — 실제 호출로 확인한다.

> 1 · 2는 계획서 0149가 했다(2026-12-22). 3 가운데 `promoWin`과 `result`의 프로모션 당첨은 계획서 0150이, `adjustment`는 계획서 0151이 했다. 4는 계획서 0152가 했다(모르는 베팅의 `refund`는 이제 0이다 — 위 "정한 것"의 7은 그때의 것). 5의 토큰 설정은 사용자가 Pragmatic Play에 요청하기로 했다.

## 받지 않기로 한 선택 메서드 (2026-12-22 — 매뉴얼 3.12 · 3.14 · 3.16을 읽고 묻지 않고 정했다)
셋 다 그대로 7로 답한다. Pragmatic Play에 켜 달라고 요청하지 않는다.
- `getBalancePerGame` — 게임마다 쓸 수 있는 잔액이 다른 운영사를 위한 것이다. 우리는 회원의 잔액이 하나라 `balance`로 충분하다.
- `session/expired` — 기본으로 오지 않는다(요청해야 켜진다). Pragmatic 쪽 세션이 끝났다는 통지이고, 우리 세션은 만료 시각 · 세션 종료 API · 관리자의 강제 종료가 끝낸다. 받게 되면 "그 토큰의 세션에 종료 시각을 찍는다"가 가장 좁다 — 토큰이 함께 와야 한다(선택 파라미터).
- `roundDetails` — 규제 기관 제출용 라운드 결과(슬롯의 릴 등)다. `endRound` 뒤에만 온다. 저장할 표가 없고 쓰는 화면도 없다. 규제 요건이 생기면 그때 표와 함께.

## 세션 로그
- 2026-12-22 workspace — 매뉴얼의 III 장 · 3.1.2를 읽었다(쪽 이미지뿐인 PDF라 쪽을 그림으로 떠서 옮겨 적었다 — 옮겨 적은 글은 저장소에 두지 않았다).
- 2026-12-22 xgs-api-v2 — 어댑터 · 설정 · 테스트 · 실제 앱 확인 · PR #152 머지.
