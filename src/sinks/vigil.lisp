(in-package #:opsis)

;;; Vigil sink — bridges observability events to vigil metrics

(defclass/i vigil-sink (sink)
  ((store :initarg :store :reader sink-store))
  (:feature opsis-sinks)
  (:role "Metrics extraction sink")
  (:purpose "Extract numeric data from events and record into vigil store")
  (:documentation "Extracts known metric keys from event data plists and records
them into a vigil store. Records error counts for :error level events."))

;;; Known metric keys to extract from event data plists
(defparameter *metric-keys*
  '(:duration-ms :token-count :result-size :message-count :tool-count)
  "Plist keys in event data that represent recordable numeric metrics.")

(defmethod sink-handle ((sink vigil-sink) event)
  "Extract metrics from EVENT data and record into vigil store."
  (let ((data (oc:event-data event))
        (store (sink-store sink)))
    ;; Record known numeric metrics from data plist
    (when (listp data)
      (loop for key in *metric-keys*
            for value = (getf data key)
            when (and value (numberp value))
              do (vigil:record store
                              (string-downcase (symbol-name key))
                              value)))
    ;; Record error count
    (when (eq :error (oc:event-level event))
      (vigil:record store "errors" 1))))
