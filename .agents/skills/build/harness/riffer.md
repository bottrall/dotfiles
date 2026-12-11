# build — riffer notes

- **Skills directory:** `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md`.
- **Progress tracking:** before starting, write a numbered checklist of the phases in your reply and tick each one off as you go.
- **Rule files** (Phase 2): every `AGENTS.md`.
- **Running another skill:** activate it. For `inspect` (Phase 3), run its **Steps** section exactly as written — preflight, rule discovery, summary, one reviewer per lens, validate every finding, filter, report.

## Subagents

- Phase 2 runs as a headless build subagent. Before spawning anything, activate the `riffer-subagent` skill and follow it for mechanics and prompt shape.
- A build child is the one read-only exception turned deliberate writer: its prompt states that it owns the worktree edits for its cycle, and it touches nothing else — no commits (Phase 4 owns committing), no GitHub or Jira writes.
- Applying in-passing findings in Phase 3's gate is the one direct-edit exception to that ownership rule, alongside Phase 4's commit.
- The build child runs long — give it a generous `timeout` (an hour, not the review default).

## Phase 1

- **Getting onto the branch:** no worktree. On the default branch, create and switch to the new feature branch in place; on a feature branch, stay on it.

## Phase 4

- **CI polling fallback** (4b): poll via `sleep 30`.
- **CI green** (4b): mark the PR ready for review — `gh pr ready <number>` — before moving the Jira ticket. (Only applies when the loop created the draft PR in 4a; if the PR already existed and wasn't a draft, this is a no-op.)
- **Success report:** also state that the PR is marked ready for review.
