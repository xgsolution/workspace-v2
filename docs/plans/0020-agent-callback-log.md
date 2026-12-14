# 0020 — 에이전트 콜백 로그 조회와 화면

상태: agreed(2026-12-14 · 결정 1 · 2는 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0018(콜백 전송기) · 0019(재시도 · 수동 재전송) · ERD: §06 `agent_callback` · `agent_callback_attempt`

## 목적 (두 문장)
콜백 로그와 수동 재전송 API는 있지만 운영자가 볼 길이 없어, 끝내 실패한 콜백을 찾으려면 DB를 열어야 한다. **콜백 로그를 기간으로 조회하는 API(목록 · 상세)와 화면을 만들고, 상세에 수동 재전송 버튼을 붙인다.**

## 범위
- **하는 것**: 관리자 API 둘(목록 — 커서 방식 · 상세 — 시도 이력과 요청 본문) · 인덱스(V0026) · 화면(`/transaction/callback` — 백엔드 모드의 목록 · 상세 · 재전송 대화상자).
- **하지 않는 것**: 에이전트의 응답 본문(저장하지 않는다) · 게임 거래 화면과의 링크(게임 거래 조회가 아직 없다) · 실패율 통계 · 알림 · 여러 건 한꺼번에 재전송 · 목 모드의 새 목(목 모드는 레거시 화면 그대로다).

## 결정
1. **조회 권한은 기존 `TXN_READ`다**(사용자). 마이그레이션으로 권한을 늘리지 않는다 — `SUPER` · `OPERATOR` · `VIEWER`가 이미 갖고 있다. 재전송은 0019의 `CALLBACK_RESEND` 그대로다.
2. **상세에 저장된 요청 본문을 보여 준다**(사용자). jsonb가 다시 적은 글 그대로다. 목록에는 싣지 않는다.
3. **목록은 커서 방식이고 기간이 필수다**(워크스페이스 규칙 — 일 파티션 테이블). `GET /admin/agent-callbacks`(`listAgentCallbacks`): `from`(이상) · `to`(미만) — UTC 시각 · 둘 다 필수 · `from < to` · **7일까지**(어기면 400 + 10012 `Invalid search period`). 최신 순(`created_at` 내림차순 → `callback_id` 내림차순). `limit` 1~100(기본 50) · `cursor`(불투명 글자열 — 마지막 줄의 시각과 ID · 모양이 틀리면 400 + 10013). 건수를 세지 않는다. 관리자 API의 첫 커서 목록이다.
4. **조건**: `agentId` · `kind` · `status` · `txnId` — 모두 전체 일치. 라운드 ID 조건은 넣지 않는다(맞는 인덱스가 없다).
5. **목록의 한 줄**(`AgentCallbackSummary`): 콜백 ID · 만든 시각 · 에이전트(ID · 이름) · 종류 · 상태 · 보낸 횟수 · 에이전트가 답한 코드 · 다음 재시도 시각 · 거래 ID · 라운드 ID · 상관관계 ID · **`resendable`**(지금 수동 재전송을 받는가 — 서버가 판정한다: `FAILED`이고 `BALANCE` · `DEBIT`이 아니고 본문이 있다. 화면은 이 값으로만 버튼을 그린다).
6. **상세**(`GET /admin/agent-callbacks/{callbackId}` · `getAgentCallback`): 한 줄의 값 + 에이전트가 답한 잔액(십진 문자열) + 요청 본문 + 시도 이력(`attemptNo` · 보낸 시각 · HTTP 상태 · 걸린 시간 · 실패의 이름). 없으면 404. `callback_id`만으로 찾는다(0019 결정 13과 같다).
7. **인덱스 둘**(V0026):
   - `agent_callback_created_ix (created_at, callback_id)` — 기간 목록의 정렬 · 커서. 에이전트 · 종류 조건은 이 인덱스를 읽으며 거른다.
   - `agent_callback_unsettled_ix (created_at, callback_id) WHERE status IN ('FAILED','RETRYING')` — 운영자가 주로 보는 "끝내 실패한 것 · 재시도 중인 것". 드문 줄이라 작다.
   `txnId` 조건은 기존 `agent_callback_txn_ix`를 쓴다. `SUCCESS` · `RETRY_SUCCESS` 조건과 에이전트 조건은 기간(최대 7일)을 읽으며 거른다.
8. **화면**은 레거시 목 화면과 같은 주소(`/transaction/callback`)를 쓴다 — 목 모드는 레거시 `features/callback-logs` 그대로, 백엔드 모드는 새 `features/agent-callback-list`(목 없음 — `agent-list` · `member-list`와 같은 방식).
   - 목록: 조건은 주소에 둔다(기간은 UTC 날짜 둘 — 기본은 어제 ~ 오늘 · 7일까지). 페이지 번호 대신 이전 / 다음. 줄을 누르면 상세.
   - 상세(`/transaction/callback/[callbackId]`): 값 · 시도 이력 · 요청 본문. `resendable`이고 `CALLBACK_RESEND`가 있으면 "재전송" 버튼 → 사유를 받는 대화상자 → 결과를 그 자리에 적고(전송이 실패해도 200 — `outcome`) 상세와 목록을 다시 받는다.
   - 시각은 UTC로 적는다. 에이전트 이름은 `AGENT_READ`가 있을 때만 에이전트 상세로 가는 링크다.
9. **백엔드 모드의 메뉴**: `config/backend-screens.ts`에 `/transaction/callback` → `TXN_READ`.

## 알고 있는 한계
- 지금 콜백 로그에 쌓이는 것은 연결 시험(BALANCE)뿐이다 — POST 콜백을 보내는 파이프라인이 없다. 재전송할 수 있는 줄은 운영에서 아직 생기지 않는다.
- 에이전트 조건 · 성공 상태 조건은 전용 인덱스가 없다 — 기간을 읽으며 거른다. 하루 건수가 커지면 `(agent_id, created_at)` 인덱스를 검토한다.
- 상세와 재전송은 `callback_id`만으로 찾아 파티션마다 탐침한다.
- 커서는 "그 줄보다 오래된 것"이다 — 보는 사이에 새 줄이 생겨도 겹치거나 빠지지 않지만, 이미 본 줄의 상태가 바뀐 것은 다시 받아야 보인다.
- 요청 본문에는 에이전트 쪽 회원 ID와 금액이 있다 — `TXN_READ`가 있는 사람은 본다.

## 계약 변경 — xgs-api-v2 시그니처 PR
- [ ] `GET /admin/agent-callbacks` — `listAgentCallbacks` · `TXN_READ` → `CursorResponse<AgentCallbackSummary>` · 400(10012 · 10013)
- [ ] `GET /admin/agent-callbacks/{callbackId}` — `getAgentCallback` · `TXN_READ` → `AgentCallbackDetail` · 404
- [ ] 본문 501 · `openapi/admin-api.json` 갱신 → 머지

## 서버 — xgs-api-v2
- [ ] V0026(인덱스 둘) · `domain/agent`: 조회 모델 · 리포지토리의 목록(키셋) · 상세 · `AgentCallbackQueryService`
- [ ] 컨트롤러 본문(기간 검사 · 커서 읽기)
- [ ] 테스트: 기간 · 커서 · 조건 · `resendable` · 실 DB에서 키셋(겹치지 않고 빠지지 않는다) · 상세의 시도 이력
- [ ] 완료 조건: `./gradlew build`(통합 테스트 포함) · 스냅샷 일치 · 실 DB에서 조회

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync` · `features/agent-callback-list`(schema · list-params · api · queries · 목록 · 상세 · 재전송 대화상자) · 페이지 둘 · `backend-screens` · 사전 5개 언어 · 테스트 · README · `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [ ] 화면 → 관리자 API → 실 DB: 목록(기간 · 조건 · 다음) · 상세 · 재전송(가짜 에이전트 서버) · 권한
- [ ] 로드맵 · ERD(인덱스) · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 조회 권한과 요청 본문 노출을 사용자에게 묻고 계획서를 썼다(`TXN_READ` · 보여 줌). 레거시 목 화면이 같은 주소에 있어 `agent-list` 방식(모드로 가르기 · 새 목 없음)으로 한다. 다음은 xgs-api-v2 시그니처 PR.
