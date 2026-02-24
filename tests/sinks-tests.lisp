(in-package #:opsis-tests)

(in-suite sinks-tests)

;;; Level filtering

(test level-value-ordering
  "Levels have correct numeric ordering"
  (is (< (level-value :debug) (level-value :info)))
  (is (< (level-value :info) (level-value :warn)))
  (is (< (level-value :warn) (level-value :error))))

(test level-value-unknown
  "Unknown level signals a type-error"
  (signals type-error (level-value :bogus)))

;;; Sink protocol

(test sink-base-class
  "A sink has a name and min-level"
  (let ((s (make-instance 'sink :name "test" :min-level :warn)))
    (is (equal "test" (sink-name s)))
    (is (eq :warn (sink-min-level s)))))

(test sink-accepts-filters-by-level
  "Default sink-accepts-p filters by min-level"
  (let ((s (make-instance 'sink :name "test" :min-level :warn)))
    (is (sink-accepts-p s (make-condition 'event :kind :x :level :error)))
    (is (sink-accepts-p s (make-condition 'event :kind :x :level :warn)))
    (is (not (sink-accepts-p s (make-condition 'event :kind :x :level :info))))
    (is (not (sink-accepts-p s (make-condition 'event :kind :x :level :debug))))))

;;; Null sink

(test null-sink-discards-all
  "null-sink accepts and silently discards events"
  (let ((s (make-instance 'null-sink :name "void")))
    (is (sink-accepts-p s (make-condition 'event :kind :x :level :error)))
    (finishes (sink-handle s (make-condition 'event :kind :x)))))

;;; stderr-sink

(test stderr-sink-formats-output
  "stderr-sink writes formatted event to its stream"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :debug)))
    (sink-handle s (make-condition 'event
                                   :kind :test-event
                                   :level :info
                                   :message "hello world"
                                   :source "test"))
    (let ((line (get-output-stream-string output)))
      (is (search "[INFO]" line))
      (is (search "test-event" line))
      (is (search "hello world" line)))))

(test stderr-sink-includes-correlation
  "stderr-sink includes correlation ID when present"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :debug)))
    (with-correlation ()
      (let ((e (make-condition 'event :kind :test :level :info)))
        (sink-handle s e)
        (let ((line (get-output-stream-string output)))
          (is (search (event-correlation e) line)))))))

(test stderr-sink-omits-correlation-when-nil
  "stderr-sink handles nil correlation gracefully"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :debug))
         (*correlation-id* nil))
    (sink-handle s (make-condition 'event :kind :test :level :info))
    (let ((line (get-output-stream-string output)))
      (is (> (length line) 0)))))

(test stderr-sink-filters-by-level
  "stderr-sink respects min-level filter"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :warn)))
    (is (not (sink-accepts-p s (make-condition 'event :kind :x :level :info))))
    (is (sink-accepts-p s (make-condition 'event :kind :x :level :error)))))

;;; with-observability

(test with-observability-multiple-sinks
  "with-observability dispatches to multiple sinks"
  (let* ((out1 (make-string-output-stream))
         (out2 (make-string-output-stream))
         (s1 (make-instance 'stderr-sink :name "s1" :stream out1 :min-level :debug))
         (s2 (make-instance 'stderr-sink :name "s2" :stream out2 :min-level :debug)))
    (with-observability (s1 s2)
      (emit :test-event :level :info :message "both"))
    (is (search "both" (get-output-stream-string out1)))
    (is (search "both" (get-output-stream-string out2)))))

(test with-observability-level-filtering
  "with-observability respects sink level filters"
  (let* ((out-warn (make-string-output-stream))
         (out-debug (make-string-output-stream))
         (warn-sink (make-instance 'stderr-sink :name "warn" :stream out-warn :min-level :warn))
         (debug-sink (make-instance 'stderr-sink :name "debug" :stream out-debug :min-level :debug)))
    (with-observability (warn-sink debug-sink)
      (emit :info-event :level :info :message "info only"))
    (is (search "info only" (get-output-stream-string out-debug)))
    (is (= 0 (length (get-output-stream-string out-warn))))))

(test with-observability-nesting
  "Nested with-observability adds handlers composably"
  (let* ((outer-out (make-string-output-stream))
         (inner-out (make-string-output-stream))
         (outer-sink (make-instance 'stderr-sink :name "outer" :stream outer-out :min-level :debug))
         (inner-sink (make-instance 'stderr-sink :name "inner" :stream inner-out :min-level :debug)))
    (with-observability (outer-sink)
      (with-observability (inner-sink)
        (emit :nested-event :level :info :message "seen by both")))
    (is (search "seen by both" (get-output-stream-string outer-out)))
    (is (search "seen by both" (get-output-stream-string inner-out)))))

;;; default-sinks

(test default-sinks-returns-stderr
  "default-sinks returns a list with stderr-sink at specified level"
  (let ((sinks (default-sinks :level :info)))
    (is (= 1 (length sinks)))
    (is (typep (first sinks) 'stderr-sink))
    (is (eq :info (sink-min-level (first sinks))))))

(test default-sinks-defaults-to-warn
  "default-sinks defaults to :warn level"
  (let ((sinks (default-sinks)))
    (is (eq :warn (sink-min-level (first sinks))))))
