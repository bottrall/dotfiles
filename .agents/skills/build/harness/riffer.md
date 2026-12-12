# build: riffer notes

- Skills directory: `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md` and the base-branch script is at `~/.agents/skills/inspect/base-branch`.
- Progress tracking: before starting, write a numbered checklist of the phases in your reply and tick each one off as you go.
- Rule files (Phase 2): before editing a file, read every `AGENTS.md` from the repo root down to that file's directory.
- Running another skill: activate it.

## Phase 1

- Getting onto the branch: if you're on the default branch, create the new feature branch and switch to it in place. If you're on a feature branch, stay on it.

## Phase 4

- CI (4b): if `--watch` isn't available, poll `gh pr checks <number>` every 30 seconds (`sleep 30`).
- CI green (4b): if the PR is a draft, mark it ready for review with `gh pr ready <number>` before moving the ticket.
- Success report: also say that the PR is marked ready for review.
