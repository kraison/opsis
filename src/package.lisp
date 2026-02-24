(defpackage #:opsis
  (:use #:cl #:telos)
  (:local-nicknames (#:bt #:bordeaux-threads)
                    (#:lt #:local-time)
                    (#:oc #:opsis/conditions))
  (:export
   ;; Sink protocol
   #:sink
   #:sink-name
   #:sink-min-level
   #:sink-accepts-p
   #:sink-handle

   ;; Concrete sinks
   #:stderr-sink
   #:sink-stream
   #:null-sink

   ;; Macro
   #:with-observability

   ;; Convenience
   #:default-sinks

   ;; Level utilities
   #:level-value))
