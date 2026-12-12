---
name: riffer-subagent
description: Riffer subagent guide. Use before spawning any subagent.
---

# Subagents on riffer

A subagent is a headless riffer run (`riffer -p`) in a background job. It has this session's settings, auth, AGENTS.md and skills, but a fresh context, and only its report comes back.

Spawn one when the subtask's reading would flood this session (reviewing a diff, researching, summarizing a branch), or when subtasks can run in parallel (a reviewer per lens, a validator per finding). Do trivial work, or work that needs context you've built up, in this session. Children are read-only. They report, and this session makes the changes.

## Spawn

One `bash` call with `run_in_background: true` per child, all in the same turn so they run together. Keep fan-outs to five to eight at a time.

Background jobs have an empty stdin, so pass the prompt as an argument, a heredoc or a file. A file is easiest for long prompts:

```bash
timeout 900 riffer -p < /tmp/child-security-prompt.md \
  > /tmp/child-security-report.md 2> /tmp/child-security-err.md
```

- Read the full report from the stdout file. The exit notice only has the last 2,000 bytes.
- Keep stderr. It has the session id (a `session <id>` line, or the `session_start` record with `--json`) and the only diagnostics if the child fails.
- `timeout` gives a hard cap (the job reports `killed`), and `--max-steps N` caps a child that might loop.

## Collect

Each exit arrives as a notice with the job id and status. `bash_output` reads a running child's output so far, and `bash_kill` stops one.

Exit codes:

- 0: finished.
- 1: runtime error (provider, network, tool exception). Retry once.
- 2: invocation or configuration failure (missing credentials, bad settings). Fix the environment instead of retrying.
- 3: the turn ended without completing (`max_steps`, `context_window`, `content_filter`, …) or its background jobs passed the idle timeout. The reason is on stderr.
- 130: interrupted.

A child that can't do its job still exits 0, with a question as its report. Put a first-line marker in the prompt and treat a report without it as a failure.

## Follow up

Resume a child with `riffer -p -r <id> "follow-up"` instead of paying for another cold start, e.g. to answer its question. Don't use `-c`, which picks the most recent session in the directory and is ambiguous after a fan-out.

A child waits for any background jobs it started, and `--job-idle-timeout` (600s by default) kills stragglers with exit 3.

## The child prompt

A child only knows its prompt and what's on disk. Every prompt has:

1. Its role, and that it prints only its report, starting with the first-line marker.
2. Reference files by absolute path (criteria, rule files), to read and hold verbatim.
3. Facts you've already worked out (`BASE`, scope commands, paths, ticket numbers), so it doesn't re-derive them.
4. The one task. Loop state and gate decisions stay with you.
