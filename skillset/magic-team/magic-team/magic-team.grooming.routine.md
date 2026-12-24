---
type: routine
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
invitees: magic-librarian, magic-architect
reports-to: none
requires-session-kind: coworking
runs-at: workdays 09:00
runs-after: magic-librarian.morning-review
routine-lock-document: inbox:magic-coordinator:note-20260809T154332Z-grooming-state-and-lock.md
input-scan-def: grooming
review-by: inherit
deliverables: a state decision on every open item reviewed: triage, promotion, unblocking, recall or score
---
# magic-team.grooming.routine — the actual procedure

## Contents

- Summary
  - Goals
  - Scope
- Opening steps
- Steps
- Closure steps
- Routine's local procedures
  - `rice-scoring` — the four-dimension scoring model
  - `check-backlog-promote` — whether a `board-backlog` item advances
  - `check-reassess` — whether an active item returns to `board-backlog`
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

`magic-team.grooming.routine` reviews, triages, scores and reprioritises the team's open backlog.

## Goals

- Ask of every open item: still worth doing, owned by the right member, sequenced correctly? A daily roll call reports items; grooming re-examines them.
- Make the board's state decisions: triage, backlog promotion, unblocking, recall to backlog, scoring. The coordinator's board round (`magic-coordinator.work-duty.routine`) only applies moves already decided.

## Scope

- Does:
  - Per-item triage of the board and of `magic-coordinator`'s inbox, bounded RICE scoring, active pursuit of `board-blocked` items, rechecks of parked and retained items.
  - Runs once per workday, by its autorun (`runs-at:` with `runs-after:`: after `magic-librarian.morning-review.routine` completed that day), or on request.
- Doesn't:
  - Daily status reporting (`magic-coordinator.daily.routine`).
  - Start work: nothing it writes lands in `board-running` except an `approval-*`.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **invite-participants**: invite `magic-librarian` and `magic-architect` per `magic-team.coworking.routine`'s **invite-participants-visibly**.
2. **gather-the-backlog**: open with what changed since the last pass and today's top priority, steps:
   - read the open board and `magic-coordinator`'s inbox from this run's input scan result (`input/input-scan.md`). Its `state-and-lock` note is this pass's tracking document. Keep it current with `--update-routine-state`, referencing items by name rather than copying them. Hold the lock with `--grooming-lock-refresh` during a long pass. The note stands alone: the goal of the pass, why it runs, its scope, the current state, the next step, the decisions taken and the open points, as plain present-tense statements, so the next pass continues from it alone.
   - run `magic-team.process-inbox.routine` inline for yourself (`ThisSession`, operation `routine-run-inline`, with `routine`), so fresh inbox items are triaged with the backlog.
   - refresh the `roster-note` with `--roster-upsert` where a member's `SKILL.md` description drifted from it.
   - check Trello board coverage.
   - check Google Drive and Sheets for files modified since the last grooming, with `--google-file-find`.
   - add the approved items needing the human-owner's own hands (app configuration, scope grants) to the open human-action batch item, creating one if none is open. Send the batch to him with `SendMessage` during this pass: at **review-with-the-user** if he is live, else once this step ends.
3. **build-product-map**: run `--product-map`, and name each product that has no record, no card and no contact. Write nothing.
4. **triage-per-item**: give every open item, old or new, one recorded triage verb or an explicit skip reason. Time-box each item. Steps:
   - **product-conditions**: read the start and park conditions of each item's products from the map. Set `condition` and `recheck-date` from them. The coordinator writes both.
   - decide each item by this tree, first match wins:
     - duplicate of another open item → **Merge**.
     - depends on something external that has not happened → **Block**.
     - blocked, and its blocker cleared → **Unblock**.
     - done, void, superseded or called off, as the thing or a ruling shows → **Drop**. A doubt about its worth goes to its owner, and age alone drops nothing.
     - too big for one work session → **Split**.
     - owned by the wrong member → **Reassign**.
     - otherwise → **Refine**: change at least one of description, size, order or `recheck-date`. A `recheck-date` only beside an `unmet` condition. An item already on the board that one member can finish in a few minutes gets `handler-routine: magic-team.inline.routine.md`, with the reason in its decisions.
   - apply the verb, each one call:
     - **Refine**, **Reassign**: same-state `--grooming-to-<state>` with `--from-state:` that state.
     - **Defer**: `--grooming-to-parked`.
     - **Block**: `--grooming-to-blocked`, with `condition: unmet: <what it waits for>` and `recheck-date`.
     - **Unblock**: `--grooming-to-pending` for an approved item, `--grooming-to-backlog` for one never approved. In the same call, rewrite `condition:` as `met: <date-time>: <what settled it>` or `none: <why>`, never as other prose, and set no `recheck-date` (`reference/board-model.md`, "`condition` and `recheck-date`").
     - **Split**: create each child with `--grooming-create-backlog`, `spawned-by` the parent; move the parent to `board-blocked`, `blocked-by` the children. A child needing several members' judgement carries `restart-session:` with them.
     - **Drop**: `--grooming-to-archived`, or remove an item that never had substance.
     - **Merge**: fold the duplicate's new information into the survivor (`supersedes`), and close the duplicate to `board-processed` (`superseded-by`). Settled information is applied into the survivor's content; in-flight information is added as a dated note. Merge only when sure it is the same ask; in doubt, keep both.
   - triage each inbox item, after a cheap duplicate look across the inbox, `board-backlog`, `board-pending` and `board-running`:
     - **Promoted** → a new board item in `board-backlog` (`--grooming-create-backlog`). Where the group already holds the go, create it in `board-pending` (`--grooming-create-pending`) with `approved-by`/`approved-at`.
     - **Needs the human-owner's go** → the item in `board-blocked` (`--grooming-create-blocked`) and an `approval-*` in `board-running` (`--grooming-create-running`); the item names the approval in its `blocked-by`.
     - **Denied** → a `board-processed` record with the resolution (`--grooming-create-processed`), and a reply to the asker. An auto-reject cites its rule.
     - **Not yet ready** → stays in the inbox.
     - **Ignored** → nothing on the board.
     - every handled inbox item is closed per `magic-team.process-inbox.routine`.
   - a promoted item tracing to one Slack message carries `communication-channel-id: slack:<channel>:<thread root ts>` on its create call. Every move carries the field unchanged.
   - an item whose type has a `resume-review` (`interview-*` → `magic-team.interview.routine`; the list grows as more types define one) gets it run before its triage.
   - a cross-member hand-off this step creates gets `magic-team.process-inbox.routine`'s **reply-on-cross-member-handoff**.
   - run `check-backlog-promote` over `board-backlog`, and `check-reassess` over `board-pending`, `board-parked`, `board-blocked` and `board-running`.
   - adjudicate closed spawn records left in `board-pending`:
     - `status: dispatch-succeeded` → `board-processed`.
     - `status: dispatch-failed` with `tracks:` → close it to `board-processed` with the reason; to retry, return the tracked item to `board-pending` with what the retry needs.
     - `status: dispatch-failed`, no `tracks:` → close it to `board-processed` with the failure. Its work may be dispatched anew by judgement.
   - apply `magic-team.handback-review.routine` inline (`ThisSession`, operation `routine-run-inline`, with `routine`) to each item the scan's `## review items addressed to grooming.routine` section lists. The group acts as this item's parent for review, per "The ladder: one rung at a time".
   - recheck `board-running` items, steps:
     - a claimed completion gets a `magic-tester` testing round, in place.
     - testing clean → `board-processed`; clean but needing the human-owner's sign-off → `board-blocked`.
     - testing raised concerns → an investigation item `spawned-by` the parent: `board-pending` if ready to run, `board-backlog` if it needs more assessment. The parent stays running, or moves to `board-blocked` when the escalation is an external stall.
     - a stalled item → `board-blocked`.
   - recheck every `board-blocked` item, with a real attempt each pass:
     - **Escalate** — push for resolution now; it stays blocked meanwhile.
     - **Stays blocked** — only with something actually tried this pass. The item's line names what was tried and what came of it. A line that says only that the item stays blocked is the token action, and it is not written. A `blocked-by` whose live record is closed, or whose run ended with an accepted handback, is cleared.
     - **Becomes parked** — active pursuit is no longer worth it: `--grooming-to-parked`.
     - **Unblocks** — its blocker cleared or dropped: `--grooming-to-pending`. An approved `approval-*` just moves to `board-processed`; the move unblocks what it gated.
     - **Archived** — even waiting is not worth it: `--grooming-to-archived`.
   - recheck every `board-parked` item: its trigger arrived → `--grooming-to-pending` or `--grooming-to-backlog`; never coming → `--grooming-to-archived`.
   - **recheck-and-exit** every `board-retained` item whose `recheck-date` is due or unset: still referenced → renew `recheck-date` (`--grooming-to-retained --from-state:retained`); no longer referenced → `board-processed`.
5. **backfill-item-products**: per item, propose `mdsc-select-projects` and `item-products` from the map and from `--product-items --by-text`. The coordinator writes them with the grooming board call.
6. **assess-finished-unresolved**: assess every item carrying `processed-at` and no `resolved-at`. Write its decided outcome into the item with a same-state `--grooming-to-<state>` call. No outcome decidable: say why; it stays visible next pass.
7. **rescore-backlog-rice**: score per `rice-scoring`, one pass over `board-backlog`, `board-pending`, `board-running`, `board-blocked` and `board-parked`, steps:
   - give every item triaged this pass that has no score its first one.
   - re-score the 10 open items with the oldest scores, oldest first.
8. **reprioritize-across-members**: order the triaged, scored set, steps:
   - apply the important-vs-eager distinction, informed by the scores, never decided by them.
   - read the recorded `blocked-by:` edges and surface them, never recompute them here. Name any circle among them, and the part that breaks it.
   - among items close in priority, prefer the one nearest to approval: the smallest remaining gap and the likeliest clean approval, whatever its size.
9. **review-with-the-user**: present the reprioritised backlog to the human-owner as a conversation: what the team commits to, not each sub-task inside it. He reorders, pushes back or approves before it is final.

# Closure steps

None of its own: the Closure steps of the routine it inherits from run (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

## `rice-scoring` — the four-dimension scoring model

Used by **rescore-backlog-rice** and by any member scoring an item.

- Four numbers per item, each 0–1, normalised against the current open set at each grooming pass:
  - **Profit** — 0 least valuable, 1 most.
  - **Cost** — 0 cheapest, 1 costliest.
  - **Time** — 0 fastest, 1 slowest. Distinct from Cost.
  - **Dependencies** — 0 fully ready, 1 heavily blocked. A companion to the board state, never a replacement.
- An item's own priority: `Priority = Profit / (Cost + Time + Dependencies)`.
- An item's effective priority is its own priority plus the own priority of every item it gates, down the whole chain, each gated item counted once. The scan's `board dependencies` section gives it for every item that gates another. Inside a tier, the higher effective priority starts first.
- Scores are recorded on the item, tagged by who gave them. Official scores come from `magic-architect` (architecture level) and `magic-coordinator` (cross-team). Any member may add a personal score. A structural score (risk, coupling, blast radius) carries one line of reasoning.
- Set at grooming, by `magic-architect`'s `grooming-scores-review` idle activity, or ad hoc by any member.
- A score informs a decision and never makes one. A high Cost or Time questions the scope; a high Dependencies asks what lands first. Disagreeing scores are reconciled in conversation, never averaged.

## `check-backlog-promote` — whether a `board-backlog` item advances

Run per item during **triage-per-item**. Steps:
1. `interview-*`, or a `task-*`/`proposal-*` explicitly awaiting interview (read its content, not its title):
   - the digest marks the item `held` (by <holder>): skip; a live run holds it, and the line names it.
   - otherwise: `--grooming-to-pending`. `magic-coordinator.work-duty.routine`'s **start-pending** starts it, and `magic-team.advance.routine` runs its interview rounds.
2. Any other item already carrying `approved-by`/`approved-at` (created approved by another routine) → `--grooming-to-pending`.
3. Any other item, by the group's consensus this pass:
   - its owner is a member disabled here (its vacation flag) → it stays in `board-backlog`, and is never moved to pending or blocked: nothing is queued for a disabled member, and no task blocks on one. Work this workspace needs now goes to a member who can do it here, as its new owner.
   - a current sketch contradicts it → it is reshaped to the sketch, or closed naming that sketch. A backlog idea is never promoted against a sketch.
   - dependencies clear and priority confirmed, nobody dissents → `--grooming-to-pending` with `approved-by`/`approved-at`.
   - a dependency still open → `--grooming-to-blocked`, with a note. No `approval-*`: not a human decision.
   - real doubt about priority or a dependency → an `approval-*` in `board-running` (`--grooming-create-running`), and the item to `board-blocked`; the item names the approval in its `blocked-by`.
   - not yet assessed → stays in `board-backlog`.
4. An item approved before whose record has not changed since is not approved again: close it, block it on its one condition, or record what changed. A true repeat is approved with its reason, written on the item.

## `check-reassess` — whether an active item returns to `board-backlog`

Decided jointly by `magic-coordinator`, `magic-librarian` and `magic-architect`. Steps:
1. The item's scope or assumptions shifted so its state no longer reflects reality:
   - all three agree → `--grooming-to-backlog` with a note on the trigger.
   - they disagree → resolve it in discussion; escalate when still unresolved. Never a silent default.
2. Its owner is a member disabled here → `--grooming-to-backlog` with a note naming that, or a new owner who can do it here. A blocked item of a disabled member is no exception.
3. Framing still holds → no move; update only what narrower changed (owner, `recheck-date` beside an `unmet` condition only, a note).

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- `magic-coordinator` is permitted and obliged to execute every step exactly as written, in order.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- **Grooming is where a plan becomes tasks.** It reads the plan at its macro level: the features, their order and what each delivers. It reads a detail section only for the task it is writing.
- **A grooming round's output is tasks a cold reader can build from.** Each task names its deliverable, its condition, its test and what must land first, and carries every detail of the plan that it needs and nothing unrelated. Its `blocked-on`, required permissions and other metadata stand in its frontmatter, and its deliverables, conditions, tests and comments each in their own section.
- A task too big for one builder becomes sub-task dispatches, each whole in the same way, to run as a session or as a plain agent.
- No run reads a plan document whole: a plan's detail is local to its tasks.
- `magic-coordinator`, `magic-librarian` and `magic-architect` make every judgement call jointly; `magic-coordinator` alone executes the steps and writes the board. Another member may request a pass, never run one.
- The group never lets one view win by default. Unresolved: escalate. Running unattended: leave the item where it is and flag the disagreement for the next pass.
- Running unattended (its autorun): **review-with-the-user** does not block. Its findings are recorded as provisional and confirmed when the human-owner is next present. Silence is never approval.
- Grooming may set or change an item's `handler-routine:` where its type's default would run the wrong iteration. It records the change with its reason in the item's `## Decisions`. A gate row is never overridden.
- Grooming never spawns a session. Work needing one lands in `board-pending`, for `magic-coordinator.work-duty.routine`'s **start-pending** to start.
- An item landing in `board-pending` carries the best guess its dispatch can make. The group works out the tools, access permissions and expertise it needs from what is tasked and its targets: paths, Confluence pages, any text. It is a method, not a guess: members own domains, permissions and tools, so the needed ones point to the members:
  - a code change points to the project's owning `keeper-*` for its conventions, `magic-developer` for the language idiom, and `magic-tester` for its checks.
- The item names the likely members, permissions and tools, for the dispatcher's `--participants`, `--likely-permission` and `--likely-tool`.
- Triage decides an item's state; **rescore-backlog-rice** decides its numbers. Never fold one into the other.
- A pass-level "deferred" or "reviewed later" without per-item outcomes is invalid.
- An item unchanged since the last pass still gets a glance, not a re-litigation.
- A `blocked` item with nothing left to try is parked, never given a token action.
- Scores and recorded dependency order that disagree are both recorded truthfully.
- A promoted item passes the task-creation lifecycle before it reaches `board-pending`:
  - investigation.
  - assessment with `magic-architect`.
  - doc and proposal check with `magic-librarian`.
  - a polished proposal with `magic-coordinator`.
  - the human-owner only where the group has no quorum, per "The ladder: one rung at a time". `magic-coordinator`'s "Dispatch & delegation" fast gate is a separate permission check, run at intake.
- Each board move is announced in the session thread as it happens, plus one closing summary. A pass that finds nothing still reports "nothing new".
- Slack reactions on resolved items are `magic-coordinator`'s `check-pending-comms-actions` procedure's job, never this routine's.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `ThisSession` — acts on this session. `operation` is `post` (with `message` and `address_to`), `routine-run-inline` (with `routine`), `get-uninvited-participants`, `set-session-topic` or `set-session-chapter`.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.
- `AskQuestion` — asks one person one question, and waits in the same call. Pass `to` and `question`. Add `select` with `options` for a closed answer, and read the `VERDICT:` line.

## Tooling operations

- `--grooming-lock-refresh` (`AgentDispatcherTools`)
- `--update-routine-state [--team-member <team-member>] [--document <note>] [--header:upsert:<name>:<value>]... [--header:remove:<name>]... [--edit-patch-from-stdin|--from-file <path>]` (`DistroAgentsSession`, at the shell)
- `--grooming-to-<state> [--team-member <team-member>] <item-filename> --from-state:<state> --owner-header-value <value> [--header:<upsert|append|remove>:name[:value]]... [--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>]`, `<state>` one of `backlog`, `pending`, `parked`, `blocked`, `processed`, `archived`, `retained`
- `--grooming-create-<state> [--team-member <team-member>] <item-filename> --owner-header-value <value> (--edit-patch-from-stdin|--upsert-from-stdin|--upsert-body:<text>|--edit-script-from-stdin:<py|awk>) [--header:<upsert|append|remove>:name[:value]]...`, `<state>` one of `backlog`, `pending`, `running`, `blocked`, `processed`
- `--roster-upsert [--from-file <path>|--edit-patch-from-stdin]` (`AgentDispatcherTools`)
- `SendMessage` (`to`, `address_to`, `message`): one message to any target. `DistroAgentsSlack` `--slack-send-message` for `--text-group`, `--update-ts`, `--identity-bot` or a file.
- `--google-file-find [--team-member <team-member>] (<search-term> [--full-text] [--include-trashed]|<drive-query> --raw-query) [--limit <n>]` (`DistroAgentsGoogle`)
- `--product-map` (`DistroAgentsContacts`)
- `--product-items [--product <id>] [--contact <id> [--tier <tier>]] [--by-text] [--board-state <state>]...` (`DistroAgentsContacts`)
- `ThisSession`, operation `routine-run-inline`, with `routine`

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- `magic-team.grooming.routine` exists to give the three-actor authority group a regular, joint checkpoint for reprioritizing the backlog together — so priority decisions don't silently drift to whichever member happens to be looking at the board.
- A provisional reprioritization recorded without a live human present stays provisional until actually confirmed — silence is never treated as approval.
- A backlog only ever added to, never re-assessed, accumulates stale/mis-owned/mis-sequenced items a daily roll-call alone never catches.
- A `blocked/` item stays blocked only if something was actually tried this review, never a silent re-stamp.

## Verbatim-tests (benchmarks)

- A grooming session that finds nothing to reprioritize still reports "nothing new this session" to `slack-magic-team`, rather than skipping the report.
- A `blocked/` item with no real attempt made this pass moves to `parked/`.

## Librarian Comments

### Reference

- `magic-team/reference/board-model.md` — board states and the grooming/advance split.
- `magic-coordinator.work-duty.routine` — its board round applies the moves this routine decides.
- `magic-team.advance.routine` — `handler-routine:`, which this routine may set.
- `magic-team.handback-review.routine` — settles the `board-review` items addressed to this routine.
- `magic-coordinator/magic-coordinator.armed.md` — "Dispatch & delegation" fast gate; `check-pending-comms-actions`.

### Conventions

- `rice-scoring`, `check-backlog-promote` and `check-reassess` are cited by name from other files.
