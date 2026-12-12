# land: Claude Code notes

## Getting onto the PR branch (step 1)

If the current branch isn't the PR's head, make sure you're in a worktree, then `gh pr checkout <n>`.

## Waiting (2f)

```bash
<this skill's directory>/wait-for-pr <n> $(( $(date +%s) + <patience-seconds> ))
```

Run it with `run_in_background` and end your turn. Don't read its output early or schedule wakeups. A "still running" check-in doesn't mean it's finished, so end the turn again without any tool calls.

## Local cleanup (step 4)

- In a worktree: `git switch --detach origin/<default branch>`, delete the branch as step 4 says, then `ExitWorktree` with `remove`. `discard_changes: true` is OK, but only if the tip matched.
- Not in a worktree: switch to the default branch and `git pull --ff-only`.
