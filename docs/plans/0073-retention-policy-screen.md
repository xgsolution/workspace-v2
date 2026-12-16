# 0073 — 보존 정책 화면

상태: agreed(2026-12-17 · 계획서 0069의 순서 7 — 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0072(보존 정책 조회 API) · 0069 · 로드맵 R7

## 목적 (두 문장)
보존 정책 조회 API(0072)를 화면으로 연다. 운영자가 "이 화면에서 며칠 전까지 보이는가"를 한 곳에서 본다.

## 결정
1. **새 주소 `/config/retention`** · 메뉴 "보존 정책"(설정 묶음 · "로그인 이력" 아래) · 권한 `CONFIG_READ`. 새 주소라 **목까지 갖춘다**(`features/retention-policies` · `app/api/retention-policies` — 목 모드에서도 열린다).
2. **목록 하나**(쪽 · 조건 · 한 건 화면 없음). 열 일곱: 테이블 · 보존 일수 · 하한 · 남기는 곳 · 까닭 · 고친 관리자 · 고친 일시 (UTC).
3. 값은 서버 값 그대로 — 테이블 이름 · 까닭은 서버의 글자 그대로 적는다(테이블 이름을 화면 이름으로 풀어 적지 않는다). 고친 관리자는 로그인 ID, 없으면 번호, 그것도 없으면 `-`.
4. **"여기 줄이 없는 테이블은 지워지지 않는다"와 "일수는 이 화면에서 고칠 수 없다"를 표 위에 적는다.** 화면은 "며칠 남았는가" 같은 계산을 하지 않는다.
5. 쓰기 · 계약 변경 없음. 목의 줄은 정해 둔 것(백엔드의 마이그레이션이 넣는 줄과 같은 모양의 몇 줄)이다.

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `features/retention-policies/{schema,api,queries,mock-db}.ts` · `components/retention-policy-table.tsx` · `app/api/retention-policies/route.ts`
- [ ] 페이지 · `config/nav.ts` · `config/backend-screens.ts` · 다섯 사전 · 테스트 · `README.md` · `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 실제 백엔드 + 브라우저 · 목 모드 + 브라우저

## 통합 검증 (상위 폴더)
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
