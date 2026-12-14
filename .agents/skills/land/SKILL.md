---
name: land
description: PR merge driver. Use to get an open PR merged.
disable-model-invocation: true
---

# Land

Take a pull request all the way to merged, then clean up the tickets it resolves.

Invoking this means I'm OK with you marking the PR ready, pushing small fixes and rebases, replying to review comments, merging and moving tickets. Anything bigger than a small fix is a **stop**: hand back instead of guessing.

Read [harness/claude-code.md](harness/claude-code.md) or [harness/riffer.md](harness/riffer.md) first, for whichever harness you're in. If the repo has `openspec/config.yaml` at its root, also read [openspec.md](openspec.md) and follow it wherever it adds to a step.

## Inputs

- The PR: a URL, `#<n>` or `<n>`. Without one, use the current branch's PR. If there's no PR, stop and tell me to run `launch` first.
- Patience: how long the PR can sit with nothing happening (no push, review, comment or CI result) before handing back. Default 24 hours, or my number (e.g. `/land 123 patience 3d`).
- The fix cap: the most fix pushes before handing back. Default 3. Rebases don't count.

## What counts as small

A fix is small when the problem and the fix are both obvious, it fits in one sentence, it doesn't change behaviour beyond what was asked, and it stays inside the files the PR touches (plus a lockfile, snapshot or test it needs, or a one-line change a reviewer spelled out).

Usually small: lint, format and type errors, missing imports, a typo or rename a reviewer asked for, a nit, a test case a reviewer spelled out, an intended snapshot update, a lockfile or test expectation a rebase shifted.

Usually a stop: a change of design or scope, a question that needs my opinion, disagreeing with a person, a failure that isn't clearly this PR's fault, and anything touching data migrations, security or public API shape that the PR didn't already mean to change.

## Steps

### 1. Preflight (once)

- `gh pr view <n> --json number,url,title,body,state,isDraft,headRefName,baseRefName,headRefOid,isCrossRepository,maintainerCanModify,closingIssuesReferences,commits`. If it's `MERGED`, skip to step 4. If it's `CLOSED`, stop.
- If the base isn't the default branch, stop and tell me to land the parent first.
- A fork without push access (`isCrossRepository` and not `maintainerCanModify`) can still be merged if it's green, but anything that needs a push is a stop.
- If the working tree is dirty, stop and tell me. Don't stash. Otherwise get onto the PR branch the way the harness notes say.
- Collect the tickets now, while the PR body and branch still exist. A ticket is resolved by this PR if it's in `closingIssuesReferences`, follows a closing phrase ("Closes", "Fixes", "Resolves"), or is a key-style reference (`ABC-123`) in the branch name, title or a commit subject. Any other reference is just mentioned.
- Note open PRs stacked on this branch (`gh pr list --base <headRefName> --state open`) for the report.
- Merge method and mechanism: use what the repo's rule files or `CONTRIBUTING` say (a method, a merge queue, a label or comment a bot acts on). If they don't say, work it out from the repo's config and prefer squash, then merge, then rebase.
- If it's a draft, `gh pr ready <n>`.
- Report the PR, its base, the merge method and the tickets.

### 2. The landing loop

Each pass refreshes the PR, deals with what's blocking it, then merges, waits or stops. Batch every small fix from a pass into one push.

#### 2a. Refresh

- `gh pr view <n> --json state,headRefOid,mergeable,mergeStateStatus,reviewDecision,reviewRequests,latestReviews,reviews,comments,statusCheckRollup`
- Unresolved review threads:

  ```bash
  gh api graphql -F owner='{owner}' -F repo='{repo}' -F n=<n> -f query='
    query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$n){
      reviewThreads(first:100){nodes{id isResolved isOutdated path line
        comments(first:50){nodes{databaseId author{login __typename} body createdAt url}}}}}}}'
  ```

- `MERGED` (a queue or someone else landed it): go to step 4. `CLOSED`: stop.

#### 2b. Triage feedback

Feedback is anything a reviewer has said that you haven't handled yet: unresolved threads whose last comment isn't mine (`gh api user -q .login`, or ending in my signoff), `CHANGES_REQUESTED` reviews and review bodies with something to act on, and top-level comments since my last reply or push. A bot is an account whose `__typename` is `Bot` or whose login ends in `[bot]`. If you're not sure, treat it as a person.

- A small fix: make it (2e), then reply.
- A question the code answers: answer it if it's a bot. If it's a person, stop, because that answer is mine to write.
- A wrong bot suggestion: reply briefly with why.
- Already addressed or outdated: reply with the commit that dealt with it, or say it's outdated if it's a bot. For a person with no such commit, list it in the report.
- Anything else: stop, and quote the comment.

A reply to a person is only the full SHA of the commit that fixed their point, with no prose and no signoff. A reply to a bot is a short line on what changed (with the SHA) or why not. Reply in the thread with `gh api repos/{owner}/{repo}/pulls/<n>/comments/<databaseId>/replies -f body=...`, or at the top level with `gh pr comment`. Resolve a bot's thread once it's dealt with, but never a person's.

#### 2c. Triage CI

For each failing check, read the failed log (`gh run view <run-id> --log-failed`) far enough to name the actual error. Hand long logs to a subagent that returns the error lines and its diagnosis.

- Flaky or infrastructure (a timeout, network, a runner error, a test unrelated to the diff that passes on the base): `gh run rerun <run-id> --failed`, once per check. A second failure is a stop.
- Caused by this PR and small: fix it (2e).
- Anything else: stop, with the log excerpt.

#### 2d. Rebase when it's what's blocking

A rebase reruns CI and can dismiss approvals, so only rebase on `DIRTY`, or on `BEHIND` once nothing else is blocking.

Follow the `rebase` skill ([SKILL.md](../rebase/SKILL.md)) onto `origin/<baseRefName>`, except: only resolve conflicts where both sides' intent survives without a judgement call (imports, adjacent edits, lockfiles, changelogs), and otherwise `git rebase --abort` and stop instead of asking.

#### 2e. Apply small fixes

- At the fix cap, stop instead.
- Make the fixes and run lint, typecheck and the tests for the touched files. If that fails and the fix isn't small, stop.
- Commit the way `launch` does, as new commits (never amend), e.g. `fix: address review feedback`. Push, and count it against the cap. Then post the replies from 2b.
- If you pushed for a person's `CHANGES_REQUESTED`, or the push dismissed an approval, re-request their review with `gh pr edit <n> --add-reviewer <login>`.

#### 2f. Merge, wait, or stop

- Ready: `mergeStateStatus` is `CLEAN` or `HAS_HOOKS`, required checks pass, `reviewDecision` is `APPROVED` or empty, and no feedback is left. Refresh (2a) once more, then `gh pr merge <n> --<method> --delete-branch`, or the mechanism from preflight.
  - Only trigger the mechanism here. Never set up auto-merge, a queue or a merge label early, even if it would wait for approval.
  - In a merge queue, keep looping until it's `MERGED`.
  - If the merge command errors, check `gh pr view <n> --json state` first. gh can merge and then fail on the local branch. If the remote branch is still there, `git push origin --delete <headRefName>`.
  - Never use `--admin`, get around branch protection or dismiss a review.
- Review required but nobody's assigned (`REVIEW_REQUIRED`, no `reviewRequests`, no reviews): stop and ask me who should review.
- Waiting on CI or people: run the bundled [wait-for-pr](wait-for-pr) with the PR and a deadline of now plus the patience, the way the harness notes say. Every wait gets a fresh deadline. Don't `sleep` or watch checks yourself, and go straight to the waiter after a push, rebase, label or `gh pr ready`. It prints one line:
  - `changed`: next pass (2a).
  - `idle`: patience ran out. Stop and say what the PR is waiting on.
  - `error <message>`: stop with the message.

### 3. Stopping

Leave the branch and PR as they are (abort any rebase in progress) and hand back as Reporting says. Don't comment on GitHub about it.

### 4. Clean up tickets

Only once the PR is `MERGED`.

Use whatever tools this session has for each ticket's tracker. If there aren't any, list each ticket and the move you'd make instead. For each resolved ticket:

- Fetch it. Drop false matches (`UTF-8`, `SHA-256`, a PR number) without comment.
- If it's already done, skip it.
- Otherwise move it to done, or close it as completed. Prefer a state called `Done` and never use a won't-do state (`Won't Do`, `Cancelled`, `Duplicate`). If there's no move or more than one, leave it and list the options.
- Comment `Landed in <PR url>.` with my signoff.

Leave mentioned tickets alone.

Then `git fetch origin --prune`, get off the branch the way the harness notes say, and `git branch -D` it if its tip matches the PR's final `headRefOid`. If it has commits the PR never saw, keep it and say so.

## Reporting

### Landed

- The PR URL, merge method and merge commit SHA.
- Fixes pushed (one line each, with SHA), rebases and reruns.
- Feedback handled and how.
- Tickets moved (with the new state), skipped, or left alone (mentioned, ambiguous with the options, or no tools).
- Stacked PRs that now need landing.
- Local cleanup.
- If you had to work out the merge mechanism from config, the line to add to the repo's rule files.

### Stopped

Why it stopped and what you need from me, quoting the comment, log excerpt or conflicting hunk. Then the PR's state (CI, reviews, mergeability), what this run already did, and that `/land` picks up where it left off.
