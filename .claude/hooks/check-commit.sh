#!/usr/bin/env bash
# {{COMPANY}} 커밋 메시지 검사 장치 — Claude가 명령을 실행하기 직전에 돈다. 위반이면 막는다(종료 코드 2).
# 규칙:
#   {type}: [{멤버}] {요약}
#   ^(feat|fix|refactor|docs|test|chore|style): \[<내 영문 이름>\] .{1,72}$
# 실수를 막는 장치이지 보안 장벽이 아니다. sh -c, eval 처럼 일부러 돌아가는 길은 대상이 아니다.
# 맥(bash 3.2) · 윈도(Git Bash) 공통. 외부 도구(jq·python·perl) 없이 동작한다.

input=$(cat)

# 입력은 JSON이다. tool_input.command 값만 꺼내서 \" \n \\ 같은 이스케이프를 푼다.
cmdraw=$(printf '%s' "$input" | grep -oE '"command"[[:space:]]*:[[:space:]]*"(\\.|[^"\\])*"' | head -1)
[ -n "$cmdraw" ] || exit 0
ph=$(printf '\001')
nl=$(printf '\002')
mk=$(printf '\003')
tab=$(printf '\t')
cmd=$(printf '%s' "$cmdraw" \
  | sed -E -e 's/^"command"[[:space:]]*:[[:space:]]*"//' -e 's/"$//' \
  | sed -e 's/\\\\/'"$ph"'/g' -e 's/\\"/"/g' -e 's/\\n/\
/g' -e 's/\\t/'"$tab"'/g' -e 's/\\r//g' -e 's/\\\//\//g' -e 's/'"$ph"'/\\/g')

# git 이 아예 없는 명령은 바로 통과
case "$cmd" in *git*) ;; *) exit 0 ;; esac

# 한글을 바이트가 아니라 글자로 세는 로케일을 고른다 (맥·윈도 Git Bash·리눅스마다 이름이 다름)
for loc in C.UTF-8 en_US.UTF-8 ko_KR.UTF-8 UTF-8; do
  if printf '가' | LC_ALL=$loc grep -qE '^.$' 2>/dev/null; then export LC_ALL=$loc; break; fi
done

# 줄 끝 \ 이어쓰기는 한 줄로 붙인다
cmdj=$(printf '%s' "$cmd" | tr '\n' '\002' | sed -e "s/\\\\${nl}/ /g" | tr '\002' '\n')

# heredoc 본문 줄은 명령으로 보지 않는다. 다만 heredoc 시작 줄 끝에 본문 첫 줄(제목 후보)을 붙여 둔다.
q="'"
lt='<<'
sp='[;|&(`]'
re_hd='(^|[^<])<<(-?)[[:space:]]*\\?['"$q"'"]?([A-Za-z_][A-Za-z_0-9-]*)'
if [[ $cmdj != *"$lt"* ]]; then
  eff="$cmdj"$'\n'
else
eff=$(
  hd=""; dash=""; first=0; held=""; have=0
  while IFS= read -r line; do
    if [ -n "$hd" ]; then
      [ "$first" = 0 ] && [ -z "$dash" ] && [ "$line" != "$hd" ] && continue
      l="$line"
      [ -n "$dash" ] && l="${l#"${l%%[!$tab]*}"}"
      if [ "$l" = "$hd" ]; then
        hd=""; first=0
      elif [ "$first" = 1 ]; then
        title="${line//$sp/_}"
        held="$held$mk$title"; first=0
      fi
      continue
    fi
    [ "$have" = 1 ] && printf '%s\n' "$held"
    held="$line"; have=1
    if [[ $line == *"$lt"* && $line =~ $re_hd ]]; then hd="${BASH_REMATCH[3]}"; dash="${BASH_REMATCH[2]}"; first=1; fi
  done <<< "$cmdj"
  [ "$have" = 1 ] && printf '%s\n' "$held"
  # 끝나도 heredoc이 열려 있으면 오인한 것이다. 알리고(종료 3) 아래에서 heredoc 처리 없이 다시 본다.
  [ -z "$hd" ] || exit 3
)
if [ $? -eq 3 ]; then eff="$cmdj"$'\n'; fi
fi

# 명령을 ; | & ( ` 와 줄바꿈에서 잘라 조각으로 본다.
# 조각 맨 앞이 (then/do/command 같은 셸 말이나 NAME=값 뒤에) git 일 때만 git 명령으로 본다.
segs=$(printf '%s\n' "$eff" | sed -e 's/[;|&(`]/\
/g')

val='("[^"]*"|'"$q"'[^'"$q"']*'"$q"'|[^[:space:]]+)'
val0='("[^"]*"|'"$q"'[^'"$q"']*'"$q"'|[^[:space:]]*)'
pre='((then|do|else|elif|if|while|until|time|command|exec|nohup|env|!|\{)|[A-Za-z_][A-Za-z_0-9]*='"$val0"')[[:space:]]+'
gitpre='^[[:space:]]*('"$pre"')*git([[:space:]]+(-[Cc][[:space:]]+'"$val"'|--(git-dir|work-tree|namespace)[[:space:]]+'"$val"'|-[^[:space:]]+))*[[:space:]]+'
re_commit="${gitpre}commit([[:space:]]|\$)"
re_push="${gitpre}push([[:space:]]|\$)"
re_reset="${gitpre}reset([[:space:]]|\$)"
# push: 강제(--force*, -f, -fu), 지우기(--delete, -d, :브랜치), 통째 덮기(--mirror), 검사 건너뛰기, +브랜치
re_push_bad='(^|[[:space:]])(--for[a-z-]*|--no-v[a-z-]*|--mir[a-z]*|--del[a-z]*|--pru[a-z]*|-[A-Za-z]*[fd][A-Za-z]*([[:space:]]|$)|["'"$q"']?[+:][^[:space:]])'
# commit: 이미 올린 커밋 고치기(--amend, --amen), 검사 건너뛰기(--no-verify, -n)
re_opt_bad='(^|[[:space:]])(--am[a-z]*|--no-v[a-z-]*|-[A-Za-z]*n[A-Za-z]*)([[:space:]=]|$)'
re_m='(^|[[:space:]])(-[A-Za-z]*m|--message)([[:space:]]*=?[[:space:]]*)(.*)$'

# 따옴표 안의 글은 명령도 옵션도 아니다. 따옴표 짝은 왼쪽부터 맞춰 지우고, 남는 따옴표가 있으면 열린 채다.
bal1='s/\\.//g'
bal2='s/"[^"]*"|'"$q"'[^'"$q"']*'"$q"'//g'
sep='[;|&(`'"$nl"']'
re_hdm='^"\$\([[:space:]]*cat[[:space:]]+<<'

# $1 위치 앞에서 따옴표가 열린 채인가 (조각이 따옴표 안 글자 한가운데서 시작했나)
in_quote() {
  local pre
  case "$eff" in *\"*|*"$q"*) ;; *) return 1 ;; esac
  pre=$(printf '%s' "${eff:0:$1}" | tr '\n' '\002' | sed -E -e "$bal1" -e "$bal2")
  case "$pre" in *\"*|*"$q"*) return 0 ;; esac
  return 1
}

msgs=()
nmsg=0
cands=$(printf '%s\n' "$segs" | grep -an 'git' | grep -aE 'commit|push|reset')
while IFS= read -r row; do
  [ -n "$row" ] || continue
  lineno="${row%%:*}"
  seg="${row#*:}"
  len=${#seg}
  if [ "$lineno" -le 1 ]; then
    start=0
  else
    start=$(printf '%s\n' "$segs" | head -n $((lineno - 1)) | wc -m)
    start=$((start + 0))
  fi

  kind=""
  if [[ $seg =~ $re_commit ]]; then kind=commit; m0="${BASH_REMATCH[0]}"
  elif [[ $seg =~ $re_push ]]; then kind=push; m0="${BASH_REMATCH[0]}"
  elif [[ $seg =~ $re_reset ]]; then kind=reset; m0="${BASH_REMATCH[0]}"
  fi
  [ -n "$kind" ] || continue
  # 따옴표 안에 적힌 "git ..." 글자는 명령이 아니다
  if in_quote "$start"; then continue; fi
  sa="${seg:${#m0}}"

  if [ "$kind" = commit ]; then
    tailtxt=$(printf '%s' "${eff:$((start + len)):4000}" | tr '\n' '\002')
    # 옵션 검사: 이 명령이 끝나는 곳(따옴표 밖 ; | & ( 줄바꿈)까지, 따옴표 밖만
    stripped=$(printf '%s' "$sa$tailtxt" | sed -E -e "$bal1" -e "$bal2")
    stripped="${stripped%%$sep*}"
    if [[ $stripped =~ $re_opt_bad ]]; then
      echo "[{{COMPANY}}] 이미 올린 커밋 고치기(--amend)와 검사 건너뛰기(--no-verify)는 막혀 있습니다." >&2
      exit 2
    fi
    # 메시지: 이 조각 안에서 시작하는 첫 -m / -am / --message 의 값 (값은 다음 조각으로 이어질 수 있다)
    msg=""
    if [[ $sa =~ $re_m ]]; then
      text="${BASH_REMATCH[4]}$tailtxt"
      first="${text:0:1}"
      if [ "$first" = '"' ]; then
        if [[ $text == '"$('* ]]; then
          # -m "$(cat <<'EOF' ... )" : 표지가 같은 줄에 있고 "$(cat <<" 꼴일 때만 heredoc 본문 첫 줄이 제목
          if [[ $text =~ $re_hdm && $text == *"$mk"* ]]; then
            t="${text#*"$mk"}"
            msg="${t%%"$nl"*}"
          fi
        else
          v="${text#\"}"
          msg="${v%%\"*}"
          msg="${msg%%"$nl"*}"
        fi
      elif [ "$first" = "$q" ]; then
        v="${text#$q}"
        msg="${v%%$q*}"
        msg="${msg%%"$nl"*}"
      fi
    fi
    msgs[$nmsg]="$msg"
    nmsg=$((nmsg + 1))

  elif [ "$kind" = push ]; then
    if [[ $sa =~ $re_push_bad ]]; then
      echo "[{{COMPANY}}] 강제 push, 브랜치 지우기, 검사 건너뛰기 push는 막혀 있습니다." >&2
      exit 2
    fi

  else
    if [[ $sa =~ (^|[[:space:]])--ha ]]; then
      echo "[{{COMPANY}}] git reset --hard 는 막혀 있습니다." >&2
      exit 2
    fi
  fi
done <<< "$cands"

# git commit 이 없으면 통과
[ "$nmsg" -gt 0 ] || exit 0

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

rule='^(feat|fix|refactor|docs|test|chore|style): \['"$name"'\] .{1,72}$'

# 커밋마다 제목을 검사한다 (앞뒤 공백은 뺀다)
i=0
while [ "$i" -lt "$nmsg" ]; do
  msg="${msgs[$i]}"
  msg="${msg#"${msg%%[![:space:]]*}"}"
  msg="${msg%"${msg##*[![:space:]]}"}"
  if [ -z "$msg" ] || ! printf '%s' "$msg" | grep -qE "$rule"; then
    echo "[{{COMPANY}}] 커밋 메시지가 규칙에 맞지 않습니다." >&2
    echo "  받은 메시지: ${msg:-(꺼내지 못함. git commit -m \"...\" 꼴로 쓰세요)}" >&2
    echo "  규칙: $rule" >&2
    echo "  예:   docs: [$name] 11월 30일 주간회의록 추가" >&2
    echo "  자세한 규칙: .claude/skills/git/SKILL.md" >&2
    exit 2
  fi
  i=$((i + 1))
done

exit 0
