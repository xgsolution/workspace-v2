# 0109 — 재정산(REFUND · RECOVERY) 받기

상태: done(2026-12-19 · 사용자 결정 2026-12-19) · 담당: 서버 @minjongi · 로드맵 R5 · R6 · 마스터플랜: §04(콜백 · 재정산 콜백) · §08(GGR) · ERD: §05(원장 — `RESETTLE_REFUND` · `RESETTLE_RECOVERY`) · §06(`game_transaction.type = RESETTLE` · `resettle_type` · 원본 참조) · 레거시: `docs/reference/api-analysis.md` "재정산 콜백" · 앞선 계획서: 0023(심리스 거래) · 0024(트랜스퍼 거래) · 0038 · 0042(집계 · 집계 대조)

## 목적 (두 문장)
게임사가 이미 끝난 거래를 나중에 바로잡는 사건(재정산 — 돌려주기 REFUND · 거두기 RECOVERY)을 받아 게임 거래 · 원장에 새 행으로 적고, 심리스 에이전트에게는 레거시 매뉴얼의 `resettlement` 콜백을 보낸다.
스키마 · 집계 · 리포트 · 정산서의 GGR 식은 이미 재정산 열을 갖고 있다(지금은 늘 0) — 이 계획서는 그 값을 채우는 길을 짓고 집계 대조 점검이 그 값도 원장과 맞춰 보게 한다.

## 결정
1. **원 거래는 거래 보존 기간(60일) 안에서 찾는다**(사용자 결정 2026-12-19). 먼저 중복 제거 키(7일 · PK 한 줄)를 보고, 없으면 새 인덱스 `game_transaction_member_txn_ix (member_id, provider_txn_id)`로 남아 있는 모든 일 파티션을 찾는다(파티션 drop이 창을 정한다 — 시각 조건을 걸지 않는다).
   - 원 거래가 될 수 있는 것: 같은 회원 · 통화 · 게임사의 **성립한(`SETTLED`) `BET` · `WIN`**. 같은 게임사 거래 ID의 줄이 둘이면(베팅과 당첨이 ID를 나눠 갖는 게임사) 나중에 적힌 것. 찾지 못하면 **10013**.
   - 취소된 베팅 · 이미 재정산된 거래도 원본이 될 수 있다(게임사가 안다 — 한 원본에 재정산이 여러 번 올 수 있다 · 금액은 원금과 무관하게 게임사 값 그대로 — 마스터플랜 v2.7).
2. **세션에 기대지 않는다** — 재정산은 세션이 지워진 뒤(만료 30일 뒤)에도 온다. 회원은 게임사가 아는 ID(`walletId`)로 찾고, **월렛 통화는 원 거래가 적은 월렛 줄**(`asset_log` 근거 = 원 거래 · 없으면 같은 라운드의 다른 거래의 줄)에서 읽는다 — 거기서 승계 그룹을 따라 살아 있는 그룹에 적는다(D22 — 다시 라우팅하지 않는다). 그런 줄이 하나도 없으면 10013 + WARN.
3. **게이트를 보지 않는다**(지급 · 취소와 같다 — 끝난 거래의 정정은 막지 않는다: 점검 · 중지 · 비활성 · 차단 · 게임 OFF와 무관).
4. **원장의 부호**(ERD §05): 심리스 `RESETTLE_REFUND` 월렛 −금액 · `RESETTLE_RECOVERY` 월렛 +금액(판정하지 않는다 — `postToWalletUnjudged`). 트랜스퍼 `RESETTLE_REFUND` 월렛 − / 게임사 지갑 + · `RESETTLE_RECOVERY` 게임사 지갑 − / 월렛 +(두 줄 · `transfer_id` 공유 · 합 0 · 월렛 쪽 줄은 맨 끝 — 계획서 0108).
5. **트랜스퍼 회수에서 게임사 지갑이 모자라면 10014로 거절한다**(사용자 결정 2026-12-19) — 아무것도 움직이지 않고 거래를 `FAILED`로 적어 같은 재정산의 재전송에 같은 답을 한다(트랜스퍼 차감과 같다). 함께 쌓인 다른 돈으로 메우거나 일부만 거두지 않는다.
6. **심리스는 원장이 먼저다**(지급 · 취소와 같다 — 게임사가 이미 일으킨 사건): 거래 + 원장을 한 트랜잭션에 적은 뒤 에이전트 `resettlement`를 **재시도를 청해** 보낸다. 답을 받지 못해도 되돌리지 않고 게임사에는 실패로 답하며, 게임사의 재전송은 잔액을 물어 성공으로 받는다. 회수(RECOVERY)도 같다 — 에이전트가 회원에게서 거두지 못한 몫은 에이전트의 것이다(우리 월렛은 거둔 것으로 적힌다).
7. **에이전트 본문은 레거시 매뉴얼 그대로다 — 에이전트에게 나가는 계약**: `POST [콜백 URL]/resettlement` · `{"userId","providerCode","gameId","currency","roundId","transactionId","amount","type"}` · 이 순서 · 전부 글자열 · `type`은 `"refund"` | `"recovery"` · 금액은 에이전트 표현(나누어떨어지지 않으면 10005) · `transactionId`는 재정산의 게임사 거래 ID · `roundId`는 게임사가 보낸 라운드 ID · `gameId`는 원 거래의 게임. 재정산에는 `refId`가 없다(매뉴얼에 없다).
8. **중복 제거**: 종류 `RESETTLE` + 재정산의 게임사 거래 ID(같은 PK — 회원 · 통화 · 종류 · ID · 게임사). 끝난 중복은 저장한 원 응답 · 처리 중이면 10004. 같은 원본에 다른 ID의 재정산이 오면 각각 적용한다.
9. **거래 행**: `type = RESETTLE` · `resettle_type` = `REFUND`|`RECOVERY` · 금액(양수) · 원본 참조(`original_txn_id` · `original_settled_at` — CHECK가 요구한다) · 라운드 = 원 거래의 라운드 · 게임 = 원 거래의 게임 · 라운드 합계는 건드리지 않는다(닫힌 라운드의 합계는 다시 쓰지 않는다 — 재정산은 베팅 · 당첨이 아니다). 잔액은 심리스 = 에이전트가 답한 값(앞 = 뒤 ∓ 금액) · 트랜스퍼 = 우리 지갑의 앞 · 뒤.
10. **금액은 0보다 커야 한다**(0은 10013 — 정정할 것이 없다).
11. **집계 대조 점검이 재정산도 본다** — 값 이름 `RESETTLE_REFUND_AMOUNT` · `RESETTLE_RECOVERY_AMOUNT`를 더한다(원장: 근거가 그 날 거래인 월렛 줄의 `RESETTLE_REFUND` 합의 반대 부호 · `RESETTLE_RECOVERY` 합). 버킷은 이미 센다(`AggregationRepository`).
12. **기준 어댑터의 형식**(시험용): `POST …/resettle {"walletId","currency","transactionId","originalTransactionId","roundId","amount","type":"refund"|"recovery"}` → `{"status":200,"currency","balance"[,"duplicate":true]}` — 세션 토큰이 없다.
13. **관리자 API**: 게임 거래 한 줄(`GameTransactionSummary` · `GameTransactionDetail`)에 `resettleType`(`REFUND`|`RECOVERY` · 재정산이 아니면 null)이 는다 — 새 오퍼레이션 · 권한은 없다. 원 거래 ID(`originalTxnId`)의 설명에 재정산을 더한다.

## 서버 — xgs-api-v2
- [x] 마이그레이션 `V0057__resettlement.sql` — 인덱스 하나(근거 쿼리: 원 거래 찾기) + 점검 값 이름의 CHECK
- [x] `domain/callback`: `GameResettle` · `ResettleParty` · `GameTxnRepository`(원 거래 찾기 · 월렛 통화 찾기 · 재정산 맥락) · `GameTxnWriter.applyResettle` · `transferResettle` · `GameTxnService.resettle` · `AgentCallbackBodies.resettlement`
- [x] `app-callback`: `CallbackType.RESETTLE` · 기준 어댑터 `resettle` · 진입점의 갈래
- [x] 집계 대조 점검: 재정산 두 값
- [x] 관리자 API: `resettleType` · 스냅샷
- [x] 테스트: 본문(`AgentCallbackBodiesTest`) · 어댑터 · 진입점 · 통합(심리스 · 트랜스퍼 · 중복 · 원본 없음 · 회수 부족 · 중복 제거 키가 지워진 원본 · 스테이크 0인 원본의 라운드에서 월렛 통화 찾기) · 집계 대조 — 그룹 교체 뒤의 재정산은 따로 시험하지 않았다(승계 그룹을 따라가는 `liveGroup`은 지급 · 취소와 같은 코드다)
- [x] 문서: 백엔드 `CLAUDE.md`
- [x] 완료 조건: Docker 빌드(통합 테스트 포함) · 집계 대조 CLEAN(`AggregationCheckIT`) — **실제 앱으로 한 번씩 돌려 보는 것은 하지 않았다**(아래 세션 로그)

## 프론트 — admin-frontend-v2
계획서 0110(끝 — admin-frontend-v2 #148).

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 R5 · R6 · README

## 하지 않는 것
스포츠의 재정산(`SETTLE` · `SETTLE_DEBIT` · BTi 흐름) · 보너스 · 당첨 한도 · 실제 게임사 어댑터(C2) · 재정산을 운영자가 일으키는 관리자 쓰기 · 정산서를 확정한 뒤의 재정산 반영(확정된 숫자는 바뀌지 않는다 — D18 · 그 뒤의 재정산은 다음 정산서의 기간에 든다).

## 세션 로그
- 2026-12-19 워크스페이스 — 계획서 작성. 사용자 결정(2026-12-19): 원 거래는 60일(거래 보존 기간)까지 찾는다(인덱스 추가) · 트랜스퍼 회수에서 지갑이 모자라면 10014로 거절.
- 2026-12-19 xgs-api-v2 — 구현 · 머지(#113). 전체 Docker 빌드(통합 테스트 포함 · 766 테스트)에서 `AgentWriteIT` 한 건이 DB 연결 실패로 떨어졌고 다시 돌려 통과했다. 뒤처리 #114: 게임 거래 상세의 원장 줄 종류(`ledgerKind`)의 열거에 재정산 둘이 빠져 있었다(프론트 작업 중에 발견).
- 2026-12-19 — **하지 않은 것**: 실제 앱(콜백 앱 + 워커)을 띄워 재정산을 한 번씩 보내고 그 날의 원장 점검 · 집계 대조를 돌리는 확인. 이 PC의 Docker 메모리가 모자랐다(다른 프로그램의 컨테이너가 15GiB 가운데 10.8GiB — 테스트 실행마다 다른 클래스가 파일을 읽지 못해 떨어졌다). 같은 흐름은 실제 PostgreSQL의 통합 테스트(`GameTxnIT` · `AggregationCheckIT`)가 본다. 일일 원장 점검은 재정산 줄을 따로 시험하지 않았다(줄의 체인 규칙은 종류와 무관하다). 인프라가 정해지면 G3 · G4의 시나리오에 재정산을 넣는다.
- 2026-12-19 실제 앱 확인(콜백 앱 + 가짜 에이전트 · 워커는 띄우지 않았다) — 심리스의 환불 · 회수가 원장 한 줄과 에이전트 `resettlement` 콜백으로 · 재전송은 `duplicate` · 모르는 원 거래는 10013 · 트랜스퍼는 두 줄 · 합 0 · 지갑이 모자란 회수는 10014 + `FAILED` · 화면에 "재정산 · 회수". **아직 하지 않은 것**: 재정산을 보낸 날의 원장 점검 · 집계 대조 점검을 워커로 돌려 보는 것.
- 2026-12-19 워커까지 실제 앱 확인(로컬 · 워커 + 관리자 API · 앱 계정 `xs_app`) — 재정산을 보낸 날(12-19 UTC)의 15분 버킷이 원장의 월렛 줄과 맞는다(에이전트 2 · 3 · KRW — 베팅 · 지급 · 재정산 환불 30 · 40 · 회수 50 · 100) · 에이전트 버킷 = 회원 버킷 · 리포트(`/admin/reports/agents`)의 `resettleRefundAmount` · `resettleRecoveryAmount` · GGR이 식대로(−2910 · −540) · 그 날의 원장 점검 `CLEAN`(20줄 — 재정산 줄 포함). 전날(12-18 · 부하 측정의 거래 34만 건)의 집계 대조 점검 `CLEAN`(18키 · 3초). 워커 로그의 ERROR 0. **남은 것**: 12-19의 집계 대조 점검 실행 그 자체 — 하루가 끝나지 않아 돌릴 수 없었다(`SKIPPED`가 되는 날 · 값은 위처럼 손으로 견줬다). 리포트 화면은 열지 않고 API의 값으로 봤다.
