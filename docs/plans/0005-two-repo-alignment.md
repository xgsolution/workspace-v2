# 0005 — 2-레포 체제 정렬 (문서 ↔ 실제 구조)

상태: in-progress (문서·개발 환경·결정 완료 · 백엔드 첫 빌드와 세션 로그인 연동 완료 · 화면 이전은 대기) · 담당: 서버 / 프론트 · 마스터플랜: §04 · §07 · 대체: 0001의 남은 항목, 0004

## 목적 (두 문장)
문서는 3-레포(`xsolution-contract` · `xsolution-api` · `admin-web`)를 전제로 쓰였지만 실제는 `xgs-api-v2` · `admin-frontend-v2` 2-레포이고 계약 레포는 없다. 문서·개발 환경을 실제 구조에 맞추고, 소스를 건드려야 하는 정렬 작업을 여기에 모아 다음 세션이 바로 시작할 수 있게 한다.

## 확인된 현재 상태 (2026-12-08)
- `xgs-api-v2`: 커밋 0개(전 파일 untracked) · **`./gradlew build` 통과**(Docker `gradle:9.1.0-jdk25`로 확인) · 8모듈(`common` · `persistence` · `domain` · `web-common` · 앱 4) · 구현된 것은 관리자 세션 로그인과 에이전트 목록 · 나머지 컨트롤러 13개는 빈 자리 표시자 · `openapi/admin-api.json`(4 오퍼레이션) · `agent-api.json`(비어 있음).
- 스키마: Docker PG16에 V0001~V0013 적용 성공 — **61 테이블** · 트리거 0 · 파티션 569 · `xs_app`의 `asset_log` 권한 = INSERT, SELECT.
- `admin-frontend-v2`: 137 커밋 + 미커밋 변경 · 스타터킷 + X-SOLUTION 화면 약 40개 feature · 화면 데이터는 전부 Next 내장 목 API(`app/api/**` + `features/*/mock-db.ts`) · **로그인과 `/api` 프록시는 백엔드에 연결됨**(`API_BASE_URL` 설정 시).
- 로컬 도구(이 PC): Docker 29 · Node 26 · pnpm 12.4.2 · **Java 1.8만 설치**(JDK 25 필요) · gradle 없음.

## 결정
- **계약 = 백엔드 Swagger, 프론트가 따른다 (2026-12-08 확정).** 컨트롤러 + DTO가 원천이고 `xgs-api-v2/openapi/*.json` 스냅샷을 커밋한다. 별도 계약 레포 · 손으로 쓴 YAML · `contract-server`(스펙 → 인터페이스 생성)는 폐기. 절차와 규칙은 `docs/api-contract.md`. 잃어버린 W1 스펙(v0.2.0 · 69 오퍼레이션)은 복구하지 않는다 — 설계 근거는 마스터플랜 §03·§04, ERD, 0002/0003의 "계약 변경" 절에 남아 있다.
- 금액(십진 문자열) · 시각(UTC) · 경로는 백엔드가 정하고, 프론트의 현재 형태(레거시 v1 경로 · 금액 `number` · 로컬 타임존)는 영역별 Swagger가 나오는 순서대로 feature 단위로 옮긴다. 페이징은 아래대로 프론트 현재 방식을 백엔드가 받아들인다.
- **관리자 인증 = 세션 로그인(쿠키), Bearer 토큰 없음 (2026-12-08 확정 — 같은 날의 "세션 토큰을 Bearer로" 안을 대체).** `POST /admin/auth/login`(`loginId` · 비밀번호) → 본문 `{ user }` + 쿠키 `XS_SESSION`(Spring Session · Redis · 프로세스 2개 공유 · 로그아웃 시 즉시 폐기). 세션 쿠키는 **프론트 서버(Next.js)만** 갖는다 — Auth.js JWT의 서버 전용 클레임에 두고 브라우저에는 내보내지 않는다. 브라우저는 같은 오리진 `/api/...`만 부르고 프론트의 프록시가 쿠키를 붙여 넘긴다(CSRF는 프록시의 `Origin` 검사). 401 = 세션 끝 → 로그아웃, 403 + `10003` = 권한 부족. TOTP는 넣지 않았다(필요해지면 `/auth/login` 뒤에 단계를 추가). 상세는 `docs/api-contract.md`.
- **페이징 (2026-12-08 확정).** 기본은 page 방식 — 요청 `page`·`pageSize`, 응답 `{ items, total, page, pageSize }`(프론트 현재 형태). **대용량 목록만 커서** — 게임 거래 · 라운드 · 자산 로그 · 콜백 로그 · 에이전트 로그: 요청 `cursor`·`limit` + 기간 필수, 응답 `{ items, nextCursor }`, `total` 없음(일 파티션 2,000만 건/일에서 count와 깊은 offset은 불가). 어느 목록이 커서인지는 시그니처 PR에서 DTO 타입(`PageResponse<T>` / `CursorResponse<T>`)으로 드러낸다.
- 프론트 화면 범위가 원 스펙보다 넓다(게시 · 문의 · 쪽지 · 캠페인 · 리포트 등). 백엔드는 프론트 feature의 `schema.ts`를 요구사항으로 읽고 DTO를 설계한다.
- 마스터플랜 §04(계약 전략) · §07(저장소) · D09는 이 결정으로 대체된다. 0004는 다른 코드베이스(`admin-web` 203 파일, 이 워크스페이스에 없음)를 기술하므로 **대체됨**으로 표시했다.

## 문서·개발 환경 (완료)
- [x] 워크스페이스: `CLAUDE.md` · `README.md` · `repos.txt` · `.gitignore` · `scripts/setup.sh` · `docs/api-contract.md` · `docs/github-projects.md` · 계획서 README/템플릿 · 이슈/PR 템플릿을 2-레포 이름으로. `docs/reference/w1-status.md` 삭제(살아 있는 항목은 아래로 이관). `.claude/settings.json` 추가.
- [x] `xgs-api-v2`: `CLAUDE.md` · `README.md` 갱신 · `compose.yaml` + `docker/postgres/init/` + `.env.example`(PG16 · Redis7 · Flyway 컨테이너) · `.claude/settings.json` · PR 템플릿.
- [x] `admin-frontend-v2`: `CLAUDE.md` 신규(기존 `AGENTS.md`를 import) · `.claude/settings.json`.

## 계약 — Swagger 기준으로 전환 (xgs-api-v2)
- [x] springdoc-openapi 3.2.1 도입 · 앱별 문서 `admin-api` / `agent-api` · 문서·UI는 `XS_API_DOCS=true`일 때만(운영 기본 꺼짐).
- [x] 스냅샷 `openapi/admin-api.json` · `openapi/agent-api.json` · 갱신 `./gradlew updateOpenApi` · 불일치는 `ContractConformanceTest`가 빌드에서 잡는다(별도 CI 단계 없이 `./gradlew build`).
- [x] 문서 규칙 테스트: 금액 `type: string` · 쓰기 오퍼레이션의 `X-Idempotency-Key` · 관리자 오퍼레이션의 `x-permission` · `operationId` 고유 · 공통 오류 스키마 `ErrorResponse`.
- [x] **스키마의 `required` · null 표기** — record DTO에서 `@Nullable`이 아닌 구성요소는 `required`, `@Nullable`은 타입에 `null`(`NullnessSchemaConverter`). 생성될 프론트 타입은 `field: T` / `field?: T | null`. 계약 테스트가 "required도 아니고 null 허용도 아닌 속성"을 잡는다.
- [ ] 문서 규칙에 추가: 시각 `date-time` 형식 검사.
- [x] `contract-server` 모듈을 빌드에서 제거(`settings.gradle.kts` · 플러그인 · 의존성 · 컨트롤러의 `implements *Api`).
- [x] `xgs-api-v2/contract-server/` 폴더 삭제 — 레포에는 올리지 않았고(첫 커밋에서 제외), 작업 PC에 남아 있던 폴더도 지웠다(2026-12-08).
- [ ] `.github/CODEOWNERS`: `/openapi/` 리뷰어에 프론트 담당. 에이전트 API 파괴적 변경 검사(oasdiff 등) CI 단계.
- [x] `app-admin-api/security`: 세션 로그인(`SecurityConfig` · `SessionAdmin` · `PermissionInterceptor`) — Spring Session Redis · 쿠키 `XS_SESSION` · CSRF 꺼짐(쿠키가 브라우저에 가지 않으므로) · 401/403 JSON.
- [ ] 로그인 실패 횟수 제한 · 고정 IP 대역 제한(`admin_ip_allowlist`) · 계정 잠금 — 아직 없다. 운영 전 필수.
- [x] 첫 엔드포인트(구현 포함): `POST /admin/auth/login` · `POST /admin/auth/logout` · `GET /admin/auth/me` · `GET /admin/agents`(page 방식 · `AGENT_READ`) · 공통 DTO `PageResponse<T>` / `CursorResponse<T>` / `ErrorResponse`.
- [x] **첫 시그니처 PR — 에이전트 상세(2026-12-09 머지, xgs-api-v2 PR #2).** `GET /admin/agents/{agentId}`(`getAgent` · `AGENT_READ`) + DTO `AgentDetail`(목록의 행 + 정지 사유·시각 · 상위 에이전트 이름 · 월렛 마스터 이름 · 직속 하부 수 · 수정 시각). 본문은 501이다. 501을 내는 공통 수단 `NotImplementedException`(`web-common/error`, 501 + `10000`)을 함께 넣었다. 스냅샷 오퍼레이션 4 → 5.
- [x] 에이전트 상세 **구현(2026-12-09 머지, xgs-api-v2 PR #3).** `AgentRepository.findProfile`(쿼리 한 번 — 상위 이름 · 월렛 마스터 이름 · 직속 하부 수, 새 인덱스 없음) → 서비스가 `Optional`로 돌려줌 → 컨트롤러가 DTO로 변환. 없는 에이전트는 `NotFoundException`(`common/error`)으로 404 + `10005`. 정지 사유·시각은 상태가 `SUSPENDED`일 때만 싣는다(해제 뒤 테이블에 남은 값은 내보내지 않는다). 스냅샷은 바뀌지 않았다.
- [x] **에이전트 계층 시그니처(2026-12-09 머지, xgs-api-v2 PR #4).** 오퍼레이션 둘, 둘 다 `AGENT_READ`. ① `GET /admin/agents/tree`(`listAgentTree`) — 트리를 한 단계씩 준다. `parentAgentId`가 없으면 최상위, 있으면 그 에이전트의 직속 하부. page 방식 · 에이전트 ID 오름차순 · 마디 `AgentTreeNode`(ID · 상위 ID · 단계 · 이름 · 모드 · 상태 · 직속 하부 수). 없는 `parentAgentId`는 빈 목록이다. ② `GET /admin/agents/{agentId}/ancestors`(`listAgentAncestors`) — 최상위부터 직속 상위까지의 경로 `{ items: [{ agentId, name, tier }] }`. 자기 자신은 없고, 없는 에이전트는 404 + `10005`. 시그니처 PR의 본문은 둘 다 501이었고 세션 · 권한 · 입력 검증은 그때부터 걸렸다(`AgentHierarchyApiTest`). 스냅샷 오퍼레이션 5 → 7.
- [x] 에이전트 계층 **구현(2026-12-09 머지, xgs-api-v2 PR #5).** `AgentRepository.findTreeLevel`(최상위 또는 직속 하부 + 마디별 직속 하부 수 · `agent_id` 오름차순 · count + offset) · `findAncestors`(재귀 CTE 한 번 — 자기 자신부터 올라가 마지막 행을 뺀다. 결과가 비면 없는 에이전트라 존재 확인 쿼리가 따로 없다) → 서비스 → 컨트롤러가 DTO로 변환, 없는 에이전트는 404 + `10005`. 트리를 지키는 것이 앱 규칙뿐이라(DB 트리거 0) 상위 경로는 10걸음에서 끊는다 — 순환이 생기면 틀린 경로가 나오지만 쿼리는 끝난다. 새 인덱스 없음(`agent_parent_ix`가 `IS NULL`도 탄다 — 실행 계획으로 확인 · 상위 경로는 PK). 스냅샷은 바뀌지 않았다. **지금 501인 오퍼레이션은 없다.**
- [ ] 에이전트 계층에서 남은 확인 — 최상위 에이전트가 아주 많아지면 `/tree`의 첫 단계가 `parent_agent_id IS NULL`인 행 전부를 세고 정렬한다(지금 규모에서는 인덱스를 더하지 않았다). 시드가 2단계뿐이라 깊은 경로와 순환은 API 호출이 아니라 되돌리는 트랜잭션의 SQL로만 봤다.
- [ ] **정할 것 — 에이전트 계층의 형태.** PR #4는 프론트 리뷰 없이 머지됐고, PR에 적은 다음 항목이 정해지지 않은 채 설계안대로 들어갔다. 구현(PR #5)도 시그니처 그대로 따랐다. 프론트의 계층 화면(admin-frontend-v2 PR #81)도 확정 없이 시그니처 그대로 만들었다. 바꾸면 스냅샷 · `AgentRepository`의 두 메서드 · DTO와 프론트 `features/agent-list`의 `api.ts` · `queries.ts` · 컴포넌트 둘(`agent-tree-view.tsx` · `agent-detail-view.tsx`)이 함께 바뀐다. (가) 트리 전용 오퍼레이션을 새로 둔 것 — 대안은 `listAgents`에 "최상위만" 조건과 행별 직속 하부 수를 더하는 것. (나) 하위 전체가 아니라 한 단계씩 주는 것. (다) 상위 경로를 `AgentDetail`에 넣지 않고 따로 둔 것과 마디의 필드(`agentId` · `name` · `tier`뿐). (라) 정렬 — 트리는 ID 오름차순(목록은 최신순). (마) 없는 `parentAgentId`를 404가 아니라 빈 목록으로 본 것.
- [ ] 에이전트 상세 · 계층의 SQL을 도는 자동 테스트가 없다 — 앱 테스트는 DB 없이 뜨고(서비스가 목), 조회는 로컬 DB에 붙여 손으로 확인했다. 시드에 월렛 마스터가 없어 `walletMasterName`은 되돌리는 트랜잭션으로만 봤다. 리포지토리 통합 테스트(Testcontainers)를 둘지는 `MigrationIT` 실행 환경과 함께 정한다.
- [x] **월렛 조회 시그니처(2026-12-09 머지, xgs-api-v2 PR #6).** 오퍼레이션 둘, 둘 다 `WALLET_READ`, 쓰기는 없다. ① `GET /admin/wallets`(`listWalletMasters`) — 월렛 마스터 목록. page 방식 · 최신 생성 순 · 조건은 이름 · 상태 · 모드 · 소유자 에이전트. 행 `WalletMasterSummary`(마스터 ID · 이름 · 소유자 에이전트 ID · 이름 · 모드 · 상태 · 소속 에이전트 수 · 그룹 수 · 생성 시각). ② `GET /admin/wallets/{masterId}`(`getWalletMaster`) — 마스터 한 건과 그 아래 층 전부 `WalletMasterDetail`: 그룹(`WalletGroupDetail` — 요율 · 기본 그룹 여부 · 게임사 할당 `WalletGroupProvider` · 통화별 잔액 `WalletCurrencyBalance`)과 통화별 여신 정책(`WalletCredit`). 교체된 그룹은 싣지 않고, 없는 마스터는 404 + `10005`. **금액과 요율은 십진 문자열이다**(공통 규칙을 따른 첫 API). 본문은 둘 다 501이고(**지금 501인 오퍼레이션은 이 둘이다**) 세션 · 권한 · 입력 검증은 걸린다(`WalletApiTest`). 스냅샷 오퍼레이션 7 → 9. 형태는 0003과 `V0003__agent.sql`의 월렛 5테이블에서 잡았다 — 0003이 말한 옛 계약(7 오퍼레이션 + `/admin/agents/{agentId}/wallet`)은 남아 있지 않다.
- [x] 월렛 조회 **구현(2026-12-09 머지, xgs-api-v2 PR #7).** `domain/wallet`(모델 · `WalletRepository` · `WalletQueryService`). 목록 `search`(최신 생성 순 · page 방식 · 소속 에이전트 수 · 살아 있는 그룹 수)와 한 건 `findProfile`(마스터 → 그룹[기본 그룹 먼저] → 게임사 할당 · 통화 잔액, 여신 정책 — 쿼리 다섯 번이라 서비스가 `REPEATABLE_READ` 읽기 전용 트랜잭션 하나에서 읽는다. `domain`의 첫 `@Transactional`). 교체된 그룹과 거기 딸린 행은 싣지 않는다. 새 인덱스 없음(기존 `agent_wallet_master_ix` · `wallet_group_master_ix` · UK · PK). **501인 오퍼레이션은 다시 없다.** 함께 들어간 것: `domain/jdbc/Rows`(`AgentRepository`의 LIKE 이스케이프 · null 컬럼 도우미를 옮겨 공용으로) · 개발용 시드(가짜 게임사 3 · 마스터 2 · 그룹 3[하나는 교체된 그룹] · 통화 4[음수 잔액 하나] · 여신 2 — 잔액은 직접 넣은 값이라 `asset_log`가 없다).
- [ ] **확인할 것 — 금액 · 요율의 문자열 표현.** 구현 PR(#7)이 금액과 요율을 `Money.toWire()` 규칙대로 **뒤쪽 0을 뗀** 십진 문자열로 낸다(`"1250000.5"` · `"-350000"` · 요율 `"0.1"`). 시그니처(#6)는 "소수 8자리", 예시 `1250000.00000000`이었으므로 스냅샷의 설명 · 예시 9줄이 바뀌었다(타입은 그대로). 리뷰 없이 머지됐다 — 고정 자릿수가 낫다면 DTO의 변환 세 곳(`WalletCurrencyBalance.of` · `WalletCredit.wire` · `WalletGroupDetail.plain`)만 바꾸면 된다. 이후 금액을 싣는 API(충전 · 거래 · 정산)가 모두 이 표현을 따르게 되므로 프론트 월렛 화면 전에 확정한다.
- [ ] 월렛 조회에서 남은 것 — 큰 데이터에서의 실행 계획을 보지 못했다(시드가 몇 행뿐). 이름 부분 일치는 `wallet_master` 순차 탐색이다(마스터는 에이전트 수를 넘지 않는다). 소속 에이전트 수의 "소유자 포함"은 소유자의 `agent.wallet_master_id`가 자기 마스터라는 앱 규칙에 기대는데, 그 규칙을 지키는 쓰기 API가 아직 없다. 리포지토리 SQL의 자동 테스트가 없다(조립만 단위 테스트 · SQL은 로컬 DB에서 수동 확인) — 에이전트 조회와 같은 상태다.
- [ ] **정할 것 — 월렛 조회의 형태.** PR #6도 프론트 리뷰 없이 머지됐고, PR에 적은 다음 항목이 정해지지 않은 채 설계안대로 들어갔고, **구현(PR #7)도 확정 없이 그 형태를 따랐다.** 프론트 월렛 화면 전에 확정한다(바꾸면 스냅샷과 구현이 함께 바뀐다). (가) 상세 하나에 그룹 · 게임사 · 통화 · 여신을 모두 싣는 것 — 대안은 하위 오퍼레이션으로 나누기. (나) 소속 에이전트 목록이 없다(수만 준다) — 필요하면 `GET /admin/wallets/{masterId}/agents`를 새로 두거나 `listAgents`에 `walletMasterId` 조건을 더한다(뒤쪽은 권한이 `AGENT_READ`). (다) `/admin/agents/{agentId}/wallet`을 두지 않았다 — `AgentDetail.walletMasterId`로 `getWalletMaster`를 부른다. (라) 목록에 잔액 · 노출액이 없다. (마) 잔액의 출처는 DB(`wallet_currency.balance`) — Redis 값(`wal:{id}`)과 순간적으로 다를 수 있다. (바) **`WALLET_READ`를 가진 역할이 시드에서 `SUPER`뿐이다** — `OPERATOR` · `VIEWER`가 월렛을 봐야 하면 권한 시드를 고치는 마이그레이션이 필요하다. (사) 불리언 이름 `defaultGroup`과 스키마 이름들.
- [ ] **정할 것 — "리소스 없음"의 오류 코드.** `getAgent`의 스펙은 없는 에이전트를 `404` + `10005`(Not allowed value)로 적었다. 오류 코드 체계에 "없음"이 회원용 `10001`뿐이라 가장 가까운 코드를 고른 것이고, 프론트 리뷰 없이 머지됐으며 구현도 그대로 따랐다. `listAgentAncestors`(PR #4)와 `getWalletMaster`(PR #6)의 스펙도 같은 방식을 따랐다 — "다음 상세 조회 시그니처 PR 전에 확정"하려던 것을 확정 없이 넘겼다. 이후의 상세 조회(충전 등)도 `NotFoundException`을 쓰게 되므로 더 늘기 전에 확정한다 — 바꿀 곳은 그 클래스 한 곳과 컨트롤러의 404 설명 세 곳(스냅샷)이다. `AgentDetail`에 API 자격(키 · 콜백 URL · 허용 IP)과 월렛 잔액 · 여신을 싣지 않은 것도 같이 확인한다(권한이 달라 별도 오퍼레이션으로 본다).

## 서버 — xgs-api-v2
- [x] Gradle 래퍼 9.1.0 생성(`gradlew` · `gradlew.bat` · wrapper jar) — 이 PC에는 JDK 25가 없어 Docker(`gradle:9.1.0-jdk25`)로 만들고 빌드했다.
- [x] `settings.gradle.kts`: `rootProject.name = "xgs-api-v2"` · 계약 저장소 블록 제거.
- [x] `.github/workflows/ci.yml`: 계약 체크아웃 · `CONTRACT_REF` · `-PcontractPath` 제거, `./gradlew build`만. (실제 GitHub Actions에서는 아직 돌려 보지 않았다.)
- [x] 테이블 수 60 → 61(`ci.yml` · `MigrationIT` · README). `SchemaRulesTest`의 오탐(문자열 값 `'REAL'`을 타입으로 읽음)도 고쳤다.
- [x] **공유 도메인 모듈 `domain`** — `paging` · `admin`(로그인 검증) · `agent`(조회). 의존: `common` ← `domain` ← 앱 4개. ArchUnit: 컨트롤러는 리포지토리를 직접 쓰지 않는다 · `domain`은 웹·앱을 모른다.
- [x] 로컬 실행: `bootRun`이 루트 `.env`를 환경 변수로 읽는다. 개발용 시드 `docker/postgres/seed/dev-seed.sql`(관리자 3 · 에이전트 5).
- [ ] `MigrationIT`(Testcontainers, `-PintegrationTests=true`)는 이번에 돌리지 않았다 — Docker 안의 Gradle에서 Docker를 또 띄워야 해서. JDK 25가 있는 환경에서 한 번 확인한다.
- [ ] 감사 로그의 행위자: `PermissionInterceptor`가 `auth.actorType`/`auth.actorId`를 채운다. 로그인·로그아웃 자체의 감사 기록(`login_history`)은 아직 없다.
- [ ] 마이그레이션 실행 계정 확인: `app-worker`는 `XS_FLYWAY=true` + `XS_DB_USER=xs_app`가 기본이다. 앱 계정으로 마이그레이션하면 테이블 소유자가 `xs_app`이 되어 V0013의 REVOKE(append-only)가 무력해진다 → 소유자 계정(`xs_owner`) 분리. 로컬은 이미 `docker compose run --rm migrate`가 소유자 계정으로 돈다.
- [ ] 첫 커밋 · push(`origin/main`은 [gone] 상태).

## 프론트 — admin-frontend-v2
- [x] **세션 로그인 연동.** `accessToken` · Bearer · `NEXT_PUBLIC_API_BASE_URL` 제거. `lib/backend-session.ts`(세션 쿠키 읽기·보관) · `lib/auth.ts`(`{ loginId, password }` 로그인, 서버 전용 클레임 `backendSession`, 로그아웃 시 백엔드 세션 종료) · `lib/api-client.ts`(항상 `/api`, 401 → 로그아웃) · `lib/server-api.ts`(쿠키 전달, 401 → `/auth/expired`) · `proxy.ts` + `app/backend/[...path]`(백엔드 프록시 · 오리진 검사 · 헤더 허용 목록) · 로그인 폼은 이메일 대신 아이디.
- [x] **화면 권한 ↔ 백엔드 권한 코드.** 백엔드 모드의 메뉴와 화면 가드는 백엔드 권한 코드(`x-permission`)를 그대로 쓴다 — `config/backend-screens.ts`(화면 → 코드) · `requireBackendPermission`. 임시 다리(`backendRoleAliases`)는 없앴다. 화면 권한 키(`lib/permissions.ts`)는 목 모드에만 남는다. 역할별 메뉴는 따로 정하지 않는다 — 코드를 가진 화면이 보인다.
- [x] **화면은 API 기능을 따른다(2026-12-08 결정).** 백엔드 모드에서는 백엔드 API가 있는 화면만 열린다(`config/backend-screens.ts` · `proxy.ts`가 나머지를 404 안내로 보냄 · 메뉴에서 감춤). 에이전트 목록은 `GET /admin/agents`의 필드·조건만 쓰는 `features/agent-list`로 새로 만들었다(생성 타입 · UTC 표기 · 페이지 크기 ≤ 100 · 조회 전용). 레거시 형태의 `features/agents`와 목은 지우지 않았고 목 모드에서 그대로 동작한다.
- [ ] 나머지 화면을 백엔드 API가 생기는 순서대로 연다 — 시그니처 PR → `pnpm api:sync` → 생성 타입으로 feature 작성 → `config/backend-screens.ts`에 한 줄. 에이전트 목록의 행 동작(상태 변경 · 포인트 이동 · 하부 생성 · 요율)과 대시보드 · 헤더의 계정 포인트는 백엔드 API가 없어 백엔드 모드에서 빠져 있다(상세 · 계층은 열었다 — 아래).
- [x] 에이전트 상세 시그니처를 받았다(2026-12-09) — `pnpm api:sync`로 사본(출처 커밋 `b50748f`)과 생성 타입에 `getAgent` · `AgentDetail`이 들어왔다. 화면 코드는 바꾸지 않았다.
- [x] **에이전트 상세 화면(2026-12-09 머지, admin-frontend-v2 PR #79).** `/agent/list/{agentId}` — `GET /admin/agents/{agentId}`가 주는 값만 보여 주는 조회 전용 화면이다(`features/agent-list`의 `agent-detail-view.tsx` · 생성 타입 `AgentDetail` · UTC 표기). 목록의 이름 → 상세, 상위 에이전트 → 그 상세, 직속 하부 수 → 목록(`?parentAgentId=`). 정지 사유·일시는 정지 상태일 때만. 없는 에이전트(404)는 따로 안내하고 재시도하지 않으며, 숫자가 아닌 주소는 백엔드에 묻지 않는다. 권한은 목록과 같아 `config/backend-screens.ts`는 바뀌지 않았다(하위 경로가 같은 코드로 열린다). 한 건 조회 화면의 본보기다.
- [ ] 에이전트 상세 화면은 목이 없어 목 모드에서 열리지 않는다(`notFound()`). 목 모드의 동작과 월렛 마스터 이름 표시는 브라우저로 확인하지 않았다(시드에 월렛 마스터가 없다 — 컴포넌트 테스트로만 봤다). 뒤로 가기는 조회 조건을 잃고 목록 첫 화면으로 간다.
- [x] 에이전트 계층 시그니처를 받았다(2026-12-09, admin-frontend-v2 PR #80) — `pnpm api:sync`로 사본(출처 커밋 `4eec20b`)과 생성 타입에 `listAgentTree` · `listAgentAncestors` · `AgentTreeNode` · `AgentAncestors`가 들어왔다. 화면 코드는 바꾸지 않았다.
- [x] **에이전트 계층 화면(2026-12-09 머지, admin-frontend-v2 PR #81).** `/agent/list/tree` — 최상위 에이전트부터 보여 주고, 마디를 펼칠 때 그 직속 하부만 조회한다(`GET /admin/agents/tree` · 한 번에 50건, 더 있으면 "더 보기" · `agent-tree-view.tsx` · 생성 타입 `AgentTreeNode`). 마디는 이름(→ 상세) · ID · 단계 · 모드 · 상태 · 직속 하부 수. 빈 단계와 실패는 그 단계 안에서만 알리고 이미 받은 트리는 둔다. 조회 조건은 없다(API에 없다 — 찾을 때는 목록). 목록 ↔ 계층은 화면 위의 보기 전환(링크)으로 오간다. **메뉴 항목이 아니라 목록의 하위 경로다** — 권한이 목록과 같아 `config/backend-screens.ts`와 메뉴가 바뀌지 않았고, 메뉴에 올리면 목 모드에서 404로 가는 항목이 생긴다. 상세 화면에는 상위 경로를 붙였다(`GET /admin/agents/{agentId}/ancestors` — 제목 위, 최상위부터 · 최상위 에이전트는 묻지 않는다 · 받지 못하면 경로만 그리지 않는다).
- [ ] 에이전트 계층 화면에서 남은 것 — 상세처럼 목이 없어 목 모드에서 열리지 않는다(`notFound()`). 펼친 상태는 화면을 떠나면 사라진다(주소에 담지 않았다). 브라우저 확인에서 펼치기는 페이지 안의 스크립트로 클릭을 일으켜 봤다(자동화 도구의 마우스 클릭이 페이지에 닿지 않았다 — 사람이 한 번 눌러 본다). 시드가 2단계뿐이라 3단계 이상과 "더 보기"는 컴포넌트 테스트로만 봤다.
- [x] 월렛 조회 시그니처를 받았다(2026-12-09, admin-frontend-v2 PR #82) — `pnpm api:sync`로 사본(출처 커밋 `525c8da`)과 생성 타입에 `listWalletMasters` · `getWalletMaster`와 스키마 여섯(`WalletMasterSummary` · `WalletMasterDetail` · `WalletGroupDetail` · `WalletGroupProvider` · `WalletCurrencyBalance` · `WalletCredit`)이 들어왔다. 화면 코드는 바꾸지 않았다.
- [x] 월렛 조회 구현 뒤의 스냅샷을 받았다(2026-12-09, admin-frontend-v2 PR #83) — `pnpm api:sync`(출처 커밋 `44d1e09`). 바뀐 것은 금액 · 요율의 설명과 예시뿐이고 타입은 같다.
- [ ] 월렛 화면(마스터 목록 · 상세) — 백엔드 구현은 머지됐다(PR #7). 형태(위 "정할 것")와 금액 문자열 표현(위 "확인할 것")을 확정한 뒤 연다. 화면을 열면 `config/backend-screens.ts`에 `WALLET_READ` 줄과 메뉴 항목이 필요하다(에이전트와 권한이 달라 하위 경로로 둘 수 없다). 금액이 문자열로 오는 첫 화면이다 — 표시 · 정렬을 `number`로 바꾸지 않는 방법을 이때 정한다.
- [ ] `features/agent-list`에는 목이 없다(백엔드 모드에서만 렌더). 목 모드의 에이전트 목록까지 API 형태로 바꿀지는 `features/agents`를 쓰는 다른 화면(행 동작 다이얼로그 12종 · IP · 계정 등)의 API가 나온 뒤 정한다.
- [ ] `package.json` name `admin-starter` → `admin-frontend-v2` · README 첫머리를 프로젝트 소개로(단, `readme.test.ts`가 README 내용을 검사하므로 함께 본다).
- [x] 타입 생성 도입: `openapi-typescript` · `pnpm api:sync`(백엔드 스냅샷 사본 `openapi/admin-api.json` + 출처 커밋 `openapi/source.json`) → `types/api/admin-api.d.ts` 커밋 · `scripts/api-types.test.ts`가 사본과 생성 타입의 어긋남을 잡는다 · 생성물은 `.prettierignore` · eslint 제외. 계획과 달라진 점: 백엔드 레포가 비공개라 CI에서 고정 SHA로 체크아웃하지 않고 사본을 커밋한다.
- [ ] 사본이 백엔드 최신 스냅샷보다 뒤처지는 것은 자동으로 잡지 않는다. 필요해지면 CI에 백엔드 읽기 권한(배포 키)을 주고 비교 단계를 더한다.
- [ ] 백엔드 응답의 미디어 타입이 스펙에 `*/*`로 나온다(컨트롤러에 `produces` 없음). 타입에는 영향이 없지만 `openapi-fetch` 같은 타입 기반 클라이언트를 쓰려면 `application/json`으로 고쳐야 한다.
- [ ] feature별 이전 순서를 별도 계획서로(Swagger가 나오는 영역 순). 바꾸는 층: `features/*/{schema,api,list-params,mock-db}.ts` · (`lib/api-client.ts` · `lib/server-api.ts` · `lib/auth.ts`의 인증·주소 처리는 끝났다).
- [ ] 기존 `features/api-docs`(Swagger UI 뷰어, 지금은 `openapi-sample.json`)를 `agent-api.json` 스냅샷에 연결할지 결정 — 에이전트에게 보여 주는 API 문서 화면이다.
- [ ] 스타터킷 예제(users · board · codes · inquiries · messages · stats · roles · site · settings)의 유지/삭제 결정.

## W1 현황 문서에서 이관한 확인 항목
- 감사 로그는 현재 구조화 로그(`LoggingAuditWriter`)로만 남는다. JDBC 기록은 미구현.
- `game_transaction.balance_before/after`는 nullable(심리스 콜백 실패·재시도 중 NULL → 성공 시 채움).
- `sports_bet` · `sports_settlement_change`에 unique용 `provider_code` 복제 컬럼 · `login_history.logged_at` 이름 — ERD 반영 여부 확인.

## 통합 검증 (상위 폴더)
- [ ] 마스터플랜 §04 · §07 · D09와 0002/0003의 "계약 변경"·"프론트" 절을 Swagger 기준으로 갱신
- [x] 로컬 끝에서 끝까지(2026-12-08): 프론트 로그인 → 백엔드 세션 생성(Redis `xs:admin:session:*`) → `/api/agents`가 프록시를 거쳐 백엔드 응답 → 교차 출처 쓰기 403 → 로그아웃 시 백엔드 세션 삭제 → 세션 만료 시 401. 브라우저가 받는 세션 값에 백엔드 세션 ID 없음.
- [ ] 브라우저로 직접 클릭해 보는 확인(로그인 화면 · 만료 후 리다이렉트)은 하지 않았다 — 위는 HTTP 호출로 확인했다.
- [ ] `xgs-api-v2` 첫 빌드 통과 + `admin-frontend-v2` CI 통과 상태에서 DTO에 필드 하나 추가 → 스냅샷 drift가 서버 CI에서, 타입 drift가 프론트 CI에서 걸리는지(W1 게이트의 2-레포판)

## 세션 로그
- 2026-12-08 workspace — 전체 구조 재분석. 문서·CLAUDE.md·Docker 로컬 환경 정리(소스 무변경). 로컬 PG16에 마이그레이션 13개 적용 확인(61 테이블). 다음: Q1–Q3 답 → 계약 스펙 복구 → 서버 래퍼·빌드 정렬.
- 2026-12-08 workspace — 결정: 계약 = 백엔드 Swagger(코드 우선 + 커밋된 스냅샷), 프론트가 따른다. `docs/api-contract.md` · CLAUDE.md 셋 · 템플릿 갱신. 다음: 페이징·인증 방식 확정 → JDK 25·래퍼 → springdoc 도입·`contract-server` 제거 → 첫 시그니처 PR.
- 2026-12-08 workspace — 결정: 관리자 인증 = 세션 로그인 + Bearer 세션 토큰(프론트 현재 방식), 페이징 = page 기본 · 대용량만 커서. 워크스페이스는 `xgsolution/workspace-v2` git 레포가 됐다. 결정 대기 항목 없음 — 다음은 소스 변경(JDK 25·래퍼 → springdoc·`contract-server` 제거 → 첫 시그니처 PR).
- 2026-12-08 workspace — 결정 변경: 세션 로그인이면 Bearer가 필요 없다 → **쿠키 세션, 토큰 없음**. 소스 변경 실행: 백엔드 래퍼 · `contract-server` 빌드 제외 · springdoc + 스냅샷 + 계약 테스트 · `domain` 모듈 · 세션 로그인 + 에이전트 목록 구현, 프론트 세션 로그인 연동. 검증: 백엔드 `gradle build` 통과(Docker JDK 25), 프론트 format · typecheck · lint · test(1,540) · build 통과, 로컬 끝에서 끝까지 확인. 다음: `required` 표기 → 프론트 타입 생성 → 화면 권한 정렬 → 영역별 시그니처 PR.
- 2026-12-08 workspace — 커밋·푸시: `xgs-api-v2`는 첫 커밋을 `main`에(`contract-server/` 제외), `admin-frontend-v2`는 브랜치 `feat/session-login`, 워크스페이스는 브랜치 `docs/session-login-alignment`. 프론트·워크스페이스는 PR로 `main`에 합친다.
- 2026-12-08 admin-frontend-v2 — 결정: 화면은 API 기능을 기준으로 한다. 백엔드 모드에서 API 없는 화면·메뉴·행 동작을 감추고(코드·목은 유지), 에이전트 목록을 `GET /admin/agents` 형태로 새로 만들었다(`features/agent-list`). 로컬에서 백엔드(Docker) + 프론트 백엔드 모드로 로그인 → 에이전트 목록 · 조건 조회 · API 없는 화면 404를 브라우저로 확인. 브랜치 `feat/backend-mode-screens`(미커밋). 다음: 에이전트 상세/계층 · 월렛 조회 시그니처 PR.
- 2026-12-09 xgs-api-v2 · admin-frontend-v2 — 위 화면 정렬은 머지됐다(프론트 PR #77 · 워크스페이스 PR #5). 첫 시그니처 PR(에이전트 상세 `getAgent`, xgs-api-v2 PR #2)을 머지했고 프론트에서 `pnpm api:sync`로 사본과 타입을 받았다(프론트 PR #78). 다음: "리소스 없음" 오류 코드 확정 → 에이전트 상세 구현 → 상세 화면 열기 · 에이전트 계층 · 월렛 조회 시그니처 PR.
- 2026-12-09 xgs-api-v2 — 에이전트 상세를 구현해 머지했다(PR #3 · 스냅샷 변경 없음). "리소스 없음"은 확정 없이 스펙대로 404 + `10005`(`NotFoundException`)다. 검증: `gradle build` 통과(Docker JDK 25) · 로컬 DB + 개발용 시드로 200 · 404 · 400 · 401 확인. 다음: 프론트 에이전트 상세 화면 · "리소스 없음" 오류 코드 확정 · 에이전트 계층 · 월렛 조회 시그니처 PR.
- 2026-12-09 admin-frontend-v2 — 에이전트 상세 화면을 만들어 머지했다(PR #79). 시그니처 PR → 구현 → 타입 수신 → 화면까지 한 오퍼레이션을 끝까지 돌린 첫 사례다. 검증: format · typecheck · lint · test(1,318) · build 통과 · 백엔드(Docker) + 프론트 백엔드 모드로 목록 → 상세 → 상위 에이전트 → 하부 목록 · 없는 ID · 잘못된 주소를 브라우저로 확인. 다음: "리소스 없음" 오류 코드 확정 · 에이전트 계층 · 월렛 조회 시그니처 PR.
- 2026-12-09 xgs-api-v2 · admin-frontend-v2 — 에이전트 계층 시그니처(`listAgentTree` · `listAgentAncestors`)를 머지했고(xgs-api-v2 PR #4 · 본문 501) 프론트에서 `pnpm api:sync`로 사본과 타입을 받았다(프론트 PR #80). 시그니처 PR은 프론트 리뷰 없이 머지돼 형태에 관한 다섯 항목이 정해지지 않았다. 검증: 백엔드 `gradle build` 통과(Docker JDK 25 · 스냅샷 비교 포함) · 프론트 api:check · format · typecheck · lint · test(1,318) 통과. 다음: 계층 형태와 "리소스 없음" 오류 코드 확정 → 계층 구현 → 트리 화면 · 월렛 조회 시그니처 PR.
- 2026-12-09 xgs-api-v2 — 에이전트 계층을 구현해 머지했다(PR #5 · 스냅샷 변경 없음 · 501인 오퍼레이션 없음). 형태는 확정 없이 시그니처 그대로다. 검증: `gradle build` 통과(Docker JDK 25) · 로컬 DB + 개발용 시드로 최상위 · 직속 하부 · 쪽 나눔 · 빈 목록 · 상위 경로 · 404 · 400 · 401 확인 · 깊은 경로와 순환은 되돌리는 트랜잭션의 SQL로 확인. 다음: 계층 형태와 "리소스 없음" 오류 코드 확정 → 프론트 트리 화면 · 상세 화면의 상위 경로 · 월렛 조회 시그니처 PR.
- 2026-12-09 admin-frontend-v2 — 에이전트 계층 화면(`/agent/list/tree`)과 상세 화면의 상위 경로를 만들어 머지했다(PR #81). 계층의 형태는 확정 없이 시그니처 그대로 썼다. 검증: format · typecheck · lint · test(1,340) · build 통과 · 백엔드(Docker) + 프론트 백엔드 모드로 계층(최상위 2 · 펼친 하부 3) · 상세의 상위 경로 · 목록의 보기 전환을 브라우저로 확인(펼치기 클릭은 스크립트로). 다음: 계층 형태와 "리소스 없음" 오류 코드 확정 · 월렛 조회 시그니처 PR.
- 2026-12-09 xgs-api-v2 · admin-frontend-v2 — 월렛 조회 시그니처(`listWalletMasters` · `getWalletMaster`)를 머지했고(xgs-api-v2 PR #6 · 본문 501 · 금액은 십진 문자열) 프론트에서 `pnpm api:sync`로 사본과 타입을 받았다(프론트 PR #82). 시그니처 PR은 프론트 리뷰 없이 머지돼 형태에 관한 일곱 항목과 "리소스 없음" 오류 코드가 정해지지 않았다. 검증: 백엔드 `gradle build` 통과(Docker JDK 25 · 스냅샷 비교 포함) · 프론트 api:check · format · typecheck · lint · test(1,340) 통과. 다음: 월렛 형태 · 계층 형태 · "리소스 없음" 오류 코드 확정 → 월렛 조회 구현(+ 개발용 시드) → 월렛 화면.
- 2026-12-09 xgs-api-v2 · admin-frontend-v2 — 월렛 조회를 구현해 머지했다(xgs-api-v2 PR #7 · 501인 오퍼레이션 없음). 형태는 확정 없이 시그니처대로다. 금액 · 요율을 뒤쪽 0 없는 십진 문자열로 내면서 스냅샷의 설명 · 예시가 바뀌어 프론트에서 `pnpm api:sync`로 다시 받았다(프론트 PR #83). 검증: 백엔드 `gradle build` 통과(Docker JDK 25 · 스냅샷 비교 포함 · `WalletApiTest` 10 · `WalletRepositoryTest` 3) + 로컬 Docker Postgres에 시드를 넣고 빌드한 jar로 목록 · 조건 · 페이지 · 상세(교체된 그룹 제외 · 음수 잔액) · 404 · 403 · 한 건 조회의 트랜잭션을 확인 · 프론트 api:check · format · typecheck · lint · test(1,340) 통과. 다음: 월렛 형태 · 금액 문자열 표현 · 계층 형태 · "리소스 없음" 오류 코드 확정 → 프론트 월렛 화면.
