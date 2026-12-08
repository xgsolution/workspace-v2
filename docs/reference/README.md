# 참조 문서

설계 문서의 사본이다. 원본은 Claude 프로젝트 "X솔루션 V2 개발"에 있었다 — 고칠 때는 여기를 고치고 변경 이력에 한 줄을 남긴다(원본을 계속 쓰는 경우 원본도 함께).

| 파일 | 내용 | 크기 |
|---|---|---|
| `masterplan.md` | v2.12 · 결정 D01–D22 · 원장 · 계약 · 인프라 · 16주 · 게이트 · 이행 · 리스크 · 확인 작업 | 556줄 |
| `erd.md` | v2.7 · 61 테이블 · 9 도메인 · 제약 · Redis 키 · 레거시 매핑 | 1,543줄 — 절 단위로 읽는다 |
| `api-analysis.md` | 레거시 매뉴얼 · 증보(캠페인·세션 종료·재정산) · 스포츠 BTi 계약 분석 | 213줄 |
| `glossary.md` | 용어집 | 28줄 |

## 읽을 때 주의 — 레포 이름
이 문서들은 3-레포 설계 시점에 쓰였다. 본문은 고치지 않았으므로 아래처럼 읽는다.

| 문서의 이름 | 실제 |
|---|---|
| `xsolution-api` | `xgs-api-v2` |
| `admin-web` | `admin-frontend-v2` — 단, 마스터플랜 §07·D09가 묘사하는 구현(BFF · 커서 · 생성물 diff CI)은 아직 없다 |
| `xsolution-contract` | 폐기 — 계약은 백엔드 Swagger 스냅샷 `xgs-api-v2/openapi/`(`../api-contract.md`). 마스터플랜 §04·§07의 "스펙 우선" 서술은 이 결정으로 대체된다 |
| 관리자 인증(세션 쿠키 + TOTP + CSRF · BFF) · 커서 전용 페이징 | 세션 로그인(쿠키 `XS_SESSION` — 프론트 서버만 보관, 토큰·Bearer 없음) · page 기본/대용량만 커서(`../api-contract.md`) |
| `xsolution-workspace` | 이 폴더 |

설계 결정(D01–D22) · ERD · 게이트는 그대로 유효하다. 현재 상태와 어긋나는 부분은 `../plans/0005-two-repo-alignment.md`에 모았다.
