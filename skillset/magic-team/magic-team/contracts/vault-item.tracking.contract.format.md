---
maintainers: magic-librarian, magic-coordinator, magic-architect, human-owner
---
# vault-item.tracking — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document opens with a frontmatter block, which the typed writer stamps. Measured 2026-11-13: the live tracking document carries none, and the validator returns one `report-contract-frontmatter` row and stops. `sh-lib/team-data/AgentsDocContract.registry` registers the kind by the name pattern `tracking-*.md`.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules
  - Checks owed

# Summary

A tracking document is one run's record, kept as a standing vault document: what is done, what runs and what is next. One live document has this kind: `tracking-20261102T0000Z-refactorings.md`, the night run of the 20261102 refactorings epic. That document states what every document of this kind promises: "This file says what is done, what runs and what is next. A restart reads it alone."

The document stands alone by design. A session restarted a month later continues from this file, with no transcript and no conversation at hand. So it carries the goal, why the work is done, its scope, its current state, its next step, the decisions taken and the open points. Each is a plain present-tense statement. Each state statement carries the moment it was read.

Its middle is the run's own. A planning document knows its sections in advance, because it fills them in order. A run cannot know its topics in advance, so between its opening section and its last the headings are the run's to choose. That free middle is the one dimension on which the two kinds differ.

Two optional named blocks frame the middle. `## Context` follows the opening section and holds the current context, which is dropped when the work is done. `## Sources` stands before `## Next` and holds the sources, which keep growing.

# Contract

- Kind `vault-item.tracking`: store vault, type word `tracking`.
- Filename: `tracking-<YYYYMMDD>-<matter>.md`, in the vault. The date is the day the run's work started.
- A document names this contract in `document-contract`, with the value `vault-item.tracking`. The writer fills it where missing, with `type` beside it on every write.
- Constraint: the Kind line above registers the type word `tracking` in the vault's type table, which `AgentsToolsDocValidateVaultTypes` reads from every `vault-item.*.contract.format.md` in the skillset. So the generic `--upsert-vault-item` refuses a `tracking-*` name, and only `--upsert-vault-tracking` writes it. `DistroAgentsItems` routes `--upsert-vault-tracking` to the arm in `AgentsTools.Member.exec.include`.
- A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is held by a reader, and no check holds it.

## Keys

`presence`: `required` is present on every document of the kind; `optional` is present when it applies. `writer`: `member` is written by a member; `tooling` is never written by a member. `either` is filled by the tooling where missing, and written by a member only to set another value.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `document-contract` | required | either | `literal vault-item.tracking` | Names this contract. The writer fills it where missing. |
| `type` | required | either | `literal tracking` | The filename's type word, never a genre. The writer fills it where missing. |
| `from` | required | either | `member` | The author. The writer fills it when it creates the item. |
| `date` | required | either | `date-time` | When the tracking document was written as an item. Never the day the run's work started, which stands in the filename. The writer fills it when it creates the item. |

## Value forms

- `YYYYMMDD` — the day the run's work started, as in `20261102`, never a stamp.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation (Terminology `date-time`).
- `HH:MM ±HHMM` — a clock time with its numeric offset, where a heading or a line stamps one moment of the run.
- `item-id` — the id an item carries where its epic or plan names it, such as `S12.30` or `Q4`.
- `member` — one team member name, or `human-owner`.
- `path` — a file path in backticks, relative to its tree or written as `<place>:<path>`.

## Body

| # | part | presence | what it holds |
|---|---|---|---|
| 1 | `# <subject>: <topic> (tracking)` | required, first line after the block | The one level-1 heading. It names the subject and the run. |
| 2 | preface lines | required | Who leads the run and what started it. The epic or order of work it serves. The sentence that a restart reads this file alone. |
| 3 | `## Where the run stands` | required, first `## ` heading | The current state, opening `State at <date-time>:`, and naming the sections a restart reads first. |
| 4 | `## Context` | optional, directly after `## Where the run stands` | The current context of the run: why it runs, its scope and its constraints. It is dropped when the work is done. |
| 5 | the run's own sections | required, the run's to name | One `## ` section a topic, in the order the run reached it. A section is updated in place, and a moment belongs in its heading only where it states a state. |
| 6 | `## Sources` | optional, directly before `## Next` | The documents, items and readings the run rests on, each with where it stands. It keeps growing. |
| 7 | `## Next` | required, last `## ` heading | The steps in their order. Each names the member who does it and the item it moves. |

Each section after the preface has one role:

- summary, updated in place: `## Where the run stands`.
- current context, dropped when the work is done: `## Context`.
- sources, which keep growing: `## Sources`.
- pending work: `## Next`.
- done requirements: the short statements in the run's own sections.

## Rules

- [judged] The only level-1 heading opens the body, and it names the subject and the run.
- [judged] The preface names who leads the run and what started it, and states that a restart reads this file alone.
- [judged] `## Where the run stands` is the first `## ` heading, and it opens `State at <date-time>:`.
- [judged] `## Where the run stands` names the sections a restart reads first, so no other section must be read before them.
- [judged] `## Next` is the last `## ` heading.
- [judged] `## Context`, where it stands, directly follows `## Where the run stands`. `## Sources`, where it stands, directly precedes `## Next`.
- [judged] A step in `## Next` names the member who does it and the item it moves.
- [judged] Every state statement carries the moment it was read, and a re-measurement carries a later moment than the state it replaces.
- [judged] A table of items carries, in its header or its cells, the moment each state cell was read.
- [judged] A check's result in a state statement or in `## Next` carries both numbers: the rows that passed and the rows there are. A done part states the requirement and no result.
- [judged] A part of the work left outside the run is recorded and not acted on, so a reader knows it was seen.
- [judged] The document states what holds and what waits. A design parameter, such as a bound or a limit, is allowed.
- [judged] The document is read whole before it is used or updated. A search or grep does not replace the read.
- [judged] A correction, a gotcha or a spec detail is merged into the text it changes. It is never appended at the end, and no log is kept.
- [judged] A new or corrected requirement replaces the text it supersedes, in place. An overriding correction is never appended after the old text it contradicts, so no reader meets cancelled text first. This holds for every writer of the document.
- [judged] A done part is a short present-tense requirement sentence, nested under its requirement. It holds no history, narration, example, extra explanation, count or measurement. It is rephrased to its meaning and never contradicts a correction already merged.
- [judged] A pending part holds what an implementer needs to create the task, and no done work.
- [judged] A finished run reads as compact release notes.
- [judged] Good result data goes to a compact document or a `MAGIC.md`, and that document stays compact: its least important content is removed.
- [store] Every item the document calls open is open in its epic or on its board at the moment the line states.
- [store] Every change to this document is a commit of the team-data store, where that store is a git repository.

## Checks owed

No check exists for this kind. So no rule above names a check, and each carries its marker instead.

Five rules read off the document's own text, so a check can hold each of them:

- the level-1 heading count, and the subject and the run in its text.
- the first `## ` heading by name, and `## Next` last.
- a `date-time` after `State at ` in the opening section.
- a moment on each line that states a state, which needs the contract to fix the written form of that moment.
- the member and the item in every step of `## Next`.

The rest judge content or the store, and stay a reader's. Every missing check is asked of `magic-tester` in `inquiry-20261111T2359Z-planning-and-tracking-contract-checks`.
