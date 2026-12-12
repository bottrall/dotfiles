# land: Claude Code notes

## Getting onto the PR branch (step 1)

If the current branch isn't the PR's head, make sure you're in a worktree, then `gh pr checkout <n>`.

## Waiting (2f)

```bash
<this skill's directory>/wait-for-pr <n> $(( $(date +%s) + <patience-seconds> ))
```

Run it with `run_in_background` and end your turn. The harness wakes you when it exits, so a wait of hours costs nothing in the meantime. Don't read its output early or schedule other wakeups. A "still running" check-in from the harness doesn't mean it's finished, so end the turn again without any tool calls.

## Local cleanup (step 4)

Getting off the branch:

- In a worktree: check the local branch's tip matches the PR's final `headRefOid`, then `git switch --detach origin/<default branch>`, delete the branch as step 4 says, and run `ExitWorktree` with `remove`. Invoking `land` means `discard_changes: true` is OK there, but only if the tip matched. If `ExitWorktree` still won't remove it, leave it and say so in the report.
- Not in a worktree: switch to the default branch and `git pull --ff-only`.
