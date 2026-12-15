# 0048 — 로그인 이력 조회 API

상태: done(2026-12-15 · xgs-api-v2 PR #84 · 순차 진행 지시에 따라 묻지 않고 정함 — 아래 세션 로그) · 담당: 서버 · 앞선 계획서: 0037(로그인 이력 기록) · 0045(감사 로그 조회) · 로드맵 R7

## 목적 (두 문장)
관리자 로그인 시도는 모두 `login_history`에 남지만(0037) 읽는 길은 DB뿐이다. 누가 · 언제 · 어디서 로그인했고 실패했는지를 관리자 API로 읽게 한다.

## 범위
- **하는 것**: 목록(커서) 하나. 인덱스 하나.
- **하지 않는 것**: 화면(다음 계획서) · 한 건 조회(목록의 한 줄이 전부다) · 잠금을 푸는 쓰기 · 내려받기 · 에이전트 쪽 관리자의 이력(그 로그인이 아직 없다).

## 계약 변경 (xgs-api-v2 — 컨트롤러 + 스냅샷)
`GET /admin/login-history` `listLoginHistory` → `CursorResponse<LoginHistoryEntry>` · 권한 **`AUDIT_READ`**(`SUPER` · `OPERATOR`).
- 기간 필수: `from`(이상) · `to`(미만) · UTC 시각 · `from < to` · **31일까지** — 어기면 400 + 10012.
- `cursor` · `limit`(1~100 · 기본 50). 최신 순(`logged_at` → `login_id` 내림차순) · 건수를 세지 않는다.
- 조건(전체 일치): `actorId`(관리자 ID) · `result`(`SUCCESS|FAIL_PW|FAIL_TOTP|FAIL_IP|SUSPENDED` — DB의 CHECK 그대로 · 지금 적히는 것은 `SUCCESS` · `FAIL_PW` · `SUSPENDED`).
- 한 줄: `historyId` · `loggedAt` · `actorType` · `actorId?`(없는 계정의 시도는 null) · `actorLoginId?`(관리자면 지금의 로그인 ID) · `result` · `ip?` · `userAgent?`.

## 결정
1. 감사 로그 조회(0045)와 같은 틀이다 — 커서 · 기간 필수 · 31일 · 한 줄 더 읽기.
2. 권한은 있던 `AUDIT_READ`를 쓴다(로그인 이력도 "누가 무엇을 했나"의 기록이다 — 권한을 늘리지 않는다).
3. 줄의 ID는 `historyId`로 내보낸다 — DB 열 이름 `login_id`는 관리자의 로그인 ID(`loginId`)와 헷갈린다.
4. **없는 계정의 시도에 입력한 로그인 ID는 없다**(0037이 적지 않는다) — 그런 줄은 `actorId`가 null이다.
5. `actorId` 조건은 `actor_type = 'ADMIN'`과 함께 건다(기존 인덱스 `login_history_actor_ix`). 인덱스 하나(V0042): `login_history_logged_ix (logged_at, login_id)` — 기간만 준 목록의 순서.
6. IP · User-Agent는 이 API가 본 값 그대로다(지금은 프론트 서버의 것 — 0037의 한계). IP 조건은 그 값이 뜻을 가질 때 더한다.
7. 이 조회도 감사 로그에 남는다.

## 서버 — xgs-api-v2
- [x] V0042 인덱스
- [x] `domain/admin`: `LoginHistoryQueryService` · `LoginHistoryQueryRepository` · 커서 · 모델
- [x] `LoginHistoryController` + DTO + 스냅샷(`updateOpenApi`)
- [x] 테스트: 서비스 · SQL(통합) · API
- [x] 완료 조건: `gradle build :persistence:test :domain:test -PintegrationTests=true` · 실제 DB에서 호출

## 프론트 — admin-frontend-v2
없다(화면은 다음 계획서).

## 통합 검증 (상위 폴더)
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0047에 이어. 묻지 않고 정한 것: 목록 하나(한 건 조회 없음) · 권한 `AUDIT_READ` · 조건 둘 · `historyId` · 인덱스 하나.
- 2026-12-15 xgs-api-v2 PR #84 — V0042 · `domain/admin`의 조회 · `LoginHistoryController` · 스냅샷(+157줄). 머지.
  - **확인한 것**: `gradle build :persistence:test :domain:test -PintegrationTests=true` 통과(`LoginHistoryQueryIT` 4 — 키셋 · 조건 · NULL · 인덱스 / `LoginHistoryQueryTest` 4 / `LoginHistoryApiTest` 3 / `MigrationIT`). 로컬 DB(V0042 적용 · 인덱스 있음) + 관리자 API: 성공 · 틀린 비밀번호 · 없는 계정의 시도를 만들어 `ops1`이 목록(최신 순 · `actorLoginId` · 없는 계정은 `actorId` null) · 커서로 이어 읽기(3 + 3줄 · 끝은 null) · `result=FAIL_PW` · `actorId` + `result` · 31일 초과 400 + 10012 · 틀린 커서 · 틀린 결과 400 + 10013을 받았고 `viewer`는 403. 이 조회가 감사 로그에 남는 것(9줄) · 관리자 API 로그의 ERROR 0. 확인하며 생긴 줄(감사 16 · 로그인 이력 6)과 실패 횟수는 되돌렸다.
  - **확인하지 못한 것**: GitHub Actions(조직에서 막혀 있다) · 줄이 많은 규모의 응답 시간 · 프론트 서버를 거친 호출(화면이 없다).
  - **남은 것**: 화면(다음 계획서) · IP 조건(프론트 서버가 브라우저의 IP를 넘기게 된 뒤) · 잠금을 푸는 쓰기 · 에이전트 쪽 관리자의 이력.
