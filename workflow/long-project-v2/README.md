---
description: Lean, spec-anchored vertical-slice sprint workflow for coding agents — powered by tropis (contracts, glossary, inbox, verify), fmpath (ephemeral execution state), automated property/mutation testing, cross-family adversarial mini-reviews with fixed-in-review, and domain-boundary code-review-v2 / go-perf-audit gates.
tags:
  - workflow
  - sprints
  - tropis
  - fmpath
  - spec-driven
  - vertical-slices
  - property-testing
  - mutation-testing
  - sub-agents
---

# long-project-v2 — Lean Spec-Anchored Vertical-Slice Workflow

A stripped-down successor to `long-project`, redesigned from real multi-sprint telemetry (S-00..S-13)
and empirical Spec-Driven Development findings.

## Why v2 Exists

In v1, late sprints drifted from 15 minutes to 3–4 hours and ~22 agents / 2,500+ requests per sprint:
- micro-tasking (25–38 tasks/sprint) multiplied coordination overhead and context reloads;
- `docs/questions/`, `docs/threads/`, `docs/decisions/`, `model-scorecard.md` (37k tokens) and prose
  `## Learned` rules bloated every agent's bootstrap without stopping recurring defects;
- hand-back relays woke the main Opus session repeatedly;
- manual LLM mutation proofs on every edit and a Playwright-heavy test pyramid dominated wall time.

## The v2 Split

- **`tropis` owns everything permanent**: rules, invariants, scenarios, errors, glossary, ADR/TDR,
  blocking inbox questions, review comments, semantic hashes, Web UI diff review, and `tropis verify`.
- **`long-project-v2` owns only ephemeral execution**: sprint/slice Markdown files mutated with
  `fmpath`, isolated git worktrees, scoped test + mutation gates, and cross-family adversarial review.

## Included Files

```
skills/long-project-v2/
├── SKILL.md                  # Entry point and end-to-end protocol
├── roles/
│   ├── orchestrator.md       # Sprint orchestrator (routing table, fmpath state, Retro Step 0)
│   ├── implementer.md        # Vertical-slice builder (cheap model default, TDD + property tests)
│   └── reviewer.md           # Fresh-context cross-family adversarial reviewer (fixed-in-review)
├── templates/
│   ├── sprint.md             # Sprint frontmatter (slice list + cost ledger)
│   └── slice.md              # Vertical-slice frontmatter (tropis IDs + mandatory ## Evidence)
└── scripts/
    ├── status.sh             # Derived sprint board using fmpath --one-line
    ├── worktree.sh           # Per-slice worktree add / merge (--ff-only) / remove / list
    └── ack-check.sh          # Flags hash-only @tag rewrites without code or test edits
```

## Prerequisites

- [`tropis`](https://github.com/JLugagne/tropis) in `PATH` (`tropis ready`, `describe`, `hash`, `verify`)
- [`fmpath`](https://github.com/JLugagne/fmpath) in `PATH` (for Markdown frontmatter scalar mutations)
- Optional domain-boundary skills: `code-review-v2` and `go-perf-audit`
- Optional mutation tools: `gremlins` (Go) / `stryker` (TypeScript)
