---
name: rebase
description: Branch rebaser. Use to rebase onto the default branch.
disable-model-invocation: true
---

# Rebase

Rebase the current branch onto the latest default branch, or onto a target I name, and resolve any conflicts.

## Inputs

- Target (optional): a branch name, or a PR (URL, `#<n>` or `<n>`) whose head branch you rebase onto. Defaults to the default branch.

## Steps

### 1. Guard rails

- Run the [base-branch](../inspect/base-branch) script in the `inspect` skill's directory. It prints the default branch, the current branch, its current base and the merge-base SHA.
- If the current branch is the default branch, stop and tell me you can't rebase the default branch onto itself.
- Run `git status` to check for uncommitted changes. If the working tree is dirty, stop and tell me to commit or stash first. Don't stash anything yourself.
- If the branch's PR is in a merge queue or has auto-merge on (`gh pr view --json autoMergeRequest,mergeStateStatus`, or a queue label the repo's rule files mention), ask me before going any further. A force-push kicks it out of the queue.

### 2. Work out the target

- No target given: use the default branch.
- A PR given: use its head branch (`gh pr view <n> --json headRefName -q .headRefName`).

### 3. Fetch the latest

- `git fetch origin`.
- `git log --oneline HEAD..origin/<target>` shows what's coming in. If it's empty and the target is the current base, stop and tell me the branch is already up to date.

### 4. Rebase

- If the target is the current base: `git rebase origin/<target>`.
- If the target is different (moving a stacked branch, or onto another PR): `git rebase --onto origin/<target> <merge-base>`, so only this branch's own commits move and the old base's don't come with them.
- If it's clean, skip to step 6. If there are conflicts, go to step 5.

### 5. Resolve conflicts

Repeat until the rebase is done:

- Run `git status` to list the conflicted files.
- For each one, read the conflict markers (`<<<<<<<`, `=======`, `>>>>>>>`) before picking anything, then resolve it:
  - Keep the intent of both sides. Never take a whole file from one side without reading it.
  - During a rebase the sides are swapped: `--ours` is the target you're rebasing onto, and `--theirs` is this branch's commit being replayed.
  - Generated files and lockfiles: take either side, then regenerate them with the project's tool.
  - Modify/delete conflicts: decide based on what the change that modified or deleted the file was trying to do. Don't just default to one side.
  - If the right resolution isn't obvious (a semantic conflict, or both sides changed the same logic), stop and ask me instead of guessing.
- Run whatever checks make sense for the touched files (typecheck, lint or tests) to make sure the resolution builds.
- Stage the resolved files by path with `git add <file>` (no `git add -A` or `git add .`).
- `GIT_EDITOR=true git rebase --continue`.
- If a commit ends up empty after resolving, `git rebase --skip`.

If the rebase gets beyond saving, `git rebase --abort` to get back to where you started, and tell me what went wrong.

### 6. Push

- `git push --force-with-lease`, or `git push -u origin HEAD` if the branch has never been pushed.
- If the target is different from the PR's base, retarget the PR with `gh pr edit --base <target>`.

### 7. Done

- Run `git log --oneline origin/<target>..HEAD` to check the branch sits cleanly on top of `<target>`.
- Print the result.
