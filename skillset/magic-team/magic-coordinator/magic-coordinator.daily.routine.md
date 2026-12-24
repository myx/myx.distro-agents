---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
invitees: magic-team
reports-to: none
requires-session-kind: coworking
runs-at: workdays 10:00
runs-after: magic-team.grooming
routine-lock-document: inbox:magic-coordinator:note-20260811T120000Z-daily-state-and-lock.md
input-scan-def: work-duty --session-id {{session-id}}
input-scan-def: routine-coworking-session
review-by: inherit
deliverables: the state of every permanent member but magic-coordinator, against the board
deliverables: the day's assignments in dependency order
deliverables: the summary of the work session for this session's parent
deliverables: each permanent member with work today, except partner-* members, spawned into this session, and the day's dispatch sent
---
# magic-coordinator.daily.routine — the actual procedure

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

`magic-coordinator.daily.routine` is the team's daily checkpoint: surface every member's state, assign the day's work in dependency order, run a supervised work session, and report honestly.

## Goals

- Surface every permanent member's real state against the board at least once a day, so nothing open rots between grooming passes.
- Assign the day's work in dependency order.
- Run a bounded, supervised work session, so problems surface the same day.
- Leave the human team a visible, honest trace.

## Scope

- Does:
  - The standup, dependency-ordered assignment, and the supervised work session.
  - Mechanical board moves (`check-process-board`), simple interview posts, and simple grooming-shaped decisions needing no spawn.
  - Runs when the human-owner or a member asks for a daily meeting or standup, or by its autorun. The autorun is `runs-at:` with `runs-after:`: after `magic-team.grooming.routine` completed that day.
- Doesn't:
  - Dispatch board work in its Steps. The one dispatch point is the closure's **run-advance-dispatch**; the work-session participants are this session's own members, not board dispatches.
  - Re-triage the backlog where investigation or design is needed. That is grooming's.
- Open, pending:
  - Open: a BPMN diagram sync step. It is a cheap mtime check of the team's Camunda diagrams against the team definition files, handing a redeploy to the owning `partner-*`'s diagram-sync routine. Waits for that routine to exist.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **reload-active-duty-context**: Re-read this member's armed file and this routine with the skillset reader, so anything the morning review changed is in force. Skip if this session already loaded them after the morning review.
2. **keep-tracking-note-current**: Write this pass's tracking note (`--update-routine-state`) and keep it current, referencing items by name rather than copying them. Refresh the lock during the long pass (`--daily-lock-refresh`).
3. **librarian-confirms-roster**: Invite `magic-librarian` to confirm that the `roster-note` and tooling section are current. Rewrite a drifted `roster-note` (`--roster-upsert`).
4. **sweep-comms-read**: Run `magic-coordinator.communication-sweep.routine`'s **check** step inline (`ThisSession`, operation `routine-run-inline`, with `routine`). Fold what is relevant into the roll call. Acting on it is the closure's advance pass, not this step.
5. **roll-call**: For each permanent member except `magic-coordinator`, in a random order, read its board items. They are in the board sections of the `work-duty` scan in `input/input-scan.md`. Narrate what happened since last time, what is planned next and what blocks it. Every invitee gets a turn; `partner-*` members usually report nothing. Anything needing real discussion goes to **questions-then-conclude** or the backlog, never resolved here. The roll call must change the plan, not only record it. Steps:
   - **product-roll-call**: read the product map and name each product whose contact or card is missing. Write nothing.
6. **run-check-process-board**: Run `check-process-board` against the board sections of this run's `work-duty` scan (`input/input-scan.md`), read by line range, for the dependency order the assignment follows. This read does no housekeeping: that runs only when the advance routine takes its lock.
7. **update-todos**: Record the day's working list (`CheckList`) for the members getting a work session, in dependency order. The improvement the last retro filed for this daily (a `note-*` in `magic-coordinator`'s inbox) goes on it. Idle-task assignment follows the schedule's `idle-tasks` flag (`DistroAgentsDispatcher.fn.sh --current-flags`). While it reads `no`, no idle task is assigned. While it reads `yes`, a member with no active, unblocked work gets one idle-run routine, named explicitly. Choose it from that member's `## Idle-Tasks`, weighted, honouring `min-interval` and `scope`, or the universal research-own-duties activity.
8. **questions-then-conclude**: Let the human-owner, or a member, ask anything before the standup closes. Running unattended, post the open questions to `magic-team` and continue. A question that must persist becomes an `inquiry-*` (`post-inquiry`) for the next daily. Nobody is present to work it out together — the "no parent present" branch of "The ladder: one rung at a time" applies.
9. **fan-out-work-sessions**: Spawn each permanent member with work today, except `partner-*` members, into this session as a participant (`spawn-one-dispatch`, joining this session's id). Each works its assigned items for about 20-30 minutes and reports into the session thread.
    - Name the item and, for an idle-run routine, the exact routine file in each brief. Ask each participant to compact its own `reflection-*` items before it closes.
    - Supervise: wait on the session thread (wait-never-quit), answer and redirect as reports arrive, and refresh the lock at each check-in. Post milestones and new blockers to `magic-team` as they happen.
    - A participant reporting it is stuck: move its item to `board-blocked` (`--move-to-blocked`), recording why and any `blocked-by`.
    - A participant reporting completion: note the claim on the item, which stays in `board-running` for its testing round.
    - An ambiguous report: ask for a clearer status; until then the item keeps its state.
    - A new, unrelated ask a participant meets is filed for later, never switched to.

# Closure steps

1. **run-advance-dispatch**: Run `magic-coordinator.advance.routine` in full, inline (`ThisSession`, operation `routine-run-inline`, with `routine`). Everything is decided by now, so dispatch goes out without corrections chasing it. Its comms sweep does the sweep's acting half. It does not re-dispatch this session's participants.
2. **close-out**: Once participants finish or the time box ends, summarise for this session's own parent — the human-owner where he is that parent.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- The executor frames the day, supervises the work session, makes the board judgements, and owns the close. A participant works only its assigned items, reports when asked, and routes anything else to the executor. Board writes are the executor's alone.
- This routine is never put on its own schedule without the human-owner's confirmation.
- The board is the cross-day source of truth for each member's backlog; the todo list resets every session.
- A member's status too thin to assign from is flagged for **questions-then-conclude** or the backlog, never guessed. Nothing to report is a valid outcome.
- Priorities among idle tasks are never investigated during the roll call.
- A decision outside this routine's mandate goes through the chain of command. Unsure whether it is one: escalate.
- A step's precondition looking unmet is fixed before continuing.
- Keep `event-track` current as the routine runs.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `CheckList` — your work queue. Change one item with `item` and `status`, keeping one item `in_progress`; write the whole list (`todos`, each item with `content`, `status` and `activeForm`) only to start it. A call with no `todos` reads the list. `append` with `member` adds pending items to the list of a member in a session you started.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.
- `Agent` — the team tool that spawns a member. A member spawns through its routine's own spawn step, and `magic-coordinator` through its `spawn-one-dispatch` procedure. Never use a client's in-process subagent.
- `Wait` — waits on the session thread, and on any `sources` you add. `RECEIVED` brings the new content. `TIMEOUT` is a normal result: call `Wait` with `mode=continue`. `DISMISSED` ends the run.
- `ThisSession` — acts on this session. `operation` is `post` (with `message` and `address_to`), `routine-run-inline` (with `routine`), `get-uninvited-participants`, `set-session-topic` or `set-session-chapter`.

## Tooling operations

- `--daily-lock-refresh` (`AgentDispatcherTools`)
- `--update-routine-state [--team-member <team-member>] [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]... [--edit-patch-from-stdin|--from-file <path>]` (`DistroAgentsSession`, at the shell)
- `--move-to-blocked <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--advance-to-running <item-filename> --from-state:running [--header:...]...` (`DistroAgentsItems`)
- `--roster-upsert` (`AgentDispatcherTools`)
- `--product-map` (`DistroAgentsContacts`)
- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)
- `ThisSession`, operation `routine-run-inline`, with `routine`

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- `magic-coordinator.daily.routine` exists to give the team a regular cadence that turns backlog into actively-supervised, coordinated work — not a check-in ritual with no real dispatch behind it.
- The executor/participant split exists so supervision and cross-cutting judgment calls stay in one place, while each participant stays focused purely on its own assigned work.
- This is the team's primary rhythm-setting mechanism — the thing that makes "the team is actually working, not just has a backlog" true on any given day.
- A supervised work session actually happens — bounded, checked-in-on, not a fire-and-forget dispatch — so problems (a member stuck, an item quietly done) surface the same day instead of at the next grooming.

## Verbatim-tests (benchmarks)

- A participant's own work surfaces a board-state need outside its assigned item; it reports the need back to `magic-coordinator` rather than writing to the board itself.
- An agent that gets genuinely stuck mid-work-session has its item moved from `board-running` to `board-blocked` within that same session, rather than leaving it looking active until the next grooming pass.

## Librarian Comments

### Reference

- `magic-coordinator.advance.routine` — run at **run-advance-dispatch**.
- `magic-coordinator.communication-sweep.routine` — its **check** step at **sweep-comms-read**.

### Conventions

None.
