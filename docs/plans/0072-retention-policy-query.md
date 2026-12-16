# 0072 — 보존 정책 조회 API

상태: done(2026-12-17 · 계획서 0069의 순서 7 — "결정이 필요 없는 작업은 이어서" 지시에 따라 묻지 않고 정함) · 담당: 서버 @minjongi · 앞선 계획서: 0069 · 0036(행 보존 정리 잡) · ERD `retention_policy` · 로드맵 R7

## 목적 (두 문장)
거래 · 로그 · 세션 화면들은 "보존 기간이 지난 것은 나오지 않는다"고만 말하고 그 기간이 며칠인지는 DB를 열어야 안다. `retention_policy`를 읽는 관리자 API 하나를 낸다(화면은 0073).

## 결정
1. **`GET /admin/retention-policies`** — `listRetentionPolicies` · 권한 **`CONFIG_READ`** · 응답 `{ items }`(테이블 이름 오름차순 · **쪽 없음 · 조건 없음** — 테이블마다 한 줄).
2. **한 줄** = `tableName` · `retainDays` · `minDays`(하한) · `archive`(`NONE` · `S3_PARQUET`) · `reason` · `updatedBy` · `updatedByLoginId`(지금의 로그인 ID · 마이그레이션이 넣은 줄은 둘 다 null) · `updatedAt`.
3. **쓰기는 없다**(계획서 0069의 정할 것 ⑥의 제안 그대로 — 줄이면 데이터가 지워지는 값이다). 답이 달라지면 따로 올린다.
4. 그 테이블이 파티션 단위로 지워지는지 줄 단위로 지워지는지는 싣지 않는다(표에 없는 사실이다 — API 설명에만 적는다). 마이그레이션 · 새 인덱스 없음.

## 계약 변경 · 서버 — xgs-api-v2
- [x] `RetentionPolicyController` · DTO `RetentionPolicy` · `RetentionPolicyList` · 스냅샷
- [x] `domain/retention`: `RetentionPolicy` · `RetentionPolicyQueryRepository` · `RetentionPolicyQueryService`
- [x] 테스트: `RetentionPolicyApiTest` · `RetentionPolicyQueryIT`
- [x] 완료 조건: Docker 빌드 + 통합 테스트 · 로컬 실제 DB에 붙여 확인

## 통합 검증 (상위 폴더)
- [x] 워크스페이스 `CLAUDE.md` · 로드맵 · 계획서 0069의 표

## 세션 로그
- 2026-12-17 워크스페이스 — 계획서 작성.
- 2026-12-17 xgs-api-v2 — PR #94 머지(시그니처와 구현을 한 PR로 — 읽기 하나).
  - 확인한 것: Docker(JDK 25) 빌드 + 통합 테스트 통과(`RetentionPolicyQueryIT` 2 · `RetentionPolicyApiTest` 3 · `ContractConformanceTest` 2 · 실패 0). 로컬 실제 DB + 관리자 API: 열한 줄이 DB와 같음(순서 · 일수 · 하한 · 남기는 곳) · 세션 없음 401 · 오류 로그 0.
  - 확인하지 못한 것: GitHub Actions(조직 설정) · 관리자가 고친 줄의 로그인 ID는 통합 테스트로만(로컬 DB에는 고친 줄이 없다) · `CONFIG_READ` 없는 계정의 403은 테스트로만.
  - 남은 것: 쓰기는 계획서 0069의 정할 것 ⑥.
