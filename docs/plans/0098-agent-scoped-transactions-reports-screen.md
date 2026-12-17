# 0098 — 에이전트 쪽 관리자 로그인 ③ 거래 · 리포트 화면을 에이전트 세션에 열기

상태: agreed(2026-12-17) · 담당: 프론트 @minjongi · 앞선 계획서: 0097(API) · 0096(에이전트 세션의 권한 코드 거르기)

## 목적 (두 문장)
에이전트 쪽 관리자가 자기 에이전트와 하부의 거래 기록과 리포트 화면을 연다. 운영자의 화면은 바뀌지 않는다.

## 결정
1. `agentBackendScreens`에 올리는 화면: `/transaction/history`(게임 거래) · `/transaction/round`(라운드 — 진행 중 · 상세 포함) · `/transaction/point`(포인트 이동 내역) · `/transaction/callback`(콜백 내역) · `/transaction/session`(게임 세션) · `/transaction/error`(거래 오류) · `/transaction/ledger`(원장) · `/report/agent` · `/report/provider` · `/report/user` · `/report/game` · `/report/daily`. `agentBackendPermissions`에 `TXN_READ` · `REPORT_READ`가 는다(스냅샷과 테스트로 견준다).
2. **같은 권한 코드의 열리지 않은 화면으로 가는 길은 화면이 열려 있는지를 본다** — `TXN_READ`를 쓰는 게임사 콜백 화면(`/transaction/provider-callback`)은 에이전트 세션에 열리지 않으므로 게임 거래 상세의 "게임사 콜백" 버튼을 에이전트 세션에 그리지 않는다. 판단은 한 곳(화면이 이 세션에 열려 있는가)에 둔다.
3. 쓰기 버튼(콜백 재전송 · 거래 오류의 정리 · 환불)은 이미 권한 코드로 그리므로 에이전트 세션에 없다(코드를 고치지 않는다 — 테스트로 확인).
4. 화면은 좁히지 않는다 — 서버가 준 줄 · 합계를 그대로 적는다. 리포트의 타임존 라벨은 서버가 쓴 값이다(에이전트 세션은 조건이 없으면 자기 에이전트의 타임존).
5. 목 · 새 주소 · 사전 변경 없음(문구가 필요해지면 다섯 사전에).

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `config/backend-screens.ts`(화면 · 권한 코드) · 화면이 열려 있는지의 판단 · 게임 거래 상세의 버튼
- [ ] 테스트(화면 목록 · 프록시 · 메뉴 · 버튼) · README · `CLAUDE.md`
- [ ] 완료 조건: CI 순서 전부 · 실제 백엔드 + 브라우저(에이전트 계정: 열린 화면들이 자기 + 하부의 줄만 · 닫힌 화면은 403 안내 · 쓰기 버튼 없음)

## 하지 않는 것
게임사 콜백 화면 · 충전 · 월렛(④) · 계정 관리(⑤) · 에이전트 세션의 쓰기.

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
