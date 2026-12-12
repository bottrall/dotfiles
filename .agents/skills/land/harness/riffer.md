# land: riffer notes

- Skills directory: `~/.agents/skills`, so the waiter is at `~/.agents/skills/land/wait-for-pr`.
- Progress tracking: before starting, write a numbered checklist of the steps in your reply and tick each one off as you go.
- Rule files (2e): before editing a file, read every `AGENTS.md` from the repo root down to that file's directory.
- Commit trailer (2e): `Co-Authored-By: Riffer <noreply@riffer.dev>`.
- Long CI logs (2c): spawn a subagent (see the `riffer-subagent` skill) to read the log and return the error lines and what it thinks went wrong.

## Getting onto the PR branch (step 1)

Note the current branch so step 4 can come back to it. Then, if it isn't the PR's head, `gh pr checkout <n>`.

## Waiting (2f)

Work out the deadline once per wait with `deadline=$(( $(date +%s) + <patience-seconds> ))`, and echo it so you can reuse the number. Then run this in one bash call:

```bash
~/.agents/skills/land/wait-for-pr <n> <deadline> --max-wait 540
```

`--max-wait` makes it return within about 10 minutes, so no single call hangs. As well as the usual outcomes, it can print:

- `paused <baseline>`: patience hasn't run out yet. Call it again with the same `<deadline>` plus `--baseline <baseline>`, so you don't miss a change between calls.

## Local cleanup (step 4)

Getting off the branch: switch back to the branch you noted in step 1 (or to the default branch, if that was the PR branch), and `git pull --ff-only` if you're on the default branch.
