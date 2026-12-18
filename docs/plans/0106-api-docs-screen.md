# 0106 — API 문서 화면 (`/api-docs`의 백엔드 모드)

상태: done(2026-12-18 · 사용자 결정 2026-12-18) · 담당: 프론트 @minjongi · 앞선 계획서: 0105(에이전트 API의 CORS) · 0094(에이전트 세션의 화면 열기)

## 목적 (두 문장)
관리자 사이트의 "API 목록" 화면이 백엔드 모드에서 **실제 에이전트 API의 스웨거 스냅샷**을 보여 주고, 공개 주소가 설정돼 있으면 그 주소로 시험 호출을 한다.
운영자와 에이전트 쪽 관리자가 같은 문서를 본다.

## 결정
1. **문서의 원본은 프론트의 사본이다**(사용자 결정) — `pnpm api:sync`가 백엔드의 `openapi/agent-api.json`도 `openapi/agent-api.json`으로 받아 두고 `openapi/source.json`에 그 커밋을 함께 적는다. 타입은 만들지 않는다(화면이 그 API를 부르는 코드를 갖지 않는다). 손으로 고치지 않는다.
2. **내려 주는 곳**은 화면 옆의 라우트 `GET /{lang}/api-docs/spec`이다(`/api/*`는 백엔드 모드에서 관리자 API 프록시의 자리다). 로그인한 세션에만 답하고(아니면 401) 사본을 그대로 내려 주되 **`servers`만 바꾼다** — 공개 주소가 있으면 그 주소 하나, 없으면 뺀다.
3. **공개 주소**는 서버 쪽 환경 변수 `AGENT_API_PUBLIC_URL`(선택 · `http(s)://…` · 끝의 `/`는 뗀다)이다. **있을 때만 시험 호출을 연다** — 없으면 읽기 전용(Try it out 버튼 없음)이고 그렇다고 적는다. 모양이 틀린 값은 없는 것으로 본다.
4. **화면**: 주소 · 메뉴는 그대로(`/api-docs` · "API 목록"). 페이지가 모드로 가른다 — 목 모드는 레거시 그대로(목 샘플). 백엔드 모드는 같은 Swagger UI에 위 라우트의 문서를 그린다. `backendScreens`에 한 줄(`AGENT_READ` — 이 화면만의 권한 코드는 없고 모든 역할이 가진 코드다 · 화면은 관리자 API를 부르지 않는다) · `agentBackendScreens`에도 올린다.
5. **시험 호출에 대해 화면이 적는 것**(백엔드 모드 · 문서 위):
   - 호출은 이 브라우저에서 에이전트 API로 **바로** 간다(관리자 사이트 서버를 거치지 않는다) — 이 PC의 IP가 그 에이전트의 허용 IP에 있어야 한다.
   - Authorize에 넣은 API 키는 이 화면의 메모리에만 있고 새로 고치면 사라진다(`persistAuthorization` 끔) — 화면은 키를 저장하거나 관리자 사이트 서버로 보내지 않는다.
   - **실제 호출이다** — 쓰기(유저 생성 · 포인트 이동 등)는 실제로 일어난다.
   - 요청 서명이 필수인 에이전트는 `X-Timestamp` · `X-Signature`를 직접 계산해 넣어야 한다(화면은 계산하지 않는다).
6. 화면은 에이전트의 키를 미리 채우지 않는다(에이전트 세션에서도 — 키 보기는 운영자의 `AGENT_API_KEY` 권한이다).

## 프론트 — admin-frontend-v2
- [x] `scripts/api-types.mjs`(사본 하나 더 · `source.json`) · `openapi/agent-api.json` · 라우트 · 페이지(모드로 가르기) · 뷰어(문서 주소 · 시험 호출 여부) · `config/backend-screens.ts` · `.env.example` · 사전 다섯
- [x] 테스트 · README · `CLAUDE.md`
- [x] 완료 조건: CI 순서 전부 · 실제 백엔드 + 브라우저(운영자 · 에이전트 관리자: 문서가 뜬다 / 공개 주소 없음: 읽기 전용 / 있음: 시험 호출이 에이전트 API에 닿아 응답이 보인다)

## 하지 않는 것
문서의 번역 · 관리자 API 문서 · 콜백 시험 도구 · 서명 계산기 · 에이전트 키 자동 입력.

## 세션 로그
- 2026-12-18 워크스페이스 — 계획서 작성.
- 2026-12-18 프론트 — 구현 · 머지(admin-frontend-v2 PR #147).
  - **확인한 것**: CI 순서의 항목 전부(`format:check` · `typecheck` · `lint` · `test` 398 파일 2,970건 · `build`). 실제 백엔드(관리자 8082 · 에이전트 8081 + `XS_AGENT_CORS_ORIGINS=http://localhost:3100`) + 브라우저: 공개 주소 없음 — 운영자에게 읽기 전용 안내 · `servers` 없음 · 오퍼레이션을 펼쳐도 Try it out 없음 / 공개 주소 있음 — `alpha.admin`의 메뉴에 "API" · 시험 호출 안내 · 서버 선택이 그 주소 하나 · Authorize에 시드의 키 → `GET /api/v1/agent`가 200(`agentId` 1)으로 돌아온다 · `localStorage`에 키가 남지 않는다. 개발 서버와 `next start`(빌드) 둘 다.
  - **도중에 고친 것**: ① **Turbopack이 OpenAPI 3.1 문서를 망가뜨린다** — Swagger UI가 쓰는 `@swagger-api/apidom-ns-openapi-3-1`의 등록 모듈(`refractor/registration.mjs`)을 빼 버려 오퍼레이션을 펼치면 "OpenApi3_1Element.refract is not a function"으로 멈췄다(vercel/next.js#86507 · 개발 · 빌드 모두 · 레거시 목 문서는 3.0이라 드러나지 않았다). `next.config.js`가 그 파일을 별칭으로 잇고 Swagger UI 컴포넌트가 먼저 import한다(테스트는 빈 모듈). Turbopack 실험 옵션(부수 효과 추론 · 안 쓰는 import · export 지우기)을 끄는 것으로는 풀리지 않았고, 패키지의 미리 묶인 번들은 React를 따로 실어 그려지지 않았다. ② Swagger UI가 `X-Timestamp` 칸을 문서의 예시값으로 채워 보내 401 + 10002가 났다 — 서명하지 않으면 비우고 보내라는 말을 안내(다섯 사전)에 더했다(문서 · 백엔드는 그대로). ③ 안내 상자의 색(정보 · 경고)을 정했다. ④ `readme.test.ts`가 괄호가 든 경로(`(dashboard)`)의 테스트 파일을 세지 못해 정규식을 넓혔다 · 에이전트 세션 메뉴 테스트 둘의 기댓값에 "API"를 더했다.
  - **구현이 고른 것**: 라우트는 `app/[lang]/(dashboard)/api-docs/spec/route.ts`(목 모드 404 · 세션 없음 401 · `Cache-Control: no-store`). 읽기 전용은 `supportedSubmitMethods: []`. 공개 주소는 경로까지 받고 끝의 `/`만 뗀다(사용자 정보 · 쿼리 · 조각은 없는 것).
  - **확인하지 못한 것**: 쓰기 오퍼레이션의 시험 호출(실제로 일어난다 — 누르지 않았다) · 서명이 필수인 에이전트 · 허용 IP 밖에서의 호출. 다섯 언어의 문구는 한국어만 화면에서 보았다.
  - **남은 것**: Next가 #86507을 고치면 별칭 · 스텁 · 선언을 지운다(프론트 `CLAUDE.md`).
- 2026-12-18 워크스페이스 — 닫음.
