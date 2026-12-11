# 0002 — 충전 요청 → 실행 → 입금 확인 → 회수

상태: superseded(0007로 대체 · 2026-12-11) · 담당: 계약 TL / 서버 / 프론트 · 마스터플랜: §03 D21 · §07 묶음 3 (Stage 1 W8 · API W11 · 실연동 W13) · ERD: §07

> **2026-12-11**: 이 계획서는 `0007-charge.md`가 대체한다. 결정 셋(요율 · 입금액 스냅샷, 회수, 미수금)은 0007이 이어받았다. 아래 "계약 변경"은 만들어지지 않은 계약 레포의 것이고 "프론트"의 완료 표시는 이 워크스페이스에 없는 코드에 대한 것이다 — 실제로는 충전의 API도 화면도 없다. 바뀐 것: 요청은 1차에 운영자가 대신 한다(에이전트 쪽 로그인이 없다) · 목록은 page 방식 · 오류는 0006의 규약(422 + `rule`).
>
> **2026-12-08**: 옛 레포 이름으로 쓰였다(`xsolution-api` = `xgs-api-v2`, `admin-web` = `admin-frontend-v2`). 계약 레포는 만들어지지 않았다. 남은 미완료 항목은 `0005-two-repo-alignment.md`에서 이어간다 — 아래 "프론트" 절의 완료 표시는 이 워크스페이스에 없는 코드(`admin-web`)에 대한 것이다.

## 목적
에이전트 관리자가 자기 마스터의 월렛 그룹에 충전을 요청하고(포인트는 그 그룹의 통화 월렛에 들어간다 · 통화 행이 없으면 생성, 0003), 운영자가 실행·반려·입금 확인·회수하는 흐름을 두 상태 축(REQUESTED→CHARGED|CANCELLED|REJECTED|RECALLED × PENDING→PAID)으로 구현한다. 첫 실사용 화면 묶음이다.

## 결정
- 요율·입금액은 요청 시점 스냅샷(`charge_rate_snapshot`, `payment_amount = point × rate`). 결제 전 충전 실행 가능.
- CHARGED 이후 정정은 취소가 아니라 **회수**(이력 한 줄씩, 선불은 잔액 한도 내 → 부족하면 10014).
- 미수금 = CHARGED ∧ PENDING의 에이전트별 합계. 서버가 계산한다.

## 계약 변경 — xsolution-contract
- [ ] v0.1.0에 이미 있는 `/admin/charges*`·`/admin/receivables` 검토 — 리허설 1에서 나온 "스펙에 안 적힌 것"(정렬 기본값 · 빈 문자열 vs null · 커서 만료 · 409 조건)을 문장으로 추가
- [ ] `examples/admin/charges.list.json`에 REJECTED·CANCELLED 행 추가
- [x] CHANGELOG · VERSION 0.2.0 — 0003(월렛)과 함께 올렸다. 다음 변경은 0.3.0

## 서버 — xsolution-api
- [ ] `ChargeController` 오버라이드 6개(목록·상세·요청·실행·반려·취소) + `recall` + `payment` + `receivables`
- [ ] `ChargeService`: 상태 전이 표(두 축 독립) · 멱등 키(`charge_request.idempotency_key`) · `asset_log` CHARGE/CHARGE_RECALL(전·후 잔액, Redis `wal:{walletCurrencyId}` 갱신) · 감사 속성(`AuditInterceptor.ATTR_*`)
- [ ] 테스트: 전이 표 전수 · 선불 회수 부족 10014 · 후불 회수 음수 허용 · 멱등 재요청 = 첫 응답
- [ ] 완료 조건: G5 — 두 축이 독립 전이하고 각각 일시가 남을 것 · 요율·입금액 스냅샷 · 회수 이력 합 = recalled_amount

## 프론트 — admin-web
- [x] 충전 목록(두 축 필터 · 커서) · 상세(회수 이력 · 메모) · 요청 폼(에이전트 월렛 그룹 선택) · 실행/반려/취소/회수/입금 확인(파괴적 조작은 `ConfirmDestructive`) — 골격(0004 에서 스타터킷 기반으로 재구성)
- [x] 미수금 화면(서버 합계)
- [x] 목(lib/mock/admin-api.ts): 시나리오 `prepaid-insufficient`(회수 10014) · `agent-suspended`(실행 10015) 재현
- [ ] 완료 조건: `npm run ci` · 시나리오 6종 · 낙관적 업데이트 없음

## 통합 검증 (상위 폴더)
- [ ] 리허설 2(W13) — 요청→실행→입금 확인→회수를 실 API로 한 바퀴
- [ ] 마스터플랜 §14 C-항목 추가 여부

## 세션 로그
- (아직 없음)
