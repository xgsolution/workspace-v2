# 0138 — 재집계를 관리자가 돌리기

상태: done (2026-12-22) · 담당: 백엔드 · 프론트 @minjongi · 앞선 계획서: 0038(15분 버킷 집계) · 0042(집계 대조 점검) · 0137(점검 다시 돌리기)

## 무엇을 · 왜
집계 대조 점검이 어긋남(`DIFF`)을 찾으면 고치는 길은 재집계인데, 재집계는 워커를 `XS_AGG_REBUILD_FROM` · `_TO`와 함께 다시 띄워야 했다 — 운영자가 할 수 없는 일이다. 0137로 점검은 화면에서 다시 돌릴 수 있게 됐으니, 그 짝으로 재집계를 연다: 어긋남을 보고 → 재집계하고 → 점검을 다시 돌려 확인한다.

## 내가 정한 것 (묻지 않았다)
0137의 보고에서 이 작업을 "누구에게 열지 · 기간을 얼마까지 받을지 정해 주어야 한다"고 적어 두었는데, "다음 작업 이어서 진행"을 다시 청해 **가장 좁은 쪽으로** 정하고 진행했다. 넓히려면 알려 주면 된다.
- **권한은 새 코드 `AGG_REBUILD`이고 `SUPER`에게만 준다**(V0067). 점검 다시 돌리기(`RECON_RUN` — `OPERATOR`까지)와 나눴다 — 재집계는 버킷을 지우고 다시 쌓아 리포트 · 정산서 초안의 숫자가 달라질 수 있다.
- **한 번에 UTC 하루 하나다**(15분 버킷 96개). 여러 날 · 15분 단위의 구간은 받지 않는다(그것은 여전히 워커의 환경 변수로).
- **호출 안에서 돈다**(비동기 큐 없음). 버킷 하나가 트랜잭션 하나라 호출 전체를 묶지 않는다 — 중간에 실패하면 앞의 버킷은 다시 만들어진 채이고 다시 부르면 된다(멱등).
- 받는 날의 규칙은 워커의 것과 같다 — 이미 다 집계된 날 · 게임 거래의 보존 창 안. 규칙 코드를 둘로 나눴다.
- **점검을 대신 돌리지 않는다** — 화면이 다시 돌리라고 안내하고 그 버튼이 옆에 있다.
- 화면의 자리는 집계 대조 점검 쪽뿐이다(목록 · 실행 한 건). 원장 점검 쪽에는 없다.
- 에이전트 세션에는 열지 않았다.

## 계약 변경 (`openapi/admin-api.json`)
- `rebuildAggregation` `POST /admin/aggregation-rebuilds` — 권한 `AGG_REBUILD` · 본문 `AggregationRebuildRequest{date, reason}` → 200 `AggregationRebuildResult{date, rangeStart, rangeEnd, bucketCount, memberRowCount, agentRowCount}` · 422 `AGG_REBUILD_NOT_AGGREGATED` · `AGG_REBUILD_OUT_OF_WINDOW`.

## 백엔드 — xgs-api-v2 (PR #144)
- [x] `domain/aggregation/AggregationRebuildService`(워커와 같은 `AggregationService.rebuild`를 부른다) · `AggregationRebuildController` · DTO 둘 · V0067
- [x] 감사 로그: 대상 종류 `agg_bucket` · 대상 ID 없음 · 뒤 상태에 날 · 구간 · 다시 만든 수
- [x] 테스트: `AggregationRebuildServiceTest` · `AggregationRebuildApiTest` · `MigrationIT`
- [x] `CLAUDE.md` · README · 스냅샷

## 프론트 — admin-frontend-v2 (PR #171)
- [x] `pnpm api:sync` · `features/checks`: `checksApi.rebuild` · `useRebuildAggregation` · `rebuild-error.ts` · `AggregationRebuildDialog`
- [x] 집계 대조 점검의 실행 목록의 "재집계" · 실행 한 건의 "이 날 재집계"(그 날짜로 채운다) — `AGG_REBUILD`가 있을 때만
- [x] 목 API `app/api/aggregation-rebuilds`(같은 규칙 — 목은 아무것도 바꾸지 않는다) · 사전 다섯 · 테스트 · README

## 완료 조건
- [x] 어긋난 버킷이 재집계로 게임 거래와 맞춰지고 그 날의 점검이 이상 없음으로 끝난다
- [x] 덜 집계된 날 · 거래 보존 창 밖의 날은 거절된다
- [x] `SUPER`가 아닌 계정은 부를 수 없다

## 하지 않는 것 · 알려진 한계
- 거래가 많은 날은 호출이 프록시의 시간 제한을 넘을 수 있다 — 서버는 끝까지 돌지만 응답을 못 받는다(화면은 "일부만 다시 만들어졌을 수 있다 — 다시 시도"로 안내한다).
- 같은 날을 동시에 두 번 돌리면 한쪽이 유일 제약으로 실패할 수 있다(다시 부르면 된다).
- 초안인 정산서는 재집계 뒤 확정할 때 `SETTLEMENT_DRAFT_STALE`로 걸릴 수 있다(다시 계산해 보고 확정한다 — 원래 있는 규칙). 확정된 정산서는 달라지지 않는다.
- 여러 날을 한 번에 · 에이전트나 통화로 좁힌 재집계 · 예약은 없다.

## 세션 로그
- 2026-12-22 백엔드 PR #144 · 프론트 PR #171. `gradle updateOpenApi build -PintegrationTests=true` 통과(로컬 Docker · 실패 0). 프론트 `format:check` · `typecheck` · `lint` · `test`(425 파일 · 3,178건).
- 2026-12-22 실제 앱(관리자 API jar · 로컬 PG · V0067 적용): 2026-12-19의 에이전트 버킷 한 줄의 베팅 금액을 일부러 +1000 → 집계 대조 점검 `DIFF`(2곳) → 재집계 200(버킷 96 · 회원 줄 2 · 에이전트 줄 2) → 그 날의 버킷이 고치기 전과 같은 값(해시 일치) → 점검 `CLEAN` / 같은 멱등 키로 다시 → 저장된 응답 / 덜 집계된 날 · 오늘 → 422 `AGG_REBUILD_NOT_AGGREGATED` / 보존 창 밖 → 422 `AGG_REBUILD_OUT_OF_WINDOW` / 없는 날짜 · 사유 없음 → 400 + 10013 / `OPERATOR` 계정 → 403 / 감사 로그.
- 2026-12-22 브라우저(프론트 백엔드 모드 · 운영자 계정): 집계 대조 점검 목록에 "재집계"(원장 점검 목록에는 없다) → 덜 집계된 날은 규칙의 문구(대화상자 그대로) → 다 집계된 날로 돌리면 대화상자가 닫히고 감사 로그에 성공 한 줄 → 실행 한 건의 "이 날 재집계"가 그 날짜로 채워져 열림.
- 보지 않은 것: 완료 알림의 문구를 브라우저에서(놓쳤다 — 단위 테스트로만) · 거래가 많은 날에 걸리는 시간 · 동시에 두 번 돌리기 · 중간에 실패한 재집계 · `AGG_REBUILD`가 없는 계정의 실제 화면 · 목 모드의 화면 · 한국어 밖의 네 언어.
- 백엔드 PR #144는 본문 파일을 쓰지 못한 채 올려 다른 PR의 본문으로 머지됐다 — 머지 뒤에 본문을 바로잡았다(코드 · 커밋 메시지는 맞다).
- 로컬 DB: V0067을 올렸다. 확인에서 2026-12-19의 버킷 한 줄을 일부러 바꿨다가 재집계로 되돌렸고(지금 값은 처음과 같다), 그 과정의 점검 실행(집계 대조 점검 #19 `DIFF` · #20 `CLEAN`)과 감사 로그 줄이 남았다. 워커가 돌면 #19가 운영 알림 한 줄이 된다.
