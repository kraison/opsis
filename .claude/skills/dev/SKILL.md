---
name: opsis-dev
description: Working ON opsis — the observability library
type: dev
---

# Working on Opsis

## What Is Opsis

Condition-based observability for Common Lisp. Libraries depend on `opsis/conditions` (zero deps) and call `opsis/c:emit`. Applications depend on `opsis`, install sinks via `with-observability`. The CL condition system is the bus — `emit` is a no-op when no handlers are installed.

## Quick Reference

```lisp
(ql:quickload "opsis")           ; load main system
(ql:quickload "opsis/vigil")     ; load vigil sink
(asdf:test-system "opsis/conditions") ; conditions tests
(asdf:test-system "opsis")            ; sinks + integration tests
(asdf:test-system "opsis/vigil")      ; vigil sink tests
```

## Architecture

Two ASDF systems:
- `opsis/conditions` — zero external dependencies. Condition `event`, `emit`, correlation.
- `opsis` — sink protocol, `with-observability`, stderr/null sinks. Depends on `opsis/conditions`, `bordeaux-threads`, `local-time`, `telos`.

Optional: `opsis/vigil` — vigil metrics sink. Depends on `opsis` + `vigil`.

```dot
digraph systems {
  rankdir=LR
  "opsis/conditions" [label="opsis/conditions\n(zero deps)"]
  "opsis" -> "opsis/conditions"
  "opsis/vigil" -> "opsis"
  "opsis/vigil" -> "vigil"
}
```

## Key Files

| File | Contains |
|------|----------|
| `src/conditions/package.lisp` | `opsis/conditions` package (nickname `opsis/c`) |
| `src/conditions/conditions.lisp` | `event` condition, `emit`, correlation |
| `src/package.lisp` | `opsis` package exports |
| `src/core.lisp` | `sink` base class, `with-observability`, `default-sinks` |
| `src/sinks/stderr.lisp` | `stderr-sink` — timestamped text lines |
| `src/sinks/null.lisp` | `null-sink` — discard all |
| `src/sinks/vigil.lisp` | `vigil-sink` — metrics extraction |
| `src/util.lisp` | `level-value`, `format-timestamp`, `abbreviate-data` |
| `src/features.lisp` | Telos feature definitions |

## Invariants

### INV-001: Near-zero overhead signaling
`emit` MUST NOT perform I/O when no `handler-bind` for `opsis/c:event` is active. Overhead is one function call + `signal` returning immediately.
Check: evaluate `(opsis/c:emit :test :level :info)` without `with-observability` → returns `NIL`, no output.

### INV-002: Sink errors do not propagate
`with-observability` catches errors from `sink-handle` and prints to `*error-output*`. Body execution continues.
Consequence: a broken sink cannot crash the application.

### INV-003: Level ordering
`(opsis:level-value level)` returns 0/1/2/3 for `:debug`/`:info`/`:warn`/`:error`.
`sink-accepts-p` default: passes if `(>= (level-value event-level) (level-value sink-min-level))`.

### INV-004: Correlation auto-capture
`event` condition captures `*correlation-id*` at signal time (in `(signal 'event ...)` call). Correlation IDs are 12-char lowercase hex (48 bits). Later rebinds of `*correlation-id*` do not affect already-signaled events.

### INV-005: Sink list flattening
`with-observability` accepts both individual sink objects and lists of sinks. `collect-sinks` flattens one or more levels. Non-sink, non-list values signal an error at macro expansion runtime.

## Rules

### RULE-001: Sink metaclass compatibility

**Rule**: Subclasses of `opsis:sink` MUST use `telos:defclass/i` or `(:metaclass telos:intentful-class)`.

**Rationale**: `opsis:sink` uses `telos:intentful-class` metaclass. Standard `defclass` produces an incompatible `standard-class`.

**Violation consequence**: `INVALID-SUPERCLASS` error at class definition time.

**Correct forms**:
```lisp
;; Option A — preferred for opsis internals
(telos:defclass/i my-sink (opsis:sink) () (:role "…") (:purpose "…"))

;; Option B — when telos annotations not needed
(defclass my-sink (opsis:sink) () (:metaclass telos:intentful-class))
```

### RULE-002: stderr-sink stream capture

**Rule**: `stderr-sink` MUST be instantiated inside a function, not at top level.

**Rationale**: The `:stream` slot defaults to `*error-output*` at instantiation time. Top-level `defvar` captures the wrong binding.

**Violation consequence**: Sink writes to a stale stream, output lost.

### RULE-003: System boundary

**Rule**: Libraries MUST depend on `opsis/conditions` only, not `opsis`.

**Rationale**: `opsis` pulls in `bordeaux-threads`, `local-time`, `telos`. Libraries should not impose these on their consumers.

## Testing Strategy

| Suite | Command | What it covers |
|-------|---------|----------------|
| conditions | `(asdf:test-system "opsis/conditions-tests")` | `emit`, correlation, event slots |
| sinks | `(asdf:test-system "opsis")` | sink-accepts-p, stderr-sink format, null-sink |
| integration | `(asdf:test-system "opsis")` | full stack: emit → with-observability → sink output |
| vigil | `(asdf:test-system "opsis/vigil")` | metric extraction, error counting |

Tests use fiveam. New tests go in the appropriate test file under `tests/`.

## Output Format

`stderr-sink` produces one line per event:
```
2026-02-25T14:30:02 [WARN] [ax7f3b2c] source/kind — message (:data plist...)
```
Fields: ISO-8601 timestamp, level, correlation (omitted if nil), source/kind (source omitted if nil), message (omitted if nil), abbreviated data (omitted if nil, truncated at 120 chars).

## References

- [Design doc](../../../docs/plans/2026-02-25-opsis-design.md) — architecture decisions, integration patterns for ghost/cl-llm-provider/cl-mcp-server
