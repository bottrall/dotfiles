---
name: html-report
description: HTML report generator. Use when the user asks for a report.
---

# HTML Report

Make a single HTML report out of whatever this conversation is about, and deliver it the way the harness notes say: [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer. Read them before starting.

## Content

- Work from the current conversation. Its subject, findings, data and decisions are what goes in the report. If it's not clear what the subject is, ask me what the report should cover before building it.
- Start with a short summary, then the sections with the detail.
- Use visuals where they explain something better than prose: tables for comparisons, bar or column charts for quantities, timelines for sequences, diagrams for relationships or flows.
- Keep the visuals simple and easy to read. A clean table beats a gimmicky chart.
- Use simple language.
- Flag any claim you haven't checked against a source.

## Implementation

- Build charts as inline SVG, canvas or plain HTML/CSS, whichever suits the data. Don't pull in a charting library unless the data really needs one.
- If later discussion changes a conclusion, update the same report instead of starting a new one.
