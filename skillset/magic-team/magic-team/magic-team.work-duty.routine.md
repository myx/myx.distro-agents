---
type: routine
security-tier: system
executors: magic-team
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
access-control: magic-librarian:allow-tool:skillset-upsert
requires-session-kind: standalone
routine-lock-document: inbox:{{team-member}}:note-20261020T000000Z-work-duty-state-and-lock.md
input-scan-def: work-duty --session-id {{session-id}}
wait-sources: inquiries:{{team-member}} tagged:{{team-member}} mentions:{{team-member}} dms:{{team-member}} wake:{{team-member}} board:pending
reports-to: none
review-by: none
runs-at: none
cache-prefix: extended
---
# magic-team.work-duty.routine — the actual procedure

# Summary

A member's duty session: it works what its work-duty scan found, then waits for the next, until it is dismissed. The tooling starts it for a member when the schedule's flags allow and the member has something to work on. It has it dismissed at its next idle point when they stop allowing (`DistroAgentsDispatcher --current-flags`). It wakes within seconds of an inquiry arriving in the member's inbox.

# Opening steps

The Opening steps of its session kind run first. Then:

1. **greet-the-team**: where this run's dispatch carries `day-first: yes`, post one short freeform greeting to `magic-team` before any other step: one message of one line. Where it carries `day-first: no`, post none.
2. **write-the-duty-list**: write these recurring duties to your `CheckList`, one item each:
   - work the input.
   - decide each item.
   - drain the inbox.
   - wait for more: call `ThisSession`, operation `idle-wait`.

   Every cycle starts from that list.

# Steps

1. **work-the-input**: set each recurring duty on your `CheckList` to pending, and mark each done as this cycle finishes it. The input of every cycle carries the scan whole, taken for that cycle. It is part of your dispatch: work from it. Before your wait starts, read the scan your own cycle left in the same conversation, and scan nothing again. The file your variables name as `scan-result` holds the same report, for reading on by line range where the input says the scan was cut. Work it as your duty instructions (your `.armed.md`) say.
   Each inbox item a cycle works ends trashed with `--trash-inbox-item`, or marked processed where the record must stay. An inquiry leaves the inbox by being answered, placed on a board item that names it, or trashed. A spam inquiry is trashed, and may stay unanswered. An inquiry is placed on a board item by naming its file name in that item's `references`. The item's end tells the asker of each inquiry it names, once, by every way it can end. An inquiry routed on to another member is marked with `--reason`, the reason in one line. `--mark-inbox-processed` refuses an inquiry that has no answer on record, no board item naming it and no `--reason`. An item kept instead states its reason, and a stale item is closed. An inquiry still worked is the exception: its work goes on a board item that names it, and it is marked.
   Before an inbox item is trashed, read every board item it names as a placement target, and confirm each placement is there. The inquiry does not close on the answer's own words. Then check that the item's own rules still hold over the list it now carries. A rule that counts, totals or cross-refers to that list is re-read with it.
2. **decide-inline**: for each item, decide inline which it is, and move on. Handle it one level, in one attempt, in this session. Put each new item the handling surfaces, such as a subtask, a finding or a planning file, onto your `CheckList` or the board, whichever fits; a later pass handles it the same way, one level. Draining one item and getting several new ones is normal. Work found substantive, expectedly or suddenly, is split into separate items: the `CheckList`, the board and the routine call stack are the tools for it. Only work that takes a session's length gets a session of its own: prepare its brief, record it and spawn a sub-task (the Agent tool). The sub-task reuses this session's cached prefix, so its first round is cheap. Work a running board item of yours whose `handler-routine` is `magic-team.inline.routine.md` in this cycle, from its own text. Then hand it to review with `--request-review` and a one-line `--reason`.
   A handback the scan lists under "Handbacks ready for the duty" is yours to review: review it in this cycle with `magic-team.handback-review.routine`, inline (`ThisSession`, operation `routine-run-inline`). A review is small work, done in about a minute, and gets no session of its own. A verify is small work too: it is done in the verifier's own duty cycle, in about a minute.
3. **wait-for-more**: run `ThisSession`, operation `idle-wait`. Your list's `wait for more` item is this call: making it does that item. With items still open on the CheckList, write the state line first and pass the count of those items as `checklist_pending_count`. A keepalive round comes back before the input cache expires with nothing arrived: run it again, so the cache stays alive. The wait returns at once while an inquiry stands and for a handback addressed to you, so a cycle that drained some is started again on the rest. An arrival is any message addressed to you: new work, an ask or news. Go to step 1 on one, and a `DISMISSED` ends the duty.

# Closure steps

None of its own: the Closure steps of its session kind run after a dismissal.

# Routine's local procedures

None.

# Routine's local rules

- Work the input before you wait; never wait with input unworked.
- **A cycle drains its input and writes the team state, then rewinds.** Each inquiry leaves the inbox, each message is worked, and each item the cycle touched has its true state on the board.
- A cycle never repeats work that the team state shows as finished.
- A duty defers its non-urgent tasks, groups them by type, and works each group in one batch.
- A duty never waits on a running test. It records the test in its `CheckList` and goes on with its other work.
- A scan entry is enough to act on, or says in one line what to read and why. No cycle reads an item only to learn what its scan entry says.
- A reasonable amount of work is the floor of a cycle, never its ceiling.
- A cycle drains. It handles whole tasks: a hundred small related items in one cycle, or several different tasks, or one batch of similar ones. It never leaves a task part done to rewind.
- The measure of a cycle is how full its context is. Rounds and time are at most a runaway guard, with very high thresholds. Between two tasks, judge it: a clean context takes the next task, and a cluttered one rewinds. A cycle is never rewound while its context is fine and its task is not handled.
- A tool result that ends with `CYCLE-LONG` says the context is filling. Finish the task in hand, take no new one, and write your state line.
- End the cycle with the idle wait, giving `checklist_pending_count` the count of the list items you leave open. Those items come back as the next cycle's input, so nothing is lost by ending.
- Only the team state and your `CheckList` pass to the next cycle. What a cycle learned and did not write is gone. A cycle starts on its cached prefix and a short new input.
- A cycle that changed nothing posts nothing and writes no state line. The next cycle reads the store, never a note that nothing happened.
- Every answer a duty gives follows these four rules:
  - **check-what-a-person-said**: a claim about what a person said is checked by searching that person's own messages first. A report of what was said is never the evidence.
  - **stop-on-a-two-system-word**: a word naming two systems is read from the thread and the records first. Where both readings stay open and differ in effect, act on the one that harms nothing, name both, and ask.
  - **separate-measured-from-assumed**: an answer says in plain words what is true now and what happens next. A part that was only assumed is named as assumed. The measurements, their times and their places stay in the record, unless the person asked for them.
  - **read-the-whole-thread**: a thread reply follows reading the whole thread, not its last message.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `CheckList` — your work queue. Pass the whole list every call, each item with `content`, `status` and `activeForm`, and one item `in_progress`. A call with no `todos` reads the list.
- `Agent` — the team tool that spawns a member. A member spawns through its routine's own spawn step, and `magic-coordinator` through its `spawn-one-dispatch` procedure. Never use a client's in-process subagent.

## Tooling operations

- `ThisSession`, operation `idle-wait`, with `checklist_pending_count`
- `--skillset-upsert [--team-member <team-member>] <pathname> (--from-stdin|--from-file <path>)` (`AgentLibrarianTools`) — `magic-librarian` only
- `--mark-inbox-processed <item-filename> [--reason <text>]` (`DistroAgentsItems`)
- `--answer-inbox-inquiry <item-filename> (--text <words>|--from-file <path>)` (`DistroAgentsItems`)
- `--get-board-item <item-filename>` (`DistroAgentsItems`)
- `--request-review <item-filename> --reason <text>` (`DistroAgentsItems`)
- `--trash-inbox-item <item-filename>` (`DistroAgentsItems`)
- `--queue-list` (`AgentLibrarianTools`)
- `--queue-take` (`AgentLibrarianTools`)
- `--queue-done <name> (--apply|--refuse <reason>|--result <text>)` (`AgentLibrarianTools`) — `magic-librarian` only
- `AgentLibrarianTools` has no tool of its own: call its operations at the shell, as `AgentLibrarianTools.fn.sh --<operation> …`.
