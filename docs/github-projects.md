# 이슈·PR 보드 — GitHub Projects

레포가 둘이라 이슈가 흩어진다. **조직 수준 프로젝트 하나**에 두 레포(+ 워크스페이스)의 이슈·PR을 모은다. 레포마다 프로젝트를 만들지 않는다 — 뷰로 나눠 본다.

## 설정 (한 번)
1. 조직 → Projects → New project → Board.
2. Status 값: **할 일 · 계약 합의 · 진행 중 · 리뷰 · 완료** (5개, 더 늘리지 않는다). `docs/plans` 상태와 같다.
3. Workflows: 자동 추가(xgs-api-v2 · admin-frontend-v2 · 워크스페이스 레포가 생기면 그것도) · 항목 추가 시 Status=할 일 · 이슈 종료/PR 머지 시 완료 · 자동 보관 2주.
   요금제의 자동 추가 규칙 수 제한을 확인한다.
4. 뷰 세 개: 레포별 보드(기본) · 담당자별 보드 · 이번 반복(iteration 2주) 테이블.
5. 필드는 Status·담당자·레포로 시작. 일정이 필요해지면 반복(Iteration)과 마감일을 붙인다.

## 운영
- 기능 = 상위 이슈 하나(워크스페이스 레포가 없는 동안은 `xgs-api-v2`에 둔다)(계획서 `docs/plans/NNNN` 링크) → 레포별 하위 이슈. 상위 이슈의 하위 진행률이 보드에 보인다.
- PR 본문에 `Closes xgsolution/<repo>#N`. 머지 → 이슈 종료 → 보드 완료가 손대지 않고 이어진다.
- 계약 PR(`xgs-api-v2/contract/`)은 Status "계약 합의"에 둔다. 서버·프론트 승인 전에는 서버·프론트 하위 이슈를 "진행 중"으로 옮기지 않는다.
- Claude Code에서: `gh project item-list <n> --owner xgsolution` · `gh project item-add` · 이슈 번호를 계획서 머리에 적는다.
- Jira는 쓰지 않는다. 보드가 하나여야 현황이 흩어지지 않는다.
