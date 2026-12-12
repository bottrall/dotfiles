---
name: inspect
description: Multi-agent code review. Use only when asked to review.
---

# Code Review

Review all the changes on the current branch and report the findings in chat.

Before starting, read the harness notes for the harness you're running in: [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer.

## Subagents

Steps 3 to 5 run as subagents, spawned the way the harness notes say. Everything else runs in this session.

## Criteria

Every reviewer and validator is graded against [criteria.md](criteria.md). Read it once yourself so you can merge and filter findings. Give each subagent its absolute path (it's in this skill's directory) and tell it to read the file and hold it verbatim. Pass the path. Don't paste or paraphrase the text.

## Review scope

The review covers everything since the current branch diverged from its base branch (the branch it's stacked on), including staged and unstaged work.

Run the [base-branch](base-branch) script in this skill's directory. If step 1 checked out a PR, pass its number. The script prints the default branch, the current branch, the base and why it picked it, and the merge-base SHA. That SHA is `BASE`. Write it out in full in every command and every subagent prompt, never as a shell variable.

- Unified diff: `git diff <BASE>`
- File list: `git diff --name-only <BASE>`
- Stat: `git diff --stat <BASE>`

Give `BASE` and these commands to every subagent. Don't use a three-dot diff, because it drops uncommitted changes.

## Authorship

My global instructions only apply to the review if I wrote the change. Work this out once, in preflight. First match wins:

1. Open PR (the one step 1 checked out, otherwise the current branch's): it's mine if `gh pr view [<n>] --json author -q .author.login` matches `gh api user -q .login`.
2. No PR: it's mine if `git log --format=%ae <BASE>..HEAD` includes `git config user.email`, or if there are no commits yet (only uncommitted work).

If the change isn't mine, my global instructions file (`<global instructions>`, the harness notes give the path) is out of scope. It still loads into every session and subagent, so give every reviewer and validator this instruction word for word, with the path filled in:

> This change was not written by the user. Your context includes the user's global instructions (`<global instructions>`). They are personal preferences, not this project's rules. Don't cite them, catalog them, or let them anchor a finding at either tier. Judge only against the criteria and the repo's rule files. A rule file tracked in the repo is still binding even if its text matches the global file.

If the change is mine, review as usual.

## Independence

Reviewers and validators judge the diff, not someone's account of it. Each subagent prompt below is a closed list: it gets the items its step names and nothing else.

Never pass on anything from whoever wrote the change, whether quoted, paraphrased or summarised. That includes a PR description and notes on what was intended or deliberately left out. If this session has that context (it always does when `build` runs the review), it stays here. An author's explanation is how a real finding gets argued away before anyone has looked at the code.

The one bit of intent that does get passed on is the task as I stated it: my words or the ticket's content, verbatim. `build` always has one. When I run this skill directly, it's whatever I said the change is for. It's my requirement, not the author's claim to have met it. Give it to the summarizer, every reviewer and every validator. If I didn't give one, pass nothing in its place.

## Steps

### 1. Check out the PR (only if one was passed)

Do this in this session. A subagent's checkout doesn't carry back, and every subagent below needs to see the PR's branch.

- If I passed a PR (URL, `#<n>` or `<n>`), check it out the way the harness notes say.
- With no argument (including when `build` runs the review), review the current branch as it is.

### 2. Preflight

- Work out `BASE` as described in Review scope, and say which base was picked and why.
- Run `git diff --stat <BASE>`.
- Work out authorship as described in Authorship. Say whether the change is mine and what decided it.
- If there are no changes (committed, staged or unstaged), stop and tell me there's nothing to review.
- If the current branch is the default branch, stop and tell me to switch to a feature branch first, even if there are uncommitted changes.

### 3. Discover rule files and summarize

Launch one subagent with `BASE`, the scope commands and the task. It does two things.

First, the rule files. It returns the paths (not the contents) of every rule file that applies to a changed file. The harness notes say what this harness's rule files are: the command that finds them, which directory owns each one, and any extra scoping. Rule files can be at any depth, and a subdirectory's rule file is as binding as the root's.

- Find the candidates with the discovery command from the harness notes.
- Keep a candidate if its owning directory contains at least one changed file at any depth (`git diff --name-only <BASE>`). The repo root always counts. Apply any extra scoping from the harness notes.
- Group the kept paths by owning directory, so reviewers can see which rules cover which files.

Second, the summary. It reads `git diff <BASE>` and `git log --oneline <BASE>..HEAD`, and runs `git status --porcelain` to note which files have uncommitted changes. Then it summarizes what the branch does, going only off the diff and the commits. It describes what the code does, not what it was meant to do or why.

Pass its rule-file list and summary to the reviewers as is. Don't add to them.

### 4. Parallel review

Launch one reviewer per lens, all five at once: Correctness, Security, Rules compliance, Performance, and Simplicity / idiom. Each one gets:

- The criteria's path, to read and hold verbatim.
- The lens it owns. It only reviews through that lens, at the stated bar, and follows the false-positive list.
- The rule-file paths and branch summary from step 3.
- The task, verbatim, if there is one.
- `BASE` and the scope commands.
- If the change isn't mine, the instruction from Authorship, word for word.

Each reviewer returns findings tagged with their tier: `path:line`, a reason tag naming the lens, and a one-line description. A Tier 1 finding has to meet the HIGH SIGNAL bar. A Tier 2 finding only needs to be something the owner would plausibly agree with, and only the Rules and Simplicity lenses have a Tier 2. The Rules compliance reviewer also returns the catalog that every rule check ends in (see the criteria): what the rule governs in the diff, a verdict for each item, and the method used when the set is too big to list.

### 5. Validate

Launch a validator for each Tier 1 finding, all at once. Its job is to confirm, adversarially and with high confidence, that the finding is real and worth fixing. E.g. if a reviewer flagged "variable is not defined", check that's actually true in the code. For a simplicity finding, check the suggested replacement doesn't lose behaviour that a higher-ranked criterion needs. For a rule finding, only check correspondence: the quoted rule is in the quoted file, and the quoted text is in the diff. Whether the rule applies was the reviewer's call.

A validator gets the criteria's path, the finding as its reviewer returned it, `BASE` and the scope commands, the task, and the Authorship instruction if the change isn't mine. It checks against the code, never against an explanation of why the code is that way.

Tier 2 findings skip validation. They're classifications, so there's nothing to adversarially confirm.

### 6. Filter

Drop any finding that failed validation, anything on the false-positive list, and any Tier 2 finding from the Correctness, Security or Performance lenses (those lenses don't have a Tier 2). If the change isn't mine, also drop any finding based on my global instructions rather than the criteria or a repo rule file. If two findings conflict on the same code, keep the one from the higher-ranked lens. What's left is the final set of HIGH SIGNAL and in-passing findings.

Those are the only reasons to drop a finding. An explanation of why the code is that way, from the author or from this session's memory of them, isn't one.

### 7. Report findings in chat

Print the report as plain markdown (not quoted), with nothing before it. `build` reads this format, so stick to it.

If no findings survived, print this, with one catalog line for each catalog the Rules lens produced:

```markdown
## Code review

No issues found.

Catalog: <rule>: <governed set>, all compliant.
```

If findings survived, print one block. Each file gets a section, each finding is a numbered heading inside its file's section, and a horizontal rule closes every finding:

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

### `<next path>`

#### 3. <Reason tag>: <one-line description>

…

---
````

Layout rules:

- One `###` heading per file, with files in path order and findings in line order within a file. A `---` rule goes after the summary and catalog lines and after every finding.
- Number findings 1 to N across the whole report, not per file, so I can refer to "finding 3".
- The heading is the reason tag (the lens name: Correctness, Security, Rules, Performance or Simplicity), with `(in-passing)` after it for Tier 2 findings, then a colon and the description.
- One catalog line per catalog, straight after the summary line. A fully compliant catalog still gets a line when the report has findings.
- Where: `path:line` refs so they're clickable. No GitHub blob URLs.
- Why: what goes wrong and when. For a rule finding, quote the rule and its file path.
- Fix: for a small self-contained fix, a fenced block with the replacement, but only if applying it fully fixes the finding. For anything bigger (6+ lines, structural, or in several places), describe it in prose. If there's no concrete fix, leave the line out.
- One finding per issue. No duplicates.

## Notes

- The review is read-only, subagents included. Don't post anything to GitHub (no reviews or comments, through `gh` or any other tool). Read-only `gh` lookups, like the base branch or checking out a PR, are fine.
