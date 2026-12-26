---
type: routine
handback-recheck: yes
references: magic-tester/reference/code-review.md
references: magic-developer/reference/code-craft.md
references: magic-developer/reference/shell.md
executors: magic-team
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
input-scan-def: none
review-by: inherit
deliverables: a verdict on the item in review, which ends or continues its work
deliverables: for a scope of files or a diff, the findings and a last line that states the verdict
runs-at: none
---
# magic-team.handback-review.routine — the actual procedure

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

`magic-team.handback-review.routine` is how a reviewer settles a `board-review` item: a handback arrived, or its child ended with no verdict. Its executor is the reviewer the item's `review-by` names — the item's parent for its review; it is assigned to the `board-review` state.

The tooling posts, in the thread of the session that requested the run, a fact-only note of how it ended. The endings are:

- no handback.
- handed back in another thread.
- killed from the console, by whom.
- stopped by whose `TaskStop`.
- ended at the bound of a wait.
- died.

The note decides nothing; the reviewer's own verdict does.

The routine also reviews code that has no item: the files or the diff its task names. Such a review ends in a stated verdict and moves nothing on the board.

For a death the control thread asks this reviewer a decision instead: `resume`, `fresh`, `close` or `kill`. It reads the answer from the question's own thread, and carries it out itself: starting the member again, closing, or killing. It says what it did there and in the requesting session's thread. An answer that could not be carried out asks the reviewer again, once for each failure, saying why. Nothing is tried a second time without a fresh answer. An item a failed restart left running with no run goes back to review.

## Goals

- Every handback gets a verdict from the reviewer it names, and the verdict ends or continues the work on purpose, never by silence.
- The reviewer chooses freely: any verdict, any combination, in any order.

## Scope

- Does:
  - Read the item, the handback, the output, the item's `## Decisions` and the dispatch's brief.
  - Choose a verdict, or a combination, and run its operations.
  - Review the files or the diff its task names, where the task names a scope and no item.
- Doesn't:
  - Move the item or dismiss the child by hand: the operations do that, and record it.
  - Review a handback from a run with `reports-to: none` whose item names no `review-by`: that handback is a report only, and moves nothing to review.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

The task names what is reviewed, on one `review-scope:` line:

- `review-scope: item <item-name>` is a `board-review` item. A task with no such line has this scope. Every step runs.
- `review-scope: files <path>...` is the named files, each read whole.
- `review-scope: diff <path>` is the diff in that file, read with the files it changes.

For a scope of files or a diff, run **review-code** alone, then the procedure `review-scope-verdict`. Steps 1 to 4, 6 and 7 need an item, and such a scope has none.

1. **review-read**: You are a cold reader. Read the full task with its inputs: the item, the specs it serves, its `## Decisions` and the dispatch's brief. Then read the handback, the output it names, and any end-of-run note the tooling left in the session's own thread. The handback is the maker's account, never the task.
2. **review-claims**: List each claim of the handback, one thing it says is now true each. For each claim, read the thing itself, and note what you read. A claim checked through an easier thing is unchecked. A claim that two things are equal stands on a count of both. A claim you did not check yourself is not accepted. Return it with your corrections, or send it to a verify by name, `magic-team.verify.routine`.
3. **review-against-brief**: Read the dispatch's brief the item records, its `floors:` and `tests:` above all. A seeded floor is a parent item, and it is mandatory. The tooling refuses a hand back while a parent item is open, and the refusal names the item. Every floor is closed, and its closure names its evidence. Every `work:` item has a decision. Each `tests:` check failed before the change and passes after it, by the builder's own runs, which its gate carries: a handback reaches review only with its task failed or its tests green. Read each test against the task: it tests what the task states, and it can fail. Only you judge whether a test is valid for its task. You read the tests and the deliverable against the task, and run nothing. The change stays inside the `boundary:`. Return a handback with any of these: an open floor, an item without a decision, a check without a run, a change outside the boundary. The finding names which.
4. **review-against-spec**: Find the spec each changed file serves: the sketch line, then its epic row, its board item's or the brief's. Where they differ, the sketch wins, and the code as it stood is no spec. Read every changed hunk in full against that section, with the live content around it. Quote the line each hunk serves. A hunk that no line calls for is returned. Change a test that contradicts the section, and write the reason. Land staged source hunk by hunk onto live.
5. **review-code**: Where the handback changed code, read every changed file whole, and every test it adds or changes whole, against `magic-tester/reference/code-review.md`. Its checks run one finding each. Its rules are `magic-developer/reference/code-craft.md` and, for shell and awk, `shell.md`. A green test is the gate before review, never the review. The change is read against the epic row it serves and the sketch section it belongs to. A change that meets its tests but not its epic row is returned. A line that fails a check is returned, and the finding names the check it failed. Where the change adds a read of a store, read it against the call-path rule of `magic-developer/reference/code-craft.md`, "Each call runs only its own path", and read the builder's `AgentsHotPathWalksCheck` result in its gate. Where the change alters what a run is shown, read the builder's measurement of it on a real run's own output, in its gate; a change with none is returned. The tests, the breach scan and the call-path checks are the gate the handback passed to reach review, never the review. The review is the reading of every changed file whole, and every test whole. A scan may follow a pattern the reading found, to see how far it reaches; the reading goes on regardless, and a scan finding is confirmed by reading the lines it names.
6. **review-choose**: Answer one question honestly, from your reading: is this work a high-quality implementation of the task and its goal? Your verdict follows that answer, and states it. Choose a verdict, or a combination of them:
   - accept: the work is done. A run that ended with no handback is never accepted. Name `--claim-checked` once for each claim, with what you read for it.
   - close: the record ends, and the work is not accepted. Give the reason. Close a record whose work lives on another item or is void: a run's dispatch record, one round of a task that stays open, a duplicate. A task whose own work is not done is returned or rejected, never closed.
   - return: the same session continues, with your corrections. You may edit its documents or its sandbox first.
   - reject: the item goes back to `board-pending`, for a fresh session, with your corrections.
   - follow-up: a new pending item for work the handback left open.
7. **review-apply**: Run the operation of each chosen verdict.

# Closure steps

No closing tail of its own: **review-apply** closes it.

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

**review-scope-verdict**: the end of a review whose scope is files or a diff.

1. Read every line in the scope against the references of **review-code**. The scope has no handback, epic row or builder's gate, so those parts of the step do not apply.
2. Write one finding for each line that fails a check: the file, the line, the check it failed.
3. Hand back the findings. They end with one line of its own: `VERDICT: PASS` where no line failed a check, and `VERDICT: RETURN` otherwise.
4. Run no board operation, and change no file.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- Every verdict and every combination of verdicts is allowed by every policy. The examples below are floors, not limits:
  - accept, then spawn 12 parallel follow-ups for 12 separate imperfections;
  - return to the same session after editing its documents;
  - reject, and respawn on a different CLI or tier.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `TaskStop` — a last-resort force-stop of an unresponsive run. Pass its handle.

## Tooling operations

- `--get-board-item <item-name> [--board-state <state>]...` (`DistroAgentsItems`)
- `--accept-review <item-filename> --claim-checked <text> [--claim-checked <text>]... [--summary <text>]` (`DistroAgentsItems`)
- `--close-review <item-filename> --reason <text>` (`DistroAgentsItems`)
- `--return-review <item-filename> (--message <text>|--from-stdin)` (`DistroAgentsItems`)
- `--reject-review <item-filename> (--message <text>|--from-stdin)` (`DistroAgentsItems`)
- `--follow-up-review <item-filename> <new-item-name> --from-stdin` (`DistroAgentsItems`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- An agent never quits on its own: the system or its parent orders every end — its caller, or whoever its `review-by` names — and a handback's verdict is one of those orders.
- Tooling does the mechanical work; this routine only says what a reviewer may do.

## Verbatim-tests (benchmarks)

- A reviewer accepts, then spawns 12 follow-ups for 12 imperfections in one pass: allowed.
- A reviewer edits the session's documents, then returns it: the same session continues with the corrections.

## Librarian Comments

### Reference

- `reference/board-model.md` — the `board-review` state.
- `magic-team.armed.md` — **wait-never-quit**.
- `myx.distro-agents/MAGIC.md` — "Review and ordered endings", the mechanics.

### Conventions

None.
