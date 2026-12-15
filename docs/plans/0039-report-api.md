# 0039 — 리포트 조회 API(버킷을 읽는 다섯 조회)

상태: done(2026-12-15 · xgs-api-v2 PR #78 시그니처 · #79 구현 · 사용자에게 따로 묻지 않고 정한 것은 아래 세션 로그) · 담당: 서버 · 앞선 계획서: 0038(15분 버킷 집계 잡) · 로드맵 R6

## 목적 (두 문장)
0038이 채우는 버킷(`agg_bucket` · `agg_member_bucket`)을 읽는 API가 없어 리포트 화면이 목으로만 돈다. 관리자 API에 축별 리포트 넷(에이전트 · 게임사 · 게임 · 회원)과 일별 리포트 하나를 더한다.

## 범위
- **하는 것**: 관리자 API 조회 다섯 · 권한 `REPORT_READ`(V0038) · 도메인 서비스와 SQL.
- **하지 않는 것**: **프론트 화면**(다음 계획서 — 기존 리포트 화면의 열은 포인트 이동 실적 등 버킷에 없는 값이 섞여 있어 옮기는 일이 따로다) · 상위 에이전트의 서브트리 롤업 · 활동 회원 수 · `agg_day_cache` · 내려받기 · 에이전트 API의 리포트 · 원장 기준 GGR.

## 계약 (시그니처 PR이 먼저)
모두 `GET` · 권한 `REPORT_READ`(`SUPER` · `OPERATOR` · `VIEWER`).

| 오퍼레이션 | 경로 | 한 줄 | 원천 |
|---|---|---|---|
| `listAgentReports` | `/admin/reports/agents` | 에이전트(ID · 이름) | `agg_bucket` |
| `listProviderReports` | `/admin/reports/providers` | 게임사(코드 · 이름) | `agg_bucket` |
| `listGameReports` | `/admin/reports/games` | 게임(ID · 이름 · 게임사 · 분류) | `agg_bucket` |
| `listMemberReports` | `/admin/reports/members` | 회원(ID · `walletId` · `externalUserId` · 에이전트) | `agg_member_bucket` |
| `listDailyReports` | `/admin/reports/daily` | 날짜(그 타임존의 하루) | `agg_bucket` |

**공통 파라미터**
- `from` · `to` — **날짜**(`2026-12-14` · 둘 다 필수 · 양끝 포함). 타임존의 그 날 00:00 ~ 다음 날 00:00을 UTC 구간으로 바꿔 `bucket_start`를 거른다. `from ≤ to` · **축별 넷은 31일까지 · 일별은 92일까지** — 어기면 400 + 10012.
- `timezone` — IANA 이름(선택). 없으면 **`agentId`를 줬을 때 그 에이전트의 타임존, 아니면 `UTC`**. 읽을 수 없으면 400 + 10013.
- `currency` — **필수**. 통화가 다른 금액은 더하지 않는다(합계 한 줄이 한 통화다).
- 조건(전체 일치): `agentId` · `providerCode` · `gameId` · `gameCategory` · (회원 리포트만) `memberId`.
- 축별 넷: `page` · `pageSize` · `sort`(`betAmount` 기본 · `paidAmount` · `ggr` · `betCount`) · `order`(`desc` 기본 · `asc`). 같은 값끼리는 축의 키 순.

**응답**
- 축별 넷: `{ items, total, page, pageSize, summary, timezone, rangeStart, rangeEnd, aggregatedUntil }`.
- 일별: `{ items, summary, timezone, rangeStart, rangeEnd, aggregatedUntil }` — 거래가 있는 날만 · 날짜 오름차순 · 한 줄에 `date`.
- `summary` — 조건에 맞는 **전체**(지금 쪽만이 아니다)의 합. 화면은 합계를 더해 만들지 않는다.
- `timezone` · `rangeStart` · `rangeEnd`(UTC 시각) — 서버가 실제로 쓴 값(화면의 타임존 라벨).
- `aggregatedUntil` — 집계가 여기까지 만들어졌다(UTC). 이 시각 뒤의 거래는 아직 리포트에 없다.
- **금액 묶음**(줄과 `summary`가 같다 · 금액은 실제 금액의 십진 문자열): `roundCount` · `betCount` · `betAmount`(취소를 빼지 않은 값) · `cancelAmount` · `validBetAmount`(= 베팅 − 취소) · `winAmount` · `paidAmount` · `excessAmount` · `bonusAmount` · `resettleRefundAmount` · `resettleRecoveryAmount` · `ggr`(= 유효 베팅 − 지급 + 재정산 회수 − 재정산 환불 − 보너스 · ERD §08의 정의에 취소를 뺀 것). 계산은 DB가 한다.

## 결정
1. **날짜는 타임존으로 해석한다**(D17) — 관리자 API의 다른 목록(UTC 시각)과 다르다. 리포트는 "하루"가 뜻이 있는 조회다. 운영자가 여러 에이전트를 함께 볼 때는 고른 타임존(없으면 UTC) 하나로 본다.
2. 에이전트 리포트의 한 줄은 **그 에이전트 자신의 실적**이다(하부를 더하지 않는다).
3. 이름(에이전트 · 게임사 · 게임 · 회원)은 지금의 행에서 읽는다 — 행이 없으면 null(버킷에 외래 키가 있어 지금은 생기지 않는다). 게임의 분류는 버킷에 복사된 값(당시 기준)이라 한 게임이 기간 안에 분류가 바뀌었으면 줄이 둘이다.
4. 새 인덱스 없음 — 읽기는 `bucket_start` 범위(PK의 첫 열 · 월 파티션)다. 기간 상한이 읽는 양의 상한이다.
5. 버킷이 없는 기간은 빈 목록 + 0인 합계다(오류가 아니다).

## 알려진 한계
- 집계 잡이 따라오지 않은 구간은 리포트에 없다(`aggregatedUntil`로 드러난다) · 진행 표시의 시작(V0037 적용 시각) 앞은 재집계해야 나온다.
- 조건 없는 넓은 기간은 그 기간의 버킷을 전부 읽는다(설계 규모에서의 응답 시간은 재지 않았다 — `agg_day_cache`가 그 답이다).
- 활동 회원 수 · 서브트리 롤업 · 포인트 이동 실적(레거시 화면의 열)은 없다.
- 타임존의 오프셋이 15분 단위가 아니면(역사적 값) 버킷은 시작 시각으로 날에 든다.

## 서버 — xgs-api-v2
- [x] 시그니처 PR: `ReportController`(본문 501) · DTO · `openapi/admin-api.json` · V0038(권한)
- [x] 구현: `domain/report`의 `ReportQueryService` · `ReportRepository` · 테스트(서비스 · 실제 DB · API)
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 실 DB에서 콜백 앱 → 워커 집계 → 관리자 API 다섯 조회의 값이 버킷과 맞는지 · 타임존에 따라 날이 갈리는지

## 프론트 — admin-frontend-v2
없다(다음 계획서).

## 통합 검증 (상위 폴더)
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0038에 이어. 사용자에게 따로 묻지 않고 정한 것: 권한을 새로 둔다(`REPORT_READ` — 거래 조회 권한과 나눈다) · 축마다 오퍼레이션 하나(한 줄의 형태가 달라서) · 날짜 + 타임존으로 받는다(없으면 에이전트의 타임존 또는 UTC) · 통화 필수 · 기간 상한 31일 / 92일 · GGR의 정의(취소를 뺀다) · 프론트는 다음 계획서.
- 2026-12-15 xgs-api-v2 — 시그니처(PR #78 · V0038) → 구현(PR #79) 머지. 구현하며 더 정한 것: 타임존은 **지역 이름만** 받는다(`+09:00` · `GMT+9` 같은 오프셋 표기는 자바와 PostgreSQL이 부호를 반대로 읽어 일별의 날이 어긋난다 → 400 + 10013) · 에이전트에 적힌 타임존이 틀리면 UTC로 읽는다.
  - **확인한 것**: 전체 빌드(통합 테스트 포함) 통과 — `ReportIT` 7(축마다의 묶음 · 합계 · 유효 베팅과 GGR · 조건 · 정렬과 쪽 · 타임존에 따라 갈리는 날) · `ReportQueryServiceTest` 7 · `ReportApiTest` 6. 실제 DB(콜백 앱 → 워커 jar의 집계 → 관리자 API jar · 개발 시드의 `viewer`): 다섯 조회의 줄과 합계가 버킷과 같음(베팅 3건 220 · 취소 70 · 유효 150 · 지급 50 · GGR 100 · 라운드 2) · `agentId`만 주면 그 에이전트의 타임존으로 구간이 바뀜(응답의 `timezone` · `rangeStart`) · 같은 버킷이 UTC로는 12-15, 뉴욕으로는 12-14이고 뉴욕의 12-15만 보면 빈 목록 · 다른 통화 · 다른 에이전트는 빈 목록 + 0인 합계 · 40일 → 10012 · `+09:00` → 10013 · 통화 없음 → 10013 · 세션 없음 → 401 · `REPORT_READ`가 세 역할에 있음 · 관리자 API 로그 ERROR 0. 확인 뒤 로컬 DB는 시드 상태로 되돌렸다.
  - **확인하지 못한 것**: 설계 규모의 응답 시간 · 여러 쪽에 걸친 정렬과 줄이 여럿인 리포트(실제 DB — 통합 테스트로만 · 실제 DB의 버킷은 한 줄이었다) · 권한이 없는 계정의 403(실제 DB — 세 역할 모두 권한이 있어 API 테스트로만) · 프론트 화면 · GitHub Actions.
  - **남은 것**: 프론트의 리포트 화면(다음 계획서 — 기존 화면의 포인트 이동 실적 열은 버킷에 없다) · 활동 회원 수 · 서브트리 롤업 · `agg_day_cache` · 버킷과 원장의 대조.
