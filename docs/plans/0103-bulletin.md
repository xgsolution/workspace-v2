# 0103 — 게시: 공지 · 팝업 (API)

상태: done(2026-12-18 · 사용자 결정 2026-12-18) · 담당: 서버 @minjongi · 로드맵 R7 · 계획서 0069의 10번 줄 · 앞선 계획서: 0093(에이전트 쪽 관리자 로그인) · 0095(`AgentScope`) · 0099(자기 에이전트만의 쓰기)

## 목적 (두 문장)
운영자와 에이전트 관리자가 공지와 팝업을 쓰고, 에이전트 쪽 관리자가 자기에게 온 것을 관리자 사이트에서 읽게 한다. 에이전트 쪽 관리자 로그인(①–⑤)이 끝나 "읽을 사람"이 생겼으므로 0069가 미뤄 둔 줄을 연다.

## 사용자 결정 (2026-12-18)
- **공지와 팝업을 함께** 짓는다.
- **에이전트도 하부에 공지한다** — 운영자뿐 아니라 에이전트 관리자도 자기 하부 에이전트에게 쓴다.
- 본문은 **HTML 편집기**(서식 있는 글)다.
- **첫 단계는 이미지가 없다**(파일을 저장할 곳이 정해지지 않았다) — 본문의 이미지 태그는 걸러 내고 팝업은 글(HTML) 하나뿐이다.
- 팝업은 **관리자 사이트 · 단순**이다 — 에이전트 관리자가 관리자 사이트에 들어왔을 때 유효 기간 안의 팝업을 대화상자로 본다. 레거시의 대상(사이트) · 플랫폼 · 위치 · 크기 · 예외 에이전트는 두지 않는다.

## 결정 (구현)
1. **표 하나에 종류 둘**(V0056 `bulletin_post` — `kind` = `NOTICE` | `POPUP`). 열: 종류 · **주인 에이전트**(`owner_agent_id` — NULL = 운영자가 쓴 것 · 에이전트 관리자가 쓴 것은 그 관리자의 에이전트) · **받는 에이전트**(`audience_agent_id` — NULL = 모든 에이전트 · 값이 있으면 그 에이전트와 그 모든 하부) · 제목(1~125자) · 본문(정화한 HTML · 50,000자까지) · 팝업만의 셋(`starts_at` · `ends_at` · `enabled`) · 쓴 사람 · 마지막으로 고친 사람(종류 + 번호) · 시각 · 지운 표시(`deleted_at` · `deleted_reason`). CHECK: 받는 에이전트가 NULL이려면 주인도 NULL(전체 공지는 운영자만) · 팝업이면 기간 둘이 있고 `starts_at < ends_at` · 공지면 팝업의 셋이 NULL. 파티션 없음(작은 표 · `retention_policy` 행 없음 — 지우지 않는다).
2. **권한 둘**(V0056): `BULLETIN_READ`(`SUPER` · `OPERATOR` · `VIEWER` · `AGENT_ADMIN` · `AGENT_STAFF`) · `BULLETIN_WRITE`(`SUPER` · `OPERATOR` · `AGENT_ADMIN`). 공지와 팝업이 같은 코드를 쓴다.
3. **누가 무엇을 보는가**(목록 · 한 건 — SQL의 조건으로 건다):
   - 운영자 세션: 전부.
   - 에이전트 세션(에이전트 X): **X에게 온 것**(받는 에이전트가 NULL이거나 X 자신 · X의 상위 가운데 하나) **또는 X의 범위가 주인인 것**(주인 에이전트가 X나 X의 하부 — 자기들이 쓴 것). 그 밖은 없는 것이다(한 건 404 + 10005).
   - 한 줄의 `editable`은 서버가 정한다: 운영자 세션은 언제나 · 에이전트 세션은 주인이 범위 안일 때(권한 코드와는 따로 — 버튼은 화면이 둘 다 본다).
4. **누가 무엇을 쓰는가**:
   - 만들기 — 운영자: 주인 없음 · 받는 에이전트는 없음(전체)이나 있는 에이전트 하나. 에이전트 관리자: **주인 = 자기 에이전트**(본문으로 받지 않는다) · 받는 에이전트는 **자기 범위 안의 하나**(없으면 자기 에이전트 = 자기 + 모든 하부). 범위 밖 · 없는 에이전트는 422 `BULLETIN_AUDIENCE_NOT_FOUND`(가르지 않는다).
   - 고치기(통째로 — 제목 · 본문 · 받는 에이전트 · 팝업은 기간) · 팝업 켜고 끄기 · 지우기 — 운영자: 전부. 에이전트 관리자: **주인이 범위 안인 것**(자기 + 하부가 쓴 것 — ⑤의 계정 관리와 같은 규칙). 볼 수는 있지만 주인이 범위 밖이면(상위 · 운영자가 쓴 것) 403 + 10003 · 볼 수 없는 것은 404 + 10005. 주인과 종류는 바뀌지 않는다.
   - **지우기는 표시다**(`deleted_at` — 사유 필수 · 쿼리 `reason` · 1~500자). 지운 것은 어떤 조회에도 나오지 않는다. 되살리기는 없다.
   - 만들기 · 고치기에는 사유를 받지 않는다(파괴적 조작이 아니다). 모든 쓰기는 `X-Idempotency-Key`.
5. **본문은 서버가 저장할 때 정화한다**(jsoup `Safelist` — 새 의존성 하나 · `domain`): 남기는 태그는 프론트의 정화(`lib/sanitize.ts`)에서 **`img`를 뺀 것**(`p br hr h1–h6 strong b em i s del u ul ol li blockquote pre code a`) · 속성은 `a`의 `href`(http · https · mailto) · `title` · `target`뿐이고 `rel`은 서버가 `noopener noreferrer nofollow`로 덮는다 · `style` · `class` · 이벤트 속성 · 스크립트는 사라진다. **저장되는 것도 응답도 정화한 글이다**(보낸 글과 다를 수 있다 — 거절하지 않고 걸러 낸다). 길이(50,000자)는 정화하기 전의 글로 본다. 화면은 그릴 때 한 번 더 정화한다(0104).
6. **팝업의 유효**: `active` = `enabled` ∧ `starts_at ≤ now() < ends_at`(DB 시각 — 서버가 판정해 싣는다). 기간은 UTC 시각 둘(시작 이상 · 끝 미만)이고 만들 때 켜진 채로 시작한다. 켜고 끄기는 `PUT …/enabled`(이미 그 값이면 422 `BULLETIN_POPUP_ENABLED_UNCHANGED`).
7. **지금 띄울 팝업**: `listActivePopups` `GET /admin/popups/active` — 에이전트 세션에게 **온 것**(3의 "X에게 온 것"만 — 자기들이 쓴 것은 띄우지 않는다) 가운데 유효한 것을 본문과 함께(쪽 없음 · 시작 시각 → ID 순서 · 20개까지). **운영자 세션에는 빈 목록이다**(팝업은 에이전트에게 보내는 것이다). "오늘 하루 보지 않기"는 화면의 일이다(서버에 읽음 기록이 없다).
8. **오퍼레이션 열둘**(모두 `@AgentScoped` · 목록은 page 방식 · 최신부터(ID 역순) · 조건 `ownerAgentId` · `audienceAgentId`(전체 일치) · `keyword`(제목 부분 일치 · 100자까지) · 팝업은 `active`도):
   - 공지: `listNotices` `GET /admin/notices` · `getNotice` `GET /admin/notices/{noticeId}`(+ 본문) · `createNotice` `POST`(201) · `updateNotice` `PUT /{noticeId}` · `deleteNotice` `DELETE /{noticeId}?reason=`.
   - 팝업: `listPopups` `GET /admin/popups` · `getPopup` · `createPopup` · `updatePopup` · `setPopupEnabled` `PUT /admin/popups/{popupId}/enabled` · `deletePopup` · `listActivePopups`.
   - 읽기 다섯은 `BULLETIN_READ` · 쓰기 일곱은 `BULLETIN_WRITE`.
9. **응답**: 한 줄 — ID(`noticeId` | `popupId`) · `ownerAgentId` · `ownerAgentName` · `audienceAgentId` · `audienceAgentName`(넷 모두 없을 수 있다) · `title` · 쓴 사람(`author` — 종류 · 번호 · 로그인 ID) · `createdAt` · `updatedAt` · `editable` · 팝업은 `startsAt` · `endsAt` · `enabled` · `active`. 한 건 = 한 줄 + `contentHtml`. **에이전트 세션의 응답에는 운영자의 로그인 ID를 싣지 않는다**(충전의 처리자와 같은 규칙 · 0099).
10. 감사 로그는 인터셉터가 쓴다(대상 종류 `bulletin_post` · 대상 ID = 글 ID · 앞뒤 상태에 **본문은 싣지 않고 길이만** — 제목 · 받는 에이전트 · 기간 · 켜짐 · 지운 사유).
11. 인덱스: PK와 `bulletin_post_kind_ix (kind, post_id) WHERE deleted_at IS NULL`(목록의 순서 — 근거 쿼리: 종류별 최신 목록). 받는 에이전트 · 주인 조건은 읽으며 거른다(작은 표).

## 계약 변경
- 새 오퍼레이션 열둘(위 8)과 요청 · 응답 스키마. 새 권한 코드 둘. 새 규칙 코드 `BULLETIN_AUDIENCE_NOT_FOUND` · `BULLETIN_POPUP_ENABLED_UNCHANGED`.
- 기존 오퍼레이션은 바뀌지 않는다.

## 서버 — xgs-api-v2
- [x] 마이그레이션 V0056(표 · 권한 둘 · 역할에 주기 · `MigrationIT`의 테이블 수)
- [x] `domain/bulletin`: 정화 · 리포지토리(보이는 것의 SQL) · 서비스(만들기 · 고치기 · 켜고 끄기 · 지우기 · 조회)
- [x] `app-admin-api`: 컨트롤러 둘 · DTO · `@AgentScoped` · 스냅샷
- [x] 테스트: 정화(스크립트 · 이벤트 속성 · `img` · `javascript:` 주소) · API(권한 · 범위 전달 · 열린 오퍼레이션 목록) · IT(보이는 것 · 고칠 수 있는 것 · 유효 판정)
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에서 운영자 · 에이전트 관리자 · 담당자로 쓰기와 읽기

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 0069의 10번 줄

## 하지 않는 것
이미지(업로드 · 본문의 `img`) · 팝업의 위치 · 크기 · 플랫폼 · 예외 에이전트 · 회원 사이트로 내보내는 API · 읽음 기록 · 공지의 구분(일반 / 라인) · 예약 게시 · 되살리기 · 본문 검색 · 메일 · 알림.

## 세션 로그
- 2026-12-18 워크스페이스 — 계획서 작성.
- 2026-12-18 서버 — 구현 · 머지(xgs-api-v2 PR #109).
  - **확인한 것**: Docker 빌드(`updateOpenApi build` — `-Werror` · 스냅샷 일치). 통합 테스트 전체 762건 가운데 761건 통과 — 실패한 한 건은 `AgentAdminLoginIT`의 기대값이었고(아래) 고친 뒤 `AgentAdminLoginIT`(9) · `BulletinIT`(4)를 다시 돌려 통과. 로컬 실제 DB(V0056 적용) + curl: 운영자 · `alpha.admin` · `beta.staff` · `viewer` · `ops1`로 — 정화(스크립트 · 이벤트 속성 · `img` 제거 · `javascript:` 주소 버림 · `rel` 강제) · 없는 / 범위 밖 받는 에이전트 422 `BULLETIN_AUDIENCE_NOT_FOUND` · 에이전트 관리자의 기본 받는 쪽 = 자기 에이전트 · 보이는 것(전체 + 자기에게 온 것 + 자기 범위가 쓴 것 · 다른 에이전트에게 간 것은 404) · `editable` · 에이전트 세션의 응답에 운영자 로그인 ID 없음 · 남의 글 고치기 403 / 보이지 않는 글 404 · 담당자 · `VIEWER`의 쓰기 403 · 뒤집힌 기간 400 + 10013 · 띄울 팝업(운영자는 빈 목록 · 자기가 하부에게 쓴 것은 자기에게 뜨지 않는다) · 같은 값의 켜고 끄기 422 · 사유 없는 지우기 400 · 지운 글의 재삭제 404 · 감사 로그(본문 대신 길이).
  - **도중에 고친 것**: ① `AgentAdminLoginIT`가 `AGENT_STAFF`의 권한 목록을 통째로 견주고 있어 V0056이 준 `BULLETIN_READ`를 기대값에 더했다. ② 첫 통합 테스트 실행이 메모리 부족으로 끊겨(하네스가 종료) 사용자 확인 뒤 다시 돌렸다.
  - **구현이 고른 것**: ① 응답의 한 건은 `{ notice | popup, contentHtml }`이다(한 줄 + 본문). ② 지우기의 응답은 지우기 전의 글이다. ③ 팝업의 켜고 끄기는 사유를 받지 않는다. ④ 운영자가 에이전트가 쓴 글을 받는 쪽 없이 고치면 받는 쪽은 그 글의 주인 에이전트가 된다(주인이 있는 글의 "전체"는 주인의 범위다). ⑤ **자기 에이전트 앞으로 온 팝업은 자기 계정들에게 뜬다**(자기 에이전트의 다른 관리자가 쓴 것 포함) — 뜨지 않는 것은 자기들이 쓴 글 가운데 하부에게만 보낸 것이다. ⑥ 운영자가 하부 에이전트 하나에게 보낸 글은 그 상위 에이전트에게 보이지 않는다(받는 쪽은 그 에이전트와 그 하부뿐). ⑦ jsoup 1.21.1(`domain`). ⑧ `AgentScope`에 `contains` · `reachedFrom`을 더했다.
  - **확인하지 못한 것**: 기대값을 고친 뒤 통합 테스트 **전체**는 다시 돌리지 않았다(고친 클래스와 `BulletinIT`만). 20개를 넘는 띄울 팝업 · 50,000자 경계는 테스트로만.
  - **남은 것**: 없음(이미지 · 읽음 표시는 "하지 않는 것").
- 2026-12-18 워크스페이스 — 닫음.
