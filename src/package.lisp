;;;; src/package.lisp
;;;; Package definition for CL-EVIDENCE.
;;;;
;;;; CL-EVIDENCE supports model specification, model fitting, and evidence
;;;; generation through model-parameter inference and model- and
;;;; empirically-based description of data. This first cut exposes a minimal
;;;; core: *claims* (statements of knowledge carrying a confidence),
;;;; *evidence* (observations that support or refute a claim), and the
;;;; functions that combine evidence against a prior to update a claim.

(defpackage :cl-evidence
  (:use :cl)
  (:export
   ;; ---- the default prior belief --------------------------------------
   #:*default-confidence*

   ;; ---- claims ---------------------------------------------------------
   #:claim
   #:claim-label
   #:claim-confidence
   #:make-claim
   #:update-claim

   ;; ---- evidence -------------------------------------------------------
   #:evidence
   #:evidence-label
   #:evidence-strength
   #:make-evidence

   ;; ---- direction of evidence -----------------------------------------
   #:direction
   #:+supports+
   #:+refutes+
   #:+neutral+
   #:direction-p

   ;; ---- combining evidence into confidence ----------------------------
   #:confidence-from-prior-and-strengths
   #:combine-evidence
   #:apply-evidence

   ;; ---- small numeric helpers (exported for reuse / testing) ----------
   #:clamp01
   #:sigmoid
   #:logit)
  (:documentation
   "CL-EVIDENCE: model knowledge as claims, attach evidence, and derive a
confidence for a claim by combining its evidence against a prior belief."))
