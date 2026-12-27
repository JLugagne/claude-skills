#!/usr/bin/env bash
# Derive sprint and vertical-slice status from Markdown frontmatter via fmpath.
# Usage: scripts/status.sh [S-NN]
set -euo pipefail

if ! command -v fmpath >/dev/null 2>&1; then
  echo "error: fmpath not found in PATH" >&2
  exit 2
fi

SPRINT="${1:-}"
if [[ -z "$SPRINT" ]]; then
  SPRINT=$(find docs/sprints -maxdepth 1 -mindepth 1 -type d -name 'S-*' 2>/dev/null | sort | tail -n 1 | xargs -r basename)
fi
if [[ -z "$SPRINT" || ! -f "docs/sprints/$SPRINT/sprint.md" ]]; then
  echo "error: sprint not found: ${SPRINT:-<none>}" >&2
  exit 1
fi

extract_field() {
  local line="$1" key="$2"
  printf '%s\n' "$line" | sed -nE "s/.*(^|[[:space:]])${key}:[[:space:]]*([^[:space:]]+).*/\2/p"
}

has_evidence() {
  local file="$1"
  awk '
    /^## Evidence[[:space:]]*$/ { in_ev=1; next }
    /^## / && in_ev { in_ev=0 }
    in_ev {
      line=$0
      gsub(/<!--[^>]*-->/, "", line)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", line)
      if (length(line) > 0) { found=1; exit }
    }
    END { exit(found ? 0 : 1) }
  ' "$file"
}

sprint_line=$(fmpath --get sprint --get status --get lane --one-line "docs/sprints/$SPRINT/sprint.md")
sprint_status=$(extract_field "$sprint_line" status)
sprint_lane=$(extract_field "$sprint_line" lane)
printf 'Sprint %s | status=%s | lane=%s\n\n' "$SPRINT" "${sprint_status:-unknown}" "${sprint_lane:-spec}"

shopt -s nullglob
slices=(docs/sprints/"$SPRINT"/slices/SL-*.md)
if [[ ${#slices[@]} -eq 0 ]]; then
  echo "No slices planned yet. Next: plan 2-4 vertical slices from tropis ready rules."
  exit 0
fi

printf '%-10s %-11s %-5s %-9s %-14s %-8s %s\n' "SLICE" "STATUS" "ROUND" "SENSITIVE" "MODEL" "REVIEW" "EVIDENCE"
todo=0; doing=0; built=0; done_cnt=0; blocked=0; missing_ev=0

for f in "${slices[@]}"; do
  line=$(fmpath --get slice --get status --get round --get sensitive --get model --get review --one-line "$f")
  sl=$(extract_field "$line" slice)
  st=$(extract_field "$line" status)
  rd=$(extract_field "$line" round)
  sn=$(extract_field "$line" sensitive)
  md=$(extract_field "$line" model)
  rv=$(extract_field "$line" review)
  ev="n/a"
  if [[ "$st" == "built" || "$st" == "done" ]]; then
    if has_evidence "$f"; then
      ev="ok"
    else
      ev="MISSING!"
      missing_ev=$((missing_ev + 1))
    fi
  fi
  printf '%-10s %-11s %-5s %-9s %-14s %-8s %s\n' \
    "${sl:-$(basename "$f" .md)}" "${st:-?}" "${rd:-0}" "${sn:-false}" "${md:-none}" "${rv:-pending}" "$ev"
  case "$st" in
    todo) todo=$((todo + 1)) ;;
    doing) doing=$((doing + 1)) ;;
    built) built=$((built + 1)) ;;
    done) done_cnt=$((done_cnt + 1)) ;;
    blocked) blocked=$((blocked + 1)) ;;
  esac
done

echo ""
if [[ $missing_ev -gt 0 ]]; then
  echo "ERROR: $missing_ev built/done slice(s) have empty ## Evidence. Fill Evidence before review/close." >&2
  exit 1
fi
if [[ $blocked -gt 0 ]]; then
  echo "NEXT: resolve $blocked blocked slice(s) via tropis inbox."
elif [[ $built -gt 0 ]]; then
  echo "NEXT: run scripts/ack-check.sh + mutation scope + cross-family review on $built built slice(s)."
elif [[ $doing -gt 0 ]]; then
  echo "NEXT: wait for $doing in-progress slice(s) to reach status=built."
elif [[ $todo -gt 0 ]]; then
  echo "NEXT: launch implementer worktree(s) for $todo todo slice(s)."
else
  echo "NEXT: all slices done ($done_cnt) — run final full test + tropis verify, Retro Step 0, and close sprint."
fi
