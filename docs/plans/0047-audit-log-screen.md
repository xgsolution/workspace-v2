# 0047 — 감사 로그 화면

상태: agreed(2026-12-15 · 순차 진행 지시에 따라 묻지 않고 정함) · 담당: 프론트 @minjongi · 이슈: - · 마스터플랜: §감사 · ERD: §09

## 목적 (두 문장)
감사 로그 조회 API(계획서 0045)를 화면으로 연다 — 누가 · 언제 · 무엇을 불렀고 어떻게 끝났는지를 운영자가 DB 없이 본다.
거절된 호출도 남으므로(계획서 0046) `outcome = DENIED`로 권한 밖의 시도를 찾을 수 있다.

## 결정
- **새 주소 `/config/audit-log`**(목록) · `/config/audit-log/{auditId}`(한 건) · 메뉴 "감사 로그"(설정 묶음) · 권한 `AUDIT_READ`. 레거시 `/agent/log`(에이전트 로그 — 다른 형태의 목 화면)는 그대로 두고 백엔드 모드에서는 열지 않는다. 새 주소라 **목까지 갖춘다**(목 모드에서도 열린다) — 포인트 이동 내역과 같은 방식.
- **커서 목록의 틀 그대로**(이전 / 다음 · 커서는 state · 조건은 주소 · 문제 함수가 조회를 끈다). 기간은 필수 · UTC · 31일까지이고 비우면 **UTC 어제 0시 ~ 내일 0시**다(조회까지 쌓이는 표라 기본을 좁게).
- 조건은 API가 받는 것만: `actorId` · `crud` · `outcome` · `targetType` · `targetId` · `correlationId`. **`targetId`는 `targetType`과 함께만 보낸다**(혼자면 조회하지 않고 안내). `targetType`은 적힌 글자 그대로의 전체 일치라 선택지가 아니라 글자 입력이고, 모양이 틀리면 버리지 않고 조회를 끈다.
- 한 줄: 감사 ID · 시각(UTC) · 행위자(로그인 ID가 있으면 그것, 없으면 종류) · 종류(`crud`) · 호출(`endpoint`) · 대상 · 결과 · 사유 · IP · 걸린 시간 · 상관관계 ID. 값은 서버가 준 그대로다.
- 한 건: 줄 + 저장된 요청 · 앞 · 뒤 상태를 **서버가 준 글자 그대로** 적는다(`JSON.parse`로 다시 읽어 들여쓰지 않는다 — 금액의 자릿수가 바뀔 수 있다). 없는 것은 없다고 적는다.
- 행위자 · 대상에서 다른 화면으로 가는 링크는 걸지 않는다(관리자 계정 화면이 없고, 대상의 종류 이름이 화면 주소와 일대일이 아니다).
- 내려받기는 표의 CSV(지금 보는 묶음)뿐이다. 이 화면을 여는 것도 감사 로그에 남는다고 화면에 적는다.
- 계약 변경 없음(스냅샷 사본만 받는다 — `pnpm api:sync`).

## 계약 변경 — xgs-api-v2 시그니처 PR
- 없음(0045의 것을 쓴다).

## 프론트 — admin-frontend-v2
- [ ] `pnpm api:sync`(사본 · 생성 타입)
- [ ] `features/audit-logs/{schema,list-params,api,queries,search-fields,mock-db}.ts` · `app/api/audit-logs/` 목 라우트 둘
- [ ] 화면 둘(`app/[lang]/(dashboard)/config/audit-log/…`) · `config/nav.ts` · `config/backend-screens.ts` · 사전 5개 언어 · 테스트 · README · 레포 `CLAUDE.md`
- [ ] 완료 조건: `pnpm format:check && pnpm typecheck && pnpm lint && pnpm test && pnpm build`

## 통합 검증 (상위 폴더)
- [ ] 목 모드 · 백엔드 모드에서 목록 · 조건 · 한 건 · 없는 줄 · 권한 없는 계정
- [ ] 워크스페이스 `CLAUDE.md` · 로드맵

## 세션 로그
- 2026-12-15 워크스페이스 — 계획서 작성.
