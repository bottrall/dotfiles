---
name: rollout
description: Copy a change from one repo to my other repos, one PR each.
disable-model-invocation: true
---

# Rollout

Take a change I made in one repo and open a PR for it in every other repo it fits.

1. **The change.** Use the PR, commits or description I gave, or this repo's last merged PR. Read the diff and say in one sentence what is being copied.
2. **The repos.** Use the ones I named. Otherwise run `gh variable get RENOVATE_REPOSITORIES -R bottrall/workshop` and leave out the source repo. Each is checked out at `~/<name>`.
3. **Each repo.** Fetch, then work in a new worktree from `origin/main` under the repo's `.claude/worktrees/`, never in the checkout itself. Skip the repo if it already does this, has nothing for it to apply to, or differs on purpose. Otherwise adapt the change to how that repo works. Don't make its files match the source.
4. **The PR.** Run `bin/ci`, then the `launch` skill. Wait for CI and fix what the change broke. Don't merge.
5. **Report.** One table: each repo with its PR, or why it was skipped.

Copy only this change. List anything else you notice at the end instead of fixing it. Don't add text to `AGENTS.md`, a README or a guide unless that text is the change.
