-*- mode: markdown-ts-mode -*-


# SKILLS.md

Reusable, step-by-step recipes for common tasks in **cl-evidence**. Read
`AGENTS.md` first for conventions, portability caveats, the current build
status, the working rules, and the common gotchas. Each skill below is a
checklist, not prose.

> **Current status (SBCL):** the suite compiles and runs — **44/44 passing, 0
> FAILED, 0 ERRORED** (green). The core model (claims, evidence, direction, and
> the logit/sigmoid confidence update) is in place and immutable. **ECL is
> deferred and ignored.** Work is verified on SBCL only. See *Current state* /
> *Build & test status* in `AGENTS.md`.

---

## Skill: propose a change (the `.old` workflow)

The standard way to offer a fix for review.

1. Copy the original to a sibling: `cp path/FILE.lisp path/FILE.lisp.old`.
2. Apply the fix **directly to `FILE.lisp`** (one file at a time — do not
   batch-patch).
3. Build and verify (see *build & test*).
4. **Leave the `.old` file in place.** The user deletes it to approve
   (equivalent to commit). Do not delete it yourself.

## Skill: build & test

1. Remove stale output first: `rm -f src/*.fas src/*.fasl`.
2. Run the suite on SBCL (primary): `sbcl --non-interactive --load tests/run.lisp`.
   (ECL: `ecl --eval …` — **deferred**, do not use.)
3. Get a compact summary by piping through the parser:
   `sbcl --non-interactive --load tests/run.lisp 2>&1 | python3
   tests/fiveam-progress.py` (add `--ci` / a file arg for CI).
4. A non-zero exit, a `COMPILE-FILE-ERROR`, or any `errored assertions: N`
   (N>0) means the build or a section is broken; the message names the
   offending file/form.
5. Report pass/fail/errored counts from the parser output.
6. If you edited a `src/*.lisp` and the change seems ignored, delete the stale
   `src/*.fas` / `src/*.fasl` and re-run.

## Skill: load in a REPL

1. `(ql:quickload :cl-evidence)` — compiles and loads the system.
2. `(in-package :cl-evidence)` or use the `cl-evidence:` prefix.
3. Exercise the demo: `(load "examples/demo.lisp")` then
   `(cl-evidence::evidence-demo)` (it is not exported).

## Skill: diagnose a failing test in isolation

Use this **before** editing source when a test is red or the cause is unclear.

1. Write a small `/tmp/diagNN.lisp` that:
   - loads the system: `(ql:quickload :cl-evidence/tests :silent t :end t)`,
   - reproduces the failing call,
   - prints the offending value / form / macroexpansion / `(type-of …)` to
     `*error-output*`,
   - finishes with `(uiop:quit 0)`.
2. Run it: `sbcl --non-interactive --load /tmp/diagNN.lisp`.
3. Read the output to pin the **single root cause** (a wrong return type, an
   unbalanced form, a specifier-vs-symbol mismatch, an unhandled error …).
4. Apply the **minimal** fix to source (via *propose a change*), then run the
   **full suite** to confirm the fix and no regression.
5. If the cause is test-side (a typo / wrong expected value), note it for the
   user rather than editing the test unless asked.

## Skill: verify a macro expansion

When a `defmacro` is involved, the **expansion** is what runs — verify it.

1. Expand it: `(macroexpand '(your-call …))` inside the relevant package,
   printing the result.
2. Check the splice: watch for the **backquote double-quote** gotcha
   (`` `(quote ,x) `` → `''X`, a list that `typep` rejects). For a bare symbol
   in a `typep`/class position, build it via `list`/data-splice or evaluate an
   inner backquote as a whole.
3. Remember **macro args are raw** (unevaluated): a `'sym` arg arrives as the
   2-list `(quote sym)`; normalize with `cadr` / a `consp`+`eq` check.
4. Only after the expansion looks right, run the full suite.

## Skill: assert that a form errors

FiveAM 20241012-git does not provide a `should-error` macro, and a
`block`/`return`-from-a-handler or a `handler-case` nested inside `(is …)` does
not catch the error reliably. Use the plain-function helper in
`tests/evidence-tests.lisp`:

```lisp
(defun assert-errors-p (thunk)
  "T if calling THUNK (a nullary function) signals an error, else NIL."
  (handler-case (progn (funcall thunk) nil) (error () t)))
```

```lisp
(test claim/rejects-bad-label
  (is (assert-errors-p (lambda () (make-claim 42)))))
```

## Skill: add a new operation on the core model

1. Decide the contract: does it return a **new** claim (default, immutable) or
   something else? Match the surrounding operations — `apply-evidence` and
   `update-claim` both build a fresh claim and never mutate the input.
2. Implement it in `src/evidence.lisp`, reusing existing helpers:
   - combine evidence against a prior → `confidence-from-prior-and-strengths`
   - the numeric core → `sigmoid` / `logit` / `clamp01`
   - net signed strength of a list → `combine-evidence`
   - direction of a strength → `direction`
   - a fresh claim → `make-claim` / `%make-claim`
3. **Keep the confidence rule monotone** in each evidence strength, and a no-op
   for zero net change (these are locked decisions with tests).
4. Build structs with the **no-arg constructor + `setf` on `slot-value`**
   pattern (`%make-*` helpers); do not use keyword initargs.
5. Keep it `loop`-free / `while`-free and standard-CL only (see portability
   caveats); never name a variable `t`/`nil`; negate a constant as
   `(- *eps*)`, not `- *eps*`.
6. Export it in `src/package.lisp` (`:export`), with a one-line docstring.
7. Add a FiveAM test in `tests/evidence-tests.lisp` under the `:cl-evidence`
   suite; compare numbers with `near-p`.
8. Run **Skill: build & test**.

## Skill: add a new struct or field

1. Because `defstruct` slot options are **not** portable here, add the slot to
   the plain `defstruct` and hand-write accessors with `slot-value` / `setf`
   (mirror the pattern in `evidence.lisp`).
2. Build it with a no-arg `%make-*` constructor; propagate the new field through
   every place that constructs the struct (search for the `%make-*` call — e.g.
   `make-claim`, `apply-evidence`, `update-claim`).
3. Export any new public accessors in `src/package.lisp`; add tests.

## Skill: add a test

1. Open `tests/evidence-tests.lisp`; under the `:cl-evidence` suite.
2. Use `(is (predicate EXPECTED ACTUAL))` for values and
   `(is (assert-errors-p (lambda () FORM)))` for error paths. For numbers, use
   the `near-p` tolerance helper (e.g. `(is (near-p ACTUAL EXPECTED))`).
3. Multiple `(is …)` calls in one `test` are fine.
4. Name tests `area/behavior` (e.g. `"apply-evidence/refutes-lowers-confidence"`)
   and put them under the right `;;; ---` section.
5. Run **Skill: build & test**.

## Skill: clean up build artifacts

1. `git status --short` should show **no** `src/*.fas` / `src/*.fasl` — a
   `.gitignore` already excludes them (and `*~` editor backups).
2. To force a clean recompile: `rm -f src/*.fas src/*.fasl`, then re-run the
   build.
