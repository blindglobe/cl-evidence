;;;; tests/package.lisp

(defpackage #:cl-evidence/tests
  (:use #:cl #:fiveam #:cl-evidence)
  (:export #:run-all))

(in-package #:cl-evidence/tests)

(def-suite :cl-evidence
  :description "All cl-evidence tests.")

(defun run-all ()
  "Run every test; print the report; return T when all passed."
  (let ((results (run :cl-evidence)))
    (explain! results)
    (every (lambda (r) (typep r 'fiveam::test-passed)) results)))
