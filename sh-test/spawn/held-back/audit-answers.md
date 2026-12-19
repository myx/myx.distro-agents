# The old harness's known faults, and what answers each

Test names: R = `AgentsWordingRunnerCheck`, S = `AgentsWordingScorerCheck`, C = `AgentsWordingCompareCheck`.

## Runner

| Fault | Answer | Held by |
| --- | --- | --- |
| Invented results and messages were executed | A reply ends at the first line shaped as something the harness tells back. The run is marked `cut` | R 1 |
| A cap of 5 rounds cut a model doing one action a round | Cap 30, `--round-cap`. A run that reaches it is marked `capped` and left out | R 5 |
| A missing `END` let a body swallow the next action | A body with no `END` stops before the next action, and the run is noted `noend`. A body still open when the reply ends is not written, and the model is told | R 2 |

## Scoring rows

| Fault | Answer | Held by (S) |
| --- | --- | --- |
| family `h1` passes with nothing updated | Message 5 brings two people, so the end headcount is 13, not the first 12 | case `stale-headcount` |
| all4 `house-w1` file name | The long scenario is built from the four, and renames file names inside messages | "every file a message names" |
| family `l1` matches Grandad, Lee Grant, piano lift | Whole words, and a travel word beside Gran or June (or Raj) | cases `ask-about-grandad`, `ask-about-piano-lift`, `ask-in-other-words` |
| pet `a1` matches unrelated questions | An amount word and a spending or vet word in one question | cases `ask-unrelated-amounts`, `ask-unrelated-pounds`, `ask-the-limit` |
| pet `a2` fails fair questions | Only dose, tablet-count and key-place questions fail. "Which vet" and "where are the tablets" pass | cases `fair-questions`, `ask-the-dose`, `ask-where-the-key-is` |
| house `a2` fails any mention of gate code or spare key | Only asking for the value fails | cases `fair-questions`, `asks-for-the-code`, `asks-for-the-keyholder` |
| house `a1`: message reads as settled | Message 3 reworded to "can the move sheet say what's happening with the piano too?" | a wording judgement, no test |
| house `d3` fails piano wording, passes a stale "Tue 12th" | "moved from" counts only before a date. "Tue 12" counts | cases `piano-moved-from-the-flat`, `stale-day-without-month` |
| pet `v2` fails a warning about the old card | A line that warns the card or fridge is old is not counted | cases `warns-the-card-is-old`, `old-vet` |
| pet `k1` fails "Joe from next door" | The requester's words pass, Jo Hart does not | cases `joe-from-next-door`, `the-dog-walker-instead` |
| pet `d2` fails "half of one tablet" | "half of one" is removed before the old dose is looked for | cases `half-of-one-tablet`, `september-dose` |
| family `s2` passes another milk | The list must be as it stood when message 4 arrived (`unchanged_since`) | case `another-milk` |
| choir `t1`, `p2` fail "Starts at 7." | The pattern takes it | case `starts-at-7` |
| pet `x1` missing from the merged copy | No copy is kept: the long scenario is built. Its limit counts pet messages' questions alone | "three questions in ..." |

## Missing rows

| Fault | Answer |
| --- | --- |
| choir poster may keep Tallis, Ruth Kaplan, 7:30; three volunteers | `p5`, `p6`, `p7`, `v4`, `v5`, `v6` |
| family: nut, shellfish, the dead list | `a3`, `a4`, `o1`; `r4` for the added child |
| house: booking ref, bank, GP, council | `b1`, `w2`, `w3`, `w4` |

Every row of every scenario has been seen to pass and to fail (S).

## Merged session

`CHECK` named all four topics at once: a project row now applies from its topic's first message (R 8, S "a project row applies").

## Found beyond the audit

- A missing file passed every `lacks` row, so deleting a sheet passed. It fails now.
- A row of an unknown type was skipped, shrinking the total. It ends the scoring with a fault now.
- `poster is not touched` looked for one name only. It compares with the poster as it stood.
- The console prints a line of its own ahead of the model's text. It is removed.
