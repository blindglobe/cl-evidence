-*- mode: markdown-ts-mode -*-


# ROADMAP — open questions and future epics

Working notes. Items here are **not decided**: each "Q" is a real choice left to
the user. A "recommendation" is *only* a suggestion to anchor the discussion, not
an assumption. This file tracks the *design* of future work; the *current build
state* lives in `AGENTS.md` (*Current state* / *Build & test status*).

**Current base (high level):**

- A core model: `claim` (label + confidence in [0,1]) and `evidence` (label +
  signed strength in [-1,1]); `direction` classifies an evidence strength as
  `+supports+` / `+refutes+` / `+neutral+`; `confidence-from-prior-and-strengths`
  combines evidence against a prior via a logit/sigmoid update; `apply-evidence`
  and `update-claim` return new, unmutated claims.
- The `cl-dataframe` dependency is declared but not yet used. The data-driven
  path (evidence *from* data) is the next major area.
- 44/44 FiveAM assertions pass on SBCL; ECL is deferred.

---

## DECISIONS (locked — enforced, do not re-litigate)

These are settled choices. Each is backed by a test so a future change is
caught rather than allowed to drift. *Do not* reopen these without an explicit
user request; they are requirements, not open questions.

- **Confidence in [0,1], strength in [-1,1].** `make-claim` clamps confidence;
  `make-evidence` clamps strength.
- **Immutability.** Operations return new claims; inputs are never mutated
  (backed by `apply-evidence/does-not-mutate-input`,
  `update-claim/sets-explicit-confidence-immutably`).
- **Zero net change is a no-op.** A sum of strengths that nets to zero leaves
  the prior untouched (backed by `confidence/zero-net-change-is-idempotent`).
- **The combining rule is monotone and sigmoid/logit based.**
  `confidence = sigmoid(logit(prior) + Σ strength)` (backed by
  `confidence/net-change-raises-lowers`, `sigmoid/basic`).
- **Direction is sign-based, with an epsilon.** A `|strength|` below
  `*direction-epsilon*` is `+neutral+` (backed by
  `direction/sub-epsilon-is-neutral`).

---

## Epic A — Evidence from data  (coming release)

The core model currently takes evidence as given. Epic A generates evidence
*from data* using `cl-dataframe`.

### A.1 — Framing a claim over data
- **Q1.** How is a claim tied to a data frame? (a named column it describes, a
  predicted distribution, a fitted model?)
- **Q2.** What is the unit of evidence — a single row, a group, a fitted
  statistic, or a model comparison?

### A.2 — Turning a statistic into a strength
- **Q3.** How does an empirical statistic (e.g. a test statistic, an
  effect size, a Bayes factor) map to a strength in [-1,1]? What is the
  monotone transform, and where is the neutral point?
- **Q4.** Does the sign of a strength come from the statistic's sign, from a
  hypothesis direction, or from a comparison against a null?

### A.3 — Aggregating and presenting
- **Q5.** How are many pieces of evidence combined — plain summation (current),
  weighted, or a proper Bayesian update with a prior distribution?
- **Q6.** What is the report / display form (confidence + direction, a
  calibrated probability, an interval)?

---

## Epic B — Model-based evidence  **(PARKED — future epic)**

Fit a model to a `cl-dataframe`, derive evidence from the fit (e.g. a
likelihood ratio, a parameter estimate and its uncertainty), and feed that into
Epic A.

---

## Cross-cutting / meta

- **M1. Backward-compat policy.** Break existing symbol callers, or coerce
  them (lenient)?
- **M2. Documentation.** With new functionality, update `AGENTS.md` and
  `examples/demo.lisp` call sites accordingly.
- **M4. `.old` review convention.** Per `AGENTS.md`, changes are proposed by
  writing `NAME.lisp.old` and leaving it for the user to delete on approval.

---

### Suggested order (recommendation, not a decision)
1. **Epic A** (framing a claim over data → statistic-to-strength → aggregation).
2. **Epic B** (model-based evidence) — later, separate release(s).

**Awaiting decisions on Epic A before implementing.**
