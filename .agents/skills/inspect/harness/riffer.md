# inspect: riffer notes

- Skills directory: `~/.agents/skills`, so the criteria are at `~/.agents/skills/inspect/criteria.md` and the base-branch script is at `~/.agents/skills/inspect/base-branch`.
- Global instructions: `~/.riffer/AGENTS.md`.
- Progress tracking: before starting, write a numbered checklist of the steps in your reply and tick each one off as you go.
- Step 1: if the current branch isn't already the PR's head, run `gh pr checkout <n>` in place.
- Subagents: each one is a headless subagent. Before spawning anything, activate the `riffer-subagent` skill and follow it for how to spawn them and how to shape the prompts.

## Rule files (step 3)

- Discovery: `git ls-files -co --exclude-standard -- '*AGENTS.md'`. That finds `AGENTS.md` at every level.
- Ownership: `X/AGENTS.md` is owned by `X`.
