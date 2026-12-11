# inspect — riffer notes

- **Skills directory:** `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md`.
- **Global instructions:** `~/.riffer/AGENTS.md`.
- **Progress tracking:** before starting, write a numbered checklist of the steps in your reply and tick each one off as you go.
- **Step 1:** no worktree — if the current branch isn't already the PR's head, `gh pr checkout <n>` in place.
- **Subagents:** each is a headless subagent. Before spawning anything, activate the `riffer-subagent` skill and follow it for mechanics and prompt shape.

## Rule files (step 3)

- **Names:** `AGENTS.md`, at every level.
- **Discovery:** `git ls-files -co --exclude-standard | grep -E '(^|/)AGENTS\.md$'`. This covers `AGENTS.md` at every level.
- **Ownership:** `X/AGENTS.md` is owned by `X`.
- **Extra scoping:** none.
