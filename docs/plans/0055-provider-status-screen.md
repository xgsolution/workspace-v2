# 0055 — 게임사 상태 변경 화면

상태: done(2026-12-16 · admin-frontend-v2 PR #118 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0054(API) · 0053(같은 틀) · 로드맵 R7

## 목적 (두 문장)
게임사 상태 변경 API(0054)는 있지만 화면에서 부를 길이 없다. 게임사 상세에 상태를 바꾸는 버튼과 대화상자를 놓는다.

## 결정
1. 게임사 상세(`/provider/list/{providerCode}`)의 이름 옆에 **"상태 변경" 버튼 하나** — 권한 `CONFIG_WRITE`가 있을 때만 보인다. 상태가 셋이라 0051 · 0053처럼 "반대로 바꾸는 버튼"이 아니라 대화상자에서 고른다.
2. 대화상자: 바꿀 상태(라디오 셋 — 지금 상태는 고를 수 없다. **점검 중일 때의 "점검 중"만 예외** — 예정 종료를 바꾸는 길이다) · 사유(필수 · 500자) · 점검을 골랐을 때만 예정 종료(`YYYY-MM-DD HH:mm` · UTC · 선택 — 충전의 입금 기한과 같은 입력). 고른 상태에 따라 무엇이 막히고 무엇이 그대로인지를 적는다. 점검에는 "예정 종료는 알림이고 저절로 풀리지 않는다"를 적는다.
3. 화면은 판정하지 않는다 — 예정 종료가 지났는지 · 바뀌는 것이 있는지는 서버가 본다(422 `PROVIDER_MAINTENANCE_END_PAST` · `PROVIDER_STATUS_UNCHANGED` → 사전의 문구). 화면은 모양(날짜 형식 · 사유)만 본다.
4. 성공하면 응답(바뀐 게임사)으로 상세를 갈아 끼우고 목록 조회를 버린다. `X-Idempotency-Key`는 `useIdempotentWrite`.
5. 운영 중이 아닌 게임사의 상세에 **상태 사유 · 바꾼 일시(UTC)**를 적는다(서버 값 그대로 · 없으면 `-` — 사유를 받기 전에 바뀐 게임사). 점검 시작 · 종료는 이미 있다.
6. 넣지 않는 것: 목록의 행 동작 · 새 주소 · 메뉴 · 목(게임사 상세는 백엔드 모드에서만 열린다 — 목 모드의 레거시 점검 화면은 그대로).

## 계약 변경 — xgs-api-v2
없음(0054의 스냅샷을 `pnpm api:sync`로 받는다).

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/provider-list`: `write-error.ts`(규칙 · 폼) · `api.changeStatus` · `useProviderStatusWrite` · `ProviderStatusDialog` · 상세의 버튼과 사유 · 일시
- [x] 다섯 사전(`providerDirectory.statusChange` · `detail.statusReason` · `statusChangedAt`) · README 테스트 표 · `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [x] 실제 백엔드 + 브라우저: 점검(예정 종료) → 중지 → 해제 · 권한 없는 계정에는 버튼 없음
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성(PR #135).
- 2026-12-16 admin-frontend-v2 PR #118 머지(main `e36a1f1`) — `pnpm api:sync`(xgs-api-v2@f779824) · `features/provider-list`의 `write-error.ts` · `provider-status-dialog.tsx` · `api.changeStatus` · `useProviderStatusWrite` · 상세의 버튼과 상태 사유 · 일시 · 다섯 사전.
  - **확인한 것**: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` 통과(테스트 파일 330 · 테스트 2,452 · 게임사 feature 7파일 65). 실제 백엔드 + 브라우저(`admin` · DEV_SLOT · 한국어): 대화상자가 "운영 중"을 잠그고 "점검 중"을 골라 둠 · 빈 사유 "사유를 입력하세요." · 틀린 날짜 "YYYY-MM-DD HH:mm 형식으로 입력하세요."(둘 다 보내지 않음) · 지난 예정 종료는 서버의 422 → "예정 종료는 지금보다 뒤여야 합니다."(대화상자 그대로) · 점검 성공 → 토스트 · 배지 "점검 중" · 점검 시작 · 종료 · 상태 변경 일시 · 사유 · 점검 중에 다시 열면 "운영 중"이 골라져 있고 "점검 중"을 고르면 지금의 예정 종료가 칸에 들어 있음 · 같은 값으로 보내면 422 → "바뀌는 것이 없습니다" · 예정 종료 연장(점검 시작 그대로 · 사유와 변경 일시는 새 값) · 운영 중지(안내에 10009 · 예정 종료 칸 없음 · 점검 시간 `-`) · 운영 재개(상태 사유 · 일시 구역 사라짐). 예전에 점검된 DEV_SPORTS는 일시 · 사유 `-`. `ops1`(`CONFIG_WRITE` 없음)에게는 버튼이 없고 직접 `PUT`은 403 + 10003. 콘솔 오류 0 · 관리자 API ERROR 0 · 감사 로그에 `SUCCESS` 넷 · `FAILED` 둘 · `DENIED` 하나. 확인 뒤 감사 로그 · 로그인 이력을 지우고(948 / 25) 띄운 것을 모두 내렸다.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 한국어 밖의 네 언어 화면 · `viewer`로 본 화면 · 브라우저의 입력은 타자가 아니라 스크립트로 값을 넣었다 · 목록 화면이 바뀐 상태를 다시 받는지(조회를 버리는 것은 테스트 밖이다).
  - **남은 것**: 게임 ON/OFF 쓰기 · 목록의 행 동작 · 예정 종료의 자동 해제 · `CONFIG_WRITE`(`SUPER`만)가 맞는지(사용자 확인).
