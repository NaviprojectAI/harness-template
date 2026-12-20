#!/usr/bin/env bash
# {{COMPANY}} 시작 장치 — Claude Code를 켤 때 {{COMPANY}}를 최신으로 받고,
# Projects/INDEX.json 의 프로젝트를 안 받았으면 처음 받고, 받았으면 최신으로 받는다.
# 맥(bash) · 윈도(Git Bash) 공통.

root="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null)}"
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
  if need_ssh_opts "$1"; then
    GIT_SSH_COMMAND="$SSH_OPTS" git -C "$1" pull --ff-only -q 2>/dev/null; rc=$?
  else
    git -C "$1" pull --ff-only -q 2>/dev/null; rc=$?
  fi
  if [ "$rc" -eq 0 ]; then
    echo "- $2: 받기 완료"
  else
    echo "- $2: 받기 실패 (내가 고치던 파일과 겹쳤을 수 있음. '올려 줘'로 먼저 올리세요)"
  fi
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
# jq 없이 읽는다: 항목마다 "repo" 다음에 "clone_path"가 온다.
[ -f Projects/INDEX.json ] || exit 0
grep -oE '"(repo|clone_path)"[[:space:]]*:[[:space:]]*"[^"]*"' Projects/INDEX.json \
  | sed -E 's/^"([a-z_]+)"[[:space:]]*:[[:space:]]*"(.*)"$/\1 \2/' \
  | while read -r key val; do
      if [ "$key" = "repo" ]; then repo="$val"; continue; fi
      path="$val"
      n=$(basename "$path")
      # Projects/<이름> 꼴만 허용한다: 바로 아래 한 단계, 이름은 영문·숫자·._- 만, 점으로 시작하면 안 된다.
      rel="${path#Projects/}"
      case "$path" in
        Projects/*) ;;
        *) rel="" ;;
      esac
      case "$rel" in
        ""|.*|*[!A-Za-z0-9._-]*)
          echo "- $n: 위치가 Projects/<이름> 꼴이 아니라 건너뜀"; repo=""; continue ;;
      esac
      if [ -e "$path/.git" ]; then
        sync_pull "$path" "$n"
      elif [ -n "${repo:-}" ]; then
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
      fi
      repo=""
    done

exit 0
