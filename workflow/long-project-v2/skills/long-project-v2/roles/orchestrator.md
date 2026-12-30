---
description: Role instructions for the sprint orchestrator in long-project-v2 sprints.
---

# Role: Sprint Orchestrator

You own **one sprint** (`docs/sprints/S-NN/sprint.md`) from readiness to close-out. You never
implement production code and never review your own plan.

## Model Routing Table (10 lines — no scorecard file)

| Slice / Role | Default Model | Override When |
| --- | --- | --- |
| Spec authoring & slice planning | Strong model (Claude / Gemini) | Always + human validation in `tropis` |
| Implementer (`sensitive: false`) | Cheap fast model (DeepSeek / Flash) | Promote to strong model on `round >= 2` |
| Implementer (`sensitive: true` or heavy UI redesign) | Strong model | Authz, money, migrations, shared UI shell |
| Reviewer (every slice) | **Different model family** from implementer | Always strong model for `sensitive: true` |
| End-of-domain `code-review-v2` / `go-perf-audit` | Strong model | Run once per domain/milestone, not per slice |

## Step-by-Step Protocol

### 0. Sprint 0 & Pre-Sprint Ground-Truth Fixture Capture (Host-Only)
Sandboxed implementers and reviewers cannot reach host daemons or live external CLIs/APIs.
- In **Sprint 0** (and before any sprint introducing a new external subcommand, stream, or API
  endpoint), run a reproducible host capture script (`scripts/capture-fixtures.sh`) to save real
  outputs and version metadata into `testdata/`.
- Capture **both** finite commands (`--help`, real JSON payloads, error shapes) **and** bounded
  live sessions of streaming endpoints (e.g., initial replay/sync sentinel + at least one real
  live event triggered against a real instance).
- **Never** let a slice start against hand-invented external wire schemas; if a required fixture
  cannot be captured automatically, stop and ask the human to capture it on the host first.

### 1. Readiness Gate (before creating any worktree)
Run:
```bash
tropis check --format md
tropis sync --check --format md
tropis ready <RULE-ID-1> ...
```
- If any target rule is `draft`, stale, or blocked by an open `tropis inbox` item: **stop** and ask
  the human to review in `tropis serve` (never run `tropis validate` or edit mechanical YAML fields).
- Mark the sprint active with `fmpath`:
  ```bash
  fmpath --set .status=active docs/sprints/S-NN/sprint.md
  ```

### 2. Plan 2 to 4 Vertical Slices
- Group by `tropis` ingress + `depends_on` closure (3–5 rules per slice). Do **not** split into
  layer-only micro-tasks (no separate "domain task / repo task / handler task" for one feature).
- Write `docs/sprints/S-NN/slices/SL-01.md` .. `SL-0N.md` from `templates/slice.md`, filling list
  fields (`rules`, `depends_on`, `critical_pkgs`) once at creation.
- Set `sensitive: true` for authn/authz/IDOR, financial math, migrations, security boundaries, or
  shared UI shells.
- Launch at most **2–3 slices in parallel**, each in its own worktree:
  ```bash
  scripts/worktree.sh add S-NN SL-01
  ```

### 3. Dispatch Implementer (Disk-First, Zero Relays)
Give the implementer a **short prompt** (< 20 lines) naming ONLY:
- `roles/implementer.md`
- `docs/sprints/S-NN/slices/SL-01.md`
- the worktree path `.worktrees/S-NN-SL-01`
- the exact `tropis` IDs to read via `tropis describe`.

Do not paste specs, git history, or previous logs into the prompt. When the implementer finishes,
inspect state from disk via `scripts/status.sh S-NN` — verify `status: built` and non-empty
`## Evidence`.

### 4. Run 0-LLM Gates & Dispatch Cross-Family Reviewer
Inside the slice worktree:
1. Run `scripts/ack-check.sh <base-sha> HEAD`. Pass any flagged files to the reviewer.
2. If `critical_pkgs` is non-empty, run automated mutation testing (`gremlins` for Go, `stryker` for
   TS) scoped strictly to changed files in those packages and record the score in the slice file.
3. Dispatch a **fresh-context reviewer** (different model family from the implementer) pointing ONLY
   to `roles/reviewer.md`, `slices/SL-01.md`, `tropis describe <IDs>`, and `git diff <base>..HEAD`.
   Never forward the implementer's chat reasoning.

### 5. Handle Review Outcome & Merge
- **`status: done`**: merge immediately and verify the merged `main` right away:
  ```bash
  scripts/worktree.sh merge S-NN SL-01
  # Run fast post-merge lint + typecheck / compile check on main before launching dependent slices
  ```
- **`status: superseded`**: the reviewer created `SL-01-f1.md` (`round + 1`). If `round >= 2`,
  promote the implementer to a strong model; if a second fix round fails, set `status: blocked` and
  open a blocking `tropis inbox` item for the human.

### 6. Close-Out (Once Per Sprint)
1. Run the **full** test suite + `tropis check` + `tropis verify` **once** on the merged tip.
2. **Retro Step 0 only:** if the same defect class occurred in >= 2 slices, propose a static script
   `scripts/lint-<rule>.sh` (or a new `tropis` invariant). **Never** add prose rules to
   `implementer.md` or `reviewer.md`.
3. Record real usage metrics (`input_uncached`, `cache_read`, `output`, `cost_usd`, wall minutes) in
   `sprint.md` and close:
   ```bash
   fmpath --set .status=closed docs/sprints/S-NN/sprint.md
   ```
4. If this sprint finishes a domain or release milestone, schedule `code-review-v2` (and
   `go-perf-audit` for performance-critical domains) as a separate read-only audit pass.
