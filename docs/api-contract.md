# API 계약 — 백엔드 Swagger가 기준

> **결정(2026-12-08)**: 계약의 원천은 `xgs-api-v2`가 만들어 내는 Swagger(OpenAPI)다. 프론트는 그것을 따른다. 원 설계(별도 레포 `xsolution-contract`의 손으로 쓴 YAML → 서버 인터페이스 생성)는 폐기한다 — 그 레포와 스펙 파일은 만들어지지 않았다. 백엔드 쪽은 반영됐다(springdoc · 스냅샷 · 계약 테스트). 프론트 쪽도 타입 생성까지 반영됐다(`pnpm api:sync`). 화면을 옮기는 일이 남았다 — `plans/0005-two-repo-alignment.md`.

## 구조
```
xgs-api-v2
  컨트롤러 + 요청/응답 DTO (springdoc 어노테이션)          ← 사람이 쓰는 원천
        │ 빌드가 추출
        ▼
  openapi/admin-api.json · openapi/agent-api.json          ← 커밋된 스냅샷. CI가 코드와의 불일치를 잡는다
        │ 사본으로 받음 (pnpm api:sync — 출처 커밋을 함께 기록)
        ▼
admin-frontend-v2
  openapi/admin-api.json(사본) · openapi/source.json(출처 커밋)
        │ 타입 생성 (openapi-typescript · pnpm api:types)
        ▼
  types/api/admin-api.d.ts → features/*/api.ts · schema.ts 가 사용 · 목(mock-db)도 같은 타입
```
- **스냅샷을 커밋한다.** 실행 중인 서버의 `/v3/api-docs`가 아니라 레포에 든 파일이 계약이다. 그래야 PR diff에서 API 변경이 보이고, 프론트가 서버를 띄우지 않고 타입을 만들 수 있으며, 의도치 않은 변경이 CI에서 걸린다.
- 스냅샷 갱신: `./gradlew updateOpenApi` → `openapi/*.json` 커밋. 검사는 빌드 안에 있다 — `ContractConformanceTest`가 실행 중인 앱에서 문서를 뽑아 스냅샷과 바이트 단위로 비교하고, 다르면 `./gradlew build`(CI)가 실패한다.
- 앱별로 하나씩: `app-admin-api` → `admin-api.json`, `app-agent-api` → `agent-api.json`. Swagger UI는 로컬·개발 환경에서만 연다.
- 게임사 콜백(`app-callback`)은 게임사가 정한 형식을 우리가 받는 쪽이라 이 흐름에 넣지 않는다. 심리스 콜백(우리가 에이전트를 부르는 쪽)의 형식은 `agent-api` 문서에 스키마로 싣는다.

## 변경 절차 — 시그니처 먼저
병렬 작업을 유지하려면 구현보다 **형태가 먼저** 머지돼야 한다.
1. 계획서(`docs/plans/NNNN-*.md`)의 "계약 변경" 절에 무엇이 왜 바뀌는지 적는다. 프론트 화면이 이미 있으면 그 feature의 `schema.ts`를 요구사항으로 함께 본다.
2. `xgs-api-v2`에 **시그니처 PR**: 컨트롤러 메서드(본문은 501) + DTO + 어노테이션 + 스냅샷. 프론트 담당 1명이 리뷰한다(`.github/CODEOWNERS`의 `/openapi/`). 본문의 501은 `throw new NotImplementedException("operationId")`로 낸다 — 권한(403) · 세션(401) · 입력 검증(400)은 그대로 걸리고, 응답은 501 + `10000`이다. 501은 스펙에 싣지 않는다(본보기: `getAgent`, xgs-api-v2 PR #2).
3. 머지되면 서버는 구현을, 프론트는 타입 재생성 + 목 + 화면을 병렬로.
4. 구현 중 형태가 바뀌면 스냅샷 diff가 PR에 드러난다 — 프론트 리뷰를 다시 받는다.
5. **에이전트 API**는 이미 연동한 에이전트를 깨뜨리지 않아야 한다. `xgs-api-v2`의 `./tools/api-compat/check.sh`가 기준 브랜치의 스냅샷과 견주어 필드 삭제 · 필수 추가 · 타입 변경 · 새 열거 값 등을 찾는다(PR의 CI에서도 돈다). 뜻한 변경이면 까닭과 함께 `tools/api-compat/accepted.txt`에 적는다. 같은 형태로 뜻만 바뀌는 것은 찾지 못하므로 리뷰에서 본다.

## 관리자 API의 공통 형태 (2026-12-08 확정)
- **인증 — 세션 로그인(쿠키). 토큰·Bearer 없음.** `POST /admin/auth/login` `{ loginId, password }` → 본문 `{ user: { id, loginId, name, role, roles[], permissions[], timezone, language } }` + `Set-Cookie: XS_SESSION=…`(HttpOnly · Redis 세션 · 마지막 요청 후 8시간). 이후 요청은 이 쿠키로 인증한다. `GET /admin/auth/me` · `POST /admin/auth/logout`. **401(`10002`) = 세션 없음·만료 → 프론트는 로그아웃**, **403(`10003`) = 권한 부족**. 권한 판정의 경계는 서버다(`permissions[]`는 메뉴 표시용). TOTP · 로그인 실패 횟수 제한 · IP 대역 제한은 아직 없다.
- **세션 쿠키는 프론트 서버만 갖는다.** 프론트(Next.js)는 로그인 응답의 세션 ID를 Auth.js의 암호화된 쿠키 안(서버 전용 클레임)에 두고, 브라우저에는 내보내지 않는다. 브라우저는 같은 오리진의 `/api/...`만 부르고, 프론트의 프록시(`proxy.ts` → `app/backend/[...path]`)가 로그인을 확인한 뒤 쿠키를 붙여 백엔드로 넘긴다. 쓰기 요청의 CSRF는 그 프록시가 `Origin` 검사로 막는다 — 그래서 백엔드의 CSRF 토큰은 꺼져 있다. **브라우저가 백엔드를 직접 부르게 바꾸면 이 전제가 깨진다.**
- **주소.** 프론트의 `API_BASE_URL`(서버 전용) 하나가 관리자 API 기준 주소다. 로컬: `http://localhost:8082/admin`. 비우면 목 모드. `NEXT_PUBLIC_API_BASE_URL`은 없앴다.
- **목록 — page 방식이 기본.** 요청 `page`(1부터) · `pageSize`, 응답 `{ items, total, page, pageSize }`.
- **대용량 목록만 커서.** 게임 거래 · 라운드 · 자산 로그 · 콜백 로그 · 에이전트 로그처럼 일 파티션 테이블을 읽는 목록: 요청 `cursor` · `limit` + 기간 필수, 응답 `{ items, nextCursor }`(`null`이면 끝), `total` 없음.
- 에이전트 대외 API(`agent-api`)는 이 절과 무관하다 — 에이전트 API 키 인증, 레거시 호환 형태를 따른다.

## 스펙이 지켜야 하는 것 (스냅샷을 읽는 테스트로 강제)
손으로 쓴 YAML의 검증기가 하던 일을, 생성된 스냅샷을 읽는 테스트가 대신한다.
- 금액 필드는 `type: string`(십진, 소수 최대 8자리). 값은 `Money.toWire()`로 만든다 — 뒤쪽 0을 뗀 문자열이다(`"1250000.5"`. 월렛 조회가 첫 사례이고 표현은 확인 대기 — 0005. 게임사 통화의 표현 비율 `wireScale` 같은 비율도 같은 표현이다). 프론트는 이 문자열을 `number`로 바꾸지 않고 적는다(`lib/decimal.ts` — 자릿수만 나누고 소수부는 받은 그대로). `number`가 나오면 실패 — DTO에서 `Money`/`String`으로 선언한다.
- 시각은 `string` + `format: date-time`(UTC `Z`).
- 모든 쓰기 오퍼레이션에 `X-Idempotency-Key` 헤더 파라미터. **키는 재생된다**(xgs-api-v2 `web-common/idempotency`): 범위는 "사람 + 메서드 + 경로 + 키"이고 성공(2xx)한 응답만 24시간 보관한다. 같은 키 + 같은 내용(쿼리 · 본문) → 실행하지 않고 첫 응답 그대로(헤더 `X-Idempotent-Replay: true`). 같은 키 + 다른 내용, 또는 처리 중 → **409 + `10004`**(쓰기 오퍼레이션 전부의 스펙에 실린다). 실패(4xx · 5xx)는 보관하지 않아 같은 키로 고쳐서 다시 보낼 수 있다. 프론트는 폼을 열 때 키를 만들고 그 폼의 재시도에 같은 키를 쓴다.
- 관리자 오퍼레이션마다 권한 코드(`@RequiresPermission` → `x-permission` 확장). `/admin/auth/**`만 예외. 프론트는 백엔드 모드에서 이 코드로 메뉴와 화면을 연다(`config/backend-screens.ts`의 화면 → 코드). 화면 권한 키(`lib/permissions.ts`)는 목 모드에만 쓴다.
- `operationId` 고유(`@Operation(operationId = …)`로 명시) · 오류 응답은 공통 스키마 `ErrorResponse`(코드 16종 + correlationId).
- 없는 리소스(상세 조회의 대상이 없음)는 **404 + `10005`**다(`NotFoundException`). 오류 코드 체계에 "없음"이 회원용 `10001`뿐이라 가장 가까운 코드를 쓴 것이고 **아직 확정 전**이다(`plans/0005`의 "정할 것"). 테스트로 강제하지는 않는다 — 컨트롤러가 `@ApiResponse(responseCode = "404", …)`로 싣는다.
- 업무 규칙 위반은 **422 + `10005`**이고 어느 규칙인지는 `ErrorResponse.rule`(선택 필드 · 422에만)에 실린다(`RuleViolationException`). 화면은 `message`가 아니라 `rule`로 문구를 고른다 — **한 번 내보낸 규칙 코드는 바꾸지 않는다.** 코드는 그 오퍼레이션의 422 응답 설명에 적는다. 형태가 틀린 입력은 400 + `10013`.
- 요청 본문의 글자열 자리에 JSON number · boolean을 보내면 400이다(`StrictJsonConfig`). 금액 · 요율은 십진 문자열로만 보낸다.
- 감사 로그(`audit_log`)에는 관리자 API의 모든 호출이 남는다. `outcome`은 401/403 = `DENIED`, 그 밖의 4xx · 5xx = `FAILED`. 재생된 요청은 남지 않는다.
- 스키마 속성은 `required`이거나 null을 허용한다. DTO는 record로 쓰고, 값이 없을 수 있는 구성요소에만 `@Nullable`(JSpecify)을 붙인다 — 붙이지 않은 것은 `required`가 되고(프론트 타입 `field: T`), 붙인 것은 타입에 `null`이 더해진다(`field?: T | null`).
- 아직 검사하지 않는 것: 시각의 `date-time` 형식.
- 에이전트 대외 API는 고객사가 붙는 인터페이스다. `agent-api.json`의 **파괴적 변경**(필드 삭제 · 타입 변경 · 필수 추가)은 CI에서 별도 경고하고 계획서 없이는 머지하지 않는다.

## 프론트가 따르는 방식
- `xgs-api-v2`의 `openapi/admin-api.json`을 **사본으로 받아**(`admin-frontend-v2/openapi/admin-api.json` + 출처 커밋 `openapi/source.json`) 타입을 생성하고, 사본과 생성물을 함께 커밋한다. 명령은 `pnpm api:sync`(옆 폴더 `../xgs-api-v2`를 읽는다 — 커밋되지 않은 스냅샷은 받지 않는다).
- 백엔드 레포가 비공개라 프론트 CI는 백엔드를 읽지 못한다. 그래서 CI는 사본에서 타입을 다시 만들어 커밋된 타입과 비교한다(`scripts/api-types.test.ts`). **사본이 백엔드의 최신 스냅샷과 같은지는 CI가 보지 않는다** — 시그니처 PR이 머지되면 프론트에서 `pnpm api:sync`를 돌려 올린다.
- 코드에서는 `lib/api-types.ts`의 `ApiSchema<"이름">`으로 꺼낸다. 사본과 생성 타입은 손으로 고치지 않는다.
- **화면은 API 기능을 따른다(2026-12-08 결정).** 백엔드 모드(`API_BASE_URL` 있음)에서는 스냅샷에 API가 있는 화면만 열린다 — 목록은 `config/backend-screens.ts` 한 곳이고, 나머지 화면은 메뉴에서 빠지고 주소로 들어가도 404 안내로 간다. 화면의 열·조회 조건·행 동작은 API가 주는 것만 쓴다. 지금 열린 화면은 에이전트 목록 · 계층(`/agent/list/tree`) · 상세(`/agent/list/{agentId}`) — 셋 다 `features/agent-list` — 와 에이전트 월렛(`/agent/wallet` · `/agent/wallet/{masterId}`, `features/wallets`, 권한 `WALLET_READ`), 게임사 목록 · 상세 · 게임 목록(아래), 회원 목록 · 상세(`/player/list`), 충전(`/agent/charge` 목록 · 상세 · 미수금 — `features/charges`, 권한 `CHARGE_READ`)과 환율(`/config/exchange-rate`, 권한 `CONFIG_READ`)이다(2026-12-12). 스냅샷에 시그니처만 있는 오퍼레이션(백엔드가 아직 501)의 화면은 타입만 받아 두고, 백엔드 구현이 머지된 뒤에 연다 — 지금 그런 오퍼레이션은 없다. 목이 없는 화면(에이전트 계층 · 상세 · 게임사 상세)은 목 모드에서 열리지 않는다. 그 밖의 화면은 목 모드에서 그대로 열린다 — 월렛 화면은 생성 타입을 만족하는 목 API를 함께 두어 두 모드가 같은 화면 코드를 쓰고, 새 화면은 이 방식으로 만든다. 레거시 목 화면이 이미 같은 주소(와 같은 목 API 경로)에 있는 화면은 예외다 — 에이전트 목록처럼 목 없이 백엔드 모드에서만 새 화면을 열고 목 모드에는 레거시 화면을 둔다. 게임사 목록 · 상세 · 게임 목록(`/provider/list` · `/provider/list/{providerCode}` · `/provider/game`, `features/provider-list` · `features/game-list`, 권한 `CONFIG_READ`)이 이 방식이다(2026-12-10, admin-frontend-v2 PR #85).
- 현재 화면(레거시 v1 형태 · `number` 금액 · page/pageSize)은 **해당 영역의 Swagger가 나오는 순서대로** feature 단위로 옮긴다. 바꾸는 층은 `features/*/{schema,api,list-params,mock-db}.ts`와 `lib/api-client.ts` · `lib/server-api.ts`이고 화면 컴포넌트는 가능한 한 유지한다.
- 목은 지우지 않는다. 목 응답은 생성 타입을 만족해야 한다(타입 검사가 잡는다).
- 프론트가 필요한 필드가 Swagger에 없으면 목을 고쳐서 넘어가지 않고 `xgs-api-v2`에 이슈/시그니처 PR을 올린다. 🔴 가장 위험한 신호: "목을 우리 편하게 고쳤다".

## 이 방식으로 바뀌는 것 (원 설계 대비)
| | 원 설계 (스펙 우선) | 지금 (Swagger 기준) |
|---|---|---|
| 원천 | 손으로 쓴 YAML | 컨트롤러 + DTO |
| 서버 | 스펙 → 인터페이스 생성(`contract-server`) | 직접 작성, 스냅샷 추출. `contract-server` 모듈 제거 |
| 스펙 준수 | 스펙 path×method ⊆ 핸들러 | `ContractConformanceTest` = 스냅샷 일치 + 문서 규칙(멱등 키 · 권한 코드 · 금액 문자열 · operationId) |
| 예시(examples) | 스펙과 함께 관리, 목의 기본 응답 | DTO의 `@Schema(example)` 정도. 목 데이터는 프론트 소유 |
| 프론트 선행 개발 | 스펙만 있으면 가능 | 시그니처 PR이 머지돼야 가능 |
