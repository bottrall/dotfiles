---
name: html-report
description: HTML report generator. Use when the user asks for a report.
---

# HTML Report

Produce a single self-contained HTML report from whatever the context of this conversation is, save it to `~/reports`, then deliver it as the harness notes say.

Before starting, read the harness notes for the harness you're running in — [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer.

## Content

- Work from the current conversation: its subject, findings, data, and decisions are the report's content. If the subject is ambiguous, ask me what the report should cover before building it.
- Lead with a short summary, then supporting sections with detail.
- Use visualisations where they clarify things better than prose: tables for structured comparisons, bar/column charts for quantities, timelines for sequences, diagrams for relationships or flows.
- Keep visualisations simple and readable. A clean table beats a gimmicky chart.
- Use simple language.

## Implementation

- One self-contained HTML file: inline all CSS and JavaScript, no external dependencies, no network requests. It must render correctly offline and when moved or emailed.
- Build charts as inline SVG, canvas, or plain HTML/CSS — whatever suits the data. Don't pull in a charting library unless the data genuinely needs one.
- Filename: `<YYYY-MM-DD>-<slug>.html` in `~/reports`, where slug is a few hyphenated words describing the subject. Create the directory if needed.
- Once it's saved, deliver it as the harness notes say.
