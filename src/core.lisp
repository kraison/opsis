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

(defun collect-sinks (args)
  "Flatten a list that may contain sink objects or lists of sink objects.
Signals an error for non-sink, non-list values."
  (loop for a in args
        if (typep a 'sink) collect a
        else if (listp a) nconc (collect-sinks a)
        else do (error "~A (~A) is not a sink or list of sinks"
                       a (type-of a))))

(defmacro with-observability ((&rest sinks) &body body)
  "Execute BODY with observability SINKS installed.
Each event is dispatched to every sink whose sink-accepts-p returns T.
Accepts individual sink objects and lists of sinks (e.g. from default-sinks).
Nests naturally — inner with-observability adds handlers in dynamic scope."
  (let ((sinks-var (gensym "SINKS"))
        (event-var (gensym "EVENT")))
    `(let ((,sinks-var (collect-sinks (list ,@sinks))))
       (handler-bind
           ((oc:event (lambda (,event-var)
                        (dolist (s ,sinks-var)
                          (when (sink-accepts-p s ,event-var)
                            (handler-case (sink-handle s ,event-var)
                              (error (c)
                                (ignore-errors
                                  (format *error-output*
                                          "~&opsis: sink ~A failed: ~A~%"
                                          (sink-name s) c)))))))))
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
