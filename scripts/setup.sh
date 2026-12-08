#!/usr/bin/env bash
# 구현 레포를 이 폴더 아래에 clone(이미 있으면 fetch + fast-forward). 상위 폴더는 이 폴더들을 .gitignore 한다.
set -euo pipefail
cd "$(dirname "$0")/.."
while read -r name url; do
  [[ -z "$name" || "$name" == \#* ]] && continue
  if [ -d "$name/.git" ]; then
    # 커밋이 아직 없는 레포(초기 상태)는 pull 할 것이 없다
    if git -C "$name" rev-parse --verify -q HEAD >/dev/null; then
      echo "== $name: pull"; git -C "$name" pull --ff-only
    else
      echo "== $name: 커밋 없음 — 건너뜀"
    fi
  else
    echo "== $name: clone"; git clone "$url" "$name"
  fi
done < repos.txt
echo "ok — 다음: cd xgs-api-v2 && cp .env.example .env && docker compose up -d && docker compose run --rm migrate"
