---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
tracking-item: required
runs-at: none
review-by: inherit
deliverables: the final run's result
deliverables: the librarian pass, fed from the builders' knowledge lines
deliverables: the run's scratch packed into the next epic's input, and deleted
---
# magic-team.epic-close.routine — the actual procedure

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

`magic-team.epic-close.routine` closes an epic in this order. First the
owner's commit before the last large change, then the final run, then the
librarian pass, then the owner's rig update. Last, the scratch is packed into
the next epic's input and deleted.

## Goals

- End the epic cleanly: nothing applied is left uncommitted, untested or unreported.
- Feed the librarian pass from the builders' knowledge lines, never a loose file.
- Pack and delete the run's scratch into the next epic's input, so nothing of the run lingers.

## Scope

- Does: the ordered close of one epic, after every feature is done or moved.
- Doesn't: build, or re-decide what the epic already settled. This routine runs the close, not the work.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, `magic-team.standalone.routine`).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **owner-commit**: Tell the owner a large change is about to start, and get his commit before it, so its diff stands apart. Skipped for an epic that changes no code.
2. **final-run**: Run the final run: the retests and the guards, once, late. Run
the whole suite only before one large atomic switch, in a scratch, never on
live. Skipped for an epic that changes no code.
3. **librarian-pass**: Run the librarian pass over the builders' knowledge lines, never a loose file. Take the librarian's queue with `--queue-take`, then ask `magic-librarian` to close each entry. Only `magic-librarian` closes an entry. Skipped for an epic that changes no code.
4. **rig-update**: The owner runs his rig update. The fixes kept for the rigs
are then applied in place, once, after the installer update. Skipped for an epic that changes no code.
5. **pack-delete**: Pack every temporary file and scratch folder of the run into
the next epic's input, and delete them from the workspace. That way nothing of
the run lingers.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- An epic that changes no code skips steps 1 to 4 and runs **pack-delete**. Its handback names the skipped steps and why.
- The owner commits what is applied; this routine tells him when, and never commits for him.
- No production host is touched: the rigs get changes only through their installers, fixed in place once, at the epic's end.
- The builders' knowledge lines reach the librarian through the queue (`AgentLibrarianTools.fn.sh --request-update`, a shell call), never a loose file.
- The tail moves to the next epic's input; nothing of the run is deleted before it is packed there.
- Keep `event-track` current as the routine runs.
- The epic's frontmatter `status` is `closed` when the close ends; write it with `--upsert-vault-epic-blueprint <epic-item> --edit-patch-from-stdin`.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `PostHandback` — gives the final report to the session that started you. `outcome` is required. Add `findings`, `unfinished` and `checklist_pending_count`. Then `Wait` until dismissed.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.

## Tooling operations

- `--queue-take` (`AgentLibrarianTools`)
- `--queue-done <name> (--apply|--refuse <reason>|--result <text>)` (`AgentLibrarianTools`) — `magic-librarian` only
- `AgentLibrarianTools` has no tool of its own: call its operations at the shell, as `AgentLibrarianTools.fn.sh --<operation> …`.
- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)
- `--upsert-vault-epic-blueprint <epic-item> --edit-patch-from-stdin` (`DistroAgentsItems`) — writes the epic's frontmatter `status` at each change of stage.
- `--state-note-upsert [--from-file <path>|--edit-patch-from-stdin]` (`AgentDispatcherTools`), the content on stdin where no option is given
- `--state-note-read --team-member magic-coordinator` (`AgentDispatcherTools`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- An epic closes only when every feature is done or moved, and nothing of the run lingers after it.

## Verbatim-tests (benchmarks)

- A scratch folder still standing after the close is a fault, unless it was packed into the next epic's input first.

## Librarian Comments

### Reference

- `magic-team.epic-wave.routine` — the loop that ends before this routine begins.
- `AgentLibrarianTools.fn.sh` — the queue this routine drains in **librarian-pass**.

### Conventions

- The close is ordered and final: commit, final run, librarian pass, rig update, pack-and-delete — in that order, never out of order.
