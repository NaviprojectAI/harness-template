---
name: onboarding
description: 이 저장소를 처음 쓰는 사람을 등록한다. 내 이름표(Private/<이름>/config.json), 개인 지침(Private/<이름>/CLAUDE.md와 이를 불러오는 CLAUDE.local.md), 팀 명단(Team/Members/<이름>.md)을 만든다. 트리거 '온보딩', '처음 시작', '등록해 줘', '나 등록', 'onboarding'.
---

# 온보딩

처음 쓰는 사람을 팀에 등록한다. 결과물은 다섯 가지다.

| 파일 | 내용 | 저장소에 올라가나 |
|---|---|---|
| `Private/<영문이름>/config.json` | 나는 누구인가 | 아니오 (내 컴퓨터에만) |
| `Private/<영문이름>/CLAUDE.md` | 나만 쓰는 규칙과 메모 (개인 층) | 아니오 |
| `CLAUDE.local.md` (맨 위 폴더) | 개인 지침을 불러오는 한 줄 | 아니오 |
| `.claude/settings.local.json` (맨 위 폴더) | 내 훅을 등록하는 자리 | 아니오 |
| `Team/Members/<영문이름>.md` | 팀에 누가 있나 | 예 (팀 전체가 봄) |

## 1. 이미 등록됐는지 확인

`Private/*/config.json`을 찾는다 (폴더가 아니라 파일로 찾는다. 윈도에서 폴더 찾기는 늘 0개로 잡힌다).

- 있으면: 4단계의 개인 하네스 파일이 없을 때만 만들고, "이미 `<영문이름>`(으)로 등록돼 있습니다"라고 말하고 끝낸다.
- 없으면: 2단계로 간다.

## 2. 이름 받기

아래 두 가지를 묻는다. 호출할 때 이미 받았으면 다시 묻지 않는다.

1. **영문 이름**: 영문과 숫자만 (예: `MIA`). 폴더 이름과 팀 명단 파일 이름이 된다. 커밋 메시지의 `[멤버]`에도 이 이름이 들어간다.
2. **실명**: (예: `Mia Kim`).

같은 영문 이름이 `Team/Members/`에 이미 있으면 다른 이름을 받는다.

## 3. 저장소 최신으로 받기

```
git pull --ff-only
```

저장소 주소가 아직 없어서 실패하면 그대로 4단계로 간다. 그 밖의 실패는 이유를 그대로 보여 주고 멈춘다.

## 4. 파일 만들기

현재 날짜는 명령으로 확인한다. 머리로 계산하지 않는다.
- 맥, 리눅스: `date '+%Y-%m-%d'`
- 윈도 PowerShell: `Get-Date -Format 'yyyy-MM-dd'`

### 4-A. 이름표와 팀 명단

`Private/<영문이름>/config.json`
```json
{ "name": "<영문이름>", "realName": "<실명>" }
```

`Team/Members/<영문이름>.md`
```markdown
---
name: <영문이름>
realName: <실명>
role: [확인필요]
joinedAt: <날짜>
---

# <영문이름> (<실명>)
```

### 4-B. 개인 하네스 만들기

이미 있는 파일과 폴더는 덮어쓰지 않는다.

1. 아래 [개인 하네스 구조](#개인-하네스-구조)대로 `Private/<영문이름>/` 안에 폴더와 `CLAUDE.md`를 만든다. 빈 폴더에는 `.gitkeep`을 하나씩 둔다.
2. 맨 위 폴더에 `CLAUDE.local.md`를 만든다. 내용은 한 줄이다:
   ```
   @Private/<영문이름>/CLAUDE.md
   ```
   이 파일은 `.gitignore`에 들어 있어 저장소에 올라가지 않는다. 다음 세션부터 개인 지침이 함께 읽힌다.
3. 맨 위 폴더에 `.claude/settings.local.json`이 없으면 아래 내용으로 만든다. 있으면 건드리지 않는다.
   ```json
   { "hooks": {} }
   ```
   내 개인 훅은 스크립트를 `Private/<영문이름>/.claude/hooks/`에 두고 이 파일에 등록한다. 회사 공용 `.claude/settings.json`의 훅과 합쳐서 돈다. 이 파일도 `.gitignore`에 들어 있어 저장소에 올라가지 않는다.

## 5. 결과 알리기

```
등록 완료: <영문이름> (<실명>)
- 내 이름표: Private/<영문이름>/config.json
- 개인 지침: Private/<영문이름>/CLAUDE.md (다음 세션부터 함께 읽힘)
- 개인 훅 등록 자리: .claude/settings.local.json (내 훅은 여기에 등록)
- 팀 명단: Team/Members/<영문이름>.md
```

팀 명단을 저장소에 올리려면 "올려 줘"라고 말하면 된다고 안내한다. 올리기는 `git` 스킬로 한다. 이때 올릴 파일은 `Team/Members/<영문이름>.md` 하나다. 커밋 메시지는 `chore: [<영문이름>] 팀 등록` 형식이다.

끝으로 `env-check` 스킬로 환경을 한 번 점검하고, 다음부터는 "세션 시작"으로 일을 시작하면 된다고 안내한다. 다른 스킬(`session-start`, `env-check`)이 불렀으면 이 점검과 안내는 건너뛰고 부른 스킬로 돌아간다.

---

## 개인 하네스 구조

온보딩 4-B가 이 구조대로 만든다. 저장소에 올라가지 않는다.

```
Private/<영문이름>/
├─ config.json        이름표 (4-A)
├─ CLAUDE.md          개인 규칙
├─ Tasks/             하던 일, 일마다 파일 하나 (session-start가 처음 만든다. 온보딩은 만들지 않는다)
└─ .claude/
   ├─ scripts/        도구
   ├─ skills/         스킬 (dispatch가 찾아 실행)
   ├─ agents/         서브에이전트
   └─ hooks/          훅
```

`CLAUDE.md` 내용:

```markdown
# <영문이름> 개인 하네스

이 폴더는 내 컴퓨터에만 있고 저장소에 올라가지 않는다. 나만 쓰는 것을 둔다.
팀 모두가 쓸 것이면 저장소 맨 위에, 한 제품에 관한 것이면 그 프로젝트에 둔다.
내 훅은 스크립트를 `.claude/hooks/`에 두고, 저장소 맨 위 `.claude/settings.local.json`에 등록한다.

## 나
- 이름: <실명>
- 맡은 일: [확인필요]

## 내 규칙
1.
```

## 프로젝트 하네스 구조

새 프로젝트 저장소를 만들 때나, 받은 프로젝트에 아래 자리가 없을 때 이 구조대로 만든다. 이미 있는 파일과 폴더는 덮어쓰지 않는다. 빈 폴더에는 `.gitkeep`을 하나씩 둔다.

```
Projects/<프로젝트 이름>/
├─ CLAUDE.md          프로젝트 규칙
├─ .gitignore         .env, .env.*(!.env.example), *.env, *.pem, *.key, CLAUDE.local.md, .claude/settings.local.json, .DS_Store, Thumbs.db
├─ Docs/
│  ├─ README.md       자료 목차
│  └─ reference/      요구사항, 회의록 같은 원본 (원문은 고치지 않음)
└─ .claude/
   ├─ settings.json   막는 장치 (아래)
   ├─ scripts/        도구
   ├─ skills/         스킬
   ├─ agents/         서브에이전트
   └─ hooks/          훅
```

`CLAUDE.md` 내용:

```markdown
# <프로젝트 이름> — 프로젝트 하네스

회사 공용 지침(저장소 맨 위 `CLAUDE.md`)에 더해, 이 제품에 관한 것만 적는다.

## 이 프로젝트
- 목적: [확인필요]
- 기간: [확인필요]

## 지킬 것
1. [확인필요]
```

`.claude/settings.json`은 그 프로젝트 폴더에서 Claude Code를 시작했을 때만 적용된다. 저장소 맨 위에서 시작한 세션에서는 이 파일의 훅과 거부 규칙이 돌지 않는다(공식 문서: 공유 settings.json은 세션을 시작한 작업 폴더 것을 읽는다). 프로젝트 안에서 일할 때는 그 폴더에서 Claude Code를 시작한다.

`.claude/settings.json` 내용:

```json
{
  "permissions": {
    "deny": [
      "Read(./.env)",
      "Read(**/.env)",
      "Bash(git push --force:*)",
      "Bash(git push -f:*)",
      "Bash(git reset --hard:*)"
    ]
  }
}
```
