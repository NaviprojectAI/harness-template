#!/usr/bin/env bash
# {{COMPANY}} 청소 도구 — 저장소 안 Temp/ 와 OS 잡파일(.DS_Store, Thumbs.db)만 지운다.
# 인자 없음: 지울 목록만 보여 준다. --apply: 실제로 지운다. 30분 안에 바뀐 것은 남긴다.
# 맥(bash 3.2) · 윈도(Git Bash) 공통. 외부 도구 없이 동작한다.

apply=0
case "${1:-}" in
  "") ;;
  --apply) apply=1 ;;
  *) echo "사용법: bash .claude/scripts/cleanup.sh [--apply]" >&2; exit 2 ;;
esac
[ $# -le 1 ] || { echo "사용법: bash .claude/scripts/cleanup.sh [--apply]" >&2; exit 2; }

# 저장소 맨 위는 이 스크립트의 위치로 정한다. 지금 서 있는 폴더는 보지 않는다.
root="$(cd "$(dirname "$0")/../.." 2>/dev/null && pwd -P)" || { echo "저장소 루트를 찾지 못했습니다." >&2; exit 1; }
if [ ! -f "$root/.claude/scripts/cleanup.sh" ] || [ ! -f "$root/CLAUDE.md" ] || [ "$root" = "/" ] || [ "$root" = "$HOME" ]; then
  echo "하네스 저장소가 아닙니다. 아무것도 지우지 않았습니다." >&2
  exit 1
fi
# 다른 저장소에서 부른 것이면 멈춘다
if [ -n "${CLAUDE_PROJECT_DIR:-}" ]; then
  proj="$(cd "$CLAUDE_PROJECT_DIR" 2>/dev/null && pwd -P)"
  if [ "$proj" != "$root" ]; then
    echo "CLAUDE_PROJECT_DIR($CLAUDE_PROJECT_DIR)이 이 스크립트의 저장소와 다릅니다. 아무것도 지우지 않았습니다." >&2
    exit 1
  fi
fi

deleted=0
failed=0
kept=0

# 지우고 실제로 없어졌는지 확인한다. find는 링크를 따라가지 않으므로 링크는 링크만 지워진다.
# 0 = 지움, 1 = 못 지움
remove() {
  find "$1" -depth -delete 2>/dev/null
  [ ! -e "$1" ] && [ ! -L "$1" ]
}

report_remove() {
  if remove "$1"; then
    echo "지움 $2"
    deleted=$((deleted + 1))
  else
    echo "못 지움 $2"
    failed=$((failed + 1))
  fi
}

# 대상 1: Temp/ 바로 아래 항목. Temp 자체가 링크면 밖을 가리킬 수 있어 건너뛴다.
if [ -d "$root/Temp" ] && [ ! -L "$root/Temp" ]; then
  while IFS= read -r -d '' item; do
    rel="Temp/${item##*/}"
    if [ -n "$(find "$item" -mmin -30 2>/dev/null | head -1)" ]; then
      echo "남김 $rel (30분 안에 바뀜)"
      kept=$((kept + 1))
    elif [ "$apply" = 1 ]; then
      report_remove "$item" "$rel"
    else
      echo "지울 것 $rel"
      deleted=$((deleted + 1))
    fi
  done < <(find "$root/Temp" -mindepth 1 -maxdepth 1 -print0 2>/dev/null)
fi

# 대상 2: 잡파일. .git, node_modules, Private, Projects 클론, Temp(위에서 처리)는 들어가지 않는다.
# 루트 경로에 특수문자가 있어도 패턴으로 읽히지 않게 루트 안에서 상대 경로로 찾는다.
while IFS= read -r -d '' f; do
  rel="${f#./}"
  if [ "$apply" = 1 ]; then
    report_remove "$root/$rel" "$rel"
  else
    echo "지울 것 $rel"
    deleted=$((deleted + 1))
  fi
done < <(cd "$root" && find . \( -name .git -o -name node_modules -o -iname Private -o -iname Temp -o -ipath './Projects/*' \) -prune \
  -o -type f \( -name .DS_Store -o -name Thumbs.db \) -print0 2>/dev/null)

if [ "$apply" = 1 ]; then
  echo "결과: 지움 $deleted, 못 지움 $failed, 남김 $kept"
  [ "$failed" = 0 ] || exit 1
else
  echo "결과: 지울 것 $deleted, 남김 $kept"
fi
exit 0
