# Evolution — 연동 문서

게임사 코드 `L_EVLs` · 라이브 카지노 · 계획서 0170 · 매뉴얼 `docs/provider-manual/L_EVLs/`(One Wallet API · User Authentication 2 — git에 올리지 않는다) · 구현 메모 `xgs-api-v2/docs/providers/evolution.md`

**상태(2026-12-24)**: 등록 · 실행기 · 세션 확인 · 잔액 · 베팅 · 정산 · 취소 · 상금까지 구현했다(PR 확인 전). **E1의 답을 받기 전에는 운영에서 켜지 않는다**(아래 "확인하지 못한 것"). 실제 Evolution 호출은 확인하지 못했다.

## 주소와 인증
- Evolution에 알릴 주소: `https://<콜백 호스트>/callback/l-evls` — 뒤에 `/check` · `/balance` · `/debit` · `/credit` · `/cancel` · `/promo_payout` 등이 붙는다.
- 콜백의 인증은 우리가 만들어 Evolution에 주는 지갑 토큰이다. **헤더 `X-Auth-Token`으로만 받는다** — 쿼리스트링으로 보내는 설정이면 거절한다(접속 로그에 남는다).
- 실행은 우리가 Evolution을 부른다. 그 주소에 Evolution이 준 토큰이 들어 있어 로그에 적지 않는다.

## 오퍼레이션
| Evolution | 우리 |
|---|---|
| `check` · `balance` | 세션 확인 · 잔액 조회 |
| `debit` | 차감 |
| `credit` | 지급(0 = 낙첨) — 언제나 라운드를 닫는다 |
| `cancel` | 취소 |
| `close` | 라운드 종료(신청하지 않지만 와도 받는다) |
| `promo_payout` | 보너스(종류를 가리지 않는다) |
| `tip_*` | 받지 않는다 |
| `sid` | Evolution의 자동 시험용 — 스위치를 켠 환경에서만 |

## 다른 게임사와 다른 점
- **ID 셋**: 라운드 = `game.id` · 트랜잭션 = `transaction.id` · **매핑 = `refId`**. 중복은 라운드 + 매핑으로 판정한다(사용자 결정 2026-12-24).
- **정산은 Gamewise다** — 베팅이 몇 개든 한 판에 정산이 한 번 온다. `refId`는 그 판의 베팅 가운데 하나다.
- **취소의 거래 번호가 베팅의 것과 같다.** 에이전트가 중복으로 버리지 않게 `cancel-`을 붙여 보낸다.
- **전부 취소된 판에는 정산이 오지 않는다** — 마지막 취소가 라운드를 닫는다.
- 정산에 늦은 베팅은 Evolution이 취소한다. 같은 판의 정산이 끝난 뒤에 와도 돌려준다(정산이 가리킨 베팅만 거절).
- **회원의 IP가 실행에 필요하다** — 에이전트가 실행 요청의 `X-Real-IP`로 싣고, 없으면 에이전트 서버의 주소가 간다(사용자 결정 2026-12-24).
- 다시 오면 될 일만 `TEMPORARY_ERROR`로 답한다. 우리 원장에 적었지만 에이전트의 답을 받지 못한 정산이 그렇다 — 다시 오면 잔액을 물어 성공으로 답한다.
- 로비 하나(`l-evls-lobby`)만 등록했다. 테이블은 운영자가 게임 등록 화면에서 테이블 ID로 넣는다. 거래의 게임은 언제나 실행한 게임이다(로비에서 옮긴 테이블은 원문 로그에만).

## 환경 변수 (이름만)
- 두 앱: `XS_EVOLUTION_PROVIDERS`
- 콜백 앱: `XS_EVOLUTION_WALLET_TOKEN_<코드>` · `XS_EVOLUTION_TEST_SID`(시험 환경 전용)
- 에이전트 API 앱: `XS_EVOLUTION_HOST` · `XS_EVOLUTION_CASINO_KEY_<코드>` · `XS_EVOLUTION_API_TOKEN_<코드>` · `XS_EVOLUTION_CONNECT_TIMEOUT_MS` · `XS_EVOLUTION_TIMEOUT_MS`

## 켜기 전에
- 게임사의 상태는 운영 중지로 등록된다 — 통화 · 월렛 할당을 넣고 상태를 바꾼다.
- Evolution에 신청할 값: 정산 방식 **Gamewise** · 활성 세션 Multiple · 팁 끄기 · 금액 소수 2자리.
- 에이전트 API 앞의 프록시가 `X-Real-IP`를 덮어쓰지 않아야 한다.
- 시험의 `sid`는 살아 있는 세션을 준다 — 시험 전에 그 회원으로 실행 URL을 한 번 받아 둔다.

## 확인하지 못한 것
계획서 0170의 E1–E5 — 특히 **E1(`game.id`가 회원마다 다른가)**은 켜기 전에 답이 있어야 한다. 아니면 같은 테이블의 두 번째 회원부터 베팅이 거절된다. 로비 실행의 본문도 매뉴얼에 보기가 없어 실제 호출로 봐야 한다.
