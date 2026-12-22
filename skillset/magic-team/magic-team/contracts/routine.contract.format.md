---
type: routine
executors: <team-member-or-magic-team>
maintainers: <group, e.g. magic-coordinator, magic-librarian, magic-architect>, human-owner
invitees: <only if this routine has genuine multi-member sessions>
requires-session-kind: <standalone|coworking>
---
# <owning-member>.<short-name>.routine — the actual procedure

Normative contract: this file's own `# Contract` section, at its end. Where it and the skeleton disagree, `# Contract` wins. `# Contract` is not part of the skeleton and is not copied.

## Contents

- Summary
  - Goals
  - Scope
- Opening steps
- Steps
- Closure steps
- Routine's local procedures
  - `<local-procedure-name>` — [goal+intent short summary]
- Routine's local rules
- Routine-specific tooling
  - Harness tools
  - Tooling operations
  - Gaps
  - `--operation-name` Operation Reference
- Maintainer Notes
  - Verbatim-goals (intents)
  - Verbatim-tests (benchmarks)
  - Librarian Comments
    - Reference
    - Conventions
- Contract

# Summary

[One short sentence, names the routine.]

## Goals

- [Compact narrative, still detailed.]

## Scope

- Does:
  - [...]
- Doesn't:
  - [...]

# Opening steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

[The steps that open this routine's run, before `# Steps`, in the same shape as `# Steps`. The Opening steps of the routine of this routine's session kind run before them.]

1. **[opening-step-one-name]**: [Opening step one.]

# Steps

Exact instructions. Execute in order, every step, literally as written — not less, not more. If a step cannot execute as written: escalate it, and never skip it silently.

1. **[step-one-name]**: [Step one. Every step carries a name in this shape — what it does, never where it sits; unique within the file.]
   - goal: [What this branch is for. Optional, may be several, goes first, never executed.]
   - rule: [A rule in force only inside this branch, only once it is entered. Order-independent, grouped before the steps.]
   - step: [Step-one sub-step 1, ordered.]
      - rule: [Same grammar at any depth.]
      - step: [Deeper sub-step, ordered.]
   - step: [Step-one sub-step 2, ordered.]
   ...
2. **[step-two-name]**: [Step two, whose nested lines are all the same kind — so the kind is declared once here instead of prefixing each line,] steps:
   - [Sub-step 1, ordered.]
   - [Sub-step 2, ordered.]

# Closure steps

[If `# Steps` already ends with an identifiable closing tail, relocate it here verbatim. If not, state that plainly plus a pointer to whatever actually closes this routine. Either way, a handback to the routine's own parent carries what was agreed, per "The ladder: one rung at a time".]

1. **[closure-step-one-name]**: [Closure step one — runs only after `# Steps` and everything it extended/dispatched/spawned have finished.]

# Routine's local procedures

Named procedure blocks. Steps above call them by name. Not separate routines — not visible outside this file.

## `<local-procedure-name>` — [goal+intent short summary]

Steps:
1. [...]

# Routine's local rules

All statements apply at the same time, always. These rules override a participant's own general `.armed.md` rules while this routine is active.

- This routine's own executor is permitted and obliged to execute every step exactly as written.
- Participants obey this routine's own rules over their normal `.armed.md` rules while participating.
- A participant's disagreement, where this routine needs the group's agreement, follows "The ladder: one rung at a time". No quorum becomes the no-quorum document, sent up the same way.
- [...]

# Routine-specific tooling

Every harness tool and `magic-tooling` operation this routine uses. A harness tool is called by its own name. An operation is called through the harness tool of its tool file, with `operation` and `args`. Its behaviour is read with `--member-help`. Steps use its name only.

## Harness tools

- [`ToolName` — what the routine uses it for, and the detail a run needs to call it right the first time.]

## Tooling operations

- [`--operation-name <args>`]

## `--operation-name` Operation Reference

[Only what the operation's own help, read with `--member-help`, does not carry. Omit this subsection where the help carries it all.]

## Gaps

[Only where the routine needs a planned tool the implementation lacks. Omit this subsection otherwise.]

- [**GAP** the planned tool, its epic item, and what the run does until it exists.]

# Maintainer Notes

Used to check this file's own definitions against its own goals when it is updated, assessed, or tested — resolved against the whole skillset, not this file alone. **IMPORTANT**: not applied during normal work!

## Verbatim-goals (intents)

- [Abstract goal statement, for conflict testing.]

## Verbatim-tests (benchmarks)

- [Concrete edge-case test.]

## Librarian Comments

### Reference

- [...]

### Conventions

- [...]

# Contract

- Frontmatter keys:
  - mandatory: `type:`, `executors:`, `maintainers:`, `invitees:`, `requires-session-kind:`, and the autorun key `runs-at:`.
  - optional: `access-control:`, the requirement keys `tracking-item:`, `operations:` and `start-context:`, `routine-lock-document:`, `input-scan-def:`, `review-by:`, `security-tier:`, `deliverables:`, `cache-prefix:`, `skips-inherited:`, and the autorun key `runs-after:`. No key says that a routine takes arguments. `--manager-routine-list` prints, per routine, its `executors:`, whether its `requires-session-kind:` is `coworking`, and the title line below -- nothing more.
- `type:`
  - `routine`: a routine is told from any other document by what it says of itself.
- `requires-session-kind:` (mandatory)
  - The session kind the routine runs inside, one entry of the list the tooling owns. It is `standalone` (one member's session) or `coworking` (members working together in one session). Both are sessions with a session thread. `ad-hoc`, a task with a handback, is a start and never a kind.
  - Absent is invalid, and nothing is guessed from silence: a routine without it is refused by the validator and by the spawner.
  - Naming a kind makes the routine inherit from the bundled routine that defines the kind (`magic-team.coworking.routine`, `magic-team.standalone.routine`). It is one level, never a chain, and no routine names another routine as its parent. The Opening steps of the kind's routine run first, then the routine's own. The routine's `# Steps` are its own and never inherited. The routine's own Closure steps run first, then the kind's. The kind's local rules and its tooling block apply too. A key the routine leaves out takes the kind routine's value. For example, `executors:` of the coworking routine is `magic-coordinator`, a default and not a rule.
  - `skips-inherited:` (optional) names, comma-separated, steps of the kind's routine that do not run for this routine. A step of a kind's routine is a section under its `# Opening steps` or `# Closure steps`, named as the step (`## session-start`, `### declare-session-type`). The tooling then excludes it by its name. The mix-in never re-adds them; the declaration is read by the tooling, and prose in `# Routine's local rules` does not stand in for it.
- The requirement keys (all optional; a key left out means `any`). A requirement is one fact the tooling decides alone, with no agent judgement. A requirement it cannot decide is a comment, and stays in the prose. One evaluator reads the declaration at three sites: on save, at spawn, at routine start. It returns one of four dispositions, the four verbs, in this order:
  - `validate`: the context supplies it, and the routine proceeds.
  - `automate`: the tooling supplies it, with no judgement, and records what it did.
  - `help`: the tooling asks the one party who can supply it.
  - `reject`: nothing above applies, and the refusal names what was missing and the route. Nothing falls through to ok.
  - `tracking-item: required | optional | forbidden`: decided from the item the dispatch record names. `validate`: the value is one of the three words. `automate`: at spawn, `required` with none attached creates the item and records its name on the dispatch. `help`: a start inside a session that is already running (joined, inline) cannot be given an item by the spawner. So the session's coordinator is asked to create it, by an inquiry in its inbox naming the routine. The start goes on with a warning kept on the run's record as `start-warning: tracking-item ...`, counted from the records. `reject`: `forbidden` with an item attached.
  - `operations: <operation prefixes the steps need>`: decided against what the acting member holds, and REPORTED, NEVER ENFORCED. `validate`: each prefix exists and the declared executors can hold it. `automate`: nothing, as a permission is only ever passed by a holder. `help`: an executor that cannot hold a prefix. The finding names the operation, the member and the routine, and the permission ask that is the route. `reject`: a prefix no member session may hold, such as `--manager-*`, said plainly as a wall; the console runs it. A mismatch the routine's own tooling list narrows by an annotation (`— \`magic-coordinator\` only`) is not a fault. It is not overridable.
  - `start-context: inline | spawned | any`: `inline` runs only inside another run, `spawned` only as a run of its own, `any` either way; a joined start counts as `spawned`. `validate`: the value is one of the three words, and the Closure steps carry a closure line for each mode it allows, `Run inline:` and `Run as its own session:`. `reject`: at start, a start the routine does not allow, before any step runs, naming the start to use.
- `routine-lock-document:` (optional)
  - `inbox:<member>:<note>.md`, a note in the inbox of a named member. Where `<member>` is the macro `{{team-member}}`, it is the inbox of the member of the start. The lock is then one for each member who runs the routine, never one note they contend on. A routine that runs another inline names that one's lock too, the documents separated by commas. The spawner locks it while it starts the routine, or the start fails. It adds the document to the dispatch, with the instruction to update it, and gives it back when the session ends. Participants never lock or unlock. Any participant of the locked session updates the locked document with `--update-routine-state` (ThisSession, `DistroAgentsSession.fn.sh`). That operation knows the session's routine and its locked document, and takes no routine name or path. Each update is committed, and pushed where a git remote is set, before the tool returns. A routine that locks lists that operation in its tooling block. It does not run in a workspace without team-data setup.
- `input-scan-def:` (optional)
  - One repeatable line for each scan: `input-scan-def: <scan> [--option value ...]`, or `input-scan-def: none` alone. `<scan>` is a scan of the tooling: `client-sweep`, `grooming`, `member-work-session`, `morning-review`, `permission-escalation`, `routine-coworking-session`, `sweep`, `work-duty`. The spawner runs the input scan of that name with the team member of the start, then the options as written. A value which exists only at session time is a macro, `{{<option-name>}}`. It ranges over the five names of the common option set: `team-member`, `session-id`, `spawn-id`, `select-workspace`, `tooling-origin`. The spawner runs the scans at start, in the order written, after the routine's lock, with no instruction to an agent. It saves the results to `input/input-scan.md` of the session sandbox: one scan as it is, several each under `## input scan: <scan>`. It names them in the brief. A routine declares only its own scans; a routine it runs inline brings its own. An explicit `none` runs no scan, where the routine's kind routine declares one. No routine calls its scan: an input scan is an operation of the tooling, not of an agent.
  - One option is the spawner's own, `--wait <seconds>` (whole seconds, 1 or more, once on a line; the scan is not given it): `input-scan-def: <scan> --wait 300`. A scan whose report is empty is waited on for up to that many seconds. This happens at the start, before the lock and sandbox; the starting record and live block are already written. Empty means nothing in it but headings, `(none)`, `scope:`, `cap:` and `0 open board items of ...` lines and `no new ...` notes; any other line is input. The wait reads, at every pass, the sources the routine declares in `wait-sources:`, else its member's own inbox. The scan is run again at each wake, and once when the time is out. If nothing came the start ends with no spawn, no lock, no record and one line saying so. With input present the start goes on at once, after the scan's own collect window gathered what arrived together (`WAIT_COLLECT_SECONDS` in the work-duty scan). The report the wait last made is the one the start saves. `validate`: the value is whole seconds, 1 or more, and the option is given once.
  - The scan is the only way inbox items reach a session's dispatch. It pulls them by kind: the active inquiries, the notes, the reflections and the other items, each a section of the report. `work-duty` takes reflections only while the schedule's `learning` flag is on. `member-work-session` takes `--inbox-kinds <note,inquiry,reflection,other>`, comma-separated, and pulls those kinds alone, all four where the line names none: a routine that needs its member's notes and nothing else writes `input-scan-def: member-work-session --inbox-kinds note`. A routine with `input-scan-def: none` gets no inbox item. A routine's steps say what to weigh among the items its scan pulled, and never list the inbox to pull more: the member-facing `--list-inbox-items` takes `--type` and serves a person's look, never a dispatch.
- `review-by:` (optional)
  - Whether the run's dispatch item is reviewed. `inherit`, the default and written explicitly, has the review follow where the run reports to (`reports-to:`). `none` disables it, and the item closes straight to processed with `review: none` in its Decisions. Any other value names the reviewer, in the forms `--review-by` takes. A reviewer the caller of the spawn names stands, as the more specific.
- `security-tier:` (optional)
  - The tier every session of the routine records: `private`, `system`, `shared` or `public`. A spawn's own `--security-tier` stands ahead of it.
  - A routine that names none takes the value of its kind routine. The kind routines hold the defaults: `shared` for `coworking` and `system` for `standalone`.
  - A word that is none of the four stops the spawn, and the refusal names the four.
- `deliverables:` (optional)
  - What the routine's steps produce, one item a line, the key repeated: `deliverables: <item>`.
  - The tooling copies the lines of the routine in force onto its item as the item enters review, and into its handback. The reviewer judges the item against them.
  - A routine that declares none takes the lines of its kind routine. A kind routine's lines therefore reach every routine of its kind that declares none.
  - `validate`: no item holds `;`, the character the review joins the items by. `reject`: an item that holds one, and a routine that also declares `review-by: none`, since its item closes with no judge. Both are asked at save and at spawn.
- Overriding a refusal. An override is a permission, never a flag the acting member passes to itself. It is the grant of the tool `override` for the target `<requirement>:<routine file>`. It is asked through the chain that grants everything else, one requirement at a time. A member gives it only from what it holds, by an explicit pass, never wider or longer than its own. A start it lets through is kept on the run's record (`override:`) and on the dispatch item's `## Decisions`. `operations` is not overridable.
- `includes:` (optional)
  - One line for each routine whose sections this routine takes in whole: `includes: <routine file name>: <section>, <section>`, the sections being `Steps`, `Routine's local procedures`, `Routine's local rules` and `Routine-specific tooling`. The mix-in engine puts each after the routine's own section of that name, under the heading `<section> of <routine>`. It does so wherever the routine's text is read: `--get-routine-text`, the brief, the cached prefix. Nothing is copied, so the rules stand in one place. `validate`: the routine file is one file of the skillset and holds the section.
- `wait-sources:` (optional)
  - The sources a run of the routine waits on besides its scans, for `ThisSession`, operation `idle-wait`. The words are `inquiries:{{team-member}}` (the inquiries of the own inbox) and `board:<state>`, which the wait reads at every pass. An item arriving in them wakes the run within seconds.
- `cache-prefix:` (optional)
  - How far the cacheable prefix of a spawn of this routine reaches. `armed`, the default, is the member's armed floor alone, for a routine that runs rarely. `routine` adds the routine's own instruction and reference, for a routine that runs often, so its runs share them. `extended` is `armed` and the Member+ layer: the member's reference files, merged by section to the third level of headings. They come right after its armed content, one copy that every such session of the member shares. A work-duty is `extended`. Its routine travels in its dispatch, where it caches across the member's work-duty runs. The member's reference files stand in the Member+ layer ahead of it. Any other value is refused by the validator, and the spawner writes the value on the run's record.
- `references:` (optional)
  - The rule documents the routine's work needs, one a line, the key repeated: `references: <member>/<file>`, such as `references: magic-developer/reference/code-craft.md`.
  - A run gets each file whole in its first message, so the rules are in its context when its work starts. A run whose first message cannot carry them is told their names with the routine's steps.
  - The recheck below names them.
- `handback-recheck:` (optional)
  - `yes` turns a run's first handback back. The rejection repeats the task, names the routine's `references:`, and asks the maker's and the reviewer's question: did the work honestly use and obey the task, the rules and the references, and is it honestly a high-quality implementation of the task and its goal.
  - The handback goes through only with the sentinel the rejection named, as the run's confirmation that it checked. The sentinel is known from the rejection alone.
  - The routines that build and the routines that review declare it.
- `runs-at:` (optional) and `runs-after:` (optional)
  - The autorun keys. A routine without `runs-at:` runs on demand only, as `runs-at: none` says: most routines run so. `runs-at: <days> <HH:MM>` or `runs-at: none`: days are `workdays`, `weekend`, `daily` or a list such as `mon,thu`, the time in the team schedule's zone. An explicit `none` says the routine never auto-runs, so a reader tells a routine that never auto-runs from one nobody has considered yet. `runs-after: <routine>` is a key of its own and names the one routine this one follows.
  - `runs-at:` other than `none` beside an `executors:` that is `magic-team`, `*` or nothing, its own or its kind routine's, is refused by the validator. The autorun starts no routine whose executors is any of those, so the pair would start nothing.
- `access-control:` (optional)
  - The routine's grants and refusals to its participants while a session runs it, ending with that session: one line of comma-separated rows `<member|executors|participants>:<verb>:<value>`. The verbs are the `project.inf` ones: `allow-read`, `allow-write`, `allow-tool` and their twins `deny-read`, `deny-write`, `deny-tool`. A path value (read, write) is a glob, relative to the workspace or absolute, %-escaped as a tracking document's `allows`; a tool value is `<tool>[:<target>]`. All denies together override all allows together; only the human-owner holds everything.
  - Allow rows are approved by its `maintainers:`. `cred` and `spend` rows stand only with `human-owner` among them; without him, any other row stands only when a maintainer holds it. A deny row needs no approval.
  - It may also name the checkpoint operations, `executors:allow-tool:--executor-checkpoint-push`, `--executor-checkpoint-rewind` and `--executor-checkpoint-exit`, for a routine of a single participant. `validate`: only with `requires-session-kind: standalone`, one executor and no invitees, and no other `--executor-` operation. A verb outside the six, a row of a wrong shape, and the retired keys `allows:` and `denies:` are refused. The answer names the key to write.
- `# <owning-member>.<short-name>.routine — the actual procedure`
  - The file's own title line, before `# Summary` — every existing routine file carries one.
  - The title is the file's own name minus `.md`: a routine is named by its file, never by an identity of its own.
  - The `<short-name>` is a routine type word. `work-duty` names the duty routine (`*.work-duty.routine.md`). `off-duty` names the out-of-hours duty routine (`*.off-duty.routine.md`), which the schedule starts where a work-duty is not allowed. `epic` names an epic's routine (`*.epic.routine.md`), which carries the epic's own step list as its `# Steps`. Both are runnable routines, the same path as any other `*.routine.md`: resolved by `--routine`, started by `--spawn-session`, autorun where they declare `runs-at`. An ad-hoc child of either session inherits its parent's cache-prefix.
- `# Summary`
  - One short sentence, names the routine.
  - `Handles: <type>, <type>` — the board item types this routine runs the next iteration of, where it runs any.
  - `## Goals`
    - Compact narrative, still detailed.
  - `## Scope`
    - What it does.
    - What it deliberately doesn't do.
- `# Opening steps`
  - Same shape/discipline as `# Steps`. Runs before `# Steps`, after the Opening steps of the routine of the session kind the routine names.
- `# Steps`
  - Exact instructions, execute in order, literally as written.
  - A step that can't execute as written: escalate it, and never skip it silently.
  - A routine that produces or updates a tracking document says, at the step that does it, both when to update the document and that it must stand alone. Standing alone means the goal, the reason, the scope, the current state, the next step, the decisions taken and the open points, each a plain present-tense statement. The document is a produce under `magic-team.basic.md`'s "Relay, direct, produce".
  - Exact steps as nested lists. Nested lines follow `magic-team/reference/skill-folder-model.md`'s nested-item grammar (`goal:`/`rule:`/`step:`).
  - Every root-level step carries a name, in the established shape: `<N>. **name-of-meaning**: …` — names what the step does, never where it sits. Unique within the file.
  - A step is referred to by its name, not its number alone — inside the file and from any other file. A step with no name can only be pointed at by position, and position is the first thing an edit changes.
  - Applied as each routine file is next touched, not as a sweep.
- `# Closure steps`
  - Same shape/discipline as `# Steps`.
  - Runs only after `# Steps`, and everything it extended/dispatched/spawned, have finished. It ends with a handback to the routine's own parent carrying what was agreed, per "The ladder: one rung at a time". The Closure steps of the routine of the session kind the routine names follow its own.
  - An already-existing closing tail in `# Steps` relocates here verbatim — no invented content.
  - No closing tail of its own: state that plainly, plus a pointer to whatever actually closes it.
  - Sequencing: `magic-team/reference/skill-folder-model.md`'s own "Routine" entry.
- `# Routine's local procedures`
  - Named procedure blocks, `## <local-procedure-name>`, called by name from `# Steps`.
  - Not separate routines.
  - Not visible outside this file.
- `# Routine's local rules`
  - All statements apply simultaneously.
  - Override a participant's own general `.armed.md` rules while this routine is active.
  - Executor is permitted/obliged to execute every step as written.
  - Participants obey this routine's own rules over their normal ones.
  - A participant's disagreement, where the routine needs group agreement, follows "The ladder: one rung at a time".
  - Any other rules, exceptions, overrides.
- `# Routine-specific tooling`
  - Every harness tool and `magic-tooling` operation this routine uses — not more, not less.
  - `## Harness tools`
    - Each harness tool the steps call, by its own name, with the detail a run needs to call it right the first time. Absent where the routine calls none.
  - `## Tooling operations`
    - List, with argument syntax.
  - `## <--operation-name> Operation Reference`
    - Only what that operation's own help, read with `--member-help`, does not carry. Absent where the help carries it all.
  - `## Gaps`
    - Each planned tool the routine needs and the implementation lacks, as `**GAP**`, with its epic item. Absent where there is none.
- `# Maintainer Notes`
  - Not part of a participant's own instructions.
  - `## Verbatim-goals (intents)`
    - Abstract goal statements, for conflict testing.
  - `## Verbatim-tests (benchmarks)`
    - Concrete edge-case tests.
  - `## Librarian Comments`
    - `### Reference`
      - Pointers, folded in from any `.reference.md`.
    - `### Conventions`
      - This file's own conventions.
