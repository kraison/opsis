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
