# 계획서 (docs/plans)

기능 하나 = 계획서 하나. **상위 폴더에서 플랜 모드로** 만들고, 각 레포 세션이 참조하며, 세션이 끝날 때 체크리스트를 갱신한다. 세션 간에는 기억이 이어지지 않으므로 이 파일이 인수인계 문서다.

- 파일명 `NNNN-<기능-슬러그>.md` (번호는 생성 순서, 재사용 금지).
- 상태: `draft → agreed(계약 합의) → in-progress → verifying → done` (+ `superseded`). GitHub Projects의 Status 열과 같다.
- 계획서는 짧게. 결정과 할 일만. 설계 근거는 마스터플랜·ERD를 링크한다.
- 레포별 할 일은 **그 레포에서 열었을 때 바로 시작할 수 있는 단위**로 쓴다(파일·명령·완료 조건).
- 0001–0004는 옛 레포 이름으로 쓰였다: `xsolution-api` = `xgs-api-v2`, `admin-web` = `admin-frontend-v2`, `xsolution-contract`는 폐기(계약 = 백엔드 Swagger 스냅샷, `../api-contract.md`).

| 번호 | 기능 | 상태 |
|---|---|---|
| 0001 | W1 기반 골격 | in-progress — 남은 항목은 0005로 이관 |
| 0002 | 충전 요청 → 실행 → 입금 확인 (1차 화면 묶음 3) | draft — "계약"·"프론트" 절은 Swagger 기준으로 다시 쓴다(0005) |
| 0003 | 에이전트 월렛 — 마스터·그룹·통화 (포인트 그룹 전면 개정, D22) | agreed (C10·C11·C12 확인 대기) — "프론트" 절은 Swagger 기준으로 다시 쓴다(0005) |
| 0004 | 관리자 프론트 재구성 — admin-frontend-starter-kit 기반 (D09 변경) | superseded — 기술한 코드(`admin-web`)가 실제 레포와 다르다. 0005 참조 |
| 0005 | 2-레포 체제 정렬 (문서 ↔ 실제 구조 · 로컬 환경) | in-progress (소스 변경 대기) |
