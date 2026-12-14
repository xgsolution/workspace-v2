# 0019 — 에이전트 콜백 자동 재시도 워커 + 수동 재전송

상태: done(2026-12-14 · 결정 1 · 2는 사용자가 고름 — 나머지는 ERD와 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 앞선 계획서: 0018(콜백 전송기) · 0017(콜백 서명) · ERD: §06 `agent_callback` · `agent_callback_attempt`

## 목적 (두 문장)
전송기(0018)는 콜백을 한 번 보내고 끝이라, 에이전트가 잠깐 죽어 있으면 당첨 · 라운드 종료 콜백이 그대로 사라진다. **답을 받지 못한 콜백을 큐에 두고 워커가 ERD의 일정대로 다시 보내며**, 끝내 실패한 건은 운영자가 한 건씩 다시 보낼 수 있게 한다.

## 범위
- **하는 것**: 재시도 큐에 넣기(전송기 — 부르는 쪽이 재시도를 청한 콜백만) · 재시도 규칙(일정 · 대상 결과 · 대상 종류) · 워커 잡(`app-worker`) · 시도 이력 · 관리자 API 하나(끝내 실패한 콜백 한 건 재전송) · 권한 `CALLBACK_RESEND`(V0025).
- **하지 않는 것**: 화면(콜백 로그 목록 화면이 아직 없다 — 재전송은 API만 생긴다) · 콜백 로그 조회 API · **재시도가 성공했을 때 게임 거래의 잔액을 채우는 일**(파이프라인이 없다 — ERD §06 "성공 시 채운다"는 파이프라인을 만들 때 잇는다) · POST 콜백의 본문 만들기 · 게임사 콜백 파이프라인 · 실패율 알림(마스터플랜의 "5분 5%").

## 결정
1. **답을 받지 못한 것만 재시도한다**(사용자). `TIMEOUT` · `CONNECT_FAILED` · `HTTP_ERROR` · `INVALID_RESPONSE` · `BLOCKED_ADDRESS`가 대상이다. 에이전트가 거절 코드로 답한 것(`REJECTED`)은 에이전트의 판단이므로 바로 `FAILED`다. 재시도 중에 콜백 URL이 지워져 있으면(`NOT_CONFIGURED`) 실패한 시도 한 번으로 센다.
2. **범위는 워커 + 수동 재전송 API**(사용자).
3. **무엇을 재시도할지는 부르는 쪽이 청한다** — `AgentCallbackRequest`에 재시도 여부를 싣는다(전송기는 판단하지 않는다는 0018의 원칙 그대로). 다만 **`BALANCE` · `DEBIT`은 청해도 받지 않는다**(만들 때 예외) — 잔액 조회는 다시 물으면 되고, 베팅 차감의 실패는 "베팅 미성립"이라 나중에 다시 빼면 안 된다(api-analysis의 재전송 규칙). 연결 시험은 재시도하지 않는다.
4. **일정은 ERD §06 그대로다**: 실패 뒤 1분 → 5분 → 10분 → 30분 → 1시간 × 23. 재시도 27번(처음 것까지 28번 보낸다 · 약 24시간 46분). 다 쓰면 `FAILED`로 끝난다("운영 큐" — 지금은 콜백 로그의 `FAILED`와 워커의 WARN 로그다).
5. **상태**(V0006의 CHECK 그대로 · 마이그레이션 없음): 처음에 성공 `SUCCESS` · 재시도를 기다림 `RETRYING`(`next_retry_at`) · 재시도로 성공 `RETRY_SUCCESS` · 끝 `FAILED`. 시도마다 `agent_callback_attempt` 한 줄(`attempt_no`)이고 `agent_callback.attempt_count`가 보낸 횟수다.
6. **재시도는 저장된 본문(`request_body`)을 다시 보낸다.** jsonb가 다시 적은 글이라 **뜻은 같고 바이트(공백 · 키 순서)는 처음과 다르다** — 서명은 보낼 때마다 다시 한다(0017). 그래서 본문이 JSON이 아니면 큐에 넣지 않는다(`FAILED` + WARN). 본문은 가리지 않고 저장한다 — 콜백 본문에는 비밀 값이 없다(키 · 서명은 헤더다). 본문에 비밀 값을 넣게 되면 이 결정을 다시 봐야 한다.
7. **재시도는 그때의 연동 정보로 보낸다** — 콜백 URL · API 키 · 서명 키를 보낼 때마다 다시 읽는다(주소를 고치면 다음 재시도가 새 주소로 간다). 에이전트의 상태(비활성)는 보지 않는다.
8. **가져가기는 임대다.** 워커는 때가 된 줄을 `FOR UPDATE SKIP LOCKED`로 잡아 `next_retry_at`을 2분 뒤로 밀고(짧은 트랜잭션) 풀어 준 뒤에 보낸다 — 전송을 DB 트랜잭션 안에서 하지 않고, 워커가 둘이어도 한 줄을 한 번만 보내며, 보내다 죽으면 2분 뒤 다른 워커가 다시 잡는다(그 시도는 이력에 없다 — 에이전트는 같은 콜백을 두 번 받을 수 있다. 콜백은 원래 멱등이어야 한다). 만료는 DB 시각으로 본다.
9. **워커 잡**: 10초마다(`XS_CALLBACK_RETRY_POLL_MS`) 한 번에 100줄까지(`XS_CALLBACK_RETRY_BATCH`) 가져가 동시에 16건까지 보낸다. `XS_CALLBACK_RETRY_ENABLED=false`로 끈다. 서명 키를 풀지 못하는 등 예외로 끝난 줄은 시도로 세지 않고 임대가 끝나면 다시 잡힌다(ERROR 로그 — 설정을 고치면 이어진다). 워커에 `XS_SECRET_KEY`와 `XS_CALLBACK_*`가 필요하다.
10. **순서는 지키지 않는다.** 같은 에이전트의 콜백이 재시도로 뒤바뀌어 도착할 수 있다.
11. **수동 재전송**: `POST /admin/agent-callbacks/{callbackId}/resend`(`resendAgentCallback` · 권한 `CALLBACK_RESEND` · 사유 필수 · 감사 대상 `AGENT_CALLBACK`). **`FAILED`인 콜백만**(`CALLBACK_NOT_FAILED` — 성공했거나 재시도 중인 것은 안 된다) · **`BALANCE` · `DEBIT`은 안 된다**(`CALLBACK_NOT_RESENDABLE` — 저장된 본문이 없는 것도). 한 번 보내고 결과를 답한다 — 성공하면 `RETRY_SUCCESS`, 실패하면 그대로 `FAILED`(큐로 돌아가지 않는다). 전송이 실패해도 200이고 결과는 `outcome`이다. 없는 콜백은 404.
12. **권한 `CALLBACK_RESEND`**(V0025)는 `SUPER` · `OPERATOR`에게 준다 — 끝내 실패한 콜백을 다시 보내는 것은 운영 담당자의 일이다(충전 실행도 운영 담당자가 한다).
13. `callback_id`만으로 찾는다 — 일 파티션(보존 60일)마다 PK 인덱스를 탐침한다. 수동 조작 한 건이라 받아들인다(새 인덱스 없음). 워커의 조회는 기존 부분 인덱스 `agent_callback_retry_ix`를 쓴다.

## 알고 있는 한계
- **지금은 큐에 들어올 것이 없다** — 재시도를 청하는 쪽(POST 콜백을 보내는 파이프라인)이 아직 없다. 워커는 돌지만 빈 큐를 본다. 테스트와 로컬 확인은 전송기를 직접 불러 넣은 줄로 한다.
- 재시도가 성공해도 그 사실을 아는 것은 콜백 로그뿐이다 — 게임 거래의 전 · 후 잔액을 채우는 연결은 없다.
- 임대 중에 워커가 죽으면 같은 콜백이 한 번 더 간다(결정 8).
- 죽어 있는 에이전트 하나의 큐가 길면 그 5초짜리 시간 초과들이 한 묶음(동시 16)을 차지해 다른 에이전트의 재시도가 그만큼 늦는다. 에이전트별 격리는 없다.
- 수동 재전송은 화면이 없어 API를 직접 불러야 한다.

## 계약 변경 — xgs-api-v2 시그니처 PR
- [x] `POST /admin/agent-callbacks/{callbackId}/resend` — `resendAgentCallback` · `CALLBACK_RESEND` · 본문 `ResendAgentCallbackRequest`(`reason`) → `AgentCallbackResendResult` · 404 · 422 `CALLBACK_NOT_FAILED` · `CALLBACK_NOT_RESENDABLE`
- [x] V0025(권한) · 본문 501 · `openapi/admin-api.json` 갱신 → 머지

## 서버 — xgs-api-v2
- [x] `domain/agent`: `AgentCallbackRetryPolicy`(일정 · 대상 결과) · `AgentCallbackKind.retryable()` · `AgentCallbackRequest`의 재시도 여부 · 전송기의 큐 넣기와 재전송 · `AgentCallbackLogRepository`(임대 · 시도 기록) · `AgentCallbackRetryService`(한 묶음 돌리기 · 수동 재전송)
- [x] `app-worker/callback/AgentCallbackRetryJob` · 설정(`xs.agent-callback.retry.*` · 워커의 `xs.secret-key` · `xs.agent-callback.*`) · `.env.example`
- [x] 컨트롤러 본문
- [x] 테스트: 일정 · 대상 결과 · 큐 넣기 · 실 DB에서 임대(두 번 잡히지 않는다) · 재시도 성공 · 다 쓰면 FAILED · 수동 재전송의 규칙
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 스냅샷 일치 · 실 DB + 워커 jar + 가짜 에이전트 서버로 재시도가 실제로 도는 것

## 프론트 — admin-frontend-v2
- 없음(화면이 없다). 스냅샷 사본은 다음 `pnpm api:sync` 때 따라온다.

## 통합 검증 (상위 폴더)
- [x] 워커 → 가짜 에이전트 서버: 죽어 있다 살아난 서버에 재시도가 도착 · 서명 · 시도 이력 · 수동 재전송
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 거절 응답의 재시도 여부와 범위를 사용자에게 묻고 계획서를 썼다(답을 못 받은 것만 · 워커 + 수동 재전송 API). 일정은 ERD §06 그대로. 다음은 xgs-api-v2 시그니처 PR.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #46(V0025 · 본문 501) → 구현 PR #47. 빌드(통합 테스트 포함) 실패 0 · 573 테스트 · `openapi/`는 #46 그대로. 새 인덱스 없음(워커는 `agent_callback_retry_ix`).
- 2026-12-14 xgs-api-v2 로컬 확인(실 DB · V0025 적용 + 워커 jar(간격 3초) + 관리자 API jar + 호스트의 가짜 에이전트 서버): 죽어 있을 때 워커가 2번째 시도(`CONNECT_FAILED`)를 적고 약 5분 뒤로 미룸 · 살아난 뒤 `RETRY_SUCCESS`(가짜 서버가 받은 `POST /cb/credit`의 서명 되검증 OK · 키 일치 · 본문은 jsonb가 다시 적은 글) · 27번 보낸 줄의 28번째 실패 → `FAILED` + 워커의 gave up 로그 · 수동 재전송(`ops1`): 죽어 있을 때 `FAILED` 그대로(29) → 살아난 뒤 `RETRY_SUCCESS`(30) → 한 번 더는 422 `CALLBACK_NOT_FAILED` · DEBIT은 422 `CALLBACK_NOT_RESENDABLE` · 없는 콜백 404 · 사유 없음 400 · `viewer` 403 · 감사 로그(대상 `AGENT_CALLBACK` · 사유 · 결과) · 키 · 서명 키 원문은 워커 로그 · 관리자 로그 · 콜백 로그에 0건 · 워커 ERROR 0.
- 2026-12-14 워크스페이스 — 마감. **확인하지 못한 것**: 전송기가 큐에 넣는 길의 실 환경 확인(청하는 코드가 없어 로컬 확인의 줄은 DB에 직접 넣었다 — 그 길은 통합 테스트로 확인) · 워커 둘의 동시 실행(임대는 한 프로세스에서 두 번 가져가기로만) · 1시간 간격까지 실제로 기다려 보는 것(때는 `next_retry_at`을 당겨서 확인) · GitHub Actions. **남은 것**: 재시도를 청하는 쪽(게임사 콜백 파이프라인 · POST 콜백의 본문) · 재시도 성공을 게임 거래의 잔액에 잇기 · 콜백 로그 조회 API와 화면(수동 재전송 버튼이 거기 붙는다) · 실패율 알림 · 에이전트별 격리.
