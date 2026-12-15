# 0053 — 회원 차단 · 해제 화면

상태: done(2026-12-15 · admin-frontend-v2 PR #117 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0052(회원 차단 · 해제 API) · 0051(에이전트 비활성 화면 — 같은 틀) · 로드맵 R7

## 목적 (두 문장)
회원을 차단하고 푸는 API는 생겼지만(0052) 누르는 곳이 없다. 회원 상세에 버튼과 사유를 받는 대화상자를 두고, 차단의 사유 · 시각을 적는다.

## 결정
1. **새 화면이 아니다** — 회원 상세(`/player/list/{memberId}` · 백엔드 모드에서만 열린다)의 이름 옆에 버튼 하나. 활성이면 "차단"(파괴적 모양), 차단이면 "차단 해제". 메뉴 · `config/backend-screens.ts` · 목은 바뀌지 않는다.
2. 버튼은 권한 코드 **`MEMBER_BLOCK`**이 있을 때만 그린다(`SUPER` · `OPERATOR`).
3. 대화상자는 사유(필수 · 500자까지)만 받는다. **차단의 대화상자에는 무엇이 막히고 무엇이 그대로인지 적는다**(게임 실행 · 새 베팅 · 포인트 지급이 막히고, 진행 중인 라운드의 지급 · 취소 · 종료와 포인트 회수는 그대로 · 잔액은 움직이지 않고 진행 중인 게임을 끊지 않는다).
4. 차단된 회원의 상세에 **차단 일시 · 차단 사유**를 적는다 — 서버 값 그대로이고, 없으면(사유를 받기 전에 차단된 회원) `-`.
5. 쓰기의 응답이 바뀐 회원이다 — 그 값으로 상세 캐시를 갈아 끼우고 회원 목록의 조회를 버린다.
6. 실패 문구는 422의 `rule`(`MEMBER_ALREADY_BLOCKED` · `MEMBER_NOT_BLOCKED`)과 상태 코드로 사전에서 고른다.
7. 목록의 행 동작 · 여러 회원 한 번에 · 목록의 사유 열은 넣지 않는다(API에 없다).

## 계약 변경 — xgs-api-v2 시그니처 PR
없다(0052의 스냅샷을 받는다).

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync`(사본 · 생성 타입)
- [x] `features/member-list`: `api.ts` · `queries.ts`(쓰기 훅) · `write-error.ts` · `components/member-status-dialog.tsx` · 상세의 버튼과 차단 정보
- [x] 사전 5개 언어 · 테스트 · README · 레포 `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [x] 백엔드 모드에서 차단 → 해제 · 권한 없는 계정
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-15 워크스페이스 — 계획서 작성.
- 2026-12-15 admin-frontend-v2 PR #117 머지(main `be9a9ad`) — 에이전트 비활성 화면(0051)의 파일을 본으로 삼았다(`write-error.ts` · `member-status-dialog.tsx` · `useMemberStatusWrite`).
  - **확인한 것**: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` 통과(테스트 파일 328 · 테스트 2,426 — 새 테스트: `write-error.test.ts` · `member-status-dialog.test.tsx` 10 · `api.test.ts` +1). 백엔드(Docker · main `15d0ed6`) + 프론트 백엔드 모드를 브라우저로: `admin`의 회원 4 — "차단" 버튼 → 대화상자의 안내(막히는 것 · 그대로인 것) → 빈 사유는 "사유를 입력하세요." → 차단 → 토스트 · 배지 "차단" · 차단 일시 (UTC) · 차단 사유 · 버튼 "차단 해제" → 해제 → 토스트 · 배지 "활성" · 차단 정보 사라짐 → API로 다시 해제 422 `MEMBER_NOT_BLOCKED`. 사유를 받기 전에 차단된 회원 2는 일시 · 사유가 `-`. `viewer`는 버튼이 없고 API 차단은 403 + 10003. 콘솔 오류 0 · 관리자 API ERROR 0 · 감사 로그에 대상 `member:4` · 사유. 확인 뒤 감사 로그 · 로그인 이력을 지우고(회원 4는 해제로 원래 상태) 띄운 것을 내렸다.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 한국어 밖의 네 언어 화면 · 422의 토스트를 브라우저로(테스트로만) · `ops1`의 화면(권한은 0052에서 API로 봤다) · 브라우저 확인의 입력은 스크립트로 값을 넣었다(직접 타자가 아니다).
  - **남은 것**: 회원 목록의 행 동작 · 여러 회원 한 번에(API 없음) · `MEMBER_BLOCK`을 `OPERATOR`에게 준 것의 확인(사용자).
