---
description: Deterministic bounded-context hexagonal/DDD architecture for Go services — scaffor templates scaffold the full layout and wiring, and the go-surgeon CLI edits Go files through the AST. Includes domain/app/inbound/outbound layers, outbound ports under domain/repositories, sibling porttest mocks and contract tests, composition roots, cross-context bridges, public HTTP v1 DTOs, and go-arch-lint boundaries.
tags:
  - golang
  - go
  - hexagonal-architecture
  - ddd
  - bounded-contexts
  - architecture
  - scaffolding
  - code-generation
  - go-surgeon
  - scaffor
---

# go-hexagonal-ddd

A deterministic Go architecture skill for bounded-context services built with hexagonal
ports-and-adapters and DDD building blocks.

A profile contains one skill, `skills/go-hexagonal-ddd/`:

- `SKILL.md` — architecture rules, tooling contract, workflows and checklist.
- `references/testing.md` — test strategy and contract-testing rules.
- `template/go-hexagonal-ddd/` — scaffor template (`manifest.yaml` + `.tmpl` files) with
  `bootstrap`, `add_context`, `add_aggregate`, `add_outbound_port`, and `add_bridge` commands.

Install with `mct`:

```bash
mct add JLugagne/claude-skills@dev/go-hexagonal-ddd/skills/go-hexagonal-ddd/SKILL.md
```

The skill requires `scaffor` (for deterministic file/wiring generation) and `go-surgeon`
(for AST-aware Go reads/edits).
