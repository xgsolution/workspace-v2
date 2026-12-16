# 0066 — 게임사 콜백 원문 로그 조회 API

상태: done(2026-12-17 · xgs-api-v2 PR #92 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0021(게임사 콜백 파이프라인 — 원문 로그를 적는 쪽) · 0020(에이전트 콜백 로그 조회 — 같은 틀) · 로드맵 R7

## 목적 (두 문장)
게임사가 우리에게 보낸 콜백은 `provider_callback_log`에 한 줄씩 남지만(0021) 읽는 길이 DB뿐이다. "게임사는 보냈다는데 우리는 무엇을 받았고 무엇이라 답했는가"를 관리자 API로 읽는다.

## 결정
1. **목록** `GET /admin/provider-callback-logs`(`listProviderCallbackLogs`) — 커서 방식 · 권한 `TXN_READ` · **기간 필수**(받은 시각 `received_at` · UTC · from 이상 to 미만 · 7일까지 — 일 파티션이고 콜백마다 줄이 생긴다). 조건(전체 일치): `providerCode` · `agentId` · `txnId` · `responseCode` · `correlationId`.
2. **순서와 커서는 줄 ID**(`log_id` — 나중에 받은 것부터). 새 인덱스 · 마이그레이션 없음(기간이 파티션을 좁히고 PK를 뒤에서부터 읽는다 · `txn_id` · `correlation_id`에는 이미 인덱스가 있다).
3. **한 줄**: `logId` · `receivedAt` · `providerCode` · `agentId` · `agentName`(세션을 찾지 못한 호출은 둘 다 null) · `txnId`(이 호출이 만들었거나 중복으로 가리킨 게임 거래 · 없으면 null) · `path`(가린 경로) · `responseCode`(우리가 답한 판정 코드 — 200 = 성공 · 그 밖은 오류 코드) · `processingMs` · `correlationId`.
4. **한 건** `GET /admin/provider-callback-logs/{logId}`(`getProviderCallbackLog`) — 한 줄 + `requestBody`(저장된 글 그대로 — 적을 때 이미 가린 본문 · JSON 글 · 없으면 null). 없으면 404 + 10005(보존 기간이 지난 것 포함).
5. 읽기만 한다. 우리가 게임사에 답한 본문은 저장하지 않아 없다. 게임사 인증을 통과하지 못한 호출은 줄이 없다(0021).
6. 화면은 다음 계획서(0067)다.

## 계약 변경
- `openapi/admin-api.json`: 오퍼레이션 둘 · 스키마 `ProviderCallbackLog` · `ProviderCallbackLogDetail` · `CursorResponseProviderCallbackLog`.

## 백엔드 — xgs-api-v2
- [x] `domain/callback`: 조회 리포지토리 · 서비스 · 커서 · 조건 · 한 줄
- [x] `app-admin-api`: `ProviderCallbackLogController` · DTO 둘 · 스냅샷
- [x] 테스트: 규칙(기간 · 커서) · SQL(IT) · 컨트롤러(조건 전달 · 입력 검사 · 권한 · 404)
- [x] 완료 조건: Docker 빌드(`updateOpenApi` → `build` + 통합 테스트)

## 통합 검증 (상위 폴더)
- [x] 로컬 DB + 관리자 API: 줄 수가 DB와 같은지 · 커서 · 한 건의 본문 · 권한 · 감사 로그
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 xgs-api-v2 PR #92 머지(main `28a241d` · 브랜치 커밋 `62ee545`).
  - **확인한 것**: Docker 빌드(`updateOpenApi` → `build` + 통합 테스트) BUILD SUCCESSFUL — `ProviderCallbackLogQueryIT` 5 · `ProviderCallbackLogQueryTest` 3 · `ProviderCallbackLogApiTest` 5 · `ContractConformanceTest` 2 · 실패 0. 로컬 DB + 관리자 API(시험 줄 다섯을 넣고 끝에 지웠다 — 로컬 DB에는 원문 로그가 없었다): 세션 없이 401 · `viewer` 200 · 조건별 줄 수가 DB와 같음(전체 5 · DEV_SLOT 4 · DEV_LIVE 1 · 에이전트 3 → 3 · 2 → 1 · 1 → 0 · 거래 501 → 2 · 200 → 3 · 10002 → 1 · 상관관계 ID → 2 · 다 함께 → 1) · 커서로 limit 2씩 세 묶음(다섯 줄 · 겹침 없음 · 내림차순) · 한 건의 본문(JSON 글 그대로 · 글자열 본문 · 본문 없음 = null) · 세션을 찾지 못한 호출의 에이전트 null · 없는 줄 404 + 10005 · 다른 목록의 커서 · 글자 `responseCode` · `limit=101` · 기간 없음 → 400 + 10013 · 8일 기간 → 400 + 10012 · 감사 로그에 SUCCESS · FAILED · DENIED · 관리자 API 오류 로그 0. 확인 뒤 감사 로그 · 로그인 이력 · 시험 줄을 되돌렸고 컨테이너를 정리했다.
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 콜백 앱이 실제로 적은 줄(로컬에 없다 — 줄을 손으로 넣었다. 적는 쪽은 0021의 `ProviderCallbackIT`가 본다) · 줄이 많은 파티션에서의 실행 계획.
  - **남은 것**: 화면(0067) · 게임 거래 상세에서 그 거래의 원문 로그로 가는 길 · 우리가 답한 본문의 저장.
