# xgs-v2 workspace

X-SOLUTION V2(게임 애그리게이터 게이트웨이)의 **상위 워크스페이스**. 문서만 두는 폴더이며, 구현 레포 둘은 이 폴더 아래에 독립 git으로 둔다.

```
workspace/
├── CLAUDE.md                 ← 전체 그림 · 레포 관계 · 공통 규칙 · 실행 위치
├── .claude/settings.json     ← 워크스페이스 세션의 권한 허용 목록
├── docs/
│   ├── plans/                ← 기능 단위 통합 계획서 (세션 간 인수인계 문서)
│   ├── reference/            ← 마스터플랜 · ERD · 레거시 API 분석 · 용어집
│   ├── api-contract.md       ← 계약(OpenAPI)의 위치와 변경 절차
│   └── github-projects.md    ← 이슈·PR 보드 운영
├── scripts/setup.sh          ← 구현 레포 clone / pull
├── repos.txt                 ← 구현 레포 목록
├── xgs-api-v2/               ← 독립 git — 백엔드 (게이트웨이 API + 관리자 API + 콜백 + 워커)
└── admin-frontend-v2/        ← 독립 git — 관리자 프론트
```

## 시작
```
./scripts/setup.sh                 # repos.txt의 레포를 clone (이미 있으면 pull)

cd xgs-api-v2
cp .env.example .env               # 5432/6379가 이미 쓰이면 XGS_PG_PORT · XGS_REDIS_PORT 변경
docker compose up -d               # PostgreSQL 16 + Redis 7
docker compose run --rm migrate    # Flyway 마이그레이션 (61 테이블)

cd ../admin-frontend-v2
pnpm install && cp .env.example .env.local && pnpm dev    # http://localhost:3000 (목 API · 데모 계정)
```

## Claude Code
```
claude                             # 여기서 열면 전체 그림 — 계획 · 스펙 변경 · 통합 검증
cd xgs-api-v2 && claude            # 레포에서 열면 그 레포 규칙 + 상위 규칙이 함께 로드
```

## 원칙
"계획은 통합, 구현은 개별." 레포마다 스택이 다르므로 세션도 레포 단위로 돌린다. 레포를 가로지르는 것은 계약과 계획서뿐이다.

이 폴더는 `xgsolution/workspace-v2` 레포다. `.gitignore`가 구현 레포 둘을 제외하므로 여기서의 커밋에는 문서와 설정만 들어간다.
