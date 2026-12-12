# 0007 — 충전 (요청 → 실행 → 입금 확인 → 회수 · 원장 쓰기 경로의 첫 사용처)

상태: verifying(결정 1~9 확정 2026-12-11 · ① 시그니처 · ① 서버 · ① 프론트 머지 2026-12-11 · ② 시그니처 · ② 서버 · ② 프론트 머지 2026-12-12 · ③ 시그니처 · ③ 서버 · ③ 프론트 머지 2026-12-12 — 세 단계의 구현은 끝났다 · 미수금 임계는 2026-12-12 결정 10으로 정해져 ④ 단계로 잇는다 · ④ 시그니처 · ④ 서버 · ④ 프론트 머지 2026-12-12 — 네 단계의 구현은 끝났다 · 통합 검증 로컬 통과 2026-12-12 — done으로 넘기기 전에 남은 것은 아래 "확인이 필요한 것"의 ④ 기본값 · CI · `MigrationIT`) · 담당: 계약 / 서버 / 프론트 (미정) · 마스터플랜: §02 D20·D21·D22 · §09 G5 · ERD: §05(자산 로그) · §07(충전) · §09(감사) · §11(Redis) · 앞선 계획서: 0002(충전 — 이 계획서가 대체) · 0003(월렛 설계) · 0006(쓰기 공통 장치)

## 목적 (두 문장)
운영자가 에이전트의 월렛 그룹에 충전을 요청 · 실행 · 반려 · 취소하고, 입금을 확인하고, 실행한 충전을 회수할 수 있게 한다(두 상태 축 — D21). **잔액을 움직이는 첫 기능**이라서 `asset_log` 쓰기 경로의 최소판을 이 기능에서 함께 세운다.

## 지금 상태 (2026-12-11 코드 확인)
- **스키마는 있다.** `charge_request`(두 상태 축 · 요율/입금액 스냅샷 · `idempotency_key` UNIQUE) · `charge_recall` · `asset_log`(전·후 잔액 · `asset_seq` · 일 파티션) · `wallet_currency`(잔액 · `last_log_id`). 부분 인덱스 `charge_request_receivable_ix`(CHARGED)도 있다.
- **(2026-12-11 갱신) ① 단계의 서버는 있다** — 목록 · 상세 · 요청 · 취소 · 반려(`xgs-api-v2` PR #16 시그니처 · PR #17 구현). 아래 "코드는 없다"는 계획서를 쓴 시점의 상태다.
- **(2026-12-12 갱신) ② 단계의 서버도 있다** — 실행 · 입금 확인과 원장 쓰기 최소판 `domain/ledger`(`xgs-api-v2` PR #18 시그니처 · PR #19 구현 · V0016). 통화 행을 만드는 코드와 `asset_log`에 쓰는 코드가 생겼다. 회수 · 미수금과 Redis `wal:` 갱신은 지금도 없다.
- **코드는 없다.** `ChargeController`는 오퍼레이션이 없는 자리 표시자다. `asset_log`에 쓰는 코드 · 통화 행을 만드는 코드 · Redis `wal:` 갱신은 어디에도 없다 — 통화 잔액은 조회만 한다(`WalletRepository`).
- 권한 코드는 있다: `CHARGE_READ` · `CHARGE_REQUEST` · `CHARGE_EXECUTE` · `CHARGE_RECALL` · `PAYMENT_CONFIRM`. `SUPER`는 전부, `OPERATOR`는 `CHARGE_REQUEST`만 빼고 전부, `VIEWER`는 `CHARGE_READ`를 갖는다. **`CHARGE_REQUEST`는 `SUPER`와 에이전트 쪽 역할 `AGENT_ADMIN`만 갖는다.**
- **에이전트 쪽 관리자 로그인은 없다**(0005). `AGENT_ADMIN` 역할은 운영자 로그인에서 읽히지 않는다(V0014).
- 쓰기 공통 장치는 있다(0006): 멱등 키 재생(Redis `idem:{scope}` · 성공만 24h) · 업무 규칙 위반 `422` + `rule` · 사유 · 감사 로그 DB 기록(응답 뒤).
- **(2026-12-11 갱신) ① 단계의 프론트는 있다** — `features/charges` · `/agent/charge` 목록 · 상세 · 요청 · 취소 · 반려(`admin-frontend-v2` PR #91). 미수금 화면은 없다. 아래 문장은 계획서를 쓴 시점의 것이다.
- 프론트에 충전 · 미수금 feature는 없다. 포인트 화면 둘(`point-management` · `account-points`)은 레거시 개념의 목 화면이고 이 계획서와 무관하다.
- 0002의 "프론트" 완료 표시는 이 워크스페이스에 없는 코드에 대한 것이다. 0002의 "계약 변경"은 만들어지지 않은 계약 레포의 것이다.

## 결정 (2026-12-11 확정 — 오퍼레이션의 형태만 시그니처 PR에서 다듬는다)
1. **1차는 운영자가 에이전트를 지정해 요청한다.** 에이전트 쪽 관리자 로그인(자기 에이전트만 보는 세션)은 별도 계획서로 뺀다 — 로그인을 먼저 지으면 충전이 그만큼 밀린다. 그동안 `requested_by` · `cancelled_by`에는 운영자(`admin_user`)의 ID가 들어간다. 에이전트 쪽 로그인이 생기면 "누구의 ID인지"를 구분할 열이 필요하다(그때의 마이그레이션).
   - **`CHARGE_REQUEST`를 `OPERATOR`에게 준다(확정).** 지금은 `SUPER`만 요청 · 취소할 수 있다 — 실행은 하는데 요청은 못 하는 운영 담당자는 쓸모가 없다. ① 서버 단계의 마이그레이션(V0015) 한 줄.
2. **세 단계로 나눈다.** 단계마다 시그니처 PR → 구현 → 화면.
   - ① **요청 · 목록 · 상세 · 취소 · 반려** — 잔액이 움직이지 않는다. `charge_request` 행만 쓴다.
   - ② **실행 · 입금 확인** — 원장 쓰기 경로의 최소판(결정 3)을 여기서 만든다.
   - ③ **회수 · 미수금** — `charge_recall` + `CHARGE_RECALL` 줄, 미수금 합계.
3. **원장 쓰기 경로의 최소판을 충전 실행에서 짓는다**(`domain/ledger` — R3 원장 코어의 첫 조각).
   - 한 DB 트랜잭션에서: `wallet_currency` 행을 `FOR UPDATE`로 잡는다(없으면 만든다 — "통화는 첫 충전이 만든다" D22) → `asset_log` 한 줄(`asset_kind = WALLET` · 전·후 잔액 · `asset_seq` · `ref_type` · `ref_id` · `agent_id` = 요청의 에이전트) → `wallet_currency.balance` · `last_log_id` 갱신 → `charge_request` 상태 전이.
   - **Redis Lua 판정은 넣지 않는다.** 잔액을 바꾸는 경로가 이것 하나뿐인 동안은 행 잠금으로 충분하다. 콜백이 생기는 R3 본편에서 Redis `wal:{walletCurrencyId}`를 판정의 앞단으로 세우고, 그때 이 경로가 Redis도 함께 갱신하게 고친다(Redis는 DB에서 재구성 가능 — ERD §11).
   - **`asset_seq`는 `wallet_currency.last_asset_seq` 열에서 얻는다(확정).** 설계는 Redis `aseq:`다. 열을 더해(② 서버 단계의 마이그레이션) 행 잠금 아래에서 +1 한다 — `asset_log`가 일 파티션이라 "마지막 줄"을 찾아 읽는 것은 비싸다.
4. **멱등의 최종 판정은 DB다**(ERD §11 원칙대로 — 0006에서 넘긴 것).
   - 요청 생성: `charge_request.idempotency_key` UNIQUE. 같은 키가 다시 오면 처음 만든 행을 돌려준다.
   - 실행 · 취소 · 반려 · 입금 확인: 상태 전이가 한 번만 되도록 행 잠금 + 상태 검사로 막는다(REQUESTED에서만 · PENDING에서만). 두 번째 요청은 Redis 재생이 없어도 `422`로 거절된다.
   - 회수: 상태만으로는 두 번 실행을 막을 수 없다(부분 회수는 여러 번이 정상). `charge_recall`에 `idempotency_key` UNIQUE 열을 더한다(확정 · ③ 서버 단계의 마이그레이션).
   - Redis `idem:{scope}` 재생은 그 앞의 빠른 길로 그대로 둔다.
5. **감사 로그 — 돈이 움직이는 쓰기(실행 · 회수)는 같은 트랜잭션에 넣는다**(ERD §09 원칙대로 — 0006에서 넘긴 것). 서비스가 트랜잭션 안에서 `audit_log` 행을 쓰고, 인터셉터는 그 요청을 다시 쓰지 않는다(요청 속성으로 "이미 썼다"를 알린다). 기록 실패 = 요청 실패. 요청 · 취소 · 반려 · 입금 확인은 0006처럼 응답 뒤에 쓴다.
6. **목록은 page 방식이다**(`{ items, total, page, pageSize }`). 0002는 커서로 적었지만 충전은 대용량 목록이 아니다(하루 수백 건 수준).
7. **요율 산식은 가정대로 간다 — `payment_amount = point_amount × charge_rate_snapshot`**(100,000 포인트 · 0.10 → 10,000). C10의 답이 아직 없다. 계산은 한 곳(`domain`의 메서드 하나)에 두어 답이 달라지면 그 한 줄만 고친다. 이미 저장된 요청의 스냅샷은 바꾸지 않는다.
8. **상태 전이와 오류**(ERD §07 그대로)
   - 실행 · 취소 · 반려는 `REQUESTED`에서만. 입금 확인은 `PENDING`에서만이고 실행 축과 독립이다(결제 전 실행 가능 · 실행 전 입금 확인 가능). 회수는 `CHARGED`에서만, `Σ 회수액 ≤ point_amount`, 전액이면 `RECALLED`.
   - 전이할 수 없는 상태 · 한도 초과는 `422` + `10005` + `rule`. 선불 마스터의 회수가 잔액을 넘으면 `402` + `10014`. 비활성 에이전트에 대한 요청 · 실행은 `403` + `10015`(회수 · 입금 확인 · 취소 · 반려는 막지 않는다 — 정리할 수 있어야 한다).
   - 사유 필수: **반려 · 회수**. 취소 · 실행 · 입금 확인은 메모가 선택이다.
9. **요청의 규칙** — 그룹은 그 에이전트가 소속된 마스터의 살아 있는 그룹이어야 한다(미소속 에이전트는 요청할 수 없다). 통화는 `currency` 테이블에 있어야 한다. 포인트는 0보다 큰 십진 문자열(`^\d{1,16}(\.\d{1,8})?$`). 여신 정책(`wallet_credit`)이 없는 통화도 충전할 수 있다 — 여신은 판정 규칙이지 충전의 전제가 아니다.
10. **미수금 임계 — ④ 단계(2026-12-12 확정).**
   - **임계는 에이전트별로 저장한다.** 값이 없으면 제한이 없다. 금액은 **기준통화**로 적는다.
   - **기준통화는 시스템 전체에 하나다.** 여러 통화의 미수금을 기준통화로 환산한 **총액**을 임계와 견준다.
   - **환율은 운영자가 직접 입력한다**(통화별 · "그 통화 1 = 기준통화 얼마"). 바꾼 이력이 남는다(줄을 고치지 않고 더한다) · 감사 로그.
   - **환율이 없는 통화의 미수금은 총액에서 뺀다.** 실행을 막지 않는다 — 대신 어느 통화가 빠졌는지 조회 응답에 적어 화면이 알린다.
   - 판정은 **충전 실행**에서만 한다(`CHARGE_RECEIVABLE_LIMIT` · 422). 회수 · 입금 확인 · 취소 · 반려는 막지 않는다.
   - 아래는 구현하면서 잡은 기본값이다(다르게 정하면 "확인이 필요한 것"에 적은 한 곳씩이다): 기준통화는 **USD** · 판정은 **이번 충전의 입금액을 더한 총액**이 임계를 넘는지(이번 충전이 이미 입금 확인됐으면 미수금이 늘지 않으므로 판정하지 않는다) · 세는 것은 **그 에이전트의 충전**(하부 에이전트 것은 더하지 않는다) · 임계 저장은 `CREDIT_WRITE`, 환율 입력은 새 권한 `CONFIG_WRITE`(`SUPER`만).
11. **여신 정책이 없는 통화는 선불이다(2026-12-12 확정).** 선불이 기본이고, 후불은 여신 정책으로 따로 설정했을 때만이다 — ③ 서버가 구현한 그대로다(`LedgerRepository.allowsNegativeBalance`).

### 오퍼레이션 (형태는 단계별 시그니처 PR에서 다듬는다)
| 단계 | operationId | 메서드 · 경로 | 권한 | 본문 · 조건 |
|---|---|---|---|---|
| ① | `listCharges` | `GET /admin/charges` | `CHARGE_READ` | `agentId?` · `masterId?` · `chargeStatus?` · `paymentStatus?` · `currency?` · 요청 일시 범위 · `page` · `pageSize` |
| ① | `getCharge` | `GET /admin/charges/{chargeId}` | `CHARGE_READ` | 회수 이력 포함 |
| ① | `createCharge` | `POST /admin/charges` | `CHARGE_REQUEST` | `agentId` · `walletGroupId` · `currency` · `pointAmount` · `requesterMemo?` · `dueAt?` |
| ① | `cancelCharge` | `POST /admin/charges/{chargeId}/cancel` | `CHARGE_REQUEST` | `reason?` |
| ① | `rejectCharge` | `POST /admin/charges/{chargeId}/reject` | `CHARGE_EXECUTE` | `reason` |
| ② | `executeCharge` | `POST /admin/charges/{chargeId}/execute` | `CHARGE_EXECUTE` | `operatorMemo?` |
| ② | `confirmChargePayment` | `POST /admin/charges/{chargeId}/payment` | `PAYMENT_CONFIRM` | `paymentMemo?` |
| ③ | `recallCharge` | `POST /admin/charges/{chargeId}/recalls` | `CHARGE_RECALL` | `amount` · `reason` · `memo?` |
| ③ | `listReceivables` | `GET /admin/receivables` | `CHARGE_READ` | 에이전트 · 통화별 미수금 합계(서버 계산) |
| ④ | `listExchangeRates` | `GET /admin/exchange-rates` | `CONFIG_READ` | 기준통화 + 통화별 지금 환율(없으면 비어 있음) |
| ④ | `setExchangeRate` | `PUT /admin/exchange-rates/{currency}` | `CONFIG_WRITE`(신규) | `rate` · `memo?` — 이력 한 줄을 더한다 |
| ④ | `getAgentReceivableLimit` | `GET /admin/agents/{agentId}/receivable-limit` | `CHARGE_READ` | 임계 · 기준통화로 환산한 미수금 총액 · 환율이 없어 빠진 통화 |
| ④ | `setAgentReceivableLimit` | `PUT /admin/agents/{agentId}/receivable-limit` | `CREDIT_WRITE` | `limit`(비우면 해제) · `reason` |

쓰기의 응답은 바뀐 충전 한 건(`ChargeDetail`)이다(0006 결정 9와 같은 이유). 생성은 `201`, 나머지는 `200`. 금액 · 요율은 십진 문자열, 일시는 UTC.

### 규칙 코드 (422의 `rule` — 시그니처 PR에서 확정하면 바꾸지 않는다)
| 오퍼레이션 | rule | 뜻 |
|---|---|---|
| `createCharge` | `CHARGE_AGENT_NO_MASTER` | 에이전트가 마스터에 소속돼 있지 않다 |
| | `CHARGE_GROUP_NOT_IN_MASTER` | 그룹이 그 에이전트의 마스터 것이 아니거나 삭제됐다 |
| | `CHARGE_CURRENCY_UNKNOWN` | 없는 통화다 |
| `cancelCharge` · `rejectCharge` · `executeCharge` | `CHARGE_NOT_REQUESTED` | `REQUESTED` 상태가 아니다 |
| `executeCharge` | `CHARGE_RECEIVABLE_LIMIT` | 미수금 임계를 넘는다(결정 10 · ④) |
| `setExchangeRate` | `EXCHANGE_RATE_BASE_FIXED` | 기준통화의 환율은 1로 고정이다 |
| `confirmChargePayment` | `CHARGE_ALREADY_PAID` | 이미 입금 확인됐다 |
| | `CHARGE_NOT_PAYABLE` | 취소 · 반려된 요청이다 |
| `recallCharge` | `CHARGE_NOT_CHARGED` | `CHARGED` 상태가 아니다 |
| | `CHARGE_RECALL_EXCEEDS` | 남은 포인트보다 많이 회수하려 한다 |

## 계약 변경 — xgs-api-v2 시그니처 PR (단계마다 하나)
- [x] ① `listCharges` · `getCharge` · `createCharge` · `cancelCharge` · `rejectCharge` — 컨트롤러 메서드(본문 501) · DTO(`ChargeSummary` · `ChargeDetail` · 요청 셋) · `x-permission` · `rule` 목록 · `openapi/admin-api.json` 스냅샷
- [x] ② (PR #18 · 2026-12-12) `executeCharge` · `confirmChargePayment` — 본문은 메모 하나씩(`ExecuteChargeRequest` · `ConfirmChargePaymentRequest`), 응답은 `ChargeDetail` 그대로. 규칙 코드 `CHARGE_ALREADY_PAID` · `CHARGE_NOT_PAYABLE`을 더했다
- [x] ③ (PR #20 · 2026-12-12) `recallCharge` · `listReceivables` — 회수의 본문은 `amount` · `reason` · `memo?`, 응답은 `ChargeDetail`(200). 미수금은 에이전트 · 통화별 한 줄(`ReceivableSummary`) · page 방식 · 별도 컨트롤러(`/admin/receivables`)
- [x] ④ (PR #22 · 2026-12-12) `listExchangeRates` · `setExchangeRate` · `getAgentReceivableLimit` · `setAgentReceivableLimit` · `executeCharge`의 422 설명에 `CHARGE_RECEIVABLE_LIMIT` — 환율은 소수 12자리까지의 십진 문자열(`ExchangeRate` · `ExchangeRateList` — 기준통화 + 통화 전부), 임계 응답 `AgentReceivableLimit`은 임계 · 환산 총액 · 빠진 통화(`excludedCurrencies`)
- [ ] 단계마다 프론트 1명 리뷰 → 머지

## 서버 — xgs-api-v2
- [x] ① `domain/charge` — `ChargeService`(요청 · 취소 · 반려 · 조회) · `ChargeRepository` · 요청 규칙(결정 9) · 입금액 계산 한 곳(결정 7) · `idempotency_key` UNIQUE로 같은 요청 되돌려주기 · 개발용 시드에 충전 데이터
- [x] ① `V0015` — `OPERATOR`에 `CHARGE_REQUEST`(결정 1)
- [x] ② (PR #19 · V0016 · 2026-12-12) `domain/ledger` — 원장 쓰기 최소판(결정 3) · 마이그레이션 — `wallet_currency.last_asset_seq`(기존 행은 0) · `asset_seq` 발급 · 통화 행 생성 · 실행의 감사 로그를 같은 트랜잭션에(결정 5) · 인터셉터의 "이미 썼다" 건너뛰기
- [x] ② (PR #19 — 단위 테스트 + 로컬 DB에 실제 요청) 테스트: 실행 두 번(동시 포함)에 `asset_log` 한 줄 · 전·후 잔액 체인(`balance_after = balance_before + amount`) · `asset_seq` 단조 · 통화 행이 없던 그룹의 첫 충전 · 결제 전 실행 · 실행 전 입금 확인 · 비활성 에이전트 10015 · 감사 기록 실패 시 전체 롤백
- [x] ③ (PR #21 · 2026-12-12 · V0017) 마이그레이션 — `charge_recall.idempotency_key` UNIQUE · 회수(`charge_recall` + `CHARGE_RECALL` 줄 · `recalled_amount` 갱신 · 전액이면 `RECALLED` · 선불 잔액 초과 10014 · 후불 음수 허용 · `idempotency_key` UNIQUE) · 미수금 합계(ERD §07의 식 — `Σ payment_amount × (1 − recalled_amount / point_amount)`, CHARGED ∧ PENDING)
- [x] ④ (PR #23 · V0018 · 2026-12-12) 마이그레이션 — 환율 이력 테이블(`exchange_rate` · append-only) · 기준통화(`currency.is_base` · USD) · `agent.receivable_limit` · 권한 `CONFIG_WRITE`(`SUPER`만) · 실행의 임계 판정(임계가 있는 에이전트는 에이전트 행을 잡는다 — 충전 → 에이전트 → 통화 잔액) · 환율 · 임계 쓰기와 감사 로그(인터셉터)
- [x] (2026-12-12 — 로컬. CI · `MigrationIT`는 돌지 않았다) 완료 조건: `./gradlew build` · G5 — 두 축이 독립 전이하고 각각 일시가 남을 것 · 요율 · 입금액 스냅샷 불변 · 충전 실행 이중 0 · 결제 전 실행 가능 · 미수금 정확 집계 · 회수 이력 합 = `recalled_amount`
  - 2026-12-12 현재: 빌드 통과. G5 가운데 **두 축 독립 전이 · 스냅샷 불변 · 실행 이중 0 · 결제 전 실행 · 미수금 정확 집계 · 회수 뒤 잔액 정합**은 로컬 실제 DB에서 확인했다(②·③ 서버 PR의 체크리스트). **남은 것은 미수금 임계 차단 하나**다 — 미뤘다(아래 "확인이 필요한 것"). 그래서 이 줄은 열어 둔다.
  - 2026-12-12 통합 검증: 임계 차단까지 확인해 닫았다(아래 "통합 검증"과 세션 로그).

## 프론트 — admin-frontend-v2
- [x] ① (PR #91 · 2026-12-11 — 요청 대화상자는 차례로 고르는 대신 에이전트 ID · 그룹 ID · 통화를 글자로 받는다. 아래 "확인이 필요한 것") `features/charges/{schema,api,queries,mock-db,mock-handlers,write-schema,write-error,permissions}.ts` · `app/api/charges/**` 목 라우트 · 화면: 충전 목록(두 축 필터 · page) · 상세(회수 이력 · 메모) · 요청 대화상자(에이전트 → 그 마스터의 그룹 → 통화 → 포인트, 입금액은 **서버가 계산한 값만** 보여 준다) · 취소 · 반려(사유 필수)
- [x] ② (PR #92 · 2026-12-12) 실행 · 입금 확인 버튼(권한 코드별) · 실행 뒤 월렛 상세의 통화 잔액이 바뀌는지(`wallets` 쿼리 무효화)
- [x] ③ (PR #93 · 2026-12-12) 회수 대화상자(금액 · 사유 필수 · 10014 안내) · 미수금 화면(서버 합계) — `/agent/charge/receivables`. 남은 포인트를 화면에서 계산하지 않는다(서버의 포인트 · 회수 합계를 그대로 적고 초과는 서버가 거절). 목도 같은 규칙(여신 정책이 없는 통화 = 선불)
- [x] ④ (PR #94 · 2026-12-12) 환율 화면(조회 · 입력) · 에이전트의 미수금 임계(조회 · 저장 · 빠진 통화 안내) · 실행의 `CHARGE_RECEIVABLE_LIMIT` 문구
- [x] (네 단계의 PR에서 지켰다 — #91 · #92 · #93 · #94) 공통: 쓰기 패턴은 0006 그대로(멱등 키를 ref에 · 성공/4xx에 비움 · `rule`로 문구 고르기 · 금액은 문자열) · `config/backend-screens.ts` · `config/nav.ts` · 사전 5개 언어 · README 테스트 표
- [x] (2026-12-12 — 로컬 · 265 파일 / 1889 테스트. CI는 돌지 않았다) 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 낙관적 업데이트 없음

## 확인이 필요한 것
- **미수금 임계**(ERD §07 — "CHARGED · PENDING인 순 입금액 합이 임계를 넘으면 새 충전 실행을 막는다", G5 조건). 임계를 저장할 자리가 스키마에 없다. **(2026-12-12 결정 10으로 정해졌다 — ④ 단계. 아래는 미뤘던 때의 기록이다.)** ③에서도 미루기로 했다(2026-12-12) — 회수와 미수금 목록의 형태는 임계와 무관하고, 임계는 뒤에 규칙 코드 하나(`CHARGE_RECEIVABLE_LIMIT`)와 설정 API로 더해도 계약이 깨지지 않는다. 단위(에이전트 · 마스터 · 전체)와 저장 위치를 정해야 하고, 그때까지 **G5의 "임계 차단"은 열려 있다**.
- **미수금 줄의 단위와 값.** ③ 시그니처는 한 줄을 에이전트 · 마스터 · 통화로 잡았다 — 에이전트가 마스터를 옮기면 같은 에이전트 · 통화가 마스터별로 두 줄이 될 수 있다(충전은 요청 당시의 마스터로 센다). 계획에 없던 값 셋을 넣었다: `outstandingPointAmount`(회수되지 않고 남은 포인트 합) · `oldestChargedAt` · `earliestDueAt`. 전체 합계 줄은 없다(통화가 섞인다).
- **C10(요율 산식)** — 답이 없다(결정 7의 가정대로 간다).
- **`requested_by` · `cancelled_by`가 누구의 ID인가** — 결정 1대로면 운영자다. ERD는 "에이전트 관리자"로 적었다. 에이전트 쪽 로그인을 지을 때 구분 열을 더한다.
- **취소의 권한.** ERD는 취소를 "요청자"의 일로, 반려를 "운영자"의 일로 나눴다. 운영자가 대신 요청하는 동안은 둘의 차이가 권한 코드(`CHARGE_REQUEST` vs `CHARGE_EXECUTE`)와 기록되는 상태뿐이다.
- ~~**요청 일시 범위의 타임존.**~~ 정했다(① 시그니처 · PR #16) — UTC 일시 `requestedFrom`(이상) · `requestedTo`(미만)로 받는다.
- **비활성 마스터의 충전 요청.** ① 서버는 비활성 **에이전트**만 막는다(403 + 10015). 마스터가 비활성일 때의 규칙은 정한 것이 없어 막지 않는다 — 막기로 하면 새 `rule` 코드가 필요하다(시그니처 변경).
- **DB 판정으로 돌아온 재시도의 표시.** Redis의 응답 재생이 비어 DB가 같은 요청을 되돌려줄 때는 `X-Idempotent-Replay` 헤더가 붙지 않고 상태는 201이다(본문은 처음과 같다). 화면은 이 헤더를 쓰지 않는다.
- **그룹 교체와의 관계.** 교체의 선결 조건이 "그 그룹에 `REQUESTED` 요청이 없을 것"이다(ERD §07). 교체는 이 계획서에 없다(R3) — 교체를 지을 때 이 검사를 넣는다.
- **입금 확인의 거절 순서.** ② 서버는 이미 확인된 것을 먼저 알린다 — 취소 · 반려된 요청이어도 `PAID`면 `CHARGE_ALREADY_PAID`이고, `PENDING`일 때만 `CHARGE_NOT_PAYABLE`이다. 회수된(`RECALLED`) 충전의 입금 확인은 된다.
- **교체되어 없어진 그룹의 요청을 실행하면 500이다.** 계약에 규칙 코드가 없다. 교체의 선결 조건(아래 "그룹 교체와의 관계")이 지켜지면 일어나지 않는 상태라 불변식 위반으로 다뤘다 — 교체를 지을 때 다시 본다.
- **개발용 시드의 잔액에는 `asset_log` 줄이 없다.** 순번이 0에서 시작하므로 시드 잔액은 원장으로 설명되지 않는다(잔액 = 마지막 줄의 뒤 잔액이라는 검사는 첫 충전 뒤부터 맞는다). 시드에 기초 줄을 넣을지는 정하지 않았다.
- **원장의 부호 판정 — 여신 정책이 없는 통화는 선불로 본다.** ③ 서버부터 원장이 빼는 줄(회수)에서만 부호를 본다: 뺀 뒤 잔액이 음수인데 그 통화의 여신 정책이 `POSTPAID`가 아니면 402 + 10014. **여신 정책 행이 없는 통화**는 선불이다 — 안전한 쪽으로 구현했던 것을 **2026-12-12에 확정했다(결정 11)**. 여신 정책 변경(`putWalletCredit` — 마스터 행 잠금)과 회수(통화 잔액 행 잠금)는 서로 줄을 서지 않는다 — 회수는 판정 직전에 읽은 정책으로 본다. 베팅이 생기면 같은 판정을 Redis 앞단에서도 해야 한다.
- **교체되어 없어진 그룹의 충전도 회수된다**(그 그룹의 통화 잔액 행에서 뺀다). 그룹 교체가 아직 없어 실제로는 생기지 않는다 — 교체를 만들 때 잔액 이전과 함께 정한다(회수를 새 그룹의 잔액에서 뺄지).
- **같은 키의 회수가 다시 오면 "지금의 충전"을 돌려준다** — 그 회수 직후의 모습이 아니다(그 사이 다른 회수가 있었으면 함께 보인다). Redis의 응답 재생이 살아 있는 24시간 동안은 처음의 응답 그대로다.
- **요청 대화상자의 선택 UI.** 계획은 "에이전트 → 그 마스터의 그룹 → 통화"를 차례로 고르는 것이었는데 ① 프론트는 ID 와 통화 코드를 글자로 받는다 — 목 모드에 백엔드 형태의 에이전트 한 건 조회가 없어서다(`features/agent-list` 는 목이 없다). 고르게 하려면 에이전트 조회의 목을 먼저 짓거나 백엔드 모드에서만 고르게 해야 한다. 틀린 조합은 서버가 규칙 코드로 거절하고 화면이 그 입력 아래에 적으므로 기능은 된다 — 후속으로 둔다.
- **입금 기한의 입력.** ① 프론트는 `YYYY-MM-DD HH:mm` 글자를 UTC 로 읽는다. 날짜 선택 UI 와 에이전트 타임존 해석은 정하지 않았다.
- 0006에서 넘어온 것: 프론트 프록시를 지나면 `X-Idempotent-Replay` 헤더가 보이지 않는다 · 감사 `ip`는 프론트 서버 주소다.
- **④의 기본값(결정 10의 마지막 줄) — 확인이 필요하다.** ① 기준통화를 USD로 잡았다(설정 한 줄). ② 판정에 이번 충전의 입금액을 더한다 — ERD §07의 문장은 "합이 임계를 넘으면 새 실행을 막는다"라서 "이미 넘은 뒤에만 막는다"로도 읽힌다. ③ 하부 에이전트의 미수금은 더하지 않는다. ④ 임계 저장 권한은 `CREDIT_WRITE`, 환율 입력은 `CONFIG_WRITE`(`SUPER`만 — `OPERATOR`에게 줄지). ⑤ 환율이 바뀌면 같은 미수금의 환산 총액이 달라진다 — 판정은 실행하는 순간의 환율로 하고, 과거 판정을 다시 보지 않는다.

## 통합 검증 (상위 폴더)
- [x] (2026-12-12) 화면 조작만으로 요청 → 실행 → 입금 확인 → 부분 회수 → 전액 회수를 한 바퀴. `charge_request` · `charge_recall` · `asset_log` · `wallet_currency.balance` · `audit_log`가 서로 맞는지.
- [x] (2026-12-12) 같은 요청을 두 번 보냈을 때(더블 클릭 · 응답을 잃은 뒤 재시도 · **Redis를 비운 뒤 재시도**) 실행 · 회수가 한 번만 되는지.
- [x] (2026-12-12) 마스터플랜 · ERD · `api-contract.md` · 로드맵 갱신.

## 세션 로그
- 2026-12-11 workspace — 계획서를 썼다(draft). 0002를 대체한다. 결정 1~9와 "확인이 필요한 것"을 확정해야 ① 시그니처 PR을 시작할 수 있다.
- 2026-12-11 workspace — 결정 1~9와 딸린 셋(`OPERATOR`에 `CHARGE_REQUEST` · `last_asset_seq` 열 · `charge_recall.idempotency_key`)을 제안대로 확정했다. 마이그레이션 번호는 단계가 실제로 머지되는 순서대로 붙인다(V0015부터). 다음: ① 시그니처 PR(`xgs-api-v2`). "확인이 필요한 것"(미수금 임계 · 일시 범위의 타임존 등)은 그대로 열려 있다.
- 2026-12-11 xgs-api-v2 — ① 시그니처 머지(PR #16). 계획과 달라진 것: 본문이 가리키는 에이전트 · 그룹 · 통화가 없으면 422가 아니라 404다(월렛 쓰기와 같게 — `CHARGE_CURRENCY_UNKNOWN`은 만들지 않았다). 규칙 코드는 `CHARGE_AGENT_NO_MASTER` · `CHARGE_GROUP_NOT_IN_MASTER` · `CHARGE_NOT_REQUESTED` 셋이다. 취소 사유는 선택, 반려 사유는 필수다.
- 2026-12-11 xgs-api-v2 — ① 서버 머지(PR #17 · V0015). 서비스는 `ChargeQueryService` · `ChargeCommandService` 둘로 나눴다. 멱등 키는 운영자별로 구분해 저장한다(`admin:{adminId}:{키}`). 목록은 `charge_id` 내림차순이다. 로컬 DB · Redis + jar로 실제 요청을 확인했다: 목록 조건 · 상세 · 요청(입금액 서버 계산) · 거절(10015 · 404 · 422 셋 · 권한 403) · Redis를 비운 뒤 같은 키 재시도(같은 충전 · 행 1개 · 내용이 다르면 409 + 10004) · 같은 키 동시 4개(1건) · 취소와 반려 동시(하나만 성공) · `audit_log`의 대상 · 사유 · 앞뒤 값. 도중에 입금 기한(`due_at`) 형 지정 오류로 500이 나는 것을 찾아 고쳤다(단위 테스트는 SQL을 실행하지 않는다 — 실제 DB 확인이 필요한 이유). 확인하지 못한 것: `MigrationIT`의 새 권한 검사가 빌드에서 실제로 도는지. GitHub Actions는 조직 결제 문제로 돌지 않아 로컬 확인만 했다. 개발용 시드에 충전 요청 4건(요청 2 · 취소 1 · 반려 1)이 있다. 다음: ① 프론트(`admin-frontend-v2` — `pnpm api:sync` → `features/charges`). 화면이 403 + 10015(비활성 에이전트)와 403 + 10003(권한 없음)을 구분하는지 볼 것.
- 2026-12-11 admin-frontend-v2 — ① 프론트 머지(PR #91). 목 모드와 백엔드 모드(로컬 DB + 관리자 API) 양쪽에서 브라우저로 목록 · 조건 · 상세 · 요청 · 취소 · 반려를 확인했다 — 비활성 에이전트는 실제 10015 응답에 맞는 문구가 나오고, 조회 전용 계정에는 쓰기 버튼이 없다. 계획과 달라진 것: 요청 대화상자가 ID 를 글자로 받는다 · 월렛 목의 에이전트 4를 비활성으로 바꿨다(충전 목이 월렛 목의 에이전트 · 그룹을 본다) · 실행된 충전과 회수 이력은 목 데이터에만 있다. `.env.local` 이 없는 PC 에서는 `AUTH_SECRET` 을 실행할 때 넘겨야 로그인된다.
- 2026-12-12 xgs-api-v2 — ② 시그니처 머지(PR #18). 둘 다 본문은 선택 메모 하나(1~500자)이고 `ChargeDetail`을 답한다. 메모가 감사 로그의 사유가 된다. 실행의 응답은 200 · 403 · 404 · 409 · 422(`CHARGE_NOT_REQUESTED`), 입금 확인은 200 · 404 · 409 · 422(`CHARGE_ALREADY_PAID` · `CHARGE_NOT_PAYABLE`)다. 미수금 임계(`CHARGE_RECEIVABLE_LIMIT`)는 정해진 것이 없어 계약에 싣지 않았다.
- 2026-12-12 xgs-api-v2 — ② 서버 머지(PR #19 · V0016). 원장은 `LedgerService.postToWallet` 하나이고 부르는 쪽의 트랜잭션 안에서만 불린다. 잠그는 순서는 충전 행 → 통화 잔액 행이다(회수도 이 순서를 지킨다). 원장 줄의 멱등 키는 근거로 만든다(`charge_request:{chargeId}:CHARGE`). 실행의 감사 로그는 서비스가 커밋 전에 쓰고(`TransactionalAudit` · `AuditSink`), 공용 `AuditInterceptor`는 그렇게 표시된 요청의 성공 줄을 다시 쓰지 않는다 — 표시된 뒤 실패로 끝나면 `FAILED`를 남긴다. 입금 확인의 감사 로그는 응답 뒤에 쓴다. 로컬 DB · Redis + jar로 실제 요청을 확인했다: 실행(잔액 · 순번 · 로그 한 줄) · 같은 키 재전송(재생) · Redis를 비운 뒤 같은 키(422 · 잔액 그대로) · 통화 행이 없던 그룹의 한 충전에 동시 6개(200 하나 · 행 하나 · 로그 한 줄) · 같은 통화에 다섯 충전 동시(순번 연속 · 체인 일치) · 비활성 에이전트 10015 · 앱 계정의 `audit_log` INSERT를 거둔 상태의 실행(500 · 전부 그대로) · 입금 확인(실행 전 · 후 · 재확인 · 취소 · 반려) · 404 · 권한 403. 계약은 바뀌지 않았다. 확인하지 못한 것: `MigrationIT`의 V0016 검사가 빌드에서 실제로 도는지(마이그레이션은 로컬 DB에 적용해 봤다). 다음: ② 프론트(`admin-frontend-v2` — `pnpm api:sync` → 실행 · 입금 확인 버튼 · 실행 뒤 `wallets` 쿼리 무효화).
- 2026-12-12 admin-frontend-v2 — ② 프론트 머지(PR #92). 상세에 실행(`CHARGE_EXECUTE` · 요청 상태에서만)과 입금 확인(`PAYMENT_CONFIRM` · 실행 축과 따로 — 입금 대기이고 취소 · 반려되지 않았을 때) 버튼을 더했다. 둘 다 메모만 받고 금액은 묻지 않는다. 실행이 성공하면 월렛 쿼리를 버려 잔액을 다시 받는다(화면에서 더하지 않는다 — 회수도 같은 옵션을 쓴다). 목의 실행은 월렛 목의 잔액을 바꾼다. 계획과 달라진 것: 비활성 에이전트의 실행은 요청과 다른 문구를 쓴다(사전 키 `agentSuspendedExecute`). 목 모드와 백엔드 모드(로컬 DB + 관리자 API) 양쪽에서 브라우저로 확인했다 — 실행 뒤 DB의 잔액 · 자산 로그 한 줄 · 감사 로그(사유 = 메모), 입금이 먼저 확인된 요청에는 입금 확인 버튼이 없음, 요청 뒤 비활성이 된 에이전트의 실행 거절 문구, 월렛 상세 → 실행 → 뒤로 가기에서 새로 고침 없이 잔액이 바뀜, 조회 전용 계정에는 버튼이 없음. `ops1`(OPERATOR)은 월렛 화면 권한이 없어 실행 뒤 잔액을 화면에서 볼 수 없다. 확인하지 못한 것: 한국어 밖의 네 언어 화면. 다음: ③ 시그니처(`recallCharge` · `listReceivables`) — 그 전에 미수금 임계를 정해야 한다("확인이 필요한 것").
- 2026-12-12 xgs-api-v2 — ③ 시그니처 머지(PR #20). 미수금 임계는 미뤘다(위 "확인이 필요한 것"). 회수 `POST /admin/charges/{chargeId}/recalls`(`CHARGE_RECALL`)의 응답은 200 · 402(10014 — 선불 통화인데 잔액이 모자람) · 404 · 409 · 422(`CHARGE_NOT_CHARGED` · `CHARGE_RECALL_EXCEEDS`)다. `CHARGE_NOT_CHARGED`는 실행 전 · 취소 · 반려 · 전액 회수된 충전을 모두 가리킨다. 미수금 `GET /admin/receivables`(`CHARGE_READ`)의 조건은 `agentId?` · `masterId?` · `currency?`이고 에이전트 ID · 통화 코드 오름차순이다. 각 충전의 미수금은 소수 8자리에서 반올림한 뒤 더한다고 계약에 적었다. 다음: ③ 서버 — V0017(`charge_recall.idempotency_key` UNIQUE) · 원장의 빼는 줄(선불의 잔액 판정 — 선불/후불은 마스터 · 통화의 여신 정책 `wallet_credit`에서 읽는다) · 회수의 감사 로그를 같은 트랜잭션에 · 미수금 집계 쿼리.
- 2026-12-12 xgs-api-v2 — ③ 서버 머지(PR #21 · V0017). 계약은 그대로다. 회수 한 번은 한 트랜잭션이다: 충전 행 잠금 → 같은 키의 회수 확인(`charge_recall.idempotency_key` UNIQUE · `admin:{adminId}:{키}`) → `CHARGED` · 남은 포인트 판정 → 원장의 음수 줄(`CHARGE_RECALL` · 근거 `charge_recall:{recallId}` — 회수 ID를 순번에서 먼저 받는다) → 이력 한 줄 → `recalled_amount` · 합이 차면 `RECALLED` → 감사 로그. 미수금은 에이전트 · 마스터 · 통화로 모으고 충전마다 `payment × (point − recalled) / point`를 소수 8자리에서 반올림한 뒤 더한다(부분 인덱스 `charge_request_receivable_ix` · 새 인덱스 없음). 로컬 실제 DB에서: 부분 회수 · 전액 회수 · 초과 422 · 선불 402 · 후불 음수 · 여섯 동시 회수(다섯만) · 같은 키 넷 동시(한 줄) · Redis를 비운 뒤 같은 키(다시 빼지 않음) · 감사 로그 실패 시 되돌림 · 미수금 값이 직접 계산과 일치. **실제 DB에서 잡은 것**: 미수금 쿼리에 조건을 주면 500 — 텍스트 블록을 이을 때 공백이 빠졌다(단위 테스트는 SQL을 보지 않는다). 프론트가 알아야 할 것: 회수는 잔액을 움직이므로 월렛 캐시를 무효화한다(`movesBalance`) · 402 + 10014는 선불 잔액 부족 · `CHARGE_NOT_CHARGED`는 실행 전 · 취소 · 반려 · 전액 회수를 모두 가리킨다 · 회수 버튼은 `CHARGE_RECALL` 권한 + `CHARGED`에서만 · 미수금의 한 줄에서 충전 목록으로 가는 조건은 `agentId` · `masterId` · `currency` · `chargeStatus=CHARGED` · `paymentStatus=PENDING`. 다음: ③ 프론트.
- 2026-12-12 admin-frontend-v2 — ③ 프론트 머지(PR #93). 상세에 회수(`CHARGE_RECALL` · 충전됨 상태에서만 · 결제 축과 따로)와 미수금 화면(`/agent/charge/receivables` — 충전 목록의 버튼으로 간다 · 메뉴 항목과 `backend-screens` 줄은 늘지 않았다)을 붙였다. 회수는 월렛 캐시를 버리고(`movesBalance`), 미수금 쿼리 키는 `charges` 아래라 충전 쓰기 뒤에 함께 버려진다. 로컬에서 CI 순서 통과(263 파일 · 1840 테스트 · 빌드). 브라우저에서 목 모드와 백엔드 모드(xgs-api-v2@32976c9 · V0017) 모두: 실행 → 일부 회수 → 초과 거절 → 나머지 회수 → `RECALLED`, 잔액 1250000.5 → 1350000.5 → 1330000 → 1250000.5, 미수금 10000 → 7999.95 → 없음, 선불 USD 일부 회수의 미수금 22.22222222, 조회 전용 계정은 버튼 없음 · API 403. 402 안내 문구는 목 모드에서만 브라우저로 봤다(실제 백엔드의 402는 ③ 서버에서 curl 로 확인). 전액 회수된 충전이 입금 대기면 입금 확인 버튼이 남는다 — 백엔드가 그 상태를 받는다. 남은 것: 미수금 임계(미룸 · G5) · `MigrationIT`의 V0017 단언은 아직 돌려 보지 못했다 · 요청 폼의 선택 UI.
- 2026-12-12 워크스페이스 — 미수금 임계와 선불 기본을 정했다(결정 10 · 11). 임계는 에이전트별 · 기준통화(시스템에 하나)로 환산한 총액 · 환율은 운영자 입력 · 환율이 없는 통화는 총액에서 뺀다. 스키마와 설계 문서에 기준통화 · 환율이 없어 ④ 단계에서 함께 짓는다. 다음: ④ 시그니처.
- 2026-12-12 xgs-api-v2 — ④ 시그니처(PR #22) · ④ 서버(PR #23 · V0018) 머지. 환율은 "그 통화 1 = 기준통화 얼마"이고 넣을 때마다 이력 한 줄을 더한다(가장 나중 줄이 지금 환율). 환산은 통화마다 (미수금 합 × 환율)을 소수 8자리에서 반올림한 뒤 더한다. 판정은 실행에서만: 입금이 확인되지 않은 충전이고 임계가 있으면, 미수금 환산 총액 + 이번 충전의 입금액이 임계보다 **클 때** 422 + `CHARGE_RECEIVABLE_LIMIT`(같으면 통과 · 입금 확인된 충전은 보지 않는다). 환율이 없는 통화의 충전은 총액을 늘리지 않아 통과하지만, 나머지 통화의 총액이 이미 임계를 넘어 있으면 막힌다. 로컬 실제 DB에서: 환율 입력의 거절 넷(403 · 422 · 404 · 400)과 이력 · 임계 8 USD에서 통과/거절/딱 맞는 값 · 환율 없는 통화 제외와 `excludedCurrencies` · 환율을 넣은 뒤 새 실행만 막힘 · 입금 확인 뒤 총액 복귀 · 임계 0과 해제 · 여섯 동시 실행에 하나만 통과 · 감사 로그의 앞 · 뒤 · 서버 ERROR 0. **`MigrationIT`의 V0017 · V0018 단언은 아직 돌려 보지 못했다**(Testcontainers). 프론트가 알아야 할 것: 환율은 글자열 그대로 보낸다(소수 12자리) · 기준통화 줄은 `base: true`이고 넣을 수 없다 · 임계는 `limit: null`로 푼다 · 사유 필수 · 총액과 빠진 통화는 서버 값만 · 실행의 새 규칙 문구 `CHARGE_RECEIVABLE_LIMIT` · 권한은 환율 조회 `CONFIG_READ` / 입력 `CONFIG_WRITE`, 임계 조회 `CHARGE_READ` / 저장 `CREDIT_WRITE`. 다음: ④ 프론트.
- 2026-12-12 admin-frontend-v2 — ④ 프론트 머지(PR #94 · 스냅샷 xgs-api-v2@75c6beb). **환율 화면**은 `/config/exchange-rate`(메뉴 "환율" · `CONFIG_READ` · 입력 버튼은 `CONFIG_WRITE`)이고 지원 통화가 전부 한 줄씩 나온다 — 기준통화는 표시만 있고 입력 버튼이 없다. 환율은 소수 12자리까지의 글자열 그대로 적고 보낸다. **미수금 임계**는 미수금 화면에서 에이전트 ID로 조회하면 표 위에 카드로 나온다(미수금 줄이 없어도 나온다 — 미리 정할 수 있어야 해서). 임계 · 서버가 환산한 총액 · 환율이 없어 빠진 통화를 그대로 적고, 화면에서 환산 · 합산 · 비교하지 않는다. 저장은 `CREDIT_WRITE` · 사유 필수이고 비운 임계는 `null`로 보내 푼다(0은 "제한 없음"과 다르게 0으로 적는다). 실행이 임계에 막히면 실행 대화상자가 제 문구를 적고 닫히지 않는다. 목도 같은 규칙이다(`/api/exchange-rates` · `/api/agents/[id]/receivable-limit` · 목 실행의 임계 판정 — 처음에는 KRW · USDT 환율만 있고 임계는 없다). 로컬 검사 전체 통과(265 파일 / 1889 테스트 · 빌드). 브라우저 확인 — 목 모드와 백엔드 모드(xgs-api-v2@fe9d7d7 · 로컬 DB) 모두: 환율 입력 → 임계 7.19 USD 저장 → 충전 1(10000 KRW = 7.2 USD) 실행이 막히고 상태가 그대로 → 임계 7.2로 올리면 실행되고 총액 7.2 USD. 조회 전용 계정은 저장 버튼이 없고 두 쓰기가 403. 콘솔 오류 · 서버 ERROR 로그 0. **브라우저로 보지 않은 것**: 실제 백엔드에서 "빠진 통화" 안내(컴포넌트 · 목 테스트와 PR #23의 curl 확인으로 덮었다). **리뷰에서 볼 것**: ① 임계 카드는 미수금 화면에만 있다(에이전트 상세에는 없다). ② 환율 메뉴는 "게임사 설정" 그룹에 들어갔다 — 설정 그룹이 그것뿐이라서다. 확인 뒤 로컬 DB는 시드 상태로 되돌렸다.
- 2026-12-12 워크스페이스 — **G5 통합 검증(로컬 · xgs-api-v2@fe9d7d7 · admin-frontend-v2@4d62689 · 실제 PG16 + Redis).** 세 가지를 봤다.
  - **① 화면만으로 한 바퀴.** 백엔드 모드의 화면에서 요청(에이전트 3 · 그룹 2 · KRW 40000.5 → 입금액 4000.05) → 실행 → 입금 확인 → 부분 회수 10000.25 → 나머지 30000.25 회수. 화면의 상태는 요청·입금 대기 → 충전됨·입금 대기 → 충전됨·입금 확인 → 회수됨·입금 확인으로 갔고 버튼은 상태마다 맞게 사라졌다. DB: 원장 세 줄(+40000.5 · −10000.25 · −30000.25 · 순번 1·2·3)이 이어지고 잔액이 1250000.5 → 1290001 → 1280000.75 → 1250000.5로 돌아왔다. 검증 전체가 끝난 상태(충전 8건 · 원장 13줄 · 회수 8줄)에서 불변식 12개의 어긋남이 모두 0이다 — 입금액 = 포인트 × 요율 · 회수 합계 = 회수 이력 합 · 전액 회수 ⇔ RECALLED · 실행된 충전마다 CHARGE 줄 하나 · 실행 안 된 충전에는 줄 없음 · 회수마다 줄 하나(금액 = −회수액) · 뒤 잔액 = 앞 잔액 + 금액 · 체인과 순번 · 잔액 = 마지막 줄의 뒤 잔액 · 순번 수 · 상태별 일시와 처리자 · 원장 줄마다 그 번호를 적은 감사 로그 한 줄.
  - **② 같은 요청 두 번.** 요청 · 실행 · 입금 확인 · 회수 각각에 같은 키 동시 2번 → 하나만 되고 다른 하나는 409(처리 중). 같은 키 재시도 → Redis 재생(처음 응답 그대로 · 새 줄 없음). **Redis `idem:*`를 비운 뒤 같은 키 재시도** → 요청은 같은 충전(201 · 새 행 없음), 실행은 422 `CHARGE_NOT_REQUESTED`, 입금 확인은 422 `CHARGE_ALREADY_PAID`, 회수는 200에 새 회수 없음. 다른 키로 실행 동시 6번 → 원장 한 줄. 다른 키로 회수 200 × 동시 6번(남은 900) → 4번만 되고 합 900. 화면의 더블 클릭(80ms 간격) → 두 번째 클릭 때 버튼이 이미 잠겨 요청이 한 번만 나갔다.
  - **③ G5의 나머지.** 입금이 먼저 확인된 요청(충전 2)의 실행 → 충전됨·입금 확인(두 축이 따로 · 일시 둘 다 남음). 임계 0.06 USD에서 입금액 70 KRW(0.0504 USD)짜리 두 번째 충전의 실행이 422 `CHARGE_RECEIVABLE_LIMIT`로 막히고 상태가 그대로 → 앞 충전의 입금을 확인하면(총액 0) 실행된다. 미수금 목록은 그 한 건(70 KRW)만 보인다. 서버 ERROR 로그 0.
  - **알게 된 것.** (가) 같은 순간에 제출이 세 번 들어가면(스크립트로 같은 틱에 세 번 — 사람의 더블 클릭으로는 나오지 않았다) 요청이 세 번 나간다. 같은 멱등 키라 서버는 한 번만 실행하지만, 마지막 요청이 409로 끝나면 화면은 "이미 처리됐거나 처리 중" 안내를 띄우고 대화상자를 닫지 않는다(뒤의 상세는 충전됨으로 바뀌어 있다). 돈은 안전하고 화면만 어색하다 — 고치려면 쓰기 훅이 처리 중인 동안의 호출을 버리면 된다(후속). (나) Redis를 비운 뒤 다시 온 회수는 새 회수 없이 200으로 답하고, 그 요청의 감사 로그 줄(원장 번호 없음)이 하나 더 남는다 — 의도대로다. Redis 재생과 409는 감사 로그를 남기지 않는다. (다) 다른 본문을 같은 키로 보내면 409 + 10004다.
  - **하지 못한 것.** GitHub Actions(조직에서 사용 불가)와 `MigrationIT`(Testcontainers — V0017 · V0018 검증)는 돌지 않았다. 실제 마우스 더블 클릭은 자동화 도구의 클릭이 대화상자를 열지 못해 스크립트의 80ms 간격 두 번 클릭으로 대신했다. 확인 뒤 로컬 DB는 시드 상태로 되돌렸다(감사 로그는 append-only라 남는다).
  - 문서: ERD(§01 테이블 수 62 · §02 `agent.receivable_limit` · `wallet_currency.last_asset_seq` · §04 `currency.is_base` · §07 `exchange_rate` · `charge_recall.idempotency_key` · 임계와 선불 기본의 확정 내용 · §12 카탈로그) · 마스터플랜(G5 확인 기록) · `api-contract.md`(열린 화면) · 로드맵(A5b · R4 · 숫자)을 맞췄다. 검증에 쓴 스크립트는 세션 임시 폴더의 것이라 레포에 없다 — 다시 돌리려면 이 기록의 절차대로 한다.
