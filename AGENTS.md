-*- mode: markdown-ts-mode -*-


# AGENTS.md

Guidance for AI coding agents working in this repository.

## Project

**cl-evidence** is a system for generating evidence in support of
knowledge.  Knowledge is modelled as **claims** (statements that carry
a *confidence* in [0,1]); **evidence** are summaries of datasets,
represented here as dataframes, where the summaries *support* or *refute* a claim (a
signed *strength* in [-1,1]); and a claim's confidence is derived by
combining its evidence against a *prior* belief. Evidence is
ultimately drawn from empirical and model-based description of data,
which is why the system depends on **cl-dataframe** for the data
layer.

- Language: **ANSI Common Lisp** (no implementation-specific extensions beyond
  the portability caveats below).
- Build tool: **ASDF** via **Quicklisp**.
- Test framework: **FiveAM** (version `fiveam-20241012-git`, package
  `IT.BESE.FIVEAM`).
- License: MIT. Version: `0.1.0` (see `cl-evidence.asd`).
- External dependency: **cl-dataframe** (the data layer; used when evidence is
  generated from summaries of the data). Tests also pull in **fiveam**.

## Directory layout

```
cl-evidence.asd          System definition (src/ + tests/ systems).
src/
  package.lisp            Package definition (defpackage cl-evidence).
  evidence.lisp           The core model: claims, evidence, direction, and
                          combining evidence against a prior.
tests/
  package.lisp            defpackage cl-evidence/tests + the test suite + run-all.
  evidence-tests.lisp     The FiveAM test suite.
  run.lisp                Entry point that loads Quicklisp, runs the suite,
                          and sets the process exit status.
  fiveam-progress.py      Reusable parser for FiveAM's explain! output.
  fiveam-progress.md      Documentation for the parser.
examples/
  demo.lisp               A tour of the API; defines (evidence-demo).
ROADMAP.md                Open design questions and future epics.
SKILLS.md                 Step-by-step recipes for common tasks.
AGENTS.md                 This file.
```

The `.asd` loads `src/` files **serially** in this dependency order:
`package → evidence`. Keep any new `.lisp` file registered in `cl-evidence.asd`
in an order that respects that layering.

## Build & test status (current)

The suite **compiles and runs** on SBCL. Latest full run:

```
passed assertions : 44
failed assertions : 0    errored assertions: 0
pass rate         : 44/44 (100%)
```

## How to build and test

Quicklisp lives at `~/quicklisp` (setup at `~/quicklisp/setup.lisp`). Two
implementations are installed here: **SBCL** (`/opt/local/bin/sbcl`) and
**ECL** (`/opt/local/bin/ecl`).

Run the full test suite (sets process exit status 0 on success, 1 on failure):

```sh
# SBCL (primary)
sbcl --non-interactive --load tests/run.lisp

# ECL (deferred; --eval, not -e)
ecl --eval '(load (merge-pathnames "quicklisp/setup.lisp" (user-homedir-pathname)))' \
    --eval '(ql:quickload :cl-evidence/tests :silent t)' \
    --eval '(if (cl-evidence/tests:run-all) (uiop:quit 0) (uiop:quit 1))'
```

Pipe through the progress parser for a compact summary:

```sh
sbcl --non-interactive --load tests/run.lisp 2>&1 | python3 tests/fiveam-progress.py
sbcl --non-interactive --load tests/run.lisp 2>&1 | tee /tmp/full.txt >/dev/null
python3 tests/fiveam-progress.py --ci /tmp/full.txt   # machine/CI-oriented
```

Run the demo from a REPL:

```lisp
(ql:quickload :cl-evidence)
(in-package :cl-evidence)
(load "examples/demo.lisp")
(evidence-demo)            ;; defined in examples/demo.lisp (not exported)
```

Always recompile after changing any `src/*.lisp`; stale `.fas`/`.fasl` in `src/`
can mask source changes. See "Build artifacts" below.

## Current state (high level)

- A working core model: `claim` / `evidence` structs, `direction` of evidence,
  and a logit/sigmoid rule that combines evidence against a prior into a
  confidence.
- Immutability holds: `apply-evidence` and `update-claim` return **new** claims
  and never mutate the input.
- The `cl-dataframe` dependency is declared but the data-driven evidence path is
  not yet built (see `ROADMAP.md`). The current model is self-contained and does
  not touch cl-dataframe yet.

## Working rules & approach

These are the ground rules for the build. They govern how changes are proposed,
reviewed, and verified.

**Workflow — the `.old` convention.** To propose a fix: copy the original to
`NAME.lisp.old`, apply the fix directly to `NAME.lisp`, and leave the `.old`
file in place. The **user deletes the `.old` file to approve** the change
(equivalent to "commit"). Do **not** batch-patch multiple files at once, and do
not delete the `.old` yourself.

**Scope discipline.**
- **Fix ERRORED tests before FAILED tests.** A crash/error in a test blocks the
  build or a whole section; assertion mismatches (FAILED) are deferred until the
  build is green.
- **SBCL only.** ECL is ignored entirely for now; do not chase ECL-specific
  build failures.
- **Don't re-edit test forms the user fixed.** The user fixes test-side typos
  themselves; only touch the test file when explicitly asked.
- **One `test` per behavior**, grouped by `;;; ---` sections in
  `tests/evidence-tests.lisp`.
- **Style: explicit and pedantic.** Prefer clear, thorough code over terse or
  clever idioms.
- **Makefiles must "honestly fail"** — propagate a non-zero exit code from the
  underlying SBCL run; never swallow it.

**Verification discipline.**
- Always `rm -f src/*.fas src/*.fasl` before a build so source changes take
  effect.
- Verify the result with `tests/fiveam-progress.py` (parse FiveAM's `explain!`
  output into pass/fail/errored counts) rather than eyeballing the raw report.
- For a subtle change, **diagnose the isolated root cause first** with a small
  `/tmp/*.lisp` script (load the system, reproduce, print the offending form /
  macroexpansion / value) *before* editing source, then apply the fix, then run
  the full suite to confirm no regression.
- When a macro is involved, **check the macroexpansion** before trusting it — the
  expansion, not the source, is what runs.

## Common gotchas (hard-won)

- **Macro args are RAW (unevaluated).** A `defmacro`'s parameters are bound to
  the *forms*, not their values. Normalize a `'sym` arg (`(quote sym)`) with
  `cadr` / a `consp`+`eq` check, or build sub-forms with `list` at expand time.
- **Backquote double-quotes a spliced symbol into a `quote`.**
  `` `(quote ,x) `` produces `''X` (a *list*), which `typep`/class checks reject
  as "unknown type specifier". To get a bare symbol in a `typep`/class position,
  build it with `list`/data-splicing or evaluate an inner backquote as a whole.
- **`etypecase` cannot dispatch on a type *specifier*.** It dispatches on the
  *runtime type* of its arg; a specifier like `'double-float` is itself a symbol.
  Dispatch on the **name** with `cond`+`eq` instead.
- **`T` / `NIL` are defined constants.** They may not appear in a lambda list,
  and binding them in `let`/`setf` miscompiles (SBCL folds the constant). Never
  name a variable `t`/`nil` — use `result`, `acc`, `flag`, `ok`, `target`.
- **`run` collides with FiveAM.** Defining `defun run` in the test package
  triggers a `SYMBOL-PACKAGE-LOCKED-ERROR`; the runner is named `run-all` and
  lives in the test package.
- **SBCL constant-folding** can make a value look wrong in a check; defeat it
  with `(type-of x)` + a `symbol-name`/string comparison, or a named helper,
  rather than a bare symbol comparison.
- **`return` inside a handler lambda is unreliable.** To assert that a form
  errors, use a plain function with its own `handler-case` (see `assert-errors-p`
  in `tests/evidence-tests.lisp`); a `block`/`return`-from-a-handler or a
  `handler-case` nested inside FiveAM's `(is ...)` does not catch the error
  reliably.
- **Compare floats with a tolerance, not `equal`.** `equal` is exact; use the
  `near-p` helper in the test file.
- **Negate a constant by wrapping it: `(- *eps*)`, never `- *eps*`.** In
  `(< s - *eps*)` the `-` is read as a separate token, making a 3-argument
  comparison that type-errors. Write `(< s (- *eps*))`.
- **No `while`, no `loop`, no `t`-in-lambda-list, no `defstruct` slot options**
  (see *Portability caveats*).

## Coding conventions

- **Every public function gets a one-line docstring** (the string in the
  `defun`/`defmethod` form). Match the existing terse, declarative style.
- **File headers** are `;;;; path/name.lisp` followed by a prose comment on the
  module's purpose. Keep them.
- **Names**: hyphenated symbols in mixed case (`claim-label`,
  `evidence-strength`, `confidence-from-prior-and-strengths`,
  `apply-evidence`). Public direction constants use the `+name+` style
  (`+supports+`, `+refutes+`, `+neutral+`).
- **Labels are normalised to strings** via `coerce-label` (a symbol is coerced
  with `symbol-name`; a string passes through; anything else errors). Labels are
  compared **case-sensitively** with `string-equal` / `:test 'equal`.
- **Whitespace is not significant (in code).** The reader discards all
  whitespace *between tokens*; the project convention is 2-space indentation.
  Whitespace *inside string literals* is significant.
- **Do not bind `T` or `NIL` as ordinary variables.** See *Common gotchas*.
- **Construction style:** build structs with a **no-arg `make-instance` plus
  `setf` on `slot-value`** (via the `%make-*` helpers in `evidence.lisp`). Do
  **not** use keyword initargs — they are rejected on ECL.
- **Immutability:** operations return **new** claims; they must not mutate the
  input claim. `apply-evidence` and `update-claim` both build a fresh claim.
  Preserve this contract when adding operations.
- **Error signaling**: `error` with a `~A` format string; for "must error"
  tests, use the `assert-errors-p` helper.
- **Tests**: add FiveAM tests in `tests/evidence-tests.lisp` under the
  `:cl-evidence` suite, grouped by `;;; ---` section. One `test` per behavior.
  Use `(is …)` and `assert-errors-p` for error paths. Compare numbers with
  `near-p`.

## Portability caveats (do not "fix" these — they are intentional)

The code targets the MacPorts **ECL** and **SBCL** builds used in this
environment and deliberately avoids several features:

- **No `defstruct` slot options** (`:accessor`, `:type`, `:initform`,
  `:readers`, `:writers`, …). They are not accepted by every build, so structs
  are plain and accessors are hand-written with `slot-value` / `setf`
  (see `evidence.lisp`). If you add a struct, add hand-written accessors too.
- **No `loop` macro** (ECL's `loop` is limited; its `when … thereis` is
  rejected). Use standard sequence/list forms (`dotimes`, `dolist`, `mapcar`,
  `reduce`).
- **No `while`** (treat it as non-standard here); use `do` / `loop`-free forms.
- **No non-standard predicates**; build them from `typep` where needed.
- **No `t` in lambda lists.**
- `let*`, `dotimes`, `dolist`, `mapcar`, `reduce`, `cond`, `etypecase`,
  `handler-case`, `block`/`return`, `make-instance`, `slot-value`, `setf`,
  `defconstant`, `defparameter`, `defstruct` (plain) are all standard and used.

## Where to look first

- Add a new operation on the core model → `src/evidence.lisp`, add a test in
  `tests/evidence-tests.lisp`, export the public name in `src/package.lisp`.
- Change the numeric confidence rule → `src/evidence.lisp`
  (`sigmoid`/`logit`/`confidence-from-prior-and-strengths`); keep the rule
  monotone in each evidence strength and a no-op for zero net change.
- Add a new struct / field → `src/evidence.lisp`; add hand-written accessors
  (no slot options), a `%make-*` constructor, and propagate it through every
  place that builds the struct.
- Public surface → `src/package.lisp` (`:export`).
- Run/parse tests → `tests/run.lisp` + `tests/fiveam-progress.py`.
- Design direction / next epics → `ROADMAP.md`.

## Build artifacts

`src/*.fas` (ECL) and `src/*.fasl` (SBCL) are **compiled output, not source**.
A `.gitignore` excludes `*.fas` / `*.fasl` (and a few other artifact
extensions); delete stale `.fas`/`.fasl` before a build if a source file fails
to recompile.
