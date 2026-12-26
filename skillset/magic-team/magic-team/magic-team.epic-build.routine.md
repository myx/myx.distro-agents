---
type: routine
handback-recheck: yes
references: magic-developer/reference/code-craft.md
references: magic-developer/reference/shell.md
references: magic-tester/reference/code-review.md
executors: magic-team
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
tracking-item: required
runs-at: none
review-by: inherit
deliverables: the readback of the feature and its gaps
deliverables: a test for each statement of the spec, red against live and green on the sandbox
deliverables: the apply report
---
# magic-team.epic-build.routine — the actual procedure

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

`magic-team.epic-build.routine` is the builder's run on one feature. It holds
the four beats of this routine, the build brief, and the apply
tool, ending with the apply report.

Handles: task

## Goals

- Deliver one feature the epic names, by the four beats: readback and gaps, sandbox, gate, apply.
- Build and test in the builder's own scratch, red against live first for the stated reason, then green.
- End with the apply report, so the coordinator closes or narrows the feature from it.

## Scope

- Does: one feature, from readback to the apply report. Any member the coordinator dispatches runs it.
- Doesn't: choose features, or check a gate. The coordinator runs `magic-team.epic-wave.routine` and checks; this routine sends the gate and applies on a yes.

# Opening steps

The Opening steps of the routine it inherits from run first (its session kind's, `magic-team.standalone.routine`). Then:

1. **read-code-craft**: read both code references before any code is written, steps:
   - `magic-developer/reference/code-craft.md`, whole.
   - `magic-developer/reference/shell.md`, where the code is shell or awk.
   - rule: both stand read on every run of this routine. A feature that changes no code reads them anyway, because the gate is judged against them.
   - rule: the handback names these two as read, or says which it did not read and why. A handback that names neither has not shown its reading.

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **readback-and-gaps**: Read the sketch line the feature serves, the feature, its Settled lines and the ground rules that name it. Where the sketch and the epic are silent, send each gap with its proposed reading, before
building that part. Build only the parts the gap does not touch until it is
answered.
   - rule: the readback is taken from the item, never from source. A fact the build needs that the feature row does not state is a gap, sent with its proposed reading.
   - rule: source is where the part is built, never where the item's state is settled. A reading taken from source is named as a gap, and never presented as settled.
2. **sandbox**: Build and test in your own scratch, in the session sandbox. Write a test for each statement of the feature's sketch line and epic row, red against live first for the stated reason, then green. `magic-tester` prepares each of these tests. Where the change touches code, run on the changed copy `AgentsCallPathIsolationCheck`, `AgentsHotPathWalksCheck`, `AgentsWaitCommentsCheck`, `AgentsCommentAttributionCheck` and the breach scan (`AgentsSolidBreachScan.sh --summary <copy root>`), and on live the same. Read every changed file whole, and every test you add or change whole, against `magic-tester/reference/code-review.md`, and fix each finding before the gate.
3. **self-assess**: After implementing, answer one question honestly: did you use and obey the task, the rules and the references, `code-craft.md` and `shell.md` among them? Read the task again and your work against it. Name what you read. An answer short of yes names what is left: fix it, or carry it into the gate as open. The work is not finished before this answer.
4. **gate**: Send the coordinator the conformance gate, as one compact message that
print it with `AgentDispatcherTools.fn.sh --epic-gate --feature <feature-id> --diff-path <path> --statements-file <file> --tests-file <file> [--rulings-file <file>] [--left-undone-file <file>]`; its arguments are the parts this step names. The gate carries the diff path, and each
statement mapped to its file and the quoted code that carries it. It carries the tests, red on live then green.
It carries the call-path checks and the breach scan, each number on the copy beside live's, your code-review findings and their fixes, and your **self-assess** answer.
It carries anything the coordinator must rule, and the economy and
script-writes cases left undone. Nothing else.
5. **apply**: On a yes, apply through `DistroAgentsTesting`, operation `--apply-tool`. Then smoke, the named
tests on live, a queued retest, and the knowledge lines for the librarian
(`AgentLibrarianTools.fn.sh --request-update --kind knowledge ...`, a shell call).
6. **apply-report**: End the run with the apply report, which you write yourself.
No tool fills it and no template is read for it. It carries what was applied, the smoke, the named
tests on live, the queued retest, the knowledge lines, and the time.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- The sketch line the feature serves and its epic row are the full spec, and the sketch wins where they differ: no gap is invented, and a gap is sent at once, one line, with the proposed reading.
- Scratch lives in the session sandbox, inside the workspace; never `/tmp`, `TMPDIR`, `.local/temp`, or a template-less `mktemp`.
- No git outside a throwaway rig, no production host, no secret printed, no `CLAUDE.md` edited, no post as the human-owner.
- After sending the gate, end the turn; never idle in a long `Wait` for the coordinator.
- A mechanical step is one plain run of the tooling; a tool unsafe to use is fixed itself, never wrapped.
- Keep `event-track` current as the routine runs.
- A red test comes before any implementation, and `magic-tester` prepares it. A test written after the change tests the change, not the fault.
- The change answers the sketch line and the epic row it serves. A change that meets its tests but not its sketch line or epic row is returned.
- A build states its failing test as its first step, or names the test already in place.
- The reads and writes a build needs come from the epic's one Permission set, asked at its first dispatch, and that answer serves every build of the epic. A build asks for itself only what that set missed, once, sized to the build's whole work.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.
- `PostHandback` — gives the final report to the session that started you. `outcome` is required. Add `findings`, `unfinished` and `checklist_pending_count`. Then `Wait` until dismissed.
- `Wait` — waits on the session thread, and on any `sources` you add. `RECEIVED` brings the new content. `TIMEOUT` is a normal result: call `Wait` with `mode=continue`. `DISMISSED` ends the run.

## Tooling operations

- `--request-update --kind document|knowledge|skill --target <target> --why <text> (--from-stdin|--from-file <path>) [--reply]` (`AgentLibrarianTools`, at the shell)
- `--slack-send-message <target> [text...]` (`DistroAgentsSlack`)
- `--apply-tool <mark|level|plan|apply> [--repository <repository-path>] [--scratch <scratch-path>] [mark: <namespace>/<package>/<relative-path>...]` (`DistroAgentsTesting`)

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- A builder delivers one feature the epic fully specifies, inventing nothing the epic did not say.

## Verbatim-tests (benchmarks)

- A feature whose spec has a statement with no test written for it is not gated until that test exists, red then green.

## Librarian Comments

### Reference

- `magic-team.epic-wave.routine` — the coordinator that dispatches this routine and checks its gate.
- `DistroAgentsTesting`, operation `--apply-tool` — the one operation this routine applies through on a yes.

### Conventions

- The four beats are readback-and-gaps, sandbox, gate, apply — in that order, every feature, never out of order.
