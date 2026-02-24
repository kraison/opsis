(in-package #:opsis/conditions)

;;; Correlation ID infrastructure
;;; Every good ship needs a way to track its cargo through the storm.

(defvar *correlation-id* nil
  "Current correlation ID, dynamically bound via WITH-CORRELATION.")

(defun generate-correlation-id ()
  "Generate an 8-character lowercase hex string.
Uses RANDOM on a 32-bit range — good enough for correlation, not for crypto."
  (format nil "~(~8,'0x~)" (random #xFFFFFFFF)))

(defmacro with-correlation ((&optional parent-id) &body body)
  "Execute BODY with a fresh or inherited correlation ID.
If PARENT-ID is provided and non-nil, use it. Otherwise generate a new one."
  `(let ((*correlation-id* (or ,parent-id (generate-correlation-id))))
     ,@body))

;;; The observability event condition
;;; Not an error, not a warning — just a thing that happened.
;;; The CL condition system be the perfect vessel for this, savvy?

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

;;; Signaling — fire the cannons!

(defun emit (kind &key (level :info) message data source)
  "Signal an observability event. No-op if no handlers are installed.
This be the primary API — call EMIT, and any listening sinks will handle it."
  (signal 'event
          :kind kind
          :level level
          :message message
          :data data
          :source source))
