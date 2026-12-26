# X솔루션 V2 — ERD v2.7

작성: 2026-10-29 · 마스터플랜 v2.11 §15 부속 · 아티팩트: https://claude.ai/artifact/3cXkuMX9efYeDRFwwvV6Af

마스터플랜 v2.11의 **확정 결정 22건**을 테이블로 옮긴 것이다. 자산(월렛 통화 잔액·회원 대기·회원 게임사 지갑)의 모든 변동은 `asset_log`에 **변동 전·후 잔액과 함께** 한 줄씩 남고, 세 잔액 테이블은 그 마지막 줄의 현재값이다. 회원은 모드와 무관하게 존재하고 게임사에는 `wallet_id`로 식별된다. 시각은 전부 UTC, 집계는 **15분 버킷**, 트리거는 없다. **61 테이블 · 9 도메인.**

## 00 규약

| 항목 | 규칙 | 근거 |
|---|---|---|
| 이름 | 테이블·컬럼은 `snake_case` 단수형. API는 camelCase — 생성 코드가 매핑한다 | D11 |
| PK | `bigint` identity. 순환(CYCLE) 없음, 재사용 없음 | 안티패턴 8 |
| 금액 | `numeric(24,8)` — **소수 8자리.** 코인(USDT 등)이 통화로 쓰일 수 있다. API 표현은 십진 **문자열**. 통화별 표시 자릿수는 `currency.minor_unit`(0~8)이 안다 | 안티패턴 10 · 코인 통화 |
| 시각 | 전부 `timestamptz` UTC, 컬럼명 `*_at`. **영업일 컬럼 없음** — 날짜는 조회 시 타임존으로 만든다 | D17 |
| 열거형 | `text` + 행 단위 `CHECK`. 이름 그대로 저장(`SEAMLESS`), 0/1 금지 | 안티패턴 9 |
| 트리거 | **0개.** 다중 행 불변식은 DB가 강제하지 않는다. 행 단위 CHECK는 허용 | D05 |
| 잔액 CHECK | 회원 잔액만 `CHECK (balance >= 0)`. 월렛 통화 잔액은 후불의 음수가 정상이라 걸 수 없다 | D05 · D15 |
| 자산 변동 | 잔액을 바꾸는 모든 경로는 `asset_log`에 **변동 전·후 잔액**을 남긴다. 자산별 `asset_seq`로 체인이 이어지고, 현재 잔액 = 마지막 `balance_after` | D20 |
| soft delete | `deleted_at`. 물리 삭제 금지 | D03 |
| 이름 복사 금지 | 거래 행에 에이전트명·게임명 등을 복사하지 않는다. 식별자만 | 안티패턴 5 |
| 파티션 | 대용량 테이블은 **일 단위** range 파티션(UTC 시각 기준) — `game_transaction`·`game_transaction_raw`·`game_round`·`asset_log`·`agent_callback`·`provider_callback_log`. `agg_bucket`·`agg_member_bucket`·`audit_log`·`login_history`는 월 단위. 하루 2,000만 건 기준 핫 파티션 16GB, 인덱스 6GB — RAM 안. 파티션은 pg_partman(또는 동등 잡)으로 14일 선생성 | D17 · §06 |
| 파티션 제약 | 파티션 테이블의 unique는 파티션 키를 포함해야 한다 → PK는 `(id, settled_at)`. **전역 unique가 필요한 것(멱등키)은 파티션 없는 별도 테이블**로. 파티션 테이블을 가리키는 하드 FK는 두지 않는다(앱 검증 + 대사) | §06 |
| 보존 | 게임 거래(`game_transaction`·`game_round`·`agent_callback`·`_attempt`)는 **기본 60일**. 스포츠 5테이블은 **구매 종결(`closed_at`) 기준 60일** — 미종결 구매는 지우지 않는다 온라인 → detach → (선택) S3 Parquet → drop. 일수는 `retention_policy`(테이블별 행)로 **사용량에 따라 늘리거나 줄인다** — 코드 상수 아님. `asset_log`는 잔액·정산의 근거라 별도로 **13개월 이상**. 원문(`_raw`)·게임사 콜백 로그는 **30~90일**(분쟁 대응 기간, C8). dedup은 7일. 집계(`agg_bucket`)·정산서·감사 로그는 삭제하지 않는다. `agg_member_bucket`만 기본 13개월 | §06 · §08 |
| 마스킹 | 원문(raw)·로그 테이블은 저장 전 인증 토큰 마스킹. 마스킹 누락 검사가 CI에 | §04 |
| 인덱스 | 신규 인덱스는 근거 쿼리와 함께 PR. 앞부분 중복 금지 | 안티패턴 4 |

## 01 도메인 지도

아홉 도메인, 64개 테이블(충전 ④가 `exchange_rate`를 더했다 · V0018 · 2026-12-12 / 일일 원장 점검이 `ledger_check_run` · `ledger_check_issue`를 더했다 · V0020 · 2026-12-13 — 아래 그림에는 없다 · §08). **구현은 65개다** — 포인트 이동의 기록 `point_transfer`(V0029 · 2026-12-14 · 계획서 0025 · 파티션 없음 · append-only · `UNIQUE (agent_id, tx_id)` · 원장의 `ref_type = point_transfer`가 가리킨다)가 더해졌다(아래 그림에는 없다 · §05의 이동 종류 `MEMBER_DIST` · `MEMBER_COLLECT` · `PROVIDER_IN` · `PROVIDER_OUT`을 적는 근거). 전부 회수(계획서 0026 · V0030)가 만든 이동은 `tx_id`가 NULL이다. 계획서 0028(V0032)이 `point_transfer`에 출처 열 `origin`(`API` · `COLLECT_ALL` · `AUTO_LAUNCH` · `tx_id`가 있는 줄만 `API`)과 관리자 조회의 인덱스 둘(`(created_at, point_transfer_id)` · `(member_id, created_at, point_transfer_id)`)을 더했다. 화살표는 “참조한다”. 굵은 것이 자산 로그 — 잔액·집계는 전부 여기서 다시 만들 수 있다.

```mermaid
flowchart LR
  A[에이전트 · 월렛 · 여신]
  M[회원 · 지갑<br/>모드 무관 · 잔액은 트랜스퍼만]
  P[게임사 · 게임 · 연동 · 한도]
  L[[자산 로그<br/>asset_log · 전후 잔액]]
  G[게임 거래 · 라운드 · 콜백<br/>스포츠 예약·구매·베팅·정산]
  C[충전 · 요율 · 정산]
  S[집계 · 대사 · 배치]
  U[관리자 · 권한 · 감사]
  X[캠페인]
  M --> A
  P --> A
  G --> A
  G --> M
  G --> P
  G --> L
  C --> A
  C --> L
  L --> A
  L --> M
  S --> G
  S --> P
  U --> A
  X --> P
  X --> M
```

## 02 에이전트 · 월렛 · 여신

에이전트는 `parent_agent_id`로 이어지는 다단계 트리다 — 상위·하위 관계가 여기서 나오고, 하위 지급·상위 회수·집계 롤업이 이 트리를 탄다. 모드는 생성 시 결정되고 바뀌지 않는다(D01). **포인트는 에이전트가 아니라 에이전트 월렛이 가진다**(D22). 월렛은 세 층이다 — **월렛 마스터**(소유자 에이전트 1명 · 소속 에이전트 N명이 포인트를 공유), **월렛 그룹**(게임사를 할당하고 충전 비율을 가진다 · 마스터당 N), **월렛 통화**(그룹의 통화별 보유 포인트 · 그룹당 N). 게임 거래는 회원 → 에이전트 → 그 에이전트의 마스터 → 게임사가 속한 그룹 → 거래 통화의 월렛 통화 순으로 풀려 그 한 행에서 포인트가 증감한다. 요율은 **충전 포인트 대비 실제 결제 금액의 비율**이고 불변이며, 바꾸려면 그룹을 교체한다(D03). 여신 한도는 마스터·통화 단위의 알림 임계다(D05). 세 층 모두 에이전트 생성 시 만들지 않고 **필요한 순간에 만든다**.

```mermaid
erDiagram
  agent ||--o{ agent : "parent_agent_id"
  agent ||--|| agent_api_credential : "has"
  agent ||--o| wallet_master : "owns · owner_agent_id"
  wallet_master ||--o{ agent : "members · wallet_master_id"
  wallet_master ||--o{ wallet_group : "1:N"
  wallet_master ||--o{ wallet_credit : "per currency"
  wallet_group ||--o{ wallet_group_provider : "게임사 할당"
  wallet_group ||--o{ wallet_currency : "per currency"
  wallet_group o|--o| wallet_group : "replaced_by"
  agent ||--o{ agent_provider_variant : "RTP·SKIN 선택"
  agent ||--o{ agent_game_disabled : "game off"

  agent {
    bigint agent_id PK
    bigint parent_agent_id FK "자기참조 트리 · NULL=최상위"
    bigint wallet_master_id FK "소속 마스터 · NULL=미소속 · 하나만"
    int tier
    text name
    text mode "SEAMLESS|TRANSFER · 불변 D01"
    text status "ACTIVE|SUSPENDED D16"
    text timezone "IANA · 변경 가능 D17"
    numeric receivable_limit "미수금 임계 · 기준통화 · NULL=무제한 (V0018)"
    text suspended_reason
    timestamptz suspended_at
    timestamptz created_at
    timestamptz updated_at
  }
  agent_api_credential {
    bigint agent_id PK, FK
    text api_key UK "헤더 API-KEY · 평문(양방향 동일 키) · 계획서 0011 · 발급 = 교체(xsk_ + 16진 40자 · 서버 생성) 계획서 0012"
    text hmac_secret "요청 서명의 서명 키 · AES-256-GCM 암호문(v1: · 키는 XS_SECRET_KEY) · 서버 생성 xss_ + 16진 64자 · 계획서 0013"
    text callback_url "심리스 콜백의 기준 주소 · 심리스 에이전트만 · 정돈해 저장 (계획서 0015)"
    jsonb allowed_ips "IP · CIDR 배열 · 비면 전부 거부 · 관리자 API가 통째로 교체(최대 50) 계획서 0012"
    bool seamless_assist_on
    timestamptz rotated_at
    bool signature_required "서명 필수 · 기본 false · 서명 키 없이는 true 불가(CHECK) · V0022"
    timestamptz hmac_rotated_at "서명 키 마지막 발급 · V0022"
    int rate_limit_per_second "에이전트별 초당 호출 한도 · NULL=기본값 · 1~10000(CHECK) · 넘치면 429 + 10016 · V0023 계획서 0014"
    text previous_api_key UK "유예 중인 옛 API 키 · 만료 전까지 api_key 와 함께 통함 · 하나만 · V0024 계획서 0016"
    timestamptz previous_api_key_expires_at "옛 API 키가 죽는 시각 · 값과 함께 있거나 함께 없음(CHECK) · DB 시각으로 판정"
    text previous_hmac_secret "유예 중인 옛 서명 키 · 암호문 · V0024"
    timestamptz previous_hmac_secret_expires_at "옛 서명 키가 죽는 시각 · CHECK"
  }
  wallet_master {
    bigint master_id PK
    bigint owner_agent_id FK "소유자 · UK · 소유자는 마스터 하나"
    text mode "소유자 agent.mode 복제 · 소속 전원 동일 C12"
    text name
    text status "ACTIVE|SUSPENDED"
    timestamptz created_at "필요 시 생성"
    timestamptz updated_at
  }
  wallet_group {
    bigint group_id PK
    bigint master_id FK
    text name
    numeric charge_rate "결제 비율 · 불변 D03"
    bool is_default "마스터당 활성 기본 그룹 하나"
    bigint replaced_by_group_id FK "교체 시 승계"
    timestamptz deleted_at "soft delete"
    timestamptz created_at
  }
  wallet_group_provider {
    bigint group_id PK, FK
    text provider_code PK, FK
    bigint master_id FK "wallet_group.master_id 복제 · UK(master_id, provider_code)"
    bool enabled
    timestamptz created_at
  }
  wallet_currency {
    bigint wallet_currency_id PK
    bigint group_id FK
    text currency FK "UK(group_id, currency)"
    numeric balance "CHECK 없음 · 후불 음수 정상"
    bigint last_log_id FK "asset_log 마지막 줄"
    bigint last_asset_seq "마지막 asset_seq · 행 잠금 아래에서 +1 (V0016)"
    timestamptz created_at "첫 충전·거래 시 생성"
    timestamptz updated_at
  }
  wallet_credit {
    bigint master_id PK, FK
    text currency PK
    text credit_type "PREPAID|POSTPAID"
    numeric credit_limit "알림 임계 · 판정 아님 D05"
    numeric insufficient_balance_standard "선불 전용"
    numeric auto_charge_amount "선불 전용"
  }
  agent_provider_variant {
    bigint agent_id PK, FK
    text provider_code PK, FK
    text variant_type PK "RTP|SKIN · 유형당 하나"
    text variant_code FK "provider_variant"
    timestamptz updated_at
  }
  agent_game_disabled {
    bigint agent_id PK, FK
    text game_id PK, FK
    text reason
    bigint disabled_by FK
    timestamptz disabled_at
  }
```

### 거래 한 건이 월렛을 찾아가는 길

```
member.agent_id → agent.wallet_master_id → wallet_group_provider (master_id, provider_code) → group_id
                                                → wallet_currency (group_id, 거래 통화)             → wallet_currency_id

· 게임 실행 시 한 번 풀어 game_session.wallet_currency_id에 고정한다. 콜백은 세션의 것만 믿는다 — 중간에 그룹이 교체돼도 진행 중 라운드는 옛 월렛에서 끝난다
· 에이전트가 마스터에 소속되지 않았거나, 게임사가 마스터의 어느 그룹에도 없으면 실행·DEBIT 거부(10008 Invalid game)
· 월렛 통화 행이 없으면 — 후불은 잔액 0에서 그 자리에서 만들고 진행, 선불은 잔액 0이라 10004 Insufficient balance. 충전이 먼저 만드는 것이 보통이다
· 같은 마스터의 에이전트 A·B가 같은 게임사에서 놀면 같은 wallet_currency 행이 움직인다. 누가 움직였는지는 asset_log.agent_id가 안다 — 에이전트별 GGR·정산은 그 축으로 나온다
```

### user_prefix를 뺀 근거

레거시의 3자 접두는 두 가지 일을 했다 — 게임사에 보내는 회원 ID를 만들고, 콜백에서 그 ID만 보고 에이전트를 찾는 것. 신규에서는 둘 다 필요 없다. 회원 ID는 `member.wallet_id`가 전역 고유 시퀀스로 만들어지고, 콜백은 세션 토큰 → `game_session` → `member` → `agent`로 풀린다. 접두는 조회 한 번을 아꼈을 뿐이고, 대신 에이전트 정보를 외부에 노출했다. **제거해도 로직에 구멍이 없다.**

### 제약

- `wallet_master`: **`UNIQUE (owner_agent_id)`** — 한 에이전트는 마스터 하나만 소유한다. 소유자의 `agent.wallet_master_id`는 **자기 마스터**여야 한다(앱 규칙) — 소유자가 다른 마스터에 소속되는 길이 없다.
- `agent.wallet_master_id`: 컬럼이 하나라 **에이전트는 구조적으로 하나의 마스터에만** 소속된다. 소속 가능 범위는 **소유자의 하부(자손) 에이전트**뿐이고, `mode`가 소유자와 같아야 한다(C12) — 소속·이동·트리 이동 시 조상 검사(앱 규칙). 소속을 바꾸면 진행 중 세션은 옛 월렛에서 끝나고 새 실행부터 새 월렛이다.
- `wallet_group`: `UNIQUE (master_id) WHERE deleted_at IS NULL AND is_default` — 활성 기본 그룹은 마스터당 하나. 기본 그룹은 트랜스퍼의 회원 지급(MEMBER_DIST)이 나가는 곳이다. **트랜스퍼 마스터의 활성 그룹은 하나다**(C11 — 2026-12-26 결정 · 앱 규칙 `TRANSFER_SINGLE_GROUP`).
- `wallet_group_provider`: **`UNIQUE (master_id, provider_code)`** — 한 게임사는 마스터 안에서 **한 그룹에만** 속한다. 그래야 거래가 그룹을 한 번에 찾는다. `master_id`는 `wallet_group`에서 복제한다(unique가 다른 테이블을 볼 수 없어서). 그룹 교체 시 행은 새 그룹으로 **옮긴다**(물리 이동 · 감사 로그에 이력 — `after.providers`). 교체는 한 트랜잭션이다(2026-12-13 구현 · 계획서 0008): 새 그룹 → 할당 이동 → 통화마다 `GROUP_CARRY` 두 줄(옛 행 −잔액 · 새 행 +잔액 · `transfer_id` 공유 · 음수 잔액도 그대로 · 잔액 0인 통화는 줄도 행도 없음) → 옛 그룹 `deleted_at` · `replaced_by_group_id` → 기본 그룹이었으면 새 그룹이 물려받는다.
- `wallet_currency`: `UNIQUE (group_id, currency)`. `balance`에 CHECK **없음**. 선불의 “≥ 0”은 Redis Lua가 판정하고 위반은 알림 대상(D05). `last_log_id`가 가리키는 `asset_log.balance_after`와 같아야 한다.
- `wallet_credit`: PK `(master_id, currency)`. 선불·후불은 **마스터 단위**다 — 포인트를 공유하는 에이전트들이 서로 다른 여신 유형일 수 없다.
- **마스터 간 이동**(DOWN_PAY·UP_COLLECT): 두 마스터의 소유자가 트리에서 조상·자손 관계이고, 양쪽 그룹의 `charge_rate`가 같을 때만. 같은 마스터 안의 에이전트끼리는 이동이 **없다** — 이미 같은 포인트다.
- `agent.parent_agent_id`는 순환을 만들 수 없다(앱 규칙, 생성·이동 시 조상 검사). 트리 깊이는 레거시와 같이 최대 10.
- `agent_game_disabled`: **행 존재 = 그 에이전트에서 그 게임 OFF**. 라이브 테이블·슬롯·기타 **모든 게임**이 대상이다(카테고리 무관). 켜는 것은 행 삭제(물리 삭제 허용 — 감사 로그가 이력을 갖는다). OFF인 게임은 실행 URL 요청과 **DEBIT를 거부**하고(`10008 Invalid game`), 진행 중 라운드의 CREDIT·CANCEL·END_ROUND는 통과시킨다. Redis `goff:{agent}` 집합이 판정한다(§11).
- `agent_provider_variant`: `(agent_id, provider_code, variant_type)`이 PK — 에이전트는 게임사마다 **RTP 하나, SKIN 하나**를 고른다. `(provider_code, variant_type, variant_code)` → `provider_variant` FK. 행이 없으면 게임사 기본 변형(§04). 월렛은 공유해도 변형 선택은 **에이전트별**이다.

## 03 회원 · 지갑

회원은 **모드와 무관하게 필수**다(D19). 에이전트가 API로 생성을 요청하고, 에이전트 측 회원과 1:1이다(`external_user_id`). 게임사와 통신할 때 — 게임 실행 URL 요청, 콜백의 회원 식별 — 우리 회원의 ID는 `wallet_id`다. 심리스에서 다른 점은 하나뿐 — **회원 잔액 테이블을 쓰지 않는다.** 트랜스퍼에서 회원 잔액은 어떤 경우에도 음수가 될 수 없고(D15), 게임사 전환은 `holding`을 반드시 거친다(D07).

```mermaid
erDiagram
  agent ||--o{ member : "creates via API"
  member ||--o{ member_holding : "transfer only"
  member ||--o{ member_game_wallet : "transfer only"
  member ||--o{ game_session : "launches"
  wallet_currency ||--o{ game_session : "실행 시 고정"

  member {
    bigint member_id PK
    bigint agent_id FK
    text external_user_id "에이전트 측 회원 ID · UK(agent_id, external_user_id)"
    text wallet_id UK "전역 고유 · 게임사가 아는 우리 회원 ID"
    text status "ACTIVE|BLOCKED"
    timestamptz created_at
  }
  member_holding {
    bigint member_id PK, FK
    text currency PK
    numeric balance "CHECK >= 0 · D15"
    bigint last_log_id FK
    timestamptz updated_at
  }
  member_game_wallet {
    bigint member_id PK, FK
    text provider_code PK, FK
    text currency PK
    numeric balance "CHECK >= 0 · D15"
    bigint last_log_id FK
    timestamptz updated_at
  }
  game_session {
    bigint session_id PK
    bigint member_id FK "NOT NULL · 두 모드 공통"
    bigint wallet_currency_id FK "실행 시 라우팅 결과 고정 · 콜백은 이것만 D22"
    text provider_code FK
    text game_id FK
    text variant_type "RTP|SKIN|NONE · 세션에 고정"
    text variant_code "실행에 쓰인 변형 코드"
    text launch_id "game_variant에서 해석된 값"
    text currency
    text language
    bool is_mobile
    text provider_limit_code "실행 시 선택된 베팅라인"
    numeric max_winning_amount
    timestamptz launched_at
    timestamptz expires_at
    timestamptz closed_at "게임사 종료 호출 성공 시각"
    timestamptz terminated_at "game/quit · 두 모드 동일 · 이후 DEBIT 거부"
    bigint terminated_by FK
  }
```

### wallet_id 생성 규칙

```
wallet_id = 고정 알파벳 1자 + base36( 전역 시퀀스 wallet_id_seq ) 를 소문자 11자로 zero-pad   → 12자
  예) seq 1 → "u00000000001" · seq 2,176,782,335 → "u0000zzzzzzz"
  · 첫 글자는 언제나 알파벳 — wallet_id는 게임사 쪽에서 회원 아이디(username)로 쓰이고,
    아이디 첫 글자에 숫자를 허용하지 않는 게임사가 있다. 규칙으로 막아 두면 게임사별 예외가 없다
  · 접두 글자는 상수(기본 u)이지 에이전트 정보가 아니다 — 에이전트가 게임사에 새지 않는다
  · 소문자·숫자 12자 — 게임사 제약(소문자·숫자 6~30자) 안에 든다. 대문자·특수문자 없음
  · 11자 base36 = 36^11 ≈ 1.3×10^17 — 시퀀스가 바닥날 일이 없다. 충돌 없음, 정렬·저장이 싸다
  · 통화별 플레이어 ID를 요구하는 게임사는 어댑터 경계에서 접미 (능력축 cap_currency_bound_player)
  · 검증 정규식 ^[a-z][a-z0-9]{11}$ — 생성 직후 CHECK, 이행 데이터도 같은 규칙으로 통과해야 한다
```

### 제약

- `member`: `UNIQUE (agent_id, external_user_id)` — 에이전트 회원과 1:1. 생성 API는 이 키로 멱등(같은 요청이 두 번 와도 같은 `wallet_id`).
- `member.wallet_id`: 전역 `UNIQUE`. 생성 후 불변. **변환된 문자열을 저장한다** — 시퀀스는 생성 시점에 `nextval` 한 번만 쓰이고, 그 값을 별도 컬럼으로 두지도 재계산하지도 않는다. 외부에 넘긴 식별자는 사실이지 계산 결과가 아니다. 게임사별 변형이 필요하면 어댑터 접미 또는 `member_provider_id` 매핑으로, 규칙은 건드리지 않는다.
- `member_holding`·`member_game_wallet`: **`CHECK (balance >= 0)`**. 걸리면 Redis 선판정 누락 — 즉시 알림. 심리스 에이전트의 회원에게는 이 행을 만들지 않는다(앱 규칙).
- `game_session.member_id NOT NULL` — 심리스에서도 회원이 있으므로 세션은 언제나 회원을 가리킨다.
- `game_session.wallet_currency_id NOT NULL` — 실행 시 회원 → 에이전트 → 마스터 → 그룹 → 통화로 한 번 풀어 고정한다(§02). 콜백은 이 값으로만 포인트를 움직이고, 세션 뒤에 그룹이 교체되거나 소속이 바뀌어도 진행 중 라운드는 옛 월렛에서 끝난다.
- **세션 종료 API**(`POST /api/v1/game/quit`, 매뉴얼 증보)는 **두 모드에서 같은 순서로 같은 일을 한다**: ① `terminated_at`·`terminated_by`를 찍고 Redis 세션에 종료 표식 → ② 게임사에 세션 종료(로그아웃) API 호출 → ③ 트랜스퍼는 게임 지갑 잔액을 회수 흐름으로 넘긴다(회수 실패는 세션 종료를 되돌리지 않는다). 게임사 호출이 실패해도 ①은 유지된다 — 게임사 화면이 살아 있더라도 **그 세션의 DEBIT는 거부**되고(어댑터가 게임사별 “세션 만료” 코드로 변환), 진행 라운드의 CREDIT·CANCEL·END_ROUND는 통과한다. 게임사 호출 결과는 `game_session.closed_at`(성공 시)과 콜백 로그에 남긴다. 새 실행은 새 세션.

## 04 게임사 · 게임 · 연동 정보 · 한도

게임사는 **한 테이블**이고 게임도 **한 테이블**이다 — 레거시가 라이브 테이블과 슬롯 게임을 따로 두던 것을 `game` 하나로 합쳤다. 라이브 테이블의 table id는 곧 게임사 측 게임 ID이므로 `provider_game_id` 하나만 둔다(별도 `table_id` 없음). 게임마다 **실행 가능 여부**(`launchable`, 게임사 목록이 주는 값)와 우리 스위치(`enabled`)가 따로 있고, 에이전트별 켜고 끄기는 카테고리와 무관하게 **모든 게임**에 대해 `agent_game_disabled`가 맡는다. 슬롯의 RTP와 라이브의 SKIN은 “같은 게임, 코드별로 다른 `launch_id`, 게임사가 지원하는 코드 목록”이라는 구조가 같아서 **변형(variant) 하나로 통합**했다 — `provider_variant`·`game_variant`·`agent_provider_variant`, 유형은 `variant_type = RTP | SKIN`. 통화 비율은 경계가 둘이라 컬럼도 둘이다 — `provider_currency.provider_wire_scale`은 **게임사↔우리**, `currency.agent_wire_scale`은 **우리↔에이전트**. 내부는 언제나 실제 금액이고 변환은 각 경계에서 한 번씩만 한다. 한도는 **한 테이블** — 게임사가 정한 베팅라인 코드도 별도 테이블이 아니라 `bet_limit`의 행이다.

```mermaid
erDiagram
  provider ||--o{ provider_currency : "provider wire scale"
  provider ||--o{ provider_variant : "RTP·SKIN 지원 목록"
  provider ||--o{ game : "catalog"
  game ||--o{ game_variant : "launch id per variant"
  provider_variant ||--o{ game_variant : "code"
  provider_variant ||--o{ agent_provider_variant : "agent choice"
  provider ||--o{ provider_account : "credentials pool"
  provider ||--o{ provider_integration : "6-axis rule"
  provider_account ||--o{ provider_integration : "resolves to"
  currency ||--o{ provider_currency : "ref"
  agent ||--o{ bet_limit : "optional axis"
  provider ||--o{ bet_limit : "optional axis · 게임사 코드 행"
  game ||--o{ bet_limit : "optional axis"
  member ||--o{ bet_limit : "optional axis"

  currency {
    text currency PK "ISO 4217 · 19종"
    int minor_unit "소수 자리"
    numeric agent_wire_scale "우리↔에이전트 · VND·IDR 1000"
    boolean is_base "기준통화 · 시스템에 하나(USD) (V0018)"
  }
  provider {
    text provider_code PK
    text name "영어 · 기본 표시명"
    jsonb name_i18n "ko · zh · ja 표시명"
    text status "ACTIVE|MAINTENANCE|DISABLED"
    bool is_public
    timestamptz maintenance_start_at
    timestamptz maintenance_end_at
    text ts_format "능력축: 시각 표현"
    text source_timezone "능력축: 게임사 시각 TZ"
    bool cap_incomplete_rounds
    bool cap_end_round
    bool cap_credit_on_loss
    bool cap_multi_betline
    bool cap_raw_data
    bool cap_merge_credit_in_debit
    bool cap_ref_id
    bool cap_callback_retry
    bool cap_campaign
    bool cap_currency_bound_player "통화별 플레이어 ID 요구"
    text detail_format "URL|JSON|IMAGE|HTML|TEXT"
    jsonb resend_policy "게임사 재전송 스케줄 · 매뉴얼 Resending Mechanism"
  }
  provider_currency {
    text provider_code PK, FK
    text currency PK, FK
    numeric provider_wire_scale "게임사↔우리 · 어댑터 경계에서만"
  }
  provider_variant {
    text provider_code PK, FK
    text variant_type PK "RTP|SKIN"
    text variant_code PK "게임사 코드 · 96|94 · gold|classic"
    text description
    bool is_default "유형당 하나"
    bool enabled
  }
  game {
    text game_id PK
    text provider_code FK
    text provider_game_id "게임사 측 ID"
    text category "LIVE|RNG|FISHING|SPORTS|ARCADE|CRASH|POKER"
    text game_type
    text name "영어 · 기본 표시명"
    jsonb name_i18n "ko · zh · ja 표시명"
    text variant_type "RTP|SKIN|NONE · 이 게임이 쓰는 변형 축"
    jsonb attributes "테이블 종류·딜러·vid 등 게임사 고유"
    bool launchable "게임사 목록의 실행 가능 여부 · 동기화로 갱신"
    bool enabled "우리 운영 스위치 · 전 에이전트"
    bool supports_min_max
    bool supports_campaign "프리스핀·프리칩 대상"
  }
  game_variant {
    text game_id PK, FK
    text variant_type PK, FK
    text variant_code PK, FK
    text launch_id "이 코드로 실행할 때의 게임사 launch id"
    bool launchable "코드 단위 실행 가능 여부 · 동기화"
  }
  provider_account {
    bigint account_id PK
    text provider_code FK
    text environment "PROD|STAGE"
    text mode "SEAMLESS|TRANSFER"
    jsonb credentials "암호화"
    text status
  }
  provider_integration {
    bigint integration_id PK
    text provider_code FK
    text environment "정확 일치"
    text mode "정확 일치"
    text variant_type "NULL=ANY · 변형 축"
    text variant_code "NULL=ANY"
    text currency "NULL=ALL"
    bigint wallet_group_id FK "NULL=ALL · wallet_group"
    bool is_default
    bigint account_id FK
  }
  bet_limit {
    bigint limit_id PK
    text source "PLATFORM|PROVIDER_CODE"
    bigint agent_id FK "NULL=전역"
    bigint member_id FK "NULL"
    text provider_code FK "NULL"
    text game_category "NULL"
    text game_id FK "NULL"
    text currency
    numeric min_bet "NULL=미지정"
    numeric max_bet "NULL=미지정"
    numeric max_win "NULL=미지정"
    text basis "ROUND_ACCUM · C4"
    text provider_limit_code "PROVIDER_CODE 행만 · L_EVL_KRW01"
    timestamptz created_at
  }
```

### RTP와 SKIN은 하나의 개념 — 변형(variant)

```
구조가 같다   슬롯 RTP        같은 게임 · 코드(96, 94 …)마다 launch_id · 게임사가 지원하는 RTP 목록
              라이브 SKIN     같은 테이블 · 코드(gold, classic …)마다 launch_id · 게임사가 지원하는 SKIN 목록
              → 테이블을 둘로 두면 로직이 두 벌. variant_type 컬럼 하나로 합친다. 셋째 유형이 와도 스키마는 그대로

세 테이블   provider_variant        (provider, type, code)         게임사가 지원하는 코드 · 유형당 기본값 하나
              game_variant            (game, type, code) → launch_id  게임이 그 코드로 실행될 때의 ID
              agent_provider_variant  (agent, provider, type) → code  에이전트가 게임사마다 고른 RTP 하나 · SKIN 하나

실행 해석   1. game.variant_type = NONE → provider_game_id로 실행, 세션 variant_type = NONE
              2. 에이전트 선택 agent_provider_variant(agent, provider, game.variant_type).code
                 없으면 provider_variant.is_default 코드
              3. game_variant(game, type, code) 행 → launch_id. 행이 없거나 launchable = false면 실행 거부(10008)
                 — 다른 코드로 조용히 바꿔 실행하지 않는다 (에이전트가 고른 RTP/SKIN과 다른 것을 주면 안 된다)
              4. 해석 결과(type · code · launch_id)를 game_session에 고정. 콜백은 세션의 것만 믿는다

게임 목록 동기화  게임사 목록 API → game.launchable · game_variant.launchable 갱신. 목록에서 사라진 게임은
              launchable = false로 내리지 삭제하지 않는다 (거래 이력이 game_id를 가리킨다)

실행 가능   wallet_group_provider.enabled(에이전트 마스터 안) ∧ game.enabled ∧ game.launchable ∧ NOT agent_game_disabled
              ∧ provider.status = ACTIVE(점검 중 제외) ∧ 변형 해석 성공
DEBIT 허용   실행 가능 ∧ agent ACTIVE(D16) ∧ session.terminated_at IS NULL ∧ (선불이면 잔액)
CREDIT·CANCEL·END_ROUND  게임 on/off · 세션 종료와 무관하게 통과 — 진행 중 라운드는 반드시 끝낸다
```

### 한도 한 테이블 — 게임사 코드도 행이다

```
PLATFORM 행      우리가 정한 한도. 축(에이전트·회원·게임사·카테고리·게임)을 골라 채운다
PROVIDER_CODE 행 게임사가 공표한 베팅라인 프리셋. (provider_code, currency, provider_limit_code)로 고유
                  예) EVOLUTION · KRW · L_EVL_KRW01 · min 1,000 · max 5,000,000

해석  각 필드(min_bet · max_bet · max_win)를 좁은 축부터 골라 COALESCE
      member > game > category > provider > agent > 전역   (PLATFORM 행만)
실행  유효 한도가 정해지면 같은 (provider, currency)의 PROVIDER_CODE 행 중
      [min, max]가 유효 한도를 담는 가장 좁은 코드를 골라 launch의 limit 파라미터로 보낸다
      → 선택된 코드는 game_session.provider_limit_code에 남는다
```

### 제약

- `bet_limit` PLATFORM: `UNIQUE (agent_id, member_id, provider_code, game_category, game_id, currency) NULLS NOT DISTINCT WHERE source = 'PLATFORM'`. PROVIDER_CODE: `UNIQUE (provider_code, currency, provider_limit_code) WHERE source = 'PROVIDER_CODE'`. **기준은 라운드 누적**(C4).
- `provider_integration`: `UNIQUE (provider_code, environment, mode, variant_type, variant_code, currency, wallet_group_id) NULLS NOT DISTINCT` — 변형 축은 (유형, 코드) 한 쌍이 한 축이다. 같은 축 조합이 둘이면 **저장 시점에 차단**.
- `game`: `UNIQUE (provider_code, provider_game_id)`. 라이브 테이블은 `category = 'LIVE'`인 행이고 `provider_game_id`가 곧 게임사 table id — 별도 테이블도, 별도 컬럼도 없음. `variant_type`은 `CHECK IN ('RTP','SKIN','NONE')`; LIVE는 SKIN 또는 NONE, RNG는 RTP 또는 NONE(앱 규칙).
- `provider_variant`: `UNIQUE (provider_code, variant_type) WHERE is_default` — 유형당 기본 코드 하나. `game_variant`·`agent_provider_variant`의 `(provider_code, variant_type, variant_code)`는 여기로 FK(`game_variant`는 `game.provider_code`를 복제해 FK를 건다).
- **명칭은 4개 언어** — `provider.name`·`game.name`은 **영어(기본)**, `name_i18n`은 `{"ko": …, "zh": …, "ja": …}`. `CHECK (name_i18n ?& array[] OR jsonb 키 ⊆ {ko, zh, ja})`로 키를 제한하고, 표시 규칙은 **요청 언어 → 없으면 영어**(API 계층, 조용한 빈 문자열 금지). 게임사 목록 동기화가 주는 다국어 명칭은 `name_i18n`에 넣고, 없는 언어는 키를 만들지 않는다. 컬럼을 언어마다 늘리지 않는 이유는 카테고리 컬럼 폭발과 같은 안티패턴이기 때문(안티 6). 관리자 화면은 로그인 사용자 언어로, 에이전트 API는 `lang` 파라미터(기본 en)로 고른다. 정렬·검색은 `name_i18n->>'ko'` 식 표현식 인덱스로 필요한 언어만.
- `game.launchable`과 `game.enabled`는 다른 것이다 — 전자는 **게임사가 준 사실**(동기화가 덮어쓴다), 후자는 **우리 운영 결정**(동기화가 건드리지 않는다). 에이전트 단위 결정은 `agent_game_disabled`. 셋 다 통과해야 실행·DEBIT.
- `provider.resend_policy`는 게임사가 *우리에게* 재전송하는 규칙이다(예: Evolution credit 1분·5분·10분 3회, Allbet 36시간까지 10회, PP 24시간). **멱등 키 캐시 TTL은 가장 긴 스케줄보다 길어야 한다**(≥ 48h) — DB unique는 영구라 최종 방어는 된다.
- 통화 비율은 **폴백이 없다.** 게임사 경계는 `provider_currency`가, 에이전트 경계는 `currency`가 각각 책임진다. 한쪽이 비어 있으면 그 경계의 요청을 거부한다(설정 누락을 조용히 1로 처리하지 않는다).

## 05 자산 로그

복식 엔트리 쌍 대신 **자산 로그**다(D20). 잔액이 바뀌는 모든 순간 `asset_log`에 한 줄 — 얼마가, 어떤 사유로, **얼마에서 얼마로** 바뀌었는지. 시스템 충전처럼 상대편이 우리 밖에 있는 변동은 한 줄이고, 하위 지급처럼 우리 안에서 옮겨 가는 변동은 두 줄이 `transfer_id`로 묶인다. GGR은 실시간으로 쫓지 않는다 — **기간과 kind로 이 로그를 합산하면** 나온다. `agent_settlement`는 없다.

```mermaid
erDiagram
  agent ||--o{ asset_log : "ref"
  asset_log }o--|| wallet_currency : "WALLET · last_log_id"
  asset_log }o--|| member_holding : "HOLDING · last_log_id"
  asset_log }o--|| member_game_wallet : "GAME_WALLET · last_log_id"
  asset_log o|--o| asset_log : "transfer_id (내부 이동 쌍)"

  asset_log {
    bigint log_id PK
    text asset_kind "WALLET|HOLDING|GAME_WALLET"
    bigint agent_id FK "행위 에이전트 · 월렛 공유 시 집계 축"
    bigint wallet_currency_id FK "WALLET일 때"
    bigint member_id FK "HOLDING·GAME_WALLET일 때"
    text provider_code FK "GAME_WALLET일 때"
    text currency
    bigint asset_seq "자산별 단조 · UK(자산키, asset_seq)"
    text kind "CHARGE|CHARGE_RECALL|SETTLEMENT_PAYOUT|DOWN_PAY|UP_COLLECT|MEMBER_DIST|MEMBER_COLLECT|PROVIDER_IN|PROVIDER_OUT|BET|WIN|CANCEL|BONUS|RESETTLE_REFUND|RESETTLE_RECOVERY|GROUP_CARRY|OPENING|ADJUST"
    numeric amount "부호 있음"
    numeric balance_before "변동 전"
    numeric balance_after "변동 후 = before + amount"
    bigint transfer_id "내부 이동이면 상대 로그와 공유"
    text ref_type "charge_request|charge_recall|game_transaction|campaign_registration|group_replace|migration|manual"
    bigint ref_id
    text idempotency_key UK "모든 쓰기에 멱등 키"
    text correlation_id
    bigint actor_admin_id FK "수동 조작 시"
    timestamptz created_at "파티션 키 · 일 단위"
  }
  wallet_currency {
    bigint wallet_currency_id PK
    bigint group_id FK
    text currency
    numeric balance
    bigint last_log_id FK
  }
  member_holding {
    bigint member_id PK
    text currency PK
    numeric balance
    bigint last_log_id FK
  }
  member_game_wallet {
    bigint member_id PK
    text provider_code PK
    text currency PK
    numeric balance
    bigint last_log_id FK
  }
```

### kind별로 몇 줄이 남는가

```
[상대편이 밖에 있음 · 한 줄]
CHARGE             WALLET  +point_amount            ref charge_request (충전 완료 시 · 행이 없으면 생성)
CHARGE_RECALL      WALLET  −amount                  잘못된 충전의 회수 · ref charge_recall · 선불은 잔액 한도 내
SETTLEMENT_PAYOUT  WALLET  −amount                  정산 지급 · ref settlement_statement
OPENING            WALLET|HOLDING|GAME_WALLET  +초기값   이행 개시 · 후불 음수 포함
ADJUST             임의    ±amount                  운영자 정정 · reason 필수
BET  (심리스)      WALLET  +stake                   ref game_transaction
WIN  (심리스)      WALLET  −win 전액                 에이전트에게는 paid만 (D06)
BONUS(심리스)      WALLET  −amount                  캠페인 당첨 포함 · ref campaign_registration
RESETTLE_*(심리스) WALLET  ∓amount                  게임사 재정산(refund/recovery) · 에이전트에 resettlement 콜백

[우리 안에서 옮김 · 두 줄 · transfer_id 공유 · amount 합 0]
DOWN_PAY           WALLET 상위 −a   ·   WALLET 하위 +a        조상·자손 마스터 · 같은 요율 그룹만
UP_COLLECT         WALLET 하위 −a    ·   WALLET 상위 +a
GROUP_CARRY        WALLET 옛그룹 −a      ·   WALLET 새그룹 +a          그룹 교체 (D03)
MEMBER_DIST        WALLET −a          ·   HOLDING +a            트랜스퍼
MEMBER_COLLECT     HOLDING −a        ·   WALLET +a
PROVIDER_IN        HOLDING −a        ·   GAME_WALLET +a        월렛을 거치지 않음
PROVIDER_OUT       GAME_WALLET −a    ·   HOLDING +a
BET  (트랜스퍼)    GAME_WALLET −stake ·  WALLET +stake
WIN  (트랜스퍼)    WALLET −paid       ·   GAME_WALLET +paid     초과분은 월렛에 남음 (D06)
BONUS(트랜스퍼)    WALLET −a          ·   GAME_WALLET +a        캠페인 당첨
RESETTLE_REFUND    WALLET −a          ·   GAME_WALLET +a        게임사 재정산 · 환불
RESETTLE_RECOVERY  GAME_WALLET −a    ·   WALLET +a              게임사 재정산 · 회수 · 지갑 부족분은 에이전트 몫
CANCEL             원본의 각 줄을 역부호로 · 원본 참조 필수
금지  GAME_WALLET ↔ GAME_WALLET 쌍 (D07)
```

### 불변식 — 무엇을 대사하는가

- **체인** — 같은 자산에서 `asset_seq = n+1`인 줄의 `balance_before`는 `n`의 `balance_after`와 같다. 끊기면 누락이나 경합이다.
- **현재값** — 잔액 테이블의 `balance` = `last_log_id`가 가리키는 줄의 `balance_after`.
- **내부 이동** — 같은 `transfer_id`의 두 줄은 `amount` 합이 0이고 통화가 같다.
- **GAME_WALLET ↔ GAME_WALLET 쌍 0건**(D07) · **선불 WALLET의 `balance_after` < 0인 줄 0건** · **HOLDING·GAME_WALLET의 `balance_after` < 0인 줄 0건**(D15).
- **2026-12-13 구현(계획서 0009 · 일일 원장 점검).** 워커가 매일 00:30 UTC에 전날(UTC 하루)을 검사한다 — **월렛 줄의** 체인(앞 순번의 줄이 있다 · 뒤 잔액이 이어진다 · 순번 1은 0에서 시작 · 같은 순번이 둘이 아니다) · 현재값(모든 통화 잔액 행) · 내부 이동. 결과는 `ledger_check_run` · `ledger_check_issue`(§08). 회원 자산의 체인 · 현재값과 음수 잔액 줄의 검사는 아직 없다 — 회원 자산의 줄이 생기면 점검이 `UNCHECKED_ASSET`으로 알린다. **2026-12-14(계획서 0024 · V0028)**: 회원 자산(게임사 지갑 · 대기 잔액)의 체인 · 현재값도 본다 — `member_game_wallet` · `member_holding`에 `last_asset_seq`가, `ledger_check_issue`에 `asset_kind` · `member_id` · `provider_code` · `currency`가 생겼고 `UNCHECKED_ASSET`은 더 나오지 않는다. 트랜스퍼의 게임 거래는 회원 게임사 지갑 ↔ 월렛 통화의 내부 이동 두 줄(`transfer_id` 공유 · 합 0)로 적힌다.
- **잔액은 줄로 설명되어야 한다.** 잔액을 직접 넣는 곳(개발 시드 · 레거시 이관)은 `OPENING` 줄(순번 1 · 앞 잔액 0)을 함께 넣는다. 줄 없는 잔액은 현재값 검사에 걸린다.

### GGR은 이렇게 나온다

```
SELECT SUM(amount)                      -- 양수 = 하우스 이익
  FROM asset_log
 WHERE asset_kind = 'WALLET' AND agent_id = ?   -- agent_id는 행위 에이전트 · 월렛을 공유해도 에이전트별로 나뉜다
   AND kind IN ('BET','WIN','CANCEL','BONUS')
   AND created_at >= :s AND created_at < :e    -- 에이전트 타임존으로 계산한 UTC 구간

두 모드 모두 WALLET 쪽 줄만 보면 된다 — 심리스는 그 줄이 유일하고, 트랜스퍼는 상대 줄이 회원 지갑이라 제외된다.
정산서(D18)는 이 합산을 기간 스냅샷으로 굳힌다. 누적 GGR 컬럼은 어디에도 없다.
```

### 동시성

`balance_before`·`balance_after`가 맞으려면 자산별로 갱신이 직렬화되어야 한다. Redis Lua가 잔액을 원자 갱신하면서 같은 스크립트에서 `aseq:{자산키}`를 `INCR`해 **전·후 잔액과 순번을 함께 돌려준다.** DB 삽입은 그 값을 그대로 적는다 — 삽입 순서가 뒤바뀌어도 체인은 `asset_seq`로 잇는다. DB가 실패하면 Redis를 보상하고, Redis가 비면 잔액 테이블에서 다시 채운다. **진실은 DB, 판정은 Redis.**

`asset_log`는 트랜스퍼에서 거래당 두 줄이라 하루 2,000~4,000만 행이다. `game_transaction`과 같은 이유로 **일 단위 파티션**이고, PK는 `(log_id, created_at)`. `idempotency_key`의 전역 unique는 파티션 안에서만 강제되므로 콜백 경로의 멱등은 `game_txn_dedup`이, 관리자 쓰기의 멱등은 Redis `idem:` + 요청 테이블(`charge_request` 등)의 unique가 맡는다.

## 06 게임 거래 · 라운드 · 콜백

`game_transaction`은 게임사가 보낸 사건이고, `asset_log`의 줄은 그 결과다. 회원은 두 모드 모두 `member_id`로 식별된다(D19). 거래마다 **회원 관점의 전·후 잔액**을 남기고, 당첨 한도 기록 6필드(D06)와 취소·재정산의 원본 참조가 여기 있다. 이 테이블은 **append-only**다 — 취소도 재정산도 원본 행을 고치지 않고 새 행을 쌓는다. **하루 2,000만 건**이 전제라 이 도메인은 **일 단위 파티션**이고, 그 때문에 두 가지 보조 테이블이 생긴다 — 파티션 밖에서 전역 unique를 지키는 `game_txn_dedup`, 진행 중 라운드만 담는 `game_round_open`. **스포츠**도 이 도메인이다 — 돈이 움직이는 사건은 전부 `game_transaction` 행이고, 스포츠 게임사 콜백의 **예약 → 베팅 확정 → 커밋/취소 → 정산(반복)** 흐름과 게임사가 함께 보내는 부가 정보는 다섯 테이블(`sports_reservation`·`sports_purchase`·`sports_bet`·`sports_bet_selection`·`sports_settlement_change`)이 든다. 기준은 BTi Seamless API 4.4.3이고, 다른 스포츠 게임사도 같은 흐름이라 어댑터가 이 모델로 정규화한다.

```mermaid
erDiagram
  game_txn_dedup ||--|| game_transaction : "6키 → (txn_id, settled_at)"
  game_round_open ||--o{ game_transaction : "진행 중"
  game_round ||--o{ game_transaction : "종결 후"
  game_round_open ||--o| game_round : "FINISHED 시 이동"
  game_transaction o|--o| game_transaction : "original_txn_id (앱 검증)"
  game_transaction ||--o| game_transaction_raw : "raw payload"
  game_transaction ||--o{ asset_log : "ref_type=game_transaction"
  game_transaction ||--o{ agent_callback : "seamless outbound"
  agent_callback ||--o{ agent_callback_attempt : "retries"
  game_transaction ||--o{ provider_callback_log : "inbound"
  member ||--o{ game_round_open : "ref"

  %% 구현 메모(계획서 0023): type 에 CANCEL_OF 도 든다 — mapping_id 자리에 원 거래의 ID · "이 베팅은 이미 취소됐다". V0079(계획서 0171)가 provider_txn_id 를 mapping_id 로 바꾸고 provider_round_id 를 더했다. response_snapshot = {"code","balance"}(실패도 저장)
  game_txn_dedup {
    bigint member_id PK
    text currency PK
    text type PK
    text provider_code PK
    text mapping_id PK "베팅과 정산을 잇는 값 · 없으면 트랜잭션 ID"
    text provider_round_id PK "게임사 라운드 ID · NOT NULL"
    bigint txn_id "원 거래"
    timestamptz settled_at "원 거래 파티션 핀"
    jsonb response_snapshot "중복 시 돌려줄 원 응답"
    timestamptz created_at "7일 보존 · retention_policy"
  }
  game_round_open {
    bigint round_id PK
    bigint agent_id FK
    bigint member_id FK
    text provider_code FK
    text game_id FK
    text provider_round_id "UK(agent,provider,round)"
    text currency
    numeric sum_bet
    numeric sum_win
    numeric sum_paid
    numeric sum_excess
    numeric cap_round_accum "라운드 누적 한도 C4"
    timestamptz started_at
    timestamptz last_event_at "고아 라운드 판정"
  }
  game_round {
    bigint round_id PK
    timestamptz finished_at PK "파티션 키 · 일"
    bigint agent_id FK
    bigint member_id FK
    text provider_code FK
    text game_id FK
    text provider_round_id
    text currency
    text status "FINISHED|VOID"
    numeric sum_bet
    numeric sum_win
    numeric sum_paid
    numeric sum_excess
    timestamptz started_at
  }
  game_transaction {
    bigint txn_id PK
    timestamptz settled_at PK "파티션 키 · 일 · 조회 축 · 기본 60일 보존"
    bigint seq UK "단조 커서 · 시퀀스 발급 · UK는 (seq, settled_at)"
    bigint round_id "open 또는 history · 하드 FK 없음"
    bigint agent_id FK
    bigint member_id FK "NOT NULL"
    text provider_code FK
    text game_id FK
    text currency
    text type "BET|WIN|CANCEL|BONUS|RESETTLE · 스포츠 RESERVE|RESERVE_DEBIT|RESERVE_CANCEL|RESERVE_COMMIT|SETTLE|SETTLE_DEBIT"
    text resettle_type "REFUND|RECOVERY · RESETTLE · 스포츠 RESERVE_COMMIT=REFUND · 재정산 SETTLE=REFUND · SETTLE_DEBIT=RECOVERY"
    bigint campaign_registration_id "캠페인 라운드면 · 하드 FK 없음"
    bool is_campaign_round
    text provider_txn_id "게임사 txId"
    text ref_id "베팅↔당첨 매핑"
    numeric amount "실제 금액 단위"
    numeric win_amount "D06"
    numeric paid_amount "min(win, cap)"
    numeric excess_amount
    text cap_axis
    numeric cap_limit
    numeric cap_round_accum
    numeric balance_before "회원 관점"
    numeric balance_after
    text balance_source "OUR_WALLET|AGENT_REPORTED"
    bigint original_txn_id "CANCEL·RESETTLE 필수 · 참조만 · 앱 검증"
    timestamptz original_settled_at "원본 파티션 핀"
    bool is_finished "이 행 시점의 라운드 종결 여부"
    bool is_cancel "이 행이 취소 행인지 · 원본은 갱신하지 않음"
    bool max_win_exceeded
    text status "PENDING|SETTLED|FAILED"
    text fail_state "NONE|ERROR|CLEAR|REFUND"
    text correlation_id
    timestamptz received_at
  }
  game_transaction_raw {
    bigint txn_id PK
    timestamptz settled_at PK "파티션 키 · 일 · 30~90일 보존"
    jsonb payload "토큰 마스킹"
    timestamptz received_at
  }
  agent_callback {
    bigint callback_id PK
    timestamptz created_at PK "파티션 키 · 일"
    bigint agent_id FK
    bigint txn_id
    bigint round_id
    text kind "BALANCE|DEBIT|CREDIT|END_ROUND|BONUS|RESETTLEMENT"
    jsonb request_body "마스킹"
    int response_status
    numeric response_balance
    text status "SUCCESS|FAILED|RETRYING|RETRY_SUCCESS"
    int attempt_count
    timestamptz next_retry_at
    text correlation_id
  }
  agent_callback_attempt {
    bigint attempt_id PK
    bigint callback_id
    int attempt_no
    int http_status
    int response_time_ms
    text error
    timestamptz sent_at "파티션 키 · 일"
  }
  provider_callback_log {
    bigint log_id PK
    timestamptz received_at PK "파티션 키 · 일 · 30~90일 보존"
    text provider_code FK
    bigint agent_id FK
    bigint txn_id
    text path
    jsonb request_body "마스킹"
    int response_code
    int processing_ms
    text correlation_id
  }
```

### 왜 일 단위인가 — 2,000만 건/일 기준

|  | 월 파티션 | 일 파티션 |
|---|---|---|
| 핫 파티션 | 6억 행 · ≈480GB | 2,000만 행 · ≈16GB |
| 핫 인덱스 | ≈180GB — 64GB RAM 초과. 멱등키(UUID)가 무작위 삽입이라 월말로 갈수록 랜덤 I/O | **≈6GB — RAM 안.** 월초·월말 지연 차이 없음 |
| vacuum · freeze | 파티션당 시간 단위 | 분 단위 |
| 파티션 수 (기본 60일 + 선생성 14일) | 3 | ≈75 — 모든 조회가 `settled_at` 범위를 들고 다니면 문제 없음. 보존을 13개월로 늘려도 ≈400 |
| 정리 단위 | 0.5TB 한 번에 | 16GB씩 |

행 ≈ 0.8KB(힙 500B + 인덱스 300B) → 하루 16GB, **기본 60일 온라인 ≈ 1TB**(13개월이면 5.8TB). 원문은 별도로 하루 20~40GB — 저장량의 주범이라 보존 기간이 더 짧다.

### 보존 — 기본 60일, 사용량에 따라 조정

```
기본값     game_transaction · game_round · agent_callback · agent_callback_attempt   60일
            game_transaction_raw · provider_callback_log                             30~90일 (C8)
            game_txn_dedup                                                            7일  (게임사 재전송 최장 36h)
            asset_log                                                                 13개월 이상 — 잔액·정산·GGR의 근거
            agg_bucket · settlement_statement · charge_* · audit_log                  삭제 없음
            agg_member_bucket                                                         13개월 (회원별 통계 · retention_policy)

조정       retention_policy(table_name → retain_days) 한 행을 바꾸면 다음 drop 배치부터 적용
            늘리기: 즉시 (drop이 멈출 뿐) · 줄이기: 다음 배치에 지난 파티션이 한꺼번에 detach
            줄일 때는 aggregation lag(버킷 워커 지연)와 진행 중 대사 창(게임사 기준 일자 + 36h)을 넘지 못한다 — 하한 7일

60일 뒤에도 남아야 하는 것은 이미 다른 곳에 있다
            잔액·GGR·정산      asset_log (13개월+) · settlement_statement 스냅샷 (D18)
            통계·조회          agg_bucket (15분 버킷, 삭제 없음) — 재집계는 보존 창 안에서만 가능
            분쟁 대응          detach된 파티션의 S3 Parquet (선택, C8) — 거래 상세 화면은 창 밖이면 “아카이브” 응답
            에이전트 이력 API  최대 1시간 구간이라 창 안 · 창 밖 요청은 10012 Invalid search period

drop 순서   dedup(7일) → raw·콜백 로그 → 거래·라운드·에이전트 콜백 → (13개월+) asset_log
            뒤의 것이 앞의 것을 가리키지 않게 잡았다 — 고아 참조가 생기지 않는다
```

### 파티션이 강제하는 세 가지

- **멱등키는 파티션 밖에** — PG는 파티션 테이블의 unique에 파티션 키를 요구하므로 키의 unique를 `game_transaction`에 걸면 어제 거래와 같은 키가 오늘 파티션에 들어간다(Allbet은 36시간까지 재전송). `game_txn_dedup`은 파티션이 없고(자체 7일 보존만 일 단위 drop), 콜백은 **여기에 먼저 insert**해 충돌이면 `response_snapshot`을 그대로 돌려준다. 원 거래의 `(txn_id, settled_at)`도 여기서 얻어 **파티션 하나로 핀**한다.
- **시간 없는 조회는 열린 라운드 테이블로** — CREDIT·CANCEL·END_ROUND가 라운드를 찾을 때 시간 범위가 없으면 파티션 400개를 다 찌른다. 콜백이 찾는 라운드는 언제나 진행 중이므로 `game_round_open`(파티션 없음, 자연키 unique)에서 찾고, FINISHED 시 `game_round`(일 파티션, `finished_at`)로 옮긴다. `last_event_at`이 오래된 열린 라운드는 고아 판정 → 게임사 미종결 조회(`cap_incomplete_rounds`) 또는 VOID.
- **하드 FK를 두지 않는다** — 파티션 테이블을 가리키는 FK는 참조 컬럼이 unique여야 하고 그러면 `(id, 시각)` 두 컬럼이 된다. 자기참조(`original_txn_id`), 라운드, 캠페인 등록, 콜백 → 거래는 전부 앱 검증 + 대사. `original_settled_at`을 함께 저장해 원본 조회가 파티션 하나로 끝나게 한다.

### 스포츠 — 예약·구매·베팅·선택·정산 변경

스포츠 게임사(BTi 기준)는 카지노와 달리 **한 번의 구매를 여러 콜백으로 쪼개서** 보낸다. Reserve로 스테이크를 선점하고, 베팅마다 DebitReserve로 확정 정보를 보내고, CommitReserve로 예약을 닫으면서 차액을 돌려주며, 이후 경기마다 CreditCustomer/DebitCustomer가 *변경 단위*로 온다 — 한 구매에 정산 콜백이 수십 번 올 수 있고, 순서가 뒤바뀌기도 하며, 재정산은 별도 명령이 아니라 상태가 바뀐 Credit/Debit이다. 그래서 스포츠는 **예약**(선점의 생명주기), **구매**(정산의 단위·열린 상태 허브), **베팅**(DebitReserve 단위), **선택**(경기·마켓 라인), **정산 변경**(Credit/Debit의 Change 하나하나, append-only) 다섯으로 나눈다. 레거시 3테이블(RESERVATION·BET·BET_LINE)에 구매와 정산 변경이 더해진 것이고, 예약이 다시 테이블로 돌아온 이유는 아래 “예약이 테이블인 이유”에 있다.

```mermaid
erDiagram
  member ||--o{ sports_reservation : "reserve"
  sports_reservation ||--o| sports_purchase : "1:1 · 부분 캐시아웃은 자식 구매"
  sports_purchase o|--o{ sports_purchase : "parent (partial cashout)"
  sports_purchase ||--o{ sports_bet : "DebitReserve 단위"
  sports_bet ||--o{ sports_bet_selection : "lines"
  sports_purchase ||--o{ sports_settlement_change : "Credit/Debit의 Change"
  sports_bet_selection ||--o{ sports_settlement_change : "selection 변경"
  sports_bet ||--o{ sports_settlement_change : "bet 변경"
  sports_reservation ||--o{ game_transaction : "RESERVE·DEBIT·CANCEL·COMMIT"
  sports_settlement_change ||--o| game_transaction : "SETTLE·SETTLE_DEBIT"

  sports_reservation {
    bigint reservation_id PK
    bigint agent_id FK
    bigint member_id FK
    text provider_code FK
    text game_id FK "스포츠북 게임 행"
    text provider_reserve_id "reserve_id · UK(provider, id) · 멱등키"
    text ext_session_id "우리 세션 토큰 · extSessionID"
    text currency
    text status "OPEN|DEBITED|COMMITTED|CANCELLED|VOID"
    numeric reserve_amount "선점액 · 0 = 프리벳"
    numeric debited_amount "Σ DebitReserve · 앱 갱신"
    numeric refund_amount "커밋 시 reserve − debited (≤0.01 무시)"
    text reserve_amount_type "REAL|FREEBET|RISKFREEBET"
    bigint reserve_txn_id "RESERVE 거래"
    timestamptz reserve_settled_at "파티션 핀"
    bigint close_txn_id "COMMIT 또는 CANCEL 거래"
    timestamptz commit_received_at "DebitReserve 없이 온 커밋 · 보류"
    timestamptz closed_at
    timestamptz last_event_at "보류 커밋 · 고아 예약 판정"
    timestamptz created_at
  }
  sports_purchase {
    bigint purchase_pk PK
    bigint reservation_id FK "NULL = 예약 없이 알게 된 구매"
    bigint parent_purchase_pk FK "부분 캐시아웃 원본"
    bigint agent_id FK
    bigint member_id FK
    text provider_code FK
    text provider_purchase_id "purchase_id · UK(provider, id) · 정산이 찾는 키"
    text currency
    text status "OPEN|CLOSED"
    numeric total_stake "Σ bet.stake(확정)"
    numeric total_paid "Σ SETTLE − Σ SETTLE_DEBIT · 우리 계산"
    numeric provider_current_balance "CurrentBalance · 게임사 누적"
    int line_count
    int open_line_count
    int settled_line_count
    int won_line_count
    int lost_line_count
    int cancelled_line_count
    int draw_line_count
    int cashout_line_count
    bigint last_seq_num "정산 순서 · 큰 것이 최신"
    timestamptz last_change_created_at "같은 seq면 CreationDateUTC로"
    bool is_free_bet
    text bonus_id
    text bonus_campaign_id
    text action_type "마지막 변경의 ActionType"
    timestamptz opened_at
    timestamptz closed_at "CurrentStatus=Closed · 보존 기준"
  }
  sports_bet {
    bigint bet_pk PK
    bigint purchase_pk FK
    text provider_bet_id "BetID · UK(provider, id)"
    text provider_req_id "DebitReserve req_id · 멱등키"
    int bet_type_id "1 Single · 2 Combo · 3/13 System · 5/7 QA · 6 Exact Score"
    text bet_type_name
    numeric stake "트레이더가 받아준 금액"
    numeric org_stake "회원이 건 금액 · 부분 수락이면 stake가 더 작다"
    numeric valid_stake "상태별 규칙으로 계산 · 통계용"
    numeric odds_dec "결합 배당"
    numeric gain "예상 환급 · 스테이크 포함"
    int status_code "0 Opened 1 Lost 2 Won 3 Draw 4 Canceled 16 Half Lost 17 Half Won 32 Cashout 7~31 순위"
    text status "최신 Bets.NewStatus"
    bool is_free_bet
    bool is_live
    text action_type "Risk Free Bet|Combo Bonus|Early Payout|Partial Cash Out"
    text partial_cashout_original_bet_id
    numeric remaining_stake_after_cashout
    int combo_lines "ComboBetNumersLines"
    int combinations
    bigint debit_txn_id "RESERVE_DEBIT 거래"
    timestamptz debit_settled_at
    text platform "W|M"
    jsonb extra "게임사 고유 · 세금·보너스 필드"
    timestamptz placed_at "CreationDate"
    timestamptz settled_at "BetSettledDate · NULL = 미정산"
  }
  sports_bet_selection {
    bigint selection_pk PK
    bigint bet_pk FK
    int selection_no "SelectionID 0,1,2 …"
    text provider_line_id "NewLineID / EncodedID"
    int branch_id "종목 · game 행(SPORTS)과 매핑"
    text branch_name
    text master_league_id
    text league_id "NewLeagueID"
    text league_name
    text event_id "NewEventID"
    text event_name
    text home_team
    text away_team
    timestamptz event_date_utc
    int event_type_id
    text event_type_name
    text line_type_id "ML · HC · O/U"
    text line_type_name
    int row_type_id "1 Home/Over · 2 Draw/Under · 3 Away"
    numeric points "핸디캡 · 오버언더 기준점"
    numeric odds_dec
    text your_bet "회원의 선택 · 예) Over 60.5"
    text market_id
    bool is_live
    text live_score "베팅 시점 스코어 · home:away"
    text score "최종 스코어 XX:XX"
    int status_code "선택 최신 상태"
    text status
    jsonb names_i18n "Trans* 번역 명칭"
  }
  sports_settlement_change {
    bigint change_pk PK
    bigint purchase_pk FK
    bigint bet_pk FK "NULL = 선택만 바뀜"
    bigint selection_pk FK "NULL 가능"
    text provider_change_id "Change ID · 문자열 · 콤보 보너스는 _1 접미 · UK(provider, id)"
    text provider_req_id "req_id · 멱등키"
    text command "CREDIT_CUSTOMER|DEBIT_CUSTOMER"
    int seq_num "요청 순서"
    timestamptz creation_date_utc "게임사 생성 시각"
    int old_status_code
    int new_status_code
    text old_bet_status
    text new_bet_status "Bets.NewStatus · 티켓 상태"
    numeric amount "이 변경으로 지급(+)/회수(−)한 금액"
    numeric prev_balance "게임사 관점 · 구매 누적"
    numeric new_balance
    text action_type "Combo Bonus|Early Payout|Partial Cash Out|Risk Free Bet"
    bool is_resettlement "OldStatus≠Opened 이고 상태·잔액이 바뀜 → 우리 판정"
    text triggered_result
    bigint txn_id "SETTLE 또는 SETTLE_DEBIT 거래 · 금액 0이면 NULL"
    timestamptz txn_settled_at
    timestamptz received_at
  }
```

### 콜백 7종과 우리 처리 — 예약 흐름

```
ValidateToken    operatorToken(우리 게임 세션 토큰) → 세션·회원 검증 → cust_id = cust_login = wallet_id(영문·숫자·_만 허용, 생성 후 불변),
                   currency(회원 통화 · 게임사 쪽에서 불변), balance, extSessionID = 세션 토큰, data XML = 종목별 한도(bet_limit → Sport/Branch Min·MaxBet)
                   오류 허용: -2 회원 없음 · -3 토큰 무효 · -6 제한 회원. 게임 OFF·에이전트 비활성·세션 종료는 -6
Reserve          reserve_id 멱등 · amount(0 = 프리벳) · XML은 임시 티켓(확정 정보는 DebitReserve)
                   → 게이트(비활성·게임 OFF·세션·한도) → 잔액 판정(선불 월렛 통화·회원) → game_transaction RESERVE(−amount, asset_log BET)
                   → sports_reservation OPEN + sports_purchase OPEN(구매 ID는 아직 모름) → trx_id = txn_id, balance
                   오류 허용: -2 · -4 잔액 부족 · -6 · -23 세션 없음. 응답 없음이면 게임사가 CancelReserve를 성공할 때까지 보낸다
DebitReserve     req_id 멱등 · reserve_id · purchase_id · amount ≤ 예약액(합계 초과는 0.01까지 허용) · XML = 확정 베팅(Bet + Selections)
                   → 예약 OPEN|DEBITED 확인(없으면 거부하지 않고 오류 0 + 운영 큐 — 이 명령은 오류를 받지 않는다) → game_transaction RESERVE_DEBIT(금액 이동 없음 · 정보 행)
                   → sports_bet + sports_bet_selection 저장 · purchase.provider_purchase_id 확정 · reservation.debited_amount += amount · status DEBITED
                   부분 수락: stake < org_stake — 차액은 커밋에서 돌아온다. trx_id는 매 응답 다르게(게임사가 수신 확인 지표로 쓴다)
CancelReserve    reserve_id 멱등 · DebitReserve가 하나라도 있으면 오류 · 예약이 없으면 오류 0 + "Reserve was not found"
                   → game_transaction RESERVE_CANCEL(+reserve_amount, asset_log CANCEL · 원본 = RESERVE) → reservation CANCELLED · purchase CLOSED
CommitReserve    reserve_id 멱등 · purchase_id · 오류 불가 · 중복이면 첫 응답의 trx_id 그대로
                   → refund = reserve_amount − debited_amount. 0.01 이하면 0. 양수면 game_transaction RESERVE_COMMIT(+refund, resettle_type REFUND, asset_log RESETTLE_REFUND · 원본 = RESERVE)
                   차액은 원금(예약액)보다 작은 것이 정상이고 그대로 돌려준다 — 심리스는 에이전트에 resettlement(refund) 콜백(부분 취소 credit이 아니다)
                   → reservation COMMITTED · closed_at
                   DebitReserve 없이 커밋이 먼저 오면(망 지연) 오류 0으로 응답하되 refund는 계산하지 않고 commit_received_at만 찍는다 — 뒤에 DebitReserve가 오면 그때 커밋을 마무리.
                   24시간 넘게 DebitReserve가 없으면 운영 큐(게임사는 성공할 때까지 재전송하므로 정상이면 온다)

정산 흐름 (CreditCustomer / DebitCustomer)
                   req_id 멱등 · purchase_id · amount · XML = Purchases → Purchase → Selections → Selection → Changes → Change → Bets → Bet
                   한 명령에 여러 구매가 묶여 올 수 있다(2분 창 합산) → 구매마다 나눠 처리, 응답 trx_id는 하나(우리 txn_id 중 첫 것)
                   Change 하나 = sports_settlement_change 한 행(append-only). 같은 Change ID가 다시 오면 저장하지 않는다
                   금액: amount > 0 → game_transaction SETTLE(+amount, asset_log WIN) · amount = 0(패배·선택만 정산) → SETTLE 행 없이 변경만 저장
                        결과 정정(재정산) = 레거시 REFUND·RECOVERY — 금액은 원금·이전 지급액과 무관하게 게임사가 보낸 amount 그대로(상한·차감 계산 없음)
                          CreditCustomer이고 is_resettlement → SETTLE(+amount, resettle_type REFUND, asset_log RESETTLE_REFUND · 원본 = 마지막 SETTLE) → 심리스 resettlement(refund)
                          DebitCustomer → SETTLE_DEBIT(−amount, resettle_type RECOVERY, asset_log RESETTLE_RECOVERY · 원본 = 마지막 SETTLE) → 심리스 resettlement(recovery)
                          트랜스퍼 회수 시 지갑 부족분은 에이전트 몫(회원 잔액 ≥ 0 유지, 나머지는 월렛에서)
                        ActionType = Combo Bonus → SETTLE(asset_log BONUS) · PrevBalance/NewBalance는 0으로 온다
                   상태: 구매·베팅·선택의 최신 상태는 (seq_num, CreationDateUTC)가 큰 변경이 정한다 — 늦게 도착한 작은 seq는 저장만 하고 상태를 덮지 않는다
                        Changes.NewStatus = 선택(경기)의 상태 · Bets.NewStatus = 티켓의 상태 — 콤보는 선택이 Won이어도 티켓은 Opened일 수 있다
                        Bets.NewStatus가 Won|Lost|Draw|Canceled|Half*|Cashout 이고 Purchase.CurrentStatus = Closed → purchase CLOSED · game_round 기록
                   재정산: 별도 명령이 없다. OldStatus ≠ Opened 인 변경이 상태·잔액을 바꾸면 재정산 — is_resettlement는 우리가 판정해 표시(IsResettlement 필드는 쓰지 않는다)
                   캐시아웃: NewStatus = Cashout(Opened로 돌아가지 않음) · 부분 캐시아웃은 새 purchase_id가 생기고 PartialCashOutOriginalBetID가 원본 → 자식 구매 행(parent_purchase_pk)
                   프리벳: IsFreeBet=1 · 예약액 0 · 당첨금은 정상 SETTLE. 리스크프리는 패배 시 스테이크 반환이 SETTLE로 온다

재전송          Reserve·ValidateToken만 오류 허용. 나머지는 성공(0)을 받을 때까지 최장 7일 재전송 → 멱등은 game_txn_dedup(7일) + 스포츠 테이블의 게임사 ID unique가 최종 방어
                   provider.resend_policy에 등록 · 우리→에이전트 재시도 24시간 이상은 동일
세션·잔액       게임사 JS가 30초마다 balance API를 호출한다(회원 로그인 유지 겸용) → 콜백 처리 서버가 아니라 조회 경로로. 세션 종료(game/quit)면 -23
통화           IDR·VND는 게임사가 1:1000으로 자른다 → provider_currency.provider_wire_scale = 1000 (경계에서 한 번)
IP             ValidateToken·Reserve는 게임사 프론트 서버에서, 나머지는 백엔드 서버에서 온다 → provider_account에 두 IP 대역
```

### 예약이 테이블인 이유 · 구매가 라운드인 이유

```
예약  DebitReserve는 "예약이 있는가"를, CancelReserve는 "손댄 적이 있는가"를, CommitReserve는 "Σ차감이 얼마인가"를 물어야 한다
      전부 시간 없는 조회이고 상태가 바뀌는 생명주기가 있다 → 파티션 밖 sports_reservation(status · debited_amount)이 답한다
      game_round_open과 같은 역할이지만 스포츠 전용 컬럼이 많아 별도 테이블. 레거시가 이 테이블로 멱등을 잡은 것과 같은 자리
구매  정산 콜백은 purchase_id로 온다 — 예약이 닫힌 뒤 몇 주가 지나서, 수십 번. 구매가 열린 상태의 허브이고 game_transaction.round_id = purchase_pk
      구매가 Closed 되면 game_round에 한 행(sum_bet = total_stake · sum_win = total_paid) — 카지노 집계와 같은 길로 간다
      스포츠는 game_round_open을 쓰지 않는다(고아 라운드 판정이 경기 일정과 맞지 않는다). 열린 구매의 고아 판정은 event_date_utc + 7일
선택  종목(BranchID)은 game 행(category SPORTS · provider_game_id = BranchID)과 매핑 → 종목별 한도(bet_limit)·에이전트별 종목 OFF·집계가 카지노와 같은 축
      거래·세션의 game_id는 스포츠북 게임 행 하나(provider_game_id = SPORTSBOOK · variant NONE) — 실행 URL은 operatorToken 하나뿐이라 게임이 하나다
보존  다섯 테이블은 파티션이 없다(스포츠 건수는 카지노와 자릿수가 다르고, 구매가 몇 주씩 열려 있다). retention_policy: 구매 closed_at + 60일에 행 삭제(구매 → 베팅·선택·변경·예약 순)
      게임사 ID unique는 (provider_code, id)로 걸어 재전송 7일 창을 전부 덮는다
```

### 전·후 잔액의 의미

```
트랜스퍼  balance_source = OUR_WALLET      우리 member_game_wallet(회원, 게임사, 통화)의 전·후
          → asset_log GAME_WALLET 줄의 balance_before/after와 같아야 한다 (대사)
심리스    balance_source = AGENT_REPORTED  에이전트 콜백 응답의 balance = after
          before = after + (debit이면 +stake, credit이면 −paid)
          콜백이 실패·재시도 중이면 NULL로 두고 성공 시 채운다
```

### 제약

- `game_transaction` PK `(txn_id, settled_at)` · UK `(seq, settled_at)` — `seq`의 전역 유일성은 시퀀스가 보장한다.
- `type IN ('CANCEL','RESETTLE')`이면 `original_txn_id`·`original_settled_at NOT NULL`(행 단위 CHECK). 취소는 원본 `asset_log` 줄을 역부호로 — **원본 행은 어느 컬럼도 바뀌지 않는다**. 원본의 `is_cancel`·`status`도 뒤집지 않는다: “취소된 거래인가”는 `original_txn_id`로 가리키는 CANCEL 행의 존재로 판정한다.
- `paid_amount = LEAST(win_amount, cap_limit)`, `excess_amount = win_amount − paid_amount` — 앱이 계산해 저장, 대사가 검증.
- 인덱스(파티션마다): `(agent_id, settled_at)` · `(member_id, settled_at)` · `(round_id)` · `(seq)` · `(provider_code, settled_at)` · `(campaign_registration_id) WHERE NOT NULL`. 레거시 13개 대신 여섯.
- **재정산(RESETTLE)은 append-only** — 게임사가 종결된 거래를 되돌리거나(REFUND) 회수하는(RECOVERY) 사건이지만, 원본 `game_transaction`·`asset_log`·`game_round`는 **읽기만 하고 고치지 않는다.** 새 `game_transaction` 행(`type = RESETTLE`, `resettle_type`, `original_txn_id`)과 새 `asset_log` 줄(`RESETTLE_REFUND|RECOVERY`, 전·후 잔액)을 쌓고, 라운드 합계(`sum_*`)는 종결 라운드라면 재계산하지 않고 재정산 행을 별도로 합산해 보여 준다. 그래서 같은 원본에 재정산이 여러 번 와도 이력이 전부 남고, 대사는 “원본 + 그 뒤의 정정 행들”을 시간순으로 읽으면 된다. 심리스면 `/resettlement` 콜백. `UPDATE game_transaction`은 `status`(PENDING→SETTLED|FAILED)와 심리스의 `balance_*` 지연 채움 두 경우만 허용(권한으로 제한).
- **에이전트 콜백 재시도**(우리 → 에이전트): 1분 → 5분 → 10분 → 30분 → 1시간 × 23. 그 뒤는 운영 큐로.
- 모든 조회 API는 `settled_at` 범위를 **필수**로 받는다(이력 조회는 이미 최대 1시간). 범위 없는 조회는 dedup·open 테이블로만.
- 스포츠 unique(파티션 없음): `sports_reservation (provider_code, provider_reserve_id)` · `sports_purchase (provider_code, provider_purchase_id) WHERE NOT NULL` · `sports_bet (provider_code, provider_bet_id)` · `sports_bet (provider_code, provider_req_id)` · `sports_settlement_change (provider_code, provider_change_id)` · `sports_settlement_change (provider_code, provider_req_id, purchase_pk)`. 게임사 재전송(최장 7일)의 최종 방어선이다.
- `type IN ('RESERVE','RESERVE_DEBIT','RESERVE_CANCEL','RESERVE_COMMIT','SETTLE','SETTLE_DEBIT')`는 `category = 'SPORTS'` 거래 전용 — 다른 카테고리에 오면 거부(행 단위 CHECK는 걸지 않는다 — game_id 조인이 필요하므로 앱 규칙 + 대사). `RESERVE_CANCEL`·`RESERVE_COMMIT`·`SETTLE_DEBIT`과 재정산 `SETTLE`은 `original_txn_id NOT NULL`(각각 RESERVE·RESERVE·마지막 SETTLE) — 참조일 뿐 **금액을 원본으로 제한하지 않는다**(게임사가 보낸 amount 그대로). 정정의 `resettle_type`은 REFUND(+)·RECOVERY(−)로 레거시 REFUND·RECOVERY와 1:1. `RESERVE_DEBIT`은 자산 로그가 없는 정보 행(amount = 확정 스테이크, balance_before = balance_after).
- `sports_reservation.debited_amount ≤ reserve_amount + 0.01` (행 CHECK). `status = 'CANCELLED'`이면 `debited_amount = 0`. `refund_amount = GREATEST(reserve_amount − debited_amount, 0)`이되 0.01 이하는 0 — 앱 계산, 대사 검증.
- `sports_bet.valid_stake`: Won·Lost = stake · Half Won·Half Lost = stake/2 · Draw·Canceled·Cashout = 0 · Opened = NULL. 게임사가 유효 스테이크를 주지 않으므로 상태가 바뀔 때마다 우리가 다시 계산한다(정산·통계의 베팅액은 이 값).
- 정산 변경의 **최신 판정**: `(seq_num, creation_date_utc)` 사전순 비교. 같은 seq_num이 Credit·Debit 양쪽에 있으면 creation_date_utc가 큰 쪽. 작은 것이 늦게 오면 변경 행은 저장하되 `sports_purchase`·`sports_bet`·`sports_bet_selection`의 상태 컬럼은 갱신하지 않는다. 금액은 순서와 무관하게 요청마다 적용한다(각 요청의 amount가 그 변경의 증분).

## 07 충전 · 요율 · 정산

충전은 **시스템이 에이전트에게** 포인트를 넣어 주는 일이다. 에이전트가 **자기 마스터의 월렛 그룹**을 골라 신청하면 요청이 저장되고, 그룹 요율이 **실제 입금해야 할 금액**을 정한다 — 100,000 포인트에 요율 10%면 입금은 10,000(C10 확정 · 통화의 최소 단위 아래는 버린다). **선불은 충전 때만 · 후불은 정산 때만 돈을 받는다** — 후불 월렛의 충전은 입금 금액 0 · 결제 상태 NONE이다(계획서 0174 · V0085). 충전된 포인트는 그 그룹의 **해당 통화 월렛 통화**에 들어간다 — 행이 없으면 이때 만든다. 시스템은 결제 자체에는 관여하지 않는다. 상태 축이 둘이고(D21) 처리 단계마다 **운영자 메모**가 남는다. REQUESTED에서는 요청자가 취소하거나 운영자가 반려할 수 있고, CHARGED 이후의 정정은 취소가 아니라 **회수**다 — 회수마다 이력이 한 줄씩 남는다.

```mermaid
erDiagram
  agent ||--o{ charge_request : "ref"
  wallet_group ||--o{ charge_request : "target group"
  charge_request ||--o| asset_log : "CHARGED → kind=CHARGE"
  charge_request ||--o{ charge_recall : "회수 이력"
  charge_recall ||--|| asset_log : "kind=CHARGE_RECALL"
  currency ||--o{ exchange_rate : "통화 → 기준통화"
  agent ||--o{ agent_commission : "per category·kind"
  agent_commission ||--o{ agent_commission_tier : "구간"
  agent ||--o{ settlement_statement : "per period·currency"
  settlement_statement ||--o| asset_log : "PAID → SETTLEMENT_PAYOUT"

  charge_request {
    bigint charge_id PK
    bigint agent_id FK "신청 에이전트"
    bigint wallet_group_id FK "에이전트 마스터의 그룹"
    text currency
    numeric point_amount "요청 포인트 · 100,000"
    numeric charge_rate_snapshot "그룹 요율 · 0.10"
    numeric payment_amount "실제 입금액 = point × rate · 10,000"
    text charge_status "REQUESTED|CHARGED|CANCELLED|REJECTED|RECALLED"
    numeric recalled_amount "Σ charge_recall.amount"
    text requester_memo "신청 시"
    bigint requested_by FK "에이전트 관리자"
    timestamptz requested_at
    bigint charged_by FK "운영 담당자"
    timestamptz charged_at "충전 완료"
    text operator_memo "처리 시 운영자 메모"
    bigint cancelled_by FK "요청자"
    timestamptz cancelled_at
    bigint rejected_by FK "운영 담당자"
    timestamptz rejected_at
    text reject_reason
    text payment_status "PENDING|PAID|NONE(후불 — 입금 없음 · V0085)"
    timestamptz due_at "선택 · 미수금 경과 기준"
    bigint paid_confirmed_by FK "운영 담당자"
    timestamptz paid_confirmed_at "입금 확인"
    text payment_memo
    text idempotency_key UK
  }
  charge_recall {
    bigint recall_id PK
    bigint charge_id FK
    numeric amount "이번 회수액"
    text reason "필수"
    text memo
    bigint recalled_by FK "운영 담당자"
    timestamptz recalled_at
    bigint asset_log_id FK "CHARGE_RECALL 줄"
    text idempotency_key UK "같은 회수 두 번 막기 (V0017)"
  }
  exchange_rate {
    bigint exchange_rate_id PK "append-only · 가장 나중 줄이 지금 환율 (V0018)"
    text currency FK
    text base_currency FK
    numeric rate "통화 1 = 기준통화 얼마 · 0 초과 · 소수 12자리"
    text memo
    bigint created_by FK "운영 담당자"
    timestamptz created_at
  }
  agent_commission {
    bigint commission_id PK
    bigint agent_id FK
    text game_category "LIVE|RNG|...|INTEGRATION"
    text kind "BETWIN|ROLLING"
    bool integration_on
    numeric api_rate
    timestamptz effective_from
  }
  agent_commission_tier {
    bigint tier_id PK
    bigint commission_id FK
    numeric min_amount
    numeric max_amount "NULL=상한 없음"
    numeric rate
  }
  settlement_statement {
    bigint statement_id PK
    bigint agent_id FK
    text currency
    timestamptz period_start_utc "UK(agent,currency,start)"
    timestamptz period_end_utc
    text timezone_applied "확정 시점 타임존 D18"
    text status "DRAFT|CONFIRMED|PAID"
    numeric total_bet
    numeric total_win
    numeric total_paid
    numeric total_excess
    numeric ggr "asset_log 합산"
    numeric commission_amount
    numeric net_amount
    jsonb snapshot "확정 시점 내역 · 불변"
    bigint confirmed_by FK
    timestamptz confirmed_at
    timestamptz paid_at
  }
```

### 상태 전이

```
충전 실행   REQUESTED ──(운영자 실행 · operator_memo)──▶ CHARGED     charged_at · asset_log CHARGE +point_amount
                      ├──(요청자 취소)───────────────▶ CANCELLED   cancelled_by = 에이전트 관리자
                      └──(운영자 반려 · reject_reason)─▶ REJECTED    rejected_by = 운영 담당자
            CHARGED   ──(운영자 회수 · charge_recall)──▶ CHARGED (부분) / RECALLED (전액)
                        회수마다 charge_recall 한 줄 + asset_log CHARGE_RECALL −amount

결제 확인   PENDING   ──(운영자 확인 · payment_memo)──▶ PAID        paid_confirmed_at

두 축은 독립이다.   CHARGED + PENDING = 미수금   Σ(payment_amount × (1 − recalled_amount/point_amount))
                    REQUESTED + PAID  = 입금은 됐는데 아직 충전 안 함 → 실행만 하면 된다
                    CANCELLED·REJECTED 는 결제 축이 의미 없음 (PAID였다면 환불은 시스템 밖)
```

### 제약

- `payment_amount = point_amount × charge_rate_snapshot`를 요청 시점에 계산해 저장한다. 그룹이 교체돼도 이 요청의 요율은 바뀌지 않는다.
- 충전 실행은 **한 번만** — REQUESTED에서만 CHARGED로. 취소·반려도 REQUESTED에서만. CHARGED 이후에는 **회수만** 가능하다.
- **회수**: `Σ amount ≤ point_amount`. 선불 마스터는 월렛 통화 잔액을 초과해 회수할 수 없다(음수 금지). 후불은 제한 없음. `reason` 필수, 감사 로그.
- **미수금 임계**(설정, 기본 무제한): CHARGED·PENDING인 순 입금액 합이 임계를 넘으면 새 충전 실행을 막는다. 결제를 다루는 게 아니라 *실행*을 다루는 정책이다.
  - **2026-12-12 확정(계획서 0007 결정 10 · V0018).** 임계는 **에이전트별**(`agent.receivable_limit`)이고 **기준통화**(시스템에 하나 · `currency.is_base` · 지금은 USD)로 적는다. 여러 통화의 미수금은 운영자가 넣은 환율(`exchange_rate` — append-only · 가장 나중 줄이 지금 환율)로 환산해 더한다. **환율이 없는 통화는 빼고 판정한다**(실행을 막지 않는다). 판정은 실행하는 순간의 환율로 하고 과거를 다시 보지 않는다. 입금이 이미 확인된 충전의 실행은 미수금을 늘리지 않으므로 판정하지 않는다. 거절은 `422` + `CHARGE_RECEIVABLE_LIMIT`.
  - 함께 확정한 것(2026-12-12): 이번 충전의 입금액을 더한 총액이 임계를 **넘을 때만** 막는다(같으면 실행된다) · 하부 에이전트의 미수금은 더하지 않는다 · 임계 저장은 `CREDIT_WRITE`, 환율 입력은 `CONFIG_WRITE`(`SUPER`만).
- **여신 정책이 없는 통화는 선불이다(2026-12-12 확정 · 계획서 0007 결정 11).** 선불이 기본이고 후불은 따로 설정했을 때만이다 — 회수가 잔액을 음수로 만들면 `402` + `10014`.
- **멱등의 최종 판정은 DB다.** 요청은 `charge_request.idempotency_key` UNIQUE, 회수는 `charge_recall.idempotency_key` UNIQUE(V0017), 실행 · 취소 · 반려 · 입금 확인은 행 잠금 + 상태 검사. Redis의 응답 재생이 비어도 두 번 실행되지 않는다(G5 통합 검증 2026-12-12).
- **그룹 교체 선결 조건**: 해당 그룹에 `charge_status = 'REQUESTED'`인 요청이 없어야 한다. 결제 대기(PENDING)는 막지 않는다. 판정의 쿼리는 부분 인덱스 `charge_request_group_requested_ix (wallet_group_id) WHERE charge_status = 'REQUESTED'`(V0019)를 쓴다.
  - **2026-12-13 구현(계획서 0008).** 충전 요청은 그룹 행을 공유 잠금으로 읽고 교체는 쓰기 잠금으로 잡는다 — 교체가 판정한 뒤에 그 그룹으로 새 요청이 들어오지 못한다.
  - **교체된 그룹에서 실행한 충전의 회수는 승계 그룹의 잔액에서 뺀다(2026-12-13 확정).** 충전은 그대로 옛 그룹을 가리키고(요율 스냅샷 · 표시), 회수의 원장 줄만 `replaced_by_group_id`를 끝까지 따라간 살아 있는 그룹의 통화 잔액에 적힌다.
- `settlement_statement`가 CONFIRMED이면 `snapshot`·금액 컬럼은 갱신 금지. PAID로 갈 때 `asset_log`에 SETTLEMENT_PAYOUT 한 줄.

## 08 집계 · 대사 · 배치

> **2026-12-13 — 대사는 둘이다.** 이 절의 `reconciliation_run` · `reconciliation_diff`는 **게임사와의 대조**(게임사 기준 일자 · 두 축 · G6 — 아직 없다)다. **원장 자체의 점검**(§05의 불변식 · UTC 하루 · G2)은 `ledger_check_run` · `ledger_check_issue`(V0020 · 계획서 0009)에 따로 남는다 — 아래 그림에는 없고 테이블 목록에 있다.

집계는 **UTC 15분 버킷**이다. 축은 **전체 · 에이전트 · 회원 · 게임사 · 게임 · 게임 타입** 여섯이고, 버킷 테이블은 둘 — `agg_bucket`(에이전트 × 게임사 × 게임)과 `agg_member_bucket`(거기에 회원). 전체는 에이전트 합, 게임 타입·카테고리는 게임 행에서 오는 속성이라 별도 테이블이 없다. 일·주·월은 조회 시 에이전트 타임존으로 경계를 계산해 버킷을 합산한 것이고, 별도 일별·월별 테이블은 없다(D17). 버킷은 `game_transaction`에서 채우고, 금액 기준 GGR은 `asset_log` 합산이 진실이다 — 둘이 어긋나면 버킷을 다시 만든다. 자주 보는 구간만 `agg_day_cache`에 두되 타임존이 바뀌면 그 에이전트 것을 버린다. 대사는 게임사 기준 일자로 하고 에이전트 타임존과 섞지 않는다.

```mermaid
erDiagram
  agent ||--o{ agg_bucket : "UTC 15min · 에이전트×게임사×게임"
  member ||--o{ agg_member_bucket : "UTC 15min · +회원"
  game ||--o{ agg_bucket : "game_id"
  agent ||--o{ agg_day_cache : "per timezone"
  wallet_master ||--o{ exposure_snapshot : "daily"
  provider ||--o{ provider_history_job : "fetch"
  provider ||--o{ reconciliation_run : "per biz date"
  reconciliation_run ||--o{ reconciliation_diff : "ref"
  reconciliation_diff }o--o| game_round : "ref"
  reconciliation_diff }o--o| game_transaction : "ref"
  retention_policy ||--o{ game_transaction : "drop schedule"

  retention_policy {
    text table_name PK "game_transaction 등 파티션 테이블"
    int retain_days "기본 60 · raw 30~90 · dedup 7 · asset_log 400"
    int min_days "하한 · 대사 창 + 집계 지연"
    text archive "NONE|S3_PARQUET"
    text reason "변경 사유 필수"
    bigint updated_by FK
    timestamptz updated_at
  }
  agg_bucket {
    timestamptz bucket_start PK "UTC · 15분 정렬 · 파티션 키(월)"
    bigint agent_id PK, FK
    text currency PK
    text provider_code PK, FK
    text game_id PK, FK
    text game_category "game에서 복사 · 카테고리 축"
    text game_type "game에서 복사 · 게임 타입 축"
    int round_count
    int bet_count
    numeric bet_amount "유효 스테이크 · 스포츠는 valid_stake"
    numeric win_amount
    numeric paid_amount
    numeric excess_amount
    numeric cancel_amount
    numeric bonus_amount
    numeric resettle_refund_amount "정정 +"
    numeric resettle_recovery_amount "정정 −"
    int member_count "버킷 안 활동 회원 수 · 합산 불가 지표"
    timestamptz updated_at
  }
  agg_member_bucket {
    timestamptz bucket_start PK "UTC · 15분 · 파티션 키(월)"
    bigint agent_id PK, FK
    bigint member_id PK, FK
    text currency PK
    text provider_code PK, FK
    text game_id PK, FK
    text game_category
    text game_type
    int round_count
    int bet_count
    numeric bet_amount
    numeric win_amount
    numeric paid_amount
    numeric excess_amount
    numeric cancel_amount
    numeric bonus_amount
    numeric resettle_refund_amount
    numeric resettle_recovery_amount
    timestamptz updated_at
  }
  agg_day_cache {
    bigint agent_id PK, FK
    text timezone PK "계산에 쓴 타임존"
    date local_date PK
    text currency PK
    numeric bet_amount
    numeric win_amount
    numeric paid_amount
    numeric excess_amount
    timestamptz computed_at "타임존 변경 시 무효화"
  }
  exposure_snapshot {
    bigint master_id PK, FK "wallet_master"
    text currency PK
    timestamptz snapshot_at PK "UTC 일 1회 · 그 날의 00:00"
    numeric exposure "Σ|음수 월렛 통화 잔액| · 마스터 단위"
    numeric credit_limit "당시 임계"
  }
  provider_history_job {
    bigint job_id PK
    text provider_code FK
    timestamptz window_start "≤ 1시간"
    timestamptz window_end
    text status "PENDING|RUNNING|DONE|FAILED"
    int fetched_count
    text error
    timestamptz started_at
    timestamptz finished_at
  }
  reconciliation_run {
    bigint run_id PK
    text provider_code FK
    date provider_biz_date "게임사 기준 일자"
    text status "RUNNING|CLEAN|DIFF|FAILED"
    int diff_count
    timestamptz started_at
    timestamptz finished_at
  }
  reconciliation_diff {
    bigint diff_id PK
    bigint run_id FK
    bigint round_id FK
    bigint txn_id FK
    text axis "WIN_AMOUNT|PAID_AMOUNT|COUNT|MISSING"
    numeric our_value
    numeric provider_value
    text resolution
    timestamptz resolved_at
  }
```

### 여섯 축 — 두 버킷에서 전부 나온다

```
축          원천              방법
전체         agg_bucket         WHERE 없이 SUM (또는 최상위 에이전트 서브트리 전부)
에이전트별   agg_bucket         GROUP BY agent_id · 상위는 서브트리 IN 롤업
게임사별     agg_bucket         GROUP BY provider_code
게임별       agg_bucket         GROUP BY game_id (표시명은 game.name/name_i18n 조인)
게임 타입별  agg_bucket         GROUP BY game_type (또는 game_category) — 버킷 행에 복사된 속성
회원별       agg_member_bucket  GROUP BY member_id · 회원 × 게임 · 게임사까지 내려간다
              어느 축이든 시간 경계는 요청자(에이전트) 타임존으로 bucket_start 범위를 만든다 (D17)

합산 규칙   금액·건수는 축을 바꿔도 합이 같다(같은 버킷의 다른 GROUP BY). member_count만 예외 — 겹치므로 합산하지 않고 agg_member_bucket에서 COUNT DISTINCT
속성 복사   game_category·game_type은 버킷을 만들 때 game에서 복사한다 — 게임의 타입이 바뀌면 그 뒤 버킷부터 새 값(과거는 당시 기준). 소급이 필요하면 보존 창 안에서 재생성
용량       agg_bucket: 96 × 활동 (에이전트 × 게임사 × 게임) ≈ 수십만 행/일 · 삭제 없음
              agg_member_bucket: 96 × 활동 (회원 × 게임) ≈ 하루 수백만 행(동시 5만 명 기준 ≈ 1.5GB/일) · 월 파티션 · retention_policy 기본 13개월
              회원별 조회는 60일 안이면 game_transaction으로도 가능하지만, 창 밖의 회원별 통계는 이 테이블만이 답한다
GGR        bet_amount − paid_amount + resettle_recovery − resettle_refund − bonus … 화면 정의는 하나로 고정하고, 금액 기준 진실은 asset_log(§05)
```

### 조회 규칙

```
요청: agent A, 날짜 2026-09-14, A.timezone = Asia/Kolkata (+5:30)
  s = 2026-09-14 00:00 Asia/Kolkata → 2026-09-13 18:30 UTC
  e = 2026-09-15 00:00 Asia/Kolkata → 2026-09-14 18:30 UTC
  SELECT SUM(bet_amount), ... FROM agg_bucket
   WHERE agent_id = A AND bucket_start >= s AND bucket_start < e
  → 버킷 96개 (서머타임 전환일이면 92 또는 100개)

상위 롤업: 상위 에이전트 P가 자기 타임존으로 서브트리를 보면
  WHERE agent_id IN (P의 서브트리) AND bucket_start >= s_P AND bucket_start < e_P
  하위마다 타임존이 달라도 버킷은 UTC라 그대로 합산된다
```

### 제약

- `agg_bucket`·`agg_member_bucket`의 `bucket_start`: `CHECK (EXTRACT(MINUTE FROM bucket_start)::int % 15 = 0 AND EXTRACT(SECOND FROM bucket_start) = 0)`. 두 테이블은 같은 워커가 같은 구간에서 한 트랜잭션으로 만든다 — `SUM(agg_member_bucket) = agg_bucket`이 같은 키에서 항상 성립(대사 항목).
- 버킷은 **비동기 워커**가 원시 트랜잭션에서 채운다(콜백 경로에 없음). 재생성은 멱등 — 구간을 지정하면 그 구간을 지우고 다시 쌓는다. **재생성은 거래 보존 창(기본 60일) 안에서만** 가능하다 — 창 밖의 버킷은 그 자체가 기록이므로 삭제·재생성을 거부한다.
- `retention_policy`: 파티션 drop 배치가 매 실행마다 읽는다. `retain_days >= min_days` CHECK. 변경은 감사 로그(사유 필수). 행이 없는 파티션 테이블은 drop하지 않는다(설정 누락을 삭제로 해석하지 않는다).
- `agg_day_cache`는 없어도 결과가 같아야 한다. 캐시 미스 = 버킷 합산.

## 09 관리자 · 권한 · 감사

권한의 원천은 API다(D10) — 권한 코드가 엔드포인트에 붙고 화면은 그것을 읽어 숨길 뿐이다. 우리 쪽 운영자(`admin_user`)와 에이전트 쪽 관리자(`agent_admin_user`)는 다른 테이블이지만 같은 역할·권한 체계를 쓴다. 감사 로그는 **관리자에서 실행되는 모든 CRUD 액션**을 남긴다 — 생성·수정·삭제는 변경 전후와 함께, 조회는 요청 조건과 함께. 핸들러가 골라서 남기는 것이 아니라 **관리자 API 계층의 인터셉터가 엔드포인트마다 자동으로** 기록하므로 누락되는 액션이 없고, 권한 거부된 시도도 남는다. 비활성화(D16)·타임존 변경(D17)·정산 확정(D18)은 여기에 사유가 더해진 경우다.

```mermaid
erDiagram
  admin_user ||--o{ admin_user_role : "ref"
  admin_role ||--o{ admin_user_role : "ref"
  admin_role ||--o{ admin_role_permission : "ref"
  admin_permission ||--o{ admin_role_permission : "ref"
  agent ||--o{ agent_admin_user : "agent staff"
  admin_role ||--o{ agent_admin_user : "scope=AGENT"
  admin_user ||--o{ admin_ip_allowlist : "NULL=global"
  admin_user ||--o{ audit_log : "actor"
  agent_admin_user ||--o{ audit_log : "actor"
  admin_user ||--o{ login_history : "ref"
  agent_admin_user ||--o{ login_history : "ref"

  admin_user {
    bigint admin_id PK
    text login_id UK
    text password_hash
    text totp_secret "처음부터 TOTP"
    text status "ACTIVE|LOCKED|DISABLED"
    text display_timezone "IANA"
    timestamptz last_login_at
    timestamptz created_at
  }
  agent_admin_user {
    bigint agent_admin_id PK
    bigint agent_id FK
    text login_id "UK(agent_id, login_id)"
    text password_hash
    text totp_secret
    text role_code FK
    text status "비활성 에이전트면 로그인 불가 D16"
    timestamptz last_login_at
  }
  admin_role {
    text role_code PK
    text scope "NOT NULL · PLATFORM|AGENT (V0014) · 운영자 로그인은 PLATFORM만 읽는다"
    text name
  }
  admin_permission {
    text permission_code PK "엔드포인트에 붙는 코드"
    text description
  }
  admin_role_permission {
    text role_code PK, FK
    text permission_code PK, FK
  }
  admin_user_role {
    bigint admin_id PK, FK
    text role_code PK, FK
  }
  admin_ip_allowlist {
    bigint allow_id PK
    bigint admin_id FK "NULL=전역 대역"
    text cidr
    text note
  }
  audit_log {
    bigint audit_id PK
    timestamptz created_at PK "파티션 키 · 월"
    text actor_type "ADMIN|AGENT_ADMIN|SYSTEM"
    bigint actor_id
    text crud "CREATE|READ|UPDATE|DELETE · 인터셉터가 HTTP 메서드에서"
    text action "AGENT_SUSPEND|TZ_CHANGE|WALLET_MASTER_CREATE|WALLET_MEMBER_SET|GROUP_REPLACE|CHARGE_EXECUTE|… · 엔드포인트의 액션 코드 · 쓰지 않는다(NULL) — endpoint로 구분"
    text endpoint "METHOD /path · 권한 코드와 같은 식별자"
    text target_type
    bigint target_id "목록 조회는 NULL"
    jsonb request "경로·쿼리·본문(마스킹) · READ는 조회 조건"
    jsonb before "UPDATE·DELETE"
    jsonb after "CREATE·UPDATE"
    text outcome "SUCCESS|DENIED|FAILED · 401·403은 DENIED · 그 밖의 4xx·5xx는 FAILED"
    text reason "비활성화·해제·타임존·정산 확정 · 월렛의 소속 해제·게임사 할당 해제·여신 유형 변경은 필수"
    text ip
    text correlation_id
    int duration_ms
  }
  login_history {
    bigint login_id PK
    text actor_type
    bigint actor_id
    text ip
    text user_agent
    text result "SUCCESS|FAIL_PW|FAIL_TOTP|FAIL_IP|SUSPENDED"
    timestamptz logged_at "파티션 키 · 월"
  }
```

### 제약

- 세션은 DB가 아니라 **Redis**(HttpOnly·Secure·SameSite=Lax 쿠키의 서버 측 상태). 로컬 캐시 금지 원칙과 프로세스 2개 구조 때문.
- `audit_log`는 **append-only** — UPDATE·DELETE 권한을 앱 계정에서 뺀다(트리거가 아니라 GRANT로).
- **모든 관리자 CRUD를 기록한다.** 기록 주체는 관리자 API의 인터셉터 하나 — 쓰기(C·U·D)는 핸들러가 돌려주는 before/after를 같은 DB 트랜잭션에 넣고(기록 실패 = 요청 실패), 읽기(R)는 응답 뒤 비동기로 조회 조건만 남긴다(응답 본문은 저장하지 않는다). 대상 식별자가 없는 목록 조회는 `target_id NULL`. 권한 거부(`DENIED`)와 실패(`FAILED`)도 행이 된다. 기록 대상에서 빼는 엔드포인트는 없다 — 헬스체크·정적 자원은 관리자 API 밖이다. 비밀번호·토큰·API 키는 `request`에 넣기 전 마스킹(CI 검사).
  - **결정(2026-12-11 · 계획서 0006): 돈이 움직이지 않는 쓰기(월렛 설정)는 인터셉터가 응답 뒤에 따로 기록한다** — 같은 트랜잭션이 아니어서 쓰기는 성공하고 감사 로그만 실패할 수 있다(오류 로그로 드러난다). 위 원칙(같은 트랜잭션 · 기록 실패 = 요청 실패)을 돈이 움직이는 쓰기에 적용할지는 충전(계획서 0002)에서 정한다.
  - `outcome`은 응답 상태로 정한다 — 401·403 = `DENIED`, 그 밖의 4xx·5xx = `FAILED`, 나머지 = `SUCCESS`. 멱등 키로 **재생된 요청은 행을 남기지 않는다**(실행되지 않았으므로).
  - **결정(2026-12-11 · 계획서 0006): `action`은 쓰지 않는다(NULL).** 무엇을 했는지는 `endpoint`(메서드 + 경로 패턴)와 `crud`로 구분한다. 열은 그대로 둔다 — 필요해지면 그때 채운다.
- 용량: 관리자 트래픽은 콜백과 자릿수가 다르다(하루 수만 행). 월 파티션, 삭제 없음(§00 보존). 조회 인덱스는 `(actor_id, created_at)`·`(target_type, target_id, created_at)`.
- 비활성화·해제·타임존 변경·정산 확정은 `reason NOT NULL`을 API가 강제한다. 월렛에서는 **소속 해제 · 게임사 할당 해제 · 여신 유형 변경(선불 ↔ 후불)**이 필수이고, 생성류(마스터 · 그룹 · 소속 추가 · 게임사 할당 · 여신 최초 등록)는 선택이다(계획서 0006 결정 5).

## 10 캠페인

캠페인은 **에이전트가 우리 API로 운영**하는 프리스핀·프리칩 보상이다(매뉴얼 증보 2026-09: `/api/v1/campaign` 10개 엔드포인트). 우리는 캠페인을 게임사 프리스핀 API에 등록하고, 게임사 콜백으로 잔여 라운드와 당첨금을 갱신한다. **같은 회원을 한 캠페인에 여러 번 등록할 수 있고 등록 건마다 별도 보상 대상**이므로, 회원-캠페인 관계는 복합 PK가 아니라 `campaign_registration`의 독립 행이다. 라이브 테이블은 `game`으로(§04), 스포츠는 거래의 부가 정보로 §06에 있다 — 이 도메인에는 캠페인만 남는다.

```mermaid
erDiagram
  agent ||--o{ campaign : "creates via API"
  campaign ||--o{ campaign_game : "ref"
  game ||--o{ campaign_game : "ref"
  campaign ||--o{ campaign_registration : "same member N times"
  member ||--o{ campaign_registration : "ref"
  campaign_registration ||--o{ game_transaction : "campaign rounds"

  campaign {
    bigint campaign_id PK
    text campaign_code UK "CFS12345678 · CFS=스핀 CFC=칩"
    bigint agent_id FK "생성한 에이전트"
    text name "≤ 100자"
    text type "FREE_SPIN|FREE_CHIP"
    text pay_method "BATCH|SEQUENTIAL"
    int num_of_rounds "등록당 지급 라운드"
    numeric bet_amount_per_round
    text currency
    text game_category "등록 게임에서 유도"
    text status "PENDING|ACTIVE|INACTIVE · 생성 시 PENDING"
    timestamptz start_at "에이전트 타임존으로 해석해 UTC 저장 D17"
    timestamptz end_at
    text provider_campaign_ref "게임사 측 캠페인 ID"
    timestamptz created_at
    timestamptz deleted_at "soft delete · API DELETE"
  }
  campaign_game {
    bigint campaign_id PK, FK
    text game_id PK, FK
    timestamptz created_at
  }
  campaign_registration {
    bigint registration_id PK
    bigint campaign_id FK
    bigint member_id FK
    int campaign_rounds "등록 시점 num_of_rounds 스냅샷"
    int remaining_rounds
    text status "REGISTERED|AWARDED|IN_PROGRESS|COMPLETED|EXPIRED"
    numeric win_amount "누적 당첨 · 콜백으로 갱신"
    text provider_registration_ref
    timestamptz awarded_at "게임사 등록 전달 시각"
    timestamptz created_at
    timestamptz updated_at
  }
```

### 에이전트 API ↔ 테이블

| 엔드포인트 (매뉴얼) | 동작 |
|---|---|
| POST /campaign | `campaign` 생성, status PENDING, `campaign_code` 발급(CFS/CFC + 8자리) |
| PATCH /campaign/:id | name·type·numOfRounds·betAmountPerRounds·기간·currency 수정. ACTIVE 이후 rounds·bet 변경은 **기존 등록에 소급하지 않는다**(등록 행에 스냅샷) |
| GET /campaign · /campaign/:id | 목록(pageStart·pageSize·order) · 단건 |
| DELETE /campaign/:id | soft delete. 진행 중(IN_PROGRESS) 등록이 있으면 거부 |
| POST /campaign/:id/user | `campaign_registration` 행 추가 — **같은 회원 중복 허용**. userId는 에이전트 측 ID → `member.external_user_id` |
| POST /campaign/:id/game | `campaign_game` 추가. 게임은 `supports_campaign`이어야 하고 **한 캠페인의 게임은 같은 게임사**(앱 규칙) |
| PATCH /campaign/:id/status | PENDING → ACTIVE\|INACTIVE. ACTIVE가 되면 등록 건을 게임사에 전달하기 시작 |
| GET /campaign/:id/user · /game | 등록 회원(campaignRounds·remainingRounds·status·campaignWinAmount) · 등록 게임 |

### 지급 방식

```
BATCH       보상 조건이 충족되면 그 회원의 모든 등록 건을 한 번에 게임사에 전달   예) 2건 등록 → 20 × 2 = 40 스핀 일괄
SEQUENTIAL  등록 건을 하나씩 전달 — 하나가 소진(COMPLETED)되면 다음 건을 전달        예) 20 스핀 → 소진 → 다음 20 스핀

당첨금  게임사 콜백(BONUS 또는 캠페인 표식이 있는 WIN)으로 들어온다 → game_transaction.campaign_registration_id 로 연결
        트랜스퍼: WALLET → GAME_WALLET (BONUS)   심리스: WALLET −, 에이전트 bonus 콜백
        remaining_rounds 는 캠페인 라운드 콜백마다 −1, 0이면 COMPLETED
```

### 제약

- `campaign.start_at / end_at`: API는 `2026-01-01 00:00:00` 같은 로컬 문자열을 받는다 — **그 에이전트의 타임존으로 해석해 UTC로 저장**(D17). 응답은 다시 에이전트 타임존으로.
- `campaign_registration`: `(campaign_id, member_id)`에 unique **없음** — 의도된 중복. 대신 `UNIQUE (campaign_id, member_id, created_at)`로 같은 요청의 재전송만 막는다.
- 캠페인 당첨은 당첨 한도(D06)와 **무관**하다 — 프리스핀 당첨금은 게임사가 정한 그대로 지급. `cap_axis`는 NULL.
- PENDING·INACTIVE 캠페인의 등록 건은 게임사에 전달하지 않는다. end_at이 지나면 REGISTERED 등록은 EXPIRED.

## 11 Redis — DB에 없는 것

DB는 기록하고, Redis는 판정한다. 아래 여덟 패턴이 전부이고 전부 **DB에서 재구성 가능**해야 한다 — Redis가 비어도 잔액 테이블과 자산 로그에서 다시 채운다.

| 키 | 값 | 용도 | 원천 |
|---|---|---|---|
| agent:{id}:status | ACTIVE / SUSPENDED | D16 활성 플래그. 모든 콜백이 먼저 본다(불린 조회 1회) | agent.status |
| wal:{walletCurrencyId} | numeric | 월렛 통화 잔액 원자 갱신. **선불만** 음수 판정(Lua). 후불은 갱신만. 같은 마스터의 에이전트들이 같은 키를 친다 | wallet_currency |
| wres:{agent}:{provider}:{cur} | wallet_currency_id · TTL 10m | 라우팅 캐시 — 실행 시 에이전트 → 마스터 → 그룹 → 통화를 한 번 풀어 둔다. 그룹 교체·소속 변경 시 해당 에이전트 키 삭제 | agent.wallet_master_id · wallet_group_provider · wallet_currency |
| mem:{member}:{cur} mw:{member}:{provider}:{cur} | numeric | 회원 잔액 판정 — **항상** ≥ 0 (D15). 판정 불가 시 거부 | member_holding · member_game_wallet |
| aseq:{자산키} | bigint | 자산별 `asset_seq` 발급. 잔액 갱신 Lua 안에서 INCR — 전·후 잔액과 순번을 한 번에 돌려준다 | asset_log.asset_seq 최대값 |
| goff:{agent} | SET of game_id | 에이전트별 OFF 게임. DEBIT·실행 게이트가 `SISMEMBER` 1회. 전역 OFF(`game.enabled=false`·`launchable=false`)는 `game:off` 집합 | agent_game_disabled · game |
| sess:{token} | 세션 상태 · terminated 표식 | 관리자 세션과 게임 세션. 프로세스 2개가 공유. 종료된 게임 세션의 DEBIT는 여기서 먼저 걸린다 | game_session.terminated_at |
| idem:{scope} | 응답 스냅샷 · 성공(2xx)만 · TTL 24h (처리 중 표시는 5분) | 멱등 키 단기 캐시. 관리자 쓰기의 `scope`는 관리자 + 메서드 + 경로 + 키다. 콜백의 최종 판정은 `game_txn_dedup` PK, 관리자 쓰기는 요청 테이블 unique. **결정(2026-12-11 · 계획서 0006): 요청 테이블이 없는 쓰기(월렛 설정)는 Redis가 유일한 판정이다** — Redis가 비면 24시간 안의 재시도가 다시 실행될 수 있고(그룹 만들기는 중복 그룹), 운영자 화면의 설정 쓰기라 받아들인다. 돈이 움직이는 쓰기는 요청 테이블 unique를 둔다 | game_txn_dedup · charge_request 등 (월렛 쓰기는 없음) |

> **여신 노출 카운터는 없다.** 후불은 판정을 하지 않으므로(D05) 실시간 카운터를 유지할 이유가 없다. 노출액은 `wallet_currency`에서 **마스터 단위**로 집계하고 `exposure_snapshot`에 일 1회 남긴다.
>
> **구현(2026-12-13 · 계획서 0010).** 노출액 = 그 마스터의 통화 잔액 행 가운데 음수인 것의 절댓값 합(통화별 · 그룹끼리 상계하지 않는다 · 교체되어 없어진 그룹의 행도 센다). 조회는 `GET /admin/exposures`(한도 대비 비율은 서버가 계산 — 노출액 ÷ 한도 · 소수 4자리) · `GET /admin/exposures/{masterId}/snapshots`. 워커가 매일 00:10 UTC에 통화 잔액 행이 있는 마스터 · 통화마다 한 줄을 적는다 — `snapshot_at`은 그 UTC 날의 00:00이고 값은 잡이 돈 순간의 것이다. 0인 줄도 적는다(줄이 없는 날은 잡이 돌지 않은 날). 그 날 줄이 있으면 건드리지 않는다. 값은 DB 기준이다 — Redis `wal:`이 생기면(R5) 순간적으로 다를 수 있다.

## 12 테이블 카탈로그

| 도메인 | 테이블 | 키 · 제약 | 구현하는 결정 |
|---|---|---|---|
| 에이전트 | agent | PK agent_id · self-FK parent (트리) | D01 D16 D17 D19 |
|  | agent_api_credential | PK=FK agent_id · UK api_key | 개선 2 |
|  | wallet_master | PK master_id · **UK owner_agent_id** · agent.wallet_master_id가 소속(에이전트당 하나) | D22 |
|  | wallet_group | PK group_id · FK master · 부분 UK (master_id) WHERE 활성 AND is_default · charge_rate 불변 | D02 D03 D22 |
|  | wallet_group_provider | PK (group_id, provider_code) · **UK (master_id, provider_code)** — 게임사는 마스터 안에서 한 그룹 | D22 |
|  | wallet_currency | PK wallet_currency_id · UK (group_id, currency) · **CHECK 없음** · last_log_id · 필요 시 생성 | D05 D20 D22 |
|  | wallet_credit | PK (master_id, currency) · 선불/후불은 마스터 단위 | D04 D05 D22 |
|  | agent_provider_variant | PK (agent_id, provider_code, variant_type) · FK provider_variant · 게임사마다 RTP 하나·SKIN 하나 | 변형 통합 |
|  | agent_game_disabled | PK (agent_id, game_id) · **모든 게임** · 행 존재 = OFF → DEBIT·실행 거부 10008 | 게임 on/off |
| 회원 | member | PK member_id · UK (agent_id, external_user_id) · UK wallet_id · **모드 무관** | D19 |
|  | member_holding | PK (member_id, currency) · **CHECK ≥ 0** · last_log_id · 트랜스퍼만 행 존재 | D15 D20 |
|  | member_game_wallet | PK (member_id, provider_code, currency) · **CHECK ≥ 0** · last_log_id · 트랜스퍼만 | D15 D20 |
|  | game_session | PK session_id · member_id NOT NULL · variant_type/code·launch_id 고정 · terminated_at (game/quit · 두 모드 동일) | 변형 고정 |
| 게임사 | currency | PK currency · agent_wire_scale (우리↔에이전트) | 안티 10 |
|  | provider | PK provider_code · 능력 플래그 10 · resend_policy · name(en) + name_i18n(ko·zh·ja) | 안티 1 |
|  | provider_currency | PK (provider_code, currency) · provider_wire_scale (게임사↔우리) | wire scale |
|  | provider_variant | PK (provider_code, variant_type, variant_code) · 부분 UK 기본값 · RTP·SKIN 통합 | 변형 통합 |
|  | game | PK game_id · UK (provider_code, provider_game_id) · **라이브 테이블 포함**(category LIVE, provider_game_id = table id) · launchable(게임사) · enabled(우리) · variant_type · name(en) + name_i18n | 안티 1·6 |
|  | game_variant | PK (game_id, variant_type, variant_code) → launch_id · FK provider_variant | 변형 통합 |
|  | provider_account | PK account_id | 연동 6축 |
|  | provider_integration | PK integration_id · UK 6축(변형 = type+code) NULLS NOT DISTINCT | 연동 6축 |
|  | bet_limit | PK limit_id · source PLATFORM/PROVIDER_CODE · 부분 UK 둘 · min/max/max_win 한 행 | 안티 3 · C4 |
| 자산 로그 | asset_log | PK (log_id, created_at) · UK (자산키, asset_seq, created_at) · before/after · transfer_id · **일 파티션** | D20 D06 D07 |
| 게임 | game_txn_dedup | PK 멱등 6키(라운드 ID + 매핑 ID — V0079) → (txn_id, settled_at) · **파티션 없음** · 7일 보존 | §06 파티션 제약 |
|  | game_round_open | PK round_id · UK (agent_id, provider_code, provider_round_id) · **파티션 없음** · 진행 중만 | §06 |
|  | game_round | PK (round_id, finished_at) · 일 파티션 · FINISHED 이후만 | Σexcess |
|  | game_transaction | PK (txn_id, settled_at) · UK (seq, settled_at) · before/after · **append-only**(CANCEL·RESETTLE는 새 행) · CHECK →original · **일 파티션**(settled_at) · **기본 60일** · 하드 FK 없음 | D06 D17 D19 개선 4 |
|  | game_transaction_raw | PK (txn_id, settled_at) · 마스킹 · 일 파티션 · **30~90일 보존** | CLOB 분리 · C8 |
|  | agent_callback | PK (callback_id, created_at) · 일 파티션 · 목록 인덱스 `(created_at, callback_id)` + 같은 열의 부분 인덱스(`status IN (FAILED, RETRYING)`) — V0026 | 콜백 로그 |
|  | agent_callback_attempt | PK attempt_id · FK callback_id | 재시도 이력 |
|  | sports_reservation | PK reservation_id · UK (provider_code, provider_reserve_id) · status OPEN→DEBITED→COMMITTED\|CANCELLED · **파티션 없음** · Reserve/Cancel/Commit 멱등 + 시간 없는 조회 | BTi 4.1~4.4 |
|  | sports_purchase | PK purchase_pk · UK (provider_code, provider_purchase_id) · 열린 상태 허브 = round · 라인 카운터 · (last_seq_num, last_change_created_at) 최신 판정 · parent(부분 캐시아웃) | BTi 5 · 6.4 |
|  | sports_bet | PK bet_pk · UK (provider_code, provider_bet_id) · UK (provider_code, provider_req_id) · stake/org_stake/valid_stake · status_code | BTi 4.2 · 6.3 |
|  | sports_bet_selection | PK selection_pk · UK (bet_pk, selection_no) · branch → game(SPORTS) · 경기·리그·라인·배당·스코어·번역명 | BTi 6.3 |
|  | sports_settlement_change | PK change_pk · UK (provider_code, provider_change_id) · **append-only** · seq_num · old/new status · amount · prev/new balance · is_resettlement(우리 판정) | BTi 5.1~5.4 · 6.4 |
|  | provider_callback_log | PK (log_id, received_at) · 마스킹 · 일 파티션 · 30~90일 · `agent_id` NULL 허용(V0027 — 세션을 찾지 못한 호출) | 원문 저장 |
| 충전·정산 | charge_request | PK charge_id · UK idempotency_key · **상태 축 둘**(REQUESTED→CHARGED\|CANCELLED\|REJECTED\|RECALLED · PENDING→PAID) · 운영자 메모 | D21 G5 |
|  | charge_recall | PK recall_id · FK charge_id · reason 필수 · asset_log CHARGE_RECALL · UK idempotency_key | D21 |
|  | exchange_rate | PK exchange_rate_id · FK currency · FK base_currency · rate > 0 · **append-only** · 미수금 임계의 환산에만 쓴다 | G5 · 0007 결정 10 |
|  | agent_commission | PK commission_id · UK (agent_id, game_category, kind, effective_from) | 구간 요율 |
|  | agent_commission_tier | PK tier_id | RATE_SECTION → 행 |
|  | settlement_statement | PK statement_id · UK (agent_id, currency, period_start_utc) · ggr = asset_log 합산 · CONFIRMED 불변 | D18 |
| 집계 | agg_bucket | PK (bucket_start, agent_id, currency, provider_code, game_id) · game_category/game_type 복사 · CHECK 15분 정렬 · 월 파티션 · 삭제 없음 | D17 · 6축 |
|  | agg_member_bucket | PK (bucket_start, agent_id, member_id, currency, provider_code, game_id) · 회원 축 · 월 파티션 · 13개월 | D17 · 6축 |
|  | agg_day_cache | PK (agent_id, timezone, local_date, currency) | D17 캐시 |
|  | exposure_snapshot | PK (master_id, currency, snapshot_at) | D05 지표 |
|  | provider_history_job | PK job_id | 수집 배치 |
|  | reconciliation_run | PK run_id · UK (provider_code, provider_biz_date) | G6 |
|  | reconciliation_diff | PK diff_id | 두 축 분리 대조 |
|  | ledger_check_run | PK run_id · check_date(UTC 하루) · status RUNNING\|CLEAN\|DIFF\|FAILED · 같은 날을 다시 돌리면 행이 더 생긴다 (V0020) | G2 · 계획서 0009 |
|  | ledger_check_issue | PK issue_id · FK run_id · kind CHAIN_GAP\|CHAIN_BREAK\|DUPLICATE_SEQ\|BALANCE_MISMATCH\|TRANSFER_UNBALANCED\|UNCHECKED_ASSET · **append-only** · `asset_log`로의 하드 FK 없음 | G2 · 계획서 0009 |
|  | retention_policy | PK table_name · retain_days ≥ min_days · 사유 필수 · 거래 기본 60일 | 보존 정책 |
| 관리자 | admin_user | PK admin_id · UK login_id | D10 |
|  | agent_admin_user | PK agent_admin_id · UK login_id(전역 — `admin_user`와도 합쳐 하나 · 구현 V0054 · 계획서 0093) · IX (agent_id, agent_admin_id) | D10 D16 |
|  | admin_role | PK role_code | D10 |
|  | admin_permission | PK permission_code | D10 |
|  | admin_role_permission | PK (role_code, permission_code) | D10 |
|  | admin_user_role | PK (admin_id, role_code) | D10 |
|  | admin_ip_allowlist | PK allow_id | IP 대역 |
|  | audit_log | PK (audit_id, created_at) · append-only · 월 파티션 · **모든 관리자 CRUD**(인터셉터 자동) · DENIED 포함 | D10 D16 D18 D21 |
|  | login_history | PK login_id · 월 파티션 | 승계 |
| 캠페인 | campaign · campaign_game · campaign_registration | PK campaign_id · UK campaign_code / 복합 PK / PK registration_id(**회원 중복 등록 허용**) | 매뉴얼 증보 · 캠페인 API 10 |

## 13 레거시 매핑

이행 대상은 마스터·잔액·설정뿐이다(D14). 거래 이력·집계·로그는 옮기지 않고 레거시를 읽기 전용으로 남긴다. 시각은 전부 `Asia/Seoul`로 해석해 UTC로 변환한다(C7).

| 레거시 (Oracle XIMAX2) | 신규 | 비고 |
|---|---|---|
| OPERATOR | agent · wallet_master(에이전트당 하나 · 소유자=자신) · wallet_credit | 이행 시 에이전트마다 마스터 1 + 기본 그룹 1을 만든다(공유는 이행 후 운영이 묶는다). `PREPAID_ON` 0→PREPAID 1→POSTPAID. `PARENT_UID` 트리 유지. timezone = Asia/Seoul |
| OPERATOR_API | agent_api_credential | `USER_PREFIX`는 **버린다** — wallet_id가 전역 시퀀스로 바뀌므로 접두가 필요 없다 |
| OPERATOR_LIVE_SEAMLESS | agent.mode | 혼합 없음(C1) → 에이전트당 하나로 접힘 |
| OPERATOR_XI_POINT | wallet_currency (기본 그룹 · 통화별) + asset_log OPENING | 후불 음수 그대로 이행 · before 0 → after 초기값 |
| MEMBERS · MEMBERS_XI_POINT | member (두 모드) · member_holding (트랜스퍼만) | `WALLET_ID`는 새 규칙으로 **재발급**하고 게임사에 새 ID로 등록. 음수 회원 잔액은 이행 전 해소(D15). 잔액 이행은 OPENING 줄로 |
| MEMBERS_THIRDPARTY_ID | member_game_wallet | `MB_TP_XI_POINT` → balance |
| THIRDPARTY_CODE | provider · provider_currency | `SUPPORT_*` → cap_* · `SUPPORT_CURRENCY_INFO` JSON → provider_wire_scale 행. 에이전트 쪽 1:1000(VND·IDR)은 currency.agent_wire_scale |
| THIRDPARTY_GAME_* (30+) | game (단일) | 안티패턴 1 — 카탈로그만 이행 |
| THIRDPARTY_BETLIMIT · OPERATOR_GAME · OPERATOR_THIRDPARTY · OPERATOR_GAME_CATEGORY_BETLIMIT · THIRDPARTY_LIMIT · LIMIT_SETTING · *_SUM_AMOUNT | **bet_limit** | 7 → 1. 게임사 베팅라인 코드(`/game/limits`)도 PROVIDER_CODE 행으로. 동일 판정 샘플 1000건으로 검증 |
| THIRDPARTY_GAME_RTP · _SETTING | provider_variant · game_variant · agent_provider_variant (variant_type = RTP) | SKIN도 같은 세 테이블(variant_type = SKIN) |
| OPERATOR_RATE | agent_commission · agent_commission_tier | `RATE_SECTION0~5` 파이프 문자열 → 행 |
| OPERATOR_ADMINS | agent_admin_user + admin_role | `AUTH_*` 10컬럼 → 권한 코드 |
| OPERATOR_LIVE_TABLE · THIRDPARTY_LIVE_TABLE_LIST | game (category LIVE) · agent_game_disabled | 라이브 테이블은 게임의 한 종류 — 별도 테이블 없음. table id → provider_game_id. 에이전트별 on/off는 슬롯 등 모든 게임으로 확장 |
| CAMPAIGN · _GAME · _USER | campaign · campaign_game · campaign_registration | 진행 중인 것만. 매뉴얼 증보의 API 형태로 재설계 |
| THIRDPARTY_SPORTS_RESERVATION · _BET · _BET_LINE | sports_reservation · sports_purchase · sports_bet · sports_bet_selection · sports_settlement_change (§06) | 예약은 유지(멱등·시간 없는 조회의 자리) · 구매(정산 단위)와 정산 변경(Credit/Debit의 Change, append-only)이 추가 · TRANS_TYPE BET_R/BET_D/BET_C/WIN_C → RESERVE/RESERVE_DEBIT/RESERVE_CANCEL/SETTLE_DEBIT + RESERVE_COMMIT·SETTLE 신설 |
| HISTORY_OF_CHANGE | audit_log | 레거시는 변경만 · 신규는 모든 관리자 CRUD(조회 포함)를 인터셉터가 자동 기록 |
| TRANSACTIONS 계열 · OPERATOR_TRANSACTION · *_HOUR/DAY/WEEK/MONTH · CALLBACK_LOGS · HISTORY_OF_* | 이행 안 함 | 레거시 읽기 전용 운영(D14, C6) |
| WHITE_* · BOARD_* | 제거 | D13 |
| V_WHT_TRANSACTIONS_171 등 하드코딩 뷰 | 제거 | 안티패턴 7 |
