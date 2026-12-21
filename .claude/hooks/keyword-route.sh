#!/usr/bin/env bash
# {{COMPANY}} 말 연결 장치 — 사용자가 입력을 보낼 때마다 돈다.
# 입력 전체가 아래 말이면 맞는 스킬을 반드시 먼저 부르라는 지시를 붙인다.
# 스킬 설명의 트리거만으로는 Claude가 짐작으로 고르기 때문에, 자주 쓰는 말은 여기서 확실히 잇는다.
#   준비 · 시작 · 세션 시작 · 출근  → session-start
#   세션 종료 · 퇴근                → session-end
# 끝에 붙는 말(해, 하자, 할게(요), 합니다, 합시다, 해 줘, 해요)과 문장부호는 무시한다. 다른 말이 섞이거나 물음표로 끝나면 연결하지 않는다.
# '준비', '시작'은 대화 중 승인("시작해")으로도 쓰이므로, 다른 일을 묻던 중이면 그 답으로 보라고 덧붙인다.
# 맥(bash 3.2) · 윈도(Git Bash) 공통. 외부 도구(jq·python) 없이 동작한다. 실패해도 입력을 막지 않는다.

input=$(cat)

# 입력은 JSON이다. "prompt" 값만 꺼낸다.
raw=$(printf '%s' "$input" | grep -oE '"prompt"[[:space:]]*:[[:space:]]*"(\\.|[^"\\])*"' | head -1)
[ -n "$raw" ] || exit 0

# 값만 남기고, 줄바꿈·탭 표기와 공백, 앞뒤 문장부호를 지운다.
said=$(printf '%s' "$raw" \
  | sed -E -e 's/^"prompt"[[:space:]]*:[[:space:]]*"//' -e 's/"$//' -e 's/\\[nrt]//g' \
  | tr -d ' \t\r\n' \
  | sed -E -e 's/[.!~,]+$//' -e 's/^[.!?~,]+//')
[ -n "$said" ] || exit 0
case "$said" in *'?') exit 0 ;; esac

tail='(해|하자|할게|할게요|할께|할께요|합니다|합시다|해줘|해주세요|해요)?'

note=""
if printf '%s' "$said" | grep -qE "^(준비|시작)${tail}$"; then
  skill="session-start"; what="일 시작"
  note=" 단, 바로 앞 답에서 다른 일을 할지 물었다면 그 물음에 대한 승인으로 보고 그 일을 이어 간다."
elif printf '%s' "$said" | grep -qE "^(세션시작|출근)${tail}$"; then
  skill="session-start"; what="일 시작"
elif printf '%s' "$said" | grep -qE "^(세션종료|퇴근)${tail}$"; then
  skill="session-end"; what="일 마무리"
else
  exit 0
fi

printf '[말 연결] 사용자의 이번 입력은 %s 요청이다. 다른 답을 하기 전에 %s 스킬부터 실행한다.%s\n' "$what" "$skill" "$note"
exit 0
