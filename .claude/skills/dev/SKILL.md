---
name: opsis-dev
description: Working ON opsis — the observability library
type: dev
---

# Working on Opsis

## Architecture

Opsis has two ASDF systems:
- `opsis/conditions` — zero dependencies, the signaling API (event condition, emit, correlation)
- `opsis` — full system with sink protocol, stderr-sink, null-sink, with-observability

Optional: `opsis/vigil` — vigil metrics sink

## Key Files

| File | Contains |
|---|---|
| `src/conditions/conditions.lisp` | Event condition, emit, correlation |
| `src/core.lisp` | Sink protocol, with-observability macro |
| `src/sinks/stderr.lisp` | Human-readable text sink |
| `src/sinks/null.lisp` | Silent discard sink |
| `src/sinks/vigil.lisp` | Vigil metrics bridge |
| `src/util.lisp` | Timestamp formatting, level ordering |
| `src/features.lisp` | Telos feature definitions |

## Testing

```lisp
(asdf:test-system "opsis")       ; conditions + sinks + integration
(asdf:test-system "opsis/vigil") ; vigil sink tests
```

## Design Principles

1. **Libraries signal, applications decide** — opsis/conditions has zero opinions on format or destination
2. **Zero cost when unused** — unhandled signal is a no-op
3. **Flat hierarchy** — one event condition with kind slot, no subclassing
4. **CLOS sinks, handler-bind bus** — sinks carry state, condition system provides composability
5. **Telos by convention** — event source strings reference telos feature names for debug-time introspection
