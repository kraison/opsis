(defpackage #:opsis-tests
  (:use #:cl #:opsis/conditions #:fiveam)
  (:export #:run-tests
           #:opsis-tests
           #:conditions-tests
           #:sinks-tests
           #:integration-tests
           #:vigil-sink-tests))

;; USE-PACKAGE opsis when it's available (loaded by the full test system).
;; The conditions-tests system only depends on opsis/conditions,
;; so opsis won't exist yet when running those tests in isolation.
(when (find-package '#:opsis)
  (use-package '#:opsis '#:opsis-tests))
