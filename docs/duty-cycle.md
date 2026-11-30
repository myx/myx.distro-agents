# Duty cycle

[Back to the README](../README.md)

Audience: whoever changes a duty's text or its tooling, or picks a model for a duty.

This page states what one cycle of a work duty is, how a whole cycle is checked on a real model, and what the checks on record found.

Every setup has its own CLI services, presets and credentials. So this page names no preset. It says what to run and what to read.

## What a cycle is

A work duty is one session of one member. It works in cycles.

1. **The prefix.** Every cycle starts from the same text: the team's common text, the member's own text and the duty's routine. A model service keeps that text cached, so a cycle pays little for it.
2. **The scan.** The routine names a scan in its `input-scan-def:` key. The tooling runs it, and its output is the cycle's task: the inbox items, the board, the handbacks, the open asks.
3. **The work.** The cycle works a reasonable part of what the scan shows.
4. **The state.** Each result is written into the team's stored state: the board, an inbox, the vault, and the routine's own state note.
5. **The wait.** The cycle ends at an idle wait. When something arrives, the session is rewound to its start, and the next cycle begins from the prefix and what arrived.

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

## What is read

| Measure | Read from |
|---|---|
| The inquiry is drained | it sits in the inbox's processed folder, and its answer sits in the asker's inbox |
| The board is updated | the item's state folder, and the decision line in the item |
| The state is kept | the routine's state note holds this run's session and a line for each cycle |
| The cycle reached its wait | the idle-wait lines of the run's log |
| The prefix was cached | the prompt tokens and the cached tokens of each round, and of the first round after a rewind |
| The cost of a cycle | the count of rounds from the start to the wait |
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

What the record shows:

- A cycle does its work on the weakest model measured. The inquiry is answered, the item is moved, and the state note says what was done and what stays open.
- The prefix is cached. The first round after a rewind has the same prompt size as the first round of the run, and nearly all of it is cached.
- A cycle takes about forty rounds when the run has the machine to itself, whether it starts from the first scan or from one new inquiry. It takes fifty to eighty when three runs share the machine.
- In a cycle with one inquiry and one item, sixteen to eighteen of the stated reasons are to read how an operation is called: the one that answers an inquiry, the one that records a decision, the one that writes the state note.
- In the first run eight rounds looked for a way to remove one vault item the run had made by mistake. The tooling offers none.
- In the second run the next cycle started from the scan taken at the duty's start. That scan still listed the answered inquiry and the blocked item. The cycle answered the inquiry a second time, and then wrote that fact under its open points.
- In the second run the duty started again in place at each rewind, because the tooling had changed under it. The cache held, since the text had not changed.

What the record does not cover:

- One model, six runs, one seed. A model's cycles vary from run to run.
- The machine ran other work during every run, so no run had it wholly to itself.
- The count of look-ups is taken from the model's own stated reasons, by their words. It is rough: the third run stated four.
- The rig has no session thread and no reachable private conversation. Several rounds of each run went on that.
- A cycle that starts a worker run was not measured. The seed held no approved item.

## Not built

- The script that builds the rig, seeds it, bounds the run and prints the read is not part of this package.
- A seed with an approved item, so that a cycle starts a worker and takes its handback.
