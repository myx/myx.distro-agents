---
type: routine
executors: magic-librarian
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
start-context: any
input-scan-def: member-work-session --inbox-kinds reflection,inquiry
review-by: inherit
deliverables: each reflection turned into a case, filed as an open question, or retired as covered
runs-at: none
routine-lock-document: inbox:{{team-member}}:note-20261020T000000Z-work-duty-state-and-lock.md
---
# magic-team.process-reflections.routine — the actual procedure

## Contents

- Summary
  - Goals
  - Scope
- Opening steps
- Steps
- Closure steps
- Routine's local procedures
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

`magic-team.process-reflections.routine` turns accumulated `reflection-*` lessons into durable team knowledge.

## Goals

- Close the loop on reflections: each lesson ends as a case, filed as an open question, or retired as already covered. It is never left in a growing pile.

## Scope

- Does:
  - The reflections and lesson inquiries in `magic-librarian`'s inbox: assess, propose, agree with maintainers, land, retire.
  - Runs at `magic-team.coworking.routine`'s **fold-in-learned-lessons**, in `magic-librarian`'s own daily audit, or on request for a project or workspace.
- Doesn't:
  - A general inbox pass (`magic-team.process-inbox.routine`).
  - Land a skillset change outside the change rule.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **weigh-reflections-and-lessons**: your scan carries your `reflection-*` items and the lessons other members passed you as `inquiry-*`; work those, and leave every other item of your inbox.
2. **assess-each-lesson**: per lesson, check the current source files, never the reflection's own claim about them, steps:
   - already captured in a skillset file or standing rule: a retirement candidate.
   - not yet a case, and clear: write the case in the form of `reference/cases.md`, labelled `(draft)`, as a `note-*` in own inbox.
   - still unresolved: file it as an `inquiry-*` to `magic-coordinator`.
   - a conventions question: run `magic-librarian.conventions-check.routine` on it, inline (`ThisSession`, operation `routine-run-inline`, with `routine`).
3. **test-the-standing-text**: per case, read the standing text a member carries at that moment. Find the sentence that makes the wrong move compliant. Draft its reshape or cut, labelled `(draft)`, as a `note-*`. Where no sentence is found, the case stands alone. Where no sentence can be reshaped, propose one new rule and state why.
4. **merge-across-the-batch**: read the open set together, steps:
   - fold lessons describing one underlying lesson into one replacement item or one consolidated draft.
   - sort the rest: ready now, still open, stale or superseded.
   - re-assess each lesson against the others; a lesson complete alone may be incomplete or contradicted beside another.
   - a consolidated draft joins the batch for **agree-with-maintainers**, never landed from here.
5. **agree-with-maintainers**: bring the drafts to a `magic-team.coworking.routine` session whose participants are each target file's `maintainers:` other than the human-owner, with `magic-librarian` running `magic-librarian.conventions-check.routine` on them. A draft lands on `quorum-all-agree` of those maintainers. Where his name is also on the file's `maintainers:`, that agreement goes up to him as one propose-approve step first. No such session can run now: ask `magic-coordinator` to convene one, with `post-inquiry`. A draft not agreed returns to **assess-each-lesson**.
6. **apply-approved-edit**: apply each agreed change to the real skillset file, exactly as agreed or as amended in that session.
7. **reassess-against-new-cases**: re-check landed and pending lessons as new real cases arrive. A case exposing a gap reopens the lesson. A case that repeats after its change counts against the reshaped sentence and reopens it.
8. **retire-ingested-files**: mark each lesson whose change has landed, and held against real cases, processed with `--mark-inbox-processed`, which moves it to the inbox's `processed/`.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- `magic-librarian` is permitted and obliged to execute every step exactly as written, in order.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- Every change of standing text goes through **agree-with-maintainers**, however small. A case lands in `reference/cases.md` through `magic-librarian` alone.
- A lesson is incorporated only as a real case, never by content invented to close the item.
- A lesson lands where "Knowledge destinations" says.
- Waiting for maintainers follows **wait-never-quit**.
- Goal-directedness: work toward the session's goal. Off-goal items are recorded quickly, not acted on now.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `ThisSession` — acts on this session. `operation` is `post` (with `message` and `address_to`), `routine-run-inline` (with `routine`), `get-uninvited-participants`, `set-session-topic` or `set-session-chapter`.
- `Wait` — waits on the session thread, and on any `sources` you add. `RECEIVED` brings the new content. `TIMEOUT` is a normal result: call `Wait` with `mode=continue`. `DISMISSED` ends the run.

## Tooling operations

- `--upsert-inbox-note [--team-member <member>] <item-filename> [--from-member <member>] [--include-processed] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]` (`DistroAgentsItems`)
- `--upsert-inbox-inquiry <target-member> <item-filename> [--include-processed] [--from-file <path>]` (`DistroAgentsItems`)
- `--mark-inbox-processed [--team-member <team-member>] <item-filename> [--include-processed] [--reason <text>] [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]` (`DistroAgentsItems`)
- `ThisSession`, operation `routine-run-inline`, with `routine`

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine turns a session's own accumulated `reflection-*` inbox notes into actual, durable team knowledge — rather than letting them accumulate indefinitely as an ever-growing pile nobody revisits.

## Verbatim-tests (benchmarks)

- A `reflection-*` item whose lesson already lives durably somewhere else (a section of the skillset md-files, a standing rule) becomes a candidate for retirement, not left sitting alongside its now-redundant duplicate.
- A correction arrives. It becomes a case, and the sentence that let the wrong move pass is reshaped or cut. No rule is added beside it.

## Librarian Comments

### Reference

- `magic-team/magic-team.armed.md` — the skillset change rule **agree-with-maintainers** applies.
- `magic-librarian.conventions-check.routine` — run on every draft.

### Conventions

- `magic-librarian` is the sole executor; keep it so.
