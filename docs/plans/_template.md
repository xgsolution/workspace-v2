# NNNN — <기능 이름>

상태: draft | agreed | in-progress | verifying | done · 담당: 계약 @ / 서버 @ / 프론트 @ · 이슈: # · 마스터플랜: §NN · ERD: §NN

## 목적 (두 문장)

## 결정
- (이 기능에서 새로 정한 것. 마스터플랜의 결정을 바꾸면 거기도 고친다)

## 계약 변경 — xgs-api-v2 시그니처 PR
- [ ] 컨트롤러 메서드(본문 501) · 요청/응답 DTO · 오류 코드 · 권한 코드
- [ ] `openapi/*.json` 스냅샷 갱신 (에이전트 API의 파괴적 변경이면 명시)
- [ ] 프론트 1명 리뷰 → 머지 (이후 서버·프론트 병렬)

## 서버 — xgs-api-v2
- [ ] 마이그레이션 `VNNNN__*.sql` (있다면)
- [ ] 컨트롤러 오버라이드 · 서비스 · 테스트
- [ ] 완료 조건: `./gradlew build` · ContractConformanceTest · (게이트 항목)

## 프론트 — admin-frontend-v2
- [ ] `features/<기능>/{schema,api,queries,mock-db}.ts` · `app/api/<기능>/` 목 라우트
- [ ] 화면(`app/[lang]/(dashboard)/…`) · `config/nav.ts` · 사전 5개 언어 · 테스트
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [ ] 계약 ↔ 서버 ↔ 프론트 교차 확인 (리허설 항목이면 그 결과)
- [ ] 마스터플랜/ERD 갱신 필요 여부

## 세션 로그
- YYYY-MM-DD <레포> — 한 줄 (무엇을 끝냈고 무엇이 남았나)
