#!/usr/bin/env bash
# {{COMPANY}} 시작 장치 — Claude Code를 켤 때 {{COMPANY}}를 최신으로 받고,
# Projects/INDEX.json 의 프로젝트를 안 받았으면 처음 받고, 받았으면 최신으로 받는다.
# 맥(bash) · 윈도(Git Bash) 공통.

root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
cd "$root" 2>/dev/null || exit 0

echo "[{{COMPANY}}] 최신 자료 받기"
if git pull --ff-only -q 2>/dev/null; then
  echo "- {{COMPANY}}: 받기 완료"
else
  echo "- {{COMPANY}}: 받기 실패 (내가 고치던 파일과 겹쳤을 수 있음. '올려 줘'로 먼저 올리세요)"
fi

# Projects/INDEX.json 의 프로젝트: 안 받았으면 처음 받기(clone), 받았으면 최신 받기(pull)
# jq 없이 읽는다: 항목마다 "repo" 다음에 "clone_path"가 온다.
[ -f Projects/INDEX.json ] || exit 0
grep -oE '"(repo|clone_path)"[[:space:]]*:[[:space:]]*"[^"]*"' Projects/INDEX.json \
  | sed -E 's/^"([a-z_]+)"[[:space:]]*:[[:space:]]*"(.*)"$/\1 \2/' \
  | while read -r key val; do
      if [ "$key" = "repo" ]; then repo="$val"; continue; fi
      path="$val"
      n=$(basename "$path")
      case "$path" in Projects/*) ;; *) echo "- $n: 위치가 Projects/ 밖이라 건너뜀"; continue ;; esac
      if [ -e "$path/.git" ]; then
        if git -C "$path" pull --ff-only -q 2>/dev/null; then
          echo "- $n: 받기 완료"
        else
          echo "- $n: 받기 실패 (내가 고치던 파일과 겹쳤을 수 있음)"
        fi
      elif [ -n "${repo:-}" ]; then
        if git clone -q "$repo" "$path" 2>/dev/null; then
          echo "- $n: 처음 받기 완료 ($path)"
        else
          echo "- $n: 처음 받기 실패 (저장소 주소나 로그인을 확인하세요)"
        fi
      fi
      repo=""
    done

exit 0
