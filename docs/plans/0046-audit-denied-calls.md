# 0046 — 거절된 호출의 감사 로그 (권한 403 · 세션 없는 401)

상태: done(2026-12-15 · xgs-api-v2 PR #83 · agreed 2026-12-15 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 서버 @minjongi · 이슈: - · 마스터플랜: §감사 · ERD: §09

## 목적 (두 문장)
관리자 API의 "모든 호출을 감사 로그로"가 거절된 호출에서 지켜지지 않는다 — 권한 인터셉터가 낸 403과 세션 없는 401은 `audit_log`에 줄이 없다(계획서 0045의 확인에서 드러났다).
두 길을 메워 `outcome = DENIED`가 "거절된 호출 전부"를 뜻하게 한다.

## 원인
1. **403** — 감사 인터셉터와 권한 인터셉터가 서로 다른 `WebMvcConfigurer`에서 순서 없이 등록된다. 권한 인터셉터가 앞에 서면 `preHandle`이 `false`를 돌려줄 때 감사 인터셉터는 불리지 않는다(Spring은 `preHandle`을 통과한 인터셉터의 `afterCompletion`만 부른다).
2. **401** — 세션이 없는 호출은 Spring Security 필터가 MVC에 닿기 전에 끊는다. 인터셉터가 볼 기회가 없다.

## 결정
- **감사 인터셉터를 맨 앞에 둔다**(`order(HIGHEST_PRECEDENCE)`). 권한 인터셉터는 거절하기 전에 행위자 속성을 넣으므로 403 줄에 누가 불렀는지가 실린다.
- **세션 없는 401은 보안 필터의 진입점(`authenticationEntryPoint`)에서 적는다** — 인터셉터와 같은 `AuditInterceptor.event(…)`로 한 줄을 만든다. 행위자는 모른다(`actor_type = SYSTEM` · `actor_id` NULL — 로그인 호출의 줄과 같다). 보안 필터의 403(`accessDeniedHandler` — 지금 규칙으로는 나올 일이 없다)도 같은 길로 적는다.
- **컨트롤러에 맞는 호출만 적는다.** 요청을 핸들러 매핑에 물어 맞는 오퍼레이션이 있을 때만 적고 `endpoint`는 그 패턴이다(`GET /admin/agents/{agentId}`). 없는 경로 · 없는 메서드의 401은 적지 않는다 — 인증 없이 아무 주소로나 표를 채울 수 없게 하고, `endpoint`에 원문 경로가 들어가지 않게 한다.
- 걸린 시간은 0이고 본문은 싣지 않는다(본문을 읽는 필터가 보안 필터 뒤에 있다 — 거절된 쓰기의 본문을 남기지 않는다). 주소는 가려서 싣는다(지금과 같다).
- 감사 로그를 쓰지 못해도 응답(401 · 403)은 그대로 나간다.
- 계약은 바뀌지 않는다(스냅샷 변경 없음 · 마이그레이션 없음 · 프론트 변경 없음).

## 알려진 한계
- 세션 없는 호출마다 한 줄이다 — 이 포트는 프론트 서버만 부르는 것을 전제로 한다(호출 횟수 제한이 없다). 포트가 밖에 열리면 감사 로그가 채워질 수 있다.
- 로그인 실패(401)는 핸들러가 내므로 이미 `DENIED`로 남는다 — 바뀌지 않는다.
- 멱등 키 필터 등 MVC 앞의 다른 필터가 거절한 호출(400 · 409)은 여전히 감사 로그에 없다(접근 로그에만 있다).

## 계약 변경 — xgs-api-v2 시그니처 PR
- 없음.

## 서버 — xgs-api-v2
- [x] `AuditWebConfig` — 감사 인터셉터의 순서
- [x] `app-admin-api/audit/DeniedCallAudit` — 보안 필터가 거절한 호출의 한 줄 · `SecurityConfig`의 두 핸들러가 부른다
- [x] 테스트 — 권한 없는 403 · 세션 없는 401 · 없는 경로의 401(줄 없음) · 성공은 한 줄
- [x] 레포 `CLAUDE.md`
- [x] 완료 조건: `gradle build` + 통합 테스트 · 실제 DB에서 두 줄이 남는지

## 프론트 — admin-frontend-v2
- 없음.

## 통합 검증 (상위 폴더)
- [x] 실제 DB: `viewer`의 감사 로그 조회 403 · 세션 없는 호출 401이 `outcome=DENIED`로 조회되는지
- [x] 워크스페이스 `CLAUDE.md`의 "남지 않는다" 문장 · 로드맵

## 세션 로그
- 2026-12-15 워크스페이스 — 계획서 작성.
- 2026-12-15 서버 — xgs-api-v2 PR #83 머지(main `913d234`). `AuditWebConfig`(감사 인터셉터를 맨 앞에) · `app-admin-api/audit/DeniedCallAudit` · `SecurityConfig`의 두 핸들러 · `DeniedCallAuditTest` · 레포 `CLAUDE.md`. 스냅샷 · 마이그레이션 변경 없음.
  - **확인한 것**: `gradle build :persistence:test :domain:test -PintegrationTests=true` 통과(`DeniedCallAuditTest` 5 — 권한 403 · 세션 없는 401 · 없는 경로와 없는 메서드는 줄 없음 · 통과한 호출은 한 줄 · 기록기가 실패해도 401). 실제 DB + 빌드한 jar: `viewer`의 감사 로그 조회 · 거래 오류 정리 403이 `ADMIN` + viewer의 ID로, 세션 없는 `GET /admin/wallets` · `/admin/agents/3`과 틀린 쿠키의 `/admin/auth/me` 401이 `SYSTEM`으로 `DENIED`에 남고 `GET /admin/audit-logs?outcome=DENIED`가 그 줄들을 준다(`actorLoginId` = viewer). 없는 경로의 401은 줄이 없다 · 주소의 `apiKey`는 `***` · 통과한 호출은 한 줄 · 관리자 API 로그 ERROR 0. 뒤에 만든 감사 로그 · 로그인 이력 줄을 지우고 띄운 것을 내렸다.
  - **확인하지 못한 것**: 프론트 서버를 거친 흐름(세션이 끝난 브라우저가 몇 줄을 남기는지) · GitHub Actions(조직에서 막혀 있다).
  - **알게 된 것**: 권한 없이 거절된 쓰기의 줄에는 본문이 실린다(멱등 키 필터가 읽어 둔 것 — 가려서) · 세션 없는 줄에는 없다. 상태 확인으로 `/admin/auth/me`를 세션 없이 부르는 것이 있으면 그 줄도 쌓인다.
  - **남은 것**: 감사 로그 화면 · 로그인 이력 조회.
