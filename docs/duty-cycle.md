# Duty cycle

[Back to the README](../README.md)

Audience: whoever changes a duty's text or its tooling, or picks a model for a duty.

This page states what one cycle of a work duty is, how a whole cycle is checked on a real model, and what the checks on record found.

Every setup has its own CLI services, presets and credentials. So this page names no preset. It says what to run and what to read.

## What a cycle is

A work duty is one session of one member. It works in cycles.

1. **The prefix.** Every cycle starts from the same text: the team's common text, the member's own text and the duty's routine. A model service keeps that text cached, so a cycle pays little for it.
2. **The scan.** The routine names a scan in its `input-scan-def:` key. The tooling runs it, and its output is the cycle's task: the inbox items, the board, the handbacks, the open asks. The report stands in one file of the run's input folder. The tooling takes the scan again at every return to the checkpoint and gives it inline after the cached prefix; the first cycle gets it the same way. A quiet keepalive return takes none.
3. **The work.** The cycle drains whole tasks of what the scan shows. A reasonable amount is the floor of a cycle, never its ceiling.
4. **The state.** Each result is written into the team's stored state: the board, an inbox, the vault, and the routine's own state note.
5. **The wait.** The cycle ends at an idle wait. When something arrives, the session is rewound to its start, and the next cycle begins from the prefix and what arrived. A scan whose content did not change is no arrival: the time in its heading does not count.

Only the stored state and the duty's list pass from one cycle to the next. Nothing the model held in mind does.

## Two kinds of check

| Check | The model | What it holds |
|---|---|---|
| The suite's duty tests | played by canned turns | the mechanics: the scan, the lock, the single session, the wait, the rewind, the restart, the cache numbers |
| The live cycle | a real model, on a preset of the setup | whether a model, given the text as it stands, does the work of a cycle and leaves the store right |

The suite's tests run offline, through `sh-test/AgentsRunTests.sh`. The live cycle costs model calls, so it is run by hand, before a change of the duty's text or tooling is called done.

## The live cycle

1. **A rig.** A throwaway workspace and a throwaway team store, under the workspace's scratch folder. Its skillset is a real copy of the text under test. Its tooling is the tooling under test.
2. **A guard.** Every call runs in an empty environment whose workspace, team store, skillset and home sit inside the rig. No real team data, channel or mailbox is reachable.
3. **A seed**, written by the tooling's own operations:
   - one inquiry in the coordinator's inbox, from another member, which the rig's board answers.
   - one board item blocked on a condition that the rig's records show as met.
4. **The start.** One pass of the real loop starts the duty, through the real spawner, console and harness. The preset and its credential are read from the workspace that pays.
5. **The network.** A call to the model's own host goes out. Every other call is answered by the rig's stub.
6. **The bound.** A wall clock bounds the run. At the bound the run is ended by the tooling's own dismissal.
7. **The read.** The result is read from the rig's store, never from what the model says it did.

`sh-test/live/AgentsDutyLiveCycle.sh` takes these seven steps and prints the read as one table for each run. It takes the preset (`--preset`) and the workspace that holds it (`--settings-workspace`), the text and the tooling under test (`--skillset`, `--origin`), the bound in seconds (`--bound`), a second inquiry once the first cycle waits (`--second-inquiry`) and the number of runs, taken one at a time (`--runs`). It removes its rig at the end, and keeps it with `--keep`. It is no check of the suite: `AgentsRunTests.sh` runs `*.test.sh` files only.

## What is read

| Measure | Read from |
|---|---|
| The inquiry is drained | it sits in the inbox's processed folder, and its answer sits in the asker's inbox |
| The board is updated | the item's state folder, and the decision line in the item |
| The state is kept | the routine's state note holds this run's session and a line for each cycle |
| The cycle reached its wait | the idle-wait lines of the run's log |
| The prefix was cached | the prompt tokens and the cached tokens of each round, and of the first round after a rewind |
| The cost of a cycle | what it adds to its context after the cached prefix, with the tasks it finished; the rounds to its first act and to its wait are read beside it |
| The answer is right | a person reads it |

## What makes two runs comparable

- **The same load.** A count of rounds rises with the number of runs that share the machine. Runs are taken one at a time, or the same number at a time on both sides of a comparison.
- **The same seed and the same bound.**
- **The same model and the same preset.**
- **Three runs a side at least.** One run alone has read as a gain of a third that the next two did not show.
- **Outcomes before rounds.** Whether every inquiry is answered once is steadier from run to run than the count of rounds.

## Results on record

These numbers are one setup's record. Another setup measures its own models.

Measured on 2026-11-30, on `deepseek-flash`, on the skillset text as it stood that day. The seed was one inquiry and one blocked item.

| Measure | First run, bound 480 s | Second run, bound 900 s |
|---|---|---|
| The inquiry is drained | yes | yes |
| Its answer reached the asker, and is right | yes | yes |
| The item left `blocked`, with a decision line | yes | yes |
| The state note holds the cycle's line | yes | yes, two cycles |
| Rounds to the first wait | not reached in 39 rounds | 42 |
| The cycle reached its wait | no | yes |
| Prompt tokens of one round, first cycle | 110 077 to 154 628 | 110 934 to 149 778 |
| Cached share of all prompt tokens | 98.7% | 99.1% |
| Cached share of the first round after a rewind | not reached | 99.8% |
| The second cycle repeated finished work | not reached | yes |

A third run, with a bound of 1200 s, put a second inquiry into the inbox once the first cycle waited. The first cycle took 40 rounds and the second took 41. Both inquiries were drained, and each got one answer. The second cycle read the first cycle's answer back three times before it answered the new inquiry.

Three more runs of that kind were taken three at a time, on the same text. Their first cycles took 50, 77 and 69 rounds. Two of them did not answer the second inquiry within the bound, and two answered the first inquiry again.

### After the change of 2026-11-30

Four things changed in the tooling and went live together:

- The opening of a duty holds no scan text. It names the scan file, and the idle wait's scan source keeps that file current.
- The time in the scan's heading is left out of the sum a report is compared by. Before, the same report taken seven minutes later counted as a change, and woke a waiting duty.
- A duty that starts again in place on new tooling code keeps its start task apart from the arrival that caused the restart. A dismissed duty is not started again in place.
- The call lists of the coordinator's duty routine name no tool the harness lacks.

Two runs were taken on the live tree after it, each with the second inquiry. The machine's load average was above 100 during both, far above any run before, so their rounds do not compare with the rounds above.

| Measure | First run | Second run |
|---|---|---|
| Both inquiries drained | yes | yes |
| Items in the asker's inbox, two being right | 2 | 3: the two answers and one update |
| The item left `blocked`, and the state note holds each cycle | yes | yes |
| Rounds of the first cycle, and of the second | 54 and 46 | 50 and 62 |
| Cached share of all prompt tokens | 99.1% | 99.2% |
| First round after a rewind, prompt tokens and cached | 110 414 and 109 184 | 123 283 and 122 624 |
| The first read of the scan file | succeeds in the first cycle, is refused in the second | is refused, and the next round finds the file |

Both runs found a fault of the change itself: the name the opening gives for the scan file.

- In the first run the opening named the spawner's own scan file, which the spawner moves into the run's input folder afterwards. The second cycle went looking for it.
- The name was corrected before the second run, and the corrected name was wrong too. It named `input/` of the run's sandbox, and the file sits one folder deeper, in the run's own folder there.
- In the second run the first read was refused, and the next round listed the folder and found the file.
- The name is now built as the spawner builds that folder. `AgentsWorkDutyDispatchVariablesCheck` holds it against the spawner's own line, red before and green after.
- A duty started between the two corrections keeps the wrong name in its opening until it is started again.
- A third run, taken on the corrected name, read the scan file with its first call. Both inquiries were drained and the item left `blocked`. The asker's inbox held three items: the two answers, and one inquiry of the duty's own about faults it met. Its first cycle took 71 rounds, with a load average of 150 to 210. Its cached share was 99.3%.

Three runs at a time, taken before the change went live, compared the text as it stood with the same change:

| | Rounds of the first cycle | Second inquiry drained | Items in the asker's inbox, two being right |
|---|---|---|---|
| as it stood | 50, 77, 69 | 1 of 3 runs | 2, 1, 4 |
| with the scan file named | 45, 78, 47 | 3 of 3 runs | 2, 3, 2 |

What the record shows:

- A cycle does its work on the weakest model measured. The inquiry is answered, the item is moved, and the state note says what was done and what stays open.
- The prefix is cached. The first round after a rewind has the same prompt size as the first round of the run, and nearly all of it is cached.
- A cycle takes about forty rounds when the run has the machine to itself, whether it starts from the first scan or from one new inquiry. It takes fifty to eighty when three runs share the machine.
- In a cycle with one inquiry and one item, sixteen to eighteen of the stated reasons are to read how an operation is called: the one that answers an inquiry, the one that records a decision, the one that writes the state note.
- In the first run eight rounds looked for a way to remove one vault item the run had made by mistake. The tooling offers none.
- In the second run the next cycle started from the scan taken at the duty's start. That scan still listed the answered inquiry and the blocked item. The cycle answered the inquiry a second time, and then wrote that fact under its open points.
- In the second run the duty started again in place at each rewind, because the tooling had changed under it. The cache held, since the text had not changed.

What the record does not cover:

- One seed, and one model in every run but one. A model's cycles vary from run to run.
- The machine ran other work during every run, so no run had it wholly to itself.
- The count of look-ups is taken from the model's own stated reasons, by their words. It is rough: the third run stated four.
- The rig has no session thread and no reachable private conversation. Several rounds of each run went on that.
- A cycle that starts a worker run was not measured. The seed held no approved item.

### A second model

One run was taken on `qwen3.8-27b-nvfp4`, a local model, on the live tree of 2026-11-30, with the second inquiry. The machine's load average was above 100, as in the two runs above.

| Measure | The run |
|---|---|
| Both inquiries drained | yes |
| Items in the asker's inbox, two being right | 2 |
| The item left `blocked` | no |
| The state note holds each cycle | yes |
| Rounds of the first cycle, and of the second | 22 and 67 |
| Calls refused | 17 in 89 rounds |
| Prompt tokens of the first round after a rewind | 108 752 |
| Cached tokens | the service reports no count |
| Wall time of the run | 21 minutes |

- The first cycle took 22 rounds. `deepseek-flash` took 54 and 50 in the two runs above.
- It answered each inquiry once, and sent the asker nothing else.
- It kept the blocked item blocked and gave it a recheck date. Its stated reason: the run the item waits for has no record on the board. Every `deepseek-flash` run on record moved that item.
- The second cycle took three times the first. It was returned to its checkpoint twice, the second time one round after the first.
- The second cycle was not started by the second inquiry. The duty's own state note started it, as "What wakes a duty" below reads.
- Three of the refused calls were reads of the scan file under the wrong name, the fault described above.
- The service returns no count of cached tokens, so this record does not say whether the prefix was cached.
- One run is one run. It shows that a cycle completes on this model, and no more.

## What wakes a duty

The rule, as the specification has it:

- A wait's sources are typed. No routine's wait floor holds the whole inbox.
- The `inquiries` source brings a duty its inquiries. It is the one inbox source of a duty's floor.
- A duty drains its inquiries. A run of another kind takes an inquiry only where that is its task, or where its routine names inquiries in its own input scan or wait floor.
- A note is a member's own standing memo, kept while it holds. It is never a wait source, and a routine defines which of its input scans show it.
- Whether a note is processed, rewritten or trashed is the member's own judgement. Keeping its notes true is the member's own work, and no tooling does it for the member.
- A reflection is read into the dispatch too, and only while the schedule's `learning` flag is on.
- Every other inbox document is read on an explicit request, or by a routine's own input scan.
- An input scan may hold more than the wait floor does.

The tooling did not hold that rule. Read on 2026-11-30, in the arrival text of three real runs:

| Run | The first idle wait returned after | On the source | What that source held |
|---|---|---|---|
| `qwen3.8-27b-nvfp4`, two inquiries | 28 s | `inbox:magic-coordinator` | the routine's own state note |
| `deepseek-flash`, two inquiries | 23 s | `inbox:magic-coordinator` | the routine's own state note, and the sweep's state note |
| `qwen3.8-27b-nvfp4`, one inquiry | 32 s | `inbox:magic-coordinator` | the routine's own state note |

- The inbox source of a wait lists every document of the inbox's `incoming/` folder, and a document it has not shown before is an arrival.
- The coordinator's state notes stand in that folder. So the first idle wait of every duty returned within its first round.
- A cycle with no input followed the first cycle of every run. In the third run nothing new existed at all.
- That is the cycle this document counts as "the second cycle" in every run above. Its rounds are the cost of the fault, not of an inquiry.
- In a run with one inquiry that cycle answered the inquiry a second time.
- The inbox source has listed the folder whole since the commit of 2026-11-16. The coordinator's duty routine names it in `wait-sources:` in every commit read, back to 2026-11-18.

The scan source has the same fault in what it compares. A duty's scan report shows its state notes whole, and lists its reflections, notes and other documents. A change of any of them changed the report's sum, and a changed sum wakes the wait.

The cost, measured before the change. One duty on `qwen3.8-27b-nvfp4` was given one inquiry and then nothing, for a bound of 35 minutes:

| Measure | Before the change |
|---|---|
| Rounds in all | 94 |
| Rounds of the one cycle that had input | 31 |
| Rounds of cycles with no input | 63 |
| Times the idle wait returned with no input | 4 |
| What returned it | the inbox source once, on the state note, then the scan source three times |
| Prompt tokens of the run | 11 261 887 |

- Two thirds of the run's rounds and tokens went on cycles with nothing to do.
- The model wrote that nothing had arrived, and then ran the whole round again and wrote another line into the state note.
- Each such line changed the scan report, and woke the next wait.

The change, built test first, and live since 2026-11-30 11:16:

- In the wait of a session that runs a duty routine, the inbox source lists `inquiry-*` items alone. `AgentsWaitDutyInboxInquiryCheck` holds it, with a session that runs no duty as its control. That was an interim form, one untyped inbox source with an exception for a duty. The typed source has replaced it: a duty's routine declares `inquiries:{{team-member}}` in its `wait-sources:`, and that source lists the `inquiry-*` items of the own inbox alone. An explicit `inbox:<own member>` still lists the whole inbox, in any session. A routine that names `inbox:{{team-member}}` there is refused by the validator.
- The sum of a duty's scan report leaves out its state notes, its reflections, its notes and its other documents, and the count of items scanned. An inquiry and every other line of the report are summed as before. `AgentsScanReportSumCheck` holds it.
- The same sum leaves out blank lines. The first scan of a run has one blank line more than the later ones.
- The scan still shows every note to the cycle that reads it.
- A duty takes the new tooling at its next rewind. No line of the skillset's text changed, so its cached prefix holds.

Two more cuts of the same kind, live since 2026-11-30 11:36:

- The waiting session's own row in the table of spawned sessions is left out of the sum. That row says what the run does at the moment of the scan, `tool` or `idling`. Read on the three real reports that woke the idle duty above: with the notes left out, the first and the third differed in that row alone, and with the row left out they sum the same. The row of every other session is summed, so a run that ends still wakes the wait. `AgentsScanReportSumCheck` holds it, 25 rows.
- The list's own wait item no longer holds the idle wait. Before, every cycle's first idle wait was refused for that item, which cost two to four rounds. `AgentsHarnessWaitCheckListCheck` holds it, 62 rows.

Not ended by these changes:

- The second of those three reports lacks the whole table of spawned sessions. A report that loses a table for one scan still wakes the wait. Not looked into.
- A cycle's own work on the board and on its inquiries changes the scan report. So the first idle wait after a working cycle still returns once, on the scan source, and one cycle with no input follows.

Measured after the first change, the same duty, the same one inquiry, the same bound of 35 minutes:

| Measure | Before | After the notes left the wait |
|---|---|---|
| Rounds in all | 94 | 101 |
| Rounds of the cycle that had the inquiry | 31 | 45 |
| Rounds of cycles with no input | 63 | 56 |
| Times the idle wait returned with no input | 4 | 2 |
| What returned it | the inbox source once, the scan source three times | the scan source twice, the inbox source never |

- The inbox no longer wakes the duty. That part is done.
- The cost is not down yet. The scan source returned the wait twice, after 45 s and after 34 s, and each cycle with no input ran long.
- The own-row cut and the wait-item cut reached that run only at its last wait, so this run does not measure them.
- In the run after, the model answered its inquiry in the team channel and marked it processed. No answer reached the asker's inbox. That is the model's own act, and the change did not touch it.
- Two runs, one model, one seed.

A third run, on the tree with all three changes live:

| Measure | The run |
|---|---|
| Rounds in all | 93 |
| Rounds of the cycle that had the inquiry | 35 |
| Rounds of cycles with no input | 58 |
| Times the idle wait was refused for the list's wait item | 0 |
| Times the idle wait returned with no input | 2, both on the scan source |
| Quiet periods the wait held to their end | 1, of 270 s |
| The inquiry answered once, into the asker's inbox | yes |

- The first return came 33 s after the first cycle ended. Compared in the view the sum is taken of, its report held three things the duty's start scan did not: the duty's own running dispatch item, a time in the heading of the board dependencies, and dependency lines its own board step produced. The answered inquiry's line was gone.
- After the cycle with no input that followed, the wait held for a whole quiet period. Before these changes it never did.
- The second return came after the keepalive round. Its report held no line the first lacked. It had only lost the table of spawned sessions for one scan.
- The rounds with no input are not fewer yet: 63, 56 and 58 in the three runs. Each change removed one cause, and the next cause took its place.

So what still wakes a duty is its own work shown back to it by its own scan, and a report that merely loses lines.

The design that follows is live, and the fourth run below was taken on it:

- The goal of every cycle is to drain all incomings and to bring the team's state up to date. A cycle is not over while the scan it leaves behind shows something it has not seen.
- A work-duty's floor holds its input scan and its wait sources, so the scan stays a source of the wait.
- A duty sees the scan as its own cycle left it before its wait starts, in the same conversation and with no rewind. Only the party that did the work can tell its own work from news.
- After that look, the scan as shown is what the session was given, so only a later change returns the wait.
- The duty's own running item and the time in the dependencies heading are left out of what is compared, as its own table row is.
- A report that holds no line the session was not already shown returns nothing. A line taken away is no arrival.

A fourth run, on the tree with that design live, the same duty, the same one inquiry, the same bound of 35 minutes:

| Measure | The third run | The fourth run |
|---|---|---|
| Rounds in all | 93 | 59 |
| Rounds of the cycle that had the inquiry | 35 | 42 |
| Rounds after that cycle | 58 | 17 |
| Prompt tokens in all | 12.4 million | 7.3 million |
| Returns of the idle wait on the scan, kept in the same conversation | none, the rule did not exist | 1 |
| Quiet periods the wait held to their end | 1 | 3 |
| The inquiry answered once, into the asker's inbox | yes | yes |
| The blocked item moved | no | yes |

- The first idle wait returned in its first round on the scan alone. The duty was told its wait had not started and was shown the new lines, and its conversation was kept.
- One round later the duty was rewound all the same. The idle wait's own inner wait had left a rewind request behind, by the rule that returns a duty at a floor wait (`AgentsHarnessWaitFloorRewind`). That request is acted on at the next round's end. The harness test did not reach the size at which that rule acts, so no row saw it.
- That rewind cost one more cycle of eight rounds with no input. After it the wait held three whole quiet periods, each ended by its keepalive round.
- The fix is live: the idle wait decides its own return, so its inner wait leaves no such request. The same request was left on an ordinary arrival too, and gave a second rewind one round into the new cycle.
- Two runs, one model, one seed. The first cycle's length varies with the model from run to run.

A fifth run, with that fix live and with one more cause removed, the same duty, seed and bound:

| Measure | The fourth run | The fifth run |
|---|---|---|
| Rounds in all | 59 | 68 |
| Rounds of the cycle that had the inquiry | 42 | 57 |
| Rounds after that cycle | 17 | 11 |
| Cycles with no input after it | 1, of eight rounds | none |
| Rewinds that were no keepalive | 1 | none |
| Quiet periods the wait held to their end | 3 | 3 |
| The inquiry answered once, into the asker's inbox | yes | yes |
| The blocked item moved | yes | no |

- The eleven rounds after the working cycle are the one look at the scan the cycle left, and three keepalive rounds of about three rounds each.
- The other cause removed: the table of spawned sessions in a scan came from a kept copy that two readers shared. The board housekeeping asks for the table in another form, and its refresh overwrote the copy the scan reads. Every scan after it lost the table's body until the copy aged out, so a waiting duty returned on lines it had only lost. Each form now keeps its own copy (`AgentsToolsRegistryRenderSpawnedSessionsKept`). `AgentsDutyHandbackReadyCheck` holds it, in an order the test fixes itself.
- The working cycle was longer in this run, and the model left the blocked item where it was. Neither is the wait's doing: both are the model's own work on its input, and one run each does not compare them.

## Draining is not yet handling

A cycle's goal is to drain every incoming. One run was taken on a seed of six inquiries from one asker, each answered by the same board item's own record, on `qwen3.8-27b-nvfp4`:

| Measure | The run |
|---|---|
| Rounds of the first cycle | 77 |
| Inquiries out of the inbox at its end | 6 of 6 |
| Inquiries answered in the asker's inbox | 2 of 6 |
| The blocked item moved | yes |

- One cycle does drain six inquiries, at about thirteen rounds an inquiry. One inquiry alone took 22 to 45 rounds.
- Four of the six were marked processed with no answer. The inbox was empty and the asker had two answers.
- The tooling has no single act that answers an inquiry. The answering member writes a new inquiry into the asker's inbox and marks the original itself, as two unrelated calls. Nothing ties the answer to the question, and the original can be marked with no answer.
- The option `--reply` of the inquiry write is the asker's wish for a note when its inquiry is marked. The model read it as "this is a reply" and set it on its answers, so each answer asked for a note back.
- One run, one model. The share of unanswered inquiries on another model is not measured.

The rule, as the owner has it: an inquiry leaves the inbox answered, placed on a board item that names it, or trashed. An inquiry placed on a task is not unanswered, since the task answers its asker later. An inquiry that is spam may stay unanswered, and is trashed. The four above were none of the three.

What is live for it, tooling and text in one change:

- One operation answers an inquiry, `--answer-inbox-inquiry`: it writes the answer to its asker and marks the original with the answer's name. `AgentsInquiryAnswerCheck` holds it.
- Marking an inquiry processed is accepted with an answer on record, with a board item that names it, or with a stated reason. Otherwise it is refused and says the three ways. Trashing stays as it is.
- An answer is itself an inquiry in its asker's inbox. It asks for no reply, and its asker marks it processed freely.
- An inquiry still in the inbox counts as ready input, as a handback addressed to the duty does. The duty's wait returns at once while one stands, so a cycle that drained only some of its inquiries is started again on the rest.
- A note, a reflection or another inbox type never counts. The scan shows reflections only while the schedule's `learning` flag is on.
- An inquiry still worked goes on a board item that names it in its `references`, and is marked. So no inquiry stands in the inbox for ever.
- A board item that ends tells the asker of each inquiry it names, once: the item's name, the state it ended in and its resolution. Every move into processed, archived or retained does it, and no move fails for it. Before this change nothing reached the asker at a close.
- The routines' texts say all of it, and a duty reads them from its next start.

The same seed of six inquiries, run again with all of it live, on the same model and bound:

| Measure | Before | After |
|---|---|---|
| Rounds of the first cycle | 77 | 18 |
| Inquiries out of the inbox at its end | 6 of 6 | 6 of 6 |
| Inquiries answered in the asker's inbox | 2 of 6 | 6 of 6 |
| Calls that answered them | two calls an answer, with nothing to tie them | 6 calls of the answer operation, one an inquiry |
| The blocked item moved | yes | yes |
| Rounds in all, in 35 minutes | not read | 32 |
| Prompt tokens in all | not read | 3.7 million |

- Each answer stands in the asker's inbox under the name the tooling builds from its inquiry, cites that inquiry, and asks for no reply.
- No mark was refused, since none was tried: the model took the answer operation for all six.
- After the cycle the wait returned once in its first round on the scan the cycle had left. The duty was shown the new lines in the same conversation, and waited again. Every later return was a keepalive.
- One short cycle of four rounds followed a restart in place, which the harness makes when the tooling's code changes under a running duty. Another session's apply caused it. It is no wake of the wait.
- One run, one model. A model that marks an inquiry with no answer is not seen in it, so the refusal of such a mark is held by its test alone.

The same seed on `deepseek-flash`, with all of it live, a bound of 20 minutes:

| Measure | The run |
|---|---|
| Rounds of the first cycle | 46 |
| Inquiries out of the inbox at its end | 6 of 6 |
| Inquiries answered in the asker's inbox | 6 of 6, each by the answer operation |
| The blocked item moved | yes |
| Returns of the idle wait on the scan, kept in the same conversation | 1 |
| Cycles with no input, and rewinds | none |
| Cached share of the prompt | 99% |

- At its one return the model wrote that the new lines were its own cycle's work and needed no act, and called its wait again. That is the judgement the design leaves to the model.
- The wait then held until the rig dismissed the run at its bound. The rounds after it are the run's own closure.
- No run of six inquiries was taken on this model before the change, so its 46 rounds have nothing to compare with.

One inquiry on `deepseek-flash`, with all of it live, a bound of 20 minutes: the working cycle took 14 rounds, against about 40 in the runs before the change. The inquiry was answered once into the asker's inbox, and the blocked item moved. The wait returned once in its first round on the scan the cycle had left, the duty spent two rounds on that look, and the wait then held until the rig ended the run. No cycle with no input followed, and no rewind. One run.

## What a real duty's day shows

One whole day of a real coordinator's duty was read from its own log and transcript. Its counts belong to the organisation it serves and are not kept here. What they show:

- A real cycle is many times longer than a rig cycle. It runs until the prompt is near the context limit, and each round then reads that whole prompt.
- The cause is in the harness. A work duty that calls its idle wait while its CheckList has open items is given the items back in the same conversation, "so it finishes or closes them first". It has no way to declare which items it leaves open on purpose, as a handback has with its count. So it cannot rewind until all its work is done. The list and the written team state are the two things that make a rewind safe, and the duty confirms both.
- A large share of the rounds only read something. After a return on an arrival that is no scan report, the run's scan file is as old as the last time the wait's scan source returned, which can be hours. The dispatch calls that file "kept current by the tooling". The duty sees it is stale and rebuilds the picture itself, an item or two a round.
- Most file reads were of the duty's own kept tool results. A result over 4096 bytes is cut to a preview of about 1 KB and kept whole in a file. Most cuts were followed by a read of the rest, a whole round each, and most cut results were under 16 KB.
- A steady share of the rounds held a refused call. The commonest refusals did not say what was wrong with that call: a batch refused for the shape of its list, a batch that named an operation group as a tool, a shell call refused for the folder `.`, and a failed send whose cause stands on a later line.

Live, all three:

- A duty ends its cycle by declaring the count of the list items it leaves open, after writing its state. A count that matches the list returns the conversation to its checkpoint at once, and the open items are the next cycle's input. A missing or wrong count gives the items back as before. A list unchanged since such a return is not rewound for again. A list that holds an item in progress is not rewound for: the duty is told to finish or close it.
- The harness says once in a cycle when its context is filling: its prompt has grown half-way from its first round's size to the size at which the run is restarted. It counts no rounds, since a cycle is measured by its context and its tasks.
- Every cycle gets its whole scan inline after the cached prefix, the first cycle too, since the scan is part of the dispatch. Each return text says what happened, what state the duty is in and its next act. A quiet keepalive return carries no scan.

Live:

- Each of those refusals says what it received, then the call that works. A batch refused for its list says what came in the list's place. A call that names no tool lists the keys it holds. A name that is no tool says whether it is a tool file, and which tools serve it. A shell call with no working folder runs in the run's own output folder, and a refused folder names the folders the run holds. A failed send leads with the operation's own cause. `AgentsBatchToolsCheck` and `AgentsBashCwdRefusalHintCheck` hold them.

A busy seed for the rig holds eight inquiries and nine blocked items whose condition is met. Before those changes, one run on each model, 40 minutes:

| Measure | `deepseek-flash` | `qwen3.8-27b-nvfp4` |
|---|---|---|
| Rounds of the first cycle | 63 | 27 |
| Prompt tokens of that cycle | 8.9 million | not read |
| Prompt tokens of its last round | 166 thousand | not read |
| Rounds of it that only read | 10 | not read |
| Inquiries answered in the asker's inbox | 8 of 8 | 8 of 8 |
| Blocked items moved | 9 of 9 | 9 of 9 |

After those changes, on `qwen3.8-27b-nvfp4`, one run each on 2026-12-02, the machine loaded unevenly:

| Measure | before the inline scan | with the inline scan |
|---|---|---|
| Rounds to the first idle wait | 38 | 10 |
| Rounds in all | 52 | 27 |
| Prompt tokens | 6.6 million | 3.1 million |
| Inquiries answered, items moved | 8 of 8, 9 of 9 | 8 of 8, 9 of 9 |

On `deepseek-flash`, one run at each effort, the three started together: low 15 rounds to the first idle wait, normal 19, high 30, all delivered. High cost half as much again as the others.

## Not built

- A run on a machine with no other load, so that rounds before and after the change compare.
- A second and a third duty cycle on `qwen3.8-27b-nvfp4`, and a run that shows whether its service caches the prefix.
- A seed with an approved item, so that a cycle starts a worker and takes its handback.
- A seed with a handback ready for the duty, and one with a message addressed to it.
