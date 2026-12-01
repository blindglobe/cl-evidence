;;;; examples/demo.lisp
;;;; A short tour of the CL-EVIDENCE core API.
;;;;
;;;; Load the system first:
;;;;     (ql:quickload :cl-evidence)
;;;; then load this file and call:
;;;;     (cl-evidence::evidence-demo)

(in-package :cl-evidence)

(defun evidence-demo ()
  "Demonstrate claims, evidence, and combining evidence against a prior."
  (format t "== CL-EVIDENCE demo ==~%~%")

  (let ((claim (make-claim "the intervention reduces the rate")))
    ;; The claim at the default (agnostic) prior of 0.5.
    (format t "Claim: ~S~%  prior confidence: ~A~%"
            (claim-label claim)
            (claim-confidence claim))

    ;; Two pieces of evidence bearing on the claim, and the confidence they
    ;; produce when combined against the prior.
    (let* ((support (make-evidence "trial A: -12% rate (p<0.01)"
                                   :strength 0.6d0))
           (refute  (make-evidence "trial B: +2% rate (n.s.)"
                                   :strength -0.2d0))
           (net (combine-evidence (list support refute)))
           (updated (apply-evidence claim support refute)))
      (format t "~%Evidence: ~S~%  strength ~A, direction ~A~%"
              (evidence-label support)
              (evidence-strength support)
              (direction (evidence-strength support)))
      (format t "Evidence: ~S~%  strength ~A, direction ~A~%"
              (evidence-label refute)
              (evidence-strength refute)
              (direction (evidence-strength refute)))
      (format t "~%Net strength: ~A (direction ~A)~%" net (direction net))
      (format t "Updated confidence: ~A (was ~A)~%"
              (claim-confidence updated)
              (claim-confidence claim))))

  (format t "~%"))
