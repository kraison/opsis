(in-package #:opsis-tests)

(in-suite vigil-sink-tests)

;;; Helper: check if a metric exists in a vigil store

(defun metric-exists-p (store metric-name)
  "Return T if METRIC-NAME has been recorded in STORE."
  (handler-case
      (progn
        (trivial-rrd:rrd-info (vigil::store-backend store) metric-name)
        t)
    (trivial-rrd:metric-not-found () nil)))

;;; Tests

(test vigil-sink-creation
  "A vigil-sink can be created with a vigil store"
  (vigil:with-store ("opsis-vigil-test-create")
    (let ((store (vigil:get-store "opsis-vigil-test-create")))
      (let ((s (make-instance 'opsis::vigil-sink
                              :name "metrics"
                              :store store)))
        (is (equal "metrics" (sink-name s)))
        (is (eq store (opsis::sink-store s)))))))

(test vigil-sink-records-duration
  "vigil-sink extracts :duration-ms from event data and records it"
  (vigil:with-store ("opsis-vigil-test-duration")
    (let* ((store (vigil:get-store "opsis-vigil-test-duration"))
           (s (make-instance 'opsis::vigil-sink :name "m" :store store)))
      (sink-handle s (make-condition 'event
                                     :kind :tool-exec-completed
                                     :data '(:duration-ms 42 :tool-name "grep")))
      (is (metric-exists-p store "duration-ms")))))

(test vigil-sink-records-token-count
  "vigil-sink extracts :token-count from event data and records it"
  (vigil:with-store ("opsis-vigil-test-tokens")
    (let* ((store (vigil:get-store "opsis-vigil-test-tokens"))
           (s (make-instance 'opsis::vigil-sink :name "m" :store store)))
      (sink-handle s (make-condition 'event
                                     :kind :llm-call-completed
                                     :data '(:token-count 1500 :duration-ms 2000)))
      (is (metric-exists-p store "token-count"))
      (is (metric-exists-p store "duration-ms")))))

(test vigil-sink-records-error-events
  "vigil-sink increments error counter for :error level events"
  (vigil:with-store ("opsis-vigil-test-errors")
    (let* ((store (vigil:get-store "opsis-vigil-test-errors"))
           (s (make-instance 'opsis::vigil-sink :name "m" :store store)))
      (sink-handle s (make-condition 'event
                                     :kind :request-failed
                                     :level :error
                                     :data '(:method "tools/call")))
      (is (metric-exists-p store "errors")))))

(test vigil-sink-ignores-data-without-metrics
  "vigil-sink is a no-op when event data has no known metric keys"
  (vigil:with-store ("opsis-vigil-test-noop")
    (let* ((store (vigil:get-store "opsis-vigil-test-noop"))
           (s (make-instance 'opsis::vigil-sink :name "m" :store store)))
      (finishes
        (sink-handle s (make-condition 'event
                                       :kind :server-started
                                       :data '(:version "1.0"))))
      ;; No metrics should have been created
      (is (not (metric-exists-p store "version"))))))

(test vigil-sink-ignores-nil-data
  "vigil-sink handles nil data gracefully"
  (vigil:with-store ("opsis-vigil-test-nil")
    (let* ((store (vigil:get-store "opsis-vigil-test-nil"))
           (s (make-instance 'opsis::vigil-sink :name "m" :store store)))
      (finishes
        (sink-handle s (make-condition 'event :kind :something))))))

(test vigil-sink-ignores-non-numeric-values
  "vigil-sink skips data keys with non-numeric values"
  (vigil:with-store ("opsis-vigil-test-nonnumeric")
    (let* ((store (vigil:get-store "opsis-vigil-test-nonnumeric"))
           (s (make-instance 'opsis::vigil-sink :name "m" :store store)))
      (finishes
        (sink-handle s (make-condition 'event
                                       :kind :weird
                                       :data '(:duration-ms "not-a-number"))))
      (is (not (metric-exists-p store "duration-ms"))))))
