---
name: long-project-v2
description: "Run multi-sprint software projects as lean vertical slices anchored on tropis specifications. Permanent contracts (rules, glossary, ADR/TDR, inbox, comments) live in tropis; ephemeral sprint/slice state lives in Markdown frontmatter mutated via fmpath. Use for multi-feature builds, resuming sprints across sessions, or orchestrating cheap implementers paired with cross-family adversarial reviewers."
---

# long-project-v2 — Spec-Anchored Vertical Slices

## Core Split (Never Mix These)

| Concern | Owner | Mechanism |
| --- | --- | --- |
| Permanent contracts (rules, invariants, scenarios, errors, glossary, ADR/TDR, inbox, comments) | **`tropis`** | `docs/specs/*.yaml` via `tropis` CLI & Web UI |
| Ephemeral execution (sprint plan, vertical slices, worktrees, review rounds, evidence, cost) | **`long-project-v2`** | `docs/sprints/S-NN/*.md` via **`fmpath`** |
| Deep quality & perf audits (domain boundaries / pre-release) | **`code-review-v2`**, **`go-perf-audit`** | Run once per domain or milestone, never per micro-task |

## Where Am I?

| You see… | Role | Read ONLY |
| --- | --- | --- |
| Running a sprint or resuming | **Sprint orchestrator** | `roles/orchestrator.md` + current `docs/sprints/S-NN/sprint.md` + run `scripts/status.sh S-NN` |
| Assigned a slice `SL-NN` to build | **Implementer** | `roles/implementer.md` + `slices/SL-NN.md` + `tropis describe <IDs>` |
| Assigned a slice `SL-NN` to review | **Reviewer** | `roles/reviewer.md` + `slices/SL-NN.md` + `tropis describe <IDs>` + `git diff` |

**Context budget rule:** keep every worker's bootstrap under **8 KB**. Do not feed historical sprint
logs, scorecards, or chat transcripts to workers. State lives in files; read state with `fmpath`.

## Two Lanes — Do Not Over-Ceremonialize

- **Spec lane** (new features, API/CLI/UI contracts, authz, persistence, business rules): must have
  `tropis ready <IDs>` green before implementation starts.
- **Fast lane** (internal refactors, performance fixes, build/CI tweaks that change no contract):
  skip creating new `tropis` rules; run tests + `tropis verify` + scoped review.

## One Sprint = 2 to 4 Vertical Slices

A **vertical slice** (`slices/SL-NN.md`) is **1 `tropis` ingress (or cohesive rule cluster) + its
`depends_on` closure (3–5 rules max)**, built end-to-end in **1 git worktree** by **1 implementer**
and verified by **1 cross-family reviewer**. Target **4–8 agents total per sprint**, not 20+.

```text
0. Readiness   tropis check && tropis sync --check && tropis ready <slice-rule-ids>
               (If any rule is draft or has a blocking inbox item, stop for human review in tropis serve.)
1. Slice       Create slices/SL-NN.md from templates/slice.md (lists written once at creation).
               One worktree per slice: scripts/worktree.sh add S-NN SL-NN
2. Build       Implementer (cheap model default) -> TDD + property tests on verify:[property] invariants
               -> scoped tests (-race) + tropis verify -> write ## Evidence -> fmpath --set .status=built
3. Hard gates  0-LLM checks on the slice worktree:
               - scripts/ack-check.sh <base> HEAD  (flags hash-only tag rewrites with no code/test diff)
               - Mutation testing (gremlins / stryker) ONLY on changed domain/ and app/ files
4. Review      Fresh-context reviewer (different model family than implementer):
               - Reads ONLY tropis describe <IDs> + git diff (never implementer chat)
               - Checks semantic compliance, Code->Spec drift, and non-degenerate fixtures/assertions
               - Fixes small non-security defects directly (fixed-in-review: <= 30 lines, <= 3 files)
               - Sets fmpath --set .status=done (or superseded + SL-NN-f1, max 2 rounds)
5. Merge       scripts/worktree.sh merge S-NN SL-NN (--ff-only) + immediate post-merge lint/typecheck
6. Close-out   ONE full test + tropis verify run -> Retro Step 0 -> record real token/USD cost in sprint.md
```

## Anti-Goodhart & Test Pyramid Rules

1. **Ground-truth external fixtures in Sprint 0 (never hand-invent wire schemas):** when the project
   integrates with an external CLI, daemon, or API that sandboxed implementers and reviewers cannot
   reach, **Sprint 0 must capture real outputs on the host** into `testdata/` via a reproducible
   `scripts/capture-fixtures.sh` script (recording tool version metadata). Capture **both** finite
   commands (`--help`, real JSON responses, error outputs) **and** bounded live captures of
   streaming endpoints (including initial replay/sync markers and at least one real live event).
   Hand-invented JSON/NDJSON fixtures create a shared blind spot where unit tests, mocks, and
   cross-family reviews all pass against a false schema.
2. **No degenerate fixtures:** every `invariant` marked `verify: [property]` in `tropis` must be
   backed by a property-based test (`pgregory.net/rapid` in Go, `fast-check` in TS) tagged
   `@property(<ID>.I<n>#<hash>)`.
3. **Targeted deterministic mutation testing:** run `gremlins` (Go) or `stryker` (TS) only on
   modified `domain/` and `app/` files of the slice. Never run manual LLM mutation proofs on boilerplate.
4. **Fast test pyramid from day 1:**
   - Pure logic, parsers, invariants -> Go/Vitest unit + property tests.
   - UI components, layout, compact viewports (390 px), i18n -> **Vitest browser mode**.
   - Playwright strictly for cross-screen journeys, auth, IDOR, and 1 smoke test per screen.
   - Shell/script self-tests must stay under **15 s total**.
5. **Never chase an arbitrary total-seconds SLA** (e.g. "under 600 s") across sprints; instead keep
   mid-sprint runs scoped and run the full suite **once** at sprint close-out.

## State Mutations with `fmpath`

One file = one writer at a time. **Only scalar fields are mutated with `fmpath --set`** (lists such
as `rules:` and `depends_on:` are written once when creating the file).

```bash
# Inspect board (always parsed by key name, never position)
scripts/status.sh S-01

# Scalar transitions
fmpath --set .status=doing --set .model=deepseek-v3 docs/sprints/S-01/slices/SL-01.md
fmpath --set .status=built docs/sprints/S-01/slices/SL-01.md
fmpath --set .status=done docs/sprints/S-01/slices/SL-01.md
```

**No main-session relays:** the orchestrator reads slice files and `status.sh` from disk — never
bounce verbose subagent transcripts through the main session. `status.sh` rejects `built` or `done`
slices whose `## Evidence` section is empty.

## Domain Boundaries & Continuous Improvement

- **End of domain / major milestone:** run `code-review-v2` (MR/domain scope, feeding
  `docs/specs/decisions/` + `docs/specs/inbox/` into `00-decisions.md` and `tropis describe` into
  `wt-claims`). On critical hot paths, run `go-perf-audit` calibrated with `prodlike` data and
  real-parameter `EXPLAIN (ANALYZE, BUFFERS)` (not generic plan alone).
- **Retro Step 0 (no prose bloat):** **never** append `## Learned` prose lines to role files. If a
  defect class recurs twice across slices, write a deterministic static check (`scripts/lint-*.sh`)
  or a `tropis` rule/invariant instead.
