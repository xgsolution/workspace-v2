# 0004 — 관리자 프론트 재구성: admin-frontend-starter-kit 기반 (D09 변경)

상태: superseded (→ 0005) · 담당: 프론트 · 마스터플랜: §02 D09(v2.12) · §07 트랙 B · §13 · 계약: admin-api.yaml v0.2.0

> **2026-12-08 — superseded.** 이 계획서가 기술한 `admin-web`(203 파일 · BFF · 2단계 로그인 · 커서 페이징 · `XS_API_MODE`)은 실제 레포 `admin-frontend-v2`에 없다. 실제 레포는 스타터킷 위에 레거시 v1 형태의 화면을 목으로 쌓은 상태다. 아래 "결정"은 설계 의도로만 읽고, 채택 여부는 `0005-two-repo-alignment.md`의 Q1에서 정한다.

## 목적 (두 문장)
관리자 프론트를 조직 표준 스타터킷(`xgsolution/admin-frontend-starter-kit`: Next.js 16 · React 19 · Auth.js 5 · shadcn/ui · Tailwind v4 · TanStack Query/Table · Vitest)으로 다시 짓는다. 계약 우선 · 십진 문자열 금액 · UTC+타임존 라벨 · 낙관적 업데이트 금지 · 음수 월렛 잔액 = 상태색 규칙은 그대로 가져간다.

## 결정
- **BFF.** 브라우저는 같은 오리진 `/api/admin/*` 만 부른다. `app/api/admin/[...path]` 가 로그인만 검사하고 관리자 API `/admin/*` 로 그대로 넘긴다(권한 판정은 관리자 API, D10). 관리자 API 세션(XS_SESSION)·CSRF 토큰은 Auth.js JWT 의 **서버 전용 클레임**(`lib/session-tokens.ts`) — 브라우저 JS 에 노출되지 않는다.
- **2단계 로그인.** `POST /api/auth/challenge`(ID/PW → challengeId) → `signIn("credentials", { challengeId, code })`(TOTP → Me + XS_SESSION). 로그아웃 시 관리자 API 세션도 끝낸다(events.signOut).
- **권한 코드 = 계약 x-permission.** `lib/permissions.ts` 목록을 `lib/permissions.test.ts` 가 `admin-api.yaml` 과 대조한다. 킷의 역할→권한 표(`rolePermissions`)는 버렸다 — 원천은 `/admin/me`.
- **목은 Next 안에.** 킷 관례대로 서버 없이 도는 목을 `lib/mock/admin-api.ts`(계약 examples = `generated/fixtures.ts`)로 두고 `XS_API_MODE=mock` 으로 켠다. MSW 는 쓰지 않는다. 시나리오 6종은 쿠키 `xs_scenario`(헤더 선택기).
- **커서 페이징.** 킷의 서버 페이징(page/pageSize/total)은 계약과 다르다 → `useCursorParams` + `DataTable(hidePagination)` + `CursorPager`. "이전"은 밟아 온 커서 메모리.
- **브라우저 저장소.** 킷의 사이드바 접힘·열 선택(localStorage)은 보기 설정이라 허용. 도메인 값·토큰은 금지(기존 규칙 유지, 문구만 완화).
- 킷에서 뺀 것: 회원·게시판·공통코드·문의·쪽지·파일·통계·역할·운영설정·설정 예제 전부, Tiptap·sanitize·엑셀·소셜 로그인·데모 계정·운영 설정 브랜드 조회. 남긴 것: ui/data-table/search-filter/charts/layout, i18n, 테마, 에러 바운더리·모니터링, 테스트 하네스, 가드 테스트 패턴.

## 계약 변경 — xsolution-contract
- [ ] (없음) — 0.2.0 그대로. BFF 가 쓰는 `Set-Cookie: XS_SESSION` 은 계약의 AdminSession(쿠키) 그대로다. 단, **관리자 API 가 TOTP 응답에 `Set-Cookie` 를 꼭 실어야** BFF 가 세션 값을 읽는다 — `07-w1-gate.md` 리허설 항목에 추가할 것.

## 프론트 — admin-web (이 계획서가 만든 것)
- [x] 킷 복사 → 예제 제거 → 1차 화면 전부 골격: 대시보드 · 에이전트(목록·상세·생성·비활성/해제·타임존) · 에이전트 월렛(마스터 목록/생성·상세·소속·그룹 생성·게임사 할당·교체·여신) · 충전(목록·상세·요청·실행·반려·취소·회수·입금 확인) · 미수금 · 노출액(7일 추이) · 감사 로그(옆 패널) · 내 계정 · 2차 자리 4개
- [x] `lib/money.ts`·`lib/time.ts`·`Money`·`DateTime`·`ConfirmDestructive` 이식(+테스트) · `ApiErrorAlert`(계약 오류 코드 · 상관관계 ID)
- [x] 테스트: 권한 코드 ↔ 계약 · 가드 배선(BFF 401 · 세션 없이 upstream 호출 없음) · 2단계 로그인 폼 · 사이드바 권한 · money/time · 감사 날짜 경계
- [ ] **네트워크 되는 곳에서**: `pnpm install` → `pnpm-lock.yaml` 커밋 · `pnpm generate` → `generated/admin-api.d.ts` 커밋 · `pnpm format`(tailwind 클래스 정렬) · `pnpm ci` 통과. 이 골격은 오프라인에서 만들어 **typecheck·lint·test·build 를 아직 돌리지 못했다** — 첫 실행에서 타입 오류가 나오면 생성 타입(`components["schemas"]`)과 화면 사이의 어긋남부터 본다
- [ ] 소속 지정 UI: 지금은 에이전트 ID 목록 입력. 소유자 하부 트리를 받는 조회가 계약에 없다 → `GET /admin/agents?parentAgentId=` 를 재귀로 쓰거나 계약에 `descendants` 를 추가할지 0003 에서 결정
- [ ] 충전 목록의 `tz` 파라미터: 운영자는 `/admin/me` 기본 타임존을 보낸다(계약: 요청자 타임존) — 서버 구현과 맞춰 리허설에서 확인
- [ ] 완료 조건: `pnpm ci` · 목 모드 시나리오 6종 통과 · 화면 1차 묶음 리허설(Stage 1) 통과

## 서버 — xsolution-api
- [ ] TOTP 응답에 `Set-Cookie: XS_SESSION=…; HttpOnly; Secure; SameSite=Lax` + `Me.csrfToken` · `X-CSRF-Token` 검사는 쿠키 세션에만
- [ ] BFF 가 넘기는 헤더(`Cookie` · `X-CSRF-Token` · `X-Idempotency-Key` · `X-Correlation-Id` · `Accept-Language`) 외에는 기대하지 않을 것

## 통합 검증 (상위 폴더)
- [x] 마스터플랜 v2.12(D09 · §06 관리자 서버 · §07 트랙 B · §13) · 워크스페이스 CLAUDE.md · 0001/0002/0003 갱신
- [ ] 리허설 1(Stage 1 목)에서 "스펙에 안 적힌 것" 수집 → 계약 description 으로

## 세션 로그
- 2026-10-29 workspace — 스타터킷 zip 분석 → admin-web 전면 재구성(203 파일) · 오프라인이라 설치·타입검사 미실행. 다음 세션: 네트워크 되는 곳에서 `pnpm install && pnpm generate && pnpm ci`.
