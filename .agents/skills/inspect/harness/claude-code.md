# inspect: Claude Code notes

- Global instructions: `~/.claude/CLAUDE.md`.
- Step 1: make sure you're in a worktree, then `gh pr checkout <n>`.
- Subagents: launch each one with the Agent tool, and name its model in the launch:
  - Rule discovery and summary (step 3): `haiku`.
  - Security, Performance, and Simplicity / idiom: `sonnet`.
  - Correctness, Rules compliance and every validator: `opus`.

## Rule files (step 3)

- Discovery: `git ls-files -co --exclude-standard -- '*AGENTS.md' '*CLAUDE.md' '*.claude/rules/*'`. That finds `AGENTS.md`, `CLAUDE.md`, `.claude/CLAUDE.md` and `.claude/rules/**` at every level.
- Ownership: `X/AGENTS.md`, `X/CLAUDE.md`, `X/.claude/CLAUDE.md` and `X/.claude/rules/**` are all owned by `X`.
- Pointers: if one file only points to another (a symlink, or a `CLAUDE.md` containing just `@AGENTS.md`), return only the file it points to.
- Extra scoping: if a `.claude/rules/` file has `paths:` frontmatter, at least one changed file also has to match those globs.
