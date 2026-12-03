---
type: routine
executors: magic-team
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
start-context: any
input-scan-def: member-work-session
review-by: inherit
deliverables: each inbox item read and replied to, routed or resolved, then marked processed
runs-at: none
---
# magic-team.process-inbox.routine — the actual procedure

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

`magic-team.process-inbox.routine <team-member>` works one member's own inbox: read, reply, route, resolve.

## Goals

- Give every acting member a working mailbox, so hand-offs and self-notes land and get worked without passing every exchange through `magic-coordinator` by hand.
- Keep the split: any member works its own mail; only `magic-coordinator` writes the board.

## Scope

- Does:
  - One member's own inbox, named by the one mandatory argument `<team-member>`. Run by that member, from any routine's explicit call or on its own initiative.
- Doesn't:
  - Board writes by any member but `magic-coordinator`.
  - Non-acting owners' content in `magic-coordinator`'s inbox: `magic-coordinator.external-inbox-handle-loop.routine` works it.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **read-and-classify**: read the inbox from this run's input scan result, and each body with `--get-inbox-item` where it was truncated. Classify each item by what it says: a status or block report, a request or question, a hand-off, a reflection, anything else. Read the new arrivals only. A note is your own standing memo, and keeping your notes true is your own work, done in this pass by your own judgement. One still in force stays, and its presence does not make the pass unfinished. One whose matter changed is rewritten in place. One that no longer holds is trashed, or marked processed where the record must stay. A routine's state-and-lock note is the tooling's own, and is left as it is. A reflection is routed, not consolidated here: send this member's own reflections to `magic-librarian` in one inquiry, then mark them processed in the same pass. A duty's scan shows reflections only while learning is on, so with it off none is read here.
2. **act-lightweight**: per item, steps:
   - reply, route it on with `post-inquiry`, or resolve it inline when it is simple, obvious and within this member's own duties. Failing that bar, route it.
   - a kind of item that one action covers is handled once for the whole kind, never one ask each: this member's reflections go to the librarian in one inquiry, and a hundred of them cost the same pass as one.
   - a batch of writes goes in one `BatchTools` call, one entry per item, never one round each: `--mark-inbox-processed` takes one item per call, so a hundred marks are one batch and not a hundred rounds.
   - do not read an item twice, and do not weigh which items collide: an item that needs work larger than a reply is routed, and the work happens where it was routed to.
   - a needed board change: `magic-coordinator` makes it; any other member routes it to `magic-coordinator`, however small.
   - an item of a type other than `note-*`, `inquiry-*` or `reflection-*` is misfiled: report it to `magic-coordinator`.
3. **reply-on-cross-member-handoff**: a reply, route or hand-off touching another member gets an immediate compact post into the session thread: who, and which item. `magic-coordinator` posts it for a hand-off it decided, even where another member did the write. Unsure whether it is significant: post it.
4. **mark-handled**: mark each handled item processed with `--mark-inbox-processed`: it moves to the inbox's `processed/`, out of the scan and of `Wait`. An inquiry answered to its asker is answered and marked in the one call `--answer-inbox-inquiry`. An inquiry leaves the inbox by being answered, placed on a board item that names it, or trashed. A spam inquiry is trashed, and may stay unanswered. An inquiry is placed on a board item by naming its file name in that item's `references`, and the item's close answers its asker. An inquiry routed on to another member is marked with `--reason`, the reason in one line. `--mark-inbox-processed` refuses an inquiry that has no answer on record, no board item naming it and no `--reason`. Replying to, routing on or resolving an item handles it, so the pass marks it at once. An answer to an inquiry of yours asks for no reply: act on it, then mark it processed. An item this member still works stays unmarked until it finishes. An inquiry still worked is the exception: its work goes on a board item that names it, and it is marked. A note still in force is never marked. The pass reads every item once and ends. A member runs this routine on new arrivals, never again on a scan it has already read.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- The executing member is permitted and obliged to execute every step exactly as written, in order.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- **Execution mode follows identity.** `<team-member>` is the executor's own name: run inline, in the same session (`ThisSession`, operation `routine-run-inline`, with `routine`). Otherwise the executor spawns `<team-member>` to run it; no member works another member's inbox under its own identity.
- **Not automatic.** A session processes its member's inbox only when its routine's Steps call `magic-team.process-inbox.routine <team-member>` explicitly.
- Who delivers into an inbox: "Board & Inbox board-items entity model"; another member's inbox only through `post-inquiry`. Only the inbox's owner processes it.
- **reflection-promotion**: a reflection about running an activity stays in its member's own inbox, compacted with the others. It stays until it becomes a proposal, is discussed at `magic-coordinator.retro.routine`, is dropped, or is discarded by the tooling after 35 days. Filing its lesson as an inquiry from the reflection marks it processed. A session start or close only loads and records reflections. Where it needs `magic-coordinator`'s action, its member files an `inquiry-*` to `magic-coordinator` with `post-inquiry`. A reflection never moves into another member's inbox.
- Goal-directedness: work toward the session's goal. Off-goal items are recorded quickly, not acted on now.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `ThisSession` — acts on this session. `operation` is `post` (with `message` and `address_to`), `routine-run-inline` (with `routine`), `get-uninvited-participants`, `set-session-topic` or `set-session-chapter`.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.

## Tooling operations

- `--get-inbox-item [--team-member <member>] <item-filename> [--include-processed] [--start-line <N> --end-line <N>]` (`DistroAgentsItems`)
- `--upsert-inbox-inquiry <target-member> <item-filename> [--from-member <member>] [--include-processed] [--from-reflection <reflection-file>] [--reply] [--from-file <path>|--upsert-from-slots]` (`DistroAgentsItems`)
- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)
- `--mark-inbox-processed <item-filename> [--include-processed] [--reason <text>] [--header:<upsert|append|remove>:name[:value]]...` (`DistroAgentsItems`)
- `--answer-inbox-inquiry <item-filename> (--text <words>|--from-file <path>)` (`DistroAgentsItems`)
- `--trash-inbox-item <item-filename>` (`DistroAgentsItems`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine ensures every acting member's own inbox actually gets processed — not left to sit unread just because nothing automatically triggers it.

## Verbatim-tests (benchmarks)

- A member has an inquiry of its own waiting in another member's inbox. It cannot mark that item processed, and asks its owner.

## Librarian Comments

### Reference

- `magic-coordinator.external-inbox-handle-loop.routine` — the non-acting-owner counterpart.
- `magic-coordinator.retro.routine` — discusses retained reflections.

### Conventions

- The one mandatory `<team-member>` argument, the "not automatic" rule and the identity-based execution mode are this routine's load-bearing properties.
- **reflection-promotion** and **reply-on-cross-member-handoff** are cited by name from other files.
