---
slice: SL-01
status: todo
round: 0
fixes: none
sensitive: false
model: none
review: pending
worktree: none
rules:
  - DOM-AREA-001
depends_on: []
critical_pkgs: []
---

# SL-01 — <Vertical slice title>

## Scope
- Ingress / entry point: `<ID or path>`
- Target packages/files: `<paths>`
- Mutation scope (`critical_pkgs`): only `domain/` and `app/` packages with non-trivial logic.

## Evidence
<!-- REQUIRED before fmpath --set .status=built. status.sh rejects empty Evidence. -->

## Review
<!-- Filled by the cross-family reviewer before fmpath --set .status=done|superseded. -->
