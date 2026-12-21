#!/usr/bin/env bash
# {{COMPANY}} 스킬 확인 도구 — 회사 공용, 프로젝트, 개인 세 층의 스킬을 한 번에 보여 준다.
# 세션을 시작할 때 자동으로 돌고(설정의 SessionStart), 디스패치 스킬도 이 스크립트를 부른다.
# 맥(bash) · 윈도(Git Bash) 공통. 외부 도구 없이 동작한다.

# 루트는 이 스크립트 자기 위치(.claude/scripts/)에서 찾는다. 프로젝트 폴더에서 열려도 회사 루트를 잡기 위해서다.
root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." 2>/dev/null && pwd)"
[ -d "$root/.claude" ] || root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
cd "$root" 2>/dev/null || exit 0

# SKILL.md 맨 위의 description 한 줄을 꺼낸다 (여러 줄로 쓴 경우 다음 줄)
desc() {
  awk '
    NR==1 && $0!="---" { exit }
    NR>1 && $0=="---" { exit }
    /^description:/ { v=$0; sub(/^description:[[:space:]]*/,"",v); if (v ~ /^[>|]?-?$/) { want=1; next } print v; exit }
    want && /^[[:space:]]+[^[:space:]]/ { sub(/^[[:space:]]+/,""); print; exit }
  ' "$1" | sed -E 's/^"(.*)"$/\1/'
}

# $1 = 층 이름, $2 = 스킬 폴더
show() {
  found=0
  for f in "$2"/*/SKILL.md; do
    [ -f "$f" ] || continue
    [ $found -eq 0 ] && echo "[$1] $2/"
    found=1
    echo "- $(basename "$(dirname "$f")"): $(desc "$f")"
  done
}

echo "[{{COMPANY}}] 쓸 수 있는 스킬 (회사 공용 → 프로젝트 → 개인). 실행은 dispatch 스킬로."
echo "저장소 맨 위: $root"
# Claude가 돌리는 Bash 명령에는 CLAUDE_PROJECT_DIR가 비어 있으므로, 세션 환경 파일에 한 번만 적어 둔다.
# 작은따옴표가 든 경로는 안전하게 쓸 수 없어 적지 않는다.
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  case "$root" in
    *\'*) ;;
    *)
      line="export CLAUDE_PROJECT_DIR='$root'"
      grep -qxF -- "$line" "$CLAUDE_ENV_FILE" 2>/dev/null || printf '%s\n' "$line" >> "$CLAUDE_ENV_FILE" ;;
  esac
fi
show "회사 공용" ".claude/skills"
for d in Projects/*/; do
  [ -d "$d.claude/skills" ] || continue
  n=$(basename "$d")
  show "프로젝트 $n" "Projects/$n/.claude/skills"
done
for c in Private/*/config.json; do
  [ -f "$c" ] || continue
  n=$(basename "$(dirname "$c")")
  show "개인 $n" "Private/$n/.claude/skills"
done
exit 0
