# inspect — Claude Code notes

- **Skills directory:** `~/.claude/skills`, so the criteria are at `~/.claude/skills/inspect/criteria.md`.
- **Global instructions:** `~/.claude/CLAUDE.md`.
- **Progress tracking:** create a todo list before starting.
- **Step 1:** ensure you're in a worktree, then `gh pr checkout <n>`.
- **Subagents:** launch each with the Agent tool, choosing its model per Model selection below.

## Rule files (step 3)

- **Names:** `CLAUDE.md`, `.claude/CLAUDE.md`, and `.claude/rules/**`, at every level — a subdirectory can carry its own `CLAUDE.md` or its own `.claude/` directory with a `CLAUDE.md` and `rules/`.
- **Discovery:** `git ls-files -co --exclude-standard | grep -E '(^|/)(CLAUDE\.md|\.claude/rules/.+)$'`. This covers `CLAUDE.md`, `.claude/CLAUDE.md`, and `.claude/rules/**` at every level.
- **Ownership:** `X/CLAUDE.md`, `X/.claude/CLAUDE.md`, and `X/.claude/rules/**` are all owned by `X`.
- **Extra scoping:** if a `.claude/rules/` file has `paths:` frontmatter, also require at least one changed file to match those globs.

## Model selection

Every subagent launch includes a deliberate model choice, picked from whatever tiers the Agent tool currently exposes. No step is mapped to a model — decide per launch by weighing:

- **Judgment density.** How much of the task is reasoning versus mechanical execution? Following explicit instructions (listing file paths, verifying a single quoted claim) needs far less capability than spotting what _isn't_ written in the diff.
- **Cost of a miss.** What happens if this subagent gets it wrong? A weak reviewer ships the bug; a weak validator drops a real finding or keeps a false one.
- **Ambiguity of the input.** An open-ended "find security problems" prompt is not the same task as "confirm this specific quoted finding is real."
- **Recovery cost.** When wrong-but-confident output is hard to detect downstream, pay for capability up front.

Generation and verification are asymmetric: checking work often demands more capability than producing it, because the checker must catch what the producer missed. Don't assume the validator can be weaker than the reviewer just because the finding is short.

Omitting the model (inheriting the session's) is a valid choice, not a default — make it deliberately. State the chosen model in each launch so the decision is visible in the transcript.
