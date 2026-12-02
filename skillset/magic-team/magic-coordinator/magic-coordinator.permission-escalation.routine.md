---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
start-context: any
input-scan-def: permission-escalation
review-by: inherit
deliverables: a verdict on each open permission ask the input scan lists
runs-at: none
---
# magic-coordinator.permission-escalation.routine — the actual procedure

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

`magic-coordinator.permission-escalation.routine` settles the permission asks members address to `permission-escalation.routine`.

## Goals

- Every permission ask addressed to this routine gets a verdict: granted, denied, or ruled by the human-owner.
- The asking member waits with its own `Wait` meanwhile, for days if need be, and goes on once the verdict lands.

## Scope

- Does:
  - Decide each open permission ask its input scan lists, oldest first, in every workspace this machine knows.
  - Run inline when `magic-coordinator` is told to in a coworking session, and inline in the coordinator's work-duty session when its scan carries permission asks.
- Doesn't:
  - Ask for a task's permission set, pass a permission on, or revoke one.
  - Close an ask with no verdict.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **read-input-scan**: Read this run's input scan result (`input/input-scan.md`). `(none)`: nothing else runs.
2. **decide-each-ask**: For each ask listed, oldest first, one of:
   - rule: an ask of another workspace is answered there: the `execute` tool's `workspace` argument, set to its `workspace:` line.
   - rule: the narrowest verdict the task needs, the first that fits in this order:
     - `allow-once`.
     - `allow-session`.
     - `allow-folder`, where the ask offers it and the task works in that folder.
     - `allow-project`, where the ask offers it and the task works across that project.
     - `allow-task`, which needs an `item:`.
   - rule: a second single-call ask from the same session for the same task, once the owner has answered its first, is denied. The denial orders it to ask once with `entries` instead.
   - **grant**: the task needs it: `--answer-escalation magic-coordinator <id> <verdict> [text]`. Where `magic-coordinator` does not hold the refused call, tooling re-addresses it itself. It goes to a holder running in this coworking session, else to the human-owner, each time with a `NOTE:` line saying why. That reply is the verdict.
   - **deny**: the task does not need it, or another route serves it (a listed set-request, the session sandbox `output/`): `--answer-escalation magic-coordinator <id> deny <why, and the route>`.
   - **ask-the-human-owner**: the ruling binds the team and no record holds it: ask him with `EscalateDecision`, options `allow-once`, `allow-session`, `allow-task` and `deny`, and `Wait` as today. Then answer with his verdict, as in **grant** or **deny**, naming him in the text. The verdict word travels literally, because the asking member acts on that exact word. `magic-team.basic.md`'s "Relay, direct, produce" calls this a relay: his answer goes back to the party that asked, unchanged, with the caption naming him.
3. **record-decision**: Each answer records its verdict on its item's `## Decisions` itself. An ask with no `item:`: say the verdict in this session's thread.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- An ask still open after this pass stays open. Only a verdict closes it.
- In a work-duty session nothing waits on the human-owner. **ask-the-human-owner** is registered instead as an `approval-*` item in `board-running`, unless one exists, and the ask stays open. Use `--create-running`, with `blocks` set to the item it gates. Advance asks and re-asks it. Nobody is present to work it out first: the "no parent present" branch of "The ladder: one rung at a time" applies.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `EscalateDecision` — asks one person to choose one option, and waits. Pass `to`, `question` and `options`, one a line, each opening with its own answer word. End at most one with `(recommended)`. The options here are `allow-once`, `allow-session`, `allow-task` and `deny`.
- `Wait` — waits on the session thread, and on any `sources` you add. `RECEIVED` brings the new content. `TIMEOUT` is a normal result: call `Wait` with `mode=continue`. `DISMISSED` ends the run.

## Tooling operations

- `--answer-escalation <request-id> <verdict> [text]` (`DistroAgentsQuestions`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- Runs inline when the coordinator is told to in coworking, or on its schedule. Asks may wait for days; the requester waits with the existing `Wait`. Inside, the coordinator uses `AskQuestion` and `Wait` as today.

## Verbatim-tests (benchmarks)

- An ask addressed to `permission-escalation.routine` is recorded with no DM to a person; the input scan lists it; the coordinator, as the routine's executor, can answer it; a non-executor cannot; `Wait` returns the answer to the requester.

## Librarian Comments

### Reference

- `magic-team.work-duty.routine` — the coordinator's duty runs this routine at the permission asks of its scan.
- The `RequestPermission` tool's own description — the `permission` kind and its verdicts. The tooling fills the post from its own template.

### Conventions

None.
