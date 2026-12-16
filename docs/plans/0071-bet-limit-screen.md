# 0071 — 베팅 한도 화면

상태: done(2026-12-17 · admin-frontend-v2 PR #127 · 계획서 0069의 순서 1 — 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 앞선 계획서: 0070(베팅 한도 조회 API) · 0069 · 로드맵 R7

## 목적 (두 문장)
베팅 한도 조회 API(0070)를 화면으로 연다. 실행 URL이 맞춰 보는 베팅라인 코드와 우리 한도 줄을 관리자가 DB 없이 본다.

## 결정
1. **주소는 있는 메뉴 `/provider/limit`의 백엔드 모드다**(메뉴 "한도" 그대로 — 게임사 · 게임 화면과 같은 방식). 목 모드는 레거시 화면(`features/provider-tables`) 그대로이고 **목은 두지 않는다**(같은 주소에 레거시 목 화면이 있다). `/config/bet-limit`은 열지 않는다(0069의 표).
2. 권한 `CONFIG_READ` — `config/backend-screens.ts`에 한 줄. 새 기능 폴더 `features/bet-limits`.
3. **page 방식 목록 하나**(한 건 화면 없음). 조건은 API의 여섯 그대로(구분 · 에이전트 ID · 회원 ID · 게임사 코드 · 게임 ID · 통화). 정렬은 없다(서버의 줄 ID 순서).
4. **열 열넷**: 줄 ID · 구분 · 게임사 코드 · 통화 · 베팅라인 코드 · 최소 베팅 · 최대 베팅 · 최대 당첨 · 에이전트 · 회원 · 카테고리 · 게임 ID · 기준 · 넣은 일시 (UTC).
5. **빈 축은 "전체"**, 미지정 금액 · 없는 코드는 `-`로 적는다. 금액은 서버의 십진 문자열 그대로(`formatDecimal`) — 화면은 견주거나 더하지 않는다.
6. **조건이 전체 일치라는 것과 지금 판정에 쓰이는 것이 프리셋뿐이라는 것을 표 위에 적는다** — 에이전트 ID로 조회해 줄이 없어도 "한도가 없다"가 아니고(전체에 걸린 줄은 따로다), 우리 한도 줄과 최대 당첨은 아직 아무것도 막지 않는다.
7. 링크는 열 수 있는 화면에만: 게임사 코드 → 게임사 상세(같은 권한) · 에이전트 · 회원(`AGENT_READ`).
8. 쓰기 · 계약 변경 없음.

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/bet-limits/{schema,api,queries,list-params,search-fields}.ts` · `components/bet-limit-table.tsx`
- [x] `app/[lang]/(dashboard)/provider/limit/page.tsx`(모드로 가른다) · `config/backend-screens.ts` · 다섯 사전 · 테스트 · `README.md` · `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 실제 백엔드 + 브라우저

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 admin-frontend-v2 PR #127 머지(main `afb12ed` · 브랜치 커밋 `852c925`).
  - **계획과 달라진 것**: 폴더 이름이 `features/bet-limits`가 아니라 **`features/bet-limit-list`** 다(사전은 `betLimitList`) — `bet-limits` · `betLimit`은 레거시의 에이전트별 벳 리밋 대화상자가 쓰고 있었다. 작업 중 그 폴더의 파일 셋을 같은 이름으로 덮어썼다가 커밋 전에 git으로 되돌렸다(레거시 파일은 바뀌지 않았다).
  - **확인한 것**: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` 통과(테스트 파일 351 · 테스트 2,624). 실제 백엔드 + 브라우저(`admin` · 한국어 · 우리 한도 셋을 넣고 끝에 지웠다): 제목 "베팅 한도" · 열 열넷 · 다섯 줄이 DB와 같음(빈 축 "전체" · 미지정 `-` · `250.5` · `1,000,000.25`) · 링크(게임사 상세 넷 · 에이전트 둘 · 회원 하나) · 안내 두 줄 · 조건 칸에 에이전트 ID 3을 넣어 조회하니 한 줄 · 관리자 API 오류 로그 0.
  - **확인하지 못한 것**: GitHub Actions · 한국어 밖의 네 언어 · `AGENT_READ`가 없는 계정의 화면(테스트로만) · 목 모드의 `/provider/limit`(레거시 화면 — 코드를 바꾸지 않았다) · 쪽 넘김(줄이 25보다 적다).
  - **남은 것**: 메뉴 이름은 사전의 `nav.providerLimit`("제한") 그대로이고 화면 제목은 "베팅 한도"다 — 두 모드가 메뉴 글자를 함께 써서 그대로 두었다.
