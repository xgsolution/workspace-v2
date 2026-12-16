# 0075 — 에이전트별 변형 화면

상태: done(2026-12-17 · 계획서 0069의 순서 2 · 3) · 담당: 프론트 @minjongi · 앞선 계획서: 0074(API) · 0059(꺼진 게임 카드 — 같은 틀) · 로드맵 R7

## 목적 (두 문장)
에이전트별 변형 API(0074)를 에이전트 상세의 카드로 연다. 운영자가 한 에이전트가 게임사마다 어떤 RTP · SKIN으로 실행되는지를 보고 바꾼다.

## 결정
1. **에이전트 상세 아래의 "게임사별 변형" 카드**(`features/agent-variants` · 꺼진 게임 카드 아래) — 조회 `AGENT_READ` · 쓰기 `AGENT_WRITE`. 새 주소 · 메뉴 · 목은 없다(에이전트 상세는 백엔드 모드에서만 열린다).
2. **줄은 서버가 준 순서 · 값 그대로**: 게임사 · 유형 · 고른 코드(없으면 "게임사 기본") · 기본 코드 · 실행에 쓰는 코드(`effectiveCode` — 서버 값) · 고른 일시 (UTC). 쪽이 없다.
3. **"변경" 버튼**은 권한이 있을 때만(없으면 동작 열 자체가 없다). 대화상자: 코드 선택(서버가 준 `options` + "게임사 기본으로") + 사유(필수 · 500자). **꺼진 코드는 고를 수 없게 그린다**(서버 값 `enabled` — 판정은 서버가 한다).
4. 대화상자에 적는 것: **이 에이전트의 다음 실행부터** · 진행 중인 게임은 그대로 · 하부 에이전트 · 다른 에이전트는 그대로 · 고른 코드가 없는 게임은 실행되지 않는다(다른 코드로 바꿔 주지 않는다).
5. 화면은 판정하지 않는다 — 422의 `rule`(`AGENT_VARIANT_CODE_UNKNOWN` · `AGENT_VARIANT_CODE_DISABLED` · `AGENT_VARIANT_UNCHANGED`)과 404로 사전의 문구를 고른다. 성공하면 그 에이전트의 변형 조회를 버려 다시 받는다.

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/agent-variants/{schema,api,queries,write-schema,write-error}.ts` · `components/agent-variants-card.tsx` · `agent-variant-dialog.tsx`
- [x] 에이전트 상세 페이지에 카드 · 다섯 사전 · 테스트 · `README.md` · `CLAUDE.md`
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 실제 백엔드 + 브라우저(바꾸기 · 되돌리기)

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 admin-frontend-v2 — PR #129 머지.
  - 확인한 것: 프론트 CI 순서 전부 통과(테스트 파일 357 · 테스트 2,656 · 빌드). 실제 백엔드 + 브라우저(한국어 · `admin` · 에이전트 2): 카드의 두 줄이 DB와 같음 · DEV_SLOT RTP를 94로 바꾸면 줄이 "94 / 96 / 94 / 고른 일시"로 · "게임사 기본으로"를 고르면 처음으로 · 대화상자의 선택지(88 잠금 · 지금 값이 골라져 있음) · 감사 로그 두 줄 · 오류 로그 0 · DB는 0줄로 돌아옴.
  - 확인하지 못한 것: GitHub Actions · 한국어 밖의 네 언어 화면 · `AGENT_WRITE`가 없는 계정(`viewer`)의 화면(테스트로만) · 서버가 거절했을 때의 토스트(테스트로만).
  - 남은 것: 없음.
