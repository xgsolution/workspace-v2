# 0010 — 노출액 (후불 마스터의 음수 잔액 합 · R3)

상태: done(2026-12-13 · xgs-api-v2 PR #29 · #30 · admin-frontend-v2 PR #97 · 로컬 검증 통과 — GitHub Actions는 조직에서 쓸 수 없어 돌지 않았다 · 결정 1~9는 작업하며 정한 기본값 — 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 마스터플랜: D05 · §12 "노출액 현황 화면" · G2("노출액 집계 = Σ|음수 월렛 통화 잔액|") · ERD: §08 `exposure_snapshot` · §11 "여신 노출 카운터는 없다" · 앞선 계획서: `0006-wallet-write.md`(여신) · `0009-ledger-check.md`(워커 잡의 본)

## 목적 (두 문장)
후불은 판정 없이 음수를 허용하므로(D05) 시스템이 막지 않는 값을 **사람이 보고 판단**해야 한다. 마스터 · 통화별 노출액을 서버가 계산해 한도 대비 비율 · 하루 한 번의 기록(추이)과 함께 보여 준다.

## 범위
- **하는 것**: 지금의 노출액 조회(마스터 · 통화) · 하루 한 번의 스냅샷(`exposure_snapshot` — 워커) · 스냅샷 조회 · 노출액 화면.
- **하지 않는 것**: 알림(80% / 120% · 전일 대비 3배 — 마스터플랜 §11 · R6) · 통화 환산 합계 · 차단(노출액은 판정에 쓰이지 않는다) · 에이전트별 보고(R6 "노출액 일 단위 보고") · Redis 값(`wal:`)과의 대조.

## 결정
1. **노출액 = 그 마스터의 월렛 통화 잔액 가운데 음수인 것의 절댓값 합**, 통화별(마스터플랜 정의 그대로). 교체되어 없어진 그룹의 통화 행도 센다 — 이월 뒤에는 0이라 값은 같고, 0이 아니라면 빚이 남아 있는 것이다. 그룹끼리 상계하지 않는다(한 그룹 +100 · 다른 그룹 −30이면 노출액 30 · 잔액 합 70 — 둘 다 준다).
2. **한 줄 = 한 마스터 · 한 통화.** 통화 잔액 행이 있는 조합만 나온다(충전도 거래도 없던 통화는 나오지 않는다). 선불 통화도 나온다 — 노출액이 0이어야 하고, 0이 아니면 그 자체가 신호다. 여신 정책이 없는 통화는 `creditType`이 null이다(판정은 선불과 같다).
3. **한도 대비 비율은 서버가 계산한다** — `exposure ÷ creditLimit`, 소수 4자리 반올림(1 = 100%). 한도가 없거나 0이면 null. 화면은 이 값을 그대로 백분율로 적는다.
4. **기록은 하루 한 번이다.** 워커가 매일 00:10 UTC에 모든 줄(결정 2)을 `exposure_snapshot`에 적는다 — `snapshot_at`은 그 UTC 날의 00:00이고, 값은 잡이 돈 순간의 잔액이다(00:00 정각의 값이 아니다). 이미 그 날 줄이 있으면 건드리지 않는다(두 번 돌아도 · 워커가 둘이어도 한 줄). 노출액이 0인 줄도 적는다 — 줄이 없는 것("잡이 돌지 않았다")과 0을 구별하기 위해서다.
5. **마이그레이션은 없다.** `exposure_snapshot`(V0008)과 PK `(master_id, currency, snapshot_at)`를 그대로 쓴다 — 스냅샷 조회와 "가장 최근 스냅샷" 모두 PK로 읽는다. 테이블 수 64 그대로.
6. **목록의 줄에 가장 최근 스냅샷을 함께 싣는다**(`lastSnapshotExposure` · `lastSnapshotAt`) — 증가 여부를 목록에서 본다. "전일"이라고 부르지 않는다(잡이 돌지 않은 날이 있으면 더 오래된 값이다 — 시각을 함께 준다).
7. **권한은 `WALLET_READ`**(월렛 조회와 같다 — 잔액을 보는 권한이 있으면 노출액도 본다). 조회뿐이라 감사 · 멱등 키는 없다.
8. **화면은 `/agent/wallet/exposure`** — 월렛 목록에서 들어간다. `backend-screens.ts`의 `/agent/wallet`(WALLET_READ)이 하위 경로를 같은 코드로 연다. 줄의 "기록"을 누르면 그 마스터 · 통화의 스냅샷(최근 30일)을 표로 본다. 그래프는 넣지 않는다.
9. **뜰 때 한 번 적기** — 워커를 `XS_EXPOSURE_SNAPSHOT_ON_START=true`로 띄우면 뜰 때 오늘 줄을 적는다(로컬 확인 · 잡이 돌지 않은 날의 보충). 지난 날의 값은 다시 만들 수 없다(그때의 잔액을 모른다 — `asset_log`로 되짚는 것은 이 계획서 밖).

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `GET /admin/exposures` — `listExposures` · `WALLET_READ` · page 방식. 조건: `masterId` · `currency` · `creditType`(PREPAID|POSTPAID — 여신 정책이 없는 줄은 어느 쪽에도 걸리지 않는다) · `exposedOnly`(true면 노출액 > 0인 줄만 · 기본 false). 마스터 ID 오름차순 · 통화 코드 오름차순.
  - `ExposureSummary`: `masterId` · `masterName` · `ownerAgentId` · `ownerAgentName` · `masterStatus` · `currency` · `creditType`(null 가능) · `creditLimit`(null 가능) · `exposure` · `balance`(통화 잔액의 합 · 음수 가능) · `limitUsageRate`(null 가능) · `lastSnapshotExposure`(null 가능) · `lastSnapshotAt`(null 가능). 금액 · 비율은 십진 문자열.
- [x] `GET /admin/exposures/{masterId}/snapshots?currency=KRW&days=30` — `listExposureSnapshots` · `WALLET_READ`. `currency` 필수 · `days` 1~90(기본 30 — 오늘을 포함한 최근 N일). 최신 순. 마스터가 없으면 404.
  - `ExposureHistory`: `masterId` · `masterName` · `currency` · `items[]`(`snapshotAt` · `exposure` · `creditLimit` — 그때의 한도 · null 가능).
- [x] `openapi/admin-api.json` 스냅샷 갱신 → 머지

## 서버 — xgs-api-v2
- [x] `domain/exposure` — `ExposureRepository`(집계 SQL · 스냅샷 쓰기 · 읽기) · `ExposureService` · 비율 계산 단위 테스트
- [x] 집계 SQL의 실 DB 테스트(Testcontainers · `integration` 태그) — 시드의 마스터 1 KRW 노출액 350000 · 조건 · 스냅샷이 두 번 돌아도 한 줄
- [x] `app-worker` — `ExposureSnapshotJob`(00:10 UTC) · 뜰 때 한 번 적기
- [x] 컨트롤러 구현 · API 테스트
- [x] 완료 조건: `gradle updateOpenApi build`(시그니처 PR 뒤 스냅샷 변화 없음) · 통합 테스트 · 로컬 실 DB에서 워커 실행 + API 호출

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/exposures/{schema,api,queries,params,mock-db}.ts` · 목 라우트 `app/api/exposures/` · `app/api/exposures/[masterId]/snapshots/`
- [x] 화면 `/agent/wallet/exposure`(표 · 조건 · 기록 대화상자) · 월렛 목록에서 들어가는 길 · 사전 5개 언어 · 테스트 · README 테스트 표
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [x] 실 DB: 시드의 노출액이 화면에 그대로 · 후불 통화에서 회수로 음수를 키우면 노출액이 그만큼 는다 · 스냅샷을 적은 뒤 기록에 보인다 · `SUM`을 손으로 돌린 값과 일치
- [x] ERD §08 · §11 · 로드맵 · `CLAUDE.md`

## 세션 로그
- 2026-12-13 워크스페이스 — 계획서를 썼다. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-13 xgs-api-v2 — 시그니처 PR #29(`listExposures` · `listExposureSnapshots` · 스키마 셋) → 구현 PR #30 머지. `domain/exposure`(`ExposureRepository` · `ExposureService` · `Exposure.limitUsageRate`) · `app-worker`의 `ExposureSnapshotJob`(00:10 UTC · `XS_EXPOSURE_SNAPSHOT_ON_START`). 마이그레이션 · 새 인덱스 없음. `gradle updateOpenApi build`(구현 뒤 스냅샷 변화 없음) · `ExposureRepositoryIT` 6건(실제 PG16) · `ExposureTest` 4 · `ExposureApiTest` 5 · `ExposureSnapshotJobTest` 3 통과. **실 DB(PG16 · 앱 계정)에서 확인한 것**: 워커 jar 첫 실행 `2 rows written` → 다시 실행 `0 rows written`(줄 수 그대로) · 관리자 API jar로 목록 · 조건 · 스냅샷 · 404 · 400.
- 2026-12-13 admin-frontend-v2 — PR #97 머지. `features/exposures` · 화면 `/agent/wallet/exposure`(월렛 목록의 버튼 · 메뉴 항목 없음) · 기록 대화상자(최근 30일) · 목 라우트 둘 · 사전 5개 언어. `pnpm format:check` · `typecheck` · `lint` · `test`(270 파일 · 1946건) · `build` 통과.
- 2026-12-13 워크스페이스 — **통합 검증 · 마감.** 브라우저 목 모드: 월렛 목록 → 노출액 3줄(KRW 350,000 · 한도 대비 0.7%) → 기록 7일. 브라우저 백엔드 모드(로컬 PG16 + 관리자 API jar): 화면의 값이 DB와 같고(노출액 350,000 · 잔액 합 900,000.5) 기록에 워커가 적은 줄이 보인다 → 음수 그룹(그룹 3)에 충전 100,000을 실행하면 노출액 250,000 · 양수 그룹(그룹 2)에 충전 50,000을 실행하면 노출액은 그대로이고 잔액 합만 는다(상계 없음) → 회수 뒤 350,000 — 끝에 손으로 돌린 `SUM`과 일치 · 그 뒤 일일 원장 점검 `CLEAN` · 관리자 API ERROR 로그 0. ERD §08 · §11 · 로드맵 · `CLAUDE.md`를 맞췄다. **확인하지 못한 것**: 00:10 UTC 정기 실행이 실제로 도는 것(뜰 때 실행과 단위 테스트로만) · `WALLET_READ`가 없는 계정으로 화면을 여는 것(API 테스트의 403과 월렛 목록과 같은 페이지 가드로만) · 노출액이 한도를 넘은 줄의 화면(컴포넌트 테스트로만). **남은 것(이 계획서 밖)**: 알림(80% · 120% · 증가 속도 — R6) · 에이전트별 일 단위 보고(R6) · 통화 환산 합계 · 스냅샷 잡의 실패 알림과 워커 락(R6) · Redis `wal:`이 생기면(R5) DB 값과의 차이를 어떻게 보일지.
