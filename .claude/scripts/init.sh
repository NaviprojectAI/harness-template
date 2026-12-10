#!/usr/bin/env bash
# 회사 이름 넣기 도구 — 저장소 안의 자리표시 문구를 내 회사 이름으로 한 번에 바꾼다.
# 쓰는 법: bash .claude/scripts/init.sh "회사명"
# 맥(bash) · 윈도(Git Bash) 공통. sed -i를 쓰지 않고, 임시 파일에 쓴 뒤 덮어쓴다.

name="$1"
if [ -z "$name" ]; then
  echo "회사 이름을 함께 적어 주세요. 예: bash .claude/scripts/init.sh \"우리회사\"" >&2
  exit 1
fi

root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
[ -n "$root" ] || root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root" || exit 1

# 자리표시 문구. 이 파일 자신이 바뀌지 않도록 두 조각으로 나눠 만든다.
ph="{{""COMPANY""}}"
shopt -u patsub_replacement 2>/dev/null

tmp="$(mktemp 2>/dev/null || echo "$root/.init-tmp.$$")"
count=0
echo "회사 이름을 '$name'(으)로 바꿉니다."

# 맨 위의 Private/(내 개인 폴더)와 Projects/ 안의 클론, .git은 건드리지 않는다.
files=$(find . -path ./.git -prune -o -path ./Private -prune -o -path './Projects/*' -prune -o -type f -print \
  | while IFS= read -r p; do grep -qF -- "$ph" "$p" 2>/dev/null && echo "$p"; done)
while IFS= read -r f; do
  [ -n "$f" ] || continue
  n=$(grep -cF -- "$ph" "$f")
  : > "$tmp"
  while IFS= read -r line || [ -n "$line" ]; do
    printf '%s\n' "${line//"$ph"/$name}" >> "$tmp"
  done < "$f"
  cat "$tmp" > "$f"
  echo "- ${f#./}: ${n}줄 바꿈"
  count=$((count + 1))
done <<< "$files"
rm -f "$tmp"

if [ "$count" -eq 0 ]; then
  echo "바꿀 곳이 없습니다. 이미 회사 이름이 들어가 있을 수 있습니다."
else
  echo "완료: ${count}개 파일"
fi
exit 0
