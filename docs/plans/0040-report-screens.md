# 0040 — 리포트 화면의 백엔드 모드(에이전트 · 게임사 · 회원 · 게임)

상태: agreed(2026-12-15 · 사용자에게 따로 묻지 않고 정한 것은 아래 세션 로그) · 담당: 프론트 · 앞선 계획서: 0039(리포트 조회 API) · 로드맵 R6

## 목적 (두 문장)
리포트 조회 API(0039)가 생겼지만 화면은 목으로만 돌고 백엔드 모드에서는 열리지 않는다. 리포트 네 화면(`/report/agent` · `/report/provider` · `/report/user` · `/report/game`)을 백엔드 모드에서 그 API로 연다.

## 범위
- **하는 것**: 새 기능 폴더 `features/report-list`(네 축이 함께 쓰는 조건 · 조회 · 표) · 네 페이지의 모드 가르기 · `config/backend-screens.ts`에 네 줄(`REPORT_READ`) · 다섯 사전 · 테스트 · README.
- **하지 않는 것**: 일별 리포트의 화면(API는 있다 — 다음) · 목 모드의 레거시 화면 고치기(코드와 목은 그대로 둔다) · 차트 · 행을 눌러 내려가는 화면 · 백엔드 변경.

## 계약 변경
없다. `pnpm api:sync`로 0039의 스냅샷을 받는다.

## 결정
1. **화면은 API가 주는 것만 보인다.** 레거시 화면의 포인트 이동 실적 열 · "무실적 포함" 조건 · 부분 일치 검색은 API에 없어 백엔드 모드에 없다(목 모드에는 그대로).
2. 열: 축의 키(에이전트 · 게임사 · 게임(+ 게임사 · 분류) · 회원(+ 에이전트)) + 금액 묶음 열둘(`ReportAmounts` 그대로 · 서버가 계산한 유효 베팅 · GGR 포함). **화면은 금액을 더하지 않는다** — 합계는 응답의 `summary`를 표 위에 적는다.
3. 조건: 기간(날짜 둘 · 필수 · 기본은 오늘까지 7일) · 타임존(빈 값이면 서버가 고른다) · 통화(필수 · 기본 KRW) · 에이전트 ID · 게임사 코드 · 게임 ID · 게임 카테고리 · (회원 화면만) 회원 ID. 전부 전체 일치.
4. **타임존 라벨**: 서버가 쓴 `timezone`과 UTC 구간(`rangeStart` ~ `rangeEnd`), 집계가 만들어진 데(`aggregatedUntil`)를 합계 제목 옆에 적는다.
5. 정렬은 서버 정렬 넷(`betAmount` · `paidAmount` · `ggr` · `betCount`)의 열 머리만 누를 수 있다. 쪽은 page 방식.
6. 서버가 400으로 돌려보낼 조건(31일 초과 · 시작이 끝보다 뒤 · 모양이 틀린 타임존)은 보내지 않고 이유를 안내한다.
7. 에이전트 · 회원의 ID는 그 상세 화면으로 잇는다(이미 백엔드 모드에 있는 화면).

## 서버 — xgs-api-v2
없다.

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `features/report-list`(`schema` · `list-params` · `api` · `queries` · `search-fields` · `components/report-list-table`) · 네 페이지 · `backend-screens` · 사전 다섯 · README
- [ ] 테스트: `list-params` · `api` · 표
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 실제 백엔드에 붙여 네 화면이 버킷의 값을 보이는지(브라우저)

## 통합 검증 (상위 폴더)
- [ ] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0039에 이어. 사용자에게 따로 묻지 않고 정한 것: 네 축이 표 하나를 함께 쓴다 · 기본 기간 7일 · 일별 화면은 다음 · 레거시에만 있는 열과 조건은 백엔드 모드에서 뺀다.
