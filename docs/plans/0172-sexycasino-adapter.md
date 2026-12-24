# 0172 — SexyCasino 어댑터: AWC Single Wallet (`L_SXCs`)

상태: 진행 중 — ①–④ 끝 · 남은 것은 AWC에 확인할 것(Q6–Q9)과 실제 호출 · 담당: 백엔드 @minjongi · 앞선 계획서: 0171(콜백의 공통 구조) · 0169(세션 토큰 없는 게임사의 본보기) · 0170
근거 문서: `docs/provider-manual/L_SXCs/manual.txt`의 링크 — AWC "Single Wallet" API 문서 1.12.76(2026-12-24에 브라우저로 읽었다 · 로그인 없음). 매뉴얼은 git에 올리지 않는다.

## 사용자 결정 (2026-12-24)
- **팁은 구분을 따로 둔다**(Q1) — 베팅으로 섞지 않는다.
- **정산한 베팅의 무효(`voidSettle`)는 차액을 재정산 한 건으로 적는다**(Q2).
- **모르는 베팅의 `cancelBet`은 공통 규칙대로 실패다**(Q3) — 취소는 적어 두어 늦은 베팅을 막는다. 매뉴얼과 달라 같은 취소가 계속 다시 온다.
- **안에서 정상 처리되지 않으면 실패로 답한다** — 모든 게임사(BTi의 마감 뒤 확정 · 예약액을 넘는 확정도 이 결정으로 실패가 됐다).
- **같은 베팅에 정정이 여러 번 온다**(Q4) — 한 라운드로 묶이고 트랜잭션 ID가 다르며, 정정은 베팅과 1:1이 아니다. 게임사마다 기준이 다를 수 있으므로 **여러 번 허용하되 멱등이어야 한다**.
- **`bet` 하나에 베팅이 여러 개 올 수 있고, 일부만 실패하면 전체 실패다**(Q5).
- **팁은 `debit` 콜백에 표시 필드 `isTip`을 더해 보낸다**(Q10) · **팁은 열을 따로 두되 GGR에 넣는다**(Q11 — 팁도 베팅 금액과 같은 돈이다).

## 목적
SexyCasino(AWC의 플랫폼 코드 `SEXYBCRT` · 라이브)의 콜백 아홉을 이미 있는 공통 구조에 잇고, 게임사를 등록하고, 실행 URL을 만든다. 게임사마다 다른 것은 어댑터에서 끝낸다(0171).

## 매뉴얼에서 읽은 것 (요약)

AWC는 여러 게임사를 묶은 플랫폼이고 콜백은 열여덟 가지다. **`SEXYBCRT`가 쓰는 것은 아홉뿐이다**(8.7절의 표): `getBalance` · `bet` · `cancelBet` · `voidBet` · `settle` · `voidSettle` · `resettle` · `tip` · `cancelTip`. `unsettle` · `adjustBet` · `refund` · `betNSettle` · `freeSpin` · `give`는 오지 않는다.

### 게임사 → 우리
- 콜백 주소는 **하나**다. 종류는 본문의 `action`이 가른다. `POST` · `application/x-www-form-urlencoded` · 필드 둘: `key`(보안 코드 — 20자까지)와 `message`(JSON 글).
- **서명이 없다.** `key`가 맞는지와 보내는 IP뿐이다. `key`는 우리가 AWC를 부를 때 쓰는 `cert`와 같은 값이다.
- **세션 토큰이 없다** — 회원은 `userId`로만 온다. 통화는 `bet` · `tip` · `cancelTip`에만 실린다.
- `getBalance`를 뺀 전부가 `txns` **배열**이다.
- 답: `status`(`0000` = 성공) · `desc` · `balance`(소수 3자리까지) · `balanceTs`(ISO 8601 · 오프셋 필수 — 최신 잔액을 가리는 값).

| `action` | 하는 일 | 금액 | 가리키는 값 |
|---|---|---|---|
| `bet` | 베팅 | `betAmount` | `platformTxId` · `roundId` |
| `cancelBet` | 답을 받지 못한 베팅의 취소 | **없다** | `platformTxId` · `roundId` |
| `voidBet` | 정산하지 않은 베팅의 무효 | `betAmount` | `platformTxId` · `roundId` |
| `settle` | 정산 | `winAmount` — **스테이크를 포함한 돌려줄 금액** | `platformTxId`(`settleType`이 정한다) · `roundId` |
| `voidSettle` | 정산한 베팅의 무효 | `betAmount`만 — 준 당첨은 싣지 않는다 | `platformTxId` · `roundId` |
| `resettle` | 정산 결과의 정정(잔액 = 지금 + 새 `winAmount` − 옛 `winAmount`) | 새 `winAmount` | `settle`과 같다 |
| `tip` | 딜러에게 주는 팁 | `tip` | `platformTxId` · **라운드가 없다** |
| `cancelTip` | 답을 받지 못한 팁의 취소 | **없다** | `platformTxId` |

- `settleType`은 `platformTxId` · `refPlatformTxId` · `roundId`의 셋이다. `SEXYBCRT`는 `refPlatformTxId`를 쓰지 않고(8.15절) 예시는 `platformTxId`다.
- **다시 보내기**: `bet`은 다시 오지 않는다. 답이 늦거나 HTTP 200이 아니면 `cancelBet`이 온다. **HTTP 200에 `0000`이 아닌 답이면 실패한 베팅으로 보고 `cancelBet`을 보내지 않는다.** 그 밖의 콜백은 `0000`을 받을 때까지 다시 온다(횟수 · 간격은 적혀 있지 않다).
- 이미 성공한 것이 다시 오면 잔액을 바꾸지 않고 `0000`으로 답한다 — 우리 규칙과 같다.
- **베팅보다 먼저 온 취소**: 매뉴얼은 취소를 적어 두었다가 뒤늦게 온 베팅을 처리하지 말라고 한다. 답하는 코드는 `0000`을 기대한다 — 우리는 실패로 답한다(사용자 결정).
- 제한 시간의 값은 적혀 있지 않다.

### 우리 → 게임사
- `POST {API}/wallet/createMember` — `cert` · `agentId` · `userId` · `currency` · **`betLimit`(라이브는 필수)**. 이미 있으면 `1001`.
- `…/doLoginAndLaunchGame` — `userId` · `platform` = `SEXYBCRT` · `gameType` = `LIVE` · `gameCode` … → 실행 URL(기본 10분 동안 쓸 수 있다). `isLaunchGameTable`을 켜지 않으면 로비로 들어간다. 회원마다 1초에 한 번.
- `betLimit`은 `{"SEXYBCRT":{"LIVE":{"limitId":[…]}}}` 모양이고 회원마다 여섯까지다. **값은 AWC의 담당자가 정해 준다.**
- `userId`는 21자까지 · 숫자와 영문 소문자. 우리 `walletId`는 `u` + 36진 11자라 그대로 들어맞는다.
- 우리 서버의 나가는 IP가 AWC의 허용 목록에 있어야 한다.
- `KRW` · `USD`가 통화 목록에 있고 1:1000이라는 표시가 없다.

## 공통 구조에 얹기 (0171의 셋)

| 콜백 | 라운드 ID | 트랜잭션 ID | 매핑 ID | 우리 사건 |
|---|---|---|---|---|
| `bet` | `<roundId>-<walletId>` | `platformTxId` | `platformTxId` | 차감 |
| `cancelBet` · `voidBet` | 그 베팅의 것 | `cancel-<platformTxId>` | `platformTxId` | 취소(늦은 베팅을 막는다) |
| `settle` | 위와 같다 | `settle-<platformTxId>` | `platformTxId` | 베팅 번호의 첫 정산 |
| `resettle` | 위와 같다 | `resettle-<platformTxId>-<updateTime>` | 트랜잭션 ID | 베팅 번호의 정정(차액) |
| `voidSettle` | 그 베팅의 것 | `void-<platformTxId>` | `platformTxId` | 재정산 한 건(스테이크 − 준 금액) |
| `tip` · `cancelTip` | `platformTxId` | `platformTxId` | `platformTxId` | 팁(새 종류 — Q10 · Q11) |

- 라운드 ID에 회원을 붙이는 것은 Allbet과 같다 — `roundId`의 예시(`Mexico-01-GA…`)가 테이블의 한 판으로 보이고, 우리 열린 라운드는 회원 하나의 것이기 때문이다. 이미 회원마다 다른 값이었더라도 해가 없다.
- 판에 베팅이 여럿이고 정산이 `platformTxId`마다 오므로 Allbet의 길(베팅 번호 = `platformTxId`)을 쓴다. 라운드는 그 라운드의 베팅이 모두 정산되면 닫힌다.

## 지금 구조에 그대로 얹으면 깨지는 곳
1. **베팅이 여럿 실린 `bet`** — `GameEventService`는 사건을 차례로 처리하다 실패하면 멈춘다. 둘째 베팅이 잔액 부족이면 첫째는 이미 빠졌는데, **AWC는 `0000`이 아닌 답을 받으면 취소를 보내지 않는다.** 회원의 돈만 빠진 채 남는다. Allbet은 함께 온 베팅을 거래 하나로 묶지만 AWC는 `platformTxId`마다 따로 취소 · 정산하므로 묶을 수 없다. 앞에서 성립한 것을 우리가 되돌리는 처리가 필요하다(질문 Q5).
2. **`voidSettle`** — 정산한 베팅을 통째로 무효로 하는 사건이 없다. 지금의 취소는 정산한 베팅을 되돌리지 않는다.
3. **`tip`** — 베팅도 지급도 아닌, 회원이 내는 돈이 없다.
4. **`resettle`의 중복** — 정정마다의 고유 번호가 없다. 같은 베팅의 두 번째 정정과 첫 정정의 재전송을 `platformTxId`만으로는 가를 수 없다.

## 내가 정한 것 (묻지 않았다)
1. **콜백 주소는 `/callback/l-sxcs/wallet`이다** — AWC에 줄 주소 하나이고 어댑터가 `action`으로 가른다.
2. **세션 찾기 · 통화는 Allbet과 같다**: 베팅은 그 회원의 가장 최근 세션, 정산 · 취소의 월렛은 원 베팅이 쓴 것. `getBalance`에 통화가 없으므로 회원 하나는 통화 하나다.
3. **게임은 로비 하나로 등록한다**(`l-sxcs-lobby` · `LIVE`). 등록하면 운영 중지다.
4. **`key`는 고정 시간으로 견주고 원문 로그에서 가린다.** 서명이 없으므로 콜백 앱 앞에서 AWC의 IP만 받게 하는 것이 필요하다(배포의 일).
5. **`gameInfo`는 읽지 않는다**(매뉴얼이 검증하지 말라고 한다).
6. **로그인 요청은 `isLaunchGameTable` 없이 로비로 연다.**
7. **금액 0인 `settle`은 낙첨이다**(첫 정산 · 지급 0).

## 질문 (답을 받아야 짓는다)

### 우리가 정할 것
- Q1 · Q2 · Q3은 답을 받았다(위 "사용자 결정").
- **Q10 · Q11도 답을 받았다**(위 "사용자 결정") — Q10은 제안 ⓐ(`debit` + `isTip`), Q11은 제안과 달리 GGR에 넣는다. 베팅 금액 · 유효 베팅에는 넣지 않고 팁 열로 따로 적는 것은 우리가 그렇게 읽은 것이다.

### AWC에 물을 것 (또는 실제 콜백의 값으로 확인할 것)
- Q4 · Q5는 사용자가 답했다(위 "사용자 결정"). 남은 확인 하나: 정정을 가르는 `updateTime`이 **재전송에도 그대로인지** — 달라도 금액이 같으면 차액이 0이라 돈은 움직이지 않는다.
- **Q6. `settleType`이 `SEXYBCRT`에서 언제나 `platformTxId`인가.** 다른 값이면 거절하고 ERROR를 남길 생각이다.
- **Q7. `bet`의 제한 시간은 몇 초인가 · 다시 보내기의 간격과 횟수는.** 에이전트 콜백의 제한(5초)과 맞춰 봐야 한다.
- **Q8. 포크뎅(PokDeng)처럼 스테이크보다 더 잃을 수 있는 게임에서 `betAmount`에 보증금이 들어 있나.** 8.2절은 보증금이 있는 게임의 실제 금액이 다르다고 적는데 `bet`에는 그 필드가 없다.
- **Q9. `userId`가 모르는 회원이거나 `voidSettle` 뒤에 `resettle`이 오는 일이 있나.**

### 받아야 할 것
`cert` · `agentId` · API 주소 · **`betLimit`의 ID(통화마다)** · AWC의 콜백 IP 목록.

## 구현 순서 (답을 받은 뒤)
- [x] ① 등록(마이그레이션 — 게임사 · 통화 · 로비) · 실행기(`createMember` → `doLoginAndLaunchGame`) · 어댑터의 인증 · `getBalance`
- [x] ② `bet` · `cancelBet` · `voidBet` · `settle` · 여러 베팅의 되돌리기(Q5) · `ProviderRulesIT`에 `Dialect` 하나
- [x] ③ `resettle` · `voidSettle` · `tip` · `cancelTip`
- [x] ④ 로컬 통합 검증 · `docs/providers/sexycasino.md`(두 레포) · 표 갱신

## 확인하지 못한 것
- 전에 보지 못한 조각을 구현하기 전에 다시 읽었다: 실행 응답의 필드는 `status` · `url` · `extension` · `desc`이고, `voidType`은 2(게임 무효) · 9(부정)다. `cancelBet`의 응답 설명은 ②에서 다시 본다.
- `gameCode = MX-LIVE-001`로 열었을 때 로비가 뜨는지는 매뉴얼의 글(`isLaunchGameTable`의 기본 = 로비)에서 읽은 것이다.
- 실제 호출은 하지 않았다.

## 세션 로그
- 2026-12-24 workspace — 매뉴얼을 읽고 초안을 썼다. 구현은 Q1–Q3의 답을 기다린다.
- 2026-12-24 workspace · xgs-api-v2 — Q1–Q3의 답을 받았다. ①을 구현했다: V0081(게임사 · 로비 — 운영 중지) · 실행기(`createMember` → `doLoginAndLaunchGame`) · 어댑터의 인증과 `getBalance`(그 밖의 `action`은 1036). 팁을 종류로 두면서 새로 정할 것(Q10 · Q11)이 생겼다. 실제 호출은 하지 않았다.
- 2026-12-24 xgs-api-v2 · admin-frontend-v2 — Q4 · Q5 · Q10 · Q11의 답을 받아 ②③을 구현했다. **공통 구조에 더한 것**: 콜백 하나에 사건이 여럿일 때의 묶음(`Together` — 차례로 · 전부 되거나 전부 안 됨 · 하나씩) · 정산한 베팅의 무효(`BET_VOID`) · 통화 없이 온 정산이 그 베팅의 통화를 쓰는 길 · 팁(`TIP` · `TIP_CANCEL` · V0082). 다른 게임사의 정정도 봤다 — Allbet(수동 정산마다 거래 번호) · Pragmatic Play(`adjustment`마다 `reference`)는 이미 여러 번 받고 멱등이다. `ProviderRulesIT`에 SexyCasino의 `Dialect`를 더했다. 화면은 리포트 · 정산서의 팁 열과 거래 · 원장 · 점검의 이름이다. 실제 호출은 하지 않았다.
- **정한 것**(묻지 않은 것): 되돌린 베팅의 재전송은 실패로 답한다(성립했다고 답하면 AWC는 우리가 되돌린 베팅을 진행한다) · 정산 · 취소가 여럿이면 하나가 실패해도 나머지는 처리하고 답은 실패다(다시 오면 남은 것만 처리된다) · 아직 정산하지 않은 베팅의 `voidSettle`은 "다시 보내라"(`1028`)로 답한다.
- **알려진 한계**: 정정끼리의 앞뒤를 가르지 않는다(처음 온 옛 정정이 새 정정보다 늦게 도착하면 옛 금액이 된다) · 정정이 첫 정산보다 먼저 오면 뒤에 온 `settle`은 거절된다 · AWC는 라운드의 끝을 알리지 않아 끝난 라운드의 새 베팅을 가려내지 못한다.
- 2026-12-24 workspace — ④ 로컬 통합 검증: 네 앱 · PG · Redis와 가짜 AWC · 가짜 에이전트를 격리된 환경에 띄워 두 모드로 돌렸다. SexyCasino 94개와 다른 게임사의 확인(모두 합쳐 1,370개)이 모두 맞았고, 끝난 하루의 원장 점검(880줄) · 집계 대조 점검은 `CLEAN`, 버킷의 팁 합과 원장의 팁 합 · 에이전트의 잔액과 시나리오가 센 값이 같았다. 가짜 서버라 **실제 AWC와의 차이는 드러나지 않는다.**
