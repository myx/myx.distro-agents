---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
start-context: any
input-scan-def: none
review-by: inherit
deliverables: the filed task its requester agreed, or the hand-over to magic-team.epic-intake.routine above the epic threshold
runs-at: none
---
# magic-coordinator.ingest-task.routine — the actual procedure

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

`magic-coordinator.ingest-task.routine` turns a loosely stated idea into a filed task through real back-and-forth.

## Goals

- Close the gap between "roughly what I want" and a task someone can execute, without guessing unstated intent and without deciding what was never settled.

## Scope

- Does: gather, agree and file — or, above the epic threshold, hand over to `magic-team.epic-intake.routine`. Any natural phrasing of "ingest this", "turn this into a task" triggers it, from any requester. `magic-coordinator` runs it whoever asked.
- Doesn't: triage, score or make backlog decisions (grooming's), start the work it files, or build an epic — building is `magic-team.epic-intake.routine`'s, then `magic-team.epic-wave.routine`'s.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **process-own-inbox**: Run `magic-team.process-inbox.routine` inline for yourself (`ThisSession`, operation `routine-run-inline`, with `routine`), so asks already queued are settled with this one rather than duplicated.
2. **gather-and-agree**: Read the epic, the board and the inbox for the idea first. Then ask the requester one question at a time on what they leave open. Once a point is clear and agreed, move on.
3. **epic-threshold-hand-over**: When the open and queued items reach the threshold where the change needs waves and lanes, hand over to `magic-team.epic-intake.routine` instead of filing. Waves and lanes are the ordering and grouping of many tasks across several subsystems. The hand-over reads the same inputs that routine reads, a dispatch naming a sketch or an epic draft, and is described in it. End the run with a handback naming the sketch or epic draft, and that `epic-intake` runs next. Below the threshold, file as **output**.
4. **output**: Once settled, route it, steps:
   - Default: the board, as a `task-*` item in `board-backlog`, written by `magic-coordinator` with `--grooming-create-backlog`. Where its pieces are already known, a `project-*` item with those pieces as children `spawned-by` it (`board-item.project`). Filing does not start the work.
   - An inbox route where nothing is to be worked: an `inquiry-*` to the member it belongs to (`post-inquiry`). Where the owner is unclear, a `note-*` in `magic-coordinator`'s own inbox (`--upsert-inbox-note`).
   - Dispatch: only within `magic-coordinator`'s own mandate, or on a live authorisation from someone holding it — still filed first, then dispatched through `spawn-one-dispatch`.
5. **relationship-to-grooming**: Content that needs working out rather than writing down goes to `magic-team.interview.routine`, which takes each part through propose-approve as it settles.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- A task whose nature is research, requirements or epic preparation starts in `investigation` mode (`magic-team.armed.md`'s "Conversations").
- Which **output** branch applies is checked fresh each time against the mandate or a live authorisation, never taken from precedent.
- Real ambiguity the records do not settle keeps the questions going. A task written from a guess looks settled when it is not.
- Urgency is not an instruction to execute inline. Inline execution in the root chat happens only under `magic-coordinator.root-harness.routine`'s **enforce-root-never-inline** exception: the human-owner's explicit instruction, for this one request.
- Unclear which inbox it belongs in: `magic-coordinator`'s own, which routes it on.
- A requester declining further questions is respected, and the filed task states plainly what remains ambiguous. Where that requester is a group needing quorum, the unresolved part becomes the no-quorum document instead, per "The ladder: one rung at a time".
- Keep `event-track` current as the routine runs.
- The epic hand-over is a threshold judgement, made fresh each time against the open and queued items, never from precedent. At the threshold the run hands over to `magic-team.epic-intake.routine`. Below it, the task is filed as today.
- Every brief, task and hand-over this routine writes is a direct message or a produce, never a relay: requirements in this member's own words, for the worker that has to act. `magic-team.basic.md`'s "Relay, direct, produce" tells the three apart.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `ThisSession` — acts on this session. `operation` is `post` (with `message` and `address_to`), `routine-run-inline` (with `routine`), `get-uninvited-participants`, `set-session-topic` or `set-session-chapter`.
- `Agent` — the team tool that spawns a member. A member spawns through its routine's own spawn step, and `magic-coordinator` through its `spawn-one-dispatch` procedure. Never use a client's in-process subagent.

## Tooling operations

- `--upsert-inbox-note [--team-member <member>] <item-filename> [--from-member <member>] [--include-processed] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]` (`DistroAgentsItems`)
- `--upsert-inbox-inquiry <target-member> <item-filename>` (`DistroAgentsItems`)
- `--grooming-create-backlog <item-filename> --owner-header-value <value>` (`DistroAgentsItems`)
- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)
- `ThisSession`, operation `routine-run-inline`, with `routine`

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine gives a requester a real, interactive place to turn a loosely-stated idea into something concrete — without the team guessing at unstated intent.

## Verbatim-tests (benchmarks)

- Registering a task via this routine creates the record only — it does not start its work, even when the content is fully settled and unambiguous.

## Librarian Comments

### Reference

- `magic-team.interview.routine` — the pacing **gather-and-agree** shares (**collect-dont-converge**).
- `magic-team.grooming.routine` — triages what this routine files.
- `magic-team.epic-intake.routine` — what this routine hands over to above the epic threshold.

### Conventions

- Filing is the default and never starts work. Preserve the distinction from the narrow, authorised dispatch branch.
