# build: riffer notes

- Skills directory: `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md` and the base-branch script is at `~/.agents/skills/inspect/base-branch`.
- Progress tracking: write a numbered checklist of the phases in your reply and tick each one off as you go.
- Rule files (Phase 2): before editing a file, read every `AGENTS.md` from the repo root down to its directory.
- Phase 1: create or stay on the branch in place.
- CI (4b): if `--watch` isn't available, poll `gh pr checks <number>` every 30 seconds.
- CI green (4b): if the PR is a draft, `gh pr ready <number>` before moving the ticket, and say so in the success report.
