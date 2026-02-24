(in-package #:opsis)

(defclass/i stderr-sink (sink)
  ((stream :initarg :stream
           :reader sink-stream
           :initform *error-output*))
  (:feature opsis-sinks)
  (:role "Human-readable text sink")
  (:purpose "Format events as timestamped text lines for stderr/journald")
  (:documentation "Writes formatted event lines to a stream (default: *error-output*).
Calls force-output after each write — critical for MCP servers.
NOTE: The stream is captured at instantiation time. Create the sink in the
dynamic context where *error-output* is bound correctly, or pass :stream
explicitly. Do not create at top level with defvar."))

(defmethod sink-handle ((sink stderr-sink) event)
  "Format EVENT as a human-readable line and write to sink's stream."
  (let* ((ts (format-timestamp (oc:event-timestamp event)))
         (level (string-upcase (symbol-name (oc:event-level event))))
         (corr (oc:event-correlation event))
         (source (oc:event-source event))
         (kind (string-downcase (symbol-name (oc:event-kind event))))
         (msg (oc:event-message event))
         (data (oc:event-data event))
         (stream (sink-stream sink)))
    ;; Format: TIMESTAMP [LEVEL] [CORR] source/kind — message data
    (format stream "~A [~A]~@[ [~A]~] ~@[~A/~]~A~@[ — ~A~]~@[ ~A~]~%"
            ts level corr source kind msg
            (when data (abbreviate-data data)))
    (force-output stream)))
