# 0121 — 관리자 IP 대역 제한

상태: done (2026-12-21) · 담당: 백엔드 @minjongi · 로드맵 R1(운영 전 필수) · 앞선 계획서: 0037(로그인 실패 제한 · 로그인 이력 — 이 계획서가 미뤘던 것) · 0078(세션 세대 — 호출마다의 검사 자리) · 0011(에이전트 API의 허용 IP — 같은 읽기 `IpAllowlist`) · 뒤: 0122(화면 · 프론트 서버가 브라우저의 IP를 넘기기)

## 무엇을 · 왜
관리자 API의 로그인은 비밀번호(+ 각자 켠 2단계 인증)뿐이다. 운영자 계정이 들어올 수 있는 IP를 묶는 `admin_ip_allowlist`(V0003부터 있는 표)는 읽는 코드가 없었다 — 마스터플랜의 "운영 전 필수".

## 사용자 결정 (2026-12-21)
1. **적용 지점 — 로그인 + 모든 호출.** 로그인만 보면 들어온 뒤 IP가 바뀐 세션(훔친 쿠키)을 막지 못한다.
2. **빈 목록 — 제한 없음.** 걸리는 줄이 하나도 없는 계정은 어디서든 들어온다(에이전트 API의 허용 IP와 반대다 — 그쪽은 빈 목록이 전부 거부). 첫 줄을 넣는 순간 켜진다.
3. **대역 관계 — 합쳐서 본다.** 전역 줄(`admin_id` NULL)과 그 계정의 줄 가운데 어느 하나에 들면 통과.
4. **대상 — 운영자만.** 에이전트 쪽 관리자(`agent_admin_user`)는 보지 않는다.

## 내가 둔 가정 (사용자에게 묻지 않았다 — 배포 전에 확인할 것)
- **호출 IP는 `getRemoteAddr()`이고 백엔드는 `XS_FORWARD_HEADERS=native`로 띄운다.** 이 API는 프론트 서버(Next.js)가 부르므로 그 설정이 없으면 모든 호출의 IP가 프론트 서버의 것이다. 톰캣은 사설 주소의 프록시가 붙인 `X-Forwarded-For`만 믿는다.
- **프론트 서버는 받은 `X-Forwarded-For`를 그대로 넘긴다**(계획서 0122). 그래서 **프론트 서버 앞에는 그 헤더를 덮어쓰는 프록시(LB)가 있어야 한다** — 브라우저가 프론트 서버에 바로 닿으면 헤더를 지어내 대역을 속일 수 있다.
- 프론트 서버와 백엔드 사이가 공인 주소면 톰캣의 "믿는 프록시" 범위(`server.tomcat.remoteip.internal-proxies`)를 따로 줘야 한다 — 지금은 기본값(사설 대역)이다.

## 계약 변경
- 새 오퍼레이션 셋(`/admin/admin-ip-rules`): `listAdminIpRules` `GET`(권한 `ADMIN_READ` · `{items, callerIp}` · 쪽 없음 · 전역 먼저) · `createAdminIpRule` `POST`(201 · `adminId?` · `cidr` · `note?` · `reason`) · `deleteAdminIpRule` `DELETE /{allowId}?reason=`(응답은 지운 줄) — 쓰기는 `ADMIN_WRITE`.
- 422: `ADMIN_IP_INVALID` · `ADMIN_IP_TARGET_NOT_FOUND` · `ADMIN_IP_TAKEN` · `ADMIN_IP_SELF_LOCKOUT`. 없는 줄은 404 + 10005.
- 로그인 응답은 그대로다(대역 밖도 401 + 10002 · `rule` 없음). 로그인 이력의 결과에 `FAIL_IP`가 실제로 적히기 시작한다(열거 값은 이미 있었다).

## 결정 (구현)
1. 판정은 줄 `admin_id IS NULL OR admin_id = :adminId`를 읽어 하나라도 들면 통과 · 줄이 없으면 통과. 호출마다 DB를 한 번 읽는다(캐시 없음 — 바꾼 것이 다음 호출부터).
2. **로그인**: 계정을 찾은 바로 다음 · 잠금 · 비밀번호보다 먼저. 대역 밖은 이력 `FAIL_IP`이고 **실패 횟수에 세지 않는다**(대역 밖에서 일부러 틀려 계정을 잠글 수 없게).
3. **호출마다**: `PermissionInterceptor`의 세션 세대 검사와 같은 자리 · 같은 스위치. 대역 밖의 운영자 세션은 버리고 401 + 10002.
4. **자기 잠금 방지**: 쓰기는 바꾼 뒤에도 부른 사람이 지금의 IP로 들어올 수 있을 때만 받는다(422 `ADMIN_IP_SELF_LOCKOUT` — 트랜잭션을 되돌린다 · 쓰기끼리는 자문 잠금). 다른 운영자가 잠기는지는 보지 않는다.
5. `callerIp`를 목록 응답에 싣는다 — 프록시 설정이 맞는지(서버가 본 IP가 내 것인지) 화면이 보여 주게.
6. 줄은 고치지 않는다(넣고 지운다 · 물리 삭제 · 지운 값은 감사 로그에). 같은 대상에 같은 글자의 줄은 하나(V0059의 유일 인덱스).
7. **모두가 잠겼을 때**는 DB에서 푼다: `DELETE FROM admin_ip_allowlist;`

## 백엔드 — xgs-api-v2
- [x] V0059(유일 인덱스) · `AdminIpRule` · `AdminIpAllowlistRepository` · `AdminIpAccessService`
- [x] `AdminAuthService`(`FAIL_IP`) · `PermissionInterceptor`
- [x] `AdminIpAllowlistController` + DTO · 스냅샷
- [x] `server.forward-headers-strategy: ${XS_FORWARD_HEADERS:none}` · `.env.example` · `deploy/env.example` · `CLAUDE.md`
- [x] 완료 조건: `updateOpenApi build -PintegrationTests=true`

## 하지 않는 것 · 알려진 한계
IP 단위의 로그인 시도 제한 · 겹치는 대역이나 글자만 다른 같은 대역을 가르기 · 세션 없는 호출(401)과 로그인 주소 자체를 대역으로 막기(방화벽 · LB의 일) · 에이전트 쪽 관리자의 대역 · 줄 고치기 · 다른 운영자의 잠김 경고. 호출마다 쿼리가 하나 는다.

## 세션 로그
- 2026-12-21 실제 앱(관리자 API jar · `XS_FORWARD_HEADERS=native` · 로컬 PG에 V0059): curl로 `X-Forwarded-For`를 바꿔 가며 — 빈 목록의 `callerIp` · 자기를 잠그는 넣기 422 · 틀린 항목 422 · 넣기 201 · 같은 줄 422 · **대역 밖의 로그인은 맞는 비밀번호도 401**(이력 `FAIL_IP` · 실패 횟수 0 그대로) · 대역 안의 다른 주소는 200 · **같은 세션을 대역 밖에서 부르면 401이고 그 세션은 대역 안에서도 401**(버려졌다) · 사유 없는 지우기 400 · 지우기 200 · 지운 뒤 밖의 로그인 200. 감사 로그에 `admin_ip_allowlist`의 넣기 · 지우기 · 거절이 남았다. 확인하지 않은 것: 실제 LB 뒤의 헤더 사슬 · IPv6 대역.
- 2026-12-21 xgs-api-v2 #127(main `0363dea`) — 구현 · 테스트 1,369건 통과(통합 테스트 포함).
- 2026-12-21 — 작성 · 사용자 결정 넷.
