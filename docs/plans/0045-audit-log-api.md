# 0045 — 감사 로그 조회 API

상태: agreed(2026-12-15 · 사용자에게 따로 묻지 않고 정한 것은 아래 세션 로그) · 담당: 서버 · 앞선 계획서: 0006(감사 로그 기록) · 로드맵 R7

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
- [ ] V0041 인덱스
- [ ] `domain/audit`: `AuditLogQueryService` · `AuditLogQueryRepository` · 커서 · 모델
- [ ] `AuditLogController` + DTO + 스냅샷(`updateOpenApi`)
- [ ] 테스트: 서비스(기간 · 커서 · 조건 규칙) · SQL(통합) · API
- [ ] 완료 조건: `gradle build :persistence:test :domain:test -PintegrationTests=true` · 실제 DB에서 호출

## 프론트 — admin-frontend-v2
없다(화면은 다음 계획서).

## 통합 검증 (상위 폴더)
- [ ] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0044에 이어. 사용자에게 따로 묻지 않고 정한 것: 커서 방식 · 31일 · 조건 여섯 · 본문은 상세에만 · 인덱스 하나 · 권한은 있던 `AUDIT_READ`.
