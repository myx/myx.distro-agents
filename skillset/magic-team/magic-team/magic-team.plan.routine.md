---
type: routine
executors: magic-team
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
requires-session-kind: coworking
input-scan-def: member-work-session --inbox-kinds note
review-by: inherit
deliverables: the plan's pieces, each with an owner and a proof
deliverables: the pieces' order, needs and checks
deliverables: the plan in the task's tracking document, put up for approval
runs-at: none
references: magic-team/reference/rounds-and-conversations.md
---
# magic-team.plan.routine — the actual procedure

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

`magic-team.plan.routine` turns one decided piece of work, smaller than an epic, into a plan the team can approve and run. The plan holds the pieces, their order, who and what each needs, and how each is verified.

Handles: task, project

## Goals

- Give an implementation one approved plan to follow, so no builder invents its scope, its order or its checks.
- Find the risks of the plan before the work starts, not during it.

## Scope

- Does:
  - Plan one task whose goal is decided: a `task-*` item, an approved proposal, or a settled interview piece. Any member runs it, on request.
- Doesn't:
  - Decide what to do (`magic-team.discuss.routine`), plan an epic (`magic-team.epic-intake.routine`), or order the backlog (`magic-team.grooming.routine`).
  - Build anything. An approved plan is implemented by its own dispatch.

# Opening steps

None of its own: the Opening steps of the routine it inherits from run first (its session kind's, or `magic-team.inline.routine`'s when it runs inline).

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **weigh-own-notes**: your scan carries your own notes; weigh those that bear on this work before you start, and leave the rest.
2. **state-the-outcome**: state what the task delivers, before any breakdown, steps:
   - the outcome, as a result someone can see, never as a list of actions.
   - the done criteria: each one a check that can pass or fail.
   - the scope boundary: what is in, what is out, and what must not be touched.
   - the constraints: deadlines, approvals, places, budgets.
   - read the statement back to whoever asked, per **rephrase-and-confirm-before-acting**.
3. **read-the-record-first**: read the sketch line and the epic section the task serves, and the task's item: they are the reference, the sketch first. Then read the `MAGIC.md` of each tree it touches and the help of each tool it uses: they state where the work starts, never what it must reach. Find the sibling the work should match, per the family's existing form. Look at each thing the plan touches: what is already done and checked needs no piece.
4. **break-down-by-outcome**: split the outcome into pieces, steps:
   - name each piece by what it delivers, not by the actions inside it.
   - the pieces together cover the whole scope, and nothing outside it.
   - no two pieces overlap. Each piece has one owner.
   - split a piece again only while it is too big for one work session.
   - read which presets the rig holds before you split.
   - split so that each piece fits the lowest model tier that can do it. How hard a piece is results from the planning, and is never a given.
   - cut each piece into sub-steps by route, per `magic-team.armed.md`'s "Routes of a task". What a plain agent or a duty can do is cut out of a session piece and named in the plan.
5. **order-the-pieces**: put the pieces in an order that keeps the work usable, steps:
   - what others build on comes first. In software, a definition comes before its callers.
   - after each piece, the work stays usable. A piece that breaks it until a later one lands is split or reordered.
   - record each dependency as `blocked-by` on the piece that waits.
   - an order is a claim about the state of the work each piece meets when it runs. Probe each piece against that state, and name every piece you did not probe.
6. **name-what-each-piece-needs**: for each piece, make the best guess its dispatch can carry, steps:
   - the members and expertise, the access permissions, and the tools, worked out from its targets: paths, pages, any text.
   - every piece's access together, as one Permission set of `entries`, one for each place, asked once at the first dispatch.
   - a member asks for the set with `RequestPermission` and `entries`.
   - `magic-coordinator` asks for the pieces' access at the first dispatch, through its own procedure `spawn-one-dispatch`, **spawn-ask-access-once**.
   - the standards it is written to, named in the piece: `magic-developer/reference/code-craft.md`, and `shell.md` where the code is shell or awk. The reviewer's `magic-tester/reference/code-review.md` belongs to the piece's check, beside it.
   - nothing that moves: an open `warning-*` item and a standing note are read by the tooling at the start, never copied into the piece. A piece outlives them by weeks, and a copied warning is read as current when it is not.
   - its route and its model tier, by "Routes of a task" in `magic-team.armed.md`. The size of the piece, the size of the knowledge it needs and its blast radius decide the route. A small change is duty or plain-agent work, even where it changes tooling. A review and a verification are duty work.
   - its verification: the check that proves it done, and the case it must fail on. Agree both with the member who will verify it (`magic-tester` for software).
   - a destructive or irreversible step inside it, marked for confirmation before it runs.
7. **imagine-it-failed**: assume the plan was carried out and failed, steps:
   - each participant names what went wrong, without debate.
   - for each cause worth acting on: add a check, a mitigation or a fallback to the piece it hits, or record the risk as accepted.
8. **check-the-plan**: put the plan to the members whose lens it needs, steps:
   - `magic-architect` for a new structure, dependency or contract.
   - the verifier of each piece for its check: `magic-tester` for software, else the domain owner.
   - `magic-librarian` for the plan's text.
   - a disagreement becomes the no-quorum document, per "The ladder: one rung at a time".
9. **propose-and-route**: write the plan into the task's tracking document, put it up for approval, and name the next flow step, steps:
   - the outcome and done criteria, the pieces in order, each piece's route, model tier, needs and checks, and the accepted risks.
   - for each session piece, its plain-agent and duty sub-steps, or one line that says none fits. The plan carries the measure: the sub-steps cut out for each route, how many have run, and the share of pieces that have one.
   - each piece reaches the board with `handler-routine: magic-team.epic-build.routine` in its own headers. A piece that names no handler is skipped by the start pass for want of a builder, and nothing else adds it later.
   - the document stands alone: the goal, why, the scope, the current state, the next step, the decisions taken and the open points, each a plain present-tense statement. It is a produce under `magic-team.basic.md`'s "Relay, direct, produce", so a session restarted a month later continues from it alone.
   - a plan that binds the team, or needs the human-owner's go, goes through `magic-team.proposal.routine`.
   - otherwise the session's own parent approves it, per "The ladder: one rung at a time".
   - the next flow step, by outcome:
     - **approved** — each piece is handed to `magic-coordinator` for the board, per Closure step 2. The duty's start moves it from `board-pending` to `board-running`. Then `magic-team.verify.routine` on each piece claimed complete.
     - **returned with a choice to make** — `magic-team.discuss.routine`.
     - **returned because the ask is unclear** — `magic-team.interview.routine`.
     - **a fact missing** — `magic-team.investigate.routine` for the thing itself, `magic-team.research.routine` for outside sources.

# Closure steps

1. **closing-reflection**: reflect on how the planning went: a piece that would not split, a dependency found late, a risk nobody named. A pattern with no written rule behind it becomes a `reflection-*`.
2. **hand-off-approved-pieces**: each approved piece is handed to `magic-coordinator` with `post-inquiry`, for the plan's own item where the plan has one, else for the board. The hand-off carries the whole access need from **name-what-each-piece-needs**. `magic-coordinator` asks it as one set at the first dispatch. `magic-coordinator` creates it with `--grooming-create-pending`, as a `task-*` item in `board-pending` carrying `approved-by`/`approved-at` and `spawned-by` the plan's item. Approving a plan is not a go to start it.

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

None.

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- The executing member is permitted and obliged to execute every step exactly as written, in order.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- Each round follows **run-a-round** and **stop-or-go**.
- **Plan, never build.** No piece starts during planning. An experiment the plan needs is filed as `magic-team.investigate.routine` work.
- **Every piece is checkable.** A piece with no check that can fail is not ready for the plan.
- **The whole scope, and only it.** A piece outside the stated scope is filed as a proposal, never planned in.
- **A gap is asked, not filled.** A fact the plan needs and nobody holds goes to `magic-team.investigate.routine`, `magic-team.research.routine` or the owner, never into a guess.
- **Planning aims at tasks simple enough to need no session.** A task whose parts take different routes is split, and each part gets its own dispatch.
- **One planning document kind serves a backlog, an epic, a sprint, a release and a plan, by its mode.** A mode that deserves a name and a prefix of its own extends planning. A topic word is never part of a type.
- A mode sets the scale, the measure and the goal of the routine that works the document, never the goal of the product planned.
- Every mode follows one round: close the gaps, identify the goals, agree the deliverables and expectations, set the constraints, decompose, structure the plan.
- A plan has one of two shapes: ordered with dependencies, or waves capped by the number of runs that can work at once.
- Planning becomes a plan on approval and is then dispatched. A plan is patched in place or returned to planning.
- A dispatch made during planning hangs off a named gap.
- The planning document keeps the next wave assembled: each task with its route, preset, effort and model tier.
- A planning document holds its tasks itself. It refers to vault documents, never to a task of one moment.
- Every exchange that decides something is kept as a `transcript-*` with `--append-transcript --transcript-name`. Waiting follows **wait-never-quit**.
- Goal-directedness: plan the stated task. Other work found on the way is recorded quickly, not planned now.
- A planning document's frontmatter `status` is `preparing` while the plan is drafted, `running` when it goes up for approval, `done` when every piece is done, and `closed` when it is retired; write each change with `--upsert-vault-planning <planning-item> --edit-patch-from-stdin`.

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- `ConfirmReadback` — asks a person to confirm what you understood, and waits. Pass `to`, `question`, `understood`, `source` and `will_do`. The `VERDICT:` is yes, no or correct.
- `RequestPermission` — asks for the access a task needs. Pass `refusal_id`, `reason`, `task_ref` and `entries`, one entry for each place.
- `SendMessage` — posts one message. Pass `message`, `to` and `address_to`. A sentence over 25 words or a semicolon returns a CORRECTION: shorten it and send again. The result gives the ts to `Wait` on.
- `SessionTranscriptAppend` — appends one line, `note`, to this session's transcript. It names no file. The verbatim record stays `--append-transcript`.
- `PostHandback` — gives the final report to the session that started you. `outcome` is required. Add `findings`, `unfinished` and `checklist_pending_count`. Then `Wait` until dismissed.

## Tooling operations

- `--upsert-vault-planning <planning-item> --edit-patch-from-stdin` (`DistroAgentsItems`) — writes the planning document's frontmatter `status` at each change of stage.
- `--append-transcript --speaker <speaker-name> --timestamp <ISO-UTC-date-time> (--message <text>|--from-stdin|--from-file <path>) --transcript-name <transcript-file-name> [--create]` — the named `transcript-*` this routine keeps. `SessionTranscriptAppend` takes a note line.
- `--upsert-inbox-reflection [--team-member <member>] <item-filename> [--from-member <member>] [--include-processed] [--edit-patch-from-stdin|--from-file <path>|--upsert-from-slots]` (`DistroAgentsItems`)
- `--upsert-inbox-inquiry <target-member> <item-filename> [--include-processed] [--from-file <path>]` (`DistroAgentsItems`)
- `--grooming-create-pending <item-filename> --owner-header-value <value>` (`DistroAgentsItems`) — `magic-coordinator` only
- `--get-board-item <item-filename>` (`DistroAgentsItems`)
- `ThisSession`, operation `routine-run-inline`, with `routine`

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- (draft) This routine exists so that every task smaller than an epic starts from one approved plan. The plan is whole in scope, ordered so the work stays usable, and checkable piece by piece.

## Verbatim-tests (benchmarks)

- (draft) A piece would leave the work unusable until the next piece lands. The plan splits or reorders it, so each step leaves the system working.
- (draft) A piece has no check that can fail. The plan is not proposed until the piece has one.
- (draft) The plan is approved. Nothing is built until a dispatch is given the go.

## Librarian Comments

### Reference

- `magic-team.epic-intake.routine` — planning for an epic, above the threshold where waves and lanes are needed.
- `magic-team.verify.routine` — runs the checks this plan names.
- `magic-team.proposal.routine` — approval for a plan that binds the team.

### Conventions

- **state-the-outcome**, **order-the-pieces**, **imagine-it-failed** and **propose-and-route** are the steps other routines may cite by name.
