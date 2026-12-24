---
type: routine
executors: magic-librarian
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
access-control: magic-librarian:allow-tool:skillset-upsert
reports-to: none
requires-session-kind: standalone
runs-at: workdays 09:00
routine-lock-document: inbox:magic-librarian:note-20261008T000000Z-morning-review-state.md
input-scan-def: morning-review
review-by: inherit
deliverables: one inquiry to magic-coordinator holding every board finding, each with its evidence and the move it proposes
deliverables: the review cut-off stored as last_reviewed_ts
cache-prefix: routine
---
# magic-librarian.morning-review.routine — the actual procedure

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

`magic-librarian.morning-review.routine` is the once-per-workday `magic-librarian` checkpoint for board state-model drift and cross-file consistency. People call it the board-review session: a literal review of the board, not the `review` board state or `magic-team.handback-review.routine`.

## Goals

- Catch structural drift. Check that the board's state model still matches what it represents. Check that claims in one file still hold against another file's current content.
- Give the board a second pair of eyes once a day, `magic-librarian` alone.

## Scope

- Does:
  - Check state-model drift and cross-file consistency.
  - Run as a standalone session of `magic-librarian`, started by its autorun (`runs-at:`), the first of the day's chain: the grooming follows it, then the daily.
- Doesn't:
  - The broad skillset audit — `magic-librarian`'s `team-self-sufficiency-audit`.
  - Board writes by `magic-librarian`, or garbage collection.
  - Rechecking blocked and parked items — `magic-coordinator.work-duty.routine` and `magic-team.grooming.routine`.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **read-board-shape**: `magic-librarian` reads this run's input scan result (`input/input-scan.md`).
2. **check-state-shape-drift**: Check the state model itself, not only content, from the scan's state shape. For example, `board-blocked` and `board-parked` items collapsed into `board-running` or `board-archived`. That loses the difference between "stalled on something external" and "deliberately deferred".
   - step: check the skillset files the scan lists as changed for accreted dated narration, per "Skillset content hygiene". Plain hygiene that keeps every meaning is fixed with `--skillset-upsert`. A change of meaning is proposed to that file's `maintainers:`.
3. **check-cross-file-consistency**: Check status claims in one file against the current content of another. Start from the skillset files the scan lists as changed.
   - step: take that list one file per round, in the scan's order. A file both checks examine is one round, since they walk the same list.
   - **product-reference-drift**: name the items that cite a product or a project that no longer exists, and the cards whose page changed since the cache. Findings only; write nothing.

# Closure steps

1. **report-board-findings**: every board finding of this run goes to `magic-coordinator` as one inquiry, `--upsert-inbox-inquiry magic-coordinator`, a finding a line with its evidence, the file and the quoted sentence, and the move it proposes. `magic-coordinator`'s duty reads its inbox and makes the moves. With no finding, nothing is filed.
2. **advance-cutoff**: `magic-librarian` stores the cut-off through `--update-routine-state --header:upsert:last_reviewed_ts:<epoch-seconds>`. The value is epoch seconds, the form the scan reads back. It is the scan's `next:` value only where every changed file was examined, else the moment of the last file examined.

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- This run writes no board item (`magic-team/reference/board-model.md`). It reads the board, and its findings reach the coordinator by **report-board-findings**.
- The review covers the skillset files changed since the cut-off and the board's state model, and nothing wider.
- A state-model drift outranks ordinary staleness: fix the model gap, not only the one instance, since one gap likely misfiled several items.
- A cross-file inconsistency where it is unclear which file is right is surfaced and resolved explicitly, never by silently picking a winner. No quorum there is the no-quorum document, carried up by "The ladder: one rung at a time".
- A finding that is not about the board goes to `magic-librarian`'s own daily audit with `post-inquiry`.
- A round is one changed file of the scan's list, examined once. The two checks walk the same list, so a file that both examine is one round.
- The run raises `review_round` on its locked state note as each round begins, through `--update-routine-state`. A context restart does not reset it.
- The bound is the scan's list walked once. The run examines each file of that list once, in the scan's order, and nothing past its end.
- The walk-away point is the end of the list. At it the run files what it holds through **report-board-findings**. There it also names every file of the list it did not examine. Then it closes, and a second pass is a new run.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. The six below carry their syntax line, so no round spends a call on help for their form. Steps use its name only.

## Harness tools

- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.

## Tooling operations

- `DistroAgentsSession.fn.sh --update-routine-state [--team-member <team-member>] [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]... [--edit-patch-from-stdin|--from-file <path>]`
- `DistroAgentsItems.fn.sh --upsert-inbox-inquiry <target-member> <item-filename> [--from-member <member>] [--include-processed] [--from-reflection <reflection-file>] [--from-comment <service>:<page-or-file>:<comment-id>] [--reply] [--from-file <path>|--upsert-from-slots]`
- `AgentLibrarianTools.fn.sh --skillset-upsert [--team-member <team-member>] <pathname> (--from-stdin|--from-file <path>)`
- `AgentLibrarianTools.fn.sh --queue-list`
- `AgentLibrarianTools.fn.sh --queue-take`
- `AgentLibrarianTools.fn.sh --queue-done <name> (--apply|--refuse <reason>|--result <text>)`
- `DistroAgentsContacts.fn.sh --product-map`
- `DistroAgentsContacts.fn.sh --product-items [--product <id>] [--contact <id> [--tier <tier>]] [--by-text] [--board-state <state>]...`
- `DistroAgentsContacts.fn.sh --product-cards`
- `DistroAgentsContacts.fn.sh --product-card-read <product id> [--projects]`

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This session's real purpose is catching structural drift — does the board's own state model still match what it's supposed to represent, and do claims in one file still hold against another file's real current content.

## Verbatim-tests (benchmarks)

- This session has exactly one responsibility — the board-review session described in its own Goals section, not two.
- `magic-librarian` finds a misfiled item. It reports it; `magic-coordinator` moves it.

## Librarian Comments

### Reference

- `magic-team.grooming.routine` — runs after this routine (`runs-after:`), on each workday.
- `magic-team/reference/board-model.md` — the state model checked here.

### Conventions

- none
