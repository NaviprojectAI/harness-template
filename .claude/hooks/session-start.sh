#!/usr/bin/env bash
# {{COMPANY}} 시작 장치 — Claude Code를 켤 때 {{COMPANY}}를 최신으로 받고,
# Projects/INDEX.json 의 프로젝트를 안 받았으면 처음 받고, 받았으면 최신으로 받는다.
# 맥(bash) · 윈도(Git Bash) 공통.

# 루트는 이 스크립트 자기 위치(.claude/hooks/)에서 찾는다. 프로젝트 폴더에서 열려도 회사 루트를 잡기 위해서다.
root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." 2>/dev/null && pwd)"
[ -d "$root/.claude" ] || root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
cd "$root" 2>/dev/null || exit 0

# 시작 중에는 아무도 입력할 수 없으므로 git이 로그인·암호를 묻지 않고 바로 실패하게 한다.
export GIT_TERMINAL_PROMPT=0

# 사용자가 ssh 설정(GIT_SSH_COMMAND, GIT_SSH, core.sshCommand)을 이미 했으면 건드리지 않는다.
# 설정이 없을 때만 암호를 묻지 않고 바로 실패하는 ssh 옵션을 그 호출에만 붙인다.
# $1 = 폴더(없으면 전역 설정을 본다)
need_ssh_opts() {
  [ -z "${GIT_SSH_COMMAND:-}" ] && [ -z "${GIT_SSH:-}" ] || return 1
  if [ -n "$1" ]; then
    [ -z "$(git -C "$1" config --get core.sshCommand 2>/dev/null)" ] || return 1
  else
    [ -z "$(git config --global --get core.sshCommand 2>/dev/null)" ] || return 1
  fi
  return 0
}
SSH_OPTS="ssh -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new"

# 폴더 하나를 최신으로 받는다. $1=폴더, $2=표시 이름
sync_pull() {
  if [ ! -e "$1/.git" ]; then
    echo "- $2: 저장소가 아니라 건너뜀"
    return
  fi
  if ! git -C "$1" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
    echo "- $2: 원격 저장소가 아직 연결되지 않아 건너뜀"
    return
  fi
  # git 메시지는 로케일에 따라 바뀌므로 이 호출에만 LC_ALL=C를 붙인다. 원인 판정을 위해 stderr를 받아 둔다.
  if need_ssh_opts "$1"; then
    err=$(LC_ALL=C GIT_SSH_COMMAND="$SSH_OPTS" git -C "$1" pull --ff-only -q 2>&1 >/dev/null); rc=$?
  else
    err=$(LC_ALL=C git -C "$1" pull --ff-only -q 2>&1 >/dev/null); rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    echo "- $2: 받기 완료"
    return
  fi
  if printf '%s' "$err" | grep -qiE 'Permission denied \(publickey|Could not read from remote|Authentication|timed out|resolve host|does not appear to be a git repository|unable to access'; then
    echo "- $2: 받기 실패 (로그인이나 인터넷 연결을 확인하세요)"
  elif printf '%s' "$err" | grep -qiE 'would be overwritten|local changes'; then
    echo "- $2: 받기 실패 (내가 고치던 파일과 겹쳤을 수 있음. '올려 줘'로 먼저 올리세요)"
  else
    # 상태로 판정: 내 커밋과 원격 커밋이 둘 다 있으면 갈라진 것이다.
    counts=$(git -C "$1" rev-list --left-right --count 'HEAD...@{u}' 2>/dev/null)
    ahead="${counts%%[[:space:]]*}"; behind="${counts##*[[:space:]]}"
    if { [ "${ahead:-0}" -gt 0 ] && [ "${behind:-0}" -gt 0 ]; } 2>/dev/null \
       || printf '%s' "$err" | grep -qiE 'Not possible to fast-forward|diverging'; then
      echo "- $2: 받기 실패 (내 커밋과 남의 커밋이 갈라짐. '받아 와' 하면 합쳐서 받습니다)"
    else
      first=$(printf '%s' "$err" | sed -n '1p')
      echo "- $2: 받기 실패 (원인: ${first:-알 수 없음})"
    fi
  fi
}

# 저장소 주소를 비교용으로 다듬는다 (env-check.sh 8절과 같게 유지할 것).
# 스킴(https:// ssh:// 등)·사용자@·:포트를 떼고, host:path 는 host/path 로, 끝의 / 와 .git 을 떼고 소문자로 만든다.
norm_url() {
  local u
  case "$1" in
    *://*) u=$(printf '%s' "$1" | sed -E 's#^[A-Za-z+]+://##; s#^[^@/]+@##; s#^([^/:]+):[0-9]+/#\1/#') ;;
    *) u=$(printf '%s' "$1" | sed -E 's#^([^@/]+@)?([^/:]+):#\2/#') ;;
  esac
  printf '%s' "$u" | sed -E 's#/+$##; s#\.git$##' | tr 'A-Z' 'a-z'
}

echo "[{{COMPANY}}] 최신 자료 받기"
sync_pull "." "{{COMPANY}}"

# 쉬는 중인 Task(앞 10줄에 status: paused)가 있으면 한 줄 안내한다 (INDEX.json 이 없어도 찍히도록 이 자리에 둔다)
# 한 단계 아래만 보는 글롭이라 Tasks/Archive/ 는 빠진다. 파일은 바꾸지 않는다.
task_count=0
for f in Private/*/Tasks/*.md; do
  [ -f "$f" ] || continue
  if sed -n '1,10p' "$f" 2>/dev/null | grep -q '^status: paused'; then
    task_count=$((task_count + 1))
  fi
done
if [ "$task_count" -gt 0 ]; then
  echo "이어 할 일(Task)이 ${task_count}개 있습니다. '세션 시작'이라고 하면 골라서 이어 갑니다."
fi

# Projects/INDEX.json 의 프로젝트: 안 받았으면 처음 받기(clone), 받았으면 최신 받기(pull)
# jq 없이 읽는다: 줄바꿈을 없애고 }마다 끊어 항목 단위로 repo와 clone_path를 따로 찾는다.
# (키 순서·줄바꿈·공백·한 줄 JSON은 상관없다. 항목 안에 중첩 객체나 } 든 문자열이 없을 때만 맞다. env-check.sh 8절과 같게 유지할 것)
[ -f Projects/INDEX.json ] || exit 0
tr '\r\n' '  ' < Projects/INDEX.json | tr '}' '\n' \
  | while IFS= read -r chunk || [ -n "$chunk" ]; do
      path=$(printf '%s' "$chunk" | sed -nE 's/.*"clone_path"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p')
      [ -n "$path" ] || continue
      repo=$(printf '%s' "$chunk" | sed -nE 's/.*"repo"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p')
      n=$(basename "$path")
      # Projects/<이름> 꼴만 허용한다: 바로 아래 한 단계, 이름은 영문·숫자·._- 만, 점으로 시작하면 안 된다.
      rel="${path#Projects/}"
      case "$path" in
        Projects/*) ;;
        *) rel="" ;;
      esac
      case "$rel" in
        ""|.*|*[!A-Za-z0-9._-]*)
          echo "- $n: 위치가 Projects/<이름> 꼴이 아니라 건너뜀"; continue ;;
      esac
      if [ -e "$path/.git" ]; then
        if [ -n "$repo" ]; then
          origin=$(git -C "$path" remote get-url origin 2>/dev/null)
          if [ "$(norm_url "$origin")" != "$(norm_url "$repo")" ]; then
            echo "- $n: 받은 저장소 주소가 목록과 달라 건너뜀"
            continue
          fi
        fi
        sync_pull "$path" "$n"
      elif [ -e "$path" ] && { [ ! -d "$path" ] || [ -n "$(ls -A "$path" 2>/dev/null)" ]; }; then
        echo "- $n: 폴더는 있지만 저장소가 아니라 건너뜀(폴더를 비우거나 옮기세요)"
      elif [ -n "$repo" ]; then
        if need_ssh_opts ""; then
          GIT_SSH_COMMAND="$SSH_OPTS" git clone -q -- "$repo" "$path" 2>/dev/null; rc=$?
        else
          git clone -q -- "$repo" "$path" 2>/dev/null; rc=$?
        fi
        if [ "$rc" -eq 0 ]; then
          echo "- $n: 처음 받기 완료 ($path)"
        else
          echo "- $n: 처음 받기 실패 (저장소 주소나 로그인을 확인하세요)"
        fi
      else
        echo "- $n: 저장소 주소를 못 읽어 건너뜀"
      fi
    done

exit 0
