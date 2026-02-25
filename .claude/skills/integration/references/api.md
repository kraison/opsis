# Opsis API Reference

## `opsis/conditions` package (nickname `opsis/c`)

| Symbol | Type | Description |
|--------|------|-------------|
| `emit` | function | `(emit kind &key level message data source)` — signal event. `level` defaults to `:info`. No-op without handlers. |
| `event` | condition | Base condition type. |
| `event-kind` | reader | Keyword. Required. |
| `event-level` | reader | `:debug` `:info` `:warn` `:error`. Default `:info`. |
| `event-message` | reader | String or nil. |
| `event-data` | reader | Any CL object, typically a plist. |
| `event-source` | reader | String or nil. |
| `event-correlation` | reader | String or nil. Auto-captured from `*correlation-id*` at signal time. |
| `event-timestamp` | reader | Universal time integer. |
| `*correlation-id*` | variable | Current correlation ID. Bound by `with-correlation`. |
| `with-correlation` | macro | `(with-correlation (&optional parent-id) &body)` — binds `*correlation-id*` to parent or fresh ID. |
| `generate-correlation-id` | function | Returns fresh 12-char lowercase hex string (48 bits). |

## `opsis` package

| Symbol | Type | Description |
|--------|------|-------------|
| `with-observability` | macro | `(with-observability (&rest sinks) &body)` — installs sinks via `handler-bind`. Accepts individual sinks and lists of sinks (flattened by `collect-sinks`). Nests. Catches sink errors. |
| `default-sinks` | function | `(default-sinks &key (level :warn))` → list of one `stderr-sink` at given level. |
| `sink` | class | Base. Required slot: `name` (string). Optional: `min-level` (keyword, default `:debug`). |
| `sink-accepts-p` | generic | `(sink event)` → boolean. Default: pass if `level-value(event) >= level-value(sink.min-level)`. |
| `sink-handle` | generic | `(sink event)` — implement this in custom sinks. |
| `stderr-sink` | class | Writes formatted lines to stream. Extra slot: `stream` (default `*error-output*`, captured at instantiation). |
| `null-sink` | class | Accepts and discards all. For testing or silencing. |
| `vigil-sink` | class | Extracts metrics from event data plists. Extra slot: `store`. Load via `opsis/vigil` system. |
| `level-value` | function | `(level-value kw)` → 0/1/2/3 for `:debug`/`:info`/`:warn`/`:error`. Errors on unknown keyword. |

## Level Ordering

`:debug` (0) < `:info` (1) < `:warn` (2) < `:error` (3)

`sink-accepts-p` default method: `(>= (level-value event-level) (level-value sink-min-level))`.

## `vigil-sink` Metric Keys

Extracted from event `data` plist when present and numeric:
`:duration-ms` `:token-count` `:result-size` `:message-count` `:tool-count`

Additionally, all `:error` level events increment the `"errors"` metric regardless of data.

## `stderr-sink` Output Format

```
YYYY-MM-DDTHH:MM:SS [LEVEL] [CORR] source/kind — message data
```

- `[CORR]` omitted if `*correlation-id*` was nil at signal time
- `source/` omitted if `:source` not provided
- `— message` omitted if `:message` not provided
- `data` omitted if nil; truncated at 120 chars
