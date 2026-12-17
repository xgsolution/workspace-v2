# 0085 — 실적 정산서 API (초안 · 확정 · 지급 표시)

상태: agreed(2026-12-17 · 사용자 결정 2026-12-17) · 담당: 서버 @minjongi · 앞선 계획서: 0038(15분 버킷 집계) · 0039(리포트 조회) · 참조: 마스터플랜 D17 · D18 · ERD §07

## 목적 (두 문장)
운영자가 에이전트 · 통화 · 기간을 골라 그 기간의 실적(베팅 · 지급 · 취소 · GGR)을 정산서로 만들고, 확정하면 그 숫자 · 기간의 UTC 경계 · 적용한 타임존이 바뀌지 않는 기록으로 남는다(D18). 커미션 · 순액과 잔액을 움직이는 지급은 이 단계에 없다.

## 사용자 결정 (2026-12-17)
- **범위: 실적 정산서만.** 커미션(요율 설정 `agent_commission`) · 순액은 비워 두고 요율 설정과 함께 다음 단계에 붙인다.
- **기간: 운영자가 날짜로 고른다**(시작일 ~ 종료일 · 양끝 포함 · 에이전트 타임존으로 해석). 같은 에이전트 · 통화에서 기간이 겹치는 정산서는 만들 수 없다.
- **만드는 주체: 운영자가 수동으로.** 워커가 만드는 정산서는 없다.
- **지급(PAID)은 표시만이다.** 월렛 잔액 · 원장은 움직이지 않는다(돈은 시스템 밖 — 충전의 입금 확인과 같은 틀).

## 결정 (구현)
1. **한 정산서 = (에이전트 · 통화 · 기간).** 숫자는 그 에이전트 자신의 실적이다(하부를 더하지 않는다 — 리포트와 같다). 버킷(`agg_bucket`)에서 읽고 유효 베팅 · GGR의 식은 리포트(0039)와 같다.
2. **상태 `DRAFT → CONFIRMED → PAID`.** 초안은 다시 계산하거나 버릴 수 있고, 확정된 뒤에는 숫자 · 기간 · 타임존을 고칠 길이 없다. 확정 · 지급을 되돌리는 길은 없다.
3. **기간의 해석**: `from` · `to`(날짜)를 **만드는 순간의 에이전트 타임존**으로 UTC 구간으로 바꿔 함께 적는다(`timezone` · `periodStart` · `periodEnd`). 다시 계산하면 그때의 타임존으로 다시 해석한다(초안은 타임존 변경을 따라간다). 확정하면 굳는다. 366일까지 · 뒤집힌 기간은 400 + 10012.
4. **집계가 끝난 기간만**: 기간의 끝이 집계의 진행 표시(`aggregatedUntil`)보다 뒤면 422 `SETTLEMENT_PERIOD_NOT_AGGREGATED`(오늘이 든 기간 · 워커가 밀린 때).
5. **겹침**: 같은 에이전트 · 통화에서 UTC 구간이 겹치는 정산서(어느 상태든)가 있으면 422 `SETTLEMENT_PERIOD_OVERLAP`. 판정은 에이전트 행을 잠그고 본다(동시에 둘이 만들지 못한다).
6. **줄**: 정산서에 게임사마다 한 줄(`settlement_statement_line` — 새 테이블 · 같은 금액 묶음)을 함께 적는다. 정산서의 합은 줄의 합이다. ERD의 `snapshot jsonb` 대신 줄 테이블이다(금액을 열로 둔다 · JSON을 다시 읽지 않는다) — `snapshot` · `commission_amount` · `net_amount` 열은 비워 둔다.
7. **확정은 지금 숫자와 같을 때만**: 확정하는 트랜잭션에서 다시 계산해 초안의 숫자 · 구간 · 타임존과 다르면 422 `SETTLEMENT_DRAFT_STALE`(재집계 · 타임존 변경이 있었다 — 다시 계산해 보고 확정한다). 본 숫자가 굳는다는 것을 지킨다.
8. **거래가 없는 기간**도 정산서가 된다(전부 0 · 줄 없음).
9. **권한**: 조회 `SETTLEMENT_READ`(`SUPER` · `OPERATOR` · `VIEWER`) · 쓰기 `SETTLEMENT_WRITE`(`SUPER` · `OPERATOR`) — 사용자가 정하지 않은 구현의 선택이다(충전 실행과 같은 역할).
10. 쓰기는 모두 사유 필수 · `X-Idempotency-Key` · 감사 대상 `settlement_statement`. 버리기는 행을 지운다(흔적은 감사 로그의 앞 상태).

## API (관리자)
| 오퍼레이션 | 경로 | 권한 | 비고 |
|---|---|---|---|
| `listSettlements` | `GET /admin/settlements` | `SETTLEMENT_READ` | page 방식 · 정산서 ID 역순 · 조건 `agentId` · `currency` · `status` |
| `getSettlement` | `GET /admin/settlements/{statementId}` | `SETTLEMENT_READ` | 정산서 + 게임사별 줄(게임사 코드 순서) |
| `createSettlement` | `POST /admin/settlements` | `SETTLEMENT_WRITE` | 201 · 본문 `agentId` · `currency` · `from` · `to` · `reason` → 초안 |
| `recalculateSettlement` | `POST …/{statementId}/recalculate` | `SETTLEMENT_WRITE` | 초안만 · 지금의 타임존 · 버킷으로 다시 |
| `confirmSettlement` | `POST …/{statementId}/confirm` | `SETTLEMENT_WRITE` | 초안 → 확정 |
| `paySettlement` | `POST …/{statementId}/pay` | `SETTLEMENT_WRITE` | 확정 → 지급 표시 |
| `discardSettlement` | `POST …/{statementId}/discard` | `SETTLEMENT_WRITE` | 초안만 · 지운다 · 204 |

- 한 줄: `statementId` · `agentId` · `agentName` · `currency` · `from` · `to` · `timezone` · `periodStart` · `periodEnd` · `status` · 금액 묶음(`betAmount` · `cancelAmount` · `validBetAmount` · `winAmount` · `paidAmount` · `excessAmount` · `bonusAmount` · `resettleRefundAmount` · `resettleRecoveryAmount` · `ggr` — 십진 문자열) · `betCount` · `roundCount` · `aggregatedUntil`(계산할 때의 진행 표시) · `calculatedAt` · `createdBy` · `createdAt` · `confirmedBy` · `confirmedAt` · `paidBy` · `paidAt`(관리자는 지금의 로그인 ID와 함께).
- 422 `rule`: `SETTLEMENT_AGENT_NOT_FOUND` · `SETTLEMENT_CURRENCY_UNKNOWN` · `SETTLEMENT_PERIOD_NOT_AGGREGATED` · `SETTLEMENT_PERIOD_OVERLAP` · `SETTLEMENT_NOT_DRAFT` · `SETTLEMENT_NOT_CONFIRMED` · `SETTLEMENT_DRAFT_STALE`. 없는 정산서는 404 + 10005.

## 계약 변경 · 서버 — xgs-api-v2
- [ ] V0050: `settlement_statement`에 열(기간의 날짜 · 금액 묶음의 나머지 · 건수 · 진행 표시 · 만든 · 지급한 관리자와 시각) · `settlement_statement_line` · 권한 둘
- [ ] `domain/settlement`: 저장소 · 서비스(만들기 · 다시 계산 · 확정 · 지급 · 버리기 · 조회) · `app-admin-api`: `SettlementController` · DTO · `openapi`
- [ ] 테스트: 단위 · API · IT(실제 DB — 버킷에서 숫자 · 겹침 · 동시 만들기 · 확정 뒤 불변 · 재집계 뒤 `SETTLEMENT_DRAFT_STALE`)
- [ ] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에 붙여 확인(리포트의 합계와 같은 숫자)

## 통합 검증 (상위 폴더)
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
