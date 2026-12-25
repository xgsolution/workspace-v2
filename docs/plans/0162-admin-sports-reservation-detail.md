# 0162 — 스포츠 예약 한 건의 관리자 조회

상태: done · 담당: 계약 · 서버 · 프론트 Claude · 이슈: — · 마스터플랜: §관리자 사이트 · ERD: §07(스포츠)

## 목적 (두 문장)

스포츠북이 보내 준 베팅의 내용(계획서 0158이 저장하고 0161이 에이전트에게 준 것)을 운영자도 관리자 사이트에서 예약 한 건 단위로 본다.
고아 예약을 처리하기 전에(계획서 0160) 그 예약에 어떤 베팅이 확정됐는지를 화면에서 확인할 길이 없었다.

## 결정

사용자의 요청은 "매뉴얼 없이 가능한 코드 작업"이다(2026-12-23). 무엇을 할지와 아래의 모양은 **사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23).

1. **읽기 하나만** — `GET /admin/sports-reservations/{reservationId}`. 쓰기 · 새 표 · 새 인덱스 · 마이그레이션 · 새 권한이 없다.
2. **권한은 목록과 같은 `TXN_READ`** — 화면도 같은 줄(`config/backend-screens.ts`의 `/transaction/sports-reservation`)의 하위 경로다.
3. **운영자만** — `@AgentScoped`를 붙이지 않았다(스포츠 예약의 목록 · 처리가 에이전트 세션에 열려 있지 않다 · 에이전트는 에이전트 API의 거래 상세(0161)로 읽는다).
4. **읽는 것은 0161과 같다** — 같은 SQL(`AgentSportsDetailRepository`의 베팅 · 줄 · 정산의 변경)과 같은 상한(베팅 200개 · 변경 500줄 · 넘치면 `betsTruncated` · `settlementsTruncated`). 예약 한 줄은 목록의 한 줄(`SportsReservation`) 그대로다.
5. **금액은 실제 금액의 십진 문자열**(관리자 API의 규칙 — 에이전트 API의 JSON number · 에이전트 표현과 다르다). 배당 · 기준점도 글자열이고 상태의 글자는 게임사가 준 그대로다.
6. **0161과 달리 성립하지 않은 예약(`VOID`)도 준다** — 운영자는 표에 있는 예약이면 본다(베팅 · 변경은 빈 목록). 없는 예약 ID만 404 + 10005.
7. **정산의 방향은 `direction`(`CREDIT`|`DEBIT`)** — 에이전트 API의 `type`(`credit`|`debit`)과 같은 값의 관리자 쪽 이름이다.
8. **화면은 새 주소 하나, 메뉴 없음** — 목록의 예약 번호가 링크다. 처리(취소 · 마감)는 목록의 버튼 그대로 두었다(한 건 화면에는 동작이 없다).
9. **알림의 링크는 그대로** 열린 예약의 목록으로 간다(처리 버튼이 목록에 있다).

## 계약 변경 — xgs-api-v2

- [x] `getSportsReservation` `GET /admin/sports-reservations/{reservationId}`(권한 `TXN_READ` · 404 + 10005)
- [x] 응답 `SportsReservationDetail`: `reservation`(`SportsReservation`) · `bets[]` · `betsTruncated` · `settlements[]` · `settlementsTruncated`
  - `bets[]`(`SportsReservationBet`): `betId` · `purchaseId?` · `betTypeId?` · `betTypeName?` · `stake` · `odds?` · `expectedReturn?` · `status` · `freeBet` · `live` · `comboLines?` · `combinations?` · `actionType?` · `placedAt?` · `settledAt?` · `selections[]`
  - `selections[]`: `lineId?` · `sportName?` · `leagueName?` · `eventName?` · `homeTeam?` · `awayTeam?` · `eventAt?` · `marketName?` · `lineTypeName?` · `lineValue?` · `odds?` · `pick?` · `live` · `liveScore?` · `score?` · `status`
  - `settlements[]`(`SportsReservationSettlement`): `changeId` · `betId?` · `lineId?` · `direction` · `oldStatus?` · `newStatus?` · `amount?` · `correction` · `actionType?` · `changedAt?`
- [x] 스냅샷 `openapi/admin-api.json`(더하기만)

## 서버 — xgs-api-v2 (PR #169)

- [x] `domain/sports`의 `SportsReservationDetailService`(한 스냅샷 · 읽기 전용) · `SportsReservationDetail`
- [x] `SportsReservationController.getSportsReservation` · `SportsReservationDetailDto`
- [x] 테스트: `SportsReservationApiTest`(권한 · 404 · 형태) · `SportsReserveIT`(실제 금액으로 한 건 읽기) · 계약 테스트
- [x] `docs/providers/bti.md`

## 프론트 — admin-frontend-v2 (PR #185)

- [x] `pnpm api:sync`(생성 타입)
- [x] `features/sports-reservations` — `schema.ts`(`parseReservationId`) · `api.ts`(`get`) · `queries.ts`(`useSportsReservationDetail` · `isSportsReservationNotFound`) · `mock-db.ts`(`get`)
- [x] 화면 `/transaction/sports-reservation/[reservationId]` · `sports-reservation-detail-view.tsx` — 예약 → 확정된 베팅(줄 포함) → 정산의 변경 · 값은 서버 값 그대로(더하지 않는다) · 잘림 안내 · 404 는 따로 안내
- [x] 목록의 예약 번호 → 한 건 링크
- [x] 목 라우트 `app/api/sports-reservations/[reservationId]` · 가드 테스트
- [x] 다섯 사전(`sportsReservation.detail`) · 테스트 · README · CLAUDE.md

## 완료 조건

- [x] 백엔드: `updateOpenApi` · `build` · `SportsReserveIT`(14) · `SportsReservationApiTest`(5) · 계약 테스트 통과
- [x] 프론트: `format:check` · `typecheck` · `lint` · `vitest`(430 파일 · 3222 테스트) · `build` 통과

## 하지 않은 것 · 확인하지 못한 것

- **2026-12-26 브라우저로 확인했다**(백엔드 모드): 예약 한 건 — 베팅 셋(조합 베팅의 줄 둘 포함) · 정산의 변경 다섯(정정 둘)이 보낸 값과 같다. 전체 통합 테스트는 2026-12-25에 통과.
- 에이전트 세션의 화면 · 베팅 한 건의 화면 · 내려받기 · 한 건 화면의 처리 버튼은 없다.
- 실제 BTi 호출은 여전히 확인하지 못했다(`docs/providers/bti.md`).
