# 0067 — 게임사 콜백 원문 로그 화면

상태: agreed(2026-12-17 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0066(조회 API) · 0047(감사 로그 화면 — 같은 틀) · 로드맵 R7

## 목적 (두 문장)
게임사가 우리에게 보낸 콜백의 원문 로그를 읽는 API(0066)가 생겼지만 화면이 없다. "게임사는 보냈다는데 우리는 무엇을 받았고 무엇이라 답했는가"를 관리자 사이트에서 본다.

## 결정
1. **새 주소** `/transaction/provider-callback`(목록) · `/transaction/provider-callback/{logId}`(한 건) · 메뉴 "게임사 콜백"(거래 묶음 · "콜백 내역" 아래) · 권한 `TXN_READ`(`config/backend-screens.ts`).
2. **목록**은 커서 방식(이전 / 다음) · 기간 필수(UTC · 7일까지 · 비우면 어제 ~ 오늘 — 콜백 내역과 같다) · 조건은 API 그대로(게임사 코드 · 에이전트 ID · 거래 ID · 응답 코드 · 상관관계 ID). 열: 줄 ID · 받은 시각 · 게임사 · 에이전트 · 경로 · 응답 코드 · 처리 시간 · 거래 ID · 상관관계 ID.
3. **응답 코드는 서버 값 그대로** 적는다(200이 아니면 눈에 띄게). 코드의 뜻을 화면이 풀어 적지 않는다.
4. **한 건**은 줄 + 요청 본문 — **서버가 준 글자 그대로**(`JSON.parse`로 다시 읽지 않는다 · 감사 로그 화면과 같다). 우리가 답한 본문은 API에 없어 없다고 적는다.
5. 링크는 열 수 있는 화면에만: 에이전트(상세) · 거래 ID(게임 거래 상세 — 백엔드 모드에만 있다). 세션을 찾지 못한 호출의 에이전트는 "없음"으로 적는다.
6. **목까지 갖춘다**(`mock-db.ts` · `app/api/provider-callback-logs`) — 목 모드에서도 열린다. 다섯 사전.
7. 게임 거래 상세에서 이 화면으로 오는 버튼은 넣지 않는다(다음에).

## 계약 변경
없음(0066의 스냅샷을 `pnpm api:sync`로 받는다).

## 프론트 — admin-frontend-v2
- [ ] `features/provider-callback-logs`(schema · api · queries · list-params · search-fields · mock-db · 표 · 상세) · 목 라우트 둘 · 페이지 둘
- [ ] `config/nav.ts` · `config/backend-screens.ts` · 다섯 사전 · 테스트 · `README.md` · `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [ ] 실제 백엔드 + 브라우저: 목록 · 조건 · 한 건의 본문 · 링크 · 메뉴
- [ ] 목 모드 + 브라우저
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
