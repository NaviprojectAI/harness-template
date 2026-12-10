# {{COMPANY}} 하네스 틀

Claude Code를 회사에서 함께 쓰기 위한 기본 틀입니다. 규칙, 도구, 스킬, 서브에이전트, 훅을 세 층으로 나눠 담습니다. 개발 경험이 없는 구성원도 쓸 수 있게 만들었습니다.

## 세 층

| 층 | 폴더 | 무엇을 두나 | 올라가는 곳 |
|---|---|---|---|
| 회사 공용 | 저장소 맨 위 | 모두가 쓰는 규칙과 장치 | 이 저장소 |
| 프로젝트 | `Projects/<id>/` | 그 제품에 관한 것만 | 그 프로젝트 저장소 |
| 개인 | `Private/<이름>/` | 나만 쓰는 것 | 올리지 않음 |

## 다섯 가지 장치

세 층 모두 같은 다섯 가지를 둡니다.

| 장치 | 자리 |
|---|---|
| 규칙 | `CLAUDE.md` |
| 도구 | `.claude/scripts/` |
| 스킬 | `.claude/skills/` |
| 서브에이전트 | `.claude/agents/` |
| 훅 | `.claude/hooks/` |

## 시작하는 법

1. GitHub에서 `Use this template`을 누르거나 저장소를 내려받습니다.
2. 터미널에서 `bash .claude/scripts/init.sh "회사명"`을 실행합니다. 틀 안의 자리표시 문구가 회사 이름으로 바뀝니다.
3. 이 폴더에서 Claude Code를 열고 "온보딩"이라고 말합니다. 이름표와 개인 하네스가 만들어집니다.
4. 프로젝트가 있으면 `Projects/INDEX.json`에 적습니다.

## 프로젝트 목록 쓰는 법

`Projects/INDEX.json`의 `projects`에 항목을 하나씩 더합니다. 시작할 때 목록의 저장소를 자동으로 받아 옵니다.

```json
{ "id": "<프로젝트 이름>", "name": "<표시 이름>", "repo": "<저장소 주소>", "clone_path": "Projects/<프로젝트 이름>" }
```

## 더 보기

| 파일 | 내용 |
|---|---|
| `CLAUDE.md` | 회사 공용 규칙 |
| `.claude/skills/onboarding/SKILL.md` | 개인 하네스와 프로젝트 하네스 구조 |
| `Docs/README.md` | 자료 목차 |
