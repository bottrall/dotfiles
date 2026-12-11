---
name: build
description: Autonomous build loop. Use this to create high quality PRs.
disable-model-invocation: true
---

# Build Loop

Drive a task to a green, launched PR autonomously. One cycle is: **build → review → launch + CI**. A HIGH SIGNAL review finding or CI failure sends the loop back to build with the specifics; in-passing findings are fixed without a cycle; a clean review followed by green CI ends it.

Before starting, read the harness notes for the harness you're running in — [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer. Wherever a step below defers to the harness notes, follow them.

This loop is **fully autonomous**. It never pauses between phases, and it pushes and opens a **draft** PR on its own. Run it only on a feature branch you're happy to push from. It surfaces to me exactly twice: on success, or when it stops because the cycle cap was reached (or it's genuinely blocked).

## Inputs

- **The task**: the text passed when invoking the skill. If none was passed, use the task established in the current conversation. If neither is clear, that's the one time to stop and ask me what to build.
- **Cycle cap**: max number of build cycles before handing back. Default **3**. Honor an explicit override if I gave one.

Before starting, set up progress tracking for the phases below as the harness notes say. Track a single **cycle counter** starting at 1. Every return to Phase 2 — whether triggered by review findings or CI failure — increments it. When the counter would exceed the cap, stop and hand back instead of looping.

## Criteria

The work is graded by the `inspect` skill against its [criteria.md](../inspect/criteria.md) — ranked lenses, the two-tier bar, and the false-positive list. Read it before writing any code and hold it **verbatim** — it's exactly what the review applies, so you can self-review against the same bar.

## Ticket

A ticket is an issue in whatever tracker the task references — a URL, a key, or an issue number. Its content is the task.

Carry out each ticket step with whatever tools this session has for that tracker — an MCP server, a CLI, or the like. Without any, build from any task text given alongside the reference — a bare reference means asking me for the task — and skip the bookkeeping.

- **Preflight:** read it, then claim it — assign it to me only if it has no assignee; if someone else holds it, leave it. Move it to **in progress** — only from a not-started state, into an in-progress one (prefer one named `In Progress`).
- **On success** (4b): move it to **in review** — only from an in-progress state that isn't already a review state, into one whose name contains "review" (`In Review`, `Code Review`, …). A hand-back leaves it where it is.

Pick each state by what it means, not by a transition's name. Never move it to done — that happens on merge. No fitting state, or more than one candidate → leave it.

Bookkeeping never blocks the loop — if a step fails, carry on. Every report (preflight, success, hand-back) states the ticket's assignee, its state, and anything skipped and why.

## Phase 1 — Preflight (once)

- Detect the default branch: `git symbolic-ref refs/remotes/origin/HEAD` (e.g. `main`).
- **If the task is a ticket:** do its preflight steps per [Ticket](#ticket).
- Pick the branch and its base:
  - **The current branch is the default branch:** the branch is a new feature branch with a short kebab-case name derived from the task — prefixed with the ticket's key when its tracker links branches and PRs by key. Never build directly on the default branch. Its base branch is the default branch.
  - **Already on a feature branch:** the branch is this one. Its base branch is whatever it's stacked on. Determine it exactly as the `inspect` skill's Review scope section ([SKILL.md](../inspect/SKILL.md)) defines.
- Get onto the branch as the harness notes say.
- Report the branch and its base, plus anything the harness notes add.

The base branch is what the review diffs against and what the PR targets.

## Phase 2 — Build

Do the work for this cycle in this session:

1. **Read the rule files.** Before editing a file, read every rule file that governs it — the rule files the harness notes name, at the repo root **and in every directory between the root and that file**, as the `inspect` skill's "Discover rule files" step defines. Nested ones are easy to miss and just as binding — the Rules compliance lens audits against exactly those.
2. **Do the work:**
   - **Cycle 1:** implement the task.
   - **Cycle > 1:** resolve exactly the blockers carried back from the previous phase — the review findings and/or CI failures — and apply any in-passing list carried alongside them. Fix precisely those (plus whatever is strictly necessary to make the fix correct) without regressing anything already working.
3. **Self-review** the diff against every lens at the stated bar — see "For the builder" in the criteria. The review sees only the diff, so anything a reader needs to know must be visible in the code itself.
4. **Verify locally.** Run automatic fixes (formatters/linters) & the tests that exercise the files you changed (the touched spec/test files and anything obviously covering them). A failing test is fixed in this cycle, not left for CI to discover — a CI round is the most expensive way to find it.

Leave the changes uncommitted — the review reads staged + unstaged work, and the launch phase handles committing.

## Phase 3 — Review (gates the loop)

Run the `inspect` skill exactly as written, started as the harness notes say, with the task from Inputs verbatim — my words or the ticket's content — on every cycle, never "fix these findings". It owns the review end to end, including keeping this session's account of the build out of it, and prints its report; that report is the sole input to the gate below. Phase 1 guarantees its preflight will not stop on the default branch.

Because **every HIGH SIGNAL finding sends the loop back to Phase 2**, the review's bar and validation pass are what keep a false positive from burning a cycle.

### Gate

Read the report the `inspect` skill printed. A finding's heading carries its tier: no suffix means HIGH SIGNAL, `(in-passing)` means Tier 2.

Act on the report exactly as printed. Never drop, downgrade, or reinterpret a finding because of why you built it that way — the review's validation pass is the only appeal.

- **"No issues found":** proceed to Phase 4.
- **In-passing findings only:** apply them now — small, policy-level edits of the kind the criteria's Tier 2 names, already located precisely by the review. This does not increment the cycle counter. Run the project's lint and typecheck entry points (`bin/lint`, `bin/typecheck`, or their equivalents) plus the touched tests, then proceed to Phase 4.
- **HIGH SIGNAL findings, and the cycle counter is below the cap:** increment the counter and loop back to Phase 2 with the findings (grouped `path:line`, with reason tag and description, exactly as printed) **plus any in-passing list** — resolve the blockers and apply the in-passing fixes in the same visit.
- **HIGH SIGNAL findings, and the cycle counter is at the cap:** stop. Hand back per the report format — do not launch.

## Phase 4 — Launch + CI

### 4a. Launch

Run the `launch` skill, started as the harness notes say, and follow it to commit, push, and open or update the draft PR, with these overrides:

- `<base-branch>` is the one from Phase 1 — skip launch's own base-branch detection. Its default-branch stop can't fire; Phase 1 guarantees a feature branch.
- **Task is a ticket:** reference it in the body (under Problem when using launch's format) with a closing keyword — `Closes <reference>`, in the form its tracker recognises.

When it prints the PR URL, carry on to 4b — don't stop there.

### 4b. Monitor CI

- Watch the checks to completion: `gh pr checks <number> --watch` (fall back to polling `gh pr checks <number>` every ~30s if `--watch` is unavailable). Allow a short retry for checks to register after the push.
- **No checks configured:** note it — there's nothing gating — and treat CI as passed.
- **All pass:** take any on-green step the harness notes add, move the ticket (if the task is one) to in review per [Ticket](#ticket), then done → success report.
- **Any fail:** gather concrete failure detail — `gh pr checks <number>` plus the failing job's logs (`gh run view <run-id> --log-failed`).
  - Cycle counter **below** the cap: increment it and loop back to Phase 2 with the CI failure detail (the next cycle re-runs the full review before re-launching).
  - Cycle counter **at** the cap: stop and hand back.

## Reporting

### Success

State that the loop finished clean: cycles used, review clean, CI green, and the PR URL, plus anything the harness notes add.

### Hand-back (cap reached or blocked)

Say plainly why it stopped and what's left for me. If it stopped on **review findings**, print them in the `inspect` skill's report format under this heading:

> ## Build loop — stopped at cycle cap
>
> Ran N cycle(s). Unresolved review findings:
>
> ---
>
> ### `<path>`
>
> #### 1. <Reason tag> — <one-line description>
>
> **Where:** `<path>:<line>` (or `<path>:<start>-<end>`)
>
> **Why:** <one or two sentences on what goes wrong and when>
>
> **Fix:** <prose on the same line, or a fenced replacement block on the next line>
>
> ---
>
> #### 2. <Reason tag> — <one-line description>
>
> **Where:** `<path>:<line>`
>
> **Why:** …
>
> **Fix:** …
>
> ---
>
> ### `<next path>`
>
> #### 3. <Reason tag> — <one-line description>
>
> …
>
> ---

Layout rules:

- **Sections.** One `###` heading per file, files ordered by path, findings within a file in ascending line order. A `---` rule follows the summary line and closes every finding, so every boundary — finding to finding, file to file — is a horizontal rule.
- **Numbering.** Sequential across the whole report (1…N), not per file, so any finding can be referred to as "finding 3".
- **Heading.** The reason tag is the lens name (Correctness, Security, Rules, Performance, Simplicity), then the one-line description.
- **Where.** `path:line` refs (clickable) — never GitHub blob URLs.
- **Why.** What goes wrong and when. For a rule finding, quote the rule and its file path here.
- **Fix.** Small self-contained fix: a fenced block with the replacement, only if applying it fully resolves the finding. Larger/multi-location fixes: describe in prose. If there is no concrete fix to suggest, omit the line.
- One finding per unique issue; no duplicates.

If it stopped on **CI failure**, report which checks failed, the key log excerpts, cycles used, and the PR URL.

## Notes

- This skill never posts review findings to the PR or any ticket — beyond the ticket bookkeeping, the only writes are the push and the draft PR in Phase 4, plus any on-green step the harness notes add.
- The review scope always covers the full branch diff each cycle, so fixes can't silently regress previously-clean code.
