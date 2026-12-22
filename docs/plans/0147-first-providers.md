# 0147 — 1차 게임사 3사: Evolution · Pragmatic Play · BTi

상태: draft (2026-12-22 — 게임사는 정해졌다 · 연동 문서를 기다린다) · 담당: 백엔드 · 프론트 @minjongi · 로드맵 R5(G3 · G4) · 마스터플랜 §14 C2 · 앞선 계획서: 0021(콜백 파이프라인 · 기준 어댑터) · 0022(실행 URL · 기준 실행기)

## 무엇을 · 왜
게임 거래의 흐름(세션 인증 · 잔액 · 차감 · 지급 · 취소 · 라운드 종료 · 재정산 · 보너스)은 다 지어졌지만 **실제 게임사 어댑터가 0개**다 — 지금까지의 확인은 전부 시험용 기준 어댑터(`ReferenceAdapter`)로 했다. 1차 게임사 3사를 정하고 어댑터 · 실행기를 짓는다.

## 사용자 결정 (2026-12-22)
- **1차 게임사는 Evolution · Pragmatic Play · BTi다**(C2 해소 — 라이브 · 슬롯/라이브 · 스포츠).
- **연동 문서는 사용자가 파일로 준다.** 받기 전에는 게임사의 요청 · 응답 형식을 짓지 않는다(지어내지 않는다).

## 지금 있는 것 (문서 없이 확인한 것)
- 어댑터 계약 `app-callback/…/adapter/ProviderAdapter` — `providerCode` · `capabilities` · `normalize`(게임사 인증 + 원문 → `NormalizedCallback`) · `render`(판정 → 게임사 응답) · `renderRejection`. 판정은 어댑터가 하지 않는다.
- 정규화 종류 여덟(`CallbackType`): `AUTHENTICATE` · `BALANCE` · `DEBIT` · `CREDIT` · `CANCEL` · `END_ROUND` · `RESETTLE` · `BONUS`.
- 능력 축(`ProviderCapabilities` ↔ `provider.cap_*`): `incompleteRounds` · `endRound` · `creditOnLoss` · `multiBetline` · `rawData` · `mergeCreditInDebit` · `refId` · `callbackRetry` · `campaign` · `currencyBoundPlayer` · `sportsReserveFlow` · `detailFormat`.
- 실행기는 에이전트 API 쪽(`app-agent-api/…/launch` — 지금 `ReferenceLauncher`뿐 · 실행기가 없는 게임사는 10009).
- 레거시 분석(`docs/reference/api-analysis.md`)이 아는 것: 재전송 규칙(Evolution — debit 재전송 없음 · credit 1 · 5 · 10분 / Pragmatic Live — debit 5초 뒤 1회 · credit 24시간 / Pragmatic Slot — debit 5초 뒤 1회 · credit 15분마다 24시간) · BTi Seamless API for NBS 4.4.3의 분석 요약(예약 → 베팅 저장의 스포츠 흐름).

## 문서에서 읽어야 할 것 (게임사마다)
1. **인증** — 게임사가 우리를 부를 때의 키 · 서명 · IP, 우리가 게임사를 부를 때의 것.
2. **오퍼레이션 ↔ `CallbackType`** — 주소 · 메서드 · 본문 형식(JSON · XML · 폼) · 세션 토큰의 자리.
3. **금액 표현** — 단위(wire scale) · 통화 · 소수 자리.
4. **거래 · 라운드 ID** — 중복 제거의 키 · 취소가 가리키는 것(`refId`) · 당첨을 실은 차감이 있는지.
5. **오류 코드 매핑** — 우리 판정 코드(10002 · 10014 …) → 게임사 코드.
6. **재전송 규칙** — 중복 제거 키의 보존(지금 7일)과 맞는지.
7. **실행 URL** — 만드는 방식(서버 호출 · 서명한 주소) · 파라미터 · 모바일/웹 · 언어.
8. **능력 축의 값** — 위 열둘.
9. **지금 없는 것이 필요한지** — 게임 목록 동기화 · 게임사 세션 종료 호출 · 거래 상세(게임사 프록시) · BTi의 예약 흐름(`sportsReserveFlow` — 지금 판정 쪽에 없다).

## 예상 순서 (문서를 본 뒤 고친다)
1. **Pragmatic Play** — 가장 표준적인 심리스 형식일 것으로 보고 첫 어댑터로(어댑터 키트가 실제 게임사에 맞는지 여기서 잰다). **콜백 어댑터 ①은 끝났다(계획서 0148 · 2026-12-22)** · **게임사 등록과 실행기도 끝났다(계획서 0149 · 2026-12-22 — 실제 호출은 Pragmatic의 계정을 받은 뒤)** · **`promoWin` · `adjustment`도 받는다(계획서 0150 · 0151 · 2026-12-22)** · **모르는 베팅의 `refund`는 성공으로 답한다(계획서 0152)** · **게임 목록 동기화도 있다(계획서 0153 — 워커 잡 · 기본 꺼짐)** — 키트를 바꾸지 않고 들어갔고(주소의 자리 → 코드만 레지스트리에 더했다), 남은 것은 게임사 등록 · 실행기(GameURL API) · `promoWin`이다.
2. **Evolution** — 둘째. debit 재전송이 없다는 규칙과 우리 차감 흐름이 맞는지.
3. **BTi** — 마지막. 스포츠의 예약 → 베팅 저장 → 정산 흐름은 판정(`domain/callback`)에 새 종류가 필요할 수 있어 범위가 가장 크다 — 자기 계획서로 나눈다.
게임사 하나마다: 시그니처(능력 선언 · 시드 · 게임사 등록) → 어댑터 + 실행기 → 게임사가 준 예시 원문으로 테스트 → 로컬 흐름 확인.

## 정해야 할 것 (문서를 본 뒤 묻는다)
- ~~게임사 코드(`provider_code`)의 이름 · Pragmatic의 라이브와 슬롯을 한 게임사로 둘지.~~ **정해졌다(사용자 결정 2026-12-22)** — `docs/provider-manual/provider-code.md`의 글자 코드를 글자 그대로 쓴다(레거시 숫자 코드는 참고용 · 없앨 값). 1차 게임사의 코드는 Evolution `L_EVLs`(`L_EVOs`는 다른 프로바이더 · 나중에) · Pragmatic Play 라이브 `L_PPs` · 슬롯 `R_PPs`(코드가 둘이다) · BTi `S_BTIs`.
- **콜백 주소의 게임사 자리**(사용자 결정 2026-12-22): `/callback/{providerCode}/…`의 `{providerCode}`는 코드를 소문자로 바꾸고 언더바를 하이픈으로 바꾼 글자다(`L_EVLs` → `l-evls`). **지금의 진입점은 주소의 글자를 게임사 코드와 그대로 견준다** — 실제 어댑터를 넣을 때 경로의 이름 → 게임사 코드의 대응을 더해야 한다(기준 어댑터의 코드 `DEV_*`를 어떻게 둘지 포함).
- **API 키와 콜백 경로**(사용자 설명 2026-12-22): 연동 방식이 같은 코드들이 API 키 하나를 함께 쓰는 게임사는 콜백이 한 경로로 들어오고, 코드마다 키가 있는 게임사는 코드마다 경로가 나뉜다. 한 경로로 여러 코드의 콜백이 오면 주소로 코드를 가를 수 없어 **어댑터 하나가 여러 게임사 코드를 맡고 코드는 세션이나 게임에서 찾아야 한다** — 지금의 어댑터 계약(`providerCode` 하나)을 넓히는 일이다. 게임사마다 어느 방식인지는 매뉴얼에서 읽는다.
- **받은 문서**(2026-12-22 · `docs/provider-manual/`): Pragmatic Play(`L_PPs` · `R_PPs` — 같은 파일 · Integration API specification 3.254 · 276쪽 · 쪽 이미지뿐인 PDF) · BTi(`S_BTIs` — Seamless API (NBS) 4.4.3 외 넷 + `whl_v6.js`). Evolution(`L_EVLs`)은 아직 없다. **Pragmatic Play의 라이브와 슬롯은 같은 프로바이더(연동 방식 같음)이고 API 키와 콜백 경로는 코드마다 따로다**(사용자 2026-12-22) — 어댑터는 하나를 두 코드에 쓰되 키는 코드마다 읽는다.
- **연동 문서의 자리**(사용자 지정 2026-12-22): `docs/provider-manual/<게임사 코드>/` — 코드 글자 그대로의 디렉토리에 사용자가 넣는다(규칙은 `docs/provider-manual/README.md`).
- 게임사의 비밀 값(키 · 서명 키)을 어디에 둘지(환경 변수 · DB에 암호화).
- 게임 목록을 어떻게 넣을지(게임사 API 동기화 · 파일 · 마이그레이션).
- 게임사의 시험 환경(스테이징)과 그 접속 정보.

## 완료 조건
- [ ] 세 게임사의 연동 문서를 받아 위 아홉 가지를 표로 정리(능력 매트릭스 실측)
- [ ] 게임사마다 어댑터 · 실행기 · 예시 원문 테스트
- [ ] 게임사의 시험 환경에서 한 라운드(실행 → 베팅 → 지급)를 실제로 돈다(G3 · G4)

## 진행 기록
- 2026-12-22 워크스페이스 — 사용자 결정(게임사 3사)을 받아 계획서 작성(draft). 문서를 받으면 "문서에서 읽어야 할 것"부터 채운다.
