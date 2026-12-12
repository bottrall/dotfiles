---
name: rebase
description: Branch rebaser. Use to rebase onto the default branch.
disable-model-invocation: true
---

# Rebase

Rebase the current branch onto the latest default branch, or onto a target I name, and resolve any conflicts.

The target is optional: a branch, or a PR (URL, `#<n>` or `<n>`) whose head branch you rebase onto. It defaults to the default branch.

## Steps

### 1. Guard rails

- Run the [base-branch](../inspect/base-branch) script in the `inspect` skill's directory. Stop if the current branch is the default branch.
- If the working tree is dirty, stop and tell me to commit or stash first. Don't stash it yourself.
- If the branch's PR is in a merge queue or has auto-merge on (`gh pr view --json autoMergeRequest,mergeStateStatus`, or a queue label the repo's rule files mention), ask me first. A force-push kicks it out.

### 2. Fetch

`git fetch origin`. If `git log --oneline HEAD..origin/<target>` is empty and the target is the current base, stop and say it's already up to date.

### 3. Rebase

- Target is the current base: `git rebase origin/<target>`.
- Target is different (moving a stacked branch, or onto another PR): `git rebase --onto origin/<target> <merge-base>`, so the old base's commits don't come with it.

### 4. Resolve conflicts

For each conflicted file:

- Read the markers and keep the intent of both sides. Never take a whole file from one side unread.
- During a rebase `--ours` is the target and `--theirs` is this branch's commit.
- Generated files and lockfiles: take either side, then regenerate them.
- Modify/delete: decide from what the modifying or deleting change was for.
- If the right resolution isn't obvious (a semantic conflict, or both sides changed the same logic), stop and ask me.

Run the checks that cover the touched files, `git add` them by path, then `GIT_EDITOR=true git rebase --continue` (or `git rebase --skip` if the commit ended up empty). If it gets beyond saving, `git rebase --abort` and tell me what went wrong.

### 5. Push

- `git push --force-with-lease`, or `git push -u origin HEAD` if it's never been pushed.
- If the target isn't the PR's base, retarget it with `gh pr edit --base <target>`.
- Check `git log --oneline origin/<target>..HEAD` and print the result.
