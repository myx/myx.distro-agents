---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# inbox-item.note — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the tooling's own form, filled by the inbox writer from the member's slots. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

Context or coordination.

# Contract

- Kind `inbox-item.note`: store inbox, type word `note`.
- Filename: `note-<date>-<matter>.md`. A standing note keeps its name across rewrites. `<date>` is `YYYYMMDD'T'HHmm'Z'` (UTC), per Terminology.
- A document names this contract in `document-contract`, with the value `inbox-item.note`. The writer fills it where missing.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here. A key written with one `*` names a family: any key that starts and ends as written, with something between.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check: the item's board state, its inbox, its writer or its authority. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind; `optional` is present when it applies. `writer`: `member` is written by a member; `tooling` is never written by a member. `either` is filled by the tooling where missing, and written by a member only to set another value.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `document-contract` | required | either | `literal inbox-item.note` | Names this contract. The writer fills it where missing. |
| `type` | required | either | `literal note` | The filename's type word, never a genre. Filled by inbox upsert where missing. |
| `from` | required | either | `member` | The author. Filled by inbox upsert where missing; a member sets another value only on another member's behalf. |
| `date` | required | either | `date-time` | Creation. Filled by inbox upsert where missing. |
| `owner` | required | either | `member` | The member whose inbox holds the note. A member writes a note into its own inbox only (`--upsert-inbox-note`). |
| `from-workspace` | optional | tooling | `text` | The own name of the workspace the writer ran in. Stamped by the inbox write at creation, so a stray item names its rig. |
| `from-session` | optional | tooling | `text` | The writer's session id. Stamped by the inbox write at creation where the call has one. |
| `communication-channel-id` | optional | either | `channel-id` | The one external message the item traces to. A Slack message is `slack:<channel>:<thread root ts>`. `slack:<channel>` names a place and no thread. The tooling writes it at ingest, and a promoted item carries it unchanged. |
| `references` | optional | member | `item-names` | Items this one cites. An inbox item may cite vault and audit items. |
| `status` | optional | member | `text` | A state label in free text; dropped when stale. |
| `mark` | optional | member | `enum important, urgent, emergency` | Marks the item for the main loop (T3): an `important` or `urgent` item is spawned for, an `emergency` one is confirmed with the owner and sets the emergency flag. |
| `standing` | optional | member | `enum yes, no` | `yes` marks a standing note: while it is unprocessed it is in force, shown by `AgentDispatcherTools` `--standing-directives` and given to every spawn in its brief. `no` or absent is an ordinary note. Set with `--upsert-inbox-note --standing yes|no`. |
| `supersedes` | optional | member | `item-names` | Items this one replaces. |
| `superseded-by` | optional | member | `item-names` | Items that replace this one. |
| `mdsc-select-projects` | optional | member | `project-ids` | The projects the item works on, a simple list: the same as the project selector with `--select-on` for each. |
| `mdsc-project-selector` | optional | member | `text` | The projects the item works on, as one project selector of the distro, written as its options. Read with `mdsc-select-projects` together. With neither key, the item belongs to the whole team. |
| `item-products` | optional | member | `product-ids` | The products an item belongs to where no project carries them, such as a management-level product with no source project. Read it with the products its projects declare. |
| `session-id` | optional | tooling | `text` | The session whose routine holds the note as its state and lock. Set by the routine's take. |
| `state` | optional | tooling | `text` | The routine's state, `<routine>-running` while its lock is held. Set by the routine's take. |
| `recheck-date` | optional | tooling | `date-time` | When a held lock lapses. Set by the routine's take and refreshed by its state writes. |
| `last-receipt` | optional | tooling | `text` | What ended the routine lock and when, written with the state `-finished` when the lock is given back. |
| `held-on` | optional | tooling | `text` | The host and the workspace that took the lock. |
| `held-at` | optional | tooling | `date-time` | When the lock was taken. |
| `held-by` | optional | tooling | `member` | The member whose session holds the lock. |
| `processed-at` | optional | tooling | `date-time` | Stamped by `--mark-inbox-processed`. It decides the item's folder and is the retention clock. |
| `last-iteration-date` | optional | either | `text` | The local date, `YYYY-MM-DD`, of the last state write of the coordinator's state note. Stamped by `--state-note-upsert` where the caller gives none. |
| `last-iteration-timestamp` | optional | either | `text` | The UTC time, `YYYY-MM-DDTHH:MM:SSZ`, of that write. Stamped with `last-iteration-date`. |
| `last-test-email-sent` | optional | tooling | `text` | The UTC time `--send-report` last sent the test report. A state write carries it over. |
| `last-close-date` | optional | tooling | `text` | The local date, `YYYY-MM-DD`, a daily or grooming routine last closed. Stamped by the routine's close. |
| `last_swept_ts` | optional | tooling | `text` | The epoch time of a member's comms-sweep position, as `seconds.fraction`. Set by `--sweep-state-advance` and `--sweep-state-upsert`. |
| `last_reviewed_ts` | optional | tooling | `text` | The epoch time a member's morning review last reached, as `seconds`. Set by the review's close with `--update-routine-state`. |
| `source-*-last-swept-ts` | optional | tooling | `text` | The same position of one source of the sweep, `*` being the source key. Set by `--sweep-state-advance --for-source`. |

## Value forms

- `literal` — exactly the text shown after it.
- `member` — one team member name, or `human-owner`.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation (Terminology `date-time`).
- `channel-id` — `slack:<channel>`, `slack:<channel>:<ts>`, `email:<…>`, or `rig:<client-id>` and `rig:<client-id>:<session-id>` for a document a rig client wrote (the client id is a contact id and the slug of its workspace label).
- `item-names` — bare item names, no folder, no `.md`, comma-separated, no brackets.
- `enum` — one of the values listed after it.
- `text` — free text on one line.
- `project-ids` — comma-separated project ids of the distro, each as the distro writes it (`<namespace>/<repository>/<project>`), no spaces, no empty entry.
- `product-ids` — comma-separated product ids, lowercase letters, digits and hyphens, no spaces, no empty entry.

## Body

- Free text after the frontmatter.
- A first `#` title line, `# <Type>: <matter, one line>`, is the convention of stored items. The validator does not check it.

## Rules

- `type` equals the type word in the filename (`note`).
- [store] The inbox holds `note-*`, `inquiry-*` and `reflection-*` only. Any other type in an inbox is misfiled and is reported to `magic-coordinator`.
- [store] An item is handled by marking it processed with `--mark-inbox-processed`; an item still wanted stays unmarked.
- [store] A member never writes a key whose writer is `tooling`.
- [store] A standing note, such as the roster, is rewritten in place under its fixed name and is never marked processed. It holds only what is in force now, short and current.
