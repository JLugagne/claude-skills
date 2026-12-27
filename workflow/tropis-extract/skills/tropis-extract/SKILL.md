---
name: tropis-extract
description: "Extract literal tropis specifications (status: extracted) from an existing, legacy, or vibecoded codebase, then run a fresh-context cross-family adversarial audit for fidelity, missing rules, and contradictions. Use when onboarding brownfield code into tropis, auditing legacy business logic through specs, or hardening vibecoded domains incrementally."
---

# tropis-extract — Literal Brownfield Spec Extraction

Extract **one domain at a time** (5–12 rules max per pass) so every rule stays small enough for
real human review. Separate **literal extraction** from **adversarial auditing** across a fresh
context boundary so the auditor never inherits the extractor's rationalization.

## Role Routing

| Phase | Actor | Read ONLY |
| --- | --- | --- |
| Scope & handoff | **Orchestrator** | This file + repository layout + `tropis check` |
| Phase 2 — Extract | **Extractor subagent** (cheap model default) | `roles/extractor.md` + target domain source files + domain `glossary.yaml` |
| Phase 3 — Audit | **Auditor subagent** (different model family, fresh context) | `roles/auditor.md` + extracted YAML files + target domain source files (never extractor chat) |

## Phase 0 — Bootstrap & Risk-First Triage

1. Ensure `.tropis.yaml` and `docs/specs/` exist; run `tropis init` if absent.
2. Inventory entrypoints (HTTP routes, RPC/CLI commands, jobs/workers, webhooks) and core state
   mutations in the repository.
3. Rank candidate domains **risk-first**:
   1. Authentication, authorization, tenant isolation, permissions.
   2. Money, billing, quotas, irreversible state transitions.
   3. Public ingress contracts and core domain invariants.
   4. Secondary workflows (leave pure boilerplate/plumbing unextracted).
4. Pick **one** domain (or a single cohesive area inside a large domain) targeting **5–12 rules**.
   Confirm the target domain and boundary with the human before spawning workers unless already
   specified in the prompt.

**Done when:** target domain name, prefix, file paths, and entrypoints are fixed in a short scope
list, and `docs/specs/domains/<domain>/domain.yaml` + `glossary.yaml` exist.

## Phase 1 — Domain Glossary & Ingress Map

Before writing rules, lock the vocabulary and surface of the target domain:

1. Populate `docs/specs/domains/<domain>/glossary.yaml` with the domain terms used by the code
   (including `not:` exclusions where the codebase conflates two concepts, e.g. `User` vs `Account`).
2. Create ingress skeletons (`tropis new ingress`) for every public entrypoint of the domain,
   recording the **observed** `operation`, `actor`, `authorization`, and `errors`.

**Done when:** every public entrypoint in scope has an ingress file and every core concept has a
glossary entry.

## Phase 2 — Literal Extraction (Extractor Subagent)

Dispatch the **Extractor** with `roles/extractor.md`, the scope file list, and the domain glossary.
The extractor creates rules via `tropis new rule --domain <d> --area <a> --title "<t>" --status extracted`,
writes **literal** observable behavior, pins each rule to code with `@implements(<ID>#<hash>)`
using hashes from `tropis hash <ID>`, and opens non-blocking `tropis inbox` items for every
suspicious branch, swallowed error, or missing check it observes.

**Done when:**
- Every entrypoint and state transition in the scope list is accounted for by an `extracted` rule
  or an explicit `inbox` item (`missing_rule` / `question`).
- Every extracted rule is pinned with `@implements` tags from `tropis hash`.
- `tropis check` passes with zero errors (warnings for `extracted` count are expected).
- `tropis verify` passes with zero stale, malformed, or orphan tags.

## Phase 3 — Adversarial Audit (Fresh-Context Cross-Family Auditor)

Dispatch the **Auditor** (different model family than the extractor, fresh context with no
extractor transcript) with `roles/auditor.md`, the extracted YAML files, and the domain source
files.

The auditor executes three checks and records findings directly in `tropis` (`inbox` and
`comment`), never silently rewriting specs to hide code defects:
1. **Fidelity check (anti-sanewashing):** every invariant, scenario, and error case must be backed
   by an actual runtime code path with no bypass.
2. **Gap check:** unhandled error paths, unprotected branches, race/idempotency holes, and
   unmapped entrypoints become `inbox` items (`missing_rule` or `question`).
3. **Contradiction check:** conflicting rules across the domain or against existing validated
   rules become `inbox` items (`contradiction`).

**Done when:** every extracted rule in the batch has been audited against the source code, all
defects/gaps are logged as `tropis inbox` items or `tropis comment` entries, and `tropis check` +
`tropis verify` both pass.

## Phase 4 — Human Triage Handoff

Stop here. Validation and rejection are exclusively human actions — run `tropis validate`,
`tropis reject`, and `tropis serve` never from an agent.

Present the human a concise triage summary for the extracted domain:
- Table of created `extracted` rules (`ID`, title, pinned files, open audit findings).
- High-signal `inbox` items opened by the extractor and auditor (bugs, bypasses, contradictions,
  missing guards).
- Next step for the human: open `tropis serve`, filter `#/rules` by the **`Extracted`** tab, and
  for each rule choose:
  - **Validate** (observed behavior is intentional → becomes normative, `tropis verify` will now
    enforce tests for it), or
  - **Reject** with reason (observed behavior is a bug or incomplete → returns to `draft` with an
    open comment for normal spec-driven repair).
