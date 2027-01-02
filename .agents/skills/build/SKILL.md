---
name: build
description: Autonomous build loop. Use this to create high quality PRs.
disable-model-invocation: true
---

# Build Loop

Take a task all the way to a green, launched PR on your own. One cycle is build, review, then launch and CI. A clean review and green CI end the loop.

Read [harness/claude-code.md](harness/claude-code.md) or [harness/riffer.md](harness/riffer.md) first, for whichever harness you're in. If the repo has `openspec/config.yaml` at its root, also read [openspec.md](openspec.md) and follow it wherever it adds to a phase.

The loop pushes and opens a draft PR by itself. Apart from the Phase 1 report, only come back to me at the end: on success, at the cycle cap, or when blocked.

Blocked means missing access, an action that's irreversible or touches production, or requirements that contradict each other. A design decision isn't blocked. Pick the option you'd recommend, keep going, and list it under **Decisions to check** in the PR body and the final report.

## Inputs

- The task: the text passed in, or the task from the current conversation. If neither is clear, stop and ask what to build.
- The cycle cap: default 5, or my number.

The cycle rule: when a HIGH SIGNAL finding or a CI failure sends the loop back, go back to Phase 2 with the details if you're under the cap, and hand back if you're at it.

## Criteria

Read the `inspect` skill's [criteria.md](../inspect/criteria.md) before you write any code. The review grades against it.

## Ticket

If the task points at a ticket (a URL, key or issue number), its content is the task. Use whatever tools this session has for that tracker. If there aren't any, build from whatever text came with the reference and skip the bookkeeping. A bare reference with no text means asking me what the task is.

- Preflight: assign it to me if nobody has it, and move it to in progress (preferably `In Progress`) if it's in a not-started state.
- On success (4b): move it to a state with "review" in its name (`In Review`, `Code Review`, …) if it's in progress. A hand-back leaves it where it is.

Pick states by what they mean, not by what a transition is called, and never move it to done (`land` does that). If no state fits or more than one does, leave it. If a bookkeeping step fails, carry on. Every report gives the ticket's assignee and state, plus anything skipped and why.

## Phase 1: Preflight (once)

- Run the [base-branch](../inspect/base-branch) script in the `inspect` skill's directory.
- If the task is a ticket, read and claim it.
- On the default branch, make a feature branch named after the task in kebab-case (prefixed with the ticket key if the tracker links branches by key), based on the default branch. On a feature branch, use it and the base the script printed.
- Get onto the branch the way the harness notes say.
- Report the branch and its base.

## Phase 2: Build

1. Do the work, following the rule files for every file you edit.
   - Cycle 1: implement the task. If it will change the UI, capture the "before" first (see UI proof in 4a).
   - Later cycles: fix the blockers from the last phase and apply any in-passing list that came with them.
2. Review your own diff (see "For the builder" in the criteria).
3. Run the project's formatters and linters on every file you touched, whatever the type (JSON, YAML and Markdown too), plus the tests for the files you changed. If you deleted or moved a path, search the repo's configs (Dockerfiles, CI workflows, CODEOWNERS, build configs) for references to it. Fix every failure.

Leave the changes uncommitted. Launch does the committing.

## Phase 3: Review (gates the loop)

Every cycle, invoke the `inspect` skill. Don't re-run its steps from memory. Give it the task from Inputs verbatim, never something like "fix these findings".

Cycle 1 runs every lens. On a later cycle, also name the lenses to run: each one that raised a blocker, plus any whose criteria the changes since the last review touch. If you're not sure about a lens, include it.

### Gate

The report isn't a stopping point. In the same message, follow it with a line starting `**Gate:**` that gives the outcome and the cycle, e.g. `**Gate:** in-passing only, cycle 1 of 5, so I'm applying them now.` Then start that step in the same message: its first tool call, or the hand-back at the cap. Never end a message on the report.

Act on the report as printed. Don't drop, downgrade or reinterpret a finding because of why you built it that way. A heading without a suffix is HIGH SIGNAL, and `(in-passing)` is Tier 2.

- "No issues found": go to Phase 4.
- Only in-passing findings: apply them, run the checks from Phase 2 step 3, then go to Phase 4. This doesn't add a cycle.
- HIGH SIGNAL findings: apply the cycle rule, taking the findings as printed (with any in-passing list) back to Phase 2.

## Phase 4: Launch + CI

### 4a. Launch

Run the `launch` skill to commit, push, and open or update the draft PR, with these changes:

- `<base-branch>` is the base from Phase 1.
- If the task is a ticket, add a closing keyword the tracker recognises (e.g. `Closes <reference>`) under Problem.
- List any design decisions under **Decisions to check**.
- After a rebase (4b), push with `git push --force-with-lease`.

#### UI proof

If the change affects the UI, the PR description needs visual proof, under Proof. Capture and attach it yourself instead of telling the author to. Pick whichever shows the change best:

- Before and after screenshots when a still shows it, such as layout, styling or copy. Use the same view, data and window size for both. A new screen has no before, so the after is enough.
- A demo video when it only shows in use, such as an interaction, an animation or a flow over several steps.

Take the after shots or the video from the code you're launching, and keep private data out of them. Save captures outside the repo and never commit them. Reference each file in the body by its local path and pass it to `gh pr create` or `gh pr edit` with `--attach <file>`, which uploads it and rewrites the reference. When a later cycle updates the PR, recapture if the UI changed since, and otherwise keep the uploaded links in the body.

If you can't capture or attach it, say why under Proof and in the final report, with what I need to add.

When launch prints the PR URL, carry on to 4b.

### 4b. Monitor CI

- First check `gh pr view <number> --json mergeable`, again after a few seconds while it says `UNKNOWN`. GitHub doesn't run `pull_request` workflows on a conflicted PR, so missing checks wouldn't mean there are none. If it's `CONFLICTING`:
  - Follow the `rebase` skill ([SKILL.md](../rebase/SKILL.md)) onto `origin/<base-branch>`, except: treat an unclear resolution as a design decision instead of asking, and don't push.
  - Go back to Phase 3 for a full review, since what earlier reviews assumed may no longer hold. Not a cycle.
- Give the checks a moment to register, then watch them with `gh pr checks <number> --watch`, the way the harness notes say.
- No checks set up: say so and treat CI as passed.
- All green: do any on-green step from the harness notes, move the ticket to review, and write the success report.
- A failure: read `gh pr checks <number>` and the failing job's log (`gh run view <run-id> --log-failed`).
  - Formatter only: run the formatter, commit and push the way `launch` does. Not a cycle.
  - Infrastructure (a runner crash, network trouble, a timeout unrelated to the diff): `gh run rerun <run-id> --failed`, once per check. Not a cycle, but a second failure is a real one.
  - Anything else: apply the cycle rule with the failure details.

## Reporting

### Success

```markdown
## Build loop: done

- **PR:** <full PR URL>
- **Cycles:** <n> of <cap>
- **Review:** clean
- **CI:** green (or: no checks configured)
- **Ticket:** <assignee, state, anything skipped and why>
- **UI proof:** <screenshots or video attached, what's missing and why, or "no UI change">
- **Decisions to check:** <each design decision made without asking, or "none">
```

Add anything the harness notes add.

### Hand-back (cap reached or blocked)

Say why it stopped and what's left for me. For review findings, print them in the `inspect` report format with its heading and summary line swapped for:

```markdown
## Build loop: stopped at cycle cap

Ran N cycle(s). Unresolved review findings:
```

For a CI failure, give the failing checks, the key log lines, the cycles used and the PR URL. When blocked, say which of the three kinds it was and what you need.

## Notes

Don't post review findings to the PR or to a ticket.
