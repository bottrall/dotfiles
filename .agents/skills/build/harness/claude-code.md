# build: Claude Code notes

- Rule files (Phase 2): Claude Code loads `CLAUDE.md` and `.claude/rules/**` as you read and edit files. Before your self-review, also check the diff against any `.claude/rules/` file whose `paths:` match a changed file.
- CI (4b): run `gh pr checks <number> --watch` with `run_in_background` and end your turn. You'll be woken when it exits. Don't `sleep` to poll.

## Phase 1

- Getting onto the branch: make sure you're in a worktree, on the branch.
- Report: include the worktree path too.
