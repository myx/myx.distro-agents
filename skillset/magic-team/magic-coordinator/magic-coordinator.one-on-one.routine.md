---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: coworking
input-scan-def: routine-coworking-session
review-by: inherit
deliverables: each material point of the conversation, filed as an inquiry or as a note in magic-coordinator's own inbox
runs-at: none
---
# magic-coordinator.one-on-one.routine — the actual procedure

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

`magic-coordinator.one-on-one.routine` is a focused session between the human-owner and one member, with the coordinator present.

## Goals

- Give the human-owner, or a member needing another's input, a direct conversation with one member that carries that member's full skill, not a paraphrase.
- Keep the coordinator present to supervise, and to relay his turns to the member, without collapsing its context into the member's.

## Scope

- Does: one target member, any permanent member, or a `partner-*` willing to raise something. Manual only: the human-owner asks for a "one-on-one" or "1:1".
- Executed by a `magic-coordinator` instance the root harness spawns for it (`magic-coordinator.root-harness.routine`'s **enforce-root-never-inline**). The root relays the human-owner's turns into this session's thread: each is an answer to a question the member put, so each is a relay, carried unchanged under its caption.
- Doesn't: hand the human-owner to the member in the root chat, or skip the spawn because the question looks small.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **pick-the-member**: Use the member the human-owner named. None named: ask, never guess.
2. **prep-member-context**: Gather the member's board items, and the reflections, notes and inquiries held for the session, from the session's input scan in `input/input-scan.md`. Gather also any board item that references it, so the conversation does not start cold. Little or nothing found is fine.
3. **invite-target-member**: Spawn the member into this session (`spawn-one-dispatch`). It loads its own skill and processes its own inbox at its own session start.
4. **hold-the-conversation**: Carry the conversation between the human-owner's relayed turns and the member, in the session thread. Waiting is per **wait-never-quit**. A member silent past a reply is asked. One found dead is reported to the root
("the one-on-one session appears to have died — restart it?"). Genuinely private phrasing goes to the human-owner's DM instead of the thread.
   - rule: his turn is the answer to a question the member put, so passing it on is a relay. His words travel unchanged under their caption, and this session adds no framing of its own. `magic-team.basic.md`'s "Relay, direct, produce" settles any doubtful case.

# Closure steps

1. **return-and-close**: Once the conversation concludes, steps:
   - File anything material as an `inquiry-*` (`post-inquiry`) or a `note-*` in this member's own inbox, so a later session finds it.
   Follow-on work is dispatched as its own fresh session, never continued here.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- The skill-update offer of the **close-session** group is scoped to this member.
- A decision outside the member's mandate goes through the chain of command, even though the human-owner is in the conversation.
- Keep `event-track` current as the routine runs.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `Agent` — the team tool that spawns a member. A member spawns through its routine's own spawn step, and `magic-coordinator` through its `spawn-one-dispatch` procedure. Never use a client's in-process subagent.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.
- `Wait` — waits on the session thread, and on any `sources` you add. `RECEIVED` brings the new content. `TIMEOUT` is a normal result: call `Wait` with `mode=continue`. `DISMISSED` ends the run.

## Tooling operations

- `--upsert-inbox-note [--team-member <member>] <item-filename> [--from-member <member>] [--include-processed] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]` (`DistroAgentsItems`)
- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine gives the human-owner a direct, focused channel to one specific member — without collapsing the coordinating instance's own context into that member's.

## Verbatim-tests (benchmarks)

- A one-on-one with `magic-architect` gets `magic-architect`'s own full `Skill` context, genuinely — the coordinating instance stays present to supervise and to relay his turns, it never steps out of the loop entirely.

## Librarian Comments

### Reference

- `magic-coordinator.root-harness.routine` — spawns this routine's executor and relays the human-owner's turns to it.

### Conventions

- Every one-on-one has its own thread with an opening and a closing post, whatever its size. Preserve this.
