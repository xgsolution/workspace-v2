# 0054 — 게임사 상태 변경 API

상태: done(2026-12-16 · xgs-api-v2 PR #87 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 백엔드 @minjongi · 앞선 계획서: 0050 · 0052(같은 틀) · 로드맵 R7("게임사 설정")

## 목적 (두 문장)
게임사의 상태(`ACTIVE` · `MAINTENANCE` · `DISABLED`)는 게임 실행 · 세션 인증 · 새 차감 · 들어가는 포인트 이동의 판정이 이미 읽지만(점검 10011 · 중지 10009), 그 상태를 바꾸는 길이 DB뿐이다. 운영자가 게임사를 점검 · 중지로 돌리고 다시 여는 관리자 쓰기 하나를 만든다.

## 결정
1. `PUT /admin/providers/{providerCode}/status`(`changeProviderStatus`). 본문은 `status`(필수 · `ACTIVE` · `MAINTENANCE` · `DISABLED`) · `reason`(필수 · 1~500자) · `maintenanceEndAt`(선택 · UTC 시각 · `MAINTENANCE`와 함께만)이고 응답은 바뀐 게임사(`ProviderDetail`)다. `X-Idempotency-Key` 필수. 상태가 셋이라 에이전트 · 회원처럼 동사 둘로 나누지 않고 "이 상태로"를 하나로 받는다.
2. **여기서는 상태만 바꾼다** — 효과는 상태를 읽는 판정들이 다음 호출부터 낸다: 게임 실행 · 세션 인증 · 새 차감 · 들어가는 포인트 이동(게임사로)이 점검이면 10011 · 중지면 10009. **나오는 길은 그대로다** — 진행 중인 라운드의 지급 · 취소 · `end_round`, 포인트 회수, 세션 종료. 잔액은 움직이지 않고 진행 중인 게임 세션을 끊지 않으며 게임사를 부르지 않는다.
3. 게임사 행을 잡고(`FOR UPDATE`) 읽어 판정한다: 없는 게임사 404 + 10005 · 바뀌는 것이 없으면 422 `PROVIDER_STATUS_UNCHANGED` · 점검의 예정 종료가 지금(DB 시각)보다 앞이면 422 `PROVIDER_MAINTENANCE_END_PAST`. `MAINTENANCE`가 아닌 상태에 `maintenanceEndAt`이 오면 400 + 10013(모양).
4. **점검 시간** — `MAINTENANCE`로 들어갈 때 `maintenance_start_at`은 그때(DB 시각), `maintenance_end_at`은 준 값(없으면 NULL)이다. 이미 점검 중인 게임사에 다른 `maintenanceEndAt`으로 다시 부르면 예정 종료가 바뀐다(시작 시각은 그대로 · 사유와 바꾼 시각은 새 값으로 — 아래 5). `ACTIVE` · `DISABLED`로 가면 둘 다 지운다. **예정 종료는 알림이다 — 그 시각이 되어도 저절로 풀리지 않는다**(푸는 것은 운영자의 `ACTIVE`다. 자동 해제 잡은 없다).
5. **사유 · 바꾼 시각을 게임사 행에 적는다**(V0044 — `provider.status_reason` · `status_changed_at` · `ACTIVE`이면 둘 다 NULL이라는 CHECK). `ACTIVE`로 돌리면 둘을 지운다(지난 값은 감사 로그의 앞 상태에). `ProviderDetail`에 `statusReason` · `statusChangedAt`(없을 수 있다)이 실린다. 예전에 점검 · 중지된 게임사(시드 포함)는 둘 다 없다. 목록(`ProviderSummary`)에는 싣지 않는다.
6. 권한은 있는 **`CONFIG_WRITE`**(`SUPER`만 — 환율 입력과 같은 권한)다. 게임사 조회가 `CONFIG_READ`이고, 게임사 하나를 닫는 것은 그 게임사를 쓰는 모든 에이전트에 닿으므로 `OPERATOR`에게 주지 않는다. V0044가 권한의 설명만 고친다("설정 변경(환율 · 게임사 상태)").
7. 감사 로그는 인터셉터가 쓴다(돈이 움직이지 않는다 · 대상 종류 `provider` · **대상 ID는 없다** — 게임사의 ID가 글자열이라 `audit_log.target_id`(bigint)에 들어가지 않는다. 게임사 코드는 요청 주소와 앞뒤 상태의 `providerCode`에 남는다 · 앞뒤 상태 `status` · `statusReason` · `statusChangedAt` · `maintenanceStartAt` · `maintenanceEndAt`).
8. 넣지 않는 것: 공개 여부(`is_public`) · 이름 · 능력 축 · 통화 · 변형의 쓰기 · 예약 점검(미래의 시작 시각) · 예정 종료의 자동 해제 · 게임 ON/OFF(다음 계획서) · 에이전트에게 알리기.

## 계약 변경 — xgs-api-v2
- [x] `changeProviderStatus` · `ProviderStatusRequest` · `ProviderDetail.statusReason` · `statusChangedAt` · 스냅샷(`updateOpenApi`)

## 서버 — xgs-api-v2
- [x] V0044(열 둘 + CHECK + 권한 설명) · `domain/provider`(`ProviderStatusService` · 리포지토리의 잠금 · UPDATE) · `ProviderController`
- [x] 테스트: 서비스 규칙 · 실제 DB(IT — 바꾼 상태가 실행 · 콜백의 판정에 읽히는지) · API(입력 · 권한)
- [x] 완료 조건: `gradle build` + `:persistence:test :domain:test -PintegrationTests=true`

## 프론트 — admin-frontend-v2
다음 계획서(게임사 상세의 상태 변경).

## 통합 검증 (상위 폴더)
- [x] 실제 DB + 관리자 API + 에이전트 API: 점검 → 실행 10011 → 중지 → 10009 → 해제 → 문 통과
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-16 워크스페이스 — 계획서 작성(PR #133).
- 2026-12-16 xgs-api-v2 PR #87 머지(main `37226c7`) — 시그니처와 구현을 한 PR로.
  - **확인한 것**: `gradle updateOpenApi` + `gradle build :persistence:test :domain:test -PintegrationTests=true` BUILD SUCCESSFUL — `ProviderStatusIT` 5 · `ProviderStatusServiceTest` 6 · `ProviderStatusApiTest` 5 · `ProviderGameApiTest` 14 · `ContractConformanceTest` 2 · `MigrationIT` 1(실패 0). 스냅샷 diff +114줄(오퍼레이션 하나 · `ProviderStatusRequest` · `ProviderDetail.statusReason` · `statusChangedAt`). 실제 DB(V0044 적용) + 관리자 API + 에이전트 API(DEV_SLOT · 에이전트 1): `viewer` · `ops1` 403 + 10003 · 빈 본문 400 + 10013 · 점검이 아닌 상태에 예정 종료 400 + 10013 · 지난 예정 종료 422 `PROVIDER_MAINTENANCE_END_PAST` · 점검 200(사유의 공백 뗌 · 시작 시각 = 바꾼 시각) · 같은 멱등 키 재생 200 · 게임 실행이 활성 10009(실행기 없음 — 게임사의 문 통과) → 점검 **10011** → 같은 예정 종료로 다시 422 `PROVIDER_STATUS_UNCHANGED` → 예정 종료 연장 200(시작 시각 그대로 · 사유와 바꾼 시각은 새 값) → 중지 200(점검 시간 지워짐) → 실행 10009("Invalid provider" — 게임사의 문) → 없는 게임사 404 + 10005 → 해제 200(넷 다 null) → 실행이 다시 실행기 없음 10009 → 다시 해제 422. 감사 로그에 `DENIED` 둘 · `FAILED` · `SUCCESS` 넷이 대상 종류 `provider`(ID 없음) · 사유 · 앞뒤 상태(`providerCode` 포함)와 함께 · 살아 있는 세션 수 그대로 · 두 앱 ERROR 0. 확인 뒤 게임사 상태 · 감사 로그 · 로그인 이력을 되돌렸다(로컬 DB에는 V0044가 적용된 채다).
  - **확인하지 못한 것**: GitHub Actions(조직 설정) · 콜백 앱을 띄운 세션 인증 · 새 차감의 10011과 포인트 이동의 10011(읽는 자리는 IT가 봤다 — `LaunchRepository` · `GameSessionRepository`) · 동시에 온 두 요청 · 한글 사유를 curl로(테스트로만).
  - **알아 둘 것**: 권한 인터셉터가 거절한 호출(403)과 본문 검사에서 떨어진 호출(빈 본문)은 감사 로그에 대상 종류 없이 남는다(컨트롤러에 닿기 전이다). 게임사 코드는 그 줄의 요청 주소에 있다.
  - **남은 것**: 게임사 상세의 상태 변경 화면(프론트 — 다음 계획서 · `pnpm api:sync` 필요) · 게임 ON/OFF 쓰기 · 예정 종료의 자동 해제를 둘지 · 공개 여부의 쓰기 · `CONFIG_WRITE`(`SUPER`만)가 맞는지(사용자 확인).
