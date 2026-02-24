(in-package #:opsis)

(deffeature opsis-core
  :purpose "Condition-based observability bus for Common Lisp"
  :goals ((:zero-cost "No overhead when no handlers installed")
          (:rich-data "Events carry live CL objects, not formatted strings")
          (:composable "Multiple sinks via handler-bind nesting"))
  :constraints ((:no-format-opinion "Libraries signal, applications format")
                (:flat-hierarchy "One event condition with kind slot"))
  :failure-modes ((:signal-overhead "Condition dispatch has cost on hot paths")
                  (:sink-error "A failing sink could disrupt the signaling chain")))

(deffeature opsis-conditions
  :purpose "Zero-dependency signaling API for library consumers"
  :belongs-to opsis-core
  :goals ((:zero-dependencies "No external deps beyond CL")
          (:tiny-footprint "Under 100 lines"))
  :constraints ((:no-sink-knowledge "Conditions package knows nothing about sinks")))

(deffeature opsis-sinks
  :purpose "Pluggable event consumers with CLOS protocol"
  :belongs-to opsis-core
  :goals ((:extensible "New sinks via subclass + two methods")
          (:filterable "Sinks declare what events they accept"))
  :constraints ((:synchronous "Sinks run inline in signal handler")))
