---
name: go-perf-audit
description: "Run an evidence-based performance audit on a Go repository using scaling benchmarks and pprof (CPU, memory allocations, mutex/block contention, and escape analysis). Maps hot paths from existing tests and specs without profiling raw unit tests, measures 1x / 10x / 100x scaling to expose super-linear complexity, lock-held I/O, and allocation/I/O amplification, and produces a concise report with reproducible numbers and a 'considered but not findings' appendix. Use before a release, after implementing a new domain or vertical slice, when latency or memory usage degrades, or whenever asked to audit or profile Go performance."
---

# Go Performance Audit (`pprof` + Scaling Benchmarks)

Find real latency, memory, scalability, and contention bottlenecks in a Go codebase — backed by
measurements, never speculation.

## Core Rules

1. **No measurement, no finding.** Every finding must carry reproducible numbers (`ns/op`, `B/op`,
   `allocs/op`, scaling ratio across sizes, and `go tool pprof` attribution with `file:line`). Static
   code reading is only for choosing what to measure, never for reporting a finding.
2. **Never profile raw unit tests as the workload.** Unit tests spend most of their time in setup
   (`t.TempDir()`, fixture writes, Docker/Postgres boot), run on tiny inputs ($N \approx 3$), and
   often run under `-race`. Use existing tests ONLY as a map of entry points and fixture factories.
3. **Never run benchmarks with `-race`.** The race detector distorts both CPU time and heap
   allocations. Reserve `-race` for correctness verification after fixes.
4. **Ignore cold paths.** Startup, flag parsing, one-shot migrations, error-formatting paths, and
   test helpers are out of scope unless the user explicitly targets cold-start latency (e.g. a
   short-lived CLI command).
5. **Respect architecture and explicit trade-offs.** Read `.go-arch-lint.yml`, `CLAUDE.md`, and
   ADRs/TDRs before recommending fixes. Never propose changes that break bounded-context isolation,
   remove security/size limits, or silently contradict an accepted ADR/TDR (for example, a
   deliberate "no cache" decision). If an ADR trade-off creates a measurable bottleneck at scale,
   report the measured curve neutrally and focus fixes on what is allowed within the decision.
6. **Read-only by default.** Unless the user explicitly asks to apply fixes (`--fix` or "fix the
   bottlenecks"), leave the repository completely clean: delete all scratch benchmark files and
   temporary `.prof` outputs before writing the final report, and verify `git status --short`.
7. **Token discipline.** Wrap noisy commands in `scripts/q.sh` if the repo has it, send profiles to
   a temp directory (`/tmp/go-perf-audit-$$`), and use text-only `pprof` views (`-top`, `-list`).
   Never dump raw traces or full benchmark logs into the report.

---

## Phase 1 — Reconnaissance & Hot-Path Map

Before writing any benchmark:

1. Read `go.mod`, `CLAUDE.md`, `.go-arch-lint.yml` (if present), and relevant ADRs/TDRs or `tropis`
   specs to understand the system's workload, concurrency model, and deliberate constraints.
2. Inspect entry points (`cmd/`, `inbound/`, HTTP handlers, RPC/LSP loops, CLI commands, scanners,
   parsers, SQL/storage adapters) and existing `*_test.go` / `Benchmark*` files to see how fixtures
   and modules are constructed.
3. Build a **Hot-Path Table** listing 3–8 candidate paths with:
   - Entry point (`file:line` / symbol)
   - Trigger frequency (per keystroke, per HTTP request, per CLI run, per background tick)
   - Primary scaling axes ($N$): e.g., number of files/rules/rows, document size in lines/bytes,
     tags per file, concurrent callers
   - Target budget (from specs/SLAs if stated, otherwise an explicit engineering target — e.g.,
     `< 50 ms` interactive hover/didChange, `< 500 ms` CLI check/verify, `< 100 ms` p95 API query)
4. Do a quick static triage strictly to prioritize suspects to measure:
   - Nested loops or $O(N)$ helpers called inside $O(N)$ loops (e.g., rescanning a whole buffer per
     match, repeated `strings.Split`, repeated `regexp.Compile`)
   - `sync.Mutex` / `sync.RWMutex` held across disk I/O, network/DB calls, or full-referential loads
   - Repeated full-tree walks, unbuffered I/O, JSON/YAML re-encoding, or reflection in inner loops
   - Slice/map growth without capacity hints in hot loops, unnecessary `[]byte` ↔ `string` copies
   - N+1 queries or missing pagination/limits in storage adapters; goroutine or `time.Timer` leaks

---

## Phase 2 — Scaling Benchmarks & Profiling

### 1. Build isolated scratch benchmarks

Create a temporary file (e.g. `perf_audit_scratch_test.go` in the target package or an external
`_test` package using existing test builders) with benchmarks named `BenchmarkPerfAudit<Area>`.

Mandatory benchmark rules:
- Run all expensive fixture setup **before** `b.ResetTimer()`.
- Use `b.ReportAllocs()`.
- Assign return values to a package-level sink (or `runtime.KeepAlive`) to prevent dead-code
  elimination.
- Measure **three scale points** — **$1\times$, $10\times$, $100\times$** — along the dominant axis
  (e.g., 10 / 100 / 1 000 files, lines, rules, or rows) using `b.Run(...)`.
- For shared-state servers (HTTP, LSP, caches, pools), add a `b.RunParallel` benchmark to expose
  lock contention and goroutine blocking.
- For SQL/Postgres repositories (when Docker/test DB is available), also count queries per call and
  run `EXPLAIN (ANALYZE, BUFFERS)` at the $100\times$ row count.

### 2. Run benchmarks and capture `pprof` profiles

```bash
PROF_DIR=$(mktemp -d /tmp/go-perf-audit.XXXXXX)

# CPU + Heap allocations (NO -race)
go test -run='^$' -bench='^BenchmarkPerfAudit' -benchmem -benchtime=2s \
  -cpuprofile="$PROF_DIR/cpu.prof" \
  -memprofile="$PROF_DIR/mem.prof" \
  ./path/to/pkg

# Contention (only for concurrent / mutex-heavy paths)
go test -run='^$' -bench='^BenchmarkPerfAudit.*Parallel' -benchtime=2s \
  -mutexprofile="$PROF_DIR/mutex.prof" \
  -blockprofile="$PROF_DIR/block.prof" \
  ./path/to/pkg
```

Adjust `-benchtime` (`500ms`–`2s`) so the whole audit stays fast (typically under 3–5 minutes). Do
not use `-count=1` only as a habit — benchmarks are never cached by `go test`.

### 3. Inspect profiles (text-only, line-level)

```bash
# Dominant CPU callers (cumulative and flat)
go tool pprof -top -cum -nodecount=25 "$PROF_DIR/cpu.prof"
go tool pprof -top -nodecount=20 "$PROF_DIR/cpu.prof"

# Dominant heap allocations (bytes and object count -> GC pressure)
go tool pprof -top -nodecount=25 -alloc_space "$PROF_DIR/mem.prof"
go tool pprof -top -nodecount=25 -alloc_objects "$PROF_DIR/mem.prof"

# Line-by-line attribution for every top suspect
go tool pprof -list='HotFunctionName' "$PROF_DIR/cpu.prof"
go tool pprof -list='HotFunctionName' -alloc_space "$PROF_DIR/mem.prof"

# Lock contention (when captured)
go tool pprof -top -cum -nodecount=20 "$PROF_DIR/mutex.prof"
go tool pprof -list='ContendedFunc' "$PROF_DIR/mutex.prof"

# Escape analysis ONLY for confirmed top allocation sites
go build -gcflags='-m=2' ./path/to/pkg 2>&1 | grep -E 'escapes to heap|moved to heap' | head -n 40
```

### 4. Classify scaling behavior

For each hot path, compute the $10\times \to 100\times$ growth ratios for both `ns/op` and `B/op`:
- **~10×**: Linear $O(N)$ — healthy unless constant factor breaches the latency/memory budget.
- **~12–15×**: $O(N \log N)$ — usually expected for sorting/indexing.
- **> 25× (especially ~80–100×)**: Super-linear ($O(N^2)$ or amplification bug) — strong finding.
- **Unbounded / growing across iterations**: Memory or goroutine leak — critical finding.

---

## Phase 3 — Materiality Gate & Severity

Promote a measurement to a **Finding** ONLY if it passes ALL of:
1. It occurs on a real hot path (not setup, test harness, or cold path).
2. It is backed by scaling numbers AND `pprof` line-level attribution (or `EXPLAIN ANALYZE`).
3. It meets at least one materiality threshold:
   - **Critical**: Super-linear blowup ($O(N^2)$ / exponential) on user-controlled or repo-scaled
     input, unbounded allocation/OOM risk at realistic scale, lock held across I/O blocking
     concurrent callers, or goroutine/FD leak.
   - **High**: Breaches the hot-path latency or memory budget at $10\times$–$100\times$ scale,
     N+1 I/O or SQL amplification, or > 30% of hot-path CPU/allocs spent in avoidable work.
   - **Medium**: 10–30% of hot-path CPU or heavy GC pressure (`allocs/op`) with a small, clean,
     idiomatic fix.
   - **Low**: 5–10% localized win with near-zero complexity cost.

**Drop (do NOT report as findings):**
- Micro-optimizations under 5% end-to-end impact on the hot path.
- Clever/fragile tricks (`unsafe`, premature `sync.Pool`, custom allocators) unless `alloc_objects`
  is proven to dominate latency/GC and a simpler fix (preallocation, streaming, hoist out of loop)
  does not suffice.
- Architectural style critiques (that belongs to code review, not perf audit).

Move any profiled path that stayed linear and within budget into the **Appendix — Considered but
not findings**.

---

## Phase 4 — Optional Fix Mode (only when requested)

If the user asks to implement or prove optimizations:

1. Capture baseline before editing:
   ```bash
   go test -run='^$' -bench='^BenchmarkPerfAudit<Target>' -benchmem -count=6 ./path/to/pkg > "$PROF_DIR/before.txt"
   ```
2. Apply the smallest idiomatic fix that preserves all contracts, security bounds, and
   `.go-arch-lint.yml` rules.
3. Verify correctness first: `go test -race ./...` (and `tropis verify` / `go-arch-lint` if
   present).
4. Capture after editing:
   ```bash
   go test -run='^$' -bench='^BenchmarkPerfAudit<Target>' -benchmem -count=6 ./path/to/pkg > "$PROF_DIR/after.txt"
   ```
5. Compare with `benchstat "$PROF_DIR/before.txt" "$PROF_DIR/after.txt"` (if `benchstat` is not
   installed, compute and report the median and min/max across the 6 runs). **Revert** any
   optimization whose delta is statistically insignificant (`~`) or adds complexity for < 5% gain.
6. Decide whether to keep a clean, fast regression benchmark (only if the user asked for fixes and
   the benchmark runs in `< 1s` under `go test -run='^$'`).

---

## Phase 5 — Cleanup & Report

Before finalizing:
- Remove all scratch benchmark files and `$PROF_DIR`.
- Run `git status --short` to confirm no scratch artifacts remain (and zero modified files in
  read-only audit mode).

Write the report in this exact structure:

```markdown
# <repo> — Go Performance Audit Report (<YYYY-MM-DD>)

- **Commit:** `<short-sha>`
- **Environment:** Go `<version>`, `<GOOS>/<GOARCH>`, `<CPU / GOMAXPROCS model>`
- **Scope:** <packages / domains audited>
- **Mode:** Read-only audit | Audit + verified fixes

## Executive Summary
- **Findings:** <N> Critical · <N> High · <N> Medium · <N> Low
- **Top bottlenecks:** 2–3 concrete sentences naming the biggest measured costs.

## Hot-Path Scaling Matrix

| Hot path | Axis ($N$) | $1\times$ | $10\times$ | $100\times$ | $10\times \to 100\times$ ratio | Scaling | Budget | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ... | ... | `... ns/op · ... B/op` | ... | ... | `...x time / ...x mem` | $O(N)$ / $O(N^2)$ | `< 50 ms` | OK / Finding |

## Findings

### PERF-01 — <Short title> [<Severity>]
- **Category:** Complexity | Allocations/GC | Lock Contention | I/O & SQL Amplification | Leak
- **Location:** `path/to/file.go:line` (`FuncName`)
- **Evidence:**
  - Scaling: `$1\times` -> `$10\times` -> `$100\times` (`ns/op`, `B/op`, `allocs/op`)
  - `pprof`: exact top/list lines showing `% flat`, `% cum`, or `alloc_space` / `alloc_objects`
- **Root cause:** 2–4 concise sentences explaining *why* it scales poorly or allocates heavily.
- **Recommended fix:** Concrete, idiomatic Go change respecting `.go-arch-lint.yml` and ADRs.
- **Expected impact:** Quantitative estimate (or `benchstat` before/after table if fixed).

## Appendix — Considered but not findings
- `<Hot path>` (`file:line`): measured at $100\times$ (`... ms`, `... MB`, linear ratio `...x`),
  within budget `<...>`.
- `<ADR/TDR trade-off>` (e.g. deliberate uncached read): measured `... ms` at `...` items;
  documented trade-off respected.
```
