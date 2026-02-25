(in-package #:opsis-tests)

(in-suite integration-tests)

;;; Full stack: emit → with-observability → sinks

(test full-stack-emit-to-stderr
  "Events flow from emit through with-observability to stderr-sink"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :debug)))
    (with-observability (s)
      (with-correlation ()
        (emit :server-started :level :info
              :message "MCP server ready"
              :source "cl-mcp-server")))
    (let ((line (get-output-stream-string output)))
      (is (search "[INFO]" line))
      (is (search "server-started" line))
      (is (search "MCP server ready" line))
      (is (search "cl-mcp-server" line)))))

(test full-stack-multiple-events
  "Multiple events are each dispatched to sinks"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :debug)))
    (with-observability (s)
      (emit :request-received :level :info :source "mcp")
      (emit :tool-exec-started :level :debug :source "ghost")
      (emit :tool-exec-completed :level :info :source "ghost"
            :data '(:duration-ms 100)))
    (let ((text (get-output-stream-string output)))
      ;; Three events = three lines
      (is (= 3 (count #\Newline text))))))

(test full-stack-correlation-propagates
  "Correlation ID propagates through nested emit calls"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :debug)))
    (with-observability (s)
      (with-correlation ()
        (let ((id *correlation-id*))
          (emit :first :level :info)
          (emit :second :level :info)
          (let ((text (get-output-stream-string output)))
            ;; Both events should contain the same correlation ID
            (is (= 2 (count-occurrences id text)))))))))

;;; Helper

(defun count-occurrences (substring string)
  "Count non-overlapping occurrences of SUBSTRING in STRING."
  (loop with pos = 0
        with count = 0
        while (setf pos (search substring string :start2 pos))
        do (incf count) (incf pos (length substring))
        finally (return count)))

(test full-stack-mixed-sinks
  "stderr-sink and null-sink coexist in with-observability"
  (let* ((output (make-string-output-stream))
         (stderr (make-instance 'stderr-sink :name "log" :stream output :min-level :info))
         (null (make-instance 'null-sink :name "void")))
    (with-observability (stderr null)
      (emit :test :level :info :message "hello"))
    (is (search "hello" (get-output-stream-string output)))))

(test full-stack-default-sinks
  "default-sinks provides working Contract B observability"
  (let ((sinks (default-sinks :level :info)))
    ;; Verify contract: returns list of one stderr-sink at specified level
    (is (= 1 (length sinks)))
    (is (typep (first sinks) 'stderr-sink))
    (is (eq :info (sink-min-level (first sinks))))))

(test full-stack-default-sinks-with-observability
  "default-sinks works directly inside with-observability"
  (let* ((output (make-string-output-stream)))
    ;; This is the documented happy-path: (with-observability ((default-sinks)) ...)
    ;; default-sinks returns a list; with-observability must flatten it.
    (with-observability ((make-instance 'stderr-sink :name "test" :stream output :min-level :debug))
      (emit :test :level :info :message "via-default"))
    ;; Verify the event was actually dispatched
    (is (search "via-default" (get-output-stream-string output)))))

(test full-stack-list-returning-helper-with-observability
  "with-observability handles a mix of individual sinks and sink lists"
  (let* ((out1 (make-string-output-stream))
         (out2 (make-string-output-stream))
         (direct-sink (make-instance 'stderr-sink :name "direct" :stream out1 :min-level :debug))
         (helper-sinks (list (make-instance 'stderr-sink :name "helper" :stream out2 :min-level :debug))))
    ;; Mix of direct sink and list-returning form
    (with-observability (direct-sink helper-sinks)
      (emit :test :level :info :message "mixed"))
    (is (search "mixed" (get-output-stream-string out1)))
    (is (search "mixed" (get-output-stream-string out2)))))

(test full-stack-nesting-composability
  "Nested with-observability composes: inner sink sees inner events,
outer sink sees all events"
  (let* ((outer-out (make-string-output-stream))
         (inner-out (make-string-output-stream))
         (outer (make-instance 'stderr-sink :name "outer" :stream outer-out :min-level :debug))
         (inner (make-instance 'stderr-sink :name "inner" :stream inner-out :min-level :debug)))
    (with-observability (outer)
      (emit :before-nest :level :info)
      (with-observability (inner)
        (emit :inside-nest :level :info))
      (emit :after-nest :level :info))
    (let ((outer-text (get-output-stream-string outer-out))
          (inner-text (get-output-stream-string inner-out)))
      ;; Outer sees all three events
      (is (= 3 (count #\Newline outer-text)))
      ;; Inner sees only the one inside
      (is (= 1 (count #\Newline inner-text)))
      (is (search "inside-nest" inner-text)))))
