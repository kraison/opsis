# Opsis (ὄψις)

Condition-based observability for Common Lisp. Libraries signal rich structured events via the CL condition system. Applications install pluggable sinks.

**Design doc:** [opsis-design.md](docs/plans/2026-02-25-opsis-design.md)

## Dependencies

| Dependency | Purpose |
|---|---|
| bordeaux-threads | Thread safety for future sink operations |
| local-time | ISO-8601 timestamp formatting |
| telos | Intent annotations for opsis's own code |
| vigil (optional) | Metrics sink — loaded via `opsis/vigil` system |

## Development

```lisp
(ql:quickload "opsis")           ; load main system
(ql:quickload "opsis/vigil")     ; load with vigil sink
(asdf:test-system "opsis")       ; run tests
(asdf:test-system "opsis/vigil") ; run vigil sink tests
```

## Key Concepts

| Concept | Description |
|---|---|
| `opsis/conditions:event` | The single condition type — flat, with `kind` slot |
| `opsis/conditions:emit` | Signal an event — no-op without handlers |
| `opsis:with-observability` | Install sinks via handler-bind |
| `opsis:default-sinks` | Contract B: stderr at :warn level |
| `opsis:sink` | Base class — subclass + implement `sink-handle` |

This project follows TDD. See the global CLAUDE.md for workflow details.
