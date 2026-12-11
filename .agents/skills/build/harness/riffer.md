# build — riffer notes

- **Skills directory:** `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md`.
- **Progress tracking:** before starting, write a numbered checklist of the phases in your reply and tick each one off as you go.
- **Rule files** (Phase 2): every `AGENTS.md`.
- **Running another skill:** activate it. For `inspect` (Phase 3), run its **Steps** section exactly as written — preflight, rule discovery, summary, one reviewer per lens, validate every finding, filter, report.

## Phase 1

- **Getting onto the branch:** no worktree. On the default branch, create and switch to the new feature branch in place; on a feature branch, stay on it.

## Phase 4

- **CI polling fallback** (4b): poll via `sleep 30`.
- **CI green** (4b): mark the PR ready for review — `gh pr ready <number>` — before moving the ticket. (Only applies when the loop created the draft PR in 4a; if the PR already existed and wasn't a draft, this is a no-op.)
- **Success report:** also state that the PR is marked ready for review.
