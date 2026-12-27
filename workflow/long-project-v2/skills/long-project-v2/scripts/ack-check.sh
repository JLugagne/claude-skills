#!/usr/bin/env bash
# Detect source files whose git diff between BASE and HEAD only rewrites
# tropis verification tag hashes (@kind(ID#old -> ID#new)) with no code/test edits.
# Usage: scripts/ack-check.sh <base-ref> [head-ref]
set -euo pipefail

BASE="${1:-}"
HEAD="${2:-HEAD}"
[[ -n "$BASE" ]] || { echo "usage: $0 <base-ref> [head-ref]" >&2; exit 2; }

# Prefer tropis's ci-guard when available in the repo or PATH.
if command -v ci-guard >/dev/null 2>&1; then
  ci-guard --repo . --base "$BASE" --head "$HEAD"
  exit 0
fi

python3 - "$BASE" "$HEAD" <<'PY'
import json, re, subprocess, sys

base, head = sys.argv[1], sys.argv[2]
comment_prefixes = ("//", "#", "--", "/*", "*", ";")
tag_call_re = re.compile(r"@[a-z][a-z0-9_-]*\([^)]*\)")
hash_re = re.compile(r"#[0-9a-f]{8}\b")

def git(*args):
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True).stdout

def mask_hashes(line):
    found = False
    def repl(m):
        nonlocal found
        s = m.group(0)
        if hash_re.search(s):
            found = True
            return hash_re.sub("#00000000", s)
        return s
    return tag_call_re.sub(repl, line), found

def is_hash_only(b_text, h_text):
    bl = b_text.replace("\r\n", "\n").split("\n")
    hl = h_text.replace("\r\n", "\n").split("\n")
    if len(bl) != len(hl):
        return False
    changed = 0
    for b, h in zip(bl, hl):
        if b == h:
            continue
        changed += 1
        if not b.lstrip().startswith(comment_prefixes) or not h.lstrip().startswith(comment_prefixes):
            return False
        bm, bh = mask_hashes(b)
        hm, hh = mask_hashes(h)
        if not bh or not hh or bm != hm:
            return False
    return changed > 0

files = [f for f in git("diff", "--name-only", base, head, "--").splitlines() if f and not f.startswith("docs/specs/")]
suspect = []
for f in files:
    b_res = subprocess.run(["git", "show", f"{base}:{f}"], capture_output=True, text=True)
    h_res = subprocess.run(["git", "show", f"{head}:{f}"], capture_output=True, text=True)
    if b_res.returncode == 0 and h_res.returncode == 0 and is_hash_only(b_res.stdout, h_res.stdout):
        suspect.append(f)

print(json.dumps({"suspect_acks": suspect}))
if suspect:
    sys.stderr.write("WARNING: hash-only ack without code/test edits: " + ", ".join(suspect) + "\n")
    sys.exit(1)
PY
