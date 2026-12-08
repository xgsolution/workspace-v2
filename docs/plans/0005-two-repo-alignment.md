# 0005 — 2-레포 체제 정렬 (문서 ↔ 실제 구조)

상태: in-progress (문서·개발 환경 완료 · 소스 변경 대기) · 담당: 서버 / 프론트 · 마스터플랜: §04 · §07 · 대체: 0001의 남은 항목, 0004

## 목적 (두 문장)
문서는 3-레포(`xsolution-contract` · `xsolution-api` · `admin-web`)를 전제로 쓰였지만 실제는 `xgs-api-v2` · `admin-frontend-v2` 2-레포이고 계약 레포는 없다. 문서·개발 환경을 실제 구조에 맞추고, 소스를 건드려야 하는 정렬 작업을 여기에 모아 다음 세션이 바로 시작할 수 있게 한다.

## 확인된 현재 상태 (2026-12-08)
- `xgs-api-v2`: 커밋 0개(전 파일 untracked) · Gradle 래퍼 스크립트·jar 없음(`gradle-wrapper.properties`만) · 계약 스펙이 없어 **빌드 불가** · 컨트롤러 15개는 전부 501 스텁 · 서비스·리포지토리 계층 없음 · `persistence`는 Flyway SQL만.
- 스키마: Docker PG16에 V0001~V0013 적용 성공 — **61 테이블** · 트리거 0 · 파티션 569 · `xs_app`의 `asset_log` 권한 = INSERT, SELECT.
- `admin-frontend-v2`: 137 커밋 · 스타터킷 + X-SOLUTION 화면 약 40개 feature(에이전트 · 회원 · 게임사 · 리포트 · 캠페인 · 게시 등) · 전부 Next 내장 목 API(`app/api/**` + `features/*/mock-db.ts`).
- 로컬 도구(이 PC): Docker 29 · Node 26 · pnpm 12.4.2 · **Java 1.8만 설치**(JDK 25 필요) · gradle 없음.

## 결정
- **계약 = 백엔드 Swagger, 프론트가 따른다 (2026-12-08 확정).** 컨트롤러 + DTO가 원천이고 `xgs-api-v2/openapi/*.json` 스냅샷을 커밋한다. 별도 계약 레포 · 손으로 쓴 YAML · `contract-server`(스펙 → 인터페이스 생성)는 폐기. 절차와 규칙은 `docs/api-contract.md`. 잃어버린 W1 스펙(v0.2.0 · 69 오퍼레이션)은 복구하지 않는다 — 설계 근거는 마스터플랜 §03·§04, ERD, 0002/0003의 "계약 변경" 절에 남아 있다.
- 관리자 API 형태(경로 · 페이징 · 금액 · 인증)는 백엔드가 정하고 프론트의 현재 형태(레거시 v1 경로 · page/pageSize · 금액 `number` · Bearer 토큰)는 영역별 Swagger가 나오는 순서대로 feature 단위로 옮긴다. 금액·시각 규칙도 그때 함께 옮긴다.
- **확인 필요 — 관리자 API의 구체 형태.** 원 설계는 커서 페이징 · 세션 쿠키 + TOTP + CSRF · BFF였다. 프론트는 page/pageSize 표와 Bearer 토큰으로 이미 화면 40개를 지었다. 원장·금액 규칙(십진 문자열 · UTC · 멱등 키)은 그대로 두되, **페이징 방식과 인증 방식**은 첫 시그니처 PR(인증 · 에이전트 목록) 전에 정한다. 대용량 목록(게임 거래 · 자산 로그)은 커서가 필요하고 소규모 목록은 page 방식이어도 무방하다.
- 프론트 화면 범위가 원 스펙보다 넓다(게시 · 문의 · 쪽지 · 캠페인 · 리포트 등). 백엔드는 프론트 feature의 `schema.ts`를 요구사항으로 읽고 DTO를 설계한다.
- 마스터플랜 §04(계약 전략) · §07(저장소) · D09는 이 결정으로 대체된다. 0004는 다른 코드베이스(`admin-web` 203 파일, 이 워크스페이스에 없음)를 기술하므로 **대체됨**으로 표시했다.

## 이번 세션에서 한 것 (소스 변경 없음)
- [x] 워크스페이스: `CLAUDE.md` · `README.md` · `repos.txt` · `.gitignore` · `scripts/setup.sh` · `docs/api-contract.md` · `docs/github-projects.md` · 계획서 README/템플릿 · 이슈/PR 템플릿을 2-레포 이름으로. `docs/reference/w1-status.md` 삭제(살아 있는 항목은 아래로 이관). `.claude/settings.json` 추가.
- [x] `xgs-api-v2`: `CLAUDE.md` · `README.md` 갱신 · `compose.yaml` + `docker/postgres/init/` + `.env.example`(PG16 · Redis7 · Flyway 컨테이너) · `.claude/settings.json` · PR 템플릿.
- [x] `admin-frontend-v2`: `CLAUDE.md` 신규(기존 `AGENTS.md`를 import) · `.claude/settings.json`.

## 계약 — Swagger 기준으로 전환 (xgs-api-v2 소스 변경 — 승인 후)
- [ ] springdoc-openapi 도입(Spring Boot 4.1 지원 버전 확인) · 앱별 문서 `admin-api` / `agent-api` · Swagger UI는 local/dev 프로파일만.
- [ ] 스냅샷 추출 태스크 → `openapi/admin-api.json` · `openapi/agent-api.json` 커밋 · CI에서 재생성 후 `git diff --exit-code openapi/`.
- [ ] 스펙 규칙 테스트(스냅샷을 읽는다): 금액 `type: string` · 시각 `date-time` · 쓰기 오퍼레이션의 `X-Idempotency-Key` · 관리자 오퍼레이션의 `x-permission` · `operationId` 고유 · 공통 오류 스키마. `ContractConformanceTest`를 대체한다.
- [ ] `contract-server` 모듈 제거: `settings.gradle.kts` include · `web-common`의 `api(project(":contract-server"))` · openapi-generator 플러그인 · `gradle.properties`의 `contractVersion` · 컨트롤러 스텁 15개의 `implements *Api`(→ 직접 매핑 + DTO로 다시 쓴다).
- [ ] `.github/CODEOWNERS`: `/openapi/` 리뷰어에 프론트 담당. 에이전트 API 파괴적 변경 검사(oasdiff 등) CI 단계.
- [ ] 페이징·인증 방식 결정(위 "확인 필요") → 첫 시그니처 PR: 인증 · 내 정보/권한 · 에이전트 목록.

## 서버 — xgs-api-v2 (소스 변경 — 승인 후)
- [ ] JDK 25 설치 · `gradle wrapper --gradle-version 9.1.0` → `gradlew` · `gradlew.bat` · `gradle/wrapper/gradle-wrapper.jar` 커밋. (JDK 없이: `docker run --rm -v "$PWD":/w -w /w gradle:9.1.0-jdk25 gradle wrapper`)
- [ ] `settings.gradle.kts`: `rootProject.name = "xgs-api-v2"` · `xsolution-contract` GitHub Packages 저장소 블록 제거.
- [ ] `.github/workflows/ci.yml`: 계약 체크아웃 단계 · `CONTRACT_REF` · `-PcontractPath` 제거, `./gradlew build`만.
- [ ] **테이블 수 60 → 61**: `ci.yml`의 `grep -qx 60` 두 곳 · `MigrationIT`의 `assertEquals(60, …)` · README의 "60 테이블". 실제 스키마와 ERD는 61이다(0003에서 월렛 테이블이 늘었는데 검사 값이 따라가지 않았다).
- [ ] **공유 도메인 모듈 `domain` 추가** — 모델(record) · 리포지토리(JDBC) · 서비스 · Redis 잔액 연산. 의존: `common` ← `domain` ← 앱 4개. `web-common`은 웹 관심사(필터 · 오류 · 감사)만 유지하고 `domain`에 의존하지 않는다. 앱 모듈에는 컨트롤러 · 인증(`security/`) · 앱 고유 배선만 둔다. ArchUnit 규칙 추가: `..api..`(컨트롤러)는 리포지토리를 직접 부르지 않는다 · `domain`은 `jakarta.servlet`/Spring MVC에 의존하지 않는다.
- [ ] 로컬 프로파일: 각 앱 `application-local.yml`(또는 `.env` 로딩) — 지금은 `XS_DB_PASSWORD` 기본값이 빈 문자열이라 환경 변수 없이는 로컬 PG에 붙지 못한다.
- [ ] 마이그레이션 실행 계정 확인: `app-worker`는 `XS_FLYWAY=true` + `XS_DB_USER=xs_app`가 기본이다. 앱 계정으로 마이그레이션하면 테이블 소유자가 `xs_app`이 되어 V0013의 REVOKE(append-only)가 무력해진다 → 소유자 계정(`xs_owner`) 분리. 로컬은 이미 `docker compose run --rm migrate`가 소유자 계정으로 돈다.
- [ ] 첫 빌드에서 맞출 이름: Boot 4.1 autoconfigure 제외 클래스(`application-test.yml`) · openapi-generator 7.15의 `useTags` 인터페이스 이름 ↔ 컨트롤러 import.
- [ ] 첫 커밋 · push(`origin/main`은 [gone] 상태).

## 프론트 — admin-frontend-v2 (소스 변경 — 승인 후)
- [ ] `package.json` name `admin-starter` → `admin-frontend-v2` · README 첫머리를 프로젝트 소개로(단, `readme.test.ts`가 README 내용을 검사하므로 함께 본다).
- [ ] 타입 생성 도입: `openapi-typescript`로 `../xgs-api-v2/openapi/admin-api.json` → 생성 타입 커밋 · CI drift 검사(백엔드 레포를 고정 SHA로 체크아웃) · `.prettierignore`에 생성물 추가.
- [ ] feature별 이전 순서를 별도 계획서로(Swagger가 나오는 영역 순). 바꾸는 층: `features/*/{schema,api,list-params,mock-db}.ts` · `lib/api-client.ts` · `lib/server-api.ts` · `lib/auth.ts`.
- [ ] 기존 `features/api-docs`(Swagger UI 뷰어, 지금은 `openapi-sample.json`)를 `agent-api.json` 스냅샷에 연결할지 결정 — 에이전트에게 보여 주는 API 문서 화면이다.
- [ ] 스타터킷 예제(users · board · codes · inquiries · messages · stats · roles · site · settings)의 유지/삭제 결정.

## W1 현황 문서에서 이관한 확인 항목
- 감사 로그는 현재 구조화 로그(`LoggingAuditWriter`)로만 남는다. JDBC 기록은 미구현.
- `game_transaction.balance_before/after`는 nullable(심리스 콜백 실패·재시도 중 NULL → 성공 시 채움).
- `sports_bet` · `sports_settlement_change`에 unique용 `provider_code` 복제 컬럼 · `login_history.logged_at` 이름 — ERD 반영 여부 확인.

## 통합 검증 (상위 폴더)
- [ ] 마스터플랜 §04 · §07 · D09와 0002/0003의 "계약 변경"·"프론트" 절을 Swagger 기준으로 갱신
- [ ] `xgs-api-v2` 첫 빌드 통과 + `admin-frontend-v2` CI 통과 상태에서 DTO에 필드 하나 추가 → 스냅샷 drift가 서버 CI에서, 타입 drift가 프론트 CI에서 걸리는지(W1 게이트의 2-레포판)

## 세션 로그
- 2026-12-08 workspace — 전체 구조 재분석. 문서·CLAUDE.md·Docker 로컬 환경 정리(소스 무변경). 로컬 PG16에 마이그레이션 13개 적용 확인(61 테이블). 다음: Q1–Q3 답 → 계약 스펙 복구 → 서버 래퍼·빌드 정렬.
- 2026-12-08 workspace — 결정: 계약 = 백엔드 Swagger(코드 우선 + 커밋된 스냅샷), 프론트가 따른다. `docs/api-contract.md` · CLAUDE.md 셋 · 템플릿 갱신. 다음: 페이징·인증 방식 확정 → JDK 25·래퍼 → springdoc 도입·`contract-server` 제거 → 첫 시그니처 PR.
