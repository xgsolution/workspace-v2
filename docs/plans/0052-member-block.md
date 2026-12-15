# 0052 — 회원 차단 · 해제 API

상태: done(2026-12-15 · xgs-api-v2 PR #86 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0050(에이전트 비활성 · 해제 — 같은 틀) · 로드맵 R7

## 목적 (두 문장)
회원의 상태 `BLOCKED`는 실행 · 세션 인증 · 새 차감 · 포인트 지급의 판정이 이미 읽지만, 그 상태를 바꾸는 길이 DB뿐이다. 운영자가 회원 한 명을 차단하고 푸는 관리자 쓰기 둘을 만든다.

## 결정
1. `POST /admin/members/{memberId}/block`(`blockMember`) · `/unblock`(`unblockMember`). 본문은 사유(`reason` · 필수 · 1~500자)뿐이고 응답은 바뀐 회원(`MemberDetail`)이다. `X-Idempotency-Key` 필수.
2. **여기서는 상태만 바꾼다** — 효과는 상태를 읽는 판정들이 다음 호출부터 낸다: 게임 실행 10003 · 게임사 콜백의 세션 인증과 새 차감 10003 · 들어가는 포인트 이동(지급 · 게임사로) 10003. **나오는 길은 그대로다** — 진행 중인 라운드의 지급 · 취소 · `end_round`, 포인트 회수 · 전부 회수, 세션 종료. 잔액은 움직이지 않고 진행 중인 게임 세션을 끊지 않는다.
3. 회원 행을 잡고(`FOR UPDATE`) 읽어 판정한다: 없는 회원 404 + 10001 · 이미 차단 422 `MEMBER_ALREADY_BLOCKED` · 차단이 아닌 것의 해제 422 `MEMBER_NOT_BLOCKED`.
4. **차단의 사유 · 시각을 회원 행에 적는다**(V0043 — `member.blocked_reason` · `blocked_at` · 차단이 아니면 둘 다 NULL이라는 CHECK). 해제는 둘을 지운다(지난 값은 감사 로그의 앞 상태에). `MemberDetail`에 `blockedReason` · `blockedAt`(없을 수 있다)이 실린다. 예전에 차단된 회원(시드 포함)은 둘 다 없다.
5. **새 권한 `MEMBER_BLOCK`**(V0043 — `SUPER` · `OPERATOR`). 회원 조회의 `AGENT_READ`는 `VIEWER`도 갖고 `AGENT_WRITE`는 에이전트를 고치는 권한이라 따로 둔다. 회원 한 명의 차단은 운영 담당의 일이라 `OPERATOR`에게도 준다(에이전트 비활성 `AGENT_SUSPEND`는 `SUPER`만 — 범위가 다르다).
6. 감사 로그는 인터셉터가 쓴다(돈이 움직이지 않는다 · 대상 `member` · 앞뒤 상태 `status` · `blockedReason` · `blockedAt`).
7. 넣지 않는 것: 에이전트 API의 차단(레거시 `/player/status/update` 형식은 따로 정한다) · 여러 회원 한 번에 · 차단 때 세션 끊기 · 잔액 자동 회수 · 목록의 사유 열.

## 계약 변경 — xgs-api-v2
- [x] `blockMember` · `unblockMember` · `MemberStatusRequest` · `MemberDetail.blockedReason` · `blockedAt` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [x] V0043(열 둘 + CHECK + 권한) · `domain/member`(`MemberStatusService` · 리포지토리의 잠금 · 두 UPDATE) · `MemberController`
- [x] 테스트: 서비스 규칙 · 실제 DB(IT — 차단이 세션의 판정에 읽히는지) · API(입력 · 권한)
- [x] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(회원 상세의 버튼).

## 통합 검증 (상위 폴더)
- [x] 실제 DB + 관리자 API + 에이전트 API: 차단 → 실행 10003 → 해제 → 실행 통과
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-15 워크스페이스 — 계획서 작성.
- 2026-12-15 xgs-api-v2 PR #86 머지(main `15d0ed6`) — 시그니처와 구현을 한 PR로. 서비스는 `MemberStatusService`(회원 만들기의 `MemberCommandService`와 따로 — 저쪽은 트랜잭션이 없다).
  - **확인한 것**: `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` BUILD SUCCESSFUL — `MemberBlockIT` 5 · `MemberStatusServiceTest` 4 · `MemberStatusApiTest` 5 · `MemberApiTest` 11 · `ContractConformanceTest` 2 · `MigrationIT` 1(실패 0). 스냅샷 diff: 오퍼레이션 둘 · 멱등 키 필수 · `x-permission: MEMBER_BLOCK` · 404 · 409 · 422 · `MemberStatusRequest`(필수 `reason`) · `MemberDetail.blockedReason` · `blockedAt`. 실제 DB(V0043 적용) + 관리자 API + 에이전트 API(회원 1 · 4): `viewer` 403 + 10003 · 빈 본문 400 + 10013 · `ops1` 차단 200(사유의 공백 뗌 · `blockedAt`) · 같은 멱등 키 재생 200 · 게임 실행이 차단 전 10009(실행기 없음 — 회원의 문 통과) → 차단 뒤 10003 → 해제 뒤 10009 · 다시 차단 422 `MEMBER_ALREADY_BLOCKED` · 없는 회원 404 + 10001 · 해제 200(사유 · 시각 null) · 다시 해제 422 `MEMBER_NOT_BLOCKED` · 감사 로그에 `DENIED` · `FAILED` · `SUCCESS`가 대상 `member:{id}` · 사유 · 앞뒤 상태와 함께 · 회원 4의 잔액과 세션 수 그대로 · 두 앱 ERROR 0. 확인 뒤 회원 상태 · 감사 로그 · 로그인 이력을 되돌렸다(로컬 DB에는 V0043이 적용된 채다).
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 콜백 앱을 띄운 세션 인증 · 새 차감의 10003과 포인트 지급의 10003(읽는 자리는 IT가 봤다 — `LaunchRepository` · `GameSessionRepository`) · 동시에 온 두 요청 · 한글 사유를 curl로(테스트로만).
  - **남은 것**: 회원 상세의 차단 · 해제 버튼(프론트 — 다음 계획서 · `pnpm api:sync` 필요) · 에이전트 API의 차단(레거시 형식) · 차단 때 세션을 끊을지 · `MEMBER_BLOCK`을 `OPERATOR`에게 준 것이 맞는지(사용자 확인).
