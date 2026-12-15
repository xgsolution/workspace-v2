# 0050 — 에이전트 비활성 · 해제 API

상태: done(2026-12-15 · xgs-api-v2 PR #85 · 순차 진행 지시에 따라 묻지 않고 정함 — 아래 세션 로그) · 담당: 서버 · 앞선 계획서: 0011(API 키 인증 — 10015) · 0023(차감의 게이트) · 마스터플랜 D16 · 로드맵 R7

## 목적 (두 문장)
에이전트의 상태(`ACTIVE` · `SUSPENDED`)는 인증 · 게임 실행 · 차감 · 충전이 이미 읽고 있지만(10015) 바꾸는 길이 DB뿐이다. 운영자가 관리자 API로 에이전트를 비활성화하고 해제하게 한다(D16).

## 범위
- **하는 것**: 쓰기 둘(비활성 · 해제). 마이그레이션 · 새 인덱스 · 새 권한 없음(`AGENT_SUSPEND`는 V0012부터 있다 — `SUPER`만).
- **하지 않는 것**: 화면(다음 계획서) · 서브트리 일괄 비활성(D16의 "화면의 선택 옵션") · 회원 차단 · 해제 · Redis의 활성 표식(`agent:{id}:status` — 판정이 아직 DB를 읽는다) · 에이전트 쪽 관리자의 로그인 정지(그 로그인이 아직 없다) · 진행 중인 게임 세션을 끊는 것 · `OPERATOR`에게 권한을 주는 것(아래 결정 6).

## 계약 변경 (xgs-api-v2 — 컨트롤러 + 스냅샷)
- `POST /admin/agents/{agentId}/suspend` `suspendAgent` · `POST /admin/agents/{agentId}/activate` `activateAgent` — 권한 **`AGENT_SUSPEND`** · `X-Idempotency-Key` · 본문 `{"reason"}`(필수 · 1~500자) → 바뀐 에이전트(`AgentDetail`).
- 없는 에이전트 404 + 10005 · 이미 비활성인 에이전트의 비활성 422 `AGENT_ALREADY_SUSPENDED` · 비활성이 아닌 에이전트의 해제 422 `AGENT_NOT_SUSPENDED`.

## 결정
1. **해당 에이전트만 바꾼다**(D16의 기본 — 하부는 그대로다). 서브트리 일괄은 화면이 생길 때 따로 정한다.
2. **에이전트 행을 잡고(`FOR UPDATE`) 읽어 판정한다** — 동시에 와도 하나만 되고 나머지는 422를 받는다. UPDATE의 조건도 상태를 다시 본다. (처음에는 조건부 UPDATE 한 번으로 적었으나, 해제 때 지난 사유를 감사 로그의 앞 상태에 남기려면 먼저 읽어야 해서 구현하며 바꿨다.)
3. 비활성은 사유(`suspended_reason`)와 시각(`suspended_at` — DB 시각)을 적고, **해제는 둘을 지운다**(지난 사유는 감사 로그의 앞 상태에 남는다). 해제의 사유는 감사 로그에만 남는다.
4. **비활성의 효과는 이미 있는 판정 그대로다** — 다음 호출부터: 에이전트 API 전부 403 + 10015(게임 실행 포함) · 세션 인증과 새 차감 10015 · 충전 요청 · 실행 10015. **진행 중인 라운드의 지급 · 취소 · `end_round`는 계속 받는다**(게이트를 보지 않는다 — D16). 회수 · 연동 정보 관리 · 월렛 설정은 비활성이어도 된다(있던 규칙). 캐시가 없어 지연이 없다.
5. 돈이 움직이지 않으므로 감사 로그는 인터셉터가 쓴다(대상 `agent` — 미수금 임계가 쓰던 이름 그대로 · 사유 · 앞뒤 상태).
6. **권한은 있던 `AGENT_SUSPEND`를 그대로 쓴다 — 지금은 `SUPER`만 가진다.** D16은 "운영 담당자의 판단"이라고 하지만 V0012가 `OPERATOR`에게 주지 않았고, 권한을 넓히는 것은 사용자의 결정으로 남긴다(한 줄 마이그레이션이면 된다).

## 서버 — xgs-api-v2
- [x] `domain/agent`: `AgentCommandService`(suspend · activate) · `AgentRepository`의 잠금 읽기 · UPDATE 둘 · `AgentStatusChange`
- [x] `AgentController`의 둘 + `AgentStatusRequest` + 스냅샷(`updateOpenApi`)
- [x] 테스트: 서비스 · SQL(통합 — 비활성 뒤 API 키 인증이 10015 · 해제 뒤 통과) · API
- [x] 완료 조건: `gradle build :persistence:test :domain:test -PintegrationTests=true` · 실제 DB + 두 앱에서 호출

## 프론트 — admin-frontend-v2
없다(화면은 다음 계획서 — 에이전트 상세의 버튼).

## 통합 검증 (상위 폴더)
- [x] 로드맵 · `CLAUDE.md` 갱신

## 세션 로그
- 2026-12-15 워크스페이스 — 0049에 이어. 묻지 않고 정한 것: 해당 에이전트만 · 조건부 UPDATE · 해제가 사유 · 시각을 지운다 · 권한은 그대로(`SUPER`만) · 화면은 다음.
- 2026-12-15 xgs-api-v2 PR #85 — `AgentCommandService` · `AgentRepository.lockStatus` · `suspend` · `activate` · 컨트롤러의 둘 · `AgentStatusRequest` · 스냅샷(+177줄). 머지(main `caad287`).
  - **확인한 것**: `gradle updateOpenApi` · `gradle build :persistence:test :domain:test -PintegrationTests=true` 통과(`AgentStatusIT` 4 — 비활성 뒤 API 키 인증이 10015 · 해제 뒤 통과 · 하부는 그대로 · 거절된 쓰기는 사유를 덮지 않는다 / `AgentCommandServiceTest` 4 / `AgentStatusApiTest` 5 / `ContractConformanceTest` · `MigrationIT`). 로컬 DB + 관리자 API + 에이전트 API: 에이전트 1의 키로 `GET /api/v1/agent` 200 → `admin`이 비활성(200 · 사유의 앞뒤 공백을 뗀 값 · 시각) → 같은 호출이 403 + 10015 · 하부 3은 ACTIVE → 해제(200 · 사유 · 시각 null) → 다시 200. `ops1` 403 + 10003 · 사유 없는 본문 400 + 10013 · 다시 비활성 422 `AGENT_ALREADY_SUSPENDED` · 다시 해제 422 `AGENT_NOT_SUSPENDED` · 없는 에이전트 404 + 10005 · 같은 멱등 키의 재전송은 재생(감사 로그에 한 줄). 감사 로그에 대상 `agent:1` · 사유 · 앞뒤 상태(거절된 쓰기는 `DENIED` · `FAILED`). 두 앱의 로그 ERROR 0. 확인하며 바뀐 것(에이전트 1의 상태 · `updated_at` · 감사 10줄 · 로그인 이력 2줄)은 되돌렸다.
  - **확인하지 못한 것**: GitHub Actions(조직에서 막혀 있다) · 비활성 뒤 게임사 콜백의 새 차감 10015와 진행 중 라운드의 지급 통과를 실제 콜백 앱으로 다시 보는 것(판정은 0023의 것 그대로이고 그 테스트가 본다) · 동시에 온 두 요청(잠금은 단위 · 통합 테스트로 따로 재지 않았다) · 한글 사유를 `curl`로 보내는 것(Git Bash의 `curl`이 UTF-8이 아닌 바이트를 보내 400이 났다 — 영문 사유로 확인했고 한글 사유는 API 테스트가 본다).
  - **남은 것**: 화면(에이전트 상세의 버튼 — 다음 계획서) · `OPERATOR`에게 `AGENT_SUSPEND`를 줄지(결정 6) · 서브트리 일괄 · 회원 차단 · 해제.
