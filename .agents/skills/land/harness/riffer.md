# land: riffer notes

- Skills directory: `~/.agents/skills`, so the waiter is at `~/.agents/skills/land/wait-for-pr`.
- Progress tracking: write a numbered checklist of the steps in your reply and tick each one off as you go.
- Rule files (2e): before editing a file, read every `AGENTS.md` from the repo root down to its directory.
- Commit trailer (2e): `Co-Authored-By: Riffer <noreply@riffer.dev>`.

## Getting onto the PR branch (step 1)

Note the current branch so step 4 can come back to it. If it isn't the PR's head, `gh pr checkout <n>`.

## Waiting (2f)

Work out the deadline once per wait with `deadline=$(( $(date +%s) + <patience-seconds> ))` and echo it so you can reuse the number. Then:

```bash
~/.agents/skills/land/wait-for-pr <n> <deadline> --max-wait 540
```

That returns within about 10 minutes. Besides the usual outcomes, it can print `paused <baseline>`, which means patience hasn't run out. Call it again with the same `<deadline>` plus `--baseline <baseline>`.

## Local cleanup (step 4)

Switch back to the branch you noted in step 1 (or the default branch, if that was the PR branch), and `git pull --ff-only` if you're on the default branch.
