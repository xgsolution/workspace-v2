# 0160 — 고아 예약: 알림 · 조회 · 관리자의 처리

상태: done (2026-12-23 — 남긴 것은 아래) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0155(BTi ② 예약 흐름) · 0123(운영 알림) · 0031(거래 오류)

## 무엇을 · 왜
스포츠북(BTi)의 예약은 차감으로 시작해 마감(CommitReserve)이나 취소(CancelReserve)로 끝난다. 둘 다 오지 않으면 예약은 열린 채 남고 예약액이 회원에게 돌아가지 않는다(고아 예약). 0155는 이것을 돌려주는 잡을 두지 않았다.

**사용자 결정 2026-12-23**: 고아 예약을 확인하는 잡이 필요하다. 게임사에 확인해서 정확한 상태를 파악하고 처리한다. 처리는 관리자 확인 후 처리한다.

## 내가 정한 것 (묻지 않았다 — 가장 좁게)
- **"게임사에 확인"은 운영자의 수동 단계다** — BTi 매뉴얼에 예약의 상태를 묻는 API가 없다. 시스템은 찾고 · 알리고 · 보여 주고, 운영자가 BTi에 직접 확인한 뒤 화면에서 처리한다. 자동으로 돌려주지 않는다.
- **"잡"은 운영 알림의 훑기다** — 새 잡을 만들지 않고 워커의 알림 훑기(1분마다)에 한 단계를 더했다. 마지막 사건이 기준보다 앞인 열린 예약을 알림 한 줄로 적는다(예약마다 한 번).
- **기준은 60분**(`XS_ALERT_SPORTS_ORPHAN_MINUTES`) · 심각도 `WARNING`.
- **처리는 둘뿐이다** — `CANCEL`(확정된 베팅이 없는 예약 — 예약액 전부를 돌려준다) · `COMMIT`(확정된 베팅이 있는 예약 — 쓰지 않은 예약액을 돌려준다). 콜백의 취소 · 마감과 **같은 판정**을 탄다(새 돈의 길을 만들지 않았다).
- **권한은 있는 것을 다시 썼다** — 조회 `TXN_READ` · 처리 `TXN_ERROR_RESOLVE`(거래 오류의 정리 · 환불과 같은 성격 · `SUPER` · `OPERATOR`).
- 에이전트 세션에는 열지 않았다.

## 계약 (xgs-api-v2 `openapi/admin-api.json`)
- `GET /admin/sports-reservations`(`listSportsReservations` · 커서 · 권한 `TXN_READ` · `limit` 1~100 · 기본 50) — 조건 `agentId` · `memberId` · `providerCode` · `providerReserveId` · `status`(`OPEN`|`DEBITED`|`COMMITTED`|`CANCELLED`|`VOID`) · `open`(열린 예약만) · `idleSince`(마지막 사건이 그 시각보다 앞인 열린 예약만). 한 줄은 스키마 `SportsReservation` — 금액은 십진 문자열 · **세션 토큰은 싣지 않는다.**
- `POST /admin/sports-reservations/{reservationId}/resolve`(`resolveSportsReservation` · 권한 `TXN_ERROR_RESOLVE` · 본문 `action` · `reason` 1~500자 · 응답은 닫힌 예약 · 감사 대상 `sports_reservation`) — 422 `SPORTS_RESERVATION_NOT_OPEN` · `SPORTS_RESERVATION_HAS_BETS` · `SPORTS_RESERVATION_NO_BETS` · `SPORTS_RESERVATION_RESOLVE_FAILED` · 없는 예약 404 + 10005.
- 알림 종류 `SPORTS_RESERVE_ORPHAN`(V0073 — `ops_alert`의 종류 제약) · `refType` `sports_reservation` · `amount` = 예약액 · `limitAmount` = 확정된 베팅의 합 · `subject` = 게임사 코드.

## 한 것
- **xgs-api-v2 PR #165**: V0073 · `domain/sports`의 조회(`SportsReservationQueryRepository` · `…QueryService`) · 처리(`SportsReservationResolveService` — `SportsReserveService.cancel` · `.commit`을 부른다) · `SportsReservationController` · 알림 훑기의 새 단계(`AlertRepository.raiseOrphanReservations`) · 스냅샷.
- **xgs-api-v2 PR #166**: 알림 응답의 `refType` 열거에 `sports_reservation`(빠져 있었다 — 스웨거 열거와 스냅샷만).
- **admin-frontend-v2 PR #183**: 새 화면 `/transaction/sports-reservation`(메뉴 "스포츠 예약" · `features/sports-reservations` · 목까지) — 커서 목록(열린 예약만 · 조용한 시간 · 상태 · 에이전트 · 회원 · 게임사 · 게임사 예약 ID)과 처리 대화상자(사유 + "예약 취소" / "예약 마감" — 화면은 확정 여부로 버튼을 가리지 않고 서버의 `rule`로 문구를 고른다). 알림 종류의 문구(다섯 사전)와 알림 → 열린 예약 목록의 링크.
- **워크스페이스**: 게임사별 문서 `docs/providers/bti.md`에 이 내용을 적었다.

## 확인
- 백엔드: `gradle build` 통과 · 통합 테스트 `SportsReserveIT` 12 · `GameTxnIT` 19 · `AlertIT` 7 통과(앱 계정 `xs_app`) — 고아 예약이 알림으로 적히고 · 목록에 나오고 · 관리자의 취소 / 마감으로 닫히는 것.
- 프론트: `format:check` · `typecheck` · `lint` · `test`(429 파일 · 3,215) · `build` 통과. **목 모드로 실제 화면을 띄워 확인했다** — 목록 여섯 줄 · 처리 대화상자 · 확정이 있는 예약의 취소가 거절 문구로 · 마감 뒤 "마감됨" · 돌려준 금액.
- **하지 못한 것**: 백엔드 모드의 실제 앱(두 앱 + DB)에서의 확인 · 전체 통합 테스트 묶음(이 PC의 메모리 부족으로 멈춘 뒤 다시 돌리지 않았다) · 실제 BTi 호출.

## 남긴 것
- 게임사에 상태를 묻는 자동 확인(BTi에 그 API가 없다 — 생기면 다시 본다).
- 고아 예약의 자동 환불 · 처리의 되돌리기 · 여러 예약을 한 번에 처리.
- 예약의 한 건 화면(알림의 링크는 열린 예약의 목록으로 간다) · 에이전트 세션의 화면.
- 알림의 기준(60분)을 관리자가 바꾸는 쓰기(워커의 환경 변수다).
