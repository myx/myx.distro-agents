---
maintainers: magic-librarian, magic-coordinator, magic-architect, human-owner
---
# vault-item.planning — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document opens with a frontmatter block, which the typed writer stamps. `sh-lib/team-data/AgentsDocContract.registry` registers the kind by the name pattern `planning-*.md`.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules
  - Checks owed

# Summary

A planning document is the recurrent work document of one planning cycle. It closes the cycle's gaps, states the goals and the deliverables, sets the constraints, orders the work and records what is settled. `planning-20261109T0000Z-sprint.md`, the sprint starting 2026-11-09, is the first document of this kind, and the shape below is stated from it.

A planning round always runs the same way. It closes gaps, identifies goals, agrees deliverables, sets constraints, decomposes, then structures the plan. The sections below follow that order, so an open gap stands above the work that waits on it.

Planning is one kind with modes: a mode deserving its own name and prefix extends planning, and `epic-blueprint` is the epic mode's name. No prefix extends planning in the tooling yet, so this contract governs the `planning-*` documents alone.

# Contract

- Kind `vault-item.planning`: store vault, type word `planning`.
- Filename: `planning-<YYYYMMDD>-<matter>.md`, in the vault. The date is the cycle's start date, so a sprint's Monday.
- A document names this contract in `document-contract`, with the value `vault-item.planning`. The writer fills it where missing, with `type` beside it on every write.
- Constraint: the Kind line above registers the type word `planning` in the vault's type table, which `AgentsToolsDocValidateVaultTypes` reads from every `vault-item.*.contract.format.md` in the skillset. So the generic `--upsert-vault-item` refuses a `planning-*` name, and only `--upsert-vault-planning` writes it. `DistroAgentsItems` routes `--upsert-vault-planning` to that writer.
- A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is held by a reader, and no check holds it.

## Keys

`presence`: `required` is present on every document of the kind; `optional` is present when it applies. `writer`: `member` is written by a member; `tooling` is never written by a member. `either` is filled by the tooling where missing, and written by a member only to set another value.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `document-contract` | required | either | `literal vault-item.planning` | Names this contract. The writer fills it where missing. |
| `type` | required | either | `literal planning` | The filename's type word, never a genre. The writer fills it where missing. |
| `from` | required | either | `member` | The author. The writer fills it when it creates the item. |
| `date` | required | either | `date-time` | When the planning document was written as an item. Never the cycle's start date, which stands in the filename. The writer fills it when it creates the item. |
| `status` | optional | member | `enum preparing, running, done, closed` | Where the document's work stands. The routine that works the document writes it at each change of stage. The console's `Planning` root lists `preparing`, `running` and `done`; its Archive lists `closed`. |

## Value forms

- `YYYYMMDD` — the cycle's start date, as in `20261109`, never a stamp.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation (Terminology `date-time`).
- `Q<n>` — a question's number, one decimal number, such as `Q4`.
- `item-id` — the id an item carries where its epic or plan names it, such as `S12.30`.
- `path` — a file path in backticks, relative to its tree or written as `<place>:<path>`.
- `status` — one of `preparing`, `running`, `done` (finished, not yet closed) and `closed`.

## Body

The body is the level-1 heading, the `Audience:` line, then the sections in this order. One section holds the mode's own subsections, so a mode grows there and no other section moves.

| # | part | presence | what it holds |
|---|---|---|---|
| 1 | `# <cycle> <start date>: planning` | required, first line after the block | The one level-1 heading. It names the cycle and its start date. |
| 2 | `Audience:` line | required | Who reads the document, and why it exists. |
| 3 | `## Contents` | required | The `## ` headings below it, in their order, nested under the parent. |
| 4 | `## What this is` | required | The document, its subject, its limit and its job. |
| 5 | `## What we are after` | required | `### Goals`, then `### Deliverables`, then `### Constraints`. |
| 6 | `## What is decided` | required | What the mode settles. Its subsections are the mode's own. |
| 7 | `## Questions` | required | One `- ` line a question, naming its `Q<n>` and how it is settled. |
| 8 | `## Pending` | required | `### Incoming`, `### Chosen`, `### Later`, `### Carried`, in that order. |
| 9 | `## The order` | required | The pieces in the order they run, or the reason they wait. It is empty when the work is done. |
| 10 | `## Status` | required | The gauge, carrying the moment it was drawn. It is empty when the work is done. |
| 11 | `## Evidence` | required | The sources the plan rests on, each with where it stands. It keeps no measurement after the work is done. |
| 12 | `## Done` | required, last `## ` heading | One line a settled question, naming the repositories it touched. |

Each section from `## What this is` to `## Done` has one role:

- summary, updated in place: `## What this is`.
- current context, emptied when the work is done while its heading stays: `## The order` and `## Status`.
- sources, which keep growing: `## Evidence`.
- pending work: `## Questions` and `## Pending`.
- done requirements: `## What we are after`, `## What is decided` and the settled lines of `## Done`.

## Rules

- [judged] The only level-1 heading opens the body, and it names the cycle and its start date.
- [judged] `## Contents` lists the `## ` headings below it in their order, nested under their parent, and lists none that is absent.
- [judged] Every part stands once, in the table's order, and `## Done` is the last `## ` heading.
- [judged] `## Pending` holds `### Incoming`, `### Chosen`, `### Later` and `### Carried`, in that order.
- [judged] A question names its `Q<n>` and says how it gets settled.
- [judged] A settled question leaves `## Questions` and stands in `## Done` as one line.
- [judged] A line in `## Chosen` names its outcome, its owner and what it depends on.
- [judged] While the work is not done, the gauge in `## Status` carries the moment it was drawn, and its counts match the document.
- [judged] A reading a later reader would take as current carries when it was taken.
- [judged] The document states what holds and what waits, in its own words. A design parameter, such as a bound or a limit, is allowed.
- [judged] The document is read whole before it is used or updated. A search or grep does not replace the read.
- [judged] A correction, a gotcha or a spec detail is merged into the text it changes. It is never appended at the end, and no log is kept.
- [judged] A new or corrected requirement replaces the text it supersedes, in place. An overriding correction is never appended after the old text it contradicts, so no reader meets cancelled text first. This holds for every writer of the document.
- [judged] Writers work on one planning document at the same time, so each merges into the text it changes. A writer never removes another writer's question, pending line or `## Done` line, and never appends what it did or tried. The document is a specification and its pending work and no log: logs live in the audit and the transcripts.
- [judged] A done part is a short present-tense requirement sentence. In `## What we are after` it stands under the goal or deliverable it meets, and in `## Done` it is one flat line. It holds no history, narration, example, extra explanation, count or measurement. It is rephrased to its meaning and never contradicts a correction already merged.
- [judged] A pending part holds what an implementer needs to create the task, and no done work.
- [judged] A finished plan reads as compact release notes.
- [judged] Good result data goes to a compact document or a `MAGIC.md`, and that document stays compact: its least important content is removed.
- [store] The epic or request the plan serves is named, and stands in the vault or on the board.
- [store] Every change to this document is a commit of the team-data store, where that store is a git repository.

## Checks owed

No check exists for this kind. So no rule above names a check, and each carries its marker instead.

Six rules read off the document's own text, so a check can hold each of them:

- the level-1 heading count, and the cycle and start date in its text.
- the `## ` heading sequence against the table's order, with `## Done` last.
- the `### ` sequence under `## Pending`.
- a `date-time` in the gauge of `## Status`, while the work is not done.
- the nested list of `## Contents` against the headings below it.
- no `Q<n>` standing in both `## Questions` and `## Done`.

The rest judge content or the store, and stay a reader's. Every missing check is asked of `magic-tester` in `inquiry-20261111T2359Z-planning-and-tracking-contract-checks`.
