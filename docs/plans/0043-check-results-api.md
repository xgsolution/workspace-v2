# 0043 — 점검 결과 조회 API(원장 점검 · 집계 대조 점검)

상태: done(2026-12-15 · xgs-api-v2 PR #81 · 사용자에게 따로 묻지 않고 정한 것은 아래 세션 로그) · 담당: 백엔드 · 앞선 계획서: 0009(일일 원장 점검) · 0042(집계 대조 점검) · 로드맵 R6

## 목적 (두 문장)
두 점검의 결과(실행 · 어긋난 곳)가 DB와 워커 로그에만 있어 운영자가 볼 길이 없다. 관리자 API로 읽게 한다(화면은 다음 계획서).

## 범위
- **하는 것**: 조회 넷(실행 목록 · 실행 한 건 + 어긋난 곳 × 두 점검) · `domain/check` · 인덱스 둘(V0040).
- **하지 않는 것**: 화면 · 점검을 시키는 쓰기(다시 돌리기 · 재집계) · 어긋난 곳의 처리 표시 · 알림.

## 계약 변경 (xgs-api-v2 스냅샷)
| 오퍼레이션 | 경로 | 응답 |
|---|---|---|
| `listLedgerCheckRuns` | `GET /admin/ledger-checks` | `PageResponse<LedgerCheckRunSummary>` |
| `getLedgerCheckRun` | `GET /admin/ledger-checks/{runId}` | `LedgerCheckRunDetail`(실행 + `issues`) |
| `listAggregationCheckRuns` | `GET /admin/aggregation-checks` | `PageResponse<AggregationCheckRunSummary>` |
| `getAggregationCheckRun` | `GET /admin/aggregation-checks/{runId}` | `AggregationCheckRunDetail`(실행 + `issues`) |

- 권한 **`RECON_READ`**(V0012부터 있는 "대사 조회" — `SUPER` · `OPERATOR` · `VIEWER`). 새 권한 없음.
- 목록: page 방식 · 최신 실행부터(`runId` 내림차순) · 조건 `status` · `date`(점검한 날 — UTC 날짜 · 전체 일치).
- 실행: `runId` · `checkDate`(날짜 글자열) · `status` · 검사한 수(원장 `checkedLines` · 집계 `checkedKeys`) · `issueCount` · `truncated` · 까닭(원장 `error` · 집계 `note`) · `startedAt` · `finishedAt`.
- 어긋난 곳: DB의 줄 그대로. 값(`expected` · `actual`)은 십진 문자열 · 없으면 null. 한 실행에 1000줄까지라 쪽을 나누지 않는다.
- 없는 실행은 404 + 10005.

## 결정
1. 두 점검을 한 형태로 합치지 않는다 — 어긋난 곳의 열이 다르다(원장: 자산 · 줄 · 순번 / 집계: 에이전트 · 통화 · 값 이름).
2. 종류 · 상태의 값은 DB에 적힌 이름 그대로 내보낸다(`allowableValues`로 열거).
3. 인덱스 둘: `ledger_check_issue (run_id, issue_id)` · `agg_check_issue (run_id, issue_id)` — 근거 쿼리는 실행 한 건의 어긋난 곳 읽기.
4. 시그니처와 구현을 한 PR로 올린다(조회뿐이고 형태가 DB의 줄 그대로다).

## 서버 — xgs-api-v2
- [x] V0040(인덱스 둘)
- [x] `domain/check`: `CheckQueryService` · `CheckQueryRepository` · 모델
- [x] `CheckController` + DTO + 스냅샷(`updateOpenApi`)
- [x] 테스트: API(MockMvc) · SQL(Testcontainers)
- [x] 완료 조건: 전체 빌드 + 통합 테스트 · 실제 DB에서 네 조회

## 프론트 — admin-frontend-v2
다음 계획서(화면).

## 통합 검증 (상위 폴더)
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0042에 이어. 사용자에게 따로 묻지 않고 정한 것: 경로 둘(`/admin/ledger-checks` · `/admin/aggregation-checks`) · 권한 `RECON_READ` · page 방식 · 어긋난 곳은 쪽 없이 전부 · 인덱스 둘 · 한 PR.
- 2026-12-15 xgs-api-v2 — PR #81 머지. 스냅샷 diff는 더하기만 517줄(오퍼레이션 넷 · 스키마 여덟). 도메인은 두 실행 표를 `CheckRun` 하나로 읽고 DTO가 이름을 가른다.
  - **확인한 것**: 전체 빌드 + 통합 테스트 통과(`CheckApiTest` 5 · `CheckQueryRepositoryIT` 4 — 쿼리가 새 인덱스를 쓸 수 있는지 포함). 실제 DB + 빌드한 jar(조회 전용 계정)로 워커가 실제로 남긴 실행을 읽었다 — 원장 점검 `CLEAN` · `DIFF`(게임사 지갑 잔액을 고친 뒤 `BALANCE_MISMATCH` 한 줄 · 3100 ↔ 3101 · 회원 자산의 열이 채워짐), 집계 대조 점검 `SKIPPED`(note) · `CLEAN` · `DIFF`(두 줄 · 220 ↔ 225). 목록 · 한 건 · 조건(`status` · `date` · `pageSize`) · 없는 실행 404 + 10005 · 틀린 상태 400 + 10013 · 세션 없음 401. 관리자 API 로그에 ERROR 없음. 확인 뒤 로컬 DB는 시드 상태로 되돌렸다(V0039 · V0040은 적용된 채).
  - **확인하지 못한 것**: `RECON_READ`가 없는 실제 계정(시드의 세 계정이 모두 갖는다 — MockMvc로만 403을 봤다) · 1000줄에 가까운 어긋난 곳의 응답 크기 · `RUNNING` · `FAILED` 실행의 실제 줄(통합 테스트의 줄로만) · GitHub Actions.
  - **남은 것**: 화면(다음 계획서) · 점검을 시키는 쓰기 · 어긋난 곳의 처리 표시 · 알림.
