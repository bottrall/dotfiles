# land — Claude Code notes

- **Skills directory:** `~/.claude/skills`, so the waiter is `~/.claude/skills/land/wait-for-pr`.
- **Progress tracking:** create a todo list before starting.
- **Rule files** (2e): `CLAUDE.md`, `.claude/CLAUDE.md`, and `.claude/rules/**`.
- **Signoff:** `— 🤖 Claude (beep boop)`.
- **Commit trailer** (2e): `Co-Authored-By: Claude <noreply@anthropic.com>`.
- **Long CI logs** (2c): delegate the read with the Agent tool.

## Getting onto the PR branch (step 1)

If the current branch isn't the PR's head, ensure you're in a worktree, then `gh pr checkout <n>`. Then check the working tree.

## Waiting (2f)

```bash
~/.claude/skills/land/wait-for-pr <n> $(( $(date +%s) + <patience-seconds> ))
```

Run it with `run_in_background` and end your turn — the harness wakes you when it exits, so an hours-long wait costs nothing in between. Don't read its output early or schedule other wakeups.

## Jira (step 4)

Use the Atlassian MCP tools (fetch the issue, list its transitions, transition, comment — use `discover` for any operation not already exposed).

## Local cleanup (step 4)

Getting off the branch: if this run created the worktree, exit and remove it; otherwise switch to the default branch and `git pull --ff-only`.
