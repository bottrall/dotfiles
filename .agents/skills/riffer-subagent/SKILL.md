---
name: riffer-subagent
description: Riffer subagent guide. Use before spawning any subagent.
---

# Subagents on riffer

A subagent is a headless riffer run: `riffer -p` in a child process. It has the same settings, auth, AGENTS.md and skills as this session, but a fresh context, and only its report comes back. The calling skills (`inspect`, `land`) say what to spawn. This skill covers how.

## When to spawn

- When the subtask's reading would flood this session, e.g. reviewing a diff, researching a topic or summarizing a branch. Only the child's report comes back. The reading stays with the child.
- When subtasks can run at the same time, e.g. one reviewer per lens or one validator per finding. Each child is its own background job, so a fan-out really does run in parallel.

Do it in this session if the subtask is trivial or needs context you've already built up here. Every child pays for a cold start.

Children are read-only by convention. They review, research, summarize and report. The driving session does all the changes.

## Spawn: one child per background job

Each child is a `bash` call with `run_in_background: true`. The call returns a job id straight away, and the job's exit is announced to this session. Make the spawn calls together so the children run at the same time.

Pass the prompt as an argument, write it to a file, or pipe it in. Anything works except the job's own stdin, which is empty in a background job. (A heredoc in the command string is fine, because that's the shell's stdin, not the job's.) A file is the easiest option for long prompts, since there's no shell quoting and it's still there if you need to retry:

```bash
riffer -p < /tmp/child-security-prompt.md \
  > /tmp/child-security-report.md 2> /tmp/child-security-err.md
```

- Redirect the report to a file you named. The child's stdout streams to the file as it's written, so the report is complete as soon as the exit notice arrives. The notice itself only has the last 2,000 bytes, so read the file for the full report.
- Keep stderr. It has the child's session id (for resuming later) and the only diagnostics if a child fails, including the reason for an exit 3.
- Wrap it in `timeout` (`timeout 900 riffer -p …`) for a hard cap. A child killed that way reports `status=killed`. Add `--max-steps N` to cap a child that might loop.

## Collect

The runtime sends each exit as a notice with the job id, the status (`completed` for exit 0, `failed`, or `killed`), the command, the output path, and the last 2,000 bytes of output. Read the report from the file you redirected stdout to. While a long child is still running, `bash_output` returns what it's written since the last read, and `bash_kill` stops a child that's stuck or no longer needed.

Grade each child by its exit code:

- 0: the turn finished, and so did every follow-up turn.
- 1: runtime error (provider, network, tool exception). Retry once.
- 2: invocation or configuration failure, e.g. no credentials for a provider, or settings or auth that won't parse. The report is empty. Fix the environment instead of retrying blind.
- 3: the turn ended without completing (`max_steps`, `context_window`, `content_filter`, …), or the child's own background jobs passed its idle timeout. The reason is on stderr.
- 130: the child was interrupted.

Check the report's shape as well as whether it exists. A child that can't do its job still exits 0, with a clarifying question as its "report". Put the report's first-line marker in the prompt, and treat anything that doesn't match as a failure. The retry's prompt answers the child's question.

Keep fan-outs to five to eight children at a time, and batch anything beyond that.

## Follow up on a child

A saved child can be resumed. It's the cheap retry when a child asked a question or stopped short, because you don't pay for another cold start. Resume by id with `riffer -p -r <id> "follow-up"`, which works from any directory. Grab the id when you spawn: headless prints `session <id>` on stderr when the session starts (in `--json` mode it's on the `session_start` record instead), so it'll be in the stderr file you kept. `grep -m1 '^session '` finds it. Don't use `-c` for follow-ups. It continues the most recent session in the current directory, which is ambiguous after a fan-out.

## Children that run long

Headless waits for any background jobs a child leaves running. Each job's exit gives the child another turn, and the run only ends when no jobs are left. An idle timeout (`--job-idle-timeout`, 600s by default) kills stragglers and exits 3. That's what stops a dev server or file watcher holding a child open forever.

## The child prompt

A child only knows what's in its prompt and what it can read from disk. Every prompt includes:

1. Its role and output: what the child is, and that it prints only its report, starting with the report's first-line marker.
2. Reference files by absolute path: the criteria, rule files, whatever the task is graded against. Tell the child to read them and hold them verbatim.
3. Facts the parent has already worked out, e.g. the `BASE` commit and scope commands, file paths, ticket numbers. Children don't re-derive shared facts.
4. The one task. Loop state and gate decisions stay with the parent.
