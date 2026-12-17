# 0097 — 에이전트 쪽 관리자 로그인 ③ 거래 · 리포트 조회를 세션의 에이전트로 좁히기 (API)

상태: done(2026-12-17 · 사용자 결정 2026-12-17) · 담당: 서버 @minjongi · 앞선 계획서: 0095(`AgentScope` · 에이전트 · 회원)

## 목적 (두 문장)
에이전트 쪽 관리자의 세션이 자기 에이전트와 그 모든 하부의 거래 기록(게임 거래 · 라운드 · 포인트 이동 · 에이전트 콜백 · 게임 세션 · 거래 오류 · 원장)과 리포트를 읽게 한다. 운영자 세션의 응답은 바뀌지 않는다.

## 사용자 결정 (2026-12-17)
- 게임 거래 · 라운드 · 포인트 이동 내역 · 리포트에 더해 **에이전트 콜백 내역 · 게임 세션 · 거래 오류(조회만) · 원장**을 함께 연다. 게임사 콜백 원문 로그는 열지 않는다(묻지 않은 것 — 운영자에게만).
- **리포트는 에이전트 조건이 없으면 자기 + 하부 전체가 기준이다** — 줄과 합계가 범위 안의 실적을 합친 것이고, `agentId` 조건으로 그 안의 한 에이전트만 본다.

## 결정 (구현)
1. 범위는 0095의 `AgentScope` 그대로다 — 컨트롤러가 세션에서 만들어 넘기고 리포지토리가 SQL의 조건으로 건다(읽은 뒤에 거르지 않는다). 목록은 조회 조건(각 `…Search`)에 범위를 실어 넘기고(범위 없이 만든 조건은 전체다 — 운영자 · 기존 호출), 한 건 조회는 범위를 인자로 받는다.
2. **여는 오퍼레이션 열일곱**(`@AgentScoped` · 권한은 그대로):
   - `TXN_READ` 열둘 — `listGameTransactions` · `getGameTransaction` · `listGameRounds` · `listOpenGameRounds` · `getGameRound` · `listPointTransfers` · `getPointTransfer` · `listAgentCallbacks` · `getAgentCallback` · `listGameSessions` · `listGameTransactionErrors` · `listAssetLogs`
   - `REPORT_READ` 다섯 — `listAgentReports` · `listProviderReports` · `listGameReports` · `listMemberReports` · `listDailyReports`
3. **범위를 거는 열**: 그 줄의 에이전트다 — 게임 거래 · 라운드 · 포인트 이동 · 에이전트 콜백 · 버킷은 줄의 `agent_id`, 게임 세션은 회원의 에이전트, **원장은 줄의 행위 에이전트(`asset_log.agent_id`)**다. 원장의 월렛 줄에는 그 월렛 통화의 마스터 · 그룹 번호와 앞 · 뒤 잔액이 실린다(월렛을 함께 쓰는 다른 에이전트의 줄은 보이지 않는다 — 그 에이전트가 범위 밖이면).
4. **범위 밖은 "없는 것"이다**(0095와 같다) — 한 건은 404 + 10005, 범위 밖을 가리키는 조건(`agentId` · `memberId` …)은 빈 목록, 리포트는 빈 목록 + 0인 합계.
5. **리포트의 타임존**: 요청의 `timezone` → `agentId`의 타임존(에이전트 세션에서는 범위 안의 에이전트일 때만) → **에이전트 세션이면 자기 에이전트의 타임존** → UTC. 운영자 세션은 그대로다(끝이 UTC).
6. 쓰기는 열지 않는다 — 콜백 수동 재전송 · 거래 오류의 정리 · 환불은 운영자만이다(에이전트 역할에 그 권한이 없고 표시도 붙이지 않는다). 콜백 한 줄의 `resendable`은 서버 값 그대로 나간다(누를 권한이 없다).
7. 응답의 형태는 그대로다(스냅샷은 `x-agent-scoped: true`와 설명만 는다). 마이그레이션 · 새 인덱스 없음 — 범위의 조건은 `agent_id IN (서브트리)`이고 각 표의 에이전트 인덱스(있는 곳) 또는 기간을 읽으며 거른다.

## 서버 — xgs-api-v2
- [x] `domain`: 조회 조건 여덟(`GameTxnSearch` · `GameTxnErrorSearch` · `GameRoundSearch` · `GameRoundOpenSearch` · `PointTransferSearch` · `AgentCallbackSearch` · `GameSessionSearch` · `AssetLogSearch`)과 `ReportSearch`에 범위 · 리포지토리의 WHERE · 한 건 조회 넷(거래 · 라운드 · 포인트 이동 · 콜백)의 범위 · 리포트의 타임존
- [x] `app-admin-api`: 컨트롤러 열일곱 메서드 · `@AgentScoped` · 스냅샷
- [x] 테스트: API(에이전트 세션이 범위를 넘긴다 · 열린 오퍼레이션 목록 · 쓰기는 403) · IT(시드 위에서 표마다 범위) · `CLAUDE.md`
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에서 에이전트 계정으로 자기 · 하부의 줄만 보이고 그 밖은 404 · 빈 목록, 운영자는 그대로

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵

## 하지 않는 것
게임사 콜백 원문 로그 · 점검 결과 · 감사 로그 · 로그인 이력 · 정산서 · 충전 · 월렛(④) · 계정 관리(⑤) · 에이전트 세션의 쓰기(재전송 · 정리 · 환불) · 하부별 소계.

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 서버 — 구현 · 머지(xgs-api-v2 PR #106).
  - **확인한 것**: Docker `gradle build :persistence:test :domain:test -PintegrationTests=true` 통과 — 표마다의 조회 IT 여덟에 더한 범위 테스트 · `AgentAdminScopedReadsApiTest`(세션 → 범위 전달 · 쓰기 403 · 운영자는 전체) · `AgentAdminSessionApiTest`의 열린 오퍼레이션 목록. 스냅샷은 `x-agent-scoped: true` 열일곱 줄만 늘었다. 로컬 실제 DB(curl): `alpha.admin` · `beta.staff`가 콜백 내역 · 게임 세션 · 원장에서 자기 + 하부의 줄만 받고, 범위 밖 `agentId` 조건은 빈 목록, 범위 밖 콜백 한 건은 404, 게임사 콜백 로그 · 콜백 재전송은 403, 조건 없는 리포트의 타임존이 자기 에이전트의 것. 운영자의 응답은 그대로.
  - **도중에 고친 것**: `ReportRepository`의 연달은 문서 주석 둘(`-Werror`) · 옛 시그니처를 목으로 쥐던 단위 테스트 둘(`ReportQueryServiceTest` · `GameRoundQueryTest` — 첫 전체 빌드가 뒤의 것에서 실패했다).
  - **구현이 고른 것**: 목록의 범위를 조회 조건 레코드(`…Search.scope` · `withScope`)에 실었다 — 범위 없이 만드는 옛 생성자는 전체(`ALL`)다. 한 건 조회 넷은 범위를 인자로 받는다. 원장은 줄의 행위 에이전트로 좁힌다(월렛을 함께 쓰는 범위 밖 에이전트의 줄은 보이지 않는다). 리포트의 타임존은 범위 밖 에이전트의 것을 읽지 않고 에이전트 세션이면 자기 에이전트의 타임존으로 떨어진다. 오퍼레이션의 설명 문장은 고치지 않았다.
  - **확인하지 못한 것**: 로컬 DB에 게임 거래 · 라운드 · 포인트 이동 · 거래 오류 · 버킷의 줄이 없어 그 표들의 범위는 통합 테스트로만 봤다. 하부가 많은 에이전트 · 넓은 기간의 조회 시간. GitHub Actions.
  - **남은 것**: 콜백 한 줄의 `resendable`은 에이전트 세션에도 서버 값 그대로 나간다(재전송은 403 — 화면은 권한으로 버튼을 감춘다).
- 2026-12-17 워크스페이스 — 닫음.
