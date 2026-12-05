---
type: routine
executors: magic-team
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
start-context: any
input-scan-def: none
review-by: inherit
deliverables: each finding with the file and the quoted sentence of the analog it is checked against
deliverables: each finding classified as a violation, a judgement call or clean, and each wording finding with its best replacement
runs-at: none
---
# magic-librarian.conventions-check.routine — the actual procedure

## Contents

- Summary
  - Goals
  - Scope
- Opening steps
- Steps
- Closure steps
- Routine's local procedures
  - `override-queue-read` — review the output-style declarations log
- Routine's local rules
- Routine-specific tooling
  - Tooling operations
- Maintainer Notes
  - Verbatim-goals (intents)
  - Verbatim-tests (benchmarks)
  - Librarian Comments
    - Reference
    - Conventions

# Summary

`magic-librarian.conventions-check.routine` checks a proposed change — a source diff, a skillset file, a message — against the team's established conventions before it lands.

## Goals

- Judge the proposal against the closest real analog already in the codebase or skillset, read directly, never recalled.
- Confirm improvements are present and nothing regressed against the prior version.

## Scope

- Does:
  - Check naming, error-message shape, placement, shape and verbosity, style rules stated in the analog, substance, and formulation quality.
- Doesn't:
  - Invent a convention not demonstrated in real files: every finding cites the file and the quoted sentence it is checked against.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **identify-target-and-analog**: Identify what is reviewed, and the closest real analog. That is a sibling operation or a sibling file of the same type. Read the analog directly. In a batch, resolve the analog per finding.
2. **compare-against-analog**: Compare the proposal with the analog: naming, error-message shape, placement, shape and verbosity. Compare it also against style rules stated in the analog itself, including "Two writing modes".
   - rule: shape and verbosity means how much the analog carries — lead-in length, prose around the substance, element count. A proposal several times more elaborate than its analog fails here alone.
   - rule: a `MAGIC.md` or `README.md` change is measured not only against a sibling file. It is also measured against the `MAGIC.md` bar ("Content philosophy") and the no-narration floor ("Rule/instruction/definition/description conventions").
   - rule: a coding proposal is also compared against "A call path takes a kept measure or an index, never a walk of a store" (`magic-developer/reference/code-craft.md`, "Each call runs only its own path"). A new walk of a store on a call path, not on the list of `AgentsHotPathWalksCheck`, is a genuine finding.
   - rule: emitted text is compared against "The output-style floor", as "Applying the output-style floor" applies it. Carried spans are not measured.
   - rule: a word count over a bullet is `wc -w` on its own text, with the `- ` marker, a leading bold term and a trailing `;` left in.
3. **structure-the-output**: Structure every output in labelled sections, with before and after where relevant.
4. **classify-each-finding**: Classify each finding: genuine violation, judgement call worth flagging, or clean. A formulation is a genuine finding when it is not easily understood, or when a better candidate exists. It is also one when a readback drops an intent, detail or benchmark the original had.
5. **cite-real-evidence**: Cite the file and the quoted sentence each finding is checked against. An output-style finding cites the clause number and the measured value. A clause carrying no number is a judgement call.
6. **check-substance-not-wording**, steps:
   - check the content agrees with related rules elsewhere: no contradiction, no missing connection
   - check for behaviour with no rule behind it
   - check each rule is stated, or pointed to, at the step where it must fire
   - check every sentence against `magic-team/reference/skill-folder-model.md`'s "Duty content only": can a member perform this step without it? A leaked tooling internal is a genuine finding, fixed by moving it to the destination that rule names
   - check a `MAGIC.md` or `README.md` change against the `MAGIC.md` bar and the no-narration floor, not only its sibling files
   - check the change against the cases that touch the changed sentence, and name them in the finding
   - report a missing or incomplete rule as its own finding
7. **recheck-the-fix**: Re-run this check on the fix for each blocking finding. The same fix failing three times in a row is escalated to `magic-coordinator`, not tried a fourth time.
8. **find-best-replacement-wording**: For each finding whose own wording is the fault, steps:
   - generate about ten alternative phrasings
   - compare them against each other on the simple, hard-to-misread bar
   - check whether the reviewed one is the best of the set, not merely acceptable
9. **include-replacement-in-finding**: A wording finding carries the best replacement found, checked against every intent and benchmark that applies to the document.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

## `override-queue-read` — review the output-style declarations log

A declaration is a member's own claim about the text it labelled — relay, report — which the machine cannot verify.

Steps:
1. Read the declarations log with `--get-audit-item`, by document name.
   - Open: three gaps block this read, `magic-librarian`'s to settle:
     - the accessor's type policy admits only `transcript-*`.
     - its folder resolver matches only `transcript-` with a hyphenated date.
     - the team's compact date form conflicts with that resolver.

     Until all three close, report the after-send check as required and missing; never substitute a path read.
2. Run this routine's Steps against the text each entry carries, at the group it declares.
3. Report a declaration that does not match its text. Examples are a relay declaration on the member's own words, and a report declaration on a message.
4. Apply the reader-judged clauses here.

A clean queue is not evidence the measurements are sound: a member rewriting correct text into worse text to pass leaves no entry.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- **Who runs it**:
  - `magic-librarian`, on every skillset change ("Rule/instruction/definition/description conventions").
  - any armed member, on its own proposed work before landing it.
  - `magic-coordinator` and the human-owner, on anything.
- **A change is the only trigger — never a run.** An instruction already in force is not re-checked because something is about to execute it.
- A change to a member's or routine's rules is assessed against that file's `Verbatim-goals (intents)`/`Verbatim-tests (benchmarks)`. Where assessment cannot settle it, a concrete testing request goes to `magic-coordinator` for a `magic-tester` round.
- **Blocking model**: a genuine finding blocks the change until addressed. The exception is the human-owner, for whom it is advisory — the one ground only he holds. `magic-coordinator` overriding alone still files the finding as the no-quorum document, briefly: not blocked, but not silent either. A cosmetic finding never blocks. Unsure: surface it.
- **A check is shown able to pass before it gates anything.** Run a candidate check, predicate or rule against text that must pass before text that must fail. A check that refuses correct work teaches people to route around it.
- Two calls that read alike may touch different contexts and document types. Check what each touches before treating them as duplicates.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.

## Tooling operations

- `--get-audit-item <document-name>` (`DistroAgentsItems`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine's own assessment exists to confirm improvements are actually present and no regressions exist compared to the prior version (or its absence) — not a rubber stamp.
- A finding must cite the actual file/line it's checked against — never an invented convention with no real demonstrated precedent.

## Verbatim-tests (benchmarks)

- A reviewed formulation fails review if a readback of it drops any intent, important detail, or benchmark the original had, even if it reads cleanly on its own.
- Once a blocking finding is addressed, this same check re-runs on the fix before it lands — a fix isn't clean just because someone says it's fixed.
- A proposed section is modelled on one in another file and carries several times its lead-in, prose and element count. It fails **compare-against-analog** on shape and verbosity alone, even where naming, placement and header style all match.
- A rule applies at a step, but the file states it only in a different section scoped to another direction or case. The check reports a missing connection, even though the rule text exists.
- A new element is added to a file. It is measured against the siblings it joins at its own level — a section against that file's other sections, a list item against the list it enters — never against the file as a whole.

## Librarian Comments

### Reference

- `magic-librarian/magic-librarian.armed.md` — "Two writing modes", "Applying the output-style floor", the Verbatim convention.
- `magic-team/magic-team.armed.md` — the skillset change rule that makes this check part of every skillset change.

### Conventions

- `(draft)` labels are removed only on the human-owner's own confirmation of that section.
- The multi-candidate comparison in **find-best-replacement-wording** is this routine's real mechanism for judging a formulation; never compress it to "check the wording".
