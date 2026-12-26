---
type: routine
handback-recheck: yes
references: magic-tester/reference/code-review.md
references: magic-developer/reference/code-craft.md
references: magic-developer/reference/shell.md
executors: magic-coordinator
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: standalone
tracking-item: required
runs-at: none
input-scan-def: work-duty --session-id {{session-id}}
wait-sources: inquiries:{{team-member}}
review-by: inherit
deliverables: each chosen feature dispatched to a builder, and each gate checked
deliverables: each closed item moved to the epic's Done
deliverables: the epic and its state document current
---
# magic-team.epic-wave.routine — the actual procedure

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

`magic-team.epic-wave.routine` is the run's loop. It chooses the next features
by the order of work, dispatches each to a builder, and checks every gate. It
keeps the epic and the state document current until the epic is done.

## Goals

- Move the epic forward by waves. Choose by the order of work, dispatch at most
  as many builders as economy allows, and check every gate before any apply.
- Rule each gap by the plans, or ask the owner only when only he can decide. The plans are the sketch the epic implements, which judges, and the epic, which carries the details.
- Move each closed item to the epic's `## Done` section through the tooling, and keep the run's state document current.

## Scope

- Does: choose, dispatch, check gates, rule gaps, move closed items to `## Done`, remind the owner, and hand off the tail to the next epic.
- Doesn't: build. A builder runs `magic-team.epic-build.routine`; this routine checks its gate and reports.
- Doesn't: close the epic. `magic-team.epic-close.routine` does that when every feature is done or moved.

# Opening steps

The Opening steps of the routine it inherits from run first (its session kind's, `magic-team.standalone.routine`). Then:

1. **write-the-duty-list**: Write the wave's recurring duties to your `CheckList`, one item each:
   - choose the next features.
   - dispatch the builders.
   - check the gates.
   - rule the gaps.
   - set the status.
   - keep the state current.
   - remind the owner.

   Every wave starts from that list.

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **choose-next-features**: Choose the next features by the epic's order of work, reordered as the epic goes, by effect and by the owner's word.
2. **dispatch-builders**: Put each chosen feature on the board as a builder task, steps:
   - write one task per feature (`--grooming-create-pending`), owned by its builder member. Its body names the routine (`magic-team.epic-build.routine`), the tracking document (the epic file and the feature id) and the executor.
   - move a feature that must wait for others to `blocked` (`--grooming-to-blocked`), with `blocked-by` naming their tasks. The features of one wave stay pending together, so they run in parallel.
   - carry the intake's whole access need into the first task's body, so it is asked once for the whole epic.
   - leave the start to the tooling: the owner's duty takes a pending task. Never spawn a builder by hand.
3. **check-gates**: Check each builder's gate before any yes, and answer yes, yes-with-changes, or no. Most yeses come with one change; name it. Steps:
   - check every line of the gate against the sketch line the feature serves and the epic's Settled lines. Where they differ, the sketch wins. The code as it stood before is no reference.
   - read every changed file whole, and every test it adds or changes whole, yourself against `magic-tester/reference/code-review.md`, its checks run one finding each. Its rules are `magic-developer/reference/code-craft.md` and, for shell and awk, `magic-developer/reference/shell.md`. The builder's own account of its code is no review of it.
   - read the gate's call-path and breach-scan numbers against live's: a number worse than live's is a finding.
   - rule: a finding of the code review, or a number worse than live's, is a no. The yes is what lets the builder apply, so code lands only reviewed.
4. **rule-gaps**: Rule each gap the builder sends by the sketch, then the epic, or ask the owner when only he can decide; send the ruling back at once. A gap where the sketch is silent or wrong goes to the owner, who updates his sketch.
5. **inject-mid-run**: On a mid-run request from the owner, inject it into a
feature in work when it is small and near. Otherwise add it to the next epic's
input.
6. **set-status**: After each accepted apply, move the closed item to the epic's `## Done` section through the tooling (`--epic-update <epic-file> --set-status <feature-id> done`). There it is one line: its id and what holds now. An open item keeps only its open work and owner.
7. **keep-state-current**: Keep the run's state document current — the features in work, the gates open, the owner's rulings. The document stands alone: the goal, why, the scope, the current state, the next step, the decisions taken and the open points, as plain present-tense statements, so the next run continues from it alone.
8. **fresh-builder**: Start a fresh builder when the last one's context has grown large; a long builder's context is never reused for speed.
9. **remind-owner**: Remind the owner of his own steps (a commit, a review, a rig update) by Slack DM (`SendMessage`) when each falls due.

# Closure steps

Run inline: none. Run as its own session: none of its own.

# Routine's local procedures

Named procedure blocks, called by name from `# Steps`. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- The coordinator asks one Permission set for the whole epic, at the first dispatch. A builder asks for itself only what that set missed.
- Every gate is checked line by line, and its diff read against the code rules, before any yes. A yes that was not checked is a fault.
- A gap is ruled by the sketch and the epic alone where they decide it, the sketch first. Only a decision
  the owner alone can make reaches him, and it becomes a Settled line at once.
- A difference between a feature's result and the code as it stood is the feature's work. It is never a finding against the feature.
- Never edit the epic by hand: open items and rules go through `--epic-update`.
- The tail is postponed, never dropped: what does not finish goes to the next epic's input.
- Keep `event-track` current as the routine runs.
- Each wave starts from the `CheckList`: every recurring duty is set to pending, and marked done as the wave finishes it.
- The epic's frontmatter `status` is `running` while a wave works it and `done` when its last feature is closed or moved; write each change with `--upsert-vault-epic-blueprint <epic-item> --edit-patch-from-stdin`.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `CheckList` — your work queue. Pass the whole list every call, each item with `content`, `status` and `activeForm`, and one item `in_progress`. A call with no `todos` reads the list.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on. A reminder to the owner goes to `human-owner`.
- `AskQuestion` — asks one person one question, and waits in the same call. Pass `to` and `question`. Add `select` with `options` for a closed answer, and read the `VERDICT:` line.

## Tooling operations

- `--epic-update <epic-file> --set-status <feature-id> <status>` (`AgentDispatcherTools`)
- `--upsert-vault-epic-blueprint <epic-item> --edit-patch-from-stdin` (`DistroAgentsItems`) — writes the epic's frontmatter `status` at each change of stage.
- `--epic-update <epic-file> --add-settled <feature-id> <text...>` (`AgentDispatcherTools`)
- `--grooming-create-pending <item-filename> --owner-header-value <member> (--upsert-from-stdin|--upsert-body:<text>)` (`DistroAgentsItems`)
- `--grooming-to-blocked <item-filename> --from-state:pending --owner-header-value <member> --header:upsert:blocked-by:<item-names>` (`DistroAgentsItems`)
- `--state-note-upsert [--from-file <path>|--edit-patch-from-stdin]` (`AgentDispatcherTools`), the content on stdin where no option is given
- `--state-note-read --team-member magic-coordinator` (`AgentDispatcherTools`)
- `SendMessage` (`to`, `address_to`, `message`): one message to any target. `DistroAgentsSlack` `--slack-send-message` for `--text-group`, `--update-ts`, `--identity-bot` or a file.

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- A wave moves the epic forward by dispatching builders and checking gates, never by building with its own hands.

## Verbatim-tests (benchmarks)

- A gate whose one statement is not built where the spec says is answered no, even when every other line checks out.

## Librarian Comments

### Reference

- `magic-team.epic-build.routine` — what a dispatched builder runs.
- `magic-team.epic-intake.routine` — what hands this routine the epic.
- `magic-team.epic-close.routine` — what closes the epic once every feature is done or moved.

### Conventions

- The wave loops and the intake reads once. A mid-run request is injected small-and-near, else postponed; never both.
