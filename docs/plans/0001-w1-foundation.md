# 0001 — W1 기반 골격

상태: superseded (0005가 잇는다 · 2026-12-26 닫음) · 담당: 계약 TL / 서버 / 프론트 · 마스터플랜: §13 · 현황: `docs/reference/w1-status.md`

> **2026-12-08**: 옛 레포 이름으로 쓰였다(`xsolution-api` = `xgs-api-v2`, `admin-web` = `admin-frontend-v2`). 계약 레포는 만들어지지 않았다. 남은 미완료 항목은 `0005-two-repo-alignment.md`에서 이어간다 — 아래 "프론트" 절의 완료 표시는 이 워크스페이스에 없는 코드(`admin-web`)에 대한 것이다.

> **2026-12-26 닫음**: 아래의 빈 칸은 폐기한 3-레포(계약 레포 · `npm` · `CONTRACT_REF`)의 일이라 더 하지 않는다. 같은 뜻의 일은 2-레포에서 끝났다 — Gradle 래퍼 9.1.0 · 계약 테스트(`ContractConformanceTest`) · `MigrationIT` · 생성 타입의 커밋. 남은 것(CI에서의 확인)은 0005에 있다.

## 목적
세 레포의 골격과 "계약 → 생성 → CI"의 고리를 세운다. W1 종료 판정은 하나 — 계약에 필드를 하나 추가하면 두 CI가 생성물을 갱신하고 프론트 빌드가 그 변경 때문에 깨지는가.

## 계약 변경 — xsolution-contract
- [x] 스펙 v0.1.0 (64 오퍼레이션) · examples · docs 01~07 · 오프라인 검증기
- [ ] 양 팀 리뷰 → 태그 `v0.1.0` → npm/Maven 배포
- [ ] 리허설 1(W9)·2(W13)·주 1회 동기화 캘린더

## 서버 — xsolution-api
- [x] 멀티모듈 8 · Flyway V0001~V0013 (로컬 PG16 적용 확인) · common/web-common · 스텁 15 · ArchUnit · CI · systemd · terraform 골격
- [ ] `gradle wrapper --gradle-version 9.1.0` 후 래퍼 커밋
- [ ] 첫 `./gradlew build -PcontractPath=../xsolution-contract/openapi` 통과 (Boot 4.1 starter/autoconfigure 이름 · openapi-generator 인터페이스 이름 맞추기)
- [ ] `ContractConformanceTest` 통과 (agent-api 33 · admin-api 25)
- [ ] `-PintegrationTests=true` MigrationIT (Docker)

## 프론트 — admin-web
- [x] Vite 7 골격 · ESLint 강제 규칙 · MSW 시나리오 6종 · 디자인 토큰 · Money/DateTime · 로그인·에이전트·충전 첫 화면 · 번들 예산 · CI
- [ ] `npm ci && npm run generate` → `src/generated/admin-api.d.ts` 커밋
- [ ] `npm run ci` 통과

## 통합 검증 (상위 폴더)
- [ ] W1 게이트 실행 (`xsolution-contract/docs/07-w1-gate.md`) — 결과를 여기에 기록
- [ ] GitHub Projects 보드 생성 (`docs/github-projects.md`)

## 세션 로그
- 2026-09-21 workspace — 세 레포 골격 생성·전달. 레지스트리 없는 환경이라 Gradle/npm 검증은 CI로 이관.
- 2026-10-08 workspace — 워크스페이스 계층(상위 레포 · CLAUDE.md 계층 · 계획서) 도입.
