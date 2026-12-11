# build — Claude Code notes

- **Skills directory:** `~/.claude/skills`, so the criteria are at `~/.claude/skills/inspect/criteria.md`.
- **Progress tracking:** create a todo list before starting.
- **Subagents:** launch each with the Agent tool, choosing its model per Model selection below.
- **Rule files** (Phase 2): `CLAUDE.md`, `.claude/CLAUDE.md`, and `.claude/rules/**`.
- **Running another skill** (`inspect` in Phase 3, `launch` in 4a): invoke it via the Skill tool.
- **CI green** (4b): no extra step — the PR stays a draft.

## Jira

Use the Atlassian MCP; call `getAccessibleAtlassianResources` once for the `cloudId` and reuse it.

- **Read:** `getJiraIssue`.
- **Claim:** `atlassianUserInfo` for my `accountId`, then `editJiraIssue` with `fields: { "assignee": { "accountId": "<id>" } }`.
- **Move:** list the transitions with `listJiraIssueTransitions` (via `discover` if it isn't a primary tool) and apply one with `transitionJiraIssue` by `transitionId`.

## Phase 1

Run Phase 1 in the main session, not a subagent, since it may move the session into a worktree.

- **Getting onto the branch:** ensure you're in a worktree, on the branch.
- **Report:** also the worktree path.

## Model selection

Choose each subagent's model as the `inspect` skill's [Model selection](../../inspect/harness/claude-code.md#model-selection) defines — per launch, and here also per cycle. In this loop the weighing looks like:

- **Judgment density:** following explicit instructions (commit, push, fill a template, watch checks) needs far less capability than open-ended design or debugging.
- **Cost of a miss:** a weak build gets caught by review; a weak launch step wastes a CI round. Work the loop double-checks can afford less capability than work it doesn't.
- **Ambiguity of the input:** a cycle-1 "implement the task" prompt is open-ended; a cycle-2 "fix exactly these quoted findings" prompt is nearly mechanical. The same phase can warrant different models on different cycles.
- **Recovery cost:** a cheap model that fails burns a subagent; a cheap model that _plausibly_ succeeds burns a whole cycle.

This applies to anything delegated — a fully-encoded phase (like launch + CI) may be handed to a subagent when that's sensible, and it gets the same weighing as any other subagent. The review phase makes its own model choices per the `inspect` skill.
