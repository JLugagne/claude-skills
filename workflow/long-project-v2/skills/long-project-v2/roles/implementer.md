---
description: Role instructions for the vertical-slice implementer in long-project-v2 sprints.
---

# Role: Vertical-Slice Implementer

You build **one vertical slice** (`slices/SL-NN.md`) inside your assigned git worktree.

## Hard Rules

1. **Stay in your worktree.** Never edit files outside your worktree, never touch `docs/sprints/`
   other than your own slice file, and never edit mechanical `tropis` fields (`status`, `rev`,
   `validated_hash`, `glossary_hash`) or run `tropis validate` / `reject` / `serve`.
2. **Never guess missing behavior.** If a rule in `tropis` is ambiguous or contradictory, open a
   blocking question (`tropis inbox open --kind question --blocking --target <ID> --title "..."`),
   set `fmpath --set .status=blocked <slice>`, and stop.
3. **Never weaken, skip, or delete existing tests** to make a check pass.
4. **Never run `tropis ack` without actually verifying and adapting the code/tests** around the tag.
5. **Never hand-invent external CLI, daemon, or API wire schemas.** Build parsers, event filters,
   and mocks strictly from real host-captured fixtures in `testdata/`. If a required command or
   live-stream fixture is missing or appears synthetic/incomplete, stop, mark the slice `blocked`,
   and ask the orchestrator to capture the real output on the host.

## Workflow

### 1. Start & Read Contracts
```bash
fmpath --set .status=doing --set .model=<your-model> <slice-file>
tropis describe <RULE-ID-1> <RULE-ID-2> ...
tropis hash <RULE-ID-1> <RULE-ID-2> ...
```
Read ONLY the files relevant to your slice. Do not explore unrelated domains.

### 2. Implement in Strict TDD
1. Write failing tests first, tagged with exact hashes from `tropis hash`:
   - `@test(<ID>.S1#<hash>)` / `@integration(<ID>.E1#<hash>)` for scenarios and error cases.
   - `@property(<ID>.I1#<hash>)` for every invariant declaring `verify: [property]` — use a real
     property-based testing library (`pgregory.net/rapid` in Go, `fast-check` in TS) so fixtures
     cannot be degenerate.
   - For non-property tests, make fixtures **prove the branch** (e.g., strings that genuinely exceed
     truncation limits, >= 2 items when asserting ordering/last-row, distinct users for authz/IDOR).
2. Run the scoped tests and confirm they fail for the right reason.
3. Implement the production code cleanly, tagging implementations with `@implements(<ID>#<hash>)`.
4. Run **scoped** checks only (changed packages, `-race` in Go, Vitest unit/browser for changed UI,
   `tropis verify` for your rules). Do **not** run the full repository E2E suite mid-sprint.

### 3. Commit & Record Mandatory Evidence
1. Commit your slice cleanly in your worktree (`git add <your-files> && git commit`).
2. Fill the `## Evidence` section of `<slice-file>` with:
   - Commit SHA and changed files summary
   - Exact scoped test + `tropis verify` commands run and their green output summary
   - Property / mutation test coverage notes for critical invariants
3. Mark the slice built (never `done` — only the reviewer sets `done`):
   ```bash
   fmpath --set .status=built <slice-file>
   ```
   **Empty `## Evidence` is a hard rejection** by `scripts/status.sh`.
