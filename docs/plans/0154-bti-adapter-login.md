# 0154 — BTi 어댑터 ①: 로그인 흐름(ValidateToken) · 게임사 등록 · 실행기

상태: done (2026-12-22 — 남긴 것은 아래) · 담당: 백엔드 @minjongi · 앞선 계획서: 0147(1차 게임사 — 순서 3) · 0148 · 0149(Pragmatic Play — 어댑터와 실행기의 본보기)
근거 문서: `docs/provider-manual/S_BTIs/`의 "Seamless API for NBS" 4.4.3(1.3 보안 · 3.1 실행 · 3.2 ValidateToken) · "Seamless API for NBS Test Cases" 1.1.2 · "JavaScript API for NBS" 4.1.2. 매뉴얼 파일은 git에 올리지 않는다.

## 무엇을 · 왜
1차 게임사의 셋째, 스포츠북 BTi(게임사 코드 `S_BTIs`)다. BTi의 흐름은 카지노와 다르다 — 예약(Reserve) → 베팅 확정(DebitReserve) → 취소 · 마감(CancelReserve · CommitReserve) → 정산(CreditCustomer · DebitCustomer). 판정 쪽에 새 종류가 필요해 범위가 크므로 **조각으로 나눈다.** 이 계획서는 첫 조각 — 스포츠북이 열리고 회원이 로그인되는 데까지다.

## 매뉴얼에서 읽은 것 (요약)
- 게임사 → 우리 쪽의 HTTPS 호출 일곱(ValidateToken · Reserve · DebitReserve · CancelReserve · CommitReserve · CreditCustomer · DebitCustomer)과 브라우저가 부르는 잔액 갱신(JS API) 하나.
- **서명 · 키가 없다. 보안은 IP 화이트리스트다** — 보내는 서버의 IP를 BTi 담당자가 알려 준다(ValidateToken · Reserve를 보내는 쪽과 나머지를 보내는 쪽이 다르다).
- 응답은 언제나 HTTP 200 · `text/plain` · 줄마다 `key=value`. `error_code` 0이 성공이고 음수가 오류다(-1 일반 · -2 회원 없음 · -3 토큰 무효 · -6 제한된 회원 …).
- 실행은 게임사를 부르지 않는다 — BTi가 알려 준 스포츠북 주소에 우리 토큰을 `operatorToken`으로 붙인다.
- ValidateToken의 응답: 회원 ID와 로그인 이름(영문자 · 숫자 · 밑줄 50자 · 바뀌지 않는다) · 통화(바뀌지 않는다) · 도시 · 국가 · 잔액, 그리고 선택 값 `extSessionID`(BTi가 Reserve에 되돌려 보낸다).
- 금액은 소수만(지수 없음) · IDR · VND는 1:1000.
- DebitReserve 뒤의 호출들은 **언제나 `error_code=0`으로 답해야 한다**(BTi는 0이 아닌 답을 길게 다시 보낸다) — 다음 조각의 조건이다.

## 내가 정한 것 (묻지 않았다 — 가장 좁게)
1. **게임사 인증 = 호출 IP.** 코드마다 `XS_BTI_ALLOWED_IPS_<코드 대문자>`(IP · CIDR의 쉼표 목록 — 에이전트 API의 허용 IP와 같은 읽기). 없거나 읽을 수 없는 항목이 있으면 앱이 뜨지 않는다. 허용 밖의 호출은 `-1`로 답하고 판정 · 원문 로그에 닿지 않는다.
2. **허용 목록은 코드마다 하나다.** 매뉴얼의 두 IP 집합을 오퍼레이션마다 가르지 않는다(둘을 한 목록에 넣는다).
3. **호출 IP는 콜백 앱이 본 주소다** — 프록시 뒤에서는 `XS_FORWARD_HEADERS=native`가 필요하다(콜백 앱에 그 설정을 더했다 · 관리자 IP 대역 제한과 같은 가정: 그 헤더를 덮어쓰는 프록시가 앞에 있어야 한다).
4. **`cust_id` = `cust_login` = `walletId`.** 우리 회원 ID(`u` + 11자)가 매뉴얼의 글자 규칙에 맞는다. 그 모양이 아니면 성공으로 답하지 않는다.
5. **`extSessionID`로 세션 토큰을 되돌려 싣는다.** Reserve에는 `auth_token`이 없고 이 값이 실려 온다 — 다음 조각이 이것으로 세션(월렛 · 게임 · 모드)을 찾는다. 원문 로그에서 가리도록 비밀 키 목록에 더했다.
6. **`city` · `country`는 설정의 한 값이다**(`XS_BTI_CITY` · `XS_BTI_COUNTRY`). 매뉴얼은 둘을 필수로 두는데 우리는 회원의 도시 · 국가를 모른다(실행 API에 없다).
7. **오류 코드 옮기기**: 세션의 10002 · 토큰 없는 호출 → -3 · 10001 → -2 · 10003 · 10015 → -6 · 그 밖(점검 · 중지 · 게임 OFF · 통화 · 내부 오류)은 -1. 실패를 0으로 답하지 않는다.
8. **아직 받지 못하는 여섯은 `-1`로 답한다**(원문 로그에는 남는다). 0으로 답하면 BTi가 성립한 것으로 본다.
9. **게임은 스포츠북 하나다** — `s-btis-sportsbook`(분류 `SPORTS` · 변형 없음). BTi에는 게임 ID가 없어 게임사 쪽 ID `sportsbook`은 우리가 정한 글자다. 마이그레이션이 넣는다(게임 목록 API가 없다).
10. **게임사는 중지 상태로 등록한다**(Pragmatic과 같다 — 연동을 마친 뒤 운영자가 연다). 통화 · 월렛 할당은 넣지 않았다(계약의 값).
11. **실행 URL에는 토큰만 싣는다.** 매뉴얼의 선택 파라미터(배당 표기 · 종목 바로 가기)와 실행 API의 언어 · 베팅라인은 보내지 않는다.
12. **어댑터 인터페이스를 둘 늘렸다**(기본 메서드 — 다른 어댑터는 그대로): 호출 IP를 받는 정규화 · 응답의 Content-Type. 진입점은 이제 어댑터가 정한 Content-Type으로 답한다.

## 한 것 (xgs-api-v2 PR #159)
- `app-callback/adapter/bti`: `BtiAdapter` · `BtiAdapterSource` — `GET /callback/s-btis/validatetoken?auth_token=`(이름은 대소문자를 가리지 않는다).
- `ProviderAdapter`의 기본 메서드 둘 · `ProviderCallbackController`(`produces` 제거 · 호출 IP 전달 · 어댑터의 Content-Type) · `Masking`(`extsessionid`).
- 콜백 앱 `application.yml`: `xs.callback.bti` · `server.forward-headers-strategy`.
- `app-agent-api/launch/bti`: `BtiLauncher` · `BtiLauncherSource`(`XS_BTI_PROVIDERS` + `XS_BTI_SPORTSBOOK_URL`이 둘 다 있을 때만).
- `V0072__bti_provider.sql`: `provider` 한 줄(중지 · 공개 · 능력 축 넷) · `game` 한 줄.
- 로컬 시드 `docker/postgres/seed/bti-dev-seed.sql` · `.env.example` · `deploy/env.example` · 백엔드 `CLAUDE.md`.
- 도메인 · 스웨거 스냅샷 · 프론트 변경 없음.

## 확인
- `gradle build` 통과. 새 단위 · 진입점 테스트 15개(`BtiAdapterTest` 8 · `BtiCallbackApiTest` 4 · `BtiLauncherTest` 3).
- 통합 테스트(`:persistence:test :domain:test -PintegrationTests=true`): 첫 실행에서 `AgentCatalogIT` 3건이 V0072의 게임 줄 때문에 실패(게임 목록을 글자 그대로 견준다) → 단언을 고쳐 그 테스트 8건 통과. 나머지는 첫 실행에서 통과했다(전체를 한 번 더 돌리지는 않았다 — 고친 것은 그 테스트 파일뿐이다).
- 실제 앱(jar · 로컬 PG · 로컬 시드):
  - 실행 API → `https://<스포츠북>/?operatorToken=<43자>`(파라미터 하나) · 그 토큰이 `S_BTIs` 세션의 것 · 앱 로그에 토큰 없음.
  - 콜백 앱(`XS_FORWARD_HEADERS=native`): 허용 주소 + 트랜스퍼 세션 → `text/plain`으로 `error_code=0` · 회원 ID · 통화 · 잔액 · `extSessionID` / 전달 헤더 없는 호출 · 허용 밖 주소 → -1(원문 로그 없음 · WARN) / 모르는 토큰 · 토큰 없음 → -3 / reserve → -1(원문 로그에 남고 `extsessionID`는 가려진다) / 없는 자리 → 403 JSON.
  - 심리스 세션(실행기가 준 토큰)은 로컬에 에이전트 콜백 서버가 없어 -1까지만 봤다(세션 인증 뒤 잔액 콜백에서 멈춘다 — 기대한 동작).
- **확인하지 못한 것**: 실제 BTi 호출(호출 IP · 스포츠북 주소를 받지 못했다) · BTi가 ValidateToken을 GET으로 보내는지(매뉴얼의 표기대로 받았고 진입점은 메서드를 가리지 않는다).

## 남긴 것 (다음 조각)
1. ~~**예약 흐름**~~ → 계획서 0155(2026-12-23). — Reserve · DebitReserve · CancelReserve · CommitReserve. 스포츠 다섯 테이블(V0006 — 이미 있다)과 게임 거래의 스포츠 종류를 쓰는 도메인 판정이 필요하다. 매뉴얼 6.3(베팅 XML의 필드)과 흐름 그림을 먼저 읽는다. Reserve의 본문이 XML이다 — 로컬 확인에서 form으로 보낸 본문은 서블릿이 파라미터로 읽어 갔다(실제 Content-Type으로 다시 볼 것).
2. **정산** — CreditCustomer · DebitCustomer(언제나 0으로 답하고 `req_id`로 멱등).
3. **브라우저의 잔액 갱신**(JS API) — 회원의 브라우저가 우리 주소를 부른다(다른 도메인 · JSON). 콜백 포트에 브라우저용 문을 여는 일이라 따로 정한다.
4. 스포츠북을 감싸는 페이지(BTi의 스크립트를 싣는 호스트 페이지)가 필요한지 — 실행 URL을 바로 여는 것으로 충분한지 BTi에 확인.

## 사용자 · BTi에게 받아야 하는 것
- BTi가 콜백을 보내는 **IP 목록**(STG · PROD) → `XS_BTI_ALLOWED_IPS_S_BTIS`.
- **스포츠북 주소**(STG · PROD) → `XS_BTI_SPORTSBOOK_URL`.
- BTi에 알려 줄 **우리 콜백 주소**: `https://<콜백 호스트>/callback/s-btis/validatetoken`(나머지 여섯은 같은 자리의 `reserve` · `debitreserve` · `cancelreserve` · `commitreserve` · `creditcustomer` · `debitcustomer` — 다음 조각에서 열린다).
- `city` · `country`에 넣을 값(지금 예시는 `Seoul` · `KR`) — BTi가 이 값으로 무엇을 하는지(지역 제한이 걸리는지) 확인.
- 콜백 앱 앞의 프록시가 `X-Forwarded-For`를 덮어쓰는지(배포 전에 확인할 가정).
- 통화 · 월렛 할당(계약) · 한 회원이 여러 통화를 쓰는지(BTi 쪽 통화는 첫 인증에서 고정된다).
