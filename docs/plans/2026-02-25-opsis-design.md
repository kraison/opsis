---
title: "Opsis: Condition-Based Observability for Common Lisp"
type: design
permalink: docs/plans/2026-02-25-opsis-design
tags:
  - common-lisp
  - observability
  - opsis
  - condition-system
  - production
---

# Opsis Design Document

**ὄψις** (opsis) — Greek for sight, view, observation.

A condition-based observability library for Common Lisp. Libraries signal rich structured events via the CL condition system. Applications install pluggable sinks that decide how to render, record, or route those events.

## Problem

Our CL projects (ghost, cl-mcp-server, chatterbox, cl-llm-provider) have no structured observability. The current state is `format *error-output*` — no timestamps, no levels, no structure, no metrics. As these systems move toward headless deployment (MCP servers, agent swarms, remote daemons), we cannot diagnose issues without a human at the REPL.

The CL condition system offers something no traditional logging framework can: libraries signal rich CL objects without committing to format, destination, or even whether anyone is listening. This is the foundation for opsis.

## Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Project location | Separate project, independent of cl-llm-provider | All systems use observability, not just LLM consumers |
| System split | `opsis/conditions` (zero deps) + `opsis` (full) | Libraries depend only on the tiny conditions package |
| Condition hierarchy | Flat — one `event` class with `kind` slot | Sinks decide how to categorize, not signalers |
| Correlation ID | 12-char random hex (48 bits), dynamic variable | Human-readable, greppable, collision-resistant at high throughput |
| Sinks v1 | stderr, vigil, null | Build what we need now, no more |
| Sink protocol | CLOS objects + handler-bind bus | Sinks carry state; condition system provides composability |
| Consumer contract | B — sensible default, override at will | `default-sinks` returns stderr at `:warn`; full customisation via `with-observability` |
| Telos integration | B+C — opsis uses telos internally; events reference features by naming convention | Introspection at debug time, not coupling at signal time |

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Application Layer                         │
│                                                              │
│  ghost │ cl-mcp-server │ chatterbox │ user applications     │
│                                                              │
│  Call opsis/c:emit at lifecycle points                       │
│  Depend on: opsis/conditions only                            │
└───────────────────────┬─────────────────────────────────────┘
                        │ CL condition system
                        │ signal + handler-bind
                        ▼
┌─────────────────────────────────────────────────────────────┐
│                    Observability Bus                          │
│                                                              │
│  One condition: opsis/conditions:event                       │
│  Slots: kind, timestamp, source, correlation, level,         │
│         message, data                                        │
│                                                              │
│  Near-zero overhead without handlers (signal returns immediately) │
└───────────────────────┬─────────────────────────────────────┘
                        │ handler-bind in with-observability
                        ▼
┌─────────────────────────────────────────────────────────────┐
│                    Sink Layer (pluggable)                     │
│                                                              │
│  ┌─────────────┐  ┌─────────────┐  ┌──────────────┐        │
│  │ stderr-sink  │  │ vigil-sink  │  │ null-sink     │       │
│  │              │  │             │  │               │       │
│  │ Formatted    │  │ Extracts    │  │ Discards      │       │
│  │ text to      │  │ metrics,    │  │ all events    │       │
│  │ *error-      │  │ feeds       │  │ (testing)     │       │
│  │ output*      │  │ vigil       │  │               │       │
│  └─────────────┘  └─────────────┘  └──────────────┘        │
└─────────────────────────────────────────────────────────────┘
```

## System Structure

Project lives at `/Users/quasi/quasilabs/projects/opsis/`.

```
opsis/
├── opsis.asd
├── src/
│   ├── conditions/
│   │   ├── package.lisp      — opsis/conditions package (nickname: opsis/c)
│   │   └── conditions.lisp   — event condition, emit, correlation
│   ├── package.lisp           — opsis package
│   ├── core.lisp              — sink protocol, with-observability
│   ├── sinks/
│   │   ├── stderr.lisp        — stderr-sink
│   │   ├── vigil.lisp         — vigil-sink
│   │   └── null.lisp          — null-sink
│   └── util.lisp              — timestamp formatting, short-id generation
└── tests/
    ├── conditions-test.lisp
    ├── sinks-test.lisp
    └── integration-test.lisp
```

Two ASDF systems in one .asd file:

- **`opsis/conditions`** — zero external dependencies. Contains condition definition, `emit`, correlation ID infrastructure.
- **`opsis`** — depends on `opsis/conditions`, `bordeaux-threads`, optionally `vigil`. Contains sink protocol, sinks, `with-observability` macro.

## The Condition: opsis/conditions:event

```lisp
(define-condition event (condition)
  ((kind        :initarg :kind
                :reader event-kind
                :type keyword)
   (timestamp   :initarg :timestamp
                :reader event-timestamp
                :initform (get-universal-time))
   (source      :initarg :source
                :reader event-source
                :initform nil
                :type (or null string))
   (correlation :initarg :correlation
                :reader event-correlation
                :initform *correlation-id*
                :type (or null string))
   (level       :initarg :level
                :reader event-level
                :initform :info
                :type keyword)
   (message     :initarg :message
                :reader event-message
                :initform nil
                :type (or null string))
   (data        :initarg :data
                :reader event-data
                :initform nil))
  (:documentation "A single observability event. KIND identifies what happened.
LEVEL is one of :debug :info :warn :error.
DATA carries rich CL objects — the sink decides how to render them."))
```

### Slot Design

- **kind** — open-ended keyword: `:llm-call-started`, `:tool-exec-completed`, `:request-received`, `:agent-spawned`. No closed enum.
- **level** — `:debug` < `:info` < `:warn` < `:error`. For sink filtering. Defaults to `:info`.
- **message** — optional human-readable string. Libraries may provide one; sinks can also generate their own from kind + data.
- **data** — plist or any CL object. Rich payload. A tool completion might carry `(:tool-name "grep" :duration-ms 42 :result-size 1024)`.
- **source** — string identifying origin. Uses telos feature names by convention (e.g. `"ghost.tools"`, `"cl-llm-provider"`).
- **correlation** — auto-captured from `*correlation-id*` dynamic variable.

### Signaling API

```lisp
(defvar *correlation-id* nil
  "Current correlation ID, dynamically bound.")

(defun emit (kind &key (level :info) message data source)
  "Signal an observability event. No-op if no handlers installed."
  (signal 'event
          :kind kind
          :level level
          :message message
          :data data
          :source source))

(defun generate-correlation-id ()
  "12-char random hex string (48 bits)."
  (format nil "~(~12,'0x~)" (random #xFFFFFFFFFFFF)))

(defmacro with-correlation ((&optional parent-id) &body body)
  "Execute BODY with a fresh or inherited correlation ID."
  `(let ((*correlation-id* (or ,parent-id (generate-correlation-id))))
     ,@body))
```

## The Sink Protocol

```lisp
(defgeneric sink-accepts-p (sink event)
  (:documentation "Return T if SINK wants to handle EVENT."))

(defgeneric sink-handle (sink event)
  (:documentation "Process EVENT through SINK. Called only if sink-accepts-p."))

(defclass sink ()
  ((name :initarg :name :reader sink-name :type string)
   (min-level :initarg :min-level :reader sink-min-level :initform :debug))
  (:documentation "Base class for observability sinks."))
```

Level ordering for filtering: `:debug` < `:info` < `:warn` < `:error`.

Default `sink-accepts-p` on the base class filters by `min-level`. Subclasses can specialize further (by kind, source, etc.).

### stderr-sink

```lisp
(defclass stderr-sink (sink)
  ((stream :initarg :stream :reader sink-stream
           :initform *error-output*)))
```

Output format:
```
2026-02-25T14:30:02 [WARN] [ax7f3b2c] tool-exec-failed — Grep timed out (:duration-ms 5000)
```

Fields: ISO-8601 timestamp, level, correlation ID, kind, message, abbreviated data.

Calls `force-output` after each write — critical for MCP servers where stderr may be buffered.

### vigil-sink

```lisp
(defclass vigil-sink (sink)
  ((store :initarg :store :reader sink-store)))
```

Extracts numeric values from event data and calls `vigil:record!`. Handles events whose data contains known metric keys (`:duration-ms`, `:token-count`, etc.). Activity events with `level :error` increment error counters.

### null-sink

```lisp
(defclass null-sink (sink) ())
```

Discards all events. For testing or explicit silencing.

## The Macro

```lisp
(defun collect-sinks (args)
  "Flatten a list that may contain sink objects or lists of sink objects."
  (loop for a in args
        if (typep a 'sink) collect a
        else if (listp a) nconc (collect-sinks a)
        else do (error "~A is not a sink or list of sinks" a)))

(defmacro with-observability ((&rest sinks) &body body)
  "Execute BODY with observability SINKS installed.
Accepts individual sink objects and lists (e.g. from default-sinks)."
  `(let ((sinks (collect-sinks (list ,@sinks))))
     (handler-bind
         ((event (lambda (e)
                   (dolist (s sinks)
                     (when (sink-accepts-p s e)
                       (handler-case (sink-handle s e)
                         (error (c)
                           (ignore-errors
                             (format *error-output*
                                     "~&opsis: sink ~A failed: ~A~%"
                                     (sink-name s) c))))))))))
       ,@body)))

(defun default-sinks (&key (level :warn))
  "Return a list of sinks providing sensible defaults.
Stderr at the given LEVEL."
  (list (make-instance 'stderr-sink :name "default" :min-level level)))
```

`with-observability` accepts both individual sink objects and lists of sinks, flattening as needed. This means `(with-observability ((default-sinks)) ...)` works naturally. Each sink call is wrapped in `handler-case` — a failing sink cannot break application logic. Errors are reported to `*error-output*` and other sinks continue processing.

`with-observability` nests naturally — inner calls add handlers in dynamic scope. Note that in nested contexts, outer handlers also see inner events. This is inherent to `handler-bind` and is the intended behavior: an application-level sink sees all events, while a framework-level sink sees only its scope. If duplication is a concern, use source-based filtering in `sink-accepts-p`.

## Correlation IDs

12-character lowercase hex strings (48 bits of entropy). Generated by `generate-correlation-id`. Flow through dynamic scope via `*correlation-id*`. 48 bits gives collision resistance well beyond single-process workloads while remaining human-readable and grep-friendly.

```lisp
;; At request boundary
(opsis/c:with-correlation ()
  ;; All events within carry the same correlation ID
  (handle-mcp-request req))

;; Sub-agent inherits parent correlation
(opsis/c:with-correlation (*correlation-id*)
  (delegate-to-sub-agent task))
```

Events auto-capture `*correlation-id*` at signal time. Sinks include it in output. Post-mortem analysis greps by correlation ID to trace a complete interaction.

## Integration Points

These are changes in consumer projects, not in opsis itself.

### ghost

A new observability subscriber translates ghost's typed events into opsis signals:

```lisp
(defun make-observability-subscriber ()
  (lambda (event)
    (typecase event
      (tool-start-event
       (opsis/c:emit :tool-exec-started
                     :source "ghost.tools"
                     :data (list :tool-name (tool-name event)
                                 :call-id (call-id event))))
      (tool-end-event
       (opsis/c:emit :tool-exec-completed
                     :level (if (error-p event) :error :info)
                     :source "ghost.tools"
                     :data (list :tool-name (tool-name event)
                                 :duration-ms (duration event)
                                 :error-p (error-p event))))
      (turn-end-event
       (opsis/c:emit :agent-turn-completed
                     :source "ghost.agent"
                     :data (list :tool-count (length (tool-results event))))))))
```

Ghost depends on `opsis/conditions` only. The subscriber is opt-in.

### cl-llm-provider

Hook-based bridge:

```lisp
(defun install-observability-hooks (&optional (hooks *global-hooks*))
  (add-hook hooks :before-request
            (lambda (provider messages &rest args)
              (opsis/c:emit :llm-call-started
                            :source "cl-llm-provider"
                            :data (list :provider (type-of provider)
                                        :message-count (length messages)))))
  (add-hook hooks :after-response
            (lambda (response elapsed)
              (opsis/c:emit :llm-call-completed
                            :source "cl-llm-provider"
                            :data (list :duration-ms (* elapsed 1000)
                                        :tokens (getf (getf response :usage)
                                                      :total-tokens))))))
```

### cl-mcp-server

Add `opsis/c:emit` at key points:

```lisp
;; Startup
(opsis/c:emit :server-started :source "cl-mcp-server" :level :info
              :message "MCP server ready")

;; Per request
(opsis/c:emit :request-received :source "cl-mcp-server"
              :data (list :method (request-method req)))

;; On error
(opsis/c:emit :request-failed :source "cl-mcp-server" :level :error
              :message (princ-to-string condition)
              :data (list :method (request-method req)))
```

### Application wiring (e.g. chatterbox)

```lisp
(defun run-chatterbox ()
  (opsis:with-observability
      ((make-instance 'opsis:stderr-sink :name "console" :min-level :info)
       (make-instance 'opsis:vigil-sink :name "metrics" :store (vigil:global-store)))
    (cl-llm-provider:install-observability-hooks)
    (opsis/c:with-correlation ()
      (run-mcp-server))))
```

## Telos Integration

Opsis uses telos for its own code:

- `deffeature` for the opsis feature hierarchy (`opsis-core`, `opsis-sinks`, `opsis-conditions`)
- `defclass/i` for sink classes
- `defun/i` for key functions

Events reference telos features by convention in the `source` slot (e.g. `"ghost.tools"` maps to ghost's `tool-system` feature). At debug time, a developer or agent can query telos to enrich understanding — "what feature is this? what are its failure modes?" — without the event itself carrying that weight.

## Explicit Non-Goals (v1)

- No JSON sink — stderr text suffices
- No file sink or log rotation — systemd/journald handles this
- No HTTP health endpoint
- No OpenTelemetry compatibility
- No async/buffered sinks — events are low-frequency (LLM calls take seconds)
- No log sampling or rate limiting
- No configuration files — CL is the configuration language
- No automatic `*standard-output*` rebinding — cl-mcp-server's responsibility
- No thread supervision — ghost should adopt Moira independently

## Dependencies

**opsis/conditions:**
- None (pure Common Lisp)

**opsis:**
- `opsis/conditions`
- `bordeaux-threads` (thread-safe sink operations — next priority after v1 stabilisation)
- `local-time` (ISO-8601 timestamp formatting)
- `telos` (for opsis's own intent annotations)
- Optional: `vigil` (vigil-sink only, loaded via ASDF feature or secondary system)

## Research Foundation

This design builds on two research documents:

- [CL Logging Landscape](../../notes/2026-02-25-common-lisp-logging-landscape-research.md) — survey of log4cl, LLOG, vom, log5, a-cl-logger
- [CL Production Observability](../../notes/2026-02-25-common-lisp-production-observability-research.md) — deep dive into deployment scenarios, SBCL introspection, Grammarly case study, condition-based architecture
