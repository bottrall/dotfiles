---
name: launch
description: Push and open a draft PR. Use only when asked to push or open a PR.
---

# Launch

Push the current branch and open its pull request.

On riffer, read [harness/riffer.md](harness/riffer.md) first. On Claude Code, use its own commit and PR attribution.

## Steps

### 1. Preflight

- Run the [base-branch](../inspect/base-branch) script in the `inspect` skill's directory. If the current branch is the default branch, stop and tell me to create a feature branch first.
- If there are uncommitted changes, commit them with a Conventional Commits message and the commit trailer. Stage by file path only (no `-A`, `.`, `-u`, directories or `--pathspec-from-file`), in a separate command from the commit.
- Check `git log --oneline <base-branch>..HEAD` has commits to launch.

### 2. Push

`git push -u origin HEAD`.

### 3. Detect PR template

Use the first of these that exists:

1. `.github/PULL_REQUEST_TEMPLATE.md`
2. `.github/pull_request_template.md`
3. `PULL_REQUEST_TEMPLATE.md`
4. `pull_request_template.md`
5. `.github/PULL_REQUEST_TEMPLATE/` (the first `.md` file in it)

### 4. Build PR title & body

- Title: under 70 characters, based on the commits. Shorten a long commit subject instead of copying it.
- Body: write it from the whole branch (`git diff <merge-base>` and every commit), under about 400 words, preferring prose to bullets. Explain the intent, and don't repeat what the diff already shows (no lists of files or changes).
- With a template, fill it in and leave a section empty rather than guess. Without one, use this:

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

If you really can't tell what the problem or solution is, leave a placeholder like `<TODO: describe the problem>` instead of inventing one.

- End the body with the PR footer.

### 5. Create or update the PR

If the branch has no PR (`gh pr view --json url`), create one, with `<base-branch>` as the bare branch name:

```
gh pr create --draft --base <base-branch> --assignee @me --title "<title>" --body "$(cat <<'EOF'
<body>
EOF
)"
```

If it has one, update the body with `gh pr edit --body` so it covers the whole branch.

### 6. Done

Print the PR URL.
