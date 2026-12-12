---
name: launch
description: Push and open a draft PR. Use only when asked to push or open a PR.
---

# Launch

Push the current branch and open its pull request. `launch` opens the PR and `land` finishes it.

On riffer, read [harness/riffer.md](harness/riffer.md) before starting. Claude Code doesn't need any notes, so just use its own commit and PR attribution.

## Steps

### 1. Preflight checks

- Run the [base-branch](../inspect/base-branch) script in the `inspect` skill's directory. It prints the default branch, the current branch, the base (the branch this one is stacked on) and the merge-base SHA. If the current branch is the default branch, stop and tell me to create a feature branch first.
- Run `git status` and `git diff` (staged and unstaged) to check for uncommitted changes.
- If there are changes, stage and commit them. Run staging and committing as separate commands. Don't chain them into one.
  - Stage by file path only. No `git add -A`, `git add .`, `git add -u`, directories or `--pathspec-from-file`.
  - Use a Conventional Commits message (`feat:`, `fix:`, `chore:`, etc.).
  - Commit with a HEREDOC for the message, and include the commit trailer.
- Run `git log --oneline <base-branch>..HEAD` to check there are commits to launch.

### 2. Push

`git push -u origin HEAD`. It does nothing if the branch is already up to date.

### 3. Detect PR template

Use the first of these that exists. Check them in one command that prints only the first match (on a case-insensitive filesystem the two `.github/` spellings can show up as the same file).

1. `.github/PULL_REQUEST_TEMPLATE.md`
2. `.github/pull_request_template.md`
3. `PULL_REQUEST_TEMPLATE.md`
4. `pull_request_template.md`
5. `.github/PULL_REQUEST_TEMPLATE/` (use the first `.md` file in it)

### 4. Build PR title & body

- Title: under 70 characters, based on the branch's commits. If the commit subject is longer, shorten it instead of copying it.
- Body: write it from the whole branch, meaning the diff (`git diff <merge-base>`) and every commit, not just the latest one. With a template or without, explain the intent and don't repeat what the diff already shows (no lists of files, errors or changes). Prefer prose to bullet lists, and keep it under about 400 words.
- If there's a template, fill it in. Leave a section empty rather than guess.
- If there's no template, use this format:

```
## Problem
<What problem does this PR solve, and why does it matter? Include user-visible symptoms, bug context, or the motivation for the feature. Reference any linked issue.>

## Solution
<How does this PR solve it? Explain the approach and any notable trade-offs or alternatives you considered. Call out anything subtle a reviewer could miss, e.g. migration ordering, feature flags, follow-up work.>

## Proof
<Evidence the change works. Say what's already covered and tell the author what's still needed:
- If CI covers it, say so ("CI is enough, see the new tests in <file>").
- If the change is visual or UX, tell the author to "Attach a screenshot of <X>" or "Attach a demo video showing <Y>".
- If it needs manual checking in a particular environment, dataset or external integration, tell the author to do that and paste the results.
- If reviewers need to run something locally, list the exact steps.>
```

Work the content out from the branch's diff, the commit messages and any linked issue. If you really can't tell what the problem or solution is, leave a placeholder like `<TODO: describe the problem>` instead of making one up. It's better to flag the gap than invent the intent. In Proof, always tell the author what evidence they need to add when you can't produce it yourself (screenshots, videos, manual test output).

- End the body with the PR footer.

### 5. Create or update the PR

- Run `gh pr view --json url` to see whether the branch already has a PR.
- If it doesn't, create one. `<base-branch>` is the bare branch name, without `origin/`:

```
gh pr create --draft --base <base-branch> --assignee @me --title "<title>" --body "$(cat <<'EOF'
<body>
EOF
)"
```

- If it does, update the body with `gh pr edit --body` so it covers the whole branch.

### 6. Done

Print the PR URL so I can review it.
