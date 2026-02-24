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
             (symbol-call :fiveam :run!
                          (uiop:find-symbol* :conditions-tests :opsis-tests))))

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
             (symbol-call :fiveam :run!
                          (uiop:find-symbol* :opsis-tests :opsis-tests))))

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
