(in-package #:opsis)

;;; Level ordering

(defparameter *level-values*
  '(:debug 0 :info 1 :warn 2 :error 3)
  "Numeric ordering for log levels.")

(defun/i level-value (level)
  "Return the numeric value for LEVEL. Higher means more severe."
  (:feature opsis-core)
  (:role "Level comparator")
  (:purpose "Enable sink filtering by severity threshold")
  (or (getf *level-values* level)
      (error 'type-error :datum level
                          :expected-type '(member :debug :info :warn :error))))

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
