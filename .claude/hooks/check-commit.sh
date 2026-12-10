#!/usr/bin/env bash
# {{COMPANY}} 커밋 메시지 검사 장치 — Claude가 명령을 실행하기 직전에 돈다. 위반이면 막는다(종료 코드 2).
# 규칙:
#   {type}: [{멤버}] {요약}
#   ^(feat|fix|refactor|docs|test|chore|style): \[<내 영문 이름>\] .{1,72}$
# 맥(bash) · 윈도(Git Bash) 공통. 외부 도구(jq·python) 없이 동작한다.

input=$(cat)

# 강제 덮어쓰기는 막는다
if printf '%s' "$input" | grep -qE 'git[^|;&]* push[^|;&]*(--force|-f( |\\|"|$))'; then
  echo "[{{COMPANY}}] 강제로 덮어쓰는 push는 막혀 있습니다." >&2
  exit 2
fi

# git commit 이 아니면 통과
printf '%s' "$input" | grep -qE 'git[^|;&]* commit' || exit 0

if printf '%s' "$input" | grep -qE -- '--amend|--no-verify'; then
  echo "[{{COMPANY}}] 이미 올린 커밋 고치기(--amend)와 검사 건너뛰기(--no-verify)는 막혀 있습니다." >&2
  exit 2
fi

# 내 영문 이름 (Private/*/config.json 의 name)
root="${CLAUDE_PROJECT_DIR:-.}"
name=""
for f in "$root"/Private/*/config.json; do
  [ -f "$f" ] || continue
  name=$(grep -oE '"name"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]+"' "$f" | head -1 | sed -E 's/.*"([A-Za-z0-9_-]+)"$/\1/')
  [ -n "$name" ] && break
done
if [ -z "$name" ]; then
  echo "[{{COMPANY}}] 이름표(Private/<이름>/config.json)가 없습니다. 온보딩을 먼저 하세요." >&2
  exit 2
fi

# 메시지 꺼내기: git commit -m "<메시지>" 한 줄 형식만 허용
msg=$(printf '%s' "$input" | sed -nE 's/.*-m \\"([^\\]*)\\".*/\1/p' | head -1)
rule='^(feat|fix|refactor|docs|test|chore|style): \['"$name"'\] .{1,72}$'

# 한글을 바이트가 아니라 글자로 세는 로케일을 고른다 (맥·윈도 Git Bash·리눅스마다 이름이 다름)
for loc in C.UTF-8 en_US.UTF-8 ko_KR.UTF-8 UTF-8; do
  if printf '가' | LC_ALL=$loc grep -qE '^.$' 2>/dev/null; then export LC_ALL=$loc; break; fi
done
if [ -z "$msg" ] || ! printf '%s' "$msg" | grep -qE "$rule"; then
  echo "[{{COMPANY}}] 커밋 메시지가 규칙에 맞지 않습니다." >&2
  echo "  받은 메시지: ${msg:-(꺼내지 못함. git commit -m \"...\" 한 줄로 쓰세요)}" >&2
  echo "  규칙: $rule" >&2
  echo "  예:   docs: [$name] 11월 30일 주간회의록 추가" >&2
  exit 2
fi

exit 0
