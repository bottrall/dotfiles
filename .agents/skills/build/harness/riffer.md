# build: riffer notes

- Skills directory: `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md` and the base-branch script is at `~/.agents/skills/inspect/base-branch`.
- Progress tracking: write a numbered checklist of the phases in your reply and tick each one off as you go.
- Rule files (Phase 2): before editing a file, read every `AGENTS.md` from the repo root down to its directory.
- Phase 1: make sure you're in a worktree, on the branch, and include the worktree path in the report. If you're not already in one, use the branch's existing worktree, or add one at `~/.riffer/worktrees/<repo>/<branch>` with `git worktree add` (a new branch starts from the `ref` that `base-branch` printed, with `--no-track`). If the main checkout has the branch, switch it to the default branch first, or stop and ask if it has uncommitted changes. Your working directory doesn't move, so `cd` into the worktree in every command and give file tools paths inside it.
- CI (4b): if `--watch` isn't available, poll `gh pr checks <number>` every 30 seconds.
- CI green (4b): if the PR is a draft, `gh pr ready <number>` before moving the ticket, and say so in the success report.
