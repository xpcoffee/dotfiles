#!/usr/bin/env bash
# PreToolUse hook on Bash, for every agent and the main session. Refuses git commands that discard
# or overwrite files, and names the replacement. Permission ask rules on these commands stall
# background agents until someone answers the prompt; a refusal with a replacement lets them carry on.
# Matches only at the start of a command segment, so `grep "git checkout --" .` passes.
# Pattern matching stops accidents, not a determined agent.
set -uo pipefail

input="$(cat)"
[[ "$(jq -r '.tool_name // ""' <<<"$input")" == "Bash" ]] || exit 0
cmd="$(jq -r '.tool_input.command // ""' <<<"$input")"

refuse() { echo "git-guard: $1" >&2; exit 2; }

EDIT_HINT="to undo your own edit, make the reverse edit with the Edit tool; to bring files from a commit, run \`git files-from <ref> <path>...\`, which refuses when those paths have uncommitted changes"

# One segment per line: split on ; & | and newlines, then drop leading spaces, env assignments,
# `env`, `time` and `timeout N`.
while IFS= read -r seg; do
  seg="$(sed -E 's/^[[:space:](]*//; :a; s/^((env|time|timeout[[:space:]]+[0-9]+[smhd]?|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*)[[:space:]]+)//; ta' <<<"$seg")"
  [[ "$seg" =~ ^git([[:space:]]+(-C|-c)[[:space:]]+[^[:space:]]+)*[[:space:]]+(.*)$ ]] || continue
  rest="${BASH_REMATCH[3]}"
  read -r sub args <<<"$rest"
  args=" ${args:-} "
  case "$sub" in
    checkout)
      if [[ "$args" == *" -- "* ]]; then
        before="${args%% -- *}"
        if [[ "$before" =~ [[:space:]][^-[:space:]][^[:space:]]* ]]; then
          refuse "\`git checkout <ref> -- <paths>\` is refused; run \`git files-from <ref> <path>...\` instead (same effect, refuses when those paths have uncommitted changes)"
        fi
        refuse "\`git checkout -- <paths>\` discards uncommitted changes and is refused; $EDIT_HINT"
      fi
      [[ "$args" =~ [[:space:]](-f|--force|-m|--merge)[[:space:]] ]] && refuse "\`git checkout --force/--merge\` can discard uncommitted changes and is refused; commit first"
      ;;
    restore)
      refuse "\`git restore\` discards uncommitted changes and is refused; $EDIT_HINT"
      ;;
    reset)
      [[ "$args" =~ [[:space:]](--hard|--merge|--keep)[[:space:]] ]] && refuse "\`git reset --hard\` discards work and is refused; to undo commits, run \`git revert --no-edit <ref>..HEAD\`; to undo uncommitted edits, use the Edit tool"
      ;;
    clean)
      [[ "$args" =~ [[:space:]](-[a-zA-Z]*f[a-zA-Z]*|--force)[[:space:]] ]] && refuse "\`git clean -f\` deletes untracked files and is refused; remove the files you created with \`rm <file>\`"
      ;;
    stash)
      read -r action _ <<<"$args"
      [[ "$action" == "list" || "$action" == "show" ]] && continue
      refuse "\`git stash\` is refused: the stash stack is shared by every worktree and session on this machine. Set work aside with a WIP commit instead (\`git commit -m wip\`), and undo it later with \`git revert\` or by amending"
      ;;
  esac
done < <(tr ';&|\n' '\n\n\n\n' <<<"$cmd")
exit 0
