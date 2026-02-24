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
