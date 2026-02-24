(in-package #:opsis)

(defclass/i null-sink (sink)
  ()
  (:feature opsis-sinks)
  (:role "Silent event consumer")
  (:purpose "Discard all events — for testing or explicit silencing")
  (:documentation "Accepts all events and discards them silently."))

(defmethod sink-accepts-p ((sink null-sink) event)
  "Accept everything."
  (declare (ignore event))
  t)

(defmethod sink-handle ((sink null-sink) event)
  "Do nothing."
  (declare (ignore event))
  nil)
