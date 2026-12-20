#!/usr/bin/env bash
# 회사 이름 넣기 도구 — 저장소 안의 자리표시 문구를 내 회사 이름으로 한 번에 바꾼다.
# 쓰는 법: bash .claude/scripts/init.sh "회사명"
# 맥(bash 3.2) · 윈도(Git Bash) 공통. sed -i를 쓰지 않고, 임시 파일에 쓴 뒤 덮어쓴다.
# 어느 폴더에서 돌려도 이 파일 위치로 저장소 맨 위를 잡는다. 그 저장소가 아닌 곳은 건드리지 않는다.

name="$1"
if [ -z "$name" ]; then
  echo "회사 이름을 함께 적어 주세요. 예: bash .claude/scripts/init.sh \"우리회사\"" >&2
  exit 1
fi
case "$name" in
  *$'\n'*|*$'\r'*)
    echo "회사 이름에는 줄바꿈을 넣을 수 없습니다. 한 줄로 적어 주세요." >&2
    exit 1 ;;
esac
# 이름은 셸 스크립트의 큰따옴표 문자열 안으로 들어간다. " ` $ \ 가 있으면 문법 오류나 명령 실행이 되므로 막는다.
case "$name" in
  *'"'*|*'`'*|*'$'*|*'\'*)
    echo "회사 이름에는 큰따옴표(\"), 백틱(\`), 달러($), 역슬래시(\\)를 넣을 수 없습니다. 이 글자를 빼고 다시 적어 주세요." >&2
    exit 1 ;;
esac
# 글자 수는 한글을 글자로 세는 로케일에서 센다 (맥·윈도 Git Bash·리눅스마다 이름이 다름)
# 로케일은 이 셈에만 쓴다. 전체에 걸면 UTF-8이 아닌 파일에서 자리표시를 못 찾는다.
utf=""
for loc in C.UTF-8 en_US.UTF-8 ko_KR.UTF-8 UTF-8; do
  if printf '가' | LC_ALL=$loc grep -qE '^.$' 2>/dev/null; then utf=$loc; break; fi
done
if [ -n "$utf" ]; then len=$(LC_ALL=$utf; printf '%s' "${#name}"); else len=${#name}; fi
if [ "$len" -gt 40 ]; then
  echo "회사 이름이 너무 깁니다(${len}자). 40자 안으로 적어 주세요." >&2
  exit 1
fi

# 저장소 맨 위 = 이 스크립트 위치에서 두 단계 위. 지금 폴더와 환경변수는 보지 않는다.
root="$(cd "$(dirname "$0")/../.." 2>/dev/null && pwd -P)"
if [ -z "$root" ] || [ "$root" = "/" ] || [ "$root" = "$(cd "$HOME" 2>/dev/null && pwd -P)" ]; then
  echo "저장소 맨 위를 찾지 못했습니다(찾은 곳: '$root'). 아무것도 바꾸지 않았습니다." >&2
  exit 1
fi
if [ ! -f "$root/.claude/scripts/init.sh" ] || [ ! -f "$root/CLAUDE.md" ]; then
  echo "'$root'는 하네스 저장소 맨 위가 아닙니다(.claude/scripts/init.sh 또는 CLAUDE.md가 없음). 아무것도 바꾸지 않았습니다." >&2
  exit 1
fi
if ! command -v git >/dev/null 2>&1; then
  echo "git이 설치돼 있지 않아 멈춥니다. 아무것도 바꾸지 않았습니다." >&2
  exit 1
fi
top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)"
[ -n "$top" ] && top="$(cd "$top" 2>/dev/null && pwd -P)"
if [ "$top" != "$root" ]; then
  echo "'$root'는 자기 git 저장소가 아닙니다(.git이 없거나 다른 저장소 안에 있음). 엉뚱한 곳을 바꾸지 않으려고 멈춥니다." >&2
  exit 1
fi

# 자리표시 문구. 이 파일 자신이 바뀌지 않도록 두 조각으로 나눠 만든다.
ph="{{""COMPANY""}}"

tmp="$(mktemp 2>/dev/null || echo "$root/.init-tmp.$$")"
trap 'rm -f "$tmp" "$tmp.2"' EXIT

# 바꿀 대상: git이 추적하는 파일 중 자리표시가 든 텍스트 파일.
# Private/(내 개인 폴더), Projects/ 안의 클론, Temp/는 건드리지 않는다.
targets=()
while IFS= read -r -d '' rel; do
  case "$rel" in
    Private/*|Projects/*/*|Temp/*|.git/*) continue ;;
  esac
  f="$root/$rel"
  [ -f "$f" ] && [ ! -L "$f" ] || continue
  grep -qF -- "$ph" "$f" 2>/dev/null || continue
  # 널 바이트가 있으면 바이너리라 건너뛴다.
  if [ "$(LC_ALL=C tr -d '\000' < "$f" | wc -c)" -ne "$(wc -c < "$f")" ]; then
    continue
  fi
  targets[${#targets[@]}]="$rel"
done < <(git -C "$root" ls-files -z)

if [ "${#targets[@]}" -eq 0 ]; then
  echo "이미 회사 이름이 들어가 있거나 바꿀 곳이 없습니다. 아무것도 바꾸지 않았습니다."
  echo "이름을 바꾸려면 변경 전 상태로 되돌린 뒤(init.sh가 바꾼 파일만 git restore -- <파일> 로 되돌리세요. 다른 수정까지 지우지 않게 파일을 하나씩 고르세요) 다시 실행하세요."
  exit 0
fi

echo "회사 이름을 '$name'(으)로 바꿉니다."
count=0
for rel in "${targets[@]}"; do
  f="$root/$rel"
  n=$(grep -cF -- "$ph" "$f")
  : > "$tmp"
  while IFS= read -r line || [ -n "$line" ]; do
    # 치환 문자열을 패턴으로 해석하지 않도록 조각을 직접 이어 붙인다(&, /, | 그대로. \ $ " ` 는 위에서 막았다).
    out=""
    rest="$line"
    while [[ "$rest" == *"$ph"* ]]; do
      out="$out${rest%%"$ph"*}$name"
      rest="${rest#*"$ph"}"
    done
    printf '%s\n' "$out$rest" >> "$tmp"
  done < "$f"
  # 원래 파일이 줄바꿈으로 끝나지 않았으면 그 모양을 지킨다.
  if [ -n "$(tail -c 1 "$f")" ]; then
    size=$(wc -c < "$tmp")
    head -c $((size - 1)) "$tmp" > "$tmp.2" && cat "$tmp.2" > "$tmp"
  fi
  cat "$tmp" > "$f"
  echo "- ${rel}: ${n}줄 바꿈"
  count=$((count + 1))
done

echo "완료: ${count}개 파일"
exit 0
