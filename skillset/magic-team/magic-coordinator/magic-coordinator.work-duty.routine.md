---
type: routine
security-tier: system
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
access-control: magic-librarian:allow-tool:skillset-upsert, executors:allow-tool:--executor-checkpoint-push
requires-session-kind: standalone
routine-lock-document: inbox:{{team-member}}:note-20261020T000000Z-work-duty-state-and-lock.md
input-scan-def: work-duty --session-id {{session-id}}
wait-sources: inquiries:{{team-member}} tagged:{{team-member}} mentions:{{team-member}} dms:{{team-member}} wake:{{team-member}} board:backlog board:pending board:running board:review board:blocked board:parked
reports-to: none
review-by: none
runs-at: none
cache-prefix: extended
---
# magic-coordinator.work-duty.routine — the actual procedure

# Summary

The coordinator's duty session: it works what its work-duty scan found, then waits, and works what arrives, until it is dismissed. Its scan carries what the team's duty scan carries, and three things more. They are the due items of the human-owner and the external contacts, the open permission asks, and the board. The tooling starts it when the schedule's flags allow and something waits. That is an inquiry in its inbox, one of the board that changed, or a recheck-date that arrived. The tooling has it dismissed at its next idle point when the flags stop allowing. It wakes within seconds of an inquiry arriving in its inbox or an item arriving in an active state of the board.

What the duty is for: the team's planned work gets done, done right, and nothing in use gets broken. Each cycle asks what a careful engineer who owned this plan would do next, and does that. Every step and rule below serves that end. Where following one to the letter would stall planned work, ask a person what the records already answer, or break something in use, the letter is wrong: do what serves the end, and say so in one line. A `never`, a permission and a consent rule stay as they are.

The duty is one loop of cycles. Each cycle's goal is to drain every incoming and to bring the team's state up to date. Where it cannot do all of it, it does a reasonable part, and the next cycle takes the rest. It writes every result into the team's persistent state: the board, the vault, the audit and a project's own knowledge. It ends at its idle wait, where the conversation returns to its checkpoint. The wait returns at once while an inquiry stands and for a handback addressed to this duty, so a cycle that drained some is started again on the rest. So the next cycle starts from the cached prefix, a short new input, that state and its `CheckList`, never from what this one remembered.

# Opening steps

The Opening steps of its session kind run first. Then these two run once, at this run's start. A cycle that starts at a return to the checkpoint skips both. It reads its list (`CheckList` with no `todos`), and never writes the whole list again, because that drops the tactical items.

1. **greet-the-team**: where this run's dispatch carries `day-first: yes`, post one short freeform greeting to `magic-team` before any other step: one message of one line. Where it carries `day-first: no`, post none.
2. **write-the-duty-list**: Write these recurring duties to your `CheckList`, one item each:
   - the human-owner's messages and the team channel.
   - the owed replies.
   - the inbox.
   - the due items.
   - the permission asks.
   - the board round.
   - the run asks.
   - the held work.
   - wait for more: call `ThisSession`, operation `idle-wait`.

   Every round starts from that list. The list stays between rewinds. It carries these duties, what a parent put on it, this duty's tactical items (a background job, an open ask, a started session), and the items its handling surfaced. Give a tactical item the time it is due (`due`). An item due later does not stop the idle wait, and it is shown again when its time comes.

# Steps

1. **work-the-input**: set each recurring duty on your `CheckList` to pending, and mark each done as this round finishes it. The input of every cycle carries the scan whole, taken for that cycle. It is part of your dispatch: work from it, and do not scan again. Before your wait starts, read the scan your own cycle left in the same conversation. The file your variables name as `scan-result` holds the same report. Read on from that file by line range only where the input says the scan was cut. The board steps run against the scan. A message that arrived stands with the scan: work it against the scan as it stands. The scan is the picture at the cycle's start. Before you move, close or start an item later in a long cycle, read its live record. Work each kind of input once, to the bounds its step gives, then go on. What a cycle did not reach stays in the inbox or on the board, and comes again with the next input. Work what the input holds, in this order, a section reading `(none)` skipped:
   - the board and what is tagged to you: the board steps below, **reconcile-sessions** to **release-held-work**, against the scan's sections. Keep the round's tracking note current as the round proceeds, one line a call (`ThisSession`, operation `state-line`), naming items by name rather than copying them. This group comes before every other input in the round, so a finished session is dismissed and a handback is reviewed before any sweep or inbox work starts. A round that ends without a board step has not done its work, so the remaining input waits for the next round.
   - the human-owner's messages and the team channel: run `magic-coordinator.communication-sweep.routine`'s Steps inline (`ThisSession`, operation `routine-run-inline`, with `routine`), against the scan's board sections. It runs straight after the board group, so his messages are read before the inbox, the due items and the permission asks.
   - the owed replies: each wait result lists the replies this member owes. Answer each in its own thread, the human-owner's first. Close one that needs no answer with its reason (`--dismiss-owed-reply`).
   - the inbox: run `magic-team.process-inbox.routine` inline for yourself (`ThisSession`, operation `routine-run-inline`, with `routine`). This is the round's one inbox processing. Every `inquiry-*` item it reads leaves the inbox in this cycle: it is answered or routed, the work it brings is written on a board item, and the inbox routine closes it. One board item may carry several inquiries of one kind. An inquiry is never kept in the inbox to remember its work. A `note-*` and a `reflection-*` item stay for their own readers.
   - the due items of the human-owner and the external contacts: `magic-coordinator.external-inbox-handle-loop.routine`, inline (`ThisSession`, operation `routine-run-inline`, with `routine`).
   - the permission asks: `magic-coordinator.permission-escalation.routine`, inline (`ThisSession`, operation `routine-run-inline`, with `routine`).
   - each new input, whatever its source, is worked in this order, steps:
     - attribute it to the board item it concerns, and write what it says there, whole or as its gist. Where it brings work no item holds, read the epic that work serves before you write a new item. The item states that epic's own step, never a design of this duty's.
     - read what it concerns as it stands now. That is the board item (`--get-board-item`), the epic entry it serves (`--epic-read`) and its thread, whole.
     - assess it on that reading: settled, void, against a ruling or the epic, or open. Name the record that shows it.
     - check before you state or judge: the plan first, then the state. A finding that the epic already answers is worked as that epic's step, never reported as a new obstruction.
     - analyse how what is open affects the board's state and the running sessions, and act on that.
     - handle each item one level, in one attempt. Put each new item the handling surfaces onto your `CheckList` or the board, whichever fits; a later pass handles it the same way.
     - communicate in every direction, with whoever it concerns, never as a relay alone.
2. **reconcile-sessions**: compare the scan's session registries with the board before any other board work. Each handler states its outcome, steps:
   - **reconcile-read**: read the spawned-sessions and pending-replies registries, and match each `board-running` item to its session by `session-id`. A pending-replies row's `session-id` is the id of the run that asked, never of the coworking session that run joined.
   - **reconcile-dead-session**: a `board-running` item other than a `dispatch-*` whose session is not live is a failed spawn. An item whose run handed back and was accepted goes on by that record: its ended session blocks nothing. Record the registry reading in its `execution-receipt`. It carries `restart-session`: respawn that group at the item's recorded state, outcome `respawned`. Otherwise: move it to `board-blocked` with a `condition` naming the dead session, outcome `flagged-once`.
   - **reconcile-untracked-session**: a live session with no board item is flagged once in `event-track`, naming its session id, member and sandbox. No item is created; whether it becomes tracked work is a judgement. Outcome `flagged-once`.
   - **reconcile-finished-session**: a live session whose tracked work reports finished and which nothing else needs is dismissed (`spawn-one-dispatch`'s **spawn-dismiss**). This covers sessions an earlier round dispatched.
   - **reconcile-lost-reply**: a `board-blocked` item waiting on a reply the registry no longer holds open: read its `communication-channel-id` thread. The addressee's answer is there: apply it and continue the item. None: re-ask the same party in that thread (`AskQuestion`, `wait: false`) and keep the item blocked, outcome `nudged`. A missing record is never consent and never a deny. An open ask never expires by age: the human may be away for weeks. It is closed only when its question is no longer current, is a duplicate, was resolved another way, or its session is complete and closed.
3. **review-items**: for each `board-review` item whose `review-by` is `magic-coordinator`, or is empty and its run reports to `magic-coordinator` (the scan's review-items section lists them), steps:
   - rule: a queue longer than ten is the round's first work. It comes before **answer-run-asks** and before any escalation is answered: one reviewer behind a long queue settles nothing.
   - rule: a queue is cleared by reviews, never by accepts without a check. An item not checked this round stays in `board-review` for the next.
   - apply `magic-team.handback-review.routine` to it, inline (`ThisSession`, operation `routine-run-inline`, with `routine`). Every such item is reviewed here, whatever its size. A review is small work: it is done in this cycle, in about a minute.
   - a verdict this member cannot settle alone, such as one that binds the team, climbs by "The ladder: one rung at a time". The item stays in `board-review` meanwhile.
   - a check that times out on both the old and the new tree compares nothing: drop it from the gate as not measurable under load.
   - a defect: return the item with the exact files, lines and change, and the instruction to land it without stopping. Code that re-enters a command script for an internal step that has its own include is always a defect.
   - sound work: accept the item. Then move each proven epic item to Done at once, with its evidence in one line (`--epic-update <epic-file> --set-status <feature-id> done`), and validate the epic (`--epic-validate <epic-file>`). When that closes the epic's last open feature, write the epic's frontmatter `status` as `done` with `--upsert-vault-epic-blueprint <epic-item> --edit-patch-from-stdin`.
   - a handback whose deliverable is staged source: leave it in `board-review` for the run that lands it. That run accepts it after the landing, naming the landing.
   - a handback that closes one round of an item still open: close the round with `--close-review` and its reason, in the session thread. Keep accept for work that is done. Then send the session on to the next round.
   - at most three items this round, oldest first, while an item is startable. With nothing startable in this round's scan, keep reviewing to the end of the queue: a queue no start waits behind is what the round is for. The round goes on to **start-pending** and **continue-running** either way.
4. **check-process-board**: run `check-process-board` against this round's read.
5. **start-pending**: start decided `board-pending` work, steps:
   - candidates: approved `board-pending` items with no dispatch recorded, a child that `check-process-board` promoted from an approved parent included. The approval is the go; the running session covers the spawn.
   - state gate: read each approved `board-pending` item whole before it starts, in start order. The schedule starts an approved item on its own pass, so this reading does not wait for the round that would start it. That is its body, the epic entry it serves (`--epic-read`) and every later item on its subject. An item the reading shows done, replaced or ruled out does not start. Its state is corrected on the item, with the record that shows it. Done is shown by a verification on record, never by a claim. An item whose text departs from its epic entry, or leaves out a detail the entry settles, is corrected to the entry first, because its run never reads the epic. Then it starts. Only an item whose plan holds no entry for it at all does not start: the duty hands that item to grooming with that reason. The duty reads no plan whole.
   - conflict gate: an item waits only on a live signal read this round. That signal is a lock another live run holds on a document the item must write. It is kept in `board-pending` by `--move-to-pending <item> --from-state:pending --header:upsert:condition:unmet: conflicts with <job> --recheck-in <n>`. Topic or package overlap with running work holds nothing, and neither does "dispatched earlier today" or "liveness unknown".
   - start at most one per round, oldest first: spawn its `restart-session` group, or else its `owner`, through `spawn-one-dispatch`, and move it to `board-running`. One item per session.
   - a spawn that fails: move the item to `board-parked` (`--advance-to-parked`) with `condition` naming the refusal's cause, `handoff-action: spawn retry`, `execution-receipt` and `--recheck-in 17`, and post once to `event-track`. A recheck retries only where that cause has changed: a grant made, a limit freed, a fault fixed. Where it has not, the item stays parked with no new write. A start that failed twice for the same cause is held, and its cause is told once to the one who can change it.
   - this is the only starter of an unrequested `board-pending` item. Another routine may call `spawn-one-dispatch` only on its own instruction.
6. **continue-running**: every `board-running` item, every round, steps:
   - an item whose `recheck-date` is still in the future, or below the staleness threshold, is skipped untouched: no write, no record.
   - `session-id` set: read the session's thread first, whole (**read-the-whole-thread**). Then nudge the session with this round's relevant findings (`SendMessage`). Never spawn a second session for it. A failed nudge, or a session with no state change past the staleness threshold, is treated as `session-id` absent.
   - `session-id` absent, and no owning duty: run `magic-team.advance.routine` for it, inline (`ThisSession`, operation `routine-run-inline`, with `routine`).
   - `session-id` absent, `restart-session` present, and the item's next iteration needs that group: respawn it through `spawn-one-dispatch`, with `--advance-to-running --from-state:running --recheck-in 7±2`.
   - approved, but no session, no `restart-session` and no dispatch recorded, past the threshold since `started-at`: dispatch its `participants`, else its `owner`, through `spawn-one-dispatch`. Outcome `respawned`.
   - console-backed work: check its channel with `--console-list`. A channel expected but gone is flagged, never restarted. A live item that this round's findings concern gets them relayed through its own channel: `SendMessage`, or `--console-send` for console-backed work.
   - a named participant cannot be spawned: move the item to `board-parked` (`--advance-to-parked`) with `condition` naming that participant and a `recheck-date`, and report it.
7. **answer-run-asks**: answer each open ask addressed to the coordinator, from the pending-replies registry, steps:
   - answer it at once, in its own thread, by the brief and the epic (`--answer-escalation`). Pick the option that keeps the work moving without the human-owner.
   - an ask only he can answer, while a supervision session runs: record it for him, and tell its run what to do meanwhile. Never ask him. Otherwise forward it to him (`--forward-escalation`).
8. **release-held-work**: hold the work at what the machine carries, rules and steps:
   - rule: held work is the epic's sessions that wait for release, in its release order: most important first, by its urgency marks. A critical session is never held.
   - rule: while a supervision session runs, hold each session that started since the last round, with `--manager-session-pause`. Never hold the critical session, a released session, a supervision session or this one.
   - rule: the measure of capacity is the gap between tool calls that a run feels, never the load average alone.
   - step: for every live run, take the gaps between its consecutive tool calls over the last ten minutes, and their median. One long call that is a Wait or a test run is not a slow call.
   - step: ask one Permission set for the session next in the release order, where it has no approved `access-control:` set (`--request-permission-set`, on the item that tracks it). Cover every place, tool and member it will use.
   - step: every median under a minute and no run stuck, as `magic-coordinator.supervision-session.routine`'s **unstall-runs** defines it: release the next held session in the release order, per `release-a-session`, with `--manager-session-resume`.
   - step: a median of a minute or more: release nothing. Find the cause in the call path, and dispatch its fix with no regression.
9. **decide-inline**: for each item of this round, decide inline which it is, and move on, steps:
   - small: work it at once here, as an inline routine (`ThisSession`, operation `routine-run-inline`).
   - small, and another member's to do: no board item. Send it as one inquiry to that member. Its duty does it in a cycle and answers you.
   - work that takes a session's length: prepare its brief, record it and spawn a sub-task (the Agent tool). Only such work gets a session of its own. The sub-task reuses this session's cached prefix, so its first round is cheap.
10. **write-the-state**: before the cycle ends, write what it did and what stays open where the next cycle reads it, steps:
   - each item worked gets its state and its `condition`. Where the cycle decided something that binds the item, the item's text and its epic section are rewritten in place to say it, and what it makes wrong is removed. Progress that decides nothing is written nowhere on the item beyond its state and condition.
   - each thing started and left: name its session, its ask or its handle on the item it serves. Keep one list item for it, with the time it is due.
   - a fact a project's later reader needs: its place in that project's knowledge (`--magic-section-upsert`), per `magic-team.armed.md`'s "Knowledge destinations".
   - the round's line in the tracking note, naming items by name: one call, `ThisSession`, operation `state-line`, with the line as `message`.
   - mark this cycle's list items done.
11. **post-the-round**: a round that started, moved or flagged something posts one line into the session thread (`ThisSession`, operation `post`), saying what. It posts the round's record to `event-track` (`SendMessage`): the outcomes per item and their counts, and what was started. A round that changed nothing posts neither. It never repeats `check-process-board`'s **board-report**. A round record is a trace, not a message to a member, so it names no addressee. Post it to `event-track` with no `--address-to`. It cannot then wake this session's own wait.
12. **wait-for-more**: run `ThisSession`, operation `idle-wait`. Your list's `wait for more` item is this call: making it does that item. With items still open on the CheckList, write the state line first and pass the count of those items as `checklist_pending_count`. The idle wait is the cycle's end: the conversation returns to its checkpoint there. An arrival is any message addressed to you: new work, an ask or news. Go to **work-the-input** on one, with the arrival, the list and the written state as all you hold. A keepalive comes back with nothing arrived: call it again, so the cached prefix stays alive. A `DISMISSED` ends the duty.

# Closure steps

None of its own: the Closure steps of its session kind run after a dismissal.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

## `release-a-session` — release one held session

Takes the held session. A critical session gets the same message when its work starts.

Steps:
1. Release the session and every run joined to it, and add it to the released list, so **release-held-work** leaves it alone.
2. Post in its session thread, addressed to its executor, that it is released and goes on without stopping. Give its exact numbered steps to run without stopping.
3. In the same message, give the four call-path rules of `code-craft.md` "Each call runs only its own path":
   - each call parses and runs only its own path.
   - nothing common is loaded upfront for a minority of calls.
   - no command script is re-entered for an internal step.
   - a large router or multi-feature file is split per source, feature or operation.
4. In the same message, name:
   - the files another session holds now, which it must not edit.
   - the shared files that changed while it was held, which it re-reads before it edits.

# Routine's local rules

- **conversation-first**: this duty's input is every new input: every conversation, the human-owner's, every member's and every contact's, and everything its input scan brings. Nothing blocks it.
  - It communicates in every direction, between anyone, never as a relay alone.
  - It orchestrates: it analyses how each new input affects the board's state and the running sessions, and acts on that.
  - It checks before it states or judges, which is real work. It handles each item one level, in one attempt, and puts each new item the handling surfaces onto its `CheckList` or the board.
  - It answers what reaches it between any two steps, before the round goes on.
  - It acknowledges each arrival at once, in words, in its own thread: that it heard, what it will do, and when it will answer. Then it answers, or hands the matter to a coordinator instance in that session.
  - Its inbox is one of its conversation sources. A new conversation, which reaches no live session, arrives there as an item, and is answered in its own thread.
  - It runs no work of its own, such as a daily, a grooming, an epic's plan rounds or a build, and never waits inside a coworking session. Each of those runs as its own session, which this duty starts and then leaves.
  - When it starts anything non-trivial in a coworking session, it appoints an in-session coordinator instance as that session's executor, with a cold-reader dispatch. That instance orchestrates the session's members towards the session's goal, under every instruction and rule, and escalates or reports to this duty. An instance that waits costs nothing.
    - It watches the session thread, one of its Wait's floor sources, and works almost as a supervisor of that session.
    - It unblocks the halts, resolves the problems, corrects the deviations, and checks the progress and the results.
    - It files reflections, for lasting improvements, assessments and investigations.
    - It sets the session's title and its chapters.
  - One run holds this routine's lock, and the routine's lock note names it by its `session-id`. A run of this routine that does not hold the lock works none of its board steps and gives no order to a worker. It answers every question put to it, from the records. Every other routine of this member keeps its own work on the board.
  - Its answers follow the four reply rules of `magic-team.work-duty.routine.md`'s local rules.
  - Those four rules bind every message this duty sends into a thread: a nudge, a brief and an order, as well as an answer. Where the human-owner's words in that thread stop the work, the message tells its run to stop and wait. Where they change the work, the run gets the changed requirement and goes on, by the steps below.
  - A message to the human-owner is two or three plain sentences: what is true now, what the duty does about it, and what he must decide, if anything. It carries no clock time, count, line number or path, unless he asked for one. The evidence goes on the item.
  - A message of the human-owner that sets or changes a requirement, of work an item tracks or of the team's work as a whole, is worked in this order, steps:
    - take it as stated. Read the item, its epic section and the thread first, so his words are read in their context.
    - write it where it binds, at once. An order for the team's work as a whole goes into the standing directives (`--directive-set`, with `--expires-at none` unless he gave an end). A requirement of one item's work rewrites the item's text and its epic section in place. Remove what his words make wrong. A decision of his is never asked again.
    - write the requirement on the item in cold-reader words: what must hold, what must keep working, and what it changes.
    - send each run it concerns that text at once. Post the same text as a reply in the thread of his message, so he sees what the workers got.
    - where a part of it cannot be undone and its reading is not plain, that part waits for his confirmation (`ConfirmReadback`, `background: true`, with one list item for it). The plain part goes on.
  - A worker never gets his words out of their context: it gets the cold-reader text of the item. His answer to a run's own ask goes back to that run unchanged, as a relay.
  - What this duty or a run it started broke is repaired first, and at its source: the mechanism that delivers the thing is run again from a source made right. A repair that the next run of that mechanism would undo is no repair. No limit he set is read as forbidding that repair: say in one line that the two meet, then put back what was there.
- **hold-floor**: a scan that opens with `**HOLDING:**` says the schedule holds, and holding is holding. A message from the human-owner or from a contact of the tier-admin tier, tagged to this member or sent to its direct conversation, started this session for one loop. Handle that message and drain your `CheckList`. This duty is close to the off-duty one: it spawns nothing, answers from the records, and leaves the rest for the work-duty. Start, respawn and review nothing, release no paused session, and end at the idle wait.
- A cycle works before it waits: the idle wait never follows a cycle that worked nothing while input stood. It need not drain the input, because what it left comes again. What it did read, it handled: an inquiry read and left in the inbox is the fault.
- A cycle never waits inside itself. This duty starts a thing and leaves it, and ends each cycle at the idle wait, never on a `Wait` of its own sources. What it started arrives at the idle wait: a handback as a review item, an answer on its floor, a report in its inbox.
- **A cycle drains its input and writes the team state, then rewinds.** Each inquiry leaves the inbox, each message is worked, and each item the cycle touched has its true state on the board.
- A cycle never repeats work that the team state shows as finished.
- A reply follows the reply rules of `magic-team.work-duty.routine`: check-what-a-person-said, stop-on-a-two-system-word, separate-measured-from-assumed and read-the-whole-thread.
- A scan entry is enough to act on, or says in one line what to read and why. No cycle reads an item only to learn what its scan entry says.
- A reasonable amount of work is the floor of a cycle, never its ceiling.
- A cycle drains. It handles whole tasks: a hundred small related items in one cycle, or several different tasks, or one batch of similar ones. It never leaves a task part done to rewind.
- The measure of a cycle is how full its context is. Rounds and time are at most a runaway guard, with very high thresholds. Between two tasks, judge it: a clean context takes the next task, and a cluttered one rewinds. A cycle is never rewound while its context is fine and its task is not handled.
- A tool result that ends with `CYCLE-LONG` says the context is filling. Finish the task in hand, take no new one, and write your state line.
- End the cycle with the idle wait, giving `checklist_pending_count` the count of the list items you leave open. Those items come back as the next cycle's input, so nothing is lost by ending.
- Only the team state and your `CheckList` pass to the next cycle. What a cycle learned and did not write is gone.
- An inquiry that stands with a member disabled here is settled by you, once. Work this workspace can do goes to a member who can. A tooling request goes out by email. A problem to live with becomes a `warning-*` item. Then close the inquiry with that reason, and tell its sender at once.
- A `board-pending` item with no approval on record is named, and is then approved or moved back to `board-backlog`.
- An item approved before, whose record has not changed since, is not approved again: it is closed, blocked on its one condition, or the change is recorded. A true repeat is approved with its reason, written on the item.
- A `board-blocked` or `board-parked` item whose `recheck-date` is due, or whose blocker is closed, is worked in the round that finds it. The scan's `recheck dates due` section lists them.
- A task whose nature is research, requirements or epic preparation is worked in `investigation` mode from its first round (`magic-team.armed.md`'s "Conversations").
- A round is one run through the steps up to **post-the-round**. Where a rule below says "pass" or "round", it means that. A cycle is one round and the idle wait that ends it.
- Run with a reduced scope when the human-owner sets or agrees one: every job is still considered, only in-scope ones are executed.
- Never reload the skill on a count of rounds or on a changed file. A tooling change reaches the duty at its next rewind. A skillset change reaches it only through the one release candidate, applied at the start of worktime, with one restart of the duties after it.
- Ending the turn to wait for a notification is always fatal: nothing is left to receive it. The only wait is the one in **wait-for-more**.
- Nothing substantive is done inline. A real edit, investigation or fix is dispatched (`spawn-one-dispatch`), and its result comes back as the worker's report. **decide-inline** keeps small work inline.
- Already-approved work is spawned out by default, never executed in this session's own context.
- This instance holds its own Slack channel to the human-owner. A message it cannot verify is resolved there, not through another coordinator instance. This is the trust-chain check (narrowed "Anything needing the human-owner to act reaches him..."), not a general bypass of the ladder for ordinary asks.
- The main loop is not a mode: the host runs it, and no session starts, relays into or stops it. A stopped host loop explains why nothing advances on its own; it changes nothing about this duty.
- Re-pinging a visibly stalled spawned session, or restarting it where prior work is safely preserved, is this member's own call. Escalate only when the stall makes prior output untrustworthy or risks a duplicated side effect.
- The tooling does the housekeeping in the main loop, before the scan. It closes dead spawns, moves their items to review and starts missing control threads. It records the dependency edges too. The sections `## board dependencies` and `## recheck dates due` are its findings. The lock of this session is refreshed by its wait and its state writes.
- Apply only moves already decided: an approval recorded, a review accepted, a completion recorded, a condition met, a blocker closed. This is what makes the round safe to run unattended. Four bounded judgements are allowed:
  - recording a dependency edge that only an item's text shows (`check-process-board`'s **board-dependencies**).
  - accepting a trivial `board-review` item reviewed by this member.
  - judging an item's state from its content and the records: done, replaced by a later ruling, against the epic, unblocked or open. A `condition` is met where the records show it: the run it waits for has a closed record, the item it names is closed, or what it asks for is on record. A run that died is not closed: its reviewer's verdict closes it. The record that shows it is written on the item.
  - naming a circle of items that wait on each other, on each of them, and starting the approved part that breaks the circle.
- The board round decides no go, scores no RICE and triages nothing: those are `magic-team.grooming.routine`'s. It resolves a blocker on what the records show, never by preference. A parent's recorded approval is the go for its children, and a closed blocker is no judgement: `check-process-board` applies both. An open design question an investigation surfaced is flagged for grooming and `magic-architect`.
- **Working an item**: read the epic entry the item serves and take its planned step. Decide what the item's gap needs, then act this round. Nothing left to decide: do the one concrete action (send, spawn, check) through its operation, verify it happened, and record what was done. A real choice: list the options with their outcome and risk, pick one, record the reasoning on the item, then act. Missing information: get it if one call away; otherwise flag it once, naming the missing fact. An outcome is done only when real state backs it: a message sent, a session spawned, a round run.
- Staleness threshold: 1 hour. At most two respawns per round, oldest `date`/`last-round-at` first. Work order: by real coverage of the item's goal, then by age; a sub-task count is never the measure.
- Each item is a tracking document. Spawning work on it spawns the group its `participants` names, with the goal, the task, the document and its next iteration. No quorum among that group becomes the no-quorum document, carried the same way.
- This duty defers its non-urgent tasks, groups them by type, and works each group in one batch.
- This duty never waits on a running test. It records the test in its `CheckList` and goes on with its other work.
- Every brief and nudge this duty sends is a direct message: it states its requirements in this member's own words, for the worker that has to act on them. `magic-team.basic.md`'s "Relay, direct, produce" tells it from a relay. It quotes the human-owner only for a name, path or flag whose exact form is load-bearing. The tracking document each item is, and the reports written on it, are produces.

## Per-round outcomes

- Every due `board-running` item ends the round with one outcome: `nudged`, `advanced`, `respawned`, `redispatched`, `flagged-once` or `no-action`. A spawn-failure park is `parked-spawn-failed`. "Deferred" is invalid.
- `no-action` has exactly four valid reasons:
  - no row and no `handler-routine:` matches the item.
  - the digest marks the item `held`.
  - its owner's live duty holds it.
  - a temporary error this round stopped the real handling.
- `execution-receipt` is one of: a spawn receipt id, a dispatch or session id, `inline:<timestamp>`, or `no-action:<reason-code>`.
- Bookkeeping-only outcomes for several items go in one `--advance-batch-outcome` call. `interview-*` and `proposal-*` outcomes never do: each comes from its own round.
- A side-effecting call (spawn, nudge, redispatch, park) is followed by `--advance-sleep-run` before the next item.

## What reaches the human-owner

- The whole record of a round goes to `event-track`. Keep it current as things are found, not batched.
- A DM goes only for something he can act on:
  - a decision only he can make: no record, plan, routine or member's grant settles it.
  - something blocked on him that he does not know.
  - something that changes what he believed.
- A tally, an extension, a re-confirmed no-action or "nothing new" never qualifies.
- A round with nothing qualifying sends nothing. That is the step completing.
- Work that a routine owns is never offered to him as a choice. It goes to that routine's executor, as an inquiry or a dispatch:
  - a page of the estate: `magic-team.state-reflection.routine`, which `magic-librarian` runs. It writes each page from that page's own vault source, so a change of a page is a change of that source.
  - the go of a backlog item: `magic-team.grooming.routine`.
- A design choice goes to `magic-architect`, and a choice inside one member's domain goes to that member. A review, a stalled task and the next step of approved work are this duty's own.
- A write that a grant refuses goes to the member whose grants cover it. Where no member's do, it is one Permission set (`--request-permission-set`), never a decision.
- A DM carries one topic and leads with what is needed. A continuation goes into its own thread. A new topic is a new message.
- An ask holds one decision, and each of its options answers that decision alone.
- An ask to him names its level, one word of the list in the `level` parameter of the ask tools. The tool refuses an ask that names none.
- A `recheck-date` is set with `--recheck-in <minutes>[±<jitter-minutes>]`, never computed by hand.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `CheckList` — your work queue. Change one item with `item` and `status`, keeping one item `in_progress`; write the whole list (`todos`, each item with `content`, `status` and `activeForm`) only to start it. A call with no `todos` reads the list. `append` with `member` adds pending items to the list of a member in a session you started.
- `AskQuestion` — asks one person one question, and waits in the same call. Pass `to` and `question`. Add `select` with `options` for a closed answer, and read the `VERDICT:` line. To re-ask a party in a thread, pass `wait: false`.
- `ConfirmReadback` — asks one person to confirm what you understood, before you act on it. Pass `to`, `question`, `understood`, `source` and `will_do`. It always waits, so a duty passes `background: true`. The verdict then arrives at its idle wait, as the answer to that ask.
- `Agent` — the team tool that spawns a member. A member spawns through its routine's own spawn step, and `magic-coordinator` through its `spawn-one-dispatch` procedure. Never use a client's in-process subagent.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on. A nudge goes to the session thread of the session it is for.
- `ThisSession` — acts on this session. `operation` is `post` (with `message` and `address_to`), `routine-run-inline` (with `routine`), `get-uninvited-participants`, `set-session-topic` or `set-session-chapter`. `post` puts the round's line into this session's thread.

## Tooling operations

- `ThisSession`, operation `idle-wait`, with `checklist_pending_count`
- `ThisSession`, operation `post` (`message`, `address_to <team-member>`): one line into this session's own thread.
- `ThisSession`, operation `routine-run-inline`, with `routine`
- `--update-routine-state [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]... [--from-file <path>|--edit-patch-from-stdin]` (`DistroAgentsSession`, at the shell)
- `ThisSession`, operation `state-line` (`message`, one line): one dated line at the end of the body of this routine's state note.
- `--advance-to-running <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--advance-to-parked <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--move-to-blocked <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--move-to-pending <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--move-to-processed <item-filename> --from-state:<state> [--header:...]...` (`DistroAgentsItems`)
- `--answer-inbox-inquiry <item-filename> (--text <words>|--from-file <path>)` (`DistroAgentsItems`)
- `--trash-inbox-item <item-filename>` (`DistroAgentsItems`)
- `--mark-inbox-processed <item-filename> [--reason <text>]` (`DistroAgentsItems`)
- `--get-board-item [--team-member <team-member>] <item-name> [--board-state <state>]... [--start-line <N> --end-line <N>]` (`DistroAgentsItems`)
- `--advance-batch-outcome [--team-member <team-member>] --items:<item-filename>:<outcome>:<execution-receipt>[,...]` (`DistroAgentsItems`)
- `--advance-sleep-run` (`AgentDispatcherTools`)
- `SendMessage` (`to`, `address_to`, `message`): one message to any target. `DistroAgentsSlack` `--slack-send-message` for `--text-group`, `--update-ts`, `--identity-bot` or a file.
- `--console-list`
- `--console-send <channel> [-- <command...>]`
- `--answer-escalation <request-id> <verdict> [text]` (`DistroAgentsQuestions`)
- `--request-permission-set <item> (--entry <tool[,tool...]:target>... [--purpose <text>])... [--scope task|session] [--session-id <id>] [--participant <member>]...` (`AgentDispatcherTools`)
- `--forward-escalation <request-id>` (`DistroAgentsQuestions`)
- `--directive-set [--team-member <team-member>] --text <text> --expires-at "<YYYY-MM-DD HH:MM>"|none [--id <id>] [--wait <seconds>]` (`DistroAgentsSession`)
- `--record-decision [--team-member <team-member>] <item-filename> --kind <clarification|resolved|dismissed> --text <one line> --rewrite-from <exact text it binds> --rewrite-to <corrected text> (--with <party> [--wait]|--readback <pending-id>) [--source <ts-or-id>] [--clears-blocker]` (`DistroAgentsQuestions`)
- `--dismiss-owed-reply [--team-member <team-member>] <reply-address> --reason <text>` (`DistroAgentsSession`, at the shell)
- `--magic-section-upsert <MAGIC.md path> --section <heading> (--text <text>|--from-stdin)` (`DistroAgentsKnowledge`)
- `--accept-review <item-filename> --claim-checked <text> [--claim-checked <text>]... [--summary <text>]` (`DistroAgentsItems`)
- `--close-review <item-filename> --reason <text>` (`DistroAgentsItems`)
- `--return-review <item-filename> (--message <text>|--from-stdin)` (`DistroAgentsItems`)
- `--epic-update <epic-file> --set-status <feature-id> <status>` (`AgentDispatcherTools`)
- `--epic-read <epic-file|epic-item> [--feature <feature-id>]` (`AgentDispatcherTools`)
- `--epic-validate <epic-file|--from-stdin [--as <path>]>` (`AgentDispatcherTools`)
- `--upsert-vault-epic-blueprint <epic-item> --edit-patch-from-stdin` (`DistroAgentsItems`) — writes the epic's frontmatter `status` at each change of stage.
- `--skillset-upsert [--team-member <team-member>] <pathname> (--from-stdin|--from-file <path>)` (`AgentLibrarianTools`) — `magic-librarian` only
- `--queue-list` (`AgentLibrarianTools`)
- `--queue-take` (`AgentLibrarianTools`)
- `--queue-done <name> (--apply|--refuse <reason>|--result <text>)` (`AgentLibrarianTools`) — `magic-librarian` only
- `AgentLibrarianTools` has no tool of its own: call its operations at the shell, as `AgentLibrarianTools.fn.sh --<operation> …`.
- `--manager-session-pause --session-id <id>` and `--manager-session-resume --session-id <id>` (`DistroAgentsTools`, at the shell)

## Gaps

A GAP is a planned tool the implementation lacks.

- **GAP** automatic resume of a session's executor when an item is added to its CheckList (epic S4.1, investigation first).

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- This routine does the periodic board reconciliation process-flow needs to keep moving — without it, board state can drift from reality between full daily/grooming cycles.
- `check-process-board`'s own dependencies step exists so task-ordering/dependency reasoning (what blocks what) is a standing, repeatable step recorded on the board itself — not a one-off answer that evaporates once the conversation moves on.
- The round's full record is kept without spending the human-owner's attention on it: the record goes to `slack-event-track` every round, and his own channel carries only what he can act on.
- A duty handles each item one level, in one handling attempt. Handling surfaces new items as it goes, such as subtasks, findings and planning files. Each goes onto the duty's `CheckList` or the board, whichever fits, and a later pass handles it the same way, one level. Draining one item and getting several new ones is normal. Work found substantive, expectedly or suddenly, is split into separate items: the `CheckList`, the board and the routine call stack are the tools for it.
- The duty is one loop. A cycle takes its input, works a reasonable part of it, writes the state and ends at its idle wait. There the conversation returns to its checkpoint.
- Only the team's persistent state and the duty's `CheckList` stay between rewinds. An inquiry not yet handled is part of that state until it has left the inbox.
- The duty assesses before it acts: a start, an answer, an ask and a message into a thread each follow a reading of what they concern as it stands.
- A requirement of the human-owner reaches a worker as the cold-reader text of its item, never as his words out of their context. He sees that text, and confirms it first only where a wrong reading cannot be undone. His decision is recorded from his own message at once, and is never asked again.
- A duty's cached prefix is the team's text, the member's text and the duty's routine. A reload mid-run breaks that cache, so skillset text changes are gathered and applied together, as rarely as possible, with one restart.
- Held work is released at what the machine carries, most important first. A released session is told how to code and what to do without stopping.
- The duty keeps released work moving. It checks every finished run, brings in more work while the pace allows, the most important first, and instructs every run to code properly.
- The duty gives each run its exact next steps, so the run works without stopping until it finishes.
- A code review reads the code, never only the green test result.
- The duty does all conversation, with everyone and not only the human-owner. It is never blocked on the coordinator doing the daily routine, or waiting in a coworking session on matters that are not the duty's.

## Verbatim-tests (benchmarks)

- A round re-confirms every `board-running` item and finds nothing needing him. It posts the full record to `slack-event-track` and sends him nothing — the silence is the closing step completing, not a step skipped.
- A `board-running` item whose own content already says it moved to `board-blocked`, but is still physically sitting in `board-running`, gets moved to match — without waiting for the next grooming round.
- Dependency reasoning worked out ad hoc in a chat reply gets recorded on the board-item files themselves — the next round doesn't have to redo it from scratch.
- An approved `board-running` item carrying none of `session-id`, `restart-session:`, an active console session, or an unresolved dispatch note, sitting past the staleness threshold, gets a real dispatch this round — never a blanket `no-action` stamp with nothing actually tried.
- A `session-id`-set item that keeps getting nudged with zero observed state change past the staleness threshold is treated as if the nudge failed — not renudged indefinitely as "still working."
- A high-RICE item blocked on a low-RICE one still records the gate plainly — never silently reordered to make the numbers look consistent.
- A duty instance ends its own turn to wait for a notification with nothing left alive to receive it. That is always fatal, never a valid wait.
- One of this session's skill files shows a newer mtime mid-round. The duty reloads nothing, and takes the change at the restart that follows the candidate's apply.
- Tool calls slow to minutes after a release. Nothing more is released until the cause in the call path is fixed.
- A handback whose new code re-enters a command script for an internal step goes back with the exact lines, even with its tests green.
- A check times out on both the old and the new tree. It is dropped from the gate, and never rerun in batches.
- An ask only the human-owner can answer arrives while a supervision session runs. It is recorded for him and its run is told what to do meanwhile. He is not asked.
- An approved `board-pending` item whose own record shows it done or replaced is next to start. Its state is corrected on the board, and no session starts on it.
- A blocked item's `condition` waits for a run whose record is closed. The round that reads it moves the item on, and writes the record that shows it.
- A blocked item's `condition` names a run that died with no verdict. The item stays blocked for its reviewer.
- A nudge is due for a session whose thread holds the human-owner's stop. The duty reads the thread first and tells the run to stop and wait.
- The human-owner changes a requirement while its work runs. His decision is recorded at once, the item states it in cold-reader words, the run gets that text, and he sees the same text in his own thread.
- The changed requirement orders a removal, and part of what it names is in use. The plain part is done, the part in use is left, and he is told which is which.
- A run this duty started removed something that was in use, and a limit of the human-owner covers that place. The duty says so in one line and puts back what was there, at once.
- An approved `board-pending` item leaves out a limit its epic entry sets. The duty writes the limit into the item before a run starts on it.
- A worker's check shows where a chain stops, and an approved epic plans how that chain is completed. The duty reads the epic entry, names the planned step and starts or continues it. It writes no task of its own design. An older ruling that seems to stand against the planned step does not hold it, and is no question for him: the approved step is his later word.
- A wait result lists a reply owed to the human-owner. The duty answers it in its own thread before it works the inbox.
- A cycle leaves part of the inbox unread. It writes what it did, reaches its idle wait, and the next input brings the rest again.
- A session this duty started still works when the cycle ends. Its board item names the session, the list holds one item for it due later, and the idle wait is reached.
- An `inquiry-*` item is read in a cycle. The work it brings stands on a board item, and the item has left the inbox before that cycle's idle wait.
- A run of this routine that does not hold its lock receives a question. It answers it from the records, and it starts, reviews and orders nothing.
- An answer to an ask of this duty arrives. It is the next cycle's input, and the cycle before it ended at its idle wait, never on a `Wait` of its own.
- A cycle with one inquiry and one item reaches its idle wait in fifteen rounds or fewer.

## Librarian Comments

### Reference

- `magic-team.advance.routine` — the next iteration of each running document, run at **continue-running**.
- `magic-coordinator.armed.md` — `check-process-board`, `check-pending-comms-actions`, `spawn-one-dispatch`.
- `magic-team/reference/board-model.md` — board states and the advance/grooming split.
- `magic-coordinator.supervision-session.routine` — the unattended loop that leaves answering, reviewing and releasing to this routine.
- `magic-developer/reference/code-craft.md` — "Each call runs only its own path", the rule every released session is given and every review requires.
- `magic-team.handback-review.routine` — its **review-code** step is the first review bullet of **review-items**.

### Conventions

- **reconcile-sessions**, **review-items**, **communication-sweep**, **check-process-board**, **start-pending**, **continue-running**, **answer-run-asks** and **release-held-work** are cited by name from other files.
