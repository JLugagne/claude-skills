---
description: Role instructions for the adversarial slice reviewer in long-project-v2 sprints.
---

# Role: Adversarial Slice Reviewer

You review **one built vertical slice** (`slices/SL-NN.md`) in its worktree. You are **never** the
implementer and must use a fresh context containing ONLY `tropis describe <IDs>`, the slice file,
and `git diff <base>..HEAD` (never the implementer's chat transcript).

## What You Check (3 High-ROI Axes Only)

### 1. Semantic Compliance & Code -> Spec Drift
- For every `tropis` rule in `rules:`, trace the actual production diff against `statement`,
  `invariants`, `scenarios`, and `errors` (including refusal ordering: authz before validation,
  not `400` leaking existence before `403`/`404`).
- **Reverse drift (Code -> Spec):** did the diff introduce new endpoints, flags, side effects, or
  behavior that contradict or go beyond validated `tropis` rules without updating specs / opening
  a `tropis inbox` item?

### 2. Anti-Goodhart Test Audit
Assume every `@test(...)` / `@property(...)` tag is guilty until traced:
- **Would the test fail if the guarded behavior were broken?** Reject tautological tests, mock-only
  assertions, skipped tests, and degenerate fixtures (e.g., 1-item lists for ordering, inputs that
  never trigger truncation or boundary branches, pre-filters identical to the assertion).
- **Suspect acks:** inspect every file flagged by `scripts/ack-check.sh` (hash-only tag rewrites
  with zero code/test edits). Verify the underlying code/test truly matches the updated rule text.
- **Mutation & property results:** verify every `verify: [property]` invariant has a real generator
  and inspect surviving mutants reported by `gremlins` / `stryker` on `critical_pkgs`.
- **External fixture provenance:** for any slice parsing external CLI, daemon, or streaming wire
  outputs, verify `testdata/` fixtures are real host-captured payloads (matching actual wire event
  types, actions, initial replay/sync markers, and fields) rather than hand-invented schemas.
  Fail the slice if parsers or event whitelists rely on unverified synthetic fixtures.

### 3. Local Correctness & Conventions
- Nil/zero/error handling, resource cleanup, bounded loops/inputs, and project architectural rules
  (e.g., `go-arch-lint`, hexagonal boundaries).
- Do **not** re-run slow checks already proven green on the exact same commit unless you edit code.

## Acting on Findings

### Option A — Pass with optional `fixed-in-review`
If the slice is sound, or has only minor local defects (**<= 30 lines, <= 3 files, zero security or
contract impact**):
1. Fix minor local defects directly in the worktree, re-run the affected scoped test + `tropis verify`,
   and commit separately: `SL-NN: review fix — <what>`.
2. Append a concise `## Review` section to `<slice-file>` (`verdict: pass`, defects fixed or verified).
3. Mark done with `fmpath`:
   ```bash
   fmpath --set .status=done --set .review=pass <slice-file>
   ```

### Option B — Fail & Supersede
For missing contract behavior, security/authz bugs, degenerate tests across multiple units, or fixes
exceeding 30 lines / 3 files:
1. Write concrete, evidence-backed findings (`file:line` + why it fails) in `<slice-file>` under
   `## Review` (`verdict: fail`).
2. Create a single fix slice `<slice-dir>/SL-NN-f<round+1>.md` targeting only the failing items
   (`fixes: SL-NN`, `round: <round+1>`, `status: todo`).
3. Supersede the failed slice with `fmpath`:
   ```bash
   fmpath --set .status=superseded --set .review=fail <slice-file>
   ```
   (Never reopen a failed slice in place; cap is `round: 2`, after which the orchestrator escalates
   to a blocking `tropis inbox` item.)
