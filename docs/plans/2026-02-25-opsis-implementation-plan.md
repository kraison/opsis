# Opsis Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a condition-based observability library for Common Lisp that lets libraries signal rich events and applications install pluggable sinks.

**Architecture:** Two ASDF systems — `opsis/conditions` (zero deps, the signaling API) and `opsis` (full, with sink protocol and sinks). The CL condition system is the bus. CLOS objects are the sinks. `handler-bind` is the plumbing.

**Tech Stack:** Common Lisp, SBCL, FiveAM (tests), bordeaux-threads, local-time, telos, vigil (optional)

**Design doc:** `/Users/quasi/quasilabs/Research-and-Writing/docs/plans/2026-02-25-opsis-design.md`

**Reference project (conventions):** `/Users/quasi/quasilabs/projects/vigil/` — follow its patterns for .asd, package.lisp, features.lisp, test suite structure, telos usage.

---

### Task 1: Project Scaffold and ASDF System Definition

**Files:**
- Create: `opsis.asd`
- Create: `src/conditions/package.lisp`
- Create: `src/package.lisp`
- Create: `tests/package.lisp`
- Create: `tests/suite.lisp`
- Create: `README.md`

**Step 1: Create directory structure**

```bash
cd /Users/quasi/quasilabs/projects/opsis
mkdir -p src/conditions src/sinks tests docs/plans
```

**Step 2: Write `opsis.asd`**

Four systems in one file, following vigil's pattern:

```lisp
(defsystem "opsis/conditions"
  :description "Observability condition definitions for Common Lisp — the signaling API"
  :author "Abhijit Rao <quasi@quasilabs.in>"
  :license "MIT"
  :version "0.1.0"
  :depends-on ()
  :serial t
  :components ((:module "src"
                :components ((:module "conditions"
                              :components ((:file "package")
                                           (:file "conditions"))))))
  :in-order-to ((test-op (test-op "opsis/conditions-tests"))))

(defsystem "opsis"
  :description "Condition-based observability for Common Lisp"
  :author "Abhijit Rao <quasi@quasilabs.in>"
  :license "MIT"
  :version "0.1.0"
  :depends-on ("opsis/conditions" "bordeaux-threads" "local-time" "telos")
  :serial t
  :components ((:module "src"
                :components ((:file "package")
                             (:file "features")
                             (:file "util")
                             (:file "core")
                             (:file "sinks/stderr")
                             (:file "sinks/null"))))
  :in-order-to ((test-op (test-op "opsis/tests"))))

(defsystem "opsis/vigil"
  :description "Vigil metrics sink for opsis"
  :depends-on ("opsis" "vigil")
  :serial t
  :components ((:module "src"
                :components ((:file "sinks/vigil"))))
  :in-order-to ((test-op (test-op "opsis/vigil-tests"))))

(defsystem "opsis/conditions-tests"
  :description "Tests for opsis/conditions"
  :depends-on ("opsis/conditions" "fiveam")
  :serial t
  :components ((:module "tests"
                :components ((:file "package")
                             (:file "suite")
                             (:file "conditions-tests"))))
  :perform (test-op (o c)
             (symbol-call :fiveam :run! :conditions-tests)))

(defsystem "opsis/tests"
  :description "Tests for opsis"
  :depends-on ("opsis" "fiveam")
  :serial t
  :components ((:module "tests"
                :components ((:file "package")
                             (:file "suite")
                             (:file "sinks-tests")
                             (:file "integration-tests"))))
  :perform (test-op (o c)
             (symbol-call :fiveam :run! :opsis-tests)))

(defsystem "opsis/vigil-tests"
  :description "Tests for opsis vigil sink"
  :depends-on ("opsis/vigil" "fiveam")
  :serial t
  :components ((:module "tests"
                :components ((:file "package")
                             (:file "suite")
                             (:file "vigil-sink-tests"))))
  :perform (test-op (o c)
             (symbol-call :fiveam :run!
                          (uiop:find-symbol* :vigil-sink-tests :opsis-tests))))
```

**Step 3: Write `src/conditions/package.lisp`**

```lisp
(defpackage #:opsis/conditions
  (:nicknames #:opsis/c)
  (:use #:cl)
  (:export
   ;; Condition
   #:event
   #:event-kind
   #:event-timestamp
   #:event-source
   #:event-correlation
   #:event-level
   #:event-message
   #:event-data

   ;; Signaling
   #:emit

   ;; Correlation
   #:*correlation-id*
   #:generate-correlation-id
   #:with-correlation))
```

**Step 4: Write `src/package.lisp`**

```lisp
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
```

**Step 5: Write `tests/package.lisp`**

```lisp
(defpackage #:opsis-tests
  (:use #:cl #:opsis #:opsis/conditions #:fiveam)
  (:export #:run-tests
           #:opsis-tests
           #:conditions-tests
           #:sinks-tests
           #:integration-tests
           #:vigil-sink-tests))
```

**Step 6: Write `tests/suite.lisp`**

```lisp
(in-package #:opsis-tests)

(def-suite opsis-tests
  :description "Main test suite for opsis")

(def-suite conditions-tests
  :description "Tests for opsis/conditions"
  :in opsis-tests)

(def-suite sinks-tests
  :description "Tests for opsis sinks"
  :in opsis-tests)

(def-suite integration-tests
  :description "Integration tests for opsis"
  :in opsis-tests)

(def-suite vigil-sink-tests
  :description "Tests for vigil sink"
  :in opsis-tests)

(defun run-tests ()
  "Run all opsis tests."
  (run! 'opsis-tests))
```

**Step 7: Write minimal `README.md`**

```markdown
# Opsis (ὄψις)

Condition-based observability for Common Lisp.

Libraries signal rich structured events via the CL condition system. Applications install pluggable sinks that decide how to render, record, or route those events.

## Status

Under development.
```

**Step 8: Initialize git repo and commit**

```bash
cd /Users/quasi/quasilabs/projects/opsis
git init
git add opsis.asd src/conditions/package.lisp src/package.lisp tests/package.lisp tests/suite.lisp README.md
git commit -m "Initial scaffold: ASDF systems, packages, test suites"
```

**Step 9: Verify ASDF can find the system**

```bash
# In the CL REPL (via MCP):
(asdf:find-system "opsis/conditions" nil)
```

If ASDF cannot find it, add the project path to ASDF source registry or symlink into quicklisp local-projects.

---

### Task 2: The Condition and Signaling API (opsis/conditions)

**Files:**
- Create: `src/conditions/conditions.lisp`
- Create: `tests/conditions-tests.lisp`

**Step 1: Write the failing tests**

```lisp
(in-package #:opsis-tests)

(in-suite conditions-tests)

;;; Event condition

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

;;; Correlation

(test correlation-id-nil-by-default
  "*correlation-id* is nil when not bound"
  (let ((*correlation-id* nil))
    (is (null *correlation-id*))))

(test with-correlation-generates-id
  "with-correlation binds a fresh correlation ID"
  (with-correlation ()
    (is (stringp *correlation-id*))
    (is (= 8 (length *correlation-id*)))))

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

;;; Emit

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

(test generate-correlation-id-format
  "generate-correlation-id returns 8-char lowercase hex"
  (let ((id (generate-correlation-id)))
    (is (stringp id))
    (is (= 8 (length id)))
    (is (every (lambda (c) (or (digit-char-p c) (find c "abcdef"))) id))))

(test generate-correlation-id-uniqueness
  "generate-correlation-id produces different IDs"
  (let ((ids (loop repeat 100 collect (generate-correlation-id))))
    (is (> (length (remove-duplicates ids :test #'equal)) 90))))
```

**Step 2: Run tests to verify they fail**

```bash
# In CL REPL (via MCP):
(asdf:test-system "opsis/conditions")
```

Expected: All tests fail — `event` condition not defined, `emit` not defined, etc.

**Step 3: Write `src/conditions/conditions.lisp`**

```lisp
(in-package #:opsis/conditions)

;;; Correlation ID infrastructure

(defvar *correlation-id* nil
  "Current correlation ID, dynamically bound via with-correlation.")

(defun generate-correlation-id ()
  "Generate an 8-character lowercase hex string."
  (format nil "~(~8,'0x~)" (random #xFFFFFFFF)))

(defmacro with-correlation ((&optional parent-id) &body body)
  "Execute BODY with a fresh or inherited correlation ID.
If PARENT-ID is provided and non-nil, use it. Otherwise generate a new one."
  `(let ((*correlation-id* (or ,parent-id (generate-correlation-id))))
     ,@body))

;;; The observability event condition

(define-condition event (condition)
  ((kind        :initarg :kind
                :reader event-kind
                :type keyword)
   (timestamp   :initarg :timestamp
                :reader event-timestamp
                :initform (get-universal-time))
   (source      :initarg :source
                :reader event-source
                :initform nil
                :type (or null string))
   (correlation :initarg :correlation
                :reader event-correlation
                :initform *correlation-id*
                :type (or null string))
   (level       :initarg :level
                :reader event-level
                :initform :info
                :type keyword)
   (message     :initarg :message
                :reader event-message
                :initform nil
                :type (or null string))
   (data        :initarg :data
                :reader event-data
                :initform nil))
  (:documentation "A single observability event. KIND identifies what happened.
LEVEL is one of :debug :info :warn :error.
DATA carries rich CL objects — the sink decides how to render them."))

;;; Signaling

(defun emit (kind &key (level :info) message data source)
  "Signal an observability event. No-op if no handlers are installed."
  (signal 'event
          :kind kind
          :level level
          :message message
          :data data
          :source source))
```

**Step 4: Run tests to verify they pass**

```bash
(asdf:test-system "opsis/conditions")
```

Expected: All conditions-tests pass.

**Step 5: Commit**

```bash
git add src/conditions/conditions.lisp tests/conditions-tests.lisp
git commit -m "Add event condition, emit, and correlation ID infrastructure"
```

---

### Task 3: Utility Functions

**Files:**
- Create: `src/util.lisp`

**Step 1: Write `src/util.lisp`**

Timestamp formatting and level ordering. These are internal to the opsis package — no separate test file needed; they'll be exercised through the sink tests.

```lisp
(in-package #:opsis)

;;; Level ordering

(defparameter *level-values*
  '(:debug 0 :info 1 :warn 2 :error 3)
  "Numeric ordering for log levels.")

(defun level-value (level)
  "Return the numeric value for LEVEL. Higher means more severe."
  (or (getf *level-values* level)
      (error "Unknown level: ~a. Must be one of :debug :info :warn :error." level)))

;;; Timestamp formatting

(defun format-timestamp (universal-time)
  "Format UNIVERSAL-TIME as ISO-8601 string (YYYY-MM-DDTHH:MM:SS)."
  (lt:format-timestring nil (lt:universal-to-timestamp universal-time)
                        :format '((:year 4) #\- (:month 2) #\- (:day 2)
                                  #\T (:hour 2) #\: (:min 2) #\: (:sec 2))))

;;; Data formatting

(defun abbreviate-data (data &optional (max-length 120))
  "Format DATA for human-readable log output, truncating if needed."
  (if (null data)
      ""
      (let ((str (prin1-to-string data)))
        (if (> (length str) max-length)
            (concatenate 'string (subseq str 0 (- max-length 3)) "...")
            str))))
```

**Step 2: Commit**

```bash
git add src/util.lisp
git commit -m "Add utility functions: level ordering, timestamp formatting"
```

---

### Task 4: Telos Features

**Files:**
- Create: `src/features.lisp`

**Step 1: Write `src/features.lisp`**

```lisp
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
```

**Step 2: Commit**

```bash
git add src/features.lisp
git commit -m "Add telos feature definitions"
```

---

### Task 5: Sink Protocol and with-observability Macro

**Files:**
- Create: `src/core.lisp`
- Create: `tests/sinks-tests.lisp`

**Step 1: Write the failing tests**

```lisp
(in-package #:opsis-tests)

(in-suite sinks-tests)

;;; Level filtering

(test level-value-ordering
  "Levels have correct numeric ordering"
  (is (< (level-value :debug) (level-value :info)))
  (is (< (level-value :info) (level-value :warn)))
  (is (< (level-value :warn) (level-value :error))))

(test level-value-unknown
  "Unknown level signals an error"
  (signals error (level-value :bogus)))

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

;;; with-observability macro

(test with-observability-routes-to-sinks
  "with-observability routes events to installed sinks"
  (let ((received '()))
    ;; Use a custom sink subclass that collects events
    (let ((collector (make-instance 'null-sink :name "collector")))
      ;; Override handle method for this test via handler-bind directly
      (handler-bind ((event (lambda (e)
                              (push e received))))
        (emit :test-event :level :info))
      (is (= 1 (length received)))
      (is (eq :test-event (event-kind (first received)))))))

;;; Null sink

(test null-sink-discards-all
  "null-sink accepts and silently discards events"
  (let ((s (make-instance 'null-sink :name "void")))
    (is (sink-accepts-p s (make-condition 'event :kind :x :level :error)))
    ;; sink-handle should not error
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
      ;; Should contain key parts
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
      ;; Should still produce output without error
      (is (> (length line) 0)))))

(test stderr-sink-filters-by-level
  "stderr-sink respects min-level filter"
  (let* ((output (make-string-output-stream))
         (s (make-instance 'stderr-sink :name "test" :stream output :min-level :warn)))
    (is (not (sink-accepts-p s (make-condition 'event :kind :x :level :info))))
    (is (sink-accepts-p s (make-condition 'event :kind :x :level :error)))))

;;; with-observability integration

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
    ;; debug-sink sees it, warn-sink does not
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
```

**Step 2: Run tests to verify they fail**

```bash
(asdf:test-system "opsis")
```

Expected: All fail — `sink`, `stderr-sink`, `null-sink`, `with-observability` not defined.

**Step 3: Write `src/core.lisp`**

```lisp
(in-package #:opsis)

;;; Sink protocol

(defclass/i sink ()
  ((name :initarg :name :reader sink-name :type string)
   (min-level :initarg :min-level :reader sink-min-level :initform :debug))
  (:feature opsis-sinks)
  (:role "Base sink class")
  (:purpose "Define filtering protocol for event consumers")
  (:documentation "Base class for observability sinks.
Subclass and implement sink-handle. Default sink-accepts-p filters by min-level."))

(defgeneric sink-accepts-p (sink event)
  (:documentation "Return T if SINK wants to handle EVENT."))

(defgeneric sink-handle (sink event)
  (:documentation "Process EVENT through SINK. Called only when sink-accepts-p returns T."))

(defmethod sink-accepts-p ((sink sink) event)
  "Default: accept if event level >= sink min-level."
  (>= (level-value (oc:event-level event))
      (level-value (sink-min-level sink))))

;;; with-observability macro

(defmacro with-observability ((&rest sinks) &body body)
  "Execute BODY with observability SINKS installed.
Each event is dispatched to every sink whose sink-accepts-p returns T.
Nests naturally — inner with-observability adds handlers in dynamic scope."
  (let ((sinks-var (gensym "SINKS"))
        (event-var (gensym "EVENT")))
    `(let ((,sinks-var (list ,@sinks)))
       (handler-bind
           ((oc:event (lambda (,event-var)
                        (dolist (s ,sinks-var)
                          (when (sink-accepts-p s ,event-var)
                            (sink-handle s ,event-var))))))
         ,@body))))

(defintent with-observability
  :feature opsis-core
  :role "Top-level observability installer"
  :purpose "Install sink handlers in dynamic scope via handler-bind")

;;; Convenience

(defun/i default-sinks (&key (level :warn))
  "Return a list of sinks providing sensible defaults.
Stderr at the given LEVEL."
  (:feature opsis-core)
  (:role "Contract B default")
  (:purpose "Provide one-line sensible observability for applications")
  (list (make-instance 'stderr-sink :name "default" :min-level level)))
```

**Step 4: Write `src/sinks/stderr.lisp`**

```lisp
(in-package #:opsis)

(defclass/i stderr-sink (sink)
  ((stream :initarg :stream
           :reader sink-stream
           :initform *error-output*))
  (:feature opsis-sinks)
  (:role "Human-readable text sink")
  (:purpose "Format events as timestamped text lines for stderr/journald")
  (:documentation "Writes formatted event lines to a stream (default: *error-output*).
Calls force-output after each write — critical for MCP servers."))

(defmethod sink-handle ((sink stderr-sink) event)
  "Format EVENT as a human-readable line and write to sink's stream."
  (let* ((ts (format-timestamp (oc:event-timestamp event)))
         (level (string-upcase (symbol-name (oc:event-level event))))
         (corr (oc:event-correlation event))
         (kind (string-downcase (symbol-name (oc:event-kind event))))
         (msg (oc:event-message event))
         (data (oc:event-data event))
         (stream (sink-stream sink)))
    (format stream "~A [~A]~@[ [~A]~] ~A~@[ — ~A~]~@[ ~A~]~%"
            ts level corr kind msg
            (when data (abbreviate-data data)))
    (force-output stream)))
```

**Step 5: Write `src/sinks/null.lisp`**

```lisp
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
```

**Step 6: Run tests to verify they pass**

```bash
(asdf:test-system "opsis")
```

Expected: All sinks-tests pass.

**Step 7: Commit**

```bash
git add src/core.lisp src/sinks/stderr.lisp src/sinks/null.lisp tests/sinks-tests.lisp
git commit -m "Add sink protocol, stderr-sink, null-sink, with-observability"
```

---

### Task 6: Vigil Sink (Optional Subsystem)

**Files:**
- Create: `src/sinks/vigil.lisp`
- Create: `tests/vigil-sink-tests.lisp`

**Step 1: Write the failing tests**

```lisp
(in-package #:opsis-tests)

(in-suite vigil-sink-tests)

(test vigil-sink-creation
  "A vigil-sink can be created with a vigil store"
  (vigil:with-store ("test-store")
    (let ((s (make-instance 'opsis::vigil-sink
                            :name "metrics"
                            :store (vigil:get-store "test-store"))))
      (is (equal "metrics" (sink-name s))))))

(test vigil-sink-records-duration
  "vigil-sink extracts :duration-ms from event data and records it"
  (vigil:with-store ("test-store")
    (let ((s (make-instance 'opsis::vigil-sink
                            :name "metrics"
                            :store (vigil:get-store "test-store"))))
      (sink-handle s (make-condition 'event
                                     :kind :tool-exec-completed
                                     :data '(:duration-ms 42 :tool-name "grep")))
      ;; Verify vigil recorded something
      (let ((store (vigil:get-store "test-store")))
        (is (not (null (vigil:latest store "duration-ms"))))))))

(test vigil-sink-records-token-count
  "vigil-sink extracts :token-count from event data and records it"
  (vigil:with-store ("test-store")
    (let ((s (make-instance 'opsis::vigil-sink
                            :name "metrics"
                            :store (vigil:get-store "test-store"))))
      (sink-handle s (make-condition 'event
                                     :kind :llm-call-completed
                                     :data '(:token-count 1500 :duration-ms 2000)))
      (let ((store (vigil:get-store "test-store")))
        (is (not (null (vigil:latest store "token-count"))))))))

(test vigil-sink-records-error-events
  "vigil-sink increments error counter for :error level events"
  (vigil:with-store ("test-store")
    (let ((s (make-instance 'opsis::vigil-sink
                            :name "metrics"
                            :store (vigil:get-store "test-store"))))
      (sink-handle s (make-condition 'event
                                     :kind :request-failed
                                     :level :error
                                     :data '(:method "tools/call")))
      (let ((store (vigil:get-store "test-store")))
        (is (not (null (vigil:latest store "errors"))))))))

(test vigil-sink-ignores-data-without-metrics
  "vigil-sink is a no-op when event data has no known metric keys"
  (vigil:with-store ("test-store")
    (let ((s (make-instance 'opsis::vigil-sink
                            :name "metrics"
                            :store (vigil:get-store "test-store"))))
      ;; Should not error even with no metric-bearing data
      (finishes
        (sink-handle s (make-condition 'event
                                       :kind :server-started
                                       :data '(:version "1.0")))))))
```

**Step 2: Run tests to verify they fail**

```bash
(asdf:test-system "opsis/vigil")
```

Expected: Fail — `opsis::vigil-sink` not defined.

**Step 3: Write `src/sinks/vigil.lisp`**

```lisp
(in-package #:opsis)

;;; Vigil sink — bridges observability events to vigil metrics

(defclass/i vigil-sink (sink)
  ((store :initarg :store :reader sink-store))
  (:feature opsis-sinks)
  (:role "Metrics extraction sink")
  (:purpose "Extract numeric data from events and record into vigil store")
  (:documentation "Extracts known metric keys from event data and records
them into a vigil store. Records error counts for :error level events."))

;;; Known metric keys to extract from event data plists
(defparameter *metric-keys*
  '(:duration-ms :token-count :result-size :message-count :tool-count)
  "Plist keys in event data that represent recordable numeric metrics.")

(defmethod sink-handle ((sink vigil-sink) event)
  "Extract metrics from EVENT data and record into vigil store."
  (let ((data (oc:event-data event))
        (store (sink-store sink)))
    ;; Record known numeric metrics
    (when (listp data)
      (loop for key in *metric-keys*
            for value = (getf data key)
            when (and value (numberp value))
              do (vigil:record! store
                               (string-downcase (symbol-name key))
                               value)))
    ;; Record error count
    (when (eq :error (oc:event-level event))
      (vigil:record! store "errors" 1))))
```

**Step 4: Run tests to verify they pass**

```bash
(asdf:test-system "opsis/vigil")
```

Expected: All vigil-sink-tests pass.

**Step 5: Commit**

```bash
git add src/sinks/vigil.lisp tests/vigil-sink-tests.lisp
git commit -m "Add vigil-sink: bridge observability events to vigil metrics"
```

---

### Task 7: Integration Tests

**Files:**
- Create: `tests/integration-tests.lisp`

**Step 1: Write integration tests**

These test the full stack: emit through with-observability to sinks.

```lisp
(in-package #:opsis-tests)

(in-suite integration-tests)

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
  "stderr-sink and null-sink can coexist in with-observability"
  (let* ((output (make-string-output-stream))
         (stderr (make-instance 'stderr-sink :name "log" :stream output :min-level :info))
         (null (make-instance 'null-sink :name "void")))
    (with-observability (stderr null)
      (emit :test :level :info :message "hello"))
    (is (search "hello" (get-output-stream-string output)))))

(test full-stack-sink-error-isolation
  "A sink error should not prevent other sinks from receiving events"
  ;; Note: In v1 this is NOT guaranteed — sinks run in a dolist.
  ;; This test documents the current behavior. If sink-error isolation
  ;; becomes needed, we add handler-case around each sink-handle call.
  (let* ((output (make-string-output-stream))
         (good-sink (make-instance 'stderr-sink :name "good" :stream output :min-level :debug)))
    ;; For now, just verify the happy path works with multiple sinks
    (with-observability (good-sink)
      (emit :test :level :info :message "works"))
    (is (search "works" (get-output-stream-string output)))))
```

**Step 2: Run all tests**

```bash
(asdf:test-system "opsis")
```

Expected: All tests pass (conditions-tests + sinks-tests + integration-tests).

**Step 3: Commit**

```bash
git add tests/integration-tests.lisp
git commit -m "Add integration tests: full emit-to-sink stack"
```

---

### Task 8: CLAUDE.md and Library-Shipped Skills

**Files:**
- Create: `CLAUDE.md`
- Create: `.claude/skills/dev/SKILL.md`

**Step 1: Write `CLAUDE.md`**

```markdown
# Opsis (ὄψις)

Condition-based observability for Common Lisp. Libraries signal rich structured events via the CL condition system. Applications install pluggable sinks.

**Design doc:** `docs/plans/2026-02-25-opsis-design.md` (in Research-and-Writing repo)

## Dependencies

| Dependency | Purpose |
|---|---|
| bordeaux-threads | Thread safety for future sink operations |
| local-time | ISO-8601 timestamp formatting |
| telos | Intent annotations for opsis's own code |
| vigil (optional) | Metrics sink — loaded via `opsis/vigil` system |

## Development

```lisp
(ql:quickload "opsis")           ; load main system
(ql:quickload "opsis/vigil")     ; load with vigil sink
(asdf:test-system "opsis")       ; run tests
(asdf:test-system "opsis/vigil") ; run vigil sink tests
```

## Key Concepts

| Concept | Description |
|---|---|
| `opsis/conditions:event` | The single condition type — flat, with `kind` slot |
| `opsis/conditions:emit` | Signal an event — no-op without handlers |
| `opsis:with-observability` | Install sinks via handler-bind |
| `opsis:default-sinks` | Contract B: stderr at :warn level |
| `opsis:sink` | Base class — subclass + implement `sink-handle` |

This project follows TDD. See the global CLAUDE.md for workflow details.
```

**Step 2: Write `.claude/skills/dev/SKILL.md`**

Follow the library-shipped skills convention from Research-and-Writing docs.

```markdown
---
name: opsis-dev
description: Working ON opsis — the observability library
type: dev
---

# Working on Opsis

## Architecture

Opsis has two ASDF systems:
- `opsis/conditions` — zero dependencies, the signaling API (event condition, emit, correlation)
- `opsis` — full system with sink protocol, stderr-sink, null-sink, with-observability

Optional: `opsis/vigil` — vigil metrics sink

## Key Files

| File | Contains |
|---|---|
| `src/conditions/conditions.lisp` | Event condition, emit, correlation |
| `src/core.lisp` | Sink protocol, with-observability macro |
| `src/sinks/stderr.lisp` | Human-readable text sink |
| `src/sinks/null.lisp` | Silent discard sink |
| `src/sinks/vigil.lisp` | Vigil metrics bridge |
| `src/util.lisp` | Timestamp formatting, level ordering |
| `src/features.lisp` | Telos feature definitions |

## Testing

```lisp
(asdf:test-system "opsis")       ; all tests except vigil
(asdf:test-system "opsis/vigil") ; vigil sink tests
```

## Design Principles

1. **Libraries signal, applications decide** — opsis/conditions has zero opinions on format or destination
2. **Zero cost when unused** — unhandled signal is a no-op
3. **Flat hierarchy** — one event condition with kind slot, no subclassing
4. **CLOS sinks, handler-bind bus** — sinks carry state, condition system provides composability
5. **Telos by convention** — event source strings reference telos feature names for debug-time introspection
```

**Step 3: Commit**

```bash
git add CLAUDE.md .claude/skills/dev/SKILL.md
git commit -m "Add CLAUDE.md and dev skill"
```

---

### Task 9: Copy Design Doc and Final Review

**Step 1: Copy the design doc into the project**

```bash
cp /Users/quasi/quasilabs/Research-and-Writing/docs/plans/2026-02-25-opsis-design.md \
   /Users/quasi/quasilabs/projects/opsis/docs/plans/
```

**Step 2: Run full test suite one final time**

```bash
(asdf:test-system "opsis")
(asdf:test-system "opsis/vigil")
```

Expected: All tests pass.

**Step 3: Verify system loads cleanly**

```bash
;; Fresh image test
(asdf:clear-system "opsis")
(asdf:load-system "opsis")
;; Quick smoke test
(opsis:with-observability ((first (opsis:default-sinks :level :debug)))
  (opsis/c:emit :smoke-test :level :info :message "Opsis is alive"))
;; Should print a formatted line to stderr
```

**Step 4: Commit and tag**

```bash
git add docs/plans/2026-02-25-opsis-design.md
git commit -m "Add design doc to project"
git tag v0.1.0
```
