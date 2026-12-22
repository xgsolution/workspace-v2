# 0028 — 포인트 이동 내역의 관리자 조회

상태: done(2026-12-14 · 결정 1 · 2는 사용자가 고름 — 나머지는 작업하며 정한 기본값, 다르게 원하면 고친다) · 담당: 계약 · 서버 · 프론트 · 앞선 계획서: 0025 · 0026 · 0027(포인트 이동) · 0020(커서 목록의 본보기)

## 목적 (두 문장)
트랜스퍼 회원의 포인트 이동(지급 · 회수 · 게임사로 · 게임사에서 — `point_transfer`)을 운영자가 관리자 화면에서 찾아볼 수 있게 한다.
"이 이동이 어디서 일어났고 잔액이 어떻게 바뀌었나"를 문의 대응 때 바로 답할 수 있어야 한다.

## 범위
- 관리자 API 둘(목록 · 상세) · 출처 열(V0032) · 인덱스 둘 · 관리자 화면 `/transaction/point`(목록 · 상세) · 회원 상세의 링크.
- **하지 않는 것**: 이동을 고치거나 되돌리는 쓰기 · 내보내기(CSV) · 합계 · 에이전트 API의 변경 · 자산 로그 전체의 조회 화면.

## 결정
1. **(사용자) 화면은 거래 메뉴의 목록이다** — `/transaction/point`(권한 `TXN_READ`) · 콜백 내역과 같은 커서 방식(이전 / 다음만 · 건수 없음). 회원 상세에 그 회원의 내역으로 가는 링크를 둔다(`TXN_READ`가 있을 때만).
2. **(사용자) 상세가 있다** — 이동 한 건 + 그 이동이 원장에 적은 두 줄(자산 · 금액 · 전 잔액 · 후 잔액).
3. **목록** `listPointTransfers` `GET /admin/point-transfers` — 최신 순(`created_at` → `point_transfer_id` 내림차순) · `CursorResponse` · `limit` 1~100(기본 50). **기간이 필수다**(`from` 이상 · `to` 미만 · UTC 시각 · `from < to` · **31일까지** — 어기면 400 + 10012). 콜백 로그(7일)보다 긴 것은 이 표가 파티션이 없고 줄이 훨씬 적기 때문이다.
4. **조건은 모두 전체 일치다**: `agentId` · `memberId` · `kind`(`MEMBER_DIST|MEMBER_COLLECT|PROVIDER_IN|PROVIDER_OUT`) · `origin` · `providerCode` · `txId`. **`txId`는 `agentId`와 함께만 받는다**(에이전트 안에서만 고유하다 — 혼자 오면 400 + 10013 · 회원 목록의 `externalUserId`와 같은 규칙).
5. **출처 열을 더한다**(V0032 · `point_transfer.origin` · NOT NULL): `API`(에이전트가 `txId`를 주고 부른 이동 넷) · `COLLECT_ALL`(전부 회수 — 계획서 0026) · `AUTO_LAUNCH`(게임 실행 때의 자동 이동 — 계획서 0027). CHECK 둘: 값의 목록, 그리고 `(origin = 'API') = (tx_id IS NOT NULL)`. **이름은 한 번 적히면 바꾸지 않는다.** 이미 있는 줄은 `tx_id`가 있으면 `API`, 없으면 `COLLECT_ALL`로 채운다 — 운영 데이터가 없어 0027의 자동 이동 줄은 개발 DB에만 있고 그 줄은 `COLLECT_ALL`로 남는다.
6. **한 줄의 값**: 이동 ID · 시각 · 에이전트(ID · 이름) · 회원(ID · 에이전트 쪽 회원 ID `externalUserId` · `walletId`) · 종류 · 출처 · 게임사 코드(게임사 이동일 때만) · 통화 · **금액**(십진 문자열 · 실제 금액 — 에이전트 표현이 아니다 · 언제나 양수이고 방향은 종류가 말한다) · `txId`(없으면 null) · 상관관계 ID.
7. **상세** `getPointTransfer` `GET /admin/point-transfers/{pointTransferId}` — 한 줄의 값 + `ledgerLines`(원장의 두 줄: 자산 종류 `HOLDING|GAME_WALLET|WALLET` · 게임사 코드 · 월렛 통화 ID · 부호 있는 금액 · 전 잔액 · 후 잔액 · 순번 · 원장 줄 ID). 없는 이동은 404 + 10005. 원장 줄은 `asset_log`의 `transfer_id`로 찾고 이동의 시각 앞뒤 하루로 파티션을 좁힌다. 보존 기간이 지나 원장 줄이 없으면 빈 배열이다.
8. **인덱스 둘**(V0032 — 근거 쿼리는 구현 PR에): `point_transfer_created_ix (created_at, point_transfer_id)` — 기간만 준 목록의 키셋 · `point_transfer_member_ix (member_id, created_at, point_transfer_id)` — 회원 상세에서 온 목록. 에이전트 · 종류 · 출처 · 게임사 조건은 기간을 읽으며 거른다. `agentId + txId`는 기존 UK가 받는다.
9. 권한은 `TXN_READ`(콜백 내역과 같다 — `SUPER` · `OPERATOR` · `VIEWER`). 새 권한 코드는 없다.
10. 화면은 목까지 갖춘 한 벌이다(에이전트 월렛 방식 — 새 주소라 레거시 목 화면과 겹치지 않는다). 금액은 서버의 십진 문자열 그대로 적고 더하지 않는다. 시각은 UTC + 라벨.
11. 시그니처 PR 먼저.

## 알고 있는 한계
- `txId`만 알고 날짜를 모르면 31일씩 나눠 찾아야 한다(기간이 필수다).
- 에이전트 조건만 준 긴 기간의 목록은 기간 전체를 읽으며 거른다(에이전트 인덱스는 줄이 쌓인 뒤 측정하고 더한다).
- 이미 있던 `tx_id` NULL 줄의 출처는 `COLLECT_ALL`로 채워진다(개발 DB의 자동 이동 줄 포함).
- `point_transfer`의 보존 정책은 여전히 없다. → 2026-12-22 계획서 0143이 넣었다(400일).

## 계약 변경
`openapi/admin-api.json`에 오퍼레이션 둘(`listPointTransfers` · `getPointTransfer`)과 스키마(`PointTransferSummary` · `PointTransferDetail` · `PointTransferLedgerLine`)가 더해진다. 기존 오퍼레이션은 바뀌지 않는다. `agent-api.json`은 바뀌지 않는다.

## 서버 — xgs-api-v2
- [x] 시그니처 PR — 컨트롤러(본문 501) · DTO · 스냅샷
- [x] V0032 `point_transfer.origin` + CHECK 둘 + 인덱스 둘 · 쓰는 세 곳이 출처를 적는다
- [x] `domain/point`: 조회 서비스 · 리포지토리 · 커서
- [x] 테스트: 기간 · 커서 이어 읽기 · 조건 · `txId`는 `agentId`와 함께 · 상세의 두 줄 · 출처 셋
- [x] 완료 조건: `./gradlew build`(통합 테스트 포함) · 실 DB에서 지급 · 전부 회수 · 자동 이동을 만든 뒤 관리자 API로 목록 · 상세

## 프론트 — admin-frontend-v2
- [x] `pnpm api:sync` · `features/point-transfers/{schema,list-params,api,queries,mock-db}.ts` · `app/api/point-transfers` 목 라우트
- [x] 화면 `/transaction/point` · `/transaction/point/[transferId]` · `config/nav.ts` · `config/backend-screens.ts` · 회원 상세의 링크 · 사전 5개 언어 · 테스트
- [x] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build` · 백엔드 모드에서 목록 · 상세

## 통합 검증 (상위 폴더)
- [x] 화면에서 본 줄이 DB의 줄과 같은지
- [x] 로드맵 · `CLAUDE.md` · ERD 메모 갱신

## 세션 로그
- 2026-12-14 워크스페이스 — 화면 범위(거래 메뉴의 목록 · 상세 포함)를 사용자가 골랐다. 나머지 결정을 적었다.
- 2026-12-14 xgs-api-v2 — 시그니처 PR #61 → 구현 PR #62(V0032 · `PointTransferQueryService` · `PointTransferQueryRepository` · 쓰는 세 곳이 출처를 적는다). **계획과 달라진 것**: 응답의 이동 ID 와 경로 변수가 `pointTransferId` 가 아니라 **`transferId`** 다 — 계약 테스트(`ContractConformanceTest`)가 이름에 "point" 가 든 필드를 금액(문자열)으로 본다. 경로는 `/admin/point-transfers/{transferId}`.
  - **확인한 것**: 전체 빌드 + 통합 테스트 통과(`PointTransferQueryIT` 5 · `PointTransferQueryTest` 4 · `PointTransferApiTest` 5 · `openapi/` 는 시그니처 뒤로 변화 없음). 실 DB(`xs_app`) + 에이전트 API · 관리자 API · 워커 jar: 에이전트 API 로 지급 셋 · 게임사로 · 전부 회수 · 자동 이동(실행)을 만든 뒤 관리자 API 로 목록 7줄(최신 순 · 출처 `API` 4 · `COLLECT_ALL` 2 · `AUTO_LAUNCH` 1) · 조건 여섯 · `txId` 만 400 + 10013 · 32일 400 + 10012 · 기간 없음 400 + 10013 · 3줄씩 이어 읽기 · 읽을 수 없는 커서 400 + 10013 · 상세의 원장 두 줄(대기 잔액 −4000.5 · 10000 → 5999.5 / 게임사 지갑 +4000.5 · 0 → 4000.5) · 없는 이동 404 + 10005 · 출처와 `tx_id` 의 어긋남 0 · `EXPLAIN` 이 두 인덱스를 각각 고름(줄이 적어 `enable_seqscan = off`) · 일일 원장 점검 `CLEAN` · 로그에 ERROR · API 키 없음.
  - **확인하지 못한 것**: 줄이 많을 때의 실제 계획과 속도 · 원장의 보존 기간이 지난 이동의 상세(빈 배열) · GitHub Actions(조직에서 막혀 있음).
- 2026-12-14 admin-frontend-v2 — PR #106 머지(`features/point-transfers` · 목 API `app/api/point-transfers` · 화면 `/transaction/point` · `/transaction/point/[transferId]` · 거래 메뉴 "포인트 이동" · `backend-screens` · 회원 상세의 버튼 · 다섯 사전). 기본 기간은 최근 이레(UTC 엿새 전 0시 ~ 내일 0시)로 잡았다. 회원 상세의 버튼은 트랜스퍼 회원 + `TXN_READ` 일 때만 그린다.
  - **확인한 것**: 형식 · 타입 검사 · 린트 · 테스트(291 파일 · 2146) · 빌드. 백엔드 모드(로컬 관리자 API + 시드 관리자): 화면의 7줄이 DB 의 7줄과 같다(이동 ID · 종류 · 출처 · 게임사 · 금액 · 거래 ID) · 조건(출처 · 회원 · 에이전트 + 거래 ID) · 거래 ID 만 주면 조회하지 않고 안내 · 상세 #30 의 원장 두 줄 · 없는 이동의 안내 · 회원 5(트랜스퍼) 상세에 버튼이 있고 회원 1(심리스)에는 없다. 확인 뒤 로컬 DB 를 시드 상태로 되돌렸다.
  - **확인하지 못한 것**: 백엔드 모드에서 한 묶음(50줄)을 넘는 목록의 이전 / 다음(줄이 7개뿐 — 커서는 백엔드 API(3줄씩)와 컴포넌트 테스트로 확인) · 목 모드의 화면을 브라우저로 여는 것(목은 테스트로만) · 마우스로 누르는 확인(이 PC 의 브라우저 자동화가 클릭을 전달하지 못해 주소와 DOM 으로 확인).
  - **남은 것**: `point_transfer` 의 보존 정책 · 에이전트 조건만 준 목록의 인덱스(줄이 쌓인 뒤 측정) · 게임 거래 목록 · end_round · 보너스 · 재정산 · 당첨 한도(D06) · 실제 게임사 어댑터와 실행기(C2).
