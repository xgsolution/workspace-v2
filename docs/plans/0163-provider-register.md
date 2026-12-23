# 0163 — 게임사 등록 · 정보 수정 · 통화

상태: done · 담당: 계약 · 서버 · 프론트 Claude · 이슈: — · 마스터플랜: §관리자 사이트 · ERD: §04(게임사 · 게임) · 계획서 0069의 12번 줄

## 목적 (두 문장)

게임사 한 줄(`provider`)과 그 통화(`provider_currency`)를 지금까지는 마이그레이션 · 시드로만 넣을 수 있었다 — 새 게임사를 붙일 때마다 DB를 직접 고쳐야 했다.
관리자가 게임사를 등록하고 · 이름과 공개 여부를 고치고 · 받는 통화와 표현 비율을 넣고 지우게 한다.

## 결정

- **사용자 결정 2026-12-23**: 계획서 0069의 남은 C 줄을 **게임사 등록 → 게임 등록 → 캠페인 → 메일 발송** 순서로 한다.
- 이 계획서의 범위와 모양은 **사용자에게 묻지 않고 가장 좁게 정했다**(2026-12-23):

1. **쓰기 넷뿐이다** — 만들기 · 정보 수정 · 통화 넣기(비율 수정) · 통화 지우기. 새 표 · 마이그레이션 · 새 권한이 없다(권한은 게임사 상태 변경과 같은 `CONFIG_WRITE` — `SUPER`만).
2. **만든 게임사는 운영 중지(`DISABLED`)다** — 등록의 사유가 그 상태의 사유로 적히고, 여는 것은 상태 변경(계획서 0054)이 따로 한다. 통화도 없이 만들어진다.
3. **코드는 만든 뒤 바뀌지 않는다**(`^[A-Za-z0-9_-]{1,50}$` · 대소문자만 다른 코드도 같은 코드 — 422 `PROVIDER_CODE_TAKEN`). 게임사 지우기도 없다(막는 것은 운영 중지).
4. **정보 수정은 이름 · 번역 · 공개 여부를 통째로 받는다** — 없는 번역은 지워진다. 같은 값이면 422 `PROVIDER_UNCHANGED`.
5. **통화는 우리가 아는 통화만**(422 `PROVIDER_CURRENCY_UNKNOWN`) · 비율은 0보다 큰 십진 문자열(정수 6자리 · 소수 6자리) · 같은 비율이면 422 `PROVIDER_CURRENCY_UNCHANGED` · 없는 통화를 지우면 422 `PROVIDER_CURRENCY_NOT_SET`.
6. **비율을 고치거나 통화를 지우는 것을 막지 않는다** — 진행 중인 라운드가 있는지 보지 않는다. 고치면 다음 콜백부터(진행 중인 라운드의 지급도) 새 비율이고, 지우면 그 통화는 진행 중인 라운드의 지급 · 취소까지 10005다. API 설명과 화면의 대화상자가 그렇게 적는다 — 확인은 운영자의 몫이다.
7. **넣지 않는 것** — 능력 축 · 변형 코드 · 베팅라인(연동이 선언하는 사실) · 게임사의 접속 정보와 계정 풀(`provider_integration` · `provider_account` — 지금은 앱의 환경 변수 · 암호화 저장과 함께 따로 설계할 일). **게임사 줄이 있어도 그 코드의 어댑터 · 실행기가 앱에 없으면 콜백과 게임 실행은 되지 않는다.**
8. **화면은 이미 있는 화면의 버튼이다** — 게임사 목록의 "게임사 등록" · 상세의 "정보 수정"과 지원 통화 표의 "통화 넣기" · "비율 수정" · "지우기". 새 주소 · 메뉴 · 목이 없고 레거시 `/config/register-provider`(목 모드)는 그대로다.

## 계약 변경 — xgs-api-v2

- [x] `createProvider` `POST /admin/providers`(201) — 본문 `providerCode` · `name`(1~100자) · `nameI18n?`(`ko` · `zh` · `ja` 각 100자) · `publicProvider?`(없으면 true) · `reason`
- [x] `updateProvider` `PUT /admin/providers/{providerCode}` — 본문 `name` · `nameI18n?` · `publicProvider` · `reason`
- [x] `setProviderCurrency` `PUT /admin/providers/{providerCode}/currencies/{currency}` — 본문 `wireScale` · `reason`
- [x] `removeProviderCurrency` `DELETE /admin/providers/{providerCode}/currencies/{currency}?reason=`
- [x] 넷 모두 권한 `CONFIG_WRITE` · `X-Idempotency-Key` · 사유 필수 · 응답은 바뀐 게임사(`ProviderDetail`) · 없는 게임사는 404 + 10005 · 감사 대상 `provider`
- [x] 스냅샷 `openapi/admin-api.json`(더하기만)

## 서버 — xgs-api-v2 (PR #170)

- [x] 게임사 쓰기 서비스 · 컨트롤러 메서드 넷 · DTO
- [x] 테스트: `ProviderWriteApiTest`(6) · `ProviderWriteIT`(4) · 계약 테스트
- [x] `CLAUDE.md`

## 프론트 — admin-frontend-v2 (PR #186)

- [x] `pnpm api:sync`(생성 타입)
- [x] `features/provider-list` — `register.ts`(규칙 · 폼 · 요청 만들기) · `api.ts` · `queries.ts`(응답으로 상세 캐시를 갈아 끼우고 목록을 버린다)
- [x] `provider-create-dialog.tsx` · `provider-edit-dialog.tsx` · `provider-currency-dialog.tsx`(넣기 · 비율 수정 · 지우기) · `provider-info-fields.tsx`
- [x] 목록 · 상세의 버튼(권한 `CONFIG_WRITE`가 있을 때만)
- [x] 다섯 사전(`providerDirectory.register`) · 테스트 셋 · README · CLAUDE.md

## 완료 조건

- [x] 백엔드: `updateOpenApi` · `build` · `ProviderWriteApiTest`(6) · `ProviderStatusApiTest`(5) · `ProviderGameApiTest`(14) · `ProviderWriteIT`(4) · `ProviderStatusIT`(5) · 계약 테스트 통과
- [x] 프론트: `format:check` · `typecheck` · `lint` · `vitest`(433 파일 · 3255 테스트) · `build` 통과

## 하지 않은 것 · 확인하지 못한 것

- 백엔드 모드의 실제 앱 확인(브라우저) · 전체 통합 테스트 묶음은 돌리지 않았다(로드맵의 5번).
- 게임사의 접속 정보 · 계정 풀 · 능력 축 · 변형 코드 · 베팅라인의 관리자 쓰기, 게임사 지우기 · 코드 바꾸기는 없다.
- **백엔드 main의 커밋 `8159b45`는 내용이 이 계획서(게임사 등록)인데 커밋 메시지가 계획서 0162의 것이다**(메시지 파일을 잘못 집었다 · PR #170의 제목 · 본문은 맞다 · 이력을 고쳐 쓰지 않았다).
