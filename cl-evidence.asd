;;;; cl-evidence.asd
;;;; ASDF system definition for CL-EVIDENCE.
;;;;
;;;; CL-EVIDENCE models knowledge as *claims* and *evidence*, and derives a
;;;; confidence for a claim by combining its evidence against a prior belief.
;;;; Evidence is generated from empirical and model-based description of data,
;;;; which is why the system depends on CL-DATAFRAME for the data layer.
;;;;
;;;; The `src/` files are loaded serially in dependency order:
;;;;   package -> evidence
;;;; so keep any new `src/*.lisp` registered below in an order that respects
;;;; that layering.

(defsystem "cl-evidence"
  :version "0.1.0"
  :description
  "Generate evidence in support of knowledge: claims, evidence, and
confidence derived by combining evidence against a prior, with evidence
drawn from empirical and model-based description of data."
  :author "cl-evidence contributors"
  :license "MIT"
  :depends-on ("cl-dataframe")
  :serial t
  :components
  ((:module "src"
    :components
    ((:file "package")
     (:file "evidence")))))

(defsystem "cl-evidence/tests"
  :description "Test suite for cl-evidence."
  :author "cl-evidence contributors"
  :license "MIT"
  :depends-on ("cl-evidence" "cl-dataframe" "fiveam")
  :serial t
  :components
  ((:module "tests"
    :components
    ((:file "package")
     (:file "evidence-tests"))))
  :perform (test-op (o s)
    (uiop:symbol-call :cl-evidence/tests :run-all)))
