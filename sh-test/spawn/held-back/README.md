# Held back: do not read this folder if you write wordings

The scenarios, their checks and their reference solutions are the measure. A wording written after reading them measures
the reading, not the wording. The same holds for `scenarios/` and `runs/` inside a held-back comparison folder. Read
that comparison's `report.txt` alone. Try a wording on `--set open`.

- `<scenario>/` — `turns.txt` messages, one a line, `world/` starting files, `checks.tsv` the scorer's rows, `project.tsv` the rows the model's `CHECK` runs, `refused.txt` files the guard refuses, `cases.txt` the cases of `magic-team/reference/cases.md` whose wrong move a check here fails, one a line.
- `<scenario>/reference/` — a hand-made solution that passes every row; `start-passes.txt` — the rows an untouched folder passes; `cases/<name>/` — files laid over the reference, with the verdicts they must get.
- The long scenario `all4` is built from the four at each comparison (`../AgentsWordingMerge.sh`).
- `audit-answers.md` — each fault of the old harness's audit, what answers it, and the test that holds it.
