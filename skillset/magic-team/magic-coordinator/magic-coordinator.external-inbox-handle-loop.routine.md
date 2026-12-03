---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
start-context: any
input-scan-def: none
review-by: inherit
deliverables: the ask, reminder or status owed on each due item whose owner is the human-owner or an external contact
runs-at: none
---
# magic-coordinator.external-inbox-handle-loop.routine — the actual procedure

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

`magic-coordinator.external-inbox-handle-loop.routine` keeps items owned by the human-owner or an external contact moving, since they have no inbox of their own.

## Goals

- Give non-acting owners the mailbox continuity acting members get from `magic-team.process-inbox.routine`, so an ask, reminder or status owed to them never sits unaddressed.

## Scope

- Does: follow up the items whose `owner` is the human-owner or an external contact. Their content lives in `magic-coordinator`'s inbox, so only `magic-coordinator` runs this. Runs inline in the coordinator's work-duty session when its scan carries due items, or standalone when a specific owner needs checking sooner.
- Doesn't: process `magic-coordinator`'s own mail. That is `magic-team.process-inbox.routine magic-coordinator`, run in the coordinator's work-duty session. An inbound message from a contact is the sweep's (`magic-coordinator.communication-sweep.routine`).

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **assess-each-item**: Take each item in the due-items section of the duty's input scan when run inline, else the items the dispatch names. Read each as it stands now: its body, the item it gates and the state it asks about. Then settle it without its owner where that reading allows, steps:
   - the records already answer it: close it on that record, and name the record in its resolution.
   - the work it serves is done, replaced or gone: close it as void, with the reason in its resolution.
   - a member or a measurement can answer it: get that answer, or route it to the member that owns it (`post-inquiry`).
   - an item still open after these goes on to **work-the-loop**.
2. **work-the-loop**: For each item still open, pick one action by its own history and urgency, never by rotation:
   - **Retry**: the last attempt may not have landed; try the same channel again.
   - **Communicate**: send a fresh status, to keep the item visibly alive.
   - **Remind**: nudge on something sent and not yet answered.
   - **Switch channels**: the current channel is not working after reasonable attempts; try another this owner uses.
   - **Escalate**: last resort. Report the item to the human-owner on his direct channel. A report that needs his decision is asked with an ask tool, never sent as a plain message.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- Every attempt is logged on the item. A retry, reminder or channel switch leaves the item where it was.
- An ask to an owner carries one question, and states what was read before it was asked.
- An item reaches `board-processed` only on genuine resolution.
- "Reasonable time" is judged from the item's urgency and history. Unsure: one more attempt before escalating, unless it is time-sensitive.
- A contact's channel that appears dead is itself reported, never silently retried.
- A human-owner item likely to be handled when he is next in Slack gets a plain status rather than an urgent reminder. The exception is a time-critical item.
- An escalation is posted to `event-track` as it happens.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.
- `AskQuestion` — asks one person one question, and waits in the same call. Pass `to` and `question`. Add `select` with `options` for a closed answer, and read the `VERDICT:` line.

## Tooling operations

- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)
- `--get-board-item <item-filename>` (`DistroAgentsItems`)
- `--record-decision [--team-member <team-member>] <item-filename> --kind <clarification|resolved|dismissed> --text <one line> --rewrite-from <exact text it binds> --rewrite-to <corrected text> (--with <party> [--wait]|--readback <pending-id>) [--source <ts-or-id>] [--clears-blocker]` (`DistroAgentsQuestions`)
- `--move-to-processed <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--upsert-inbox-inquiry <target-member> <item-filename>` (`DistroAgentsItems`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine gives non-acting owners (human-owner, external contacts) the same working mailbox continuity acting members get from `magic-team.process-inbox.routine`, despite having no skill folder of their own.
- An item reaches its owner only as a question the team could not settle from the records, the state or its own members.

## Verbatim-tests (benchmarks)

- An external-contact item that gets no response within a reasonable time escalates to a direct DM to the human-owner, never resolved by skipping that channel.
- A due item asks the human-owner for a choice its own text already settles. It is closed on that record, and no ask goes out.
- A due item serves a board item that is no longer on the board. It is closed as void, and no ask goes out.

## Librarian Comments

### Reference

- `magic-coordinator.work-duty.routine` — the coordinator's duty runs this routine at the due items of its scan.
- `magic-team.process-inbox.routine` — the acting-member counterpart.

### Conventions

None.
