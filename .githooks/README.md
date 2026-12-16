# Git hooks for this repo

`install.sh` points this repo at these hooks with `git config core.hooksPath .githooks`. The setting is repo-local, so it does not affect any other repo.

## pre-commit and commit-msg

This repo is public. `pre-commit` fails a commit whose staged **added lines or filenames** match any regex in the work-patterns file, and `commit-msg` fails one whose **message** matches, so work / employer material cannot reach the remote by accident.

The patterns are not committed: `.githooks/work-patterns` matches the `work-*` rule in `.gitignore`, which keeps them local. One extended regex per line, matched case-insensitively; blank lines and `#` comments are skipped. The hooks use the first file they find:

1. `$DOTFILES_WORK_PATTERNS`
2. `.githooks/work-patterns` in the current worktree
3. `.githooks/work-patterns` in the main worktree, so linked worktrees such as `.claude/worktrees/*` are checked too (an untracked file does not exist in a new worktree)
4. `~/.config/dotfiles/work-patterns` (`$XDG_CONFIG_HOME` if set), for other clones on the same machine

Without any of them the hooks print a notice and pass, so a fresh clone still works, but nothing is checked: a clone on another machine or in a cloud session needs its own copy.

Patterns catch material that is not obviously work, as well as names: internal product, repo and service names, code identifiers, and domain words that a made-up example would not use.

Create it after cloning:

    cat > .githooks/work-patterns <<'PATTERNS'
    my-employer
    my-employer-domain\.com
    PATTERNS

When the hook fires, move the content to the private overlay rather than bypassing it:

| Content | Goes to |
|---------|---------|
| git config | `~/.gitconfig-work` (included for repos under `~/code/work/`) |
| Claude settings | `.claude/work-settings.json`, then `claude-build-settings` |
| anything else | a `work-*` path |

`git commit --no-verify` skips the check when a match is a false positive.
