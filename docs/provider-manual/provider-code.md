# 게임사 코드 매핑

게임사(프로바이더)마다의 **코드**를 적어 놓은 표다. V2의 게임사 코드(`provider.provider_code`)는 이 표의 "코드" 열 글자 그대로다.

- **코드**: `<분류 한 글자>_<약어>s`(`L_EVLs`) — 글자 그대로 쓴다(대소문자 포함 · 다듬지 않는다). 머리글자는 분류의 표지다(아래 표).
- **레거시 코드**(숫자): **참고용이다 — 실제로 쓰이지 않고 없앨 값이다.** 자릿수나 대역이 맞지 않는 값이 있어도 따지지 않는다(받은 그대로 적었다).
- **콜백 경로의 이름**: 게임사 콜백 주소 `/callback/{providerCode}/…`의 `{providerCode}` 자리에는 코드를 **전부 소문자로 바꾸고 언더바를 하이픈으로 바꾼 글자**가 들어간다(`L_EVLs` → `l-evls` · `R_PPs` → `r-pps`). 표의 "콜백 경로" 열이 그 값이다.
- **연동 매뉴얼의 자리**: 게임사의 연동 문서는 이 폴더 아래 **"코드" 열의 글자 그대로 만든 디렉토리**에 둔다(`docs/provider-manual/L_EVLs/` — 규칙은 같은 폴더의 `README.md`).
- **1차 게임사 3사**(계획서 0147): Evolution(`L_EVLs`) · Pragmatic Play(라이브 `L_PPs` · 슬롯 `R_PPs`) · BTi(`S_BTIs`).
- 줄 수: 79.

| 머리 | 분류 | 줄 수 |
|---|---|---|
| `L_` | 라이브 (`LIVE`) | 20 |
| `R_` | 슬롯 · RNG (`RNG`) | 51 |
| `S_` | 스포츠 (`SPORTS`) | 5 |
| `C_` | 크래시 (`CRASH`) | 1 |
| `A_` | 아케이드 (`ARCADE`) | 2 |

분류의 이름은 머리글자에서 읽어 낸 것이다. 게임의 분류는 게임마다의 값(`game.category`)이 정하고, 머리글자는 사람이 읽는 표지로만 쓴다.

## 라이브 — `L_` (20)

코드 순서.

| 게임사 | 코드 | 콜백 경로 | 레거시 코드(참고) | 비고 |
|---|---|---|---|---|
| Allbet | `L_ABs` | `l-abs` | 1003 |  |
| DreamGame | `L_DRGs` | `l-drgs` | 10040 |  |
| Evolution(Direct) | `L_EVLs` | `l-evls` | 10027 | 1차 게임사 · `L_EVOs`와는 다른 프로바이더(같은 게임 · 다른 연동) |
| Evolution | `L_EVOs` | `l-evos` | 10001 | `L_EVLs`와는 다른 프로바이더 · 1차 게임사 아님(나중에 연동) · 연동 묶음 B |
| Ezugi | `L_EZGs` | `l-ezgs` | 10019 |  |
| ICONIC21 | `L_ICOs` | `l-icos` | 10015 |  |
| IDN Live | `L_IDNs` | `l-idns` | 10038 |  |
| Microgaming Grand Lobby | `L_MGGLs` | `l-mggls` | 10031 |  |
| Microgaming Lobby | `L_MGLs` | `l-mgls` | 10032 |  |
| MT Live | `L_MTLs` | `l-mtls` | 10037 |  |
| Oriental Live | `L_OGs` | `l-ogs` | 10007 |  |
| PlayaceLive | `L_PAs` | `l-pas` | 10041 |  |
| PragmaticPlay LIVE | `L_PPs` | `l-pps` | 10010 | 1차 게임사 · `R_PPs`와 같은 프로바이더(연동 방식 같음) · API 키와 콜백 경로는 따로 |
| Pretty Gaming | `L_PRTs` | `l-prts` | 10028 |  |
| PlayTech Live | `L_PTs` | `l-pts` | 10029 |  |
| SA Gaming | `L_SAs` | `l-sas` | 10018 |  |
| SexyCasino | `L_SXCs` | `l-sxcs` | 10004 |  |
| Vivo | `L_VIVs` | `l-vivs` | 10002 |  |
| WM Casino | `L_WMs` | `l-wms` | 10011 |  |
| Winfinity | `L_WNFs` | `l-wnfs` | 10017 |  |

## 슬롯 · RNG — `R_` (51)

코드 순서.

| 게임사 | 코드 | 콜백 경로 | 레거시 코드(참고) | 비고 |
|---|---|---|---|---|
| 2J Single | `R_2JSs` | `r-2jss` | 20094 |  |
| 5G | `R_5Gs` | `r-5gs` | 20071 |  |
| Amigo Gaming | `R_AMGs` | `r-amgs` | 20080 |  |
| Aspect | `R_ASPs` | `r-asps` | 20003 |  |
| Booming Games | `R_BMGs` | `r-bmgs` | 20049 | 연동 묶음 B |
| Booongo | `R_BNGs` | `r-bngs` | 20001 |  |
| BigPot gaming | `R_BPGs` | `r-bpgs` | 50001 |  |
| BigTimeGaming | `R_BTG2s` | `r-btg2s` | 20087 | 연동 묶음 A |
| BTgaming | `R_BTGMs` | `r-btgms` | 20104 |  |
| Big Time Gaming | `R_BTGs` | `r-btgs` | 20044 | 연동 묶음 B |
| Cosmoplay | `R_COSs` | `r-coss` | 20093 |  |
| CQ9 | `R_CQ9s` | `r-cq9s` | 20009 |  |
| Facai | `R_FACs` | `r-facs` | 20073 |  |
| Gambit studio | `R_GBSs` | `r-gbss` | 20082 |  |
| Genesis | `R_GNSs` | `r-gnss` | 20014 |  |
| Gametech | `R_GTs` | `r-gts` | 20102 |  |
| Habanero | `R_HBNs` | `r-hbns` | 20086 |  |
| Hacksaw | `R_HCWs` | `r-hcws` | 20098 |  |
| Hissho dragon | `R_HDs` | `r-hds` | 20106 |  |
| IDN Slot | `R_IDNs` | `r-idns` | 20091 |  |
| In&Out | `R_INOs` | `r-inos` | 20096 |  |
| JDB | `R_JDs` | `r-jds` | 20113 |  |
| JILI | `R_JILs` | `r-jils` | 20074 |  |
| Joker | `R_JKs` | `r-jks` | 20103 |  |
| KING Maker | `R_KMs` | `r-kms` | 50000 |  |
| microslot | `R_MCLs` | `r-mcls` | 20114 |  |
| Microgaming Slot | `R_MGSs` | `r-mgss` | 20083 |  |
| Netent | `R_NETs` | `r-nets` | 20041 | 연동 묶음 B |
| Nolimit city | `R_NLC2s` | `r-nlc2s` | 20090 | 연동 묶음 A |
| No Limit City | `R_NLCs` | `r-nlcs` | 20013 | 연동 묶음 B |
| Netnet | `R_NT2s` | `r-nt2s` | 20088 | 연동 묶음 A |
| Oriental Slot | `R_OGs` | `r-ogs` | 20040 |  |
| OneTouch | `R_OTCs` | `r-otcs` | 20046 | 연동 묶음 B |
| PlayaceSlot | `R_PAs` | `r-pas` | 20099 |  |
| PG soft | `R_PGs` | `r-pgs` | 20020 |  |
| Pinoy games | `R_PGSs` | `r-pgss` | 20107 |  |
| PlaynGo(new line) | `R_PNGs` | `r-pngs` | 20097 |  |
| PragmaticPlay Slot | `R_PPs` | `r-pps` | 2804 | 1차 게임사 · `L_PPs`와 같은 프로바이더(연동 방식 같음) · API 키와 콜백 경로는 따로 |
| PlayTech Slot | `R_PTs` | `r-pts` | 20076 |  |
| Relax Gaming | `R_RLXs` | `r-rlxs` | 20012 |  |
| Redtiger | `R_RT2s` | `r-rt2s` | 20089 | 연동 묶음 A |
| Red Tiger | `R_RTs` | `r-rts` | 20042 | 연동 묶음 B |
| SLOTMIL | `R_SLMs` | `r-slms` | 20075 |  |
| SUNNI GAMES | `R_SNIs` | `r-snis` | 20110 |  |
| SexySlot | `R_SSs` | `r-sss` | 20108 |  |
| Winfast | `R_WFs` | `r-wfs` | 20105 |  |
| Wicked | `R_WKDs` | `r-wkds` | 20109 |  |
| World Match | `R_WMCs` | `r-wmcs` | 20047 | 연동 묶음 B |
| Winspinity | `R_WNSs` | `r-wnss` | 20036 |  |
| Wazdan | `R_WZDs` | `r-wzds` | 20045 | 연동 묶음 B |
| Yggdrasil | `R_YGGs` | `r-yggs` | 20011 |  |

## 스포츠 — `S_` (5)

코드 순서.

| 게임사 | 코드 | 콜백 경로 | 레거시 코드(참고) | 비고 |
|---|---|---|---|---|
| BTi | `S_BTIs` | `s-btis` | 40004 | 1차 게임사 |
| BT1 | `S_BTOs` | `s-btos` | 40001 |  |
| ODDIN | `S_ODNs` | `s-odns` | 40065 |  |
| SABA | `S_SABs` | `s-sabs` | 40008 |  |
| S+ | `S_SPLs` | `s-spls` | 40002 |  |

## 크래시 — `C_` (1)

코드 순서.

| 게임사 | 코드 | 콜백 경로 | 레거시 코드(참고) | 비고 |
|---|---|---|---|---|
| Aviator | `C_AVTs` | `c-avts` | 30000 |  |

## 아케이드 — `A_` (2)

코드 순서.

| 게임사 | 코드 | 콜백 경로 | 레거시 코드(참고) | 비고 |
|---|---|---|---|---|
| 155 | `A_155s` | `a-155s` | 50004 |  |
| SPRIBE | `A_SPRs` | `a-sprs` | 50005 |  |

## 연동 묶음 — 연동 방식이 같은 코드들

"같은 프로바이더"라고 부르는 것은 **연동 방식이 같다**는 뜻이다(같은 매뉴얼 · 같은 요청과 응답의 형식). 묶음 안의 코드는 모두 연동한다.

| 묶음 | 코드 |
|---|---|
| A | `R_BTG2s` · `R_NT2s` · `R_RT2s` · `R_NLC2s` |
| B | `L_EVOs` · `R_NETs` · `R_RTs` · `R_NLCs` · `R_BTGs` · `R_WZDs` · `R_OTCs` · `R_WMCs` · `R_BMGs` |
| Pragmatic Play | `L_PPs` · `R_PPs` |

- 묶음 A와 B는 이름이 같은 게임사를 담고 있어도(Big Time Gaming · Netent · Red Tiger · No Limit City) **서로 다른 연동**이다.
- **Evolution의 두 줄**(`L_EVLs` · `L_EVOs`)은 같은 게임을 주는 **다른 프로바이더**다(연동 방식이 다르다). 둘 다 연동하고, 1차 게임사는 `L_EVLs`뿐이다 — `L_EVOs`(묶음 B)는 나중에 연동한다.

## API 키와 콜백 경로

연동 방식이 같은 코드들 안에서도 API 키를 두는 방식은 게임사마다 둘 가운데 하나다.

| 방식 | API 키 | 콜백이 들어오는 경로 |
|---|---|---|
| 키 하나로 여러 코드 | 묶음의 코드들이 API 키 하나를 함께 쓴다 | **한 경로**로 들어온다(코드마다 나뉘지 않는다) |
| 코드마다 키 | 코드마다 API 키가 따로 있다 | **코드마다 경로가 나뉜다**(`/callback/{그 코드의 콜백 경로}/…`) |

게임사마다의 방식(사용자가 알려 준 것 · 매뉴얼에서 읽은 것만 적는다):

| 게임사 | 코드 | 방식 | 콜백 경로 | 근거 |
|---|---|---|---|---|
| Pragmatic Play | `L_PPs` · `R_PPs` | 코드마다 키 — API 키가 코드마다 따로 발급된다 | 코드마다 — `/callback/l-pps/…` · `/callback/r-pps/…` | 사용자 2026-12-22 |

- 표에 없는 게임사는 아직 모른다 — 그 게임사의 매뉴얼에서 읽어 이 표에 적는다(위 묶음 표는 연동 방식이 같다는 것만 말한다).
- 키 하나로 여러 코드를 쓰는 묶음의 한 경로에 어느 이름을 쓸지도 그때 정한다.

## 코드의 형태 — 결정 (2026-12-22)

- **글자 코드를 쓴다.** 레거시 코드(숫자)는 없앨 값이고 V2의 어디에도 키로 쓰지 않는다.
- **글자를 다듬지 않는다**(대문자로 올리거나 끝의 `s`를 떼지 않는다) — DB · 에이전트 API · 관리자 화면 · 이 폴더의 디렉토리는 표의 글자 그대로다. 비교는 전체 일치다(대소문자를 가린다).
- **주소에서만 모양이 바뀐다** — 게임사 콜백 주소의 `{providerCode}`는 소문자 + 하이픈이다(위 "콜백 경로" 열). 코드에 하이픈이 없고 대소문자만 다른 코드가 없어 경로의 이름에서 코드를 거꾸로 찾을 수 있다(79개 모두 서로 다르다).
- 게임사를 등록하는 자리(시드 · 마이그레이션)와 어댑터의 상수는 이 표의 글자를 복사해 쓴다.

## 받은 순서 그대로

처음 받은 스프레드시트의 줄 순서다(맞춰 볼 때 쓴다). 그 뒤 달라진 것: PragmaticPlay Slot을 더했다(맨 끝 줄) · 코드가 없던 "PratmaticPlay Live high limit" 줄을 지웠다 · PlaynGo(new line)의 코드를 `R_PNGs`로 고쳤다.

| # | 게임사 | 레거시 코드(참고) | 코드 |
|---|---|---|---|
| 1 | Evolution(Direct) | 10027 | L_EVLs |
| 2 | Allbet | 1003 | L_ABs |
| 3 | SexyCasino | 10004 | L_SXCs |
| 4 | PragmaticPlay LIVE | 10010 | L_PPs |
| 5 | Oriental Live | 10007 | L_OGs |
| 6 | Oriental Slot | 20040 | R_OGs |
| 7 | CQ9 | 20009 | R_CQ9s |
| 8 | SexySlot | 20108 | R_SSs |
| 9 | Evolution | 10001 | L_EVOs |
| 10 | Netent | 20041 | R_NETs |
| 11 | Red Tiger | 20042 | R_RTs |
| 12 | No Limit City | 20013 | R_NLCs |
| 13 | Big Time Gaming | 20044 | R_BTGs |
| 14 | Wazdan | 20045 | R_WZDs |
| 15 | OneTouch | 20046 | R_OTCs |
| 16 | World Match | 20047 | R_WMCs |
| 17 | Booming Games | 20049 | R_BMGs |
| 18 | BigTimeGaming | 20087 | R_BTG2s |
| 19 | Netnet | 20088 | R_NT2s |
| 20 | Redtiger | 20089 | R_RT2s |
| 21 | Nolimit city | 20090 | R_NLC2s |
| 22 | PG soft | 20020 | R_PGs |
| 23 | Microgaming Slot | 20083 | R_MGSs |
| 24 | Microgaming Grand Lobby | 10031 | L_MGGLs |
| 25 | Microgaming Lobby | 10032 | L_MGLs |
| 26 | Booongo | 20001 | R_BNGs |
| 27 | Relax Gaming | 20012 | R_RLXs |
| 28 | Yggdrasil | 20011 | R_YGGs |
| 29 | PlaynGo(new line) | 20097 | R_PNGs |
| 30 | Pretty Gaming | 10028 | L_PRTs |
| 31 | BT1 | 40001 | S_BTOs |
| 32 | BTi | 40004 | S_BTIs |
| 33 | S+ | 40002 | S_SPLs |
| 34 | Habanero | 20086 | R_HBNs |
| 35 | DreamGame | 10040 | L_DRGs |
| 36 | WM Casino | 10011 | L_WMs |
| 37 | SA Gaming | 10018 | L_SAs |
| 38 | Vivo | 10002 | L_VIVs |
| 39 | Ezugi | 10019 | L_EZGs |
| 40 | 5G | 20071 | R_5Gs |
| 41 | Winfinity | 10017 | L_WNFs |
| 42 | Winspinity | 20036 | R_WNSs |
| 43 | Genesis | 20014 | R_GNSs |
| 44 | ODDIN | 40065 | S_ODNs |
| 45 | Aspect | 20003 | R_ASPs |
| 46 | ICONIC21 | 10015 | L_ICOs |
| 47 | Facai | 20073 | R_FACs |
| 48 | JILI | 20074 | R_JILs |
| 49 | SLOTMIL | 20075 | R_SLMs |
| 50 | PlayTech Live | 10029 | L_PTs |
| 51 | PlayTech Slot | 20076 | R_PTs |
| 52 | KING Maker | 50000 | R_KMs |
| 53 | Amigo Gaming | 20080 | R_AMGs |
| 54 | BigPot gaming | 50001 | R_BPGs |
| 55 | Gambit studio | 20082 | R_GBSs |
| 56 | SABA | 40008 | S_SABs |
| 57 | Aviator | 30000 | C_AVTs |
| 58 | MT Live | 10037 | L_MTLs |
| 59 | IDN Live | 10038 | L_IDNs |
| 60 | IDN Slot | 20091 | R_IDNs |
| 61 | Cosmoplay | 20093 | R_COSs |
| 62 | 2J Single | 20094 | R_2JSs |
| 63 | In&Out | 20096 | R_INOs |
| 64 | Hacksaw | 20098 | R_HCWs |
| 65 | PlayaceLive | 10041 | L_PAs |
| 66 | PlayaceSlot | 20099 | R_PAs |
| 67 | Gametech | 20102 | R_GTs |
| 68 | Winfast | 20105 | R_WFs |
| 69 | Hissho dragon | 20106 | R_HDs |
| 70 | Pinoy games | 20107 | R_PGSs |
| 71 | Joker | 20103 | R_JKs |
| 72 | BTgaming | 20104 | R_BTGMs |
| 73 | Wicked | 20109 | R_WKDs |
| 74 | SUNNI GAMES | 20110 | R_SNIs |
| 75 | JDB | 20113 | R_JDs |
| 76 | 155 | 50004 | A_155s |
| 77 | SPRIBE | 50005 | A_SPRs |
| 78 | microslot | 20114 | R_MCLs |
| 79 | PragmaticPlay Slot | 2804 | R_PPs |
