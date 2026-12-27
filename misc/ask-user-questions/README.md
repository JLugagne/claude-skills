---
description: Structured multiple-choice question workflow for agents — materialize clarifications, decisions, and preferences as an editable QCM Markdown file in `.questions/` instead of asking inline in chat.
tags:
  - questions
  - clarification
  - qcm
  - workflow
  - planning
---

# ask-user-questions

A skill that replaces inline chat questions with a structured QCM Markdown file under
`.questions/` at the project root. The file is grouped by theme, the user marks their choices
and optionally adds notes, and the agent re-reads it to continue with traceable answers.

## Contents

| File | Description |
|------|-------------|
| `skills/ask-user-questions/SKILL.md` | Full workflow: when to ask, how to write the QCM file, and how to read answers back |
