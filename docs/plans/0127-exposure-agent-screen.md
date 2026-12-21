# 0127 — 에이전트별 노출 기록 화면

상태: done (2026-12-21) · 담당: 프론트 @minjongi · 로드맵 R6 · 앞선 계획서: 0126(백엔드 — 계약과 사용자 결정은 거기) · 0010(노출액 화면 — 같은 feature)

## 무엇을 · 왜
0126이 적는 에이전트별 기록을 운영자가 보는 화면이다. 노출액 화면에서 "어느 에이전트가"로 한 걸음 들어간다.

## 내가 정한 것 (묻지 않았다)
- **주소는 `/agent/wallet/exposure/agents`** — 노출액의 하위 경로라 권한(`WALLET_READ`)과 에이전트 세션의 닫힘(`agentClosedScreens`의 접두 일치)을 그대로 물려받는다. 메뉴 항목은 없고 노출액 화면의 "에이전트별 기록" 버튼으로 들어간다(메뉴 수 49 그대로).
- **추이는 대화상자다**(노출액의 "기록"과 같은 자리 · 30일 / 90일).
- 날짜 조건을 비우면 화면이 오늘을 넣지 않는다 — 서버가 가장 최근 기록을 읽고, 화면은 응답의 `date`를 "○○ (UTC)의 기록입니다"로 적는다.
- 급증 알림의 문구는 전날 값 → 그 날 값만 적는다(몇 배인지는 워커의 설정이라 화면이 적지 않는다).

## 프론트 — admin-frontend-v2 (PR #160)
- [x] `pnpm api:sync`(`xgs-api-v2@a429c3e`)
- [x] `features/exposures`: `agent-schema.ts` · `agent-params.ts` · `agent-search-fields.ts` · `api` · `queries` · `components/agent-exposure-table.tsx` · `agent-exposure-trail-dialog.tsx`
- [x] 페이지 `app/[lang]/(dashboard)/agent/wallet/exposure/agents/page.tsx` · 노출액 화면의 버튼
- [x] 목: `app/api/exposures/agents` · `…/agents/[agentId]/snapshots` · `exposuresDb.agentDaily` · `agentSnapshots`(시드 마스터 1의 세 조합 · 7일) · `guards.test.ts`
- [x] 알림: `alertKinds`에 `EXPOSURE_SURGE` · 문구(`{previous}` = `subject`를 금액으로) · 목 한 줄 · 다섯 사전
- [x] 테스트: `agent-params.test.ts` · `mock-db.test.ts` · `agent-exposure-table.test.tsx` · `agent-exposure-trail-dialog.test.tsx` · `alert-text.test.ts` · 알림 목 테스트
- [x] README · `CLAUDE.md`

## 화면이 지키는 것
- 누적 순액 · 에이전트 몫 · 증감 · 마스터 노출액은 서버 값 그대로다 — 더하지 않고 합계 줄이 없다. 표 위에 "한 마스터의 줄을 더해도 마스터 노출액과 꼭 같지 않다"를 적는다.
- 추이는 서버가 준 줄만 적는다(없는 날을 채우지 않고 날 사이의 차이를 계산하지 않는다).
- 링크는 열 수 있는 화면에만 건다(에이전트 상세 — `AGENT_READ`가 있을 때).

## 하지 않는 것
- 차트 · 내려받기 전용 파일 · 에이전트 세션 · 새 메뉴 · 알림에서 이 화면으로 가는 링크(급증 알림의 대상은 월렛 마스터다).

## 세션 로그
- 2026-12-21 `format:check` · `typecheck` · `lint` · `test`(416 파일 · 3,100건) · `build` 통과.
- 2026-12-21 백엔드 모드로 브라우저 확인(로컬 PG · 워커가 적은 22줄 · 관리자 API · 프론트 개발 서버): 하루 표 · 읽은 날 · 조건(`exposedOnly` · `date` · `agentId`) · 추이 대화상자 · 노출액 화면의 버튼 · 알림 목록의 급증 알림 문구. 추이 대화상자가 좁게 나와 스타터킷의 크기 속성(`size="3xl"`)으로 고쳤다. 에이전트 세션의 403 안내와 목 모드의 화면은 브라우저로 보지 않았다(테스트만).
