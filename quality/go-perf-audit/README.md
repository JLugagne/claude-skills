---
description: Evidence-based performance audit skill for Go repositories using scaling benchmarks and pprof — maps hot paths from existing tests and specs, measures 1x / 10x / 100x scaling to expose super-linear complexity, lock-held I/O, and allocation/I/O amplification, and produces a concise report with reproducible numbers and a "considered but not findings" appendix.
tags:
  - golang
  - go
  - performance
  - profiling
  - pprof
  - benchmarks
  - audit
---

# go-perf-audit

Find real latency, memory, scalability, and contention bottlenecks in a Go codebase — backed by
measurements, never speculation. Every finding carries reproducible numbers (`ns/op`, `B/op`,
`allocs/op`, scaling ratios, and `go tool pprof` attribution with `file:line`).

## Contents

| File | Description |
|------|-------------|
| `skills/go-perf-audit/SKILL.md` | Full audit workflow: hot-path mapping, scaling benchmarks, pprof analysis, and reporting rules |
