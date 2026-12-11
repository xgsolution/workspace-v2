# 0006 — 월렛 쓰기 (첫 쓰기 API · 쓰기 공통 장치)

상태: in-progress(4단계 — 프론트 · 서버는 머지) · 담당: 계약 / 서버 / 프론트 (미정) · 마스터플랜: §02 D02·D03·D05·D10·D22 · ERD: §03(월렛) · §09(관리자·감사) · 앞선 계획서: 0003(월렛 설계) · 0005(현재 상태)

## 목적 (두 문장)
운영자가 월렛 마스터를 만들고 소속 에이전트 · 그룹 · 게임사 할당 · 여신 정책을 정할 수 있게 한다 — 지금은 조회만 있고 데이터는 개발 시드로만 들어간다. 관리자 API의 **첫 쓰기**라서 멱등 키 재생 · 감사 로그 저장 · 충돌 오류 규약을 이 기능에서 함께 세운다.

## 지금 상태 (2026-12-11 코드 확인)
- 조회 둘(`listWalletMasters` · `getWalletMaster`)과 화면(`/agent/wallet`)은 있다. 쓰기 오퍼레이션은 하나도 없다.
- **멱등 키는 있는지만 본다.** `IdempotencyKeyFilter`가 헤더(8~128자)를 강제할 뿐이고, 키 저장 · 같은 키의 응답 재생(Redis `idem:{key}` · 24h)은 없다.
- **감사 로그는 DB에 가지 않는다.** `AuditInterceptor`가 모든 호출을 모으지만 기록기는 `LoggingAuditWriter`(로그 한 줄)다. `audit_log` 테이블은 비어 있다.
- 권한 코드는 이미 있다: `WALLET_MASTER_WRITE` · `GROUP_WRITE` · `GROUP_REPLACE` · `CREDIT_WRITE` — 넷 다 `SUPER`만 가진다.
- 에이전트 쪽 관리자 로그인은 없다(0005) — 이 계획서의 쓰기는 **운영자만** 한다.

## 결정 (2026-12-11 확정 — 오퍼레이션의 형태만 시그니처 PR에서 다듬는다)
1. **범위는 "잔액을 움직이지 않는 쓰기"까지다.** 마스터 생성 · 소속 추가/해제 · 그룹 생성 · 게임사 할당/해제 · 여신 정책. **그룹 교체(`GROUP_REPLACE`)는 넣지 않는다** — 통화별 잔액을 새 그룹으로 옮기는 `asset_log`(GROUP_CARRY) 쓰기가 필요하고, 그 경로(전·후 잔액 · `asset_seq` · Redis `wal:`)는 R3에서 만든다. 마스터 정지 · 이름 변경 · 기본 그룹 바꾸기도 뒤로 미룬다.
2. **두 단계로 나눈다.** ① 쓰기 공통 장치(멱등 키 재생 · 감사 로그 DB 저장 · 충돌 오류) — 계약 변화 없음. ② 월렛 쓰기 시그니처 → 구현 → 화면. ①이 없으면 ②의 "모든 쓰기에 멱등 키 · 감사 로그"가 이름뿐이다.
3. **멱등 키** — 키의 범위는 `관리자 + 메서드 + 경로 + 키`. 처음 온 요청은 처리하고 응답(상태 · 본문)을 24시간 보관한다. 같은 키 + 같은 본문이 다시 오면 **보관한 응답을 그대로** 돌려준다(다시 실행하지 않는다). 같은 키 + 다른 본문은 `409` + `10004`. 처리 중에 같은 키가 또 오면 `409` + `10004`. 5xx 응답은 보관하지 않는다(다시 시도할 수 있어야 한다). **구현하며 바꾼 것(2026-12-11 · xgs-api-v2#13): 성공(2xx)한 응답만 보관한다 — 5xx뿐 아니라 4xx도 보관하지 않는다.** 4xx를 보관하면 입력을 고쳐 같은 키로 다시 보낼 때 24시간 동안 409만 받는다. 재생 응답에는 `X-Idempotent-Replay: true`가 붙고, 재생된 요청은 감사 로그에 남지 않는다. 처리 중 표시는 5분, 쓰기 본문은 256KiB까지, 파일 올리기(multipart)는 재생하지 않는다.
4. **업무 규칙 위반은 `422` + `10005`**(Not allowed value — `ErrorCode`의 원래 상태 코드)이고 메시지에 이유를 적는다. 예: 소유자에게 이미 마스터가 있다 · 하부가 아닌 에이전트 · 모드가 다르다 · 게임사가 이미 다른 그룹에 있다. 없는 리소스는 지금처럼 `404` + `10005`. 형태 검증 실패는 `400` + `10013`. (레거시 코드에 "충돌"이 거래 중복 `10004` · 회원 ID 중복 `10006`뿐이라 새 코드를 만들지 않았다 — 0005의 "리소스 없음 오류 코드"와 같은 미정 항목이다.) **어느 규칙인지는 응답의 `rule`로 알린다(2단계에서 정함)** — `ErrorResponse.rule`(선택 · 422에만). 화면은 `message`가 아니라 이 값으로 문구를 고른다.
5. **사유(reason)** — 되돌리기 어렵거나 돈의 판정을 바꾸는 쓰기에 필수다: 소속 해제 · 게임사 할당 해제 · 여신 유형 변경(선불 ↔ 후불). 요청 본문의 `reason`(1~500자)으로 받고 감사 로그에 남긴다. 생성류(마스터 · 그룹 · 소속 추가 · 게임사 할당 · 여신 최초 등록)는 선택이다.
6. **감사 로그** — 모든 관리자 호출을 `audit_log`에 넣는다(조회 포함 — ERD §09). 쓰기는 `target_type` · `target_id` · `before` · `after` · `reason`을 채운다. 저장 실패가 응답을 깨지 않게 하되(조회), **쓰기의 감사 로그는 같은 트랜잭션은 아니다** — 인터셉터가 응답 뒤에 쓴다. 쓰기가 성공했는데 감사 로그만 실패하는 경우는 오류 로그 + 지표로 드러낸다(강한 보장이 필요한 돈의 이동은 `asset_log`가 원장이다). **구현하며 바꾼 것(xgs-api-v2#13): `outcome`은 401/403 = `DENIED`, 그 밖의 4xx · 5xx = `FAILED`** — 전에는 거절된 요청(404 · 409 · 422)이 `SUCCESS`로 남았다. `ip`는 프론트 서버(Next.js)의 주소다 — 운영자의 실제 주소를 남기려면 프록시 헤더를 믿는 범위를 따로 정한다(미정).
7. **월렛 쓰기의 업무 규칙**(0003 · ERD의 제약 그대로)
   - 마스터 생성: 소유자는 마스터가 없어야 하고(UK) 다른 마스터의 소속이 아니어야 한다. 모드는 소유자의 모드를 복제한다. 소유자는 자동으로 소속된다. 그룹은 만들지 않는다.
   - 소속 추가: 소유자의 **하부 에이전트**만 · 소유자와 **같은 모드** · 다른 마스터에 소속되지 않은 에이전트만. 소속 해제: 소유자는 해제할 수 없다. 진행 중인 게임 세션은 실행 때 고정된 월렛을 그대로 쓴다.
   - 그룹 생성: 요율 0~1(십진 문자열 · 생성 뒤 불변 D03). 마스터의 첫 그룹이 기본 그룹이 된다.
   - 게임사 할당: 게임사는 마스터 안에서 한 그룹에만(UK `(master_id, provider_code)`). 할당 해제는 행을 지운다 — 그 게임사의 새 게임 실행은 `10008`이 된다.
   - 여신: 마스터 · 통화 단위. `PREPAID`만 잔액 부족 기준 · 자동 충전 금액을 갖는다(`POSTPAID`에 주면 422). 금액은 0 이상의 십진 문자열.
8. **동시성** — 한 마스터에 대한 쓰기는 `wallet_master` 행을 `FOR UPDATE`로 잡고 시작한다. 낙관적 잠금(버전 열)은 두지 않는다 — 운영자 몇 명이 쓰는 화면이고, 덮어쓰기는 감사 로그의 before/after로 추적된다.
9. **쓰기의 응답은 바뀐 마스터 한 건(`WalletMasterDetail`)이다** — 화면이 다시 조회하지 않고 캐시를 갈아 끼운다. 생성은 `201`, 나머지는 `200`.

### 오퍼레이션 (제안)
| operationId | 메서드 · 경로 | 권한 | 본문 |
|---|---|---|---|
| `createWalletMaster` | `POST /admin/wallets` | `WALLET_MASTER_WRITE` | `ownerAgentId` · `name` · `reason?` |
| `addWalletMember` | `POST /admin/wallets/{masterId}/members` | `WALLET_MASTER_WRITE` | `agentId` · `reason?` |
| `removeWalletMember` | `DELETE /admin/wallets/{masterId}/members/{agentId}` | `WALLET_MASTER_WRITE` | `reason`(쿼리 — DELETE에는 본문을 두지 않는다) |
| `createWalletGroup` | `POST /admin/wallets/{masterId}/groups` | `GROUP_WRITE` | `name` · `chargeRate` · `reason?` |
| `assignWalletProvider` | `PUT /admin/wallets/{masterId}/groups/{groupId}/providers/{providerCode}` | `GROUP_WRITE` | `enabled` · `reason?` |
| `unassignWalletProvider` | `DELETE /admin/wallets/{masterId}/groups/{groupId}/providers/{providerCode}` | `GROUP_WRITE` | `reason`(쿼리) |
| `putWalletCredit` | `PUT /admin/wallets/{masterId}/credits/{currency}` | `CREDIT_WRITE` | `creditType` · `creditLimit?` · `insufficientBalanceStandard?` · `autoChargeAmount?` · `reason?`(유형이 바뀌면 필수) |

지금의 `WalletMasterDetail`에는 소속 에이전트의 **수**만 있다. 소속 화면에는 목록이 필요하다 — 시그니처 PR에서 `members`(에이전트 ID · 이름 · 소유자 여부)를 상세에 더할지, `GET /admin/agents?walletMasterId=` 조건을 더할지 정한다(제안: 조건 추가 — 소속이 수백이면 상세가 무거워진다). **→ 정함(2단계): 상세에 더하지 않고 `listAgents`에 `walletMasterId` 조건을 더했다** — 소속이 수백이어도 page로 읽고, 에이전트 행의 형태가 한 곳에만 있다.

### 규칙 코드 (422의 `rule` — 한 번 내보내면 바꾸지 않는다)
| 오퍼레이션 | rule | 뜻 |
|---|---|---|
| `createWalletMaster` | `OWNER_HAS_MASTER` | 소유자에게 이미 마스터가 있다 |
| | `OWNER_IN_OTHER_MASTER` | 소유자가 다른 마스터에 소속돼 있다 |
| `addWalletMember` | `MEMBER_NOT_DESCENDANT` | 소유자의 하부 에이전트가 아니다 |
| | `MEMBER_MODE_MISMATCH` | 소유자와 모드가 다르다 |
| | `MEMBER_IN_OTHER_MASTER` | 다른 마스터에 소속돼 있다 |
| `removeWalletMember` | `MEMBER_IS_OWNER` | 소유자는 해제할 수 없다 |
| `assignWalletProvider` | `PROVIDER_IN_OTHER_GROUP` | 그 게임사가 이 마스터의 다른 그룹에 있다 |
| `putWalletCredit` | `CREDIT_PREPAID_ONLY` | 후불에 선불 전용 값(잔액 부족 기준 · 자동 충전 금액)을 줬다 |
| | `CREDIT_TYPE_CHANGE_NEEDS_REASON` | 유형을 바꾸는데 사유가 없다 |

입력의 형태: 요율 `^(0(\.\d{1,6})?|1(\.0{1,6})?)$` · 금액 `^\d{1,16}(\.\d{1,8})?$` · 사유 1~500자 · 이름 100자까지. 이미 이 마스터에 소속된 에이전트를 다시 추가하면 아무것도 바꾸지 않고 200이다. 여신 저장은 통째 교체다(보내지 않은 값은 "정하지 않음").

## 확인이 필요한 것
- **C10(요율 산식)이 아직 답을 받지 못했다**(0003). 그룹 생성은 요율을 숫자로 저장할 뿐이라 막히지 않지만, 화면의 설명 문구("결제 금액 ÷ 충전 포인트")는 답에 따라 바뀐다.
- 결정 3(멱등 키의 범위와 409) · 4(422 + 10005) · 5(사유 필수의 범위)는 **2026-12-11 제안대로 확정했다** — 이후의 모든 쓰기(충전 0002 포함)가 따른다. 규칙을 구분할 코드를 `ErrorResponse`에 더하는 형태는 시그니처 PR에서 정한다.
- 권한 넷은 지금처럼 **`SUPER`만** 갖는다(2026-12-11 확정). `OPERATOR`에게 주려면 마이그레이션으로 역할 권한을 더한다.

## 1단계 — 쓰기 공통 장치 (xgs-api-v2 · 계약 변화 없음)
- [x] `IdempotencyStore`(Redis `idem:{adminId}:{method}:{path}:{key}` · 본문 해시 · 응답 스냅샷 · 24h · 처리 중 표시) + 필터가 재생 · 충돌을 처리. 에이전트 API도 같은 장치를 쓰도록 `web-common`에 둔다(행위자 식별만 앱이 준다). → xgs-api-v2#13. 범위 키는 `idem:{actor}:{sha256(메서드 경로 키)}`. 에이전트 API는 `IdempotencyActor` 빈을 내면 같은 장치를 쓴다(아직 없음 — 키가 있는지만 본다).
- [x] `JdbcAuditWriter`(`audit_log` INSERT · `@Primary`) — `request`는 마스킹한 경로 · 쿼리 · 본문. 월 파티션이 있는지 확인(V0012가 3개월 선생성 · 워커의 파티션 잡은 아직 없다 → **파티션이 없으면 INSERT가 실패한다. 기본 파티션 또는 잡이 먼저다**). → xgs-api-v2#13. 월 파티션은 워커의 파티션 잡이 석 달 앞까지 만든다.
- [x] 오류 규약: `422` + `10005`를 내는 예외(`RuleViolationException` — `common/error`) · `ApiExceptionHandler` · 스펙에 `@ApiResponse(409 · 422)`를 싣는 방법. → **2단계로 옮겼다**(`rule` 필드가 계약 변경이라). 409는 쓰기 오퍼레이션 전부에 `OpenApiConfig`가 한 번에 싣는다. (xgs-api-v2#14)
- [x] 테스트: 같은 키 재생(본문 · 상태 동일 · 서비스 한 번만 호출) · 다른 본문 409 · 5xx는 보관 안 함 · 감사 로그 행(성공 · 거부 · 실패) · 마스킹. → 단위 테스트로(필터 12 · Redis 보관소 7 · 감사 5).
- [x] 완료 조건: `./gradlew build` · 로컬 Redis · DB로 재생과 `audit_log` 행 확인. → 빌드와 `audit_log` 행은 확인했다. **실제 Redis에서의 재생은 아직 못 봤다** — 성공하는 쓰기 API가 없어서다. 3단계에서 첫 쓰기가 생기면 닫는다. **→ 닫음(2026-12-11 · xgs-api-v2#15의 로컬 검증): 실제 Redis에서 같은 키 + 같은 본문은 재생(마스터 하나), 다른 본문은 409, 실패한 키는 고쳐서 다시 쓸 수 있다.**

## 2단계 — 계약 변경 (xgs-api-v2 시그니처 PR)
- [x] `WalletController`에 위 일곱 오퍼레이션(본문 501) · 요청 DTO · `@RequiresPermission` · `X-Idempotency-Key` · 404/409/422 응답. → 작성 완료(브랜치 `feat/wallet-write-signature` · PR 전). `RuleViolationException` · `ErrorResponse.rule` 포함. → xgs-api-v2#14 머지.
- [x] 소속 목록을 어떻게 줄지(위) 정해 함께 싣는다. → `listAgents`의 `walletMasterId` 조건(구현까지 함께 — 조건 한 줄이고 `agent_wallet_master_ix`를 탄다).
- [x] `openapi/admin-api.json` 갱신 → 프론트 리뷰 → 머지. → #14 머지. 프론트 리뷰는 따로 받지 못했다(담당 미정) — 4단계에서 화면을 지으며 어긋나는 것이 나오면 시그니처를 고친다.

## 3단계 — 서버 (xgs-api-v2)
- [x] `domain/wallet`에 `WalletCommandService`(규칙 · 트랜잭션 · 마스터 행 잠금) · 리포지토리의 쓰기. 마이그레이션은 없을 것으로 본다(제약은 V0003에 있다 — 하부 검사 · 모드 검사는 앱). → xgs-api-v2#15. 마이그레이션 없음. 쓰기는 `WalletWriteRepository`에 따로 두었다.
- [x] 감사 로그의 `before` · `after` · `target` · `reason`을 컨트롤러가 request attribute로 넘긴다. → 대상(`WALLET_MASTER`)과 사유는 실행 전에 넣는다 — 거절된 쓰기에도 남는다. 앞뒤는 마스터 전체가 아니라 바뀐 부분만.
- [x] 테스트: 소유자 중복 422 · 비하부 소속 422 · 모드 불일치 422 · 다른 마스터 소속 422 · 소유자 해제 422 · 게임사 중복 할당 422 · 후불에 선불 전용 값 422 · 사유 누락 400 · 권한 403(`OPERATOR`) · 멱등 재생. → `WalletCommandServiceTest` 14 · `WalletApiTest` 22.
- [x] 완료 조건: `./gradlew build` · 게이트 G2의 해당 항목(게임사 중복 할당 거부 · 소유자 하부 아닌 소속 거부) · 로컬 DB에서 시드 에이전트로 마스터를 처음부터 만들어 조회 화면에 보이는지. → 빌드(210건) · 로컬 DB에서 시드 에이전트 5로 마스터 → 그룹 → 게임사 → 여신을 만들어 조회 API로 확인. **화면으로는 아직 못 봤다**(4단계). 못 본 것: `MEMBER_MODE_MISMATCH`의 실제 DB 경로(시드에 맞는 데이터가 없다) · 두 요청의 동시 실행.

## 4단계 — 프론트 (admin-frontend-v2)
- [x] `pnpm api:sync` · `features/wallets`에 쓰기 API · 훅(성공하면 응답으로 상세 캐시 교체 · 목록 무효화) · 목(`mock-db.ts`가 같은 규칙으로 422를 낸다). → 일곱 가지 모두(API · 훅 · 목 라우트).
- [x] 멱등 키: 폼을 열 때 키를 만들고 제출 재시도에 같은 키를 쓴다(`lib/api-client` 공통). → 계획과 다르게 지었다: 키는 `lib/idempotency.ts` + 쓰기 훅(`useWalletWrite`)이 쥐고, **응답을 못 받았거나 5xx 일 때만** 같은 키를 다시 쓴다. 4xx 뒤에는 새 키다 — 백엔드가 4xx 를 보관하지 않고, 고친 내용을 같은 키로 보내면 409 가 되기 때문이다.
- [ ] 화면: 목록의 "마스터 만들기" · 상세의 소속 추가/해제 · 그룹 만들기 · 게임사 할당/해제 · 여신 편집. 파괴적 조작은 사유 입력이 있는 확인 대화상자. 버튼은 권한 코드가 있을 때만 보인다. → **첫 묶음 완료**: 마스터 만들기 · 소속 추가/해제. **남은 것**: 그룹 만들기 · 게임사 할당/해제 · 여신 편집(API · 목은 있고 화면만 없다 — 다음 PR).
- [x] 422의 메시지는 서버 문장을 그대로 보이지 않고 사전의 문구로 옮긴다 — 그러려면 **규칙마다 구분할 값이 응답에 있어야 한다**(메시지 문자열에 기대지 않는다. 시그니처 PR에서 `ErrorResponse`에 `reason` 코드를 더할지 정한다). → `rule` 코드 아홉을 다섯 사전에 옮겼다(`features/wallets/write-error.ts`).
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 백엔드 모드 브라우저 확인. → 첫 묶음은 통과(테스트 1604건 · 빌드) · 백엔드 모드 브라우저 확인(만들기 · 소속 추가/해제 · 규칙 위반 · 404 · `audit_log` 의 사유). 남은 화면에서 다시 닫는다.

## 통합 검증 (상위 폴더)
- [ ] 시드가 아닌 화면 조작만으로 마스터 → 소속 → 그룹 → 게임사 → 여신을 만들고, 조회 화면 · `audit_log`에 그대로 남는지.
- [ ] 같은 요청을 두 번 보냈을 때(더블 클릭 · 재시도) 한 번만 실행되는지.
- [ ] 마스터플랜 · ERD · `api-contract.md`(멱등 · 오류 규약) 갱신.

## 세션 로그
- 2026-12-11 workspace — 계획서 초안. 코드 확인 결과 멱등 키 재생과 감사 로그 DB 저장이 없어 1단계(쓰기 공통 장치)를 앞에 두었다. 그룹 교체는 `asset_log` 쓰기 경로(R3) 뒤로 미뤘다. 결정 3·4·5와 권한(`SUPER`만)은 같은 날 제안대로 확정했다. C10은 여전히 답을 기다린다. 다음: 1단계(xgs-api-v2).
- 2026-12-11 xgs-api-v2 — 1단계 머지(#13): 멱등 키 재생 · 감사 로그 DB 저장. 계획과 달라진 것 둘(4xx 미보관 · 감사 결과 판정)은 위 결정 3 · 6에 적었다. 실제 Redis 재생 확인은 3단계로 넘겼다.
- 2026-12-11 xgs-api-v2 — 2단계 시그니처 작성(`feat/wallet-write-signature`): 쓰기 일곱(본문 501) · 요청 DTO 다섯 · `ErrorResponse.rule` · 규칙 코드 아홉 · 쓰기 전체의 409 · `listAgents?walletMasterId=`. 빌드 통과(테스트 192건). 다음: PR → 프론트 리뷰 → 머지 → 3단계(서버)와 4단계(프론트 — 목으로 병렬).
- 2026-12-11 xgs-api-v2 — 2단계 머지(#14) · 3단계 머지(#15). 실제 DB에서 둘을 잡아 #15에서 고쳤다: ① 소속 없는 에이전트가 "마스터 0 소속"으로 읽힘(`wasNull()`을 다른 열을 읽은 뒤에 물었다 — 목으로 도는 테스트는 통과했다) ② 금액을 JSON number로 보내도 받아 줌 → `StrictJsonConfig`(글자열 자리의 숫자 · 불리언은 400 · **네 앱 전체**). 남은 결정: 감사 로그의 `ip`(프록시 헤더) · 소속 해제가 진행 중인 라운드 · 충전을 보지 않는 것(게임 실행 경로가 생길 때). 다음: 4단계(프론트).
- 2026-12-11 admin-frontend-v2 — 4단계 첫 묶음(`feat/wallet-write-screens`): 쓰기 공통(멱등 키 · `rule` → 사전 문구 · 권한별 버튼) + 마스터 만들기 · 소속 추가/해제 화면 + 일곱 가지 전부의 목. 소속 목록은 `listAgents?walletMasterId=` 라서 `AGENT_READ` 가 없으면 부르지 않고 안내한다. 브라우저 확인은 실제 입력이 탭에 전달되지 않아 화면 안 스크립트로 했다 — 사람 손으로 한 번 더 볼 것. 다음: 그룹 · 게임사 · 여신 화면(요율 백분율 입력 ↔ 십진 문자열 변환이 필요하다).
