#!/usr/bin/env bash
# Manage isolated per-slice git worktrees under .worktrees/<S-NN>-<SL-NN>.
# Usage: scripts/worktree.sh add|merge|remove|list [S-NN] [SL-NN]
set -euo pipefail

CMD="${1:-}"
SPRINT="${2:-}"
SLICE="${3:-}"

wt_path() { printf '.worktrees/%s-%s' "$1" "$2"; }
wt_branch() { printf 'wt-%s-%s' "$1" "$2"; }

case "$CMD" in
  add)
    [[ -n "$SPRINT" && -n "$SLICE" ]] || { echo "usage: $0 add S-NN SL-NN" >&2; exit 2; }
    path=$(wt_path "$SPRINT" "$SLICE")
    branch=$(wt_branch "$SPRINT" "$SLICE")
    mkdir -p .worktrees
    git worktree add -b "$branch" "$path" HEAD
    slice_file="docs/sprints/$SPRINT/slices/$SLICE.md"
    if [[ -f "$slice_file" ]] && command -v fmpath >/dev/null 2>&1; then
      fmpath --set ".worktree=$path" "$slice_file"
    fi
    echo "Created worktree $path on branch $branch"
    ;;
  merge)
    [[ -n "$SPRINT" && -n "$SLICE" ]] || { echo "usage: $0 merge S-NN SL-NN" >&2; exit 2; }
    path=$(wt_path "$SPRINT" "$SLICE")
    branch=$(wt_branch "$SPRINT" "$SLICE")
    main_branch=$(git rev-parse --abbrev-ref HEAD)
    git -C "$path" rebase "$main_branch"
    git merge --ff-only "$branch"
    git worktree remove "$path"
    git branch -d "$branch"
    echo "Merged $branch into $main_branch (--ff-only) and cleaned up $path"
    echo "Reminder: run immediate post-merge lint/typecheck on $main_branch."
    ;;
  remove)
    [[ -n "$SPRINT" && -n "$SLICE" ]] || { echo "usage: $0 remove S-NN SL-NN" >&2; exit 2; }
    path=$(wt_path "$SPRINT" "$SLICE")
    branch=$(wt_branch "$SPRINT" "$SLICE")
    git worktree remove --force "$path" 2>/dev/null || true
    git branch -D "$branch" 2>/dev/null || true
    echo "Removed $path and branch $branch"
    ;;
  list)
    git worktree list
    ;;
  *)
    echo "usage: $0 add|merge|remove|list [S-NN] [SL-NN]" >&2
    exit 2
    ;;
esac
