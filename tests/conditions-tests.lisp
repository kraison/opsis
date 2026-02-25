(in-package #:opsis-tests)

(in-suite conditions-tests)

;;; Event condition — the beating heart of observability, arr!

(test event-creation
  "An event can be created with kind and defaults"
  (let ((e (make-condition 'event :kind :test-event)))
    (is (eq :test-event (event-kind e)))
    (is (eq :info (event-level e)))
    (is (null (event-message e)))
    (is (null (event-data e)))
    (is (null (event-source e)))
    (is (integerp (event-timestamp e)))))

(test event-with-all-slots
  "An event can be created with all slots populated"
  (let ((e (make-condition 'event
                           :kind :tool-exec-completed
                           :level :warn
                           :message "Tool timed out"
                           :data '(:tool-name "grep" :duration-ms 5000)
                           :source "ghost.tools")))
    (is (eq :tool-exec-completed (event-kind e)))
    (is (eq :warn (event-level e)))
    (is (equal "Tool timed out" (event-message e)))
    (is (equal '(:tool-name "grep" :duration-ms 5000) (event-data e)))
    (is (equal "ghost.tools" (event-source e)))))

;;; Correlation — threading the narrative through the storm

(test correlation-id-nil-by-default
  "*correlation-id* is nil when not bound"
  (let ((*correlation-id* nil))
    (is (null *correlation-id*))))

(test with-correlation-generates-id
  "with-correlation binds a fresh correlation ID"
  (with-correlation ()
    (is (stringp *correlation-id*))
    (is (= 12 (length *correlation-id*)))))

(test with-correlation-inherits-parent
  "with-correlation can inherit a parent ID"
  (with-correlation ("parent-id")
    (is (equal "parent-id" *correlation-id*))))

(test event-captures-correlation
  "Events auto-capture *correlation-id*"
  (with-correlation ()
    (let ((e (make-condition 'event :kind :test)))
      (is (equal *correlation-id* (event-correlation e))))))

(test event-nil-correlation-when-unbound
  "Events get nil correlation when *correlation-id* is nil"
  (let ((*correlation-id* nil))
    (let ((e (make-condition 'event :kind :test)))
      (is (null (event-correlation e))))))

;;; Emit — fire and forget, like a cannon broadside

(test emit-signals-event
  "emit signals a condition that handler-bind can catch"
  (let ((caught nil))
    (handler-bind ((event (lambda (e)
                            (setf caught e))))
      (emit :something-happened
            :level :warn
            :message "hello"
            :data '(:key "value")
            :source "test"))
    (is (not (null caught)))
    (is (eq :something-happened (event-kind caught)))
    (is (eq :warn (event-level caught)))
    (is (equal "hello" (event-message caught)))
    (is (equal '(:key "value") (event-data caught)))
    (is (equal "test" (event-source caught)))))

(test emit-is-noop-without-handler
  "emit does not error when no handler is installed"
  (finishes (emit :unhandled-event)))

;;; generate-correlation-id

(test generate-correlation-id-format
  "generate-correlation-id returns 12-char lowercase hex"
  (let ((id (generate-correlation-id)))
    (is (stringp id))
    (is (= 12 (length id)))
    (is (every (lambda (c) (or (digit-char-p c) (find c "abcdef"))) id))))

(test generate-correlation-id-uniqueness
  "generate-correlation-id produces different IDs"
  (let ((ids (loop repeat 100 collect (generate-correlation-id))))
    (is (> (length (remove-duplicates ids :test #'equal)) 90))))
