# land — riffer notes

- **Skills directory:** `~/.agents/skills`, so the waiter is `~/.agents/skills/land/wait-for-pr`.
- **Progress tracking:** before starting, write a numbered checklist of the steps in your reply and tick each one off as you go.
- **Rule files** (2e): every `AGENTS.md`.
- **Signoff:** `— 🤖 Riffer (beep boop)`.
- **Commit trailer** (2e): `Co-Authored-By: Riffer <noreply@riffer.dev>`.
- **Long CI logs** (2c): spawn a subagent per the `riffer-subagent` skill that reads the log and returns the error lines and its diagnosis.

## Getting onto the PR branch (step 1)

No worktree. Check the working tree first. Then record the current branch so step 4 can return to it, and, if it isn't the PR's head, `gh pr checkout <n>`.

## Waiting (2f)

Compute the deadline once per wait — `deadline=$(( $(date +%s) + <patience-seconds> ))`, echoed so you can reuse the number — then run, in one bash call:

```bash
~/.agents/skills/land/wait-for-pr <n> <deadline> --max-wait 540
```

`--max-wait` returns within ~10 minutes so no single call hangs. Besides the shared outcomes, it can print:

- `paused <hash>` → patience isn't spent yet: call it again with the **same** `<deadline>` plus `--baseline <hash>`, so a change between calls isn't missed.

## Jira (step 4)

If there's no Jira access, make no Jira writes: list each key with the transition you'd have picked, for me to apply.

## Local cleanup (step 4)

Getting off the branch: switch back to the branch recorded in step 1 (or the default branch, if that was the PR branch), and `git pull --ff-only` when on the default branch.
