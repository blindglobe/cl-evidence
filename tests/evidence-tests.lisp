;;;; tests/evidence-tests.lisp
;;;; FiveAM tests for the CL-EVIDENCE core.
;;;;
;;;; One `test` per behavior, grouped by section with `;;; ---` separators.
;;;; Double-floats are compared with `near-p` (a tolerance-based helper),
;;;; because `equal` is exact and floating-point noise would otherwise make
;;;; genuine results look like mismatches.

(in-package :cl-evidence/tests)

(defun near-p (a b &optional (tolerance 1.0d-9))
  "True if the numbers A and B are within TOLERANCE of each other."
  (< (abs (- (coerce a 'double-float) (coerce b 'double-float)))
     (coerce tolerance 'double-float)))

(defun assert-errors-p (thunk)
  "Return T if calling THUNK (a nullary function) signals an error condition,
else NIL. A plain function whose handler-case is independent of FiveAM's own
(is) handler, so it can be used inside an (is ...) form."
  (handler-case
      (progn (funcall thunk) nil)
    (error () t)))

(in-suite :cl-evidence)

;;; --- numeric helpers ------------------------------------------------------

(test sigmoid/basic
  (is (near-p (sigmoid 0.0d0) 0.5d0))
  ;; monotone increasing:
  (is (> (sigmoid 2.0d0) (sigmoid 0.0d0)))
  (is (> (sigmoid 0.0d0) (sigmoid -2.0d0)))
  ;; asymptotes stay inside (0,1):
  (is (< 0.0d0 (sigmoid 50.0d0)))
  (is (< (sigmoid -50.0d0) 1.0d0)))

(test logit/sigmoid-inverse
  ;; logit undoes sigmoid on the interior of (0,1):
  (is (near-p (logit (sigmoid 1.5d0)) 1.5d0))
  (is (near-p (logit (sigmoid -0.7d0)) -0.7d0)))

(test clamp01/interval
  (is (near-p (clamp01 2.0d0) 1.0d0))
  (is (near-p (clamp01 -3.0d0) 0.0d0))
  (is (near-p (clamp01 0.5d0) 0.5d0)))

;;; --- claims ---------------------------------------------------------------

(test claim/defaults
  (let ((c (make-claim "the sky is blue")))
    (is (string-equal (claim-label c) "the sky is blue"))
    (is (near-p (claim-confidence c) 0.5d0))))

(test claim/stringifies-symbol-label
  (let ((c (make-claim 'sky-is-blue)))
    (is (string-equal (claim-label c) "sky-is-blue"))))

(test claim/clamps-confidence
  (is (near-p (claim-confidence (make-claim "x" :confidence 2.0d0)) 1.0d0))
  (is (near-p (claim-confidence (make-claim "x" :confidence -1.0d0)) 0.0d0)))

(test claim/explicit-prior
  (is (near-p (claim-confidence (make-claim "x" :confidence 0.9d0)) 0.9d0)))

(test claim/rejects-bad-label
  (is (assert-errors-p (lambda () (make-claim 42))))
  (is (not (assert-errors-p (lambda () (make-claim "ok"))))))

;;; --- evidence -------------------------------------------------------------

(test evidence/defaults-neutral
  (let ((e (make-evidence "obs-1")))
    (is (string-equal (evidence-label e) "obs-1"))
    (is (near-p (evidence-strength e) 0.0d0))))

(test evidence/clamps-strength
  (is (near-p (evidence-strength (make-evidence "e" :strength 5.0d0)) 1.0d0))
  (is (near-p (evidence-strength (make-evidence "e" :strength -9.0d0)) -1.0d0)))

;;; --- direction ------------------------------------------------------------

(test direction/classification
  (is (eq (direction 0.5d0)  +supports+))
  (is (eq (direction -0.5d0) +refutes+))
  (is (eq (direction 0.0d0)  +neutral+)))

(test direction/sub-epsilon-is-neutral
  ;; A numerically tiny strength is treated as neutral.
  (is (eq (direction 1.0d-16) +neutral+))
  (is (eq (direction -1.0d-16) +neutral+)))

(test direction/predicate
  (is (direction-p +supports+))
  (is (direction-p +refutes+))
  (is (direction-p +neutral+))
  (is (not (direction-p :not-a-direction))))

;;; --- combining evidence ---------------------------------------------------

(test combine-evidence/sums-strengths
  (let ((ev (list (make-evidence "a" :strength 0.5d0)
                  (make-evidence "b" :strength -0.2d0)
                  (make-evidence "c" :strength 0.1d0))))
    (is (near-p (combine-evidence ev) 0.4d0))))

(test combine-evidence/empty-is-zero
  (is (near-p (combine-evidence nil) 0.0d0)))

(test combine-evidence/direction-of-net
  (is (eq (direction (combine-evidence
                      (list (make-evidence "a" :strength 0.5d0)
                            (make-evidence "b" :strength -0.1d0))))
          +supports+)))

(test confidence/net-change-raises-lowers
  ;; A prior of 0.5 with net positive evidence yields a higher confidence.
  (is (> (confidence-from-prior-and-strengths 0.5d0 1.0d0) 0.5d0))
  ;; ... and net negative evidence yields a lower confidence.
  (is (< (confidence-from-prior-and-strengths 0.5d0 -1.0d0) 0.5d0))
  ;; matches the defining formula (logit(prior) + net strength, then sigmoid):
  (is (near-p (confidence-from-prior-and-strengths 0.5d0 1.0d0)
              (sigmoid (+ (logit 0.5d0) 1.0d0)))))

(test confidence/zero-net-change-is-idempotent
  ;; No net evidence leaves the prior untouched.
  (is (near-p (confidence-from-prior-and-strengths 0.7d0 0.3d0 -0.3d0)
              0.7d0)))

;;; --- applying evidence to claims -----------------------------------------

(test apply-evidence/supports-raises-confidence
  (let ((c (make-claim "hypothesis" :confidence 0.5d0)))
    (let ((c2 (apply-evidence c (make-evidence "obs" :strength 0.8d0))))
      (is (> (claim-confidence c2) (claim-confidence c))))))

(test apply-evidence/refutes-lowers-confidence
  (let ((c (make-claim "hypothesis" :confidence 0.5d0)))
    (let ((c2 (apply-evidence c (make-evidence "obs" :strength -0.8d0))))
      (is (< (claim-confidence c2) (claim-confidence c))))))

(test apply-evidence/does-not-mutate-input
  ;; Immutability: the input claim and its confidence are left intact.
  (let ((c (make-claim "hypothesis" :confidence 0.5d0)))
    (apply-evidence c (make-evidence "obs" :strength 0.8d0))
    (is (near-p (claim-confidence c) 0.5d0))))

(test apply-evidence/keeps-label
  (let ((c (make-claim "hypothesis" :confidence 0.5d0)))
    (let ((c2 (apply-evidence c (make-evidence "obs" :strength 0.8d0))))
      (is (string-equal (claim-label c2) "hypothesis")))))

(test update-claim/sets-explicit-confidence-immutably
  (let ((c (make-claim "hypothesis" :confidence 0.5d0)))
    (let ((c2 (update-claim c 0.9d0)))
      (is (near-p (claim-confidence c2) 0.9d0))
      ;; input unchanged:
      (is (near-p (claim-confidence c) 0.5d0)))))
