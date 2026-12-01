;;;; src/evidence.lisp
;;;; Core model of CL-EVIDENCE.
;;;;
;;;; Knowledge is modelled as *claims* (statements carrying a confidence in the
;;;; open interval sense [0,1]) and *evidence* (observations carrying a signed
;;;; *strength* in [-1,1]: positive strength supports a claim, negative
;;;; refutes it, zero is neutral). A claim's confidence is derived by combining
;;;; its evidence against a prior belief using a logit/sigmoid update:
;;;;
;;;;     confidence = sigmoid( logit(prior) + (sum of evidence strengths) )
;;;;
;;;; This is a small, well-defined, monotone, and reversible (via logit) rule
;;;; that turns a list of evidence into a confidence; it is a reasonable first
;;;; fit and is easy to reason about and test.
;;;;
;;;; Style notes (see AGENTS.md): hand-written struct accessors over
;;;; `slot-value`/`setf` (no `defstruct` slot options — not portable here);
;;;; no `loop`/`while`; no `t`/`nil` in lambda lists; construction is a
;;;; no-arg `%make-*` plus `setf` (no keyword initargs, which ECL rejects).

(in-package :cl-evidence)

;;; --------------------------------------------------------------------------
;;; Numeric helpers
;;; --------------------------------------------------------------------------

;; The prior may never be exactly 0 or 1, because logit is undefined there.
;; `*logit-epsilon*` keeps a confidence a hair away from the endpoints.
(defconstant *logit-epsilon* 1.0d-9
  "Minimum distance a confidence may sit from 0 or 1 before a logit is taken.")

(defun clamp (value lo hi)
  "Clamp the number VALUE to the closed interval [LO, HI]."
  (let ((value (coerce value 'double-float)))
    (if (< value lo)
        lo
        (if (> value hi)
            hi
            value))))

(defun clamp01 (value)
  "Clamp the number VALUE to the closed interval [0,1]."
  (clamp value 0.0d0 1.0d0))

(defun clamp-sigma (value)
  "Clamp the number VALUE to the closed interval [-1,1] (an evidence strength)."
  (clamp value -1.0d0 1.0d0))

(defun sigmoid (x)
  "The logistic (sigmoid) function: 1 / (1 + e^-X). Maps a real to (0,1)."
  (/ 1.0d0
     (+ 1.0d0 (exp (coerce (- x) 'double-float)))))

(defun logit (p)
  "The log-odds (logit) of a probability P: log(P / (1 - P)).
P is first clamped away from 0 and 1 by *logit-epsilon* so the result is
always a finite real."
  (let ((p (clamp p *logit-epsilon* (- 1.0d0 *logit-epsilon*))))
    (log (/ p (- 1.0d0 p)))))

;;; --------------------------------------------------------------------------
;;; Claims
;;; --------------------------------------------------------------------------

;; A statement of knowledge: a textual label and a current confidence in [0,1].
(defstruct claim
  label
  confidence)

(defun claim-label (claim)
  "Return the label (a string) of the claim CLAIM."
  (slot-value claim 'label))

(defun claim-confidence (claim)
  "Return the confidence (a double-float in [0,1]) of the claim CLAIM."
  (slot-value claim 'confidence))

;; The default prior belief: complete agnosticism, a coin-toss.
(defparameter *default-confidence* 0.5d0
  "The confidence assigned to a claim when no prior is given.")

;; Turn a name (a symbol or a string) into the string we store as a label.
(defun coerce-label (name)
  "Normalise NAME to a string: a symbol is stringified; a string passes
through unchanged; anything else is an error."
  (etypecase name
    (symbol (symbol-name name))
    (string name)
    (t (error "cannot use ~A as a claim or evidence label" name))))

(defun %make-claim (label confidence)
  "Build a fresh CLAIM with the given (already-coerced) label and confidence."
  (let ((c (make-instance 'claim)))
    (setf (slot-value c 'label) label
          (slot-value c 'confidence) confidence)
    c))

(defun make-claim (label &key (confidence *default-confidence*))
  "Return a new CLAIM with the given LABEL (symbol or string) and a CONFIDENCE
(default *default-confidence*, complete agnosticism). The confidence is clamped
to [0,1]."
  (%make-claim (coerce-label label) (clamp01 confidence)))

;;; --------------------------------------------------------------------------
;;; Evidence
;;; --------------------------------------------------------------------------

;; An observation: a textual label and a signed strength in [-1,1].
;;   strength > 0  supports a claim   (direction :supports)
;;   strength < 0  refutes a claim    (direction :refutes)
;;   strength = 0  is neutral         (direction :neutral)
(defstruct evidence
  label
  strength)

(defun evidence-label (evidence)
  "Return the label (a string) of the evidence EVIDENCE."
  (slot-value evidence 'label))

(defun evidence-strength (evidence)
  "Return the strength (a double-float in [-1,1]) of the evidence EVIDENCE."
  (slot-value evidence 'strength))

(defun %make-evidence (label strength)
  "Build a fresh EVIDENCE with the given (already-coerced) label and strength."
  (let ((e (make-instance 'evidence)))
    (setf (slot-value e 'label) label
          (slot-value e 'strength) strength)
    e))

(defun make-evidence (label &key (strength 0.0d0))
  "Return a new EVIDENCE with the given LABEL (symbol or string) and a
STRENGTH in [-1,1] (default 0.0, neutral). A positive strength supports a
claim, a negative strength refutes it."
  (%make-evidence (coerce-label label) (clamp-sigma strength)))

;;; --------------------------------------------------------------------------
;;; Direction of evidence
;;; --------------------------------------------------------------------------

;; The direction of an evidence item, relative to the claim it bears on.
(defconstant +supports+ :supports
  "Direction keyword: the evidence supports the claim.")
(defconstant +refutes+ :refutes
  "Direction keyword: the evidence refutes the claim.")
(defconstant +neutral+ :neutral
  "Direction keyword: the evidence is neutral with respect to the claim.")

;; A strength this close to zero is treated as neutral (avoids classifying a
;; numerical 1e-16 as a tiny real support/refutation).
(defconstant *direction-epsilon* 1.0d-12
  "The |strength| below which evidence is treated as neutral.")

(defun direction (strength)
  "Return the DIRECTION keyword of a signed STRENGTH: +supports+ if it is
strongly positive, +refutes+ if strongly negative, else +neutral+."
  (let ((s (coerce strength 'double-float)))
    (cond
      ((> s *direction-epsilon*) +supports+)
      ((< s (- *direction-epsilon*)) +refutes+)
      (t +neutral+))))

(defun direction-p (x)
  "True if X is one of the direction keywords (+supports+, +refutes+,
+neutral+)."
  (member x (list +supports+ +refutes+ +neutral+)))

;;; --------------------------------------------------------------------------
;;; Combining evidence into confidence
;;; --------------------------------------------------------------------------

(defun confidence-from-prior-and-strengths (prior &rest strengths)
  "Given a prior confidence PRIOR in [0,1] and a list of evidence STRENGTHS,
return the updated confidence:

        confidence = sigmoid( logit(prior) + (sum of STRENGTHS) )

The rule is monotone in each strength: more positive evidence raises the
confidence, more negative lowers it; a zero net change leaves the prior intact.
Returns a double-float in [0,1]."
  (let ((net (reduce #'+ strengths :initial-value 0.0d0)))
    (clamp01 (sigmoid (+ (logit prior) net)))))

(defun combine-evidence (evidences)
  "Return the net signed strength of a list of EVIDENCE items: the sum of their
strengths. A positive result supports the associated claim, a negative result
refutes it."
  (reduce #'+ evidences
          :key #'evidence-strength
          :initial-value 0.0d0))

(defun apply-evidence (claim &rest evidence)
  "Return a NEW claim, like CLAIM but with its confidence updated by the EVIDENCE
items via confidence-from-prior-and-strengths. The input claim is not mutated."
  (let ((net (combine-evidence evidence)))
    (make-claim (claim-label claim)
                :confidence (confidence-from-prior-and-strengths
                             (claim-confidence claim)
                             net))))

(defun update-claim (claim confidence)
  "Return a NEW claim with CLAIM's label and the given explicit CONFIDENCE
(clamped to [0,1]). Use this when a confidence is set directly rather than
derived from evidence. The input claim is not mutated."
  (make-claim (claim-label claim) :confidence confidence))
