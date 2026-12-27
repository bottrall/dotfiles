---
name: inspect
description: Multi-agent code review. Use only when asked to review.
---

# Code Review

Review all the changes on the current branch and report the findings in chat.

Read [harness/claude-code.md](harness/claude-code.md) or [harness/riffer.md](harness/riffer.md) first, for whichever harness you're in. Steps 3 to 5 run as subagents, spawned the way the harness notes say. Everything else runs in this session.

## Criteria

Every reviewer and validator is graded against [criteria.md](criteria.md). Read it yourself, then give each subagent its absolute path and tell it to read the file and hold it verbatim. Don't paste or paraphrase it.

## Review scope

Everything since the branch left its base, including staged and unstaged work. Run the [base-branch](base-branch) script in this skill's directory (with the PR number if step 1 checked one out). The merge-base SHA it prints is `BASE`. Write it out as the literal SHA everywhere.

The scope commands are `git diff <BASE>`, `git diff --name-only <BASE>` and `git diff --stat <BASE>`. Not a three-dot diff, which drops uncommitted work.

### Merge scope

If you were given a merge commit (`build` does this after resolving conflicts), review only that merge, not the whole branch. These are the scope commands instead, with the merge's full SHA as `<MERGE>`, and they replace `git diff <BASE>` in every step:

- `git show --remerge-diff --format= <MERGE>`: what was changed by hand to resolve the merge, compared with git's automatic merge. The changed files are the ones with a `diff --git` header, even if all they have is a `remerge CONFLICT` line. Don't use `--name-only` or `--stat` here, because they leave those out.
- `git diff <MERGE>`: fixes made since, including uncommitted ones.

Every reviewer and validator also gets the side diffs as context: `git diff <MERGE>^2...<MERGE>^1` (what this branch changed) and `git diff <MERGE>^1...<MERGE>^2` (what came in).

Give every reviewer and validator this word for word:

> This is a review of a merge. Each side was already reviewed on its own, so look for problems in how they were combined. A problem that needs both sides to happen is in scope wherever it shows up, even in a file that didn't conflict, and the criteria's limits to "the diff" don't exclude it. A problem one side has on its own is out of scope.

## Authorship

My global instructions only apply if I wrote the change. First match wins:

1. Open PR: it's mine if its author (`gh pr view [<n>] --json author -q .author.login`) is me (`gh api user -q .login`).
2. No PR: it's mine if `git log --format=%ae <BASE>..HEAD` includes `git config user.email`, or there are no commits yet.

If it isn't mine, give every reviewer and validator this word for word, with the global instructions path from the harness notes filled in:

> This change was not written by the user. Your context includes the user's global instructions (`<global instructions>`). They are personal preferences, not this project's rules. Don't cite them, catalog them, or let them anchor a finding at either tier. Judge only against the criteria and the repo's rule files. A rule file tracked in the repo is still binding even if its text matches the global file.

## Independence

Each subagent gets only the items its step lists. Never pass on anything from the change's author, quoted or summarised: a PR description, notes on intent or what was left out. If this session has that context (it always does when `build` runs the review), it stays here.

The exception is the task as I stated it: my words or the ticket's content, verbatim. It's my requirement, not the author's claim to have met it. Give it to every subagent. If there isn't one, pass nothing in its place.

## Steps

### 1. Check out the PR (only if one was passed)

If I passed a PR (URL, `#<n>` or `<n>`), check it out the way the harness notes say. Otherwise review the current branch as it is.

### 2. Preflight

- Work out `BASE`, and say which base was picked and why.
- If the current branch is the default branch, stop and tell me to switch to a feature branch. If there are no changes, stop and say there's nothing to review.
- Run `git diff --stat <BASE>`.
- Work out authorship, and say whether the change is mine and what decided it.

### 3. Discover rule files and summarize

One subagent gets `BASE` and the scope commands, and does two things.

First, it finds the rule files with the discovery command from the harness notes and keeps each one whose owning directory contains a changed file at any depth (the root always counts), plus any extra scoping the harness notes give. It returns the kept paths, not their contents, grouped by owning directory.

Second, it summarizes what the branch does from `git diff <BASE>`, `git log --oneline <BASE>..HEAD` and `git status --porcelain` (to note uncommitted files). It describes what the code does, not what it was meant to do.

Pass both to the reviewers as is.

### 4. Parallel review

Launch one reviewer per lens, all five at once: Correctness, Security, Rules compliance, Performance, and Simplicity / idiom. Each gets the criteria path, its lens, the rule-file paths and summary from step 3, the task, `BASE` and the scope commands, the Authorship instruction if the change isn't mine, and the Merge scope instruction and side diffs if it's a merge.

Each returns findings as `path:line`, tier, lens and a one-line description. The Rules reviewer also returns its catalogs.

### 5. Validate

Launch a validator for each Tier 1 finding, all at once, to confirm adversarially that it's real and worth fixing. E.g. if a reviewer says a variable isn't defined, check that it isn't. For a simplicity finding, check the replacement doesn't lose behaviour a higher-ranked criterion needs. For a rule finding, only check that the quoted rule is in the quoted file and the quoted text is in the diff.

A validator gets the criteria path, the finding, `BASE` and the scope commands, the task, the Authorship instruction if the change isn't mine, and the Merge scope instruction and side diffs if it's a merge.

### 6. Filter

Drop findings that failed validation, anything on the false-positive list, Tier 2 findings from Correctness, Security or Performance, and duplicates. If the change isn't mine, also drop anything based on my global instructions. If two findings conflict on the same code, keep the higher-ranked lens. Nothing else is a reason to drop a finding, including an explanation of why the code is that way.

### 7. Report findings in chat

Print the report as plain markdown with nothing before it. `build` parses this format.

If `build` invoked this review, the report isn't your final answer. Don't end the message on it: follow it in the same message with build's Gate line and the start of the step it names.

With no findings, one catalog line per catalog from the Rules lens:

```markdown
## Code review

No issues found.

Catalog: <rule>: <governed set>, all compliant.
```

With findings:

````markdown
## Code review

Found N issue(s) across M file(s).

Catalog: <rule>: <governed set>, <n> compliant, <n> flagged below.

---

### `<path>`

#### 1. <Reason tag>: <one-line description>

**Where:** `<path>:<line>` (or `<path>:<start>-<end>`)

**Why:** <one or two sentences on what goes wrong and when>

**Fix:** <prose on the same line, or a fenced replacement block on the next line>

---

#### 2. <Reason tag>: <one-line description>

…

---
````

- One catalog line per catalog, compliant ones included.
- Files in path order, findings in line order, numbered 1 to N across the whole report.
- The reason tag is the lens (Correctness, Security, Rules, Performance or Simplicity), with `(in-passing)` after it for Tier 2.
- Where: plain `path:line`, not GitHub URLs.
- Why: for a rule finding, quote the rule and its file.
- Fix: a fenced replacement only if it fully fixes the finding and is small (under 6 lines, one place). Otherwise prose. Leave it out if there's no concrete fix.

## Notes

The review is read-only, subagents included. Don't post anything to GitHub. Read-only `gh` lookups are fine.
