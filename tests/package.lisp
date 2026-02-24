(defpackage #:opsis-tests
  (:use #:cl #:opsis #:opsis/conditions #:fiveam)
  (:export #:run-tests
           #:opsis-tests
           #:conditions-tests
           #:sinks-tests
           #:integration-tests
           #:vigil-sink-tests))
