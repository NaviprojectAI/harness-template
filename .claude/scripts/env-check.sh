#!/usr/bin/env bash
# 환경 점검 도구 — 이 컴퓨터에서 하네스가 돌 준비가 됐는지 한 줄씩 알려 준다.
# 쓰는 법: bash "${CLAUDE_PROJECT_DIR}/.claude/scripts/env-check.sh"   (어느 폴더에서 돌려도 이 파일 위치로 저장소 맨 위를 잡는다. 끝 줄 "결과: 실패 N, 주의 N", FAIL이 있으면 종료 코드 1)
# 맥(bash 3.2) · 윈도(Git Bash) 공통. jq·python 없이, 파일을 바꾸지 않는다.

root="$(cd "$(dirname "$0")/../.." && pwd -P)"
cd "$root" || exit 1

fail=0
warn=0
ok()    { echo "OK $1"; }
warnl() { echo "WARN $1"; warn=$((warn + 1)); }
faill() { echo "FAIL $1"; fail=$((fail + 1)); }

# 1. git, bash
if command -v git >/dev/null 2>&1 && [ -n "$BASH_VERSION" ]; then
  ok "git·bash: bash $BASH_VERSION"
else
  faill "git·bash: git이나 bash가 없음. 맥은 xcode-select --install, 윈도는 Git for Windows를 설치하세요"
fi

# 2. git 사용자
gname="$(git config user.name 2>/dev/null)"
gmail="$(git config user.email 2>/dev/null)"
if [ -n "$gname" ] && [ -n "$gmail" ]; then
  ok "git 사용자: $gname"
else
  faill "git 사용자: 이름이나 메일이 비어 있음"
fi

# 3. 이름표
name=""
count=0
first=""
for f in Private/*/config.json; do
  [ -f "$f" ] || continue
  count=$((count + 1))
  [ -n "$first" ] || first="$f"
done
if [ "$count" -eq 0 ]; then
  faill "이름표: Private/<이름>/config.json이 없음 (온보딩이 필요함)"
else
  name="$(grep -oE '"name"[[:space:]]*:[[:space:]]*"[^"]*"' "$first" | head -1 | sed -E 's/^"name"[[:space:]]*:[[:space:]]*"(.*)"$/\1/')"
  case "$name" in
    ""|*[!A-Za-z0-9_-]*)
      faill "이름표: ${first}의 name이 비었거나 영문·숫자·_·-가 아님"
      name="" ;;
    *)
      if [ "$count" -gt 1 ]; then
        warnl "이름표: 이름표가 ${count}개임. 커밋 검사는 첫 파일($name)을 씀"
      else
        ok "이름표: $name"
      fi ;;
  esac
fi

# 4. 개인 지침 연결
if [ -z "$name" ]; then
  warnl "개인 지침 연결: 이름표가 없어 확인하지 못함"
elif [ -f CLAUDE.local.md ] && grep -qF "@Private/$name/CLAUDE.md" CLAUDE.local.md && [ -f "Private/$name/CLAUDE.md" ]; then
  ok "개인 지침 연결"
else
  warnl "개인 지침 연결: CLAUDE.local.md의 @Private/$name/CLAUDE.md 줄이나 그 파일이 없음 (온보딩 다시 실행)"
fi

# 5. 개인 설정 자리
if [ -f .claude/settings.local.json ]; then
  ok "개인 설정 자리"
else
  warnl "개인 설정 자리: .claude/settings.local.json이 없음 (온보딩 다시 실행)"
fi

# 6, 7. 올리지 않을 파일 보호, 원격 연결
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  warnl "올리지 않을 파일 보호: 저장소 아님"
  warnl "원격 연결: 저장소 아님"
else
  bad=""
  for p in "Private/${name:-_}/config.json" CLAUDE.local.md .claude/settings.local.json; do
    git check-ignore -q -- "$p" 2>/dev/null || bad="$bad $p"
  done
  if [ -z "$bad" ]; then
    ok "올리지 않을 파일 보호"
  else
    faill "올리지 않을 파일 보호: .gitignore에 빠짐:$bad (관리자가 고침)"
  fi
  if [ -n "$(git remote 2>/dev/null)" ] && git rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
    ok "원격 연결"
  else
    warnl "원격 연결: 원격 저장소나 upstream이 없음 (관리자에게 저장소 주소를 받아 연결)"
  fi
fi

# 8. 받은 프로젝트 (session-start.sh와 같은 읽기·경로·주소 비교 규칙. 한쪽을 고치면 다른 쪽도 같게 유지할 것)
# 경로 이름이 Projects/<이름> 꼴이면 0. 이름은 영문·숫자·._- 만, 점으로 시작하면 안 된다.
path_ok() {
  rel="${1#Projects/}"
  [ "$rel" != "$1" ] || return 1
  case "$rel" in
    ""|.*|*[!A-Za-z0-9._-]*) return 1 ;;
  esac
  return 0
}
# 저장소 주소를 비교용으로 다듬는다 (session-start.sh의 norm_url과 같게 유지할 것).
norm_url() {
  local u
  case "$1" in
    *://*) u=$(printf '%s' "$1" | sed -E 's#^[A-Za-z+]+://##; s#^[^@/]+@##; s#^([^/:]+):[0-9]+/#\1/#') ;;
    *) u=$(printf '%s' "$1" | sed -E 's#^([^@/]+@)?([^/:]+):#\2/#') ;;
  esac
  printf '%s' "$u" | sed -E 's#/+$##; s#\.git$##' | tr 'A-Z' 'a-z'
}
missing=""
badp=""
if [ -f Projects/INDEX.json ]; then
  # 항목 단위로 끊어 읽는다 (항목 안에 중첩 객체나 } 든 문자열이 없을 때만 맞다)
  chunks="$(tr '\r\n' '  ' < Projects/INDEX.json | tr '}' '\n')"
  while IFS= read -r chunk; do
    path="$(printf '%s' "$chunk" | sed -nE 's/.*"clone_path"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p')"
    [ -n "$path" ] || continue
    repo="$(printf '%s' "$chunk" | sed -nE 's/.*"repo"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p')"
    if ! path_ok "$path"; then
      badp="$badp$path:형식틀림 "
    elif [ -e "$path/.git" ]; then
      if [ -n "$repo" ]; then
        origin="$(git -C "$path" remote get-url origin 2>/dev/null)"
        [ "$(norm_url "$origin")" = "$(norm_url "$repo")" ] || badp="$badp${path#Projects/}:받은 주소가 목록과 다름 "
      fi
    elif [ -e "$path" ] && { [ ! -d "$path" ] || [ -n "$(ls -A "$path" 2>/dev/null)" ]; }; then
      badp="$badp${path#Projects/}:폴더만 있고 저장소가 아님 "
    else
      missing="$missing${path#Projects/} "
    fi
  done <<EOP
$chunks
EOP
fi
if [ -z "$missing$badp" ]; then
  ok "받은 프로젝트"
else
  [ -z "$missing" ] || warnl "받은 프로젝트: 아직 못 받음: $missing"
  [ -z "$badp" ] || warnl "받은 프로젝트: 확인 필요: $badp"
fi

# 9. 회사 이름. 검사 문구는 init.sh가 이 파일을 바꾸지 않도록 두 조각으로 만든다.
ph="{{""COMPANY""}}"
if [ -f CLAUDE.md ] && grep -qF -- "$ph" CLAUDE.md; then
  warnl "회사 이름: CLAUDE.md에 자리표시 문구가 남아 있음 (관리자가 init.sh로 한 번 바꿈)"
else
  ok "회사 이름"
fi

echo "결과: 실패 $fail, 주의 $warn"
[ "$fail" -eq 0 ]
