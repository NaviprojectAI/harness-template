---
name: git
description: 바꾼 파일을 저장소에 올리고 최신 자료를 받아 온다. 커밋 메시지 규칙의 원본이다. 트리거 '올려 줘', '커밋해', '푸시', '저장소에 올려', '받아 와'.
---

# 깃 (올리기와 받기)

바꾼 파일을 저장소에 올리고, 다른 사람이 올린 자료를 받아 온다. 커밋 메시지 규칙은 이 스킬이 원본이다.

## 1. 커밋 메시지 규칙

1. 형식은 `{type}: [{멤버}] {요약}`입니다. 정규식:
   ```
   ^(feat|fix|refactor|docs|test|chore|style): \[<내 영문 이름>\] .{1,72}$
   ```
2. 예: `docs: [<내 영문 이름>] 주간회의록 추가`, `fix: [<내 영문 이름>] 제안서 초안의 마감일 오기 수정`.
3. 누가 올렸는지는 `[멤버]`로 구분합니다. 멤버 = `Private/<이름>/config.json`의 `name`.
4. 규칙에 안 맞거나 멤버 이름이 내 이름표와 다르면 `.claude/hooks/check-commit.sh`가 커밋을 막습니다.

## 2. 훅이 제목을 읽는 꼴

훅은 `git commit` 명령에서 제목(첫 줄)을 꺼내 검사한다. 아래 꼴이면 읽힌다. 본문은 얼마든지 붙여도 된다.

| 꼴 | 제목으로 읽는 것 |
|---|---|
| `-m "제목"`, `-m '제목'`, `-am "제목"` | 따옴표 안의 첫 줄 |
| `-m "제목" -m "본문"` | 첫 번째 `-m` |
| `--message="제목"`, `--message "제목"` | 따옴표 안의 첫 줄 |
| `-m "$(cat <<'EOF'` 로 시작하는 heredoc | 그 아래 첫 줄 |

제목을 못 꺼내면 훅이 막고 `git commit -m "..."` 꼴로 쓰라고 안내한다. `-F 파일`처럼 메시지를 파일에서 읽는 꼴도 제목을 못 꺼내 막힌다. 한 명령에 커밋이 둘이면 둘 다 검사한다.

훅은 `git commit`만 검사한다. `git revert`, `git merge`, `git cherry-pick`은 `--no-commit`으로 바꾼 내용만 만든 뒤, `git commit -m "..."`로 마무리한다.

훅은 실수를 막는 장치이지 보안 장벽이 아니다. 일부러 돌아가는 길까지 막지는 않는다.

## 3. 올리는 절차

1. `git status`로 바뀐 파일을 보여 준다.
2. 올릴 파일만 이름으로 `git add <파일>` 한다. `git add -A`와 `git add .`는 쓰지 않는다.
3. 아래는 절대 올리지 않는다. 바뀐 파일에 있으면 빼고 알린다.
   - `Private/` 안의 모든 것
   - `CLAUDE.local.md`
   - `.claude/settings.local.json`
   - `.env`, `.env.*`(`.env.example`은 올려도 됨), `*.env`
   - `*.pem`, `*.key`
4. 커밋 직전에 `git diff --cached --name-only`로 올라갈 파일 목록을 사용자에게 보여 준다. 뜻밖의 파일이 있으면 `git restore --staged <파일>`로 뺀다.
5. 1절 규칙대로 메시지를 만들어 사용자에게 보여 주고, 확인을 받은 뒤 커밋한다.
6. 푸시도 사용자에게 확인받은 뒤에 한다. 거절당하면 강제로 밀어 넣지 않는다. `git pull --ff-only`로 받아 온 뒤 다시 올리고, 그래도 안 되면 멈추고 사용자에게 상황을 설명한다.
7. 훅이 막으면 안내 문구대로 메시지를 고쳐 새로 커밋한다.

## 4. 받아 오기

"받아 와"라고 하면 `git pull --ff-only`를 한다. 내가 고치던 파일과 겹쳐 실패하면 이유를 보여 주고, 먼저 올릴지 사용자에게 묻는다.

## 5. 프로젝트 저장소

`Projects/<id>/`는 회사 저장소와 별개의 저장소다. 따로 커밋하고 따로 올린다. 저장소 맨 위에서 Claude Code를 열고 `git -C Projects/<id> commit ...`으로 커밋해도 회사 형식 검사가 그 커밋에 똑같이 걸린다. 프로젝트 폴더에서 직접 열었을 때는 그 프로젝트의 훅이 따로 있는 경우만 검사된다.

## 6. 막혀 있는 것

| 막는 것 | 막는 철자 | 막는 장치 |
|---|---|---|
| 강제로 덮어쓰는 push | `--force`, `--force-with-lease`, `-f`, `-fu`, `+main`, `+HEAD:main` | `check-commit.sh`, `settings.json` 거부 규칙 |
| 브랜치 지우기, 통째 덮기 | `push --delete`, `push -d`, `push origin :main`, `push --mirror`, `push --prune` | `check-commit.sh` |
| 이미 올린 커밋 고치기 | `commit --amend` | `check-commit.sh` |
| 검사 건너뛰기 | `commit --no-verify`, `commit -n`, `push --no-verify` | `check-commit.sh` |
| 작업 내용 날리기 | `reset --hard` | `check-commit.sh`, `settings.json` 거부 규칙 |

훅은 실수를 막는 장치이지 보안 장벽이 아니다. 막혀 있는 일을 해야 할 것 같으면 우회하지 말고 사용자에게 상황을 설명한다.
