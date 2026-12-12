---
name: build
description: Autonomous build loop. Use this to create high quality PRs.
disable-model-invocation: true
---

# Build Loop

Take a task all the way to a green, launched PR on your own. One cycle is build, then review, then launch and CI. A HIGH SIGNAL review finding or a CI failure sends the loop back to build with the details. In-passing findings get fixed without a new cycle. A clean review followed by green CI ends the loop.

Before starting, read the harness notes for the harness you're running in: [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer.

The loop is fully autonomous. It pushes and opens a draft PR by itself, and it doesn't stop to ask me anything between phases, so only run it on a feature branch you're happy to push from. Apart from the Phase 1 report, you only come back to me at the end: on success, or with a hand-back if you hit the cycle cap or get blocked.

Blocked means one of three things: missing access, an action that's irreversible or touches production, or requirements that contradict each other. A design decision isn't being blocked. Pick the option you'd recommend, keep going, and list it under **Decisions to check** in the PR body and the final report.

## Inputs

- The task: the text passed in when the skill was invoked. If there wasn't any, use the task from the current conversation. If neither is clear, that's the one time to stop and ask me what to build.
- The cycle cap: the most build cycles to run before handing back. Default 3, unless I gave a different number.

Keep a cycle counter, starting at 1. When a HIGH SIGNAL finding or a CI failure sends the loop back, check the counter. If it's below the cap, add one and go back to Phase 2 with the details. If it's at the cap, stop and hand back.

## Criteria

The `inspect` skill grades the work against its [criteria.md](../inspect/criteria.md). It has the ranked lenses, the two tiers and the false-positive list. Read it before you write any code.

## Ticket

A ticket is an issue in whatever tracker the task points to, via a URL, a key or an issue number. Its content is the task.

Do the ticket steps with whatever tools this session has for that tracker (an MCP server, a CLI, or similar). If there aren't any, build from whatever task text came with the reference and skip the bookkeeping. A bare reference with no text means asking me what the task is.

- Preflight: read the ticket, then claim it. Assign it to me only if nobody's assigned. If someone else has it, leave it. Move it to in progress, but only from a not-started state and only into an in-progress one (preferably one called `In Progress`).
- On success (4b): move it to in review, but only from an in-progress state that isn't already a review state, and only into one with "review" in its name (`In Review`, `Code Review`, …). A hand-back leaves it where it is.

Pick states by what they mean, not by what a transition is called. Don't move it to done, because `land` does that. If no state fits, or more than one does, leave it.

Bookkeeping never holds up the loop. If a step fails, carry on. Every report (preflight, success, hand-back) gives the ticket's assignee and state, plus anything skipped and why.

## Phase 1: Preflight (once)

- Run the [base-branch](../inspect/base-branch) script in the `inspect` skill's directory. It prints the default branch, the current branch and its base.
- If the task is a ticket, do the ticket preflight steps (see [Ticket](#ticket)).
- Pick the branch and its base:
  - On the default branch: make a new feature branch with a short kebab-case name based on the task. Prefix it with the ticket's key if the tracker links branches and PRs by key. Never build straight on the default branch. The base is the default branch.
  - Already on a feature branch: use it. The base is whatever the script printed.
- Get onto the branch the way the harness notes say.
- Report the branch and its base, plus anything the harness notes add.

The review diffs against the base branch, and the PR targets it.

## Phase 2: Build

1. Know which rule files govern each file you edit. The harness notes say how.
2. Do the work.
   - Cycle 1: implement the task.
   - Later cycles: fix the blockers brought back from the last phase (review findings, CI failures or both) and apply any in-passing list that came with them. Fix those and whatever else the fix needs to be correct, without breaking anything that already works.
3. Review your own diff against every lens at the stated bar (see "For the builder" in the criteria).
4. Check it locally. Run the project's formatters and linters on every file you touched, whatever the type (JSON, YAML and Markdown too), plus the tests for the files you changed. If you delete or move a path, search the repo's configs (Dockerfiles, CI workflows, CODEOWNERS, build configs) for references to it. Fix every failure before Phase 3.

Leave the changes uncommitted. The review reads staged and unstaged work, and the launch phase does the committing.

## Phase 3: Review (gates the loop)

Every cycle, invoke the `inspect` skill again, started the way the harness notes say. Don't re-run its steps from memory. Give it the task from Inputs verbatim (my words or the ticket's content), never something like "fix these findings". Its printed report is the only thing the gate below looks at.

### Gate

You can tell a finding's tier from its heading. No suffix means HIGH SIGNAL, and `(in-passing)` means Tier 2.

Act on the report as printed. Don't drop, downgrade, decline or reinterpret a finding because of why you built it that way. The review's validation step is the only place a finding gets challenged.

- "No issues found": go to Phase 4.
- Only in-passing findings: apply them now. They're small, policy-level edits of the kind the criteria's Tier 2 describes, and the review has already pinpointed them. This doesn't add a cycle. Run the project's lint and typecheck commands (`bin/lint`, `bin/typecheck` or whatever the project uses) and the touched tests, then go to Phase 4.
- HIGH SIGNAL findings: apply the cycle rule from Inputs, and take the findings back to Phase 2 as printed (grouped by `path:line`, with the reason tag and description), along with any in-passing list.

## Phase 4: Launch + CI

### 4a. Launch

Run the `launch` skill, started the way the harness notes say, and follow it to commit, push, and open or update the draft PR, with these changes:

- `<base-branch>` is the base from Phase 1, so skip launch's own base-branch step.
- If the task is a ticket, reference it in the body with a closing keyword the tracker recognises, e.g. `Closes <reference>`. Put it under Problem if you're using launch's format.
- If you made any design decisions without asking, list them in the body under **Decisions to check**.

When launch prints the PR URL, carry on to 4b. Don't stop there.

### 4b. Monitor CI

- Watch the checks until they finish with `gh pr checks <number> --watch`, the way the harness notes say. Give the checks a moment to register after the push.
- If there are no checks set up, say so (nothing is gating the PR) and treat CI as passed.
- If everything passes, do any on-green step the harness notes add, move the ticket to in review if the task is one (see [Ticket](#ticket)), then write the success report.
- If anything fails, get the details: `gh pr checks <number>` and the failing job's logs (`gh run view <run-id> --log-failed`). Then:
  - A formatter-only failure (prettier, rubocop autocorrect and the like): run the formatter, then commit and push the way `launch` does. This doesn't count as a cycle.
  - An infrastructure failure (a runner crash, network trouble, a timeout that has nothing to do with the diff): `gh run rerun <run-id> --failed`, once per check. This doesn't count as a cycle either, but if it fails again, treat it as a real failure.
  - Anything else: apply the cycle rule from Inputs with the failure details. The next cycle runs the full review again before re-launching.

## Reporting

### Success

```markdown
## Build loop: done

- **PR:** <full PR URL>
- **Cycles:** <n> of <cap>
- **Review:** clean
- **CI:** green (or: no checks configured)
- **Ticket:** <assignee, state, anything skipped and why>
- **Decisions to check:** <each design decision made without asking, or "none">
```

Add anything the harness notes add.

### Hand-back (cap reached or blocked)

Say plainly why it stopped and what's left for me. If it stopped on review findings, print them in the `inspect` report format, but swap its heading and summary line for:

```markdown
## Build loop: stopped at cycle cap

Ran N cycle(s). Unresolved review findings:
```

If it stopped on a CI failure, say which checks failed and give the key log lines, the cycles used and the PR URL. If you got blocked, say which of the three kinds it was and what you need from me.

## Notes

- This skill doesn't post review findings to the PR or to any ticket. Apart from the ticket bookkeeping, the only writes are the push and the draft PR in Phase 4, plus any on-green step from the harness notes.
- Each cycle reviews the full branch diff, so a fix can't quietly break code that was clean before.
