#!/usr/bin/env bash
# Runs git-guard.sh over sample commands and checks each is allowed (0) or refused (2).
set -uo pipefail
hook="$(dirname "${BASH_SOURCE[0]}")/git-guard.sh"
fail=0

check() {
  local want="$1" cmd="$2" got
  jq -nc --arg c "$cmd" '{tool_name:"Bash",tool_input:{command:$c}}' | "$hook" 2>/dev/null
  got=$?
  if [[ "$got" == "$want" ]]; then echo "ok   $want  $cmd"; else echo "FAIL want $want got $got  $cmd"; fail=1; fi
}

# allowed
check 0 'git status'
check 0 'git checkout main'
check 0 'git checkout -b feat/x origin/main'
check 0 'git stash list'
check 0 'git stash show -p stash@{0}'
check 0 'git reset --soft HEAD~1'
check 0 'git clean -n'
check 0 'grep -rn "git checkout --" .'
check 0 'rg "git restore" src'
check 0 'git log --oneline -- src/a.cs'
check 0 'git diff HEAD -- src/a.cs'
check 0 'git files-from origin/main src/a.cs'

# refused
check 2 'git checkout -- src/a.cs'
check 2 'git checkout HEAD -- src/a.cs'
check 2 'git checkout origin/feat/x -- src tools'
check 2 'cd /repo && git checkout -- .'
check 2 'git -C /repo checkout -- a.txt'
check 2 'LC_ALL=C git checkout -- a.txt'
check 2 'git status --short; git checkout -- a.txt'
check 2 'git checkout -f main'
check 2 'git restore src/a.cs'
check 2 'git restore --source=HEAD src/a.cs'
check 2 'git reset --hard abc123'
check 2 'git clean -fd'
check 2 'git stash'
check 2 'git stash push -m tag -- a.cs'
check 2 'git stash pop'
check 2 'git stash drop'
check 2 'timeout 60 git checkout -- a.txt'
check 2 $'echo hi\ngit checkout -- a.txt'

exit $fail
