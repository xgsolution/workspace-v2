# 0045 — 감사 로그 조회 API

상태: done(2026-12-15 · xgs-api-v2 PR #82 · agreed 2026-12-15 · 사용자에게 따로 묻지 않고 정한 것은 아래 세션 로그) · 담당: 서버 · 앞선 계획서: 0006(감사 로그 기록) · 로드맵 R7

## 목적 (두 문장)
관리자 API의 모든 호출이 `audit_log`에 쌓이지만(0006) 읽는 길은 DB뿐이다 — 권한 `AUDIT_READ`는 V0012부터 있는데 쓰는 오퍼레이션이 없다. 누가 · 언제 · 무엇을 · 왜 했는지를 관리자 API로 읽게 한다.

## 범위
- **하는 것**: 목록(커서) · 한 건(요청 · 앞 · 뒤 상태). 인덱스 하나.
- **하지 않는 것**: 화면(다음 계획서) · 로그인 이력 조회 · 내려받기 · 감사 로그를 고치거나 지우는 쓰기(append-only) · 에이전트 쪽 관리자의 "자기 것만" 조회.

## 계약 변경 (xgs-api-v2 — 컨트롤러 + 스냅샷)
권한은 둘 다 **`AUDIT_READ`**(`SUPER` · `OPERATOR` — `VIEWER`에게는 없다).

1. `GET /admin/audit-logs` `listAuditLogs` → `CursorResponse<AuditLogSummary>`
   - 기간 필수: `from`(이상) · `to`(미만) · UTC 시각 · `from < to` · **31일까지**(월 파티션) — 어기면 400 + 10012.
   - `cursor` · `limit`(1~100 · 기본 50). 최신 순(`created_at` → `audit_id` 내림차순) · 건수를 세지 않는다.
   - 조건(전체 일치): `actorId` · `crud`(`CREATE|READ|UPDATE|DELETE`) · `outcome`(`SUCCESS|DENIED|FAILED`) · `targetType` · `targetId`(**`targetType`과 함께만** — 혼자 오면 400 + 10013) · `correlationId`.
   - 한 줄: `auditId` · `createdAt` · `actorType` · `actorId?` · `actorLoginId?`(관리자면 지금의 로그인 ID) · `crud` · `action?` · `endpoint` · `targetType?` · `targetId?` · `outcome` · `reason?` · `ip?` · `correlationId?` · `durationMs?`.
2. `GET /admin/audit-logs/{auditId}` `getAuditLog` → `AuditLogDetail { log, request?, before?, after? }`
   - `request` · `before` · `after`는 저장된 JSON 글 그대로다(jsonb가 다시 적은 글 · 비밀 값은 적힐 때 이미 가려져 있다). 없는 줄은 404 + 10005.

## 결정
1. **커서 방식**이다(콜백 로그 조회 0020과 같은 틀) — 조회까지 한 줄씩 쌓이는 표라 건수를 세지 않는다.
2. 기간 상한은 31일(월 파티션 하나 · 둘).
3. 인덱스 하나(V0041): `audit_log_created_ix (created_at, audit_id)` — 기간만 준 목록의 순서. `actorId` · 대상 조건은 기존 인덱스(`audit_log_actor_ix` · `audit_log_target_ix`)를 플래너가 고를 수 있고, 나머지는 기간을 읽으며 거른다.
4. 본문(`request` · `before` · `after`)은 상세에만 싣는다 — 목록이 무거워지지 않게.
5. 이 조회 자체도 감사 로그에 남는다(인터셉터 — 바꾸지 않는다).
6. 행위자 이름은 `actor_type = 'ADMIN'`일 때만 `admin_user`에서 읽는다(그 밖은 null).

## 서버 — xgs-api-v2
- [x] V0041 인덱스
- [x] `domain/audit`: `AuditLogQueryService` · `AuditLogQueryRepository` · 커서 · 모델
- [x] `AuditLogController` + DTO + 스냅샷(`updateOpenApi`)
- [x] 테스트: 서비스(기간 · 커서 · 조건 규칙) · SQL(통합) · API
- [x] 완료 조건: `gradle build :persistence:test :domain:test -PintegrationTests=true` · 실제 DB에서 호출

## 프론트 — admin-frontend-v2
없다(화면은 다음 계획서).

## 통합 검증 (상위 폴더)
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0044에 이어. 사용자에게 따로 묻지 않고 정한 것: 커서 방식 · 31일 · 조건 여섯 · 본문은 상세에만 · 인덱스 하나 · 권한은 있던 `AUDIT_READ`.
- 2026-12-15 서버 — xgs-api-v2 PR #82 머지(main `7af35cd`). V0041 · `domain/audit`의 조회(`AuditLogQueryService` · `AuditLogQueryRepository`) · `AuditLogController` · DTO 둘 · 스냅샷(+302줄 · 삭제 없음). 계획과 달라진 것: `targetType`은 대문자만이 아니다 — 적힌 값에 소문자(`agent` · `agent_api_credential` · `exchange_rate`)가 섞여 있어 글자 그대로 받는다(대소문자를 가린다).
  - **확인한 것**: `gradle build :persistence:test :domain:test -PintegrationTests=true` 통과 — `AuditLogQueryTest` 5 · `AuditLogQueryIT` 5(묶음을 이어 읽어도 겹치지 않고 빠지지 않는다 · 조건 · 본문 · V0041의 인덱스로 순서를 얻는다) · `AuditLogApiTest` 4 · `MigrationIT`. 실제 DB + 빌드한 jar(`ops1`): 목록(최신 순 · `actorLoginId`) · 커서로 이어 읽기 · `crud=UPDATE`(지난 날의 줄) · 상세(`request`의 JSON 글) · 없는 줄 404 + 10005 · 31일 초과 10012 · `targetType` 없는 `targetId` · 읽을 수 없는 커서 10013 · `viewer`는 403 · 조회 자체가 감사 로그에 남는다(11줄) · 관리자 API 로그 ERROR 0. 뒤에 로컬 DB의 감사 로그를 확인 전 상태로 되돌리고 띄운 것을 내렸다(확인 때의 로그인 이력 두 줄은 남아 있다).
  - **확인하지 못한 것**: 줄이 많은 표에서의 응답 시간(로컬은 천 줄 남짓) · `correlationId` · `outcome`만 준 넓은 기간(기간을 다 읽는다) · GitHub Actions(조직에서 막혀 있다).
  - **보다가 알게 된 것(고치지 않았다)**: **권한 인터셉터가 거절한 403과 세션 없는 401은 감사 로그에 남지 않는다** — `DENIED`로 남는 것은 핸들러가 낸 403(비활성 에이전트 10015 등)뿐이다. 문서(0006 · 레포 `CLAUDE.md`)의 "조회 · 권한 거부 포함"과 다르다. 감사 인터셉터와 권한 인터셉터의 등록 순서가 정해져 있지 않고, 401은 MVC에 닿기 전에 보안 필터가 낸다. 다음 계획서로 다룬다.
  - **남은 것**: 화면(레거시 `/agent/log`와의 관계 포함) · 로그인 이력 조회 · 내려받기.
