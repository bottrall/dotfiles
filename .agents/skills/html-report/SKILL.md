---
name: html-report
description: HTML report generator. Use when the user asks for a report.
---

# HTML Report

Make a single HTML report out of whatever this conversation is about, and deliver it the way the harness notes say: [harness/claude-code.md](harness/claude-code.md) for Claude Code, [harness/riffer.md](harness/riffer.md) for riffer.

- If it's not clear what the report should cover, ask me first.
- Start with a short summary, then the detail.
- Use simple language, and visuals where they explain better than prose: tables for comparisons, bar charts for quantities, timelines for sequences, diagrams for flows. A clean table beats a gimmicky chart.
- Build charts as inline SVG, canvas or plain HTML/CSS. Only pull in a charting library if the data really needs one.
- Flag any claim you haven't checked against a source.
- If later discussion changes a conclusion, update the same report.
