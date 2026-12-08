# 용어집 (v0.1)

| 용어 | 정의 | 코드 이름 |
|---|---|---|
| 에이전트 | 우리 API를 호출해 자기 회원에게 게임을 제공하는 사업자. 다단계 트리. | `agent` |
| 모드 | 에이전트가 원장을 갖는 SEAMLESS / 우리가 회원 잔액을 갖는 TRANSFER. 생성 시 확정, 불변(D01). | `agent.mode` |
| 에이전트 월렛 | 포인트의 주인(D22). 마스터 · 그룹 · 통화 세 층. 에이전트 생성 시 만들지 않고 필요할 때 만든다. | `wallet_*` |
| 월렛 마스터 | 월렛의 메인. 소유자 에이전트 1명(에이전트당 하나), 소유자의 하부 에이전트가 소속되어 포인트를 공유. 에이전트는 마스터 하나에만. | `wallet_master`, `agent.wallet_master_id` |
| 월렛 그룹 | 마스터당 N개. 게임사를 할당하고 요율(`chargeRate`)을 갖는다 — 요율 불변, 바꾸려면 교체(D03). 게임사는 마스터 안에서 한 그룹(D02). | `wallet_group`, `wallet_group_provider` |
| 월렛 통화 | 그룹의 통화별 보유 포인트. 잔액 테이블은 이것 하나. 첫 충전·거래 때 생성. | `wallet_currency` |
| 요율 | 충전 포인트 대비 실제 결제 금액의 비율. 100,000 포인트 · 요율 0.10 → 입금 10,000. | `charge_rate` |
| 여신 정책 | 마스터·통화 단위. PREPAID(선불: 월렛 통화 잔액 ≥ 0 판정) / POSTPAID(후불: 판정 없음, 음수 허용). | `wallet_credit.credit_type` |
| 노출액 | Σ\|음수 월렛 통화 잔액\|, 마스터 단위. 판정에 쓰이지 않는 지표(D05). | `exposure` |
| 회원 | 에이전트 측 회원과 1:1. 두 모드 모두 존재(D19). | `member` |
| walletId | 게임사가 아는 우리 회원 ID. 알파벳 1자 + base36 11자. | `member.wallet_id` |
| 대기 잔액 | 트랜스퍼 회원의 허브 잔액. 게임사 전환은 반드시 여기를 거친다(D07). | `member_holding` |
| 게임사 지갑 | 트랜스퍼 회원의 게임사별 잔액. | `member_game_wallet` |
| 자산 로그 | 잔액이 바뀌는 모든 순간의 한 줄(변동 전·후 잔액). 원장의 진실(D20). | `asset_log` |
| 게임 거래 | 게임사가 보낸 사건 한 건. append-only. | `game_transaction` |
| 라운드 | 베팅부터 종결까지의 묶음. 스포츠는 구매(purchase)가 라운드. | `game_round` |
| 변형 | 슬롯 RTP · 라이브 SKIN을 합친 개념. 코드마다 launch id가 다르다. | `variant_type`, `variant_code` |
| 베팅라인 코드 | 게임사가 공표한 한도 프리셋(예 L_EVL_KRW01). `bet_limit`의 PROVIDER_CODE 행. | `provider_limit_code` |
| 충전 | 시스템이 월렛 그룹의 통화에 포인트를 넣는 일(신청은 에이전트가). 실행 상태 × 결제 상태 두 축(D21). | `charge_request` |
| 회수 | CHARGED 이후의 정정. 취소가 아니라 이력이 남는 회수. | `charge_recall` |
| 재정산 | 게임사가 종결된 거래를 되돌리거나(REFUND) 회수하는(RECOVERY) 사건. 원본은 고치지 않는다. | `RESETTLE_*` |
| 버킷 | UTC 15분 집계 단위. 날짜는 조회 시 타임존으로 만든다(D17). | `agg_bucket` |
| 정산서 | 확정되면 불변 스냅샷(D18). | `settlement_statement` |
| wire scale | 통화 표현 비율(VND·IDR 1:1000). 게임사 경계·에이전트 경계 둘. | `provider_wire_scale`, `agent_wire_scale` |
