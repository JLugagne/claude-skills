---
description: Extract literal tropis specifications (status extracted) from existing or vibecoded repositories, audit fidelity and gaps with a fresh-context cross-family reviewer, and stage human triage domain by domain.
tags:
  - workflow
  - tropis
  - brownfield
  - legacy
  - spec-extraction
  - audit
  - sub-agents
---

# tropis-extract — Brownfield Spec Extraction & Adversarial Audit

Turn an existing or vibecoded codebase into a trustworthy `tropis` specification referential one
high-risk domain at a time — without blocking CI on day 1 and without letting an LLM rationalize
bugs into fake specs.

## Why a Separate Skill

Extracting specs from existing code is the inverse of greenfield SDD:
- **Sanewashing risk:** an unguarded LLM writes what code *looks like it meant to do* instead of
  what it actually executes.
- **Review fatigue risk:** dumping 150 rules at once recreates an unreadable wall of YAML.
- **Brownfield friction:** `tropis` supports `status: extracted` specifically so observed behavior
  can be captured, audited, and validated incrementally (`tropis ready` global and `tropis verify`
  do not block on `extracted` rules until a human validates them).

## Included Files

```
skills/tropis-extract/
├── SKILL.md            # 4-phase extraction pipeline, domain triage, completion criteria
└── roles/
    ├── extractor.md    # Literal code-to-spec extractor (evidence-pinned, zero intent guessing)
    └── auditor.md      # Fresh-context cross-family auditor (fidelity, gaps, contradictions)
```

## Prerequisites

- [`tropis`](https://github.com/JLugagne/tropis) in `PATH` with `extracted` rule status support
  (`tropis new rule --status extracted`).
- A repository initialized with `tropis init` (or ready to be initialized in Phase 0).
