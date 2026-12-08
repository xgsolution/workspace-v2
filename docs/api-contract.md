# API 계약 — 백엔드 Swagger가 기준

> **결정(2026-12-08)**: 계약의 원천은 `xgs-api-v2`가 만들어 내는 Swagger(OpenAPI)다. 프론트는 그것을 따른다. 원 설계(별도 레포 `xsolution-contract`의 손으로 쓴 YAML → 서버 인터페이스 생성)는 폐기한다 — 그 레포와 스펙 파일은 만들어지지 않았다. 소스 반영 작업은 `plans/0005-two-repo-alignment.md`.

## 구조
```
xgs-api-v2
  컨트롤러 + 요청/응답 DTO (springdoc 어노테이션)          ← 사람이 쓰는 원천
        │ 빌드가 추출
        ▼
  openapi/admin-api.json · openapi/agent-api.json          ← 커밋된 스냅샷. CI가 코드와의 불일치를 잡는다
        │ 고정 커밋으로 읽음
        ▼
admin-frontend-v2
  타입 생성(openapi-typescript) → features/*/api.ts · schema.ts 가 사용 · 목(mock-db)도 같은 타입
```
- **스냅샷을 커밋한다.** 실행 중인 서버의 `/v3/api-docs`가 아니라 레포에 든 파일이 계약이다. 그래야 PR diff에서 API 변경이 보이고, 프론트가 서버를 띄우지 않고 타입을 만들 수 있으며, 의도치 않은 변경이 CI에서 걸린다.
- 스냅샷 갱신: `./gradlew generateOpenApiDocs`(가칭) → `openapi/*.json` 커밋. CI는 재생성 후 `git diff --exit-code openapi/`.
- 앱별로 하나씩: `app-admin-api` → `admin-api.json`, `app-agent-api` → `agent-api.json`. Swagger UI는 로컬·개발 환경에서만 연다.
- 게임사 콜백(`app-callback`)은 게임사가 정한 형식을 우리가 받는 쪽이라 이 흐름에 넣지 않는다. 심리스 콜백(우리가 에이전트를 부르는 쪽)의 형식은 `agent-api` 문서에 스키마로 싣는다.

## 변경 절차 — 시그니처 먼저
병렬 작업을 유지하려면 구현보다 **형태가 먼저** 머지돼야 한다.
1. 계획서(`docs/plans/NNNN-*.md`)의 "계약 변경" 절에 무엇이 왜 바뀌는지 적는다. 프론트 화면이 이미 있으면 그 feature의 `schema.ts`를 요구사항으로 함께 본다.
2. `xgs-api-v2`에 **시그니처 PR**: 컨트롤러 메서드(본문은 501) + DTO + 어노테이션 + 스냅샷. 프론트 담당 1명이 리뷰한다(`.github/CODEOWNERS`의 `/openapi/`).
3. 머지되면 서버는 구현을, 프론트는 타입 재생성 + 목 + 화면을 병렬로.
4. 구현 중 형태가 바뀌면 스냅샷 diff가 PR에 드러난다 — 프론트 리뷰를 다시 받는다.

## 스펙이 지켜야 하는 것 (스냅샷을 읽는 테스트로 강제)
손으로 쓴 YAML의 검증기가 하던 일을, 생성된 스냅샷을 읽는 테스트가 대신한다.
- 금액 필드는 `type: string`(십진, 소수 8자리). `number`가 나오면 실패 — DTO에서 `Money`/`String`으로 선언한다.
- 시각은 `string` + `format: date-time`(UTC `Z`).
- 모든 쓰기 오퍼레이션에 `X-Idempotency-Key` 헤더 파라미터.
- 관리자 오퍼레이션마다 권한 코드(`x-permission` 확장) — 프론트의 `lib/permissions.ts`가 이 목록과 대조된다.
- `operationId` 고유 · 오류 응답은 공통 스키마(코드 16종 + correlationId).
- 에이전트 대외 API는 고객사가 붙는 인터페이스다. `agent-api.json`의 **파괴적 변경**(필드 삭제 · 타입 변경 · 필수 추가)은 CI에서 별도 경고하고 계획서 없이는 머지하지 않는다.

## 프론트가 따르는 방식
- `xgs-api-v2`의 `openapi/admin-api.json`을 고정 커밋으로 받아 타입을 생성하고 생성물을 커밋한다(CI가 drift 검사). 워크스페이스에서는 `../xgs-api-v2/openapi`를 직접 읽는다.
- 현재 화면(레거시 v1 형태 · `number` 금액 · page/pageSize)은 **해당 영역의 Swagger가 나오는 순서대로** feature 단위로 옮긴다. 바꾸는 층은 `features/*/{schema,api,list-params,mock-db}.ts`와 `lib/api-client.ts` · `lib/server-api.ts`이고 화면 컴포넌트는 가능한 한 유지한다.
- 목은 지우지 않는다. 목 응답은 생성 타입을 만족해야 한다(타입 검사가 잡는다).
- 프론트가 필요한 필드가 Swagger에 없으면 목을 고쳐서 넘어가지 않고 `xgs-api-v2`에 이슈/시그니처 PR을 올린다. 🔴 가장 위험한 신호: "목을 우리 편하게 고쳤다".

## 이 방식으로 바뀌는 것 (원 설계 대비)
| | 원 설계 (스펙 우선) | 지금 (Swagger 기준) |
|---|---|---|
| 원천 | 손으로 쓴 YAML | 컨트롤러 + DTO |
| 서버 | 스펙 → 인터페이스 생성(`contract-server`) | 직접 작성, 스냅샷 추출. `contract-server` 모듈 제거 |
| 스펙 준수 | `ContractConformanceTest` | 스냅샷 drift 검사 + 스펙 규칙 테스트 |
| 예시(examples) | 스펙과 함께 관리, 목의 기본 응답 | DTO의 `@Schema(example)` 정도. 목 데이터는 프론트 소유 |
| 프론트 선행 개발 | 스펙만 있으면 가능 | 시그니처 PR이 머지돼야 가능 |
