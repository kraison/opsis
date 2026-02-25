---
name: opsis-integration
description: Using opsis in your Common Lisp project
type: integration
---

# Using Opsis

Opsis is condition-based observability for Common Lisp. Libraries signal structured events via `opsis/c:emit` (a thin `signal` wrapper — no-op without handlers). Applications install sinks that decide where events go. The two roles never meet: libraries depend on `opsis/conditions` only; applications depend on `opsis`.

## Quick Start

```lisp
(ql:quickload "opsis")

(opsis:with-observability ((opsis:default-sinks :level :info))
  (opsis/c:with-correlation ()
    (run-my-application)))
```

Output on stderr:
```
2026-02-25T14:30:02 [INFO] [c898c1a6] my-lib/server-started — ready
```

## Core Concepts

| Concept | Description |
|---------|-------------|
| `opsis/conditions` (`opsis/c`) | Zero-dep signaling package. Libraries depend on this only. |
| `opsis` | Full package: sinks, `with-observability`, formatting. Applications depend on this. |
| `event` | Single condition type. Carries: kind, level, message, data, source, correlation, timestamp. |
| `emit` | Signals an `event`. No-op if no `with-observability` is active. |
| `sink` | CLOS base class. Subclass + implement `sink-handle`. |
| `with-observability` | Installs sinks via `handler-bind`. Nests. Catches sink errors — body never aborts. |
| `with-correlation` | Binds `*correlation-id*`. Events auto-capture it at signal time. |

## Common Patterns

### PATTERN-001: Library signaling

In `.asd`: `:depends-on ("opsis/conditions")`. At lifecycle points:

```lisp
;; <!-- Not machine-verified: requires application context -->
(opsis/c:emit :request-received :source "my-lib" :level :info
              :data (list :method method))
(opsis/c:emit :request-failed  :source "my-lib" :level :error
              :message (princ-to-string condition))
```

### PATTERN-002: Application wiring

```lisp
;; One-liner default — stderr at :warn
(opsis:with-observability ((opsis:default-sinks))
  (opsis/c:with-correlation () (run-server)))

;; Custom: multiple sinks (vigil-sink requires opsis/vigil loaded)
(opsis:with-observability
    ((make-instance 'opsis:stderr-sink :name "log" :min-level :debug)
     (make-instance 'opsis:vigil-sink  :name "metrics" :store my-store))
  (opsis/c:with-correlation () (run-server)))
```

### PATTERN-003: Correlation across boundaries

```lisp
(opsis/c:with-correlation ()
  (handle-request req)
  ;; Sub-process inherits parent ID
  (opsis/c:with-correlation (opsis/c:*correlation-id*)
    (delegate-to-worker task)))
```

### PATTERN-004: Custom sink

```lisp
;; MUST use defclass/i or (:metaclass telos:intentful-class) — see PITFALL-001
(telos:defclass/i my-sink (opsis:sink)
  ((records :initform nil :accessor my-sink-records))
  (:role "record collector") (:purpose "accumulate events"))

(defmethod opsis:sink-handle ((sink my-sink) event)
  (push (list (opsis/c:event-kind event) (opsis/c:event-data event))
        (my-sink-records sink)))

;; Optional: filter beyond level
(defmethod opsis:sink-accepts-p ((sink my-sink) event)
  (and (call-next-method)
       (string= "my-lib" (opsis/c:event-source event))))
```

### PATTERN-005: Nesting scopes

```lisp
(opsis:with-observability (app-sink)       ; outer: sees all events
  (do-setup)
  (opsis:with-observability (debug-sink)   ; inner: sees only events below
    (do-inner-work))
  (do-teardown))
```

## Pitfalls

### PITFALL-001: Plain `defclass` to subclass `sink`

`opsis:sink` uses `telos:intentful-class` metaclass. Plain `defclass` fails at class definition time with `INVALID-SUPERCLASS`.

```lisp
;; WRONG
(defclass my-sink (opsis:sink) ())

;; CORRECT — option A
(telos:defclass/i my-sink (opsis:sink) () (:role "…") (:purpose "…"))

;; CORRECT — option B
(defclass my-sink (opsis:sink) () (:metaclass telos:intentful-class))
```

### PITFALL-002: Top-level `stderr-sink`

`stderr-sink` captures `*error-output*` at instantiation. Top-level `defvar` captures the wrong binding.

```lisp
;; WRONG
(defvar *sink* (make-instance 'opsis:stderr-sink :name "app"))

;; CORRECT — instantiate inside the function
(defun run ()
  (opsis:with-observability ((make-instance 'opsis:stderr-sink :name "app")) ...))
```

### PITFALL-003: Library depending on `opsis`

```lisp
:depends-on ("opsis")             ; WRONG — forces heavy deps on consumers
:depends-on ("opsis/conditions")  ; CORRECT — zero external deps
```

### PITFALL-004: Nested `with-observability` duplicates events

Outer handlers see events from inner scopes. This is inherent to `handler-bind`:

```lisp
(opsis:with-observability (app-sink)       ; sees ALL events (3 total)
  (emit :before :level :info)
  (opsis:with-observability (debug-sink)   ; sees only its own (1 total)
    (emit :inner :level :info))            ; ← dispatched to BOTH sinks
  (emit :after :level :info))
```

If both sinks write to stderr, `:inner` produces two log lines. If both feed vigil, metrics double-count. This is by design — use `sink-accepts-p` with source filtering to scope sinks when duplication is unwanted.

### PITFALL-005: Invalid level keywords

The level set is `:debug`, `:info`, `:warn`, `:error`. Unknown keywords (e.g. `:critical`) pass through `emit` without error but cause a `TYPE-ERROR` when a sink's `sink-accepts-p` calls `level-value`. Validation happens at sink filtering time, not at signal time — this is intentional (libraries signal, applications validate).

## References

- [Full API reference](references/api.md) — all symbols, level ordering, output format, vigil metric keys
- [Design doc](../../../docs/plans/2026-02-25-opsis-design.md) — architecture decisions, integration examples for ghost/cl-mcp-server/cl-llm-provider
