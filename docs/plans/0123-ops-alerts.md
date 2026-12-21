# 0123 — 운영 알림

상태: done (2026-12-21) · 담당: 백엔드 @minjongi · 로드맵 R6 · 앞선 계획서: 0010(노출액 — "알림은 R6"으로 미뤘던 것) · 0042 · 0043(점검 — "알림은 없다") · 0019(콜백 재시도 — 끝내 실패한 콜백) · 0031 · 0034(거래 오류) · 화면은 0124

## 무엇을 · 왜
운영자가 봐야 하는 사건은 이미 표에 남는다 — 어긋난 점검, 한도를 넘은 노출액, 끝내 실패한 에이전트 콜백, 거래 오류. 그런데 누가 그 화면을 열어 보기 전에는 아무도 모른다. 그 사건들을 한 곳(알림)에 모으고, 원하면 밖(웹훅)으로도 한 번 알린다.

## 사용자 결정 (2026-12-21)
1. **채널 — 관리자 사이트 안 + 웹훅.** 알림은 DB에 남고 화면에서 보고 확인한다. 웹훅 주소가 설정돼 있으면 같은 내용을 한 번 보낸다(없으면 화면에만).
2. **신호 넷** — 점검의 차이 · 실패 / 노출액 80%(경고) · 120%(즉시) — 하루 한 번의 스냅샷 기준 · 막지 않는다 / 끝내 실패한 에이전트 콜백 / 거래 오류 발생.
3. **권한 — 조회는 플랫폼 역할 셋 모두, 확인은 `SUPER`만.**
4. **반복 — 일어날 때마다 새 줄**(묶지 않는다).

## 내가 둔 가정 (사용자에게 묻지 않았다)
- 웹훅 본문은 `{"text": "…"}` 하나다(슬랙 · 팀즈류의 수신 웹훅 형식). 글은 한국어 한 줄. 서명 · 인증 헤더는 없다(주소가 비밀 값이다).
- 웹훅 주소 · 임계(0.8 · 1.2)는 **워커의 환경 변수**다(`XS_ALERT_*`) — 관리자 쓰기가 없다.
- 심각도: 점검의 `DIFF` · 노출액 120% = `CRITICAL`, 그 밖(점검의 `FAILED` · 노출액 80% · 콜백 실패 · 거래 오류) = `WARNING`.
- 웹훅 설정이 없을 때 적힌 알림은 나중에 설정이 생겨도 나가지 않는다(지난 알림을 쏟아 내지 않는다).
- 에이전트 세션에는 열지 않는다(운영자의 것).

## 계약 변경
- 새 오퍼레이션 둘: `listAlerts` `GET /admin/alerts`(권한 **`ALERT_READ`** · 커서 방식 · 기간 없음 · 조건 `state`(`OPEN`|`ACKED`) · `severity` · `kind` · `agentId` — 전체 일치) · `ackAlert` `POST /admin/alerts/{alertId}/ack`(권한 **`ALERT_ACK`** · 본문 `note?` 500자 · 응답은 바뀐 알림).
- 한 줄(`AlertEntry`): `alertId` · `kind`(여덟) · `severity` · `createdAt` · `occurredAt` · `agentId?` · `agentName?` · `refType?` · `refId?` · `currency?` · `amount?` · `limitAmount?` · `issueCount?` · `subject?` · `ackedAt?` · `ackedBy?` · `ackedByLoginId?` · `ackNote?` · `webhookState`(`NONE`|`PENDING`|`SENT`|`FAILED`).
- 422 `ALERT_ALREADY_ACKED` · 없는 알림 404 + 10005 · 형태 오류 400 + 10013.
- 권한 둘(V0061): `ALERT_READ` — `SUPER` · `OPERATOR` · `VIEWER` / `ALERT_ACK` — `SUPER`.

## 결정 (구현)
1. **알림은 옮겨 적은 것이다.** 워커(`AlertJob` · 1분마다 · `XS_ALERT_POLL_MS`)가 소스 표의 최근 줄(`XS_ALERT_LOOKBACK_HOURS` · 기본 72 · 26~720)을 `INSERT … SELECT … ON CONFLICT DO NOTHING` 다섯 문장으로 `ops_alert`에 넣는다. 사건을 만드는 코드(점검 · 스냅샷 잡 · 콜백 재시도 · 정리 잡 · 콜백 앱)는 건드리지 않았다 — 알림이 고장 나도 본래의 일은 그대로다.
2. **같은 사건은 한 번** — 유일 제약 `(kind, source_key)`: 점검 = 실행 ID · 노출액 = `마스터:통화:UTC 날짜` · 콜백 = 콜백 ID · 거래 오류 = 거래 ID. 워커가 둘이어도 한 줄이다.
3. **묶지 않는다.** 넘은 채로 있는 노출액은 스냅샷마다(날마다) 한 줄이다.
4. 한 줄의 값은 **적을 때의 값**이다(소스가 나중에 바뀌어도 그대로 · 정리 · 환불된 거래 오류의 알림도 남는다).
5. 끝내 실패한 콜백은 수동 재전송의 대상과 같다(`FAILED`이고 `BALANCE` · `DEBIT`이 아닌 것 — 차감의 실패는 베팅 미성립이다).
6. **확인은 표시뿐이다** — 조건부 UPDATE 한 번(누가 · 언제 · 메모). 원인은 건드리지 않고 되돌리기가 없다. 감사 대상 `ops_alert`.
7. **웹훅은 임대로 보낸다** — `FOR UPDATE SKIP LOCKED`로 잡아 시도 수를 올리고 120초 뒤로 민 뒤 트랜잭션 밖에서 POST. 2xx가 성공 · 리다이렉트 없음 · 연결 3초 · 전체 5초. 실패하면 시도 수의 제곱 분 뒤(1 · 4 · 9 · 16분) · 다섯 번이면 `FAILED`. 주소는 로그 · 응답에 적지 않는다. 값이 있는데 http(s) 절대 주소가 아니면 워커가 뜨지 않는다.
8. 앱 계정은 `ops_alert`에서 확인 열과 웹훅 열만 고칠 수 있다(DELETE 없음).
9. 새 인덱스 둘: `ops_alert_open_ix (alert_id) WHERE acked_at IS NULL`(확인 전 목록) · `ops_alert_webhook_ix (webhook_next_at) WHERE webhook_state = 'PENDING'`(보낼 웹훅 가져가기). 훑기는 기존 부분 인덱스와 작은 표를 읽는다.

## 백엔드 — xgs-api-v2
- [x] V0061 `ops_alert` · 권한 둘 · `MigrationIT`(테이블 72)
- [x] `domain/alert`(훑기 · 조회 · 확인 · 웹훅) · `app-worker/alert/AlertJob` · `AlertController` · 스냅샷
- [x] 테스트: `AlertIT`(실 PG — 훑기 · 중복 · 조건 · 확인 · 웹훅의 임대와 재시도 · 앱 계정의 권한) · `AlertSettingsTest` · `AlertJobTest` · `AlertApiTest`
- [x] `.env.example` · `deploy/env.example` · `CLAUDE.md`
- [x] 완료 조건: `updateOpenApi build -PintegrationTests=true`

## 하지 않는 것 · 알려진 한계
- ~~**보존 정책이 없다** — `ops_alert`는 지우지 않고 자란다(거래 오류 · 콜백 실패가 쏟아지면 그만큼). 정책 행과 지우는 잡은 다음 일이다.~~ → 계획서 0125가 닫았다(2026-12-21 — 90일 · 행 보존 정리 잡).
- 웹훅을 보내다 워커가 죽으면 임대 뒤 같은 알림이 한 번 더 나갈 수 있다.
- 워커가 lookback보다 오래 서 있었으면 그 사이의 사건은 알림이 되지 않는다.
- 노출액은 하루 한 번의 스냅샷 기준이다(그 사이의 변동 · 증가 속도는 모른다).
- 웹훅의 내부 주소 검사 · 서명 · 웹훅 설정과 임계의 관리자 쓰기 · 에이전트별 알림 · 메일 · 새 알림 배지 · 알림의 묶기는 없다.

## 세션 로그
- 2026-12-21 실제 앱(main의 워커 · 관리자 API jar + 로컬 PG): 소스 표에 사건을 넣고(소유자 SQL) 워커를 띄웠다 → **여섯 종류가 한 줄씩** 섰고(점검의 `CLEAN` · `SKIPPED` · 차감 콜백의 실패는 서지 않았다) 여러 번 훑어도 여섯 줄 그대로였다. 웹훅 주소를 주고 다시 띄우니 **새 사건 둘만** 나갔다(앞의 여섯은 `NONE` 그대로) — 첫 전송에 500으로 답하게 한 알림은 1분 뒤 다시 나가 `SENT`(시도 2)가 됐고, 워커 로그에 웹훅 주소는 없었다. 관리자 API: 세션 없음 401 · 조회는 `VIEWER`도 200 · 조건(상태 · 심각도 · 종류 · 에이전트) · 커서 이어 읽기 · 틀린 조건과 커서 400 + 10013 · 확인은 `VIEWER` · `OPERATOR` 403, `SUPER` 200(메모 앞뒤 공백을 뗀다) · 다시 확인 422 `ALERT_ALREADY_ACKED` · 없는 알림 404 + 10005 · 501자 메모 400 · 감사 로그에 대상 `ops_alert`와 함께 남았다 · 확인한 알림의 거래 오류는 `ERROR` 그대로였다.
- 확인하지 않은 것: 워커 둘이 동시에 도는 경우(유일 제약 · `SKIP LOCKED`는 `AlertIT`가 본다) · 실제 슬랙 · 팀즈 수신 웹훅 · 다섯 번 실패한 뒤의 `FAILED`(통합 테스트로만) · 실제 점검 · 스냅샷 잡이 만든 줄(넣은 줄로 봤다).
- 2026-12-21 xgs-api-v2 #131(main `fd33af8`) — Docker `gradle:9.1.0-jdk25`에서 `updateOpenApi build -PintegrationTests=true` 통과(`AlertIT` 6 · `AlertSettingsTest` 4 · `AlertJobTest` 3 · `AlertApiTest` 5 · `MigrationIT`).
- 2026-12-21 — 작성.
