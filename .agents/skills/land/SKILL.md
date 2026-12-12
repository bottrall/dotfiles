---
name: land
description: PR merge driver. Use to get an open PR merged.
disable-model-invocation: true
---

# Land

Take a pull request all the way to merged, then clean up the tickets it resolves.

This skill runs on its own within a small-fix boundary. Invoking it means I'm OK with it marking the PR ready, pushing fixes and rebases, replying to review comments, merging, and moving tickets. Anything bigger than a small fix is my call, so it stops and hands back instead of guessing.

Before starting, read the harness notes for the harness you're running in: [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer.

## Inputs

- The PR: a URL, `#<n>` or `<n>` passed in when the skill was invoked. Without one, use the current branch's PR (`gh pr view`). If there's no PR, stop and tell me to run `launch` first.
- Patience: how long the PR can sit with nothing happening (no push, review, comment or CI result) before handing back. Default 24 hours. The clock restarts whenever something changes. Use my number if I gave one (e.g. `/land 123 patience 3d`).
- The fix cap: the most fix pushes (for CI or feedback) before handing back. Default 3. Rebases don't count.

Keep track of the fix counter and which feedback items you've already handled.

## What counts as small

A fix is small when all of these are true. Otherwise it's a **stop**.

- The intent is clear. The failing check or the reviewer says exactly what's wrong, and there's one obvious right fix.
- You can describe it in one sentence, and a reviewer wouldn't need to re-review the reasoning behind it.
- It stays inside the PR's footprint: the files the PR already touches, plus anything strictly needed (a lockfile, a snapshot, a test), or a one-line change a reviewer spelled out.
- It doesn't change behaviour beyond what was asked.

Usually small: lint or format failures, type errors and missing imports in this PR's code, a typo or rename a reviewer asked for, a nit, a test case a reviewer spelled out, an intended snapshot update, a lockfile regenerated after a rebase, a test expectation the rebase legitimately shifted.

Usually a stop: a change of design or approach, new scope, a reviewer question that needs my opinion, disagreeing with a human reviewer, a failure that isn't clearly this PR's fault or isn't clearly understood, and anything touching data migrations, security or public API shape that the PR didn't already mean to change.

## Steps

### 1. Preflight (once)

- `REPO=$(gh repo view --json nameWithOwner -q .nameWithOwner)` and `ME=$(gh api user -q .login)`.
- `gh pr view <n> --json number,url,title,body,state,isDraft,headRefName,baseRefName,headRefOid,isCrossRepository,maintainerCanModify,closingIssuesReferences,commits`.
  - Already `MERGED`: skip to step 4.
  - `CLOSED`: stop and tell me.
- Stacked PR (the base isn't the default branch, from `git symbolic-ref --short refs/remotes/origin/HEAD`): stop and tell me to land the parent first. Merging into a parent branch isn't landing.
- Fork without push access (`isCrossRepository` and not `maintainerCanModify`): note that rebases and fixes are off the table. You can still merge if everything's already green, but stop on anything that needs a push.
- If the working tree is dirty, stop and tell me to commit or set the changes aside. Never stash them yourself. Otherwise get onto the PR branch the way the harness notes say.
- Collect the linked tickets now, while the PR body and branch still exist (step 4 needs them). Look for ticket references (issue numbers, keys or URLs, in whatever tracker the repo uses) in the branch name, title, body and commit messages, plus any `closingIssuesReferences` GitHub reports. A ticket is resolved by this PR if it's a key-style reference (`ABC-123`) in the branch name, title or a commit subject, if it follows a closing phrase ("Closes", "Fixes", "Resolves", a tracker field), or if it's in `closingIssuesReferences`. Everything else ("related to", "follow-up to #12") is just mentioned.
- Open PRs stacked on this branch: `gh pr list --base <headRefName> --state open --json number,title,url`. Note them for the report. GitHub retargets them when the branch is deleted, and they'll probably need a rebase.
- Merge method: if the repo's rule files or `CONTRIBUTING` say which method to use, use that. Otherwise check `gh repo view --json squashMergeAllowed,mergeCommitAllowed,rebaseMergeAllowed` and prefer squash, then merge, then rebase.
- Merge mechanism: if the repo merges through something other than `gh pr merge` (a merge queue, auto-merge, a label or comment a bot acts on), use that instead of `gh pr merge` in 2f. Check the repo's rule files first. Only if they don't say, work it out from the repo's config and docs, and note it for the report.
- Draft: `gh pr ready <n>`. This notifies reviewers, which is part of landing.
- Report the PR, its base, the merge method and the linked tickets.

### 2. The landing loop

Each pass refreshes the PR's state, deals with whatever's blocking it, and then merges, waits or stops. Batch every small fix from a pass (feedback and CI together) into one push, so each push only costs one CI run.

#### 2a. Refresh

- `gh pr view <n> --json state,isDraft,headRefOid,mergeable,mergeStateStatus,reviewDecision,reviewRequests,latestReviews,reviews,comments,statusCheckRollup`
- Unresolved review threads:

  ```bash
  gh api graphql -F owner="${REPO%/*}" -F repo="${REPO#*/}" -F n=<n> -f query='
    query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$n){
      reviewThreads(first:100){nodes{id isResolved isOutdated path line
        comments(first:50){nodes{databaseId author{login __typename} body createdAt url}}}}}}}'
  ```

- `MERGED` (a merge queue or someone else landed it): go to step 4. `CLOSED`: stop.

#### 2b. Triage feedback

Feedback is anything a reviewer (human or bot) has said that hasn't been dealt with yet:

- Unresolved review threads where the last comment isn't mine (from `$ME`, or ending in my signoff).
- Reviews in `CHANGES_REQUESTED`, and review bodies with something to act on.
- Top-level PR comments posted since my last reply or since the PR was last pushed.

On the first pass that's every unhandled item, not just new ones. Skip anything already in the handled set. Note who wrote each item. A bot is an automated account (GraphQL `author.__typename` is `Bot`, or the login ends in `[bot]`), e.g. CodeRabbit or Copilot. Everyone else is a person, and if you're not sure, treat them as a person.

Sort each item using What counts as small:

- A small fix: make it (2e), then reply on the thread.
- A factual question the code answers: if it's from a bot, reply with the answer. If it's from a person, **stop**. Answering takes prose, and that's mine to write.
- A bot suggestion that's wrong: reply briefly with why, and move on.
- Already addressed or outdated (`isOutdated` and the concern no longer applies): if a commit on this PR dealt with it, reply with that commit. Otherwise, reply saying so if it's a bot, or list it in the report if it's a person.
- Anything else (design pushback, scope, a question for me, a person I'd disagree with): **stop**, and quote the comment.

A reply to a person is the full SHA of the commit that fixed their point, and nothing else. No prose, no signoff, and no reply at all in any other case. GitHub shows the SHA as a link.

A reply to a bot is short prose: what changed and the SHA, or why not. These go out under my name without me seeing a draft, so they end with the signoff from my global instructions.

Reply in the thread with `gh api repos/$REPO/pulls/<n>/comments/<comment databaseId>/replies -f body=...`, or at the top level with `gh pr comment <n> --body`. Don't resolve a human reviewer's thread, because that's their call. Do resolve a bot's thread once its point is fixed or answered.

After pushing fixes for a person's `CHANGES_REQUESTED`, ask them to review again: `gh pr edit <n> --add-reviewer <login>`.

#### 2c. Triage CI

For each failing check in `statusCheckRollup`, pull the failed log with `gh run view <run-id> --log-failed` (the run id is in the check's link). Read enough to name the actual error, not just the job. For long logs, hand the reading to a subagent that returns the error lines and what it thinks went wrong.

- Flaky or infrastructure (timeouts, network, runner errors, a test unrelated to the diff that passes on the base branch): `gh run rerun <run-id> --failed`, once per check per run. If it fails again, that's a stop.
- Caused by this PR and small: fix it (2e).
- Anything else: **stop**, with the log excerpt.

#### 2d. Rebase when it's what's blocking

Only rebase when you need to. A rebase reruns CI and can dismiss approvals.

- `mergeStateStatus: DIRTY` (conflicts): rebase now.
- `BEHIND`: only rebase once nothing else is blocking (CI green, approved, feedback handled), because that's when it matters.

Follow the `rebase` skill ([SKILL.md](../rebase/SKILL.md)) with three changes. Rebase onto `origin/<baseRefName>`. Only resolve conflicts where the fix is mechanical, meaning both sides' intent survives without a judgement call (imports, adjacent edits, regenerated lockfiles, changelogs). For anything else, `git rebase --abort` and **stop** instead of asking. Run the lint, typecheck and tests covering the conflicted files before force-pushing with `--force-with-lease`. Then go straight back to the waiter (2f).

#### 2e. Apply small fixes

- If the fix counter is at the cap, **stop** instead.
- Make the fixes, then run the project's lint and typecheck commands (`bin/lint`, `bin/typecheck` or whatever the project uses) and the tests covering the touched files. If something fails locally and you can't fix it small, that's a **stop**.
- Stage and commit the way the `launch` skill does: file paths only, staging and committing as separate commands, and a Conventional Commits message through a HEREDOC (e.g. `fix: address review feedback`) with the commit trailer. Always new commits, never amends.
- `git push`, and add one to the fix counter. Then post the replies from 2b.

Pushing can dismiss existing approvals under branch protection. If it does, ask the approvers to review again.

#### 2f. Merge, wait, or stop

- Ready to merge: `mergeStateStatus` is `CLEAN` (or `HAS_HOOKS`), required checks pass, `reviewDecision` is `APPROVED` or empty, and there's no unhandled feedback. Run 2a once more right before merging in case a comment just came in. Then `gh pr merge <n> --<method> --delete-branch`, or use the merge mechanism you found in preflight.
  - Whatever the mechanism, triggering it is the merge. Only do it here, once the PR is ready. Don't set it up early, even if the mechanism would hold the PR until it's approved. Doing it early tells reviewers the PR is cleared, and it merges the moment an approval comes in, with no final check.
  - Merge queue: gh queues the PR instead of merging it. Keep looping until it's `MERGED`. If it gets kicked out, the next pass will find out why.
  - If the command errors, check `gh pr view <n> --json state` before treating it as a failure. gh can merge fine and then fail to switch or delete the local branch. If the remote branch is still there, `git push origin --delete <headRefName>`.
  - Never use `--admin`, never get around branch protection, and never dismiss anyone's review.
- Review required but nobody's on it (`REVIEW_REQUIRED` with no `reviewRequests` and no reviews): **stop** and ask me who should review.
- Waiting, on CI or on people: run the bundled [wait-for-pr](wait-for-pr) from this skill's directory, with the PR and a deadline of now plus the patience, the way the harness notes say. Every wait gets a fresh deadline, which is what restarts the patience clock. Don't `sleep` or watch checks yourself. After `gh pr ready`, a label, a push or a rebase, go straight to the waiter. It prints one line:
  - `changed`: start the next pass (2a).
  - `idle`: patience ran out with nothing changing. **Stop** and say what the PR is waiting on.
  - `error <message>`: gh can't read the PR. **Stop** with the message.

### 3. Stopping

When a step says **stop**, leave the branch and PR as they are (abort any rebase in progress), and hand back as described in Reporting. Don't comment on GitHub to say you've stopped. The stop is for me.

### 4. Clean up tickets

Only once the PR is `MERGED`.

Use whatever tools this session has for each ticket's tracker (an MCP server, a CLI, or similar). If there aren't any, don't write anything to that tracker. Just list each ticket and the move you'd have made, so I can do it. For each ticket resolved by this PR:

- Fetch it. A reference that isn't a real ticket is a false match (`UTF-8`, `SHA-256`, a PR number), so drop it without comment.
- Already done (often the tracker or an integration closed it on merge): skip it.
- Otherwise move it to a done state, or close it as completed if the tracker closes rather than moves. Prefer a state called `Done`, and never use a won't-do state (`Won't Do`, `Cancelled`, `Duplicate`). If there's no such move from where it is, or more than one option, don't guess. Leave the ticket and list its options in the report.
- After moving it, comment `Landed in <PR url>.` with my signoff.

Leave mentioned tickets alone and list them in the report.

Local: `git fetch origin --prune`. Get off the branch first, the way the harness notes say, because git won't delete the branch you're on. Then, if the local branch's tip matches the PR's final `headRefOid`, delete it with `git branch -D` (safe once it's merged, and squash merges make `-d` refuse). If it has commits the PR never saw, keep it and say so.

## Reporting

### Landed

- The PR URL, merge method and merge commit SHA (`gh pr view <n> --json mergeCommit`).
- Fixes pushed (one line each, with SHA), rebases done and reruns triggered.
- Feedback handled: what you replied to and how.
- Tickets: moved to done (with the new state), skipped (already done), or left alone (mentioned, ambiguous with the options, or no tools for the tracker with the move to make).
- Stacked PRs that were retargeted and now need landing.
- Local cleanup done.
- If you had to work out the merge mechanism from config, the one line to add to the repo's rule files so the next run doesn't have to.

### Stopped

Say plainly why it stopped and what you need me to decide or do. Quote the comment, the log excerpt or the conflicting hunk. Then give the PR's current state (CI, reviews, mergeability), what this run already did, and that `/land` will pick up where it left off once I've dealt with it.
