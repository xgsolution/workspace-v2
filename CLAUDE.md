# X-SOLUTION V2 — 워크스페이스

게임 애그리게이터 게이트웨이 V2. 레거시 Oracle/XIMAX2를 Java 25 · Spring Boot 4.1 · PostgreSQL 16 · Redis · Next.js 16(React 19)로 다시 짓는다.
서비스는 둘이다 — **API 게이트웨이**(에이전트 대외 API + 게임사 콜백)와 **관리자 사이트**(에이전트·내부 운영자용).
이 폴더는 **문서 전용 상위 레포**(`xgsolution/workspace-v2`)다. 구현 레포 둘이 아래에 독립 git으로 놓인다(`scripts/setup.sh`가 clone). **계획은 여기서, 구현은 각 레포에서.**

## 레포
| 폴더 | GitHub | 내용 |
|---|---|---|
| `xgs-api-v2/` | `xgsolution/xgs-api-v2` | 백엔드 — Gradle 멀티모듈. 게이트웨이 API와 관리자 API가 **모델·서비스 레이어를 공유**하고 컨트롤러·인증만 앱별로 다르다 |
| `admin-frontend-v2/` | `xgsolution/admin-frontend-v2` | 관리자 프론트 — Next.js 16 · `admin-frontend-starter-kit` 기반 · 목 API 내장 |

```
xgs-api-v2
  common ─ domain (모델·리포지토리·서비스 — 네 앱이 공유) ─ web-common ─────┬ app-agent-api  :8081  에이전트 대외 API (API 키)
  persistence (Flyway)                                                      ├ app-admin-api  :8082  관리자 API (세션 로그인 · 쿠키)
  openapi/*.json (컨트롤러에서 추출한 Swagger 스냅샷 = 계약)                ├ app-callback   :8083  게임사 콜백
                                                                            └ app-worker     :8084  배치·파티션·집계
admin-frontend-v2 ── HTTP ──▶ app-admin-api      (연동 전에는 Next 내장 목 API `/api`)
```

## 문서와 현실이 어긋나는 곳 (먼저 읽을 것)
`docs/reference/`(마스터플랜·ERD)와 계획서 0001–0004는 **3-레포 설계**(`xsolution-contract` · `xsolution-api` · `admin-web`)를 전제로 쓰였다. 실제는 2-레포다.
- 이름 대응: `xsolution-api` → `xgs-api-v2`, `admin-web` → `admin-frontend-v2`. 코드 안의 패키지 `com.xsolution`, DB 이름 `xsolution`은 그대로다.
- **계약의 원천은 백엔드 Swagger다(2026-12-08 결정).** 컨트롤러 + DTO → `xgs-api-v2/openapi/*.json` 스냅샷(`./gradlew updateOpenApi`, 빌드가 불일치를 잡는다) → 프론트가 사본을 받아 타입 생성(`pnpm api:sync`). 원 설계의 계약 레포·손으로 쓴 YAML·`contract-server` 생성 방식은 폐기했다 → `docs/api-contract.md`.
- 프론트는 계획서 0004(BFF · 커서 · 십진 문자열)대로 지어지지 않았다. 스타터킷 위에 레거시 v1 화면을 옮기는 중이며 금액 `number` · page/pageSize 를 쓴다. 백엔드와 실제로 이어진 것은 **세션 로그인 · `/api` 프록시 · 에이전트 목록 · 계층 · 상세(+ API 연동 — 키 발급 · 교체 · 키 보기 · 허용 IP · 요청 서명 · 호출 한도 · 콜백 URL · 콜백 연결 시험 · 교체 유예 · 자동 포인트 이동) · 에이전트 월렛(마스터 목록 · 상세 — 금액을 십진 문자열로 다루는 첫 화면 · 쓰기: 마스터 생성 · 소속 · 그룹 · 게임사 할당 · 여신 — 첫 쓰기 화면 · 그룹 교체 — 요율을 바꾸는 유일한 길 · 노출액 — 마스터 · 통화별 음수 잔액 합과 하루 한 번의 기록) · 충전(목록 · 상세 · 요청 · 취소 · 반려 · 실행 · 입금 확인 · 회수 · 미수금 · 미수금 임계 — 실행이 잔액을 움직이는 첫 화면) · 환율(조회 · 입력 — 미수금 임계의 환산에만 쓴다) · 게임사 목록 · 상세 · 게임 목록 · 회원 목록 · 상세 · 콜백 내역(에이전트 콜백 로그 — 첫 커서 목록 · 상세 · 수동 재전송) · 포인트 이동 내역(목록 · 상세 — 목까지 갖춘 커서 목록) · 게임 거래(목록 · 상세 — 백엔드 모드의 `/transaction/history`) · 라운드(끝난 라운드 · 진행 중 · 상세 — `/transaction/round` · 목까지 갖춘 새 화면)**이고, 나머지 화면의 API 형태는 아직 목 기준이다.
- **화면은 API 기능을 따른다(2026-12-08 결정).** 백엔드 모드에서는 백엔드 API가 있는 화면만 열린다(`admin-frontend-v2/config/backend-screens.ts`). API가 없는 화면·메뉴·행 동작은 감추고, 코드와 목은 지우지 않아 목 모드에서는 그대로 보인다. 화면은 시그니처 PR이 머지되는 순서대로 하나씩 연다.
- 정렬 작업의 전체 목록과 결정 대기 항목은 **`docs/plans/0005-two-repo-alignment.md`**. 설계 의도는 참조 문서를, 현재 상태는 0005와 각 레포 CLAUDE.md를 믿는다.

## 어디서 실행하나
| 작업 | 실행 위치 |
|---|---|
| 두 레포에 걸친 기능 설계 · API 스펙 변경과 영향 범위 · 통합 검증 | **이 폴더** (플랜 모드 → `docs/plans/NNNN-<기능>.md`) |
| 단일 레포 버그 수정 · 리팩터링 · 스택 내부 작업(UI 컴포넌트 · DB 마이그레이션) | 해당 레포 (그 레포의 CLAUDE.md + 이 파일이 함께 로드된다) |
| 레포에서 다른 레포를 잠깐 참조 | `claude --add-dir ../xgs-api-v2` (또는 `../admin-frontend-v2`) |

## 작업 흐름 (기능 하나)
1. **계획** — 여기서. 계약 변경 · 레포별 작업 목록 · 완료 조건을 `docs/plans/`에 저장. 템플릿 `docs/plans/_template.md`.
2. **계약(시그니처 PR)** — `xgs-api-v2`에서 컨트롤러 메서드(본문 501) + DTO + Swagger 스냅샷만 먼저. 프론트 담당 1명이 리뷰한다.
3. **서버** — `xgs-api-v2`에서 계획서를 참조해 구현. 형태가 바뀌면 스냅샷 diff로 드러난다.
4. **프론트** — `admin-frontend-v2`에서 같은 계획서로. 목 API로 먼저 완성하므로 **2·3과 병렬**.
5. **통합 검증** — 여기서. 체크리스트를 닫고 상태를 갱신한다. 세션 간에 기억이 이어지지 않으므로 **계획서가 인수인계 문서**다.

## 로컬 환경
```
./scripts/setup.sh                                   # 두 레포 clone / pull
cd xgs-api-v2 && cp .env.example .env                # 포트 충돌 시 XGS_PG_PORT · XGS_REDIS_PORT 변경
docker compose up -d && docker compose run --rm migrate   # PG16 + Redis7 + Flyway (JDK 불필요)
docker compose exec -T postgres psql -U xs_owner -d xsolution -v ON_ERROR_STOP=1 < docker/postgres/seed/dev-seed.sql   # 개발용 계정(admin / admin1234)
./gradlew :app-admin-api:bootRun                     # http://localhost:8082 (JDK 25)
cd ../admin-frontend-v2 && pnpm install && pnpm dev  # http://localhost:3000 — API_BASE_URL 을 비우면 DB 없이 목으로,
                                                     #   API_BASE_URL=http://localhost:8082/admin 이면 백엔드로 로그인
```
필요 도구: Docker · JDK 25(백엔드 빌드) · Node 26 + pnpm 12.4.2(프론트). 세부는 각 레포 CLAUDE.md.

## 공통 규칙 (두 레포 모두)
- 금액은 **십진 문자열**(소수 8자리). number/double 금지. 합계·잔액은 서버 값만.
- 시각은 **UTC** 저장·응답(ISO 8601 `Z`). 날짜 파라미터는 **에이전트 타임존**으로 해석. 화면은 타임존 라벨과 함께.
- 오류는 레거시 14종 + `10014 Insufficient balance` + `10015 Agent suspended` + `10016 Too many requests`(HTTP 429 + `Retry-After`). 코드 밖 예외는 10000 + correlationId.
- 모든 쓰기에 `X-Idempotency-Key`(에이전트 API의 레거시 쓰기 여섯 — 유저 생성 · 포인트 이동 넷 · 유저 포인트 전체 회수 — 만 선택). 파괴적 조작은 사유 필수 + 감사 로그.
- API 형태는 백엔드 Swagger 스냅샷(`xgs-api-v2/openapi/`)이 기준이다. 프론트 생성 타입은 손으로 고치지 않는다 — 백엔드를 고치고 재생성.
- DB 트리거 0. 원장은 `asset_log` append-only. 취소·재정산은 원본 참조 + 새 행.
- 프론트가 필요한 필드가 Swagger에 없으면 목을 고쳐 넘어가지 않고 `xgs-api-v2`에 시그니처 PR/이슈를 올린다.
- 에이전트 API: **API 키** — 헤더 `API-KEY`(레거시 그대로) → 에이전트. 호출 IP가 그 에이전트의 허용 목록에 있어야 하고 **목록이 비면 전부 거부**한다. 401 + 10002 = 키, 403 + 10007 = IP, 403 + 10015 = 비활성. 에이전트 ID는 요청에서 받지 않고 인증에서만 읽는다(계획서 0011). 키 발급(= 교체 · 옛 키는 바로 죽는다 — 교체할 때 유예 시간을 주면 그동안 함께 통한다) · 허용 IP는 관리자 API `/admin/agents/{agentId}/api-credential`과 에이전트 상세의 "API 연동" 카드에서 한다 — 권한 `AGENT_API_KEY`(`SUPER`만) · 키 원문은 "키 보기"(`GET …/key`)로만 나간다(계획서 0012). **요청 서명**(계획서 0013)은 에이전트별 단계 적용이다 — 헤더 `X-Timestamp`(초) · `X-Signature`(`시각\n메서드\n경로[?쿼리]\n본문`의 HMAC-SHA256 16진) · ±300초 · 서명 키가 있으면 보낸 서명을 검증하고 "필수"를 켜면 없는 호출을 거절한다(실패는 전부 401 + 10002). 서명 키는 암호화해 저장하고 두 앱에 같은 `XS_SECRET_KEY`가 필요하다. **호출 횟수 제한**(계획서 0014)은 에이전트 단위다 — 모든 오퍼레이션을 합쳐 초당 한도(기본 100 · 에이전트별 값은 같은 카드에서)까지이고 넘치면 429 + 10016 + `Retry-After`. 판정 순서는 키 → IP → 비활성 → 횟수 → 서명. 인증 실패는 IP 단위로 분당 세어 넘으면 401 대신 429다(키가 맞는 호출은 걸리지 않는다). Redis에 닿지 못하면 통과시킨다. **교체 유예**(계획서 0016)는 API 키 · 서명 키를 교체할 때 `graceHours`(1~168 · 없으면 즉시)를 주면 옛 값이 그 시간 동안 새것과 함께 통하는 것이다 — 옛 값은 하나만 두고(유예 중 재교체는 그 전 값을 죽인다) 만료는 DB 시각으로 보며, 유예 중인 옛 값은 같은 카드에서 일찍 끊을 수 있다. **콜백 URL**(계획서 0015)은 심리스 콜백의 기준 주소다 — 같은 카드에서 심리스 에이전트만 저장하고(`http` · `https` · 사용자 정보 · 쿼리스트링 · 내부 주소는 거절), 주소가 응답하는지는 저장할 때 보지 않는다(연결 시험으로 본다). **나가는 콜백의 서명**(계획서 0017)은 규칙과 서명기(`AgentCallbackSigner`)까지 있다 — 요청 서명과 같은 서명 키 · 같은 헤더 · 같은 바이트(요청 대상은 보내는 URL의 경로)이고, 서명 키가 있으면 항상 붙으며, 교체 유예 중에는 옛 서명 키의 서명이 `X-Signature-Previous`로 함께 간다. **콜백 전송기**(계획서 0018 — `AgentCallbackSender`)는 콜백 한 건을 보내고 응답을 읽고 콜백 로그(`agent_callback` · `agent_callback_attempt`)에 적는다 — 콜백 URL + 종류의 경로(`/balance/{userId}` · `/debit` · `/credit` · `/end_round` · `/bonus` · `/resettlement`) · 헤더 `API-KEY`(지금의 키) + 서명 · **풀린 주소가 하나라도 내부 주소면 보내지 않고 검사한 주소로 연결한다**(`XS_CALLBACK_ALLOW_INTERNAL=true`는 로컬 개발 전용) · 리다이렉트 없음 · 연결 2초 · 전체 5초. **판단하지 않는다.** 지금 실제로 나가는 것은 **연결 시험**(`POST …/api-credential/callback-test` · 같은 카드의 "연결 시험" 버튼 — 잔액 조회 콜백 한 번 · 전송이 실패해도 200이고 결과는 `outcome`)뿐이다 — debit · credit의 본문은 거래 콜백(계획서 0023)이 만든다 — end_round · bonus · resettlement의 본문은 아직 없다. **게임사 콜백 파이프라인**(계획서 0021)은 뼈대까지다 — 진입점 `/callback/{providerCode}/{operation}`이 어댑터(게임사 인증 · 정규화) → 판정(`domain/callback`) → 응답 → 원문 로그로 이어지고, 0021이 이은 것은 **돈이 움직이지 않는 둘**(세션 인증 · 잔액 조회)이다. 세션이 없거나 끝났으면 10002 · 게이트(점검 10011 · 중지 10009 → 비활성 10015 → 회원 차단 10003 → 게임 OFF 10008)는 세션 인증에만 걸고 잔액 조회는 보지 않는다 · 심리스의 잔액은 에이전트 잔액 콜백, 트랜스퍼는 게임사 지갑 · 내보내는 잔액은 게임사 표현(비율이 없으면 10005) · 원문 로그는 게임사 인증을 통과한 호출만. 어댑터는 **기준 어댑터**(시험 형식 · 설정으로 켠 코드에만 · 운영에서는 켜지 않는다)뿐이고 **심리스 차감 · 지급 · 취소**(계획서 0023)가 게임에서 돈이 움직이는 길이다 — 트랜스퍼 세션의 거래는 아래(계획서 0024). **차감은 에이전트가 먼저다**(순서: 세션 10002 → 중복이면 원 응답 → 게이트 → 통화 비율 10005 → 선불 판정 10014 → `PENDING` 거래 → 에이전트 debit · 재시도 없음 → 성립이면 원장 + `SETTLED`, 거절 · 답 없음이면 `FAILED`이고 보정 콜백은 없다). **지급 · 취소는 원장이 먼저다**(게이트를 보지 않는다 · 거래 + 원장 + 라운드를 적은 뒤 에이전트 credit을 재시도를 청해 보낸다 · 답을 못 받아도 되돌리지 않고 게임사에는 실패로 답하며, 게임사의 재전송은 잔액을 물어 성공으로 받는다). 원장은 `BET` +스테이크 · `WIN` −당첨 · `CANCEL` −스테이크이고 **선불이어도 지급 · 취소는 적용한다**(음수가 된 선불 월렛은 새 베팅이 10014). 중복 제거는 `game_txn_dedup`(끝난 중복 = 저장한 원 응답 · 처리 중 = 10004 · 한 베팅의 취소는 한 번만). 취소는 성립한 베팅만이고 에이전트에게는 credit + `isCancel = "1"` + `refId`로 간다. 지급은 열린 라운드가 있어야 한다(없으면 10013) · 라운드는 게임사의 `finished`가 닫는다. **에이전트 debit · credit 본문은 레거시 매뉴얼 그대로다**(값 전부 글자열 · 금액은 에이전트 표현 · 당첨을 실은 차감은 `creditAmount`). 거래의 잔액은 에이전트가 답한 값(× `agent_wire_scale`)이다. 당첨 한도 · end_round · 보너스 · 재정산 · 정리 잡은 없다. **트랜스퍼 차감 · 지급 · 취소**(계획서 0024)는 같은 세 콜백이 세션의 모드로 갈라진 것이다 — **에이전트를 부르지 않고** 콜백 한 번이 트랜잭션 하나다. 돈은 회원의 게임사 지갑(`member_game_wallet`)과 세션의 월렛 통화 사이를 오간다: 원장은 `transfer_id`를 나눠 갖는 두 줄 · 합 0(`BET` 지갑 − / 월렛 + · `WIN` 월렛 − / 지갑 + · `CANCEL` 월렛 − / 지갑 +). **회원 잔액은 음수가 되지 않는다** — 스테이크가 지갑보다 크면 10014이고 아무것도 움직이지 않으며(거래는 `FAILED`로 남아 재전송에 같은 답), 함께 온 당첨으로 메우지 않는다. 판정 순서는 심리스와 같고(선불 판정 10014 다음에 회원 잔액 10014) 거래의 잔액은 우리 지갑의 앞 · 뒤(`OUR_WALLET`)다. 잠그는 순서는 열린 라운드 → 그룹 → 회원 게임사 지갑 → 월렛 통화. **일일 원장 점검은 회원 자산(게임사 지갑 · 대기 잔액)의 체인 · 현재값도 본다**(V0028) — 잔액을 직접 넣는 시드 · 이관은 회원 잔액에도 `OPENING` 줄을 넣는다. **트랜스퍼 포인트 이동 · 조회**(계획서 0025)는 레거시 형식 그대로의 에이전트 API 일곱이다 — 이동 넷 `POST /api/v1/user/point/transfer`(지급: 월렛 → 대기 잔액) · `/collect`(회수) · `/provider/transfer`(대기 잔액 → 게임사 지갑) · `/provider/collect`와 조회 셋 `GET /api/v1/user/point` · `/user/point/all` · `/agent/point`. **금액이 JSON number다**(레거시 호환 — "십진 문자열" 규칙의 이름 붙은 예외는 이 일곱뿐 · 요청은 십진 문자열도 받는다 · 에이전트 표현) · **`X-Idempotency-Key`는 선택이고 `txId`가 중복을 판정한다**(에이전트 안에서 네 종류가 한 범위 — 같은 내용이면 다시 움직이지 않고 같은 200 · 다르면 409 + 10004 · 실패한 요청은 `txId`를 쓰지 않는다). 트랜스퍼 에이전트만이다(심리스는 401 + 10003 — `/agent/point`만 두 모드에 답한다). 원장은 두 줄 · 합 0 · 근거 `point_transfer`(V0029)이고 지급 · 회수의 월렛은 마스터의 기본 그룹이다. 회원 잔액(대기 잔액 · 게임사 지갑)은 음수가 되지 않고(10014) 선불 월렛도 지급으로 음수가 되지 않는다. 판정 순서: 모양 10013 → 심리스 10003 → 회원 10001 → 통화 10005 → 게임사 10009 → 처리한 `txId`의 재생 · 10004 → **들어가는 방향만** 문(회원 차단 10003 · 점검 10011 · 중지 · 미할당 10009 · 게임사의 통화 10005) → 잔액 10014 — 나오는 길(회수 둘)은 문을 보지 않는다. **게임사를 부르지 않는다**(게임사 지갑은 우리 원장의 값 · 조회도 DB만) · `/agent/point`는 마스터의 살아 있는 그룹 잔액 합. **포인트 전부 회수**(계획서 0026)는 금액도 `txId`도 없이 있는 것을 전부 거두는 둘이다 — `GET /api/v1/user/point/provider/collect/all`(모든 게임사 지갑 → 대기 잔액 · **GET인데 잔액을 움직인다** — 레거시 형식)과 `POST /api/v1/user/point/collect/all`(거기에 더해 대기 잔액 전부 → 월렛 · 멱등 키 선택). 응답은 `data.totalPoint`(게임사에서 다 거둔 뒤의 대기 잔액 — POST에서는 곧 월렛으로 돌아간 금액) + `collectList[{status, provider, point}]`(게임사 지갑 행마다 한 줄 · `status`는 언제나 200). 한 호출이 트랜잭션 하나이고(전부 되거나 아무것도 안 된다) 다시 불러도 더 움직이지 않는다 — 이 이동의 `point_transfer.tx_id`는 NULL이다(V0030). 문을 보지 않는다(차단된 회원 · 점검 중인 게임사에서도 거둔다). **자동 포인트 이동**(계획서 0027 — 레거시 "포인트 이동 지원 기능")은 에이전트별 스위치다(기본 꺼짐 · `PUT /admin/agents/{agentId}/api-credential/point-auto-transfer` · 권한 `AGENT_API_KEY` · 사유 필수 · 트랜스퍼 에이전트만 켤 수 있다 — 심리스는 422 `POINT_AUTO_TRANSFER_NOT_TRANSFER` · 같은 "API 연동" 카드의 구역). 켜져 있으면 **실행 URL이 세션을 만든 같은 트랜잭션에서** 그 회원의 대기 잔액과 다른 게임사 지갑의 잔액(실행한 통화만)을 실행한 게임의 게임사 지갑으로 모은다 — 대기 잔액을 거치고(D07) 줄은 포인트 이동과 같으며 `tx_id`는 NULL이다(V0031). 실행 응답은 바뀌지 않고 모으다 실패하면 실행도 실패한다. 앞선 게임사의 세션은 건드리지 않는다(그 세션의 새 베팅은 10014 · 늦게 온 지급은 옛 지갑에 있다가 다음 실행 때 모인다). **포인트 이동 내역 조회**(계획서 0028)는 `GET /admin/point-transfers`(커서 방식 · 기간 필수 · UTC · 31일까지 · 조건 `agentId` · `memberId` · `kind` · `origin` · `providerCode` · `txId` — `txId`는 `agentId`와 함께만)와 `GET /admin/point-transfers/{transferId}`(이동 + 원장의 두 줄)이고 권한은 `TXN_READ`다 — 출처 열 `origin`(V0032)이 `API`(에이전트가 `txId`를 주고 부른 이동) · `COLLECT_ALL`(전부 회수) · `AUTO_LAUNCH`(자동 이동)를 가른다. 금액은 실제 금액의 십진 문자열이다(에이전트 표현이 아니다). 화면은 `/transaction/point`(이전 / 다음만 · 회원 상세에서 그 회원의 내역으로 가는 버튼). **게임 거래 조회**(계획서 0029)는 `GET /admin/game-transactions`(커서 방식 · 기간 필수 — 거래 시각 · UTC · 7일까지 · 조건 `agentId` · `memberId` · `providerCode` · `gameId` · `currency` · `type` · `status` · `roundId` · `providerTxnId`)와 `GET /admin/game-transactions/{txnId}`(거래 + 그 거래가 원장에 적은 줄 — 심리스는 종류마다 한 줄 · 트랜스퍼는 두 줄 · 성립하지 않은 거래는 없음)이고 권한은 `TXN_READ`다 — **순서와 커서는 `seq`다**(적힌 순서의 역순 · 새 인덱스 없음 · 응답에는 싣지 않는다). 금액 · 잔액은 실제 금액의 십진 문자열이고 잔액은 모르면 null이다(답을 받지 못한 심리스 거래 · 성립하지 않은 거래). 화면은 `/transaction/history`의 백엔드 모드(목 모드는 레거시 화면 그대로 · 상세에서 에이전트를 부른 거래만 그 콜백으로 가는 버튼). **라운드 조회**(계획서 0030)는 셋이다 — 끝난 라운드 `GET /admin/game-rounds`(기간 필수 — 끝난 시각 · UTC · 7일까지 · 조건 `agentId` · `memberId` · `providerCode` · `gameId` · `currency` · `status` · `providerRoundId`) · 진행 중 라운드 `GET /admin/game-rounds/open`(기간 없음 · 같은 조건에서 `status` 대신 `idleSince` — 마지막 사건이 그 시각보다 앞인 것) · 상세 `GET /admin/game-rounds/{roundId}`(라운드 + 그 라운드의 거래들 — 적힌 순서 · 200줄까지 · 넘치면 `transactionsTruncated`)이고 권한은 `TXN_READ`다 — 두 목록 모두 커서 방식이고 **순서와 커서는 라운드 ID다**(나중에 열린 것부터 · 새 인덱스 없음). 한 줄의 형태는 같고 `state`(`OPEN` · `FINISHED` · `VOID`)로 구분하며 합계(`betAmount` · `winAmount`)는 라운드에 적힌 값의 십진 문자열이다(취소된 베팅은 빠져 있다). 화면은 `/transaction/round`(끝난 라운드) · `/transaction/round/open`(진행 중 — "조용한 시간" 선택지가 `idleSince`로 간다) · `/transaction/round/{roundId}`이고 목 모드에서도 열린다 — 게임 거래 상세의 라운드 ID가 이 상세로 이어진다. 라운드를 닫거나 무효로 하는 쓰기는 없다. **유저 생성 · 실행 URL**(계획서 0022)은 레거시 형식 그대로의 에이전트 API 둘이다 — `POST /api/v1/user`(`{"userId"}` → `walletId` · 같은 userId는 10006 · **`X-Idempotency-Key`가 선택인 쓰기** — 이것과 포인트 이동 넷 · 유저 포인트 전체 회수뿐)와 `GET /api/v1/game/launch`(`gameId` · `userId` · `currency` + `language` · `limit` · `maxWinningAmount` · `isMobile` — **0 = 모바일 · 1 = 웹** → `data.launch`). 실행은 회원 → 변형(에이전트가 고른 코드 → 게임사 기본 · 그 코드로 못 하면 바꾸지 않고 실패) → 월렛 라우팅(마스터 → 게임사의 그룹 → 통화)을 한 번 풀어 **게임 세션에 고정**하고 콜백은 그 세션만 믿는다. 판정 순서: 회원 10001 · 10003 → 통화 10005 → 게임 10008 → 게임사 10011 · 10009 → 게임 OFF 10008 → 게임사의 통화 10005 → 변형 10008 → 베팅라인 10010 → 월렛 10008 → 잔액 행이 없는 선불 10014(후불은 잔액 0으로 만든다 · 선불 잔액이 0이어도 행이 있으면 실행된다). 게임사 URL은 실행기가 만들고 **기준 실행기**(설정으로 켠 코드에만 · 운영 금지 · 게임이 열리지 않는 주소)뿐이다 — 실행기가 없는 게임사는 10009. **콜백 재시도**(계획서 0019)는 부르는 쪽이 청한 콜백 가운데 **답을 받지 못한 것만**(시간 초과 · 연결 실패 · HTTP 오류 · 읽을 수 없는 응답 — 에이전트가 거절 코드로 답한 것은 바로 `FAILED`) 워커가 1분 → 5분 → 10분 → 30분 → 1시간 × 23으로 다시 보내는 것이다 — `BALANCE` · `DEBIT`은 재시도하지 않고(차감의 실패는 베팅 미성립), 큐는 콜백 로그 그 자체(`RETRYING`)이며, 저장된 본문을 그때의 URL · 키로 보내고 서명을 다시 한다. 다 쓰면 `FAILED`이고 운영자가 한 건씩 다시 보낼 수 있다(`POST /admin/agent-callbacks/{callbackId}/resend` · 권한 `CALLBACK_RESEND` — `SUPER` · `OPERATOR`). 재시도를 청하는 쪽은 심리스의 지급 · 취소(credit)다. 워커에도 `XS_SECRET_KEY`가 필요하다. **콜백 로그 조회**(계획서 0020)는 `GET /admin/agent-callbacks`(커서 방식 — 관리자 API의 첫 커서 목록 · 기간 필수 · UTC · 7일까지 · 조건 `agentId` · `kind` · `status` · `txnId`)와 `GET /admin/agent-callbacks/{callbackId}`(시도 이력 + 저장된 요청 본문)이고 권한은 `TXN_READ`다 — 화면은 `/transaction/callback`(이전 / 다음만 · 상세에 재전송 버튼 — 서버가 받는다고 한 콜백(`resendable`)에만).
- 관리자 API: **세션 로그인** — `POST /admin/auth/login` → 세션 쿠키 `XS_SESSION`(Redis). 토큰·Bearer 는 없다. 쿠키는 프론트 서버(Next.js)만 갖고 브라우저는 같은 오리진 `/api/...` 만 부른다. 401 = 세션 끝, 403 = 권한 부족. 목록은 page 방식(`{ items, total, page, pageSize }`)이 기본이고 대용량 목록(게임 거래 · 자산 로그 · 콜백 로그 등)만 커서(`{ items, nextCursor }`).

프론트의 기존 화면은 위 금액·시각 규칙을 아직 따르지 않는다. 기존 화면을 고칠 때 임의로 바꾸지 말고, 해당 영역의 Swagger가 나온 뒤 계획서에 따라 feature 단위로 옮긴다.

## 용어
에이전트(agent, SEAMLESS|TRANSFER 모드 불변) · 에이전트 월렛(D22: 마스터[소유자 1 · 소속 N · 포인트 공유] → 그룹[게임사 할당 · 요율 불변, 교체로 변경] → 통화[잔액]) · 선불/후불(마스터·통화 단위 · PREPAID 판정 · POSTPAID 음수 허용) · 회원(wallet_id = 게임사가 아는 ID) · 변형(RTP·SKIN) · 충전(실행 상태 × 결제 상태) · 재정산(REFUND|RECOVERY). 전체는 `docs/reference/glossary.md`.

## 참조 문서
- 로드맵(현재 위치 · 단계 R0–R8 · 정해야 할 것) `docs/roadmap.md`
- 현재 상태·정렬 작업 `docs/plans/0005-two-repo-alignment.md` · 계획서 목록 `docs/plans/README.md`
- 마스터플랜 `docs/reference/masterplan.md` (v2.12 · 결정 D01–D22 · 16주 · 게이트 G1–G8 · 확인 작업 C2·C6·C8·C10·C11·C12)
- ERD `docs/reference/erd.md` (64 테이블 · 9 도메인 — 구현은 `point_transfer`를 더해 65) — 큰 파일이다. 절 번호로 필요한 부분만 읽는다
- 레거시 API 분석 `docs/reference/api-analysis.md` (매뉴얼 · 캠페인 · 스포츠 BTi)
- 계약 위치와 변경 절차 `docs/api-contract.md` · 이슈·PR 보드 `docs/github-projects.md`
