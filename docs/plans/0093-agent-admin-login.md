# 0093 — 에이전트 쪽 관리자 로그인 ① 계정 · 로그인 · 기본 거부 (API)

상태: done(2026-12-17 · 사용자 결정 2026-12-17) · 담당: 서버 @minjongi · 앞선 계획서: 0005(남은 것 — "자기 에이전트만 본다") · 0037 · 0078(운영자 로그인 · 계정 쓰기)

## 목적 (두 문장)
에이전트 쪽 관리자(`agent_admin_user`)가 운영자와 같은 로그인으로 관리자 API의 세션을 얻고, 그 세션은 **범위 제한이 걸린 오퍼레이션만** 부를 수 있다. 이 계획서는 계정 · 로그인 · 세션 · "기본은 거부"와 운영자가 계정을 발급하는 쓰기까지이고, 조회를 여는 것은 다음 계획서들이다.

## 사용자 결정 (2026-12-17)
- **로그인은 같은 화면 · 같은 입력**(로그인 ID + 비밀번호)이고 **로그인 ID는 전역에서 하나**다(에이전트 계정끼리 · 운영자 계정과도 겹치지 않는다).
- **보이는 범위는 자기 에이전트 + 모든 하부**다(상위 · 형제는 보이지 않는다).
- **첫 단계에 여는 것은 조회 + 충전 요청까지**다(에이전트 · 회원 · 거래 · 리포트의 조회와 충전 조회 · 요청 · 취소).
- **계정은 플랫폼 운영자가 만들고, 에이전트 관리자도 자기 에이전트의 계정을 만들고 관리한다**(에이전트 안의 역할 구분이 생긴다).

## 단계 (이 기능 전체)
| 단계 | 계획서 | 내용 |
|---|---|---|
| ① | **0093(API) · 0094(화면)** | 계정 스키마 · 로그인 · 세션에 에이전트 싣기 · 기본 거부 · 운영자의 계정 발급 · 관리 |
| ② | 0095(API) · 0096(화면) | 범위가 걸린 조회 — 에이전트(목록 · 계층 · 상세) · 회원 |
| ③ | 0097(API) · 0098(화면) | 범위가 걸린 조회 — 게임 거래 · 라운드 · 포인트 이동 · 콜백 내역 · 게임 세션 · 거래 오류 · 원장 · 리포트 (done 2026-12-17) |
| ④ | 0099(API) · 0100(화면) | 충전 · 미수금 조회(자기 + 하부) · 충전 요청 · 취소(자기 에이전트만) · 월렛 조회(소속한 마스터) (done 2026-12-18) |
| ⑤ | 0101(API) · 0102(화면) | 에이전트 관리자의 계정 관리 — 자기 + 하부의 조회 · 관리 · 만들기는 자기 에이전트만 (done 2026-12-18) |

## 결정 (구현)
1. **계정 열**(V0054 · `agent_admin_user`): 운영자 계정과 같은 장치를 더한다 — `failed_login_count` · `locked_until`(연속 실패 5번 → 15분 · 설정은 운영자 로그인과 같은 값) · `password_change_required` · `session_epoch` · `status_reason` · `status_changed_at` · `created_at`. `role_code`는 NOT NULL로 한다(역할은 계정마다 하나 — 표의 원래 모양).
2. **로그인 ID 전역 유일**: `UNIQUE (agent_id, login_id)`를 `UNIQUE (login_id)`로 바꾼다. 두 테이블 사이(운영자 ↔ 에이전트 계정)는 DB 제약으로 묶을 수 없어(트리거 0) **계정을 만드는 두 쓰기가 로그인 ID로 자문 잠금(advisory lock)을 잡고 두 테이블을 모두 본다**. 대소문자는 가리는 그대로다(운영자 계정과 같다).
3. **역할**(범위 `AGENT`): `AGENT_ADMIN`(이미 있다 — `AGENT_READ` · `CHARGE_READ` · `CHARGE_REQUEST` · `TXN_READ`)에 `REPORT_READ` · `AGENT_ACCOUNT_READ` · `AGENT_ACCOUNT_WRITE`를 더하고, 새 역할 **`AGENT_STAFF`**(계정 관리 없이 `AGENT_READ` · `CHARGE_READ` · `CHARGE_REQUEST` · `TXN_READ` · `REPORT_READ`)를 둔다. 새 권한 `AGENT_ACCOUNT_READ` · `AGENT_ACCOUNT_WRITE`는 `SUPER`에게도 준다(운영자의 발급).
4. **로그인**(`POST /admin/auth/login` — 요청 그대로): 로그인 ID를 운영자 계정 → 에이전트 계정 순으로 찾는다. 에이전트 계정의 판정은 운영자와 같고(없는 계정 · 틀린 비밀번호 · 비활성 · 잠금이 모두 401 + 10002 · 연속 실패 잠금 · `login_history` 한 줄 — `actor_type = 'AGENT_ADMIN'`) **그 에이전트가 비활성이면 거절**한다(D16 · 이력 `SUSPENDED`). 2단계 인증은 에이전트 계정에 아직 없다(`totpCode`를 보지 않는다).
5. **세션**: `SessionAdmin`에 `actorType`(`ADMIN` | `AGENT_ADMIN`)과 `agentId`(운영자는 없음)를 더한다(필드 추가만 — 옛 세션은 `ADMIN`으로 읽힌다). 응답 `AdminMe`에 `actorType` · `agentId` · `agentName`이 늘어난다. 호출마다의 세션 검사는 계정의 상태 · 세대에 더해 **에이전트가 활성인지**도 본다(비활성이 되면 다음 호출에서 401).
6. **기본은 거부다**: 에이전트 세션은 **`@AgentScoped`가 붙은 오퍼레이션만** 부를 수 있고 그 밖은 권한 코드가 있어도 403 + 10003이다(권한 코드가 없는 `/admin/me/**` 포함 — 운영자 계정의 ID를 전제로 한 코드에 에이전트 계정의 ID가 흘러들지 않게). 이 계획서에서 열리는 것은 로그인 · 로그아웃 · 내 정보 · 내 비밀번호 바꾸기뿐이다. `@AgentScoped`를 붙이는 오퍼레이션은 서비스가 범위(자기 + 하부)를 걸어야 하고, 붙였는데 세션의 범위를 받지 않는 컨트롤러는 계약 테스트가 잡는다(②에서).
7. **임시 비밀번호 · 강제 변경 · 세션 세대**는 운영자 계정과 같다 — 만들기 · 초기화가 임시 비밀번호(20자 · 응답에 한 번 · 멱등 저장 없음)를 주고, 그 로그인은 비밀번호를 바꾸기 전까지 403 + `PASSWORD_CHANGE_REQUIRED`이며, 비활성 · 역할 변경 · 초기화 · 비밀번호 변경이 세대를 올려 세션을 끊는다. 내 비밀번호 바꾸기(`POST /admin/auth/password`)는 세션의 종류에 따라 제 테이블을 고친다.
8. **감사 로그 · 멱등 키**: 에이전트 세션의 호출은 `actor_type = 'AGENT_ADMIN'` · `actor_id = agent_admin_id`로 남고, 멱등 키의 범위는 `agentadmin:{id}`다(운영자의 `admin:{id}`와 겹치지 않는다).
9. **운영자의 계정 관리**(권한 `AGENT_ACCOUNT_READ` · `AGENT_ACCOUNT_WRITE` — 이 계획서에서는 운영자 세션만 · 에이전트 관리자에게 여는 것은 ⑤): 아래 API. 규칙은 운영자 계정 쓰기(0078)와 같은 틀이고 "마지막 SUPER" 같은 판정은 없다(에이전트의 계정이 0이어도 된다).

## API (관리자)
- `GET /admin/agents/{agentId}/admin-users` — 그 에이전트의 관리자 계정(쪽 없음 · 계정 ID 순서 · 한 줄: `agentAdminId` · `agentId` · `loginId` · `roleCode` · `status` · `statusReason` · `statusChangedAt` · `locked` · `lockedUntil` · `passwordChangeRequired` · `lastLoginAt` · `createdAt`). 없는 에이전트 404 + 10005.
- `POST /admin/agents/{agentId}/admin-users`(201 · 본문 `loginId` · `roleCode` · `reason` → 계정 + `temporaryPassword`).
- `POST …/admin-users/{agentAdminId}/disable` · `/enable` · `/unlock` · `/password-reset`(본문 `reason`) · `PUT …/admin-users/{agentAdminId}/role`(본문 `roleCode` · `reason`).
- 422 `rule`: `AGENT_ACCOUNT_LOGIN_ID_TAKEN`(두 테이블 어느 쪽이든) · `AGENT_ACCOUNT_ROLE_UNKNOWN`(범위가 `AGENT`인 역할만) · `AGENT_ACCOUNT_ROLE_UNCHANGED` · `AGENT_ACCOUNT_ALREADY_DISABLED` · `AGENT_ACCOUNT_ALREADY_ACTIVE` · `AGENT_ACCOUNT_NOT_LOCKED`. 운영자 계정 만들기의 `ADMIN_LOGIN_ID_TAKEN`은 에이전트 계정과 겹칠 때도 난다. 없는 계정(또는 다른 에이전트의 계정)은 404 + 10005.
- 감사 대상 `agent_admin_user` · 대상 ID = 계정 ID. 비활성인 에이전트에도 계정을 만들 수 있다(로그인은 에이전트가 활성일 때만).
- `AdminMe`: `actorType` · `agentId` · `agentName` 추가. `listAdminRoles`는 그대로(범위 `AGENT`의 역할도 이미 싣는다).

## 서버 — xgs-api-v2
- [x] V0054: 계정 열 · 로그인 ID 유일 · 역할 `AGENT_STAFF` · 권한 둘 · 역할-권한
- [x] `domain/admin`: 에이전트 계정의 로그인(`AgentAdminAuth…`) · 세션 검사 · 비밀번호 바꾸기 · 계정 조회와 쓰기 · 운영자 계정 만들기의 교차 유일
- [x] `app-admin-api`: `SessionAdmin` · `AdminMe` · `@AgentScoped`와 기본 거부 · 멱등 · 감사의 행위자 · `AgentAdminUserController`
- [x] 스냅샷 · 테스트(API · IT) · `CLAUDE.md` · 개발 시드(에이전트 계정 둘)
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에서 에이전트 계정 로그인 → `me` → 모든 조회 403 · 운영자의 발급 흐름

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 0005의 해당 항목

## 하지 않는 것
에이전트 계정의 2단계 인증 · 에이전트 세션에 조회 열기(② ~ ④) · 에이전트 관리자의 계정 관리(⑤) · 계정 지우기 · 로그인 ID 바꾸기 · 계정을 다른 에이전트로 옮기기 · 에이전트 쪽 로그인 이력 화면.

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 xgs-api-v2 — 구현(PR #104 · `b129310`).
  - **확인한 것**: Docker 빌드 + 통합 테스트(`gradle build :persistence:test :domain:test -PintegrationTests=true`) 통과. 로컬 실제 DB(V0054 적용 · 시드): `beta.staff` 로그인 200(`actorType AGENT_ADMIN` · `agentId 2` · 역할 `AGENT_STAFF` · 권한 다섯 · 타임존 `Asia/Tokyo`) → `me` 200 → 에이전트 · 회원 · 게임 거래 · 충전 · 정산서 · `/me/totp` · 자기 에이전트의 계정 목록이 모두 403 + 10003. 운영자(`admin`): 계정 목록 200 · 운영자의 로그인 ID로 만들기 422 `AGENT_ACCOUNT_LOGIN_ID_TAKEN` · 역할 `SUPER` 422 `AGENT_ACCOUNT_ROLE_UNKNOWN` · 만들기 201(임시 비밀번호 20자) → 그 계정 로그인 → 비밀번호 바꾸기 204 → 다른 에이전트의 주소로 비활성 404 + 10005 → 역할 변경 뒤 옛 세션 401 → 에이전트 비활성 중 세션 · 로그인 401 → 해제 뒤 로그인 200 → 계정 비활성 뒤 로그인 401. `viewer`의 계정 목록 403. `login_history`에 `AGENT_ADMIN` 줄 · 감사 로그의 `DENIED` 줄(행위자 종류 `AGENT_ADMIN`) · 감사 로그에 비밀번호 0건 · 앱 ERROR 0.
  - **도중에 고친 것**: `-Werror`에 걸린 `status().isUnprocessableEntity()` → `status().is(422)`. 새 역할 `AGENT_STAFF` 때문에 `MigrationIT`의 역할 단언 둘 · `AdminAccountQueryIT`의 역할 목록 단언을 고쳤다. `GameQuitIT`가 한 번 JDBC 연결 시간 초과로 실패했고 다시 돌려 통과했다(이 변경과 무관한 부하성 실패로 보았다 — 원인은 밝히지 않았다).
  - **구현이 고른 것**(사용자 결정 밖): 역할은 계정마다 하나 · `AGENT_STAFF`의 권한 다섯(`REPORT_READ` 포함) · 새 권한 `AGENT_ACCOUNT_READ` · `AGENT_ACCOUNT_WRITE`는 플랫폼 역할 가운데 `SUPER`만 · `@AgentScoped`의 기본 거부 · 에이전트 계정에는 2단계 인증 없음 · 표시 타임존은 에이전트의 것 · 언어는 `ko` · 로그인 ID는 소문자 3~50자이고 대소문자를 가린다 · 전역 유일은 트랜잭션 자문 잠금 + 두 테이블 읽기 · 비활성 에이전트에도 계정을 만든다 · 에이전트가 비활성이면 로그인 · 세션이 끊긴다 · "마지막 계정" 판정 없음.
  - **확인하지 못한 것**: GitHub Actions(조직에서 막혀 있다) · 자문 잠금의 실제 병렬 부하 · 감사 로그 · 로그인 이력 조회의 에이전트 계정 로그인 ID(지금 null로 나간다).
- 2026-12-17 워크스페이스 — 닫음. `CLAUDE.md` · 로드맵 · 0005 · ERD §09(`agent_admin_user`의 UK) 갱신.
  - **남은 것**: ② 에이전트로 좁힌 에이전트 · 회원 조회 → ③ 거래 · 라운드 · 포인트 이동 · 리포트 → ④ 충전 조회 · 요청 · 취소 → ⑤ 에이전트 관리자의 자기 에이전트 계정 관리(계획서 0095부터).
