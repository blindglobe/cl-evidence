-*- mode: markdown-ts-mode -*-


# cl-evidence

A Common Lisp system for **generating evidence in support of knowledge**.

Knowledge is modelled as **claims** (statements that carry a *confidence* in
[0,1]); **evidence** are observations that *support* or *refute* a claim (a
signed *strength* in [-1,1]); and a claim's confidence is derived by combining
its evidence against a *prior* belief. Evidence is ultimately drawn from
empirical and model-based description of data, via the **cl-dataframe** data
layer.

## Quick start

```sh
# SBCL, primary
sbcl --non-interactive --load tests/run.lisp
```

From a REPL:

```lisp
(ql:quickload :cl-evidence)
(in-package :cl-evidence)
(load "examples/demo.lisp")
(evidence-demo)
```

## Layout

- `cl-evidence.asd` — ASDF system definition.
- `src/` — the implementation (`package.lisp`, `evidence.lisp`).
- `tests/` — the FiveAM suite and the `fiveam-progress.py` report parser.
- `examples/demo.lisp` — a short API tour.
- `ROADMAP.md`, `SKILLS.md`, `AGENTS.md` — design notes, recipes, and agent
  guidance.

## License

MIT. See `AGENTS.md` for build/test status and conventions.
