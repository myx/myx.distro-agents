---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# board-item.investigation — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the tooling's own form, filled by the board writer from the member's slots. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

A running investigation: the process document `magic-team.investigate.routine` works on, round by round. Its result is a `vault-item.investigation-report` (a vault `investigation-*`), which this item names in `references` when it closes.

# Contract

- Kind `board-item.investigation`: store board, type word `investigation`.
- Filename: `investigation-<date>-<matter>.md`. `<date>` is `YYYYMMDD'T'HHmm'Z'` (UTC), per Terminology.
- A document names this contract in `document-contract`, with the value `board-item.investigation`. The writer fills it where missing.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check: the item's board state, its inbox, its writer or its authority. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind; `optional` is present when it applies. `writer`: `member` is written by a member; `tooling` is never written by a member. `either` is filled by the tooling where missing, and written by a member only to set another value.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `document-contract` | required | either | `literal board-item.investigation` | Names this contract. The writer fills it where missing. |
| `type` | required | either | `literal investigation` | The filename's type word, never a genre. Filled by the board writer where missing. |
| `from` | required | either | `member` | The author. Filled by the board writer where missing; a member sets another value only on another member's behalf. |
| `date` | required | either | `date-time` | Creation. Filled by the board writer where missing. |
| `owner` | required | either | `owner-name` | The current assignee. Filled by the board writer with the acting member where none is given; a create that has neither is refused. A non-acting owner, the human-owner or an external contact, has its inbox content in `magic-coordinator`'s inbox. |
| `author` | optional | member | `member` | The creating author, where it differs from `from`. |
| `blocked-by` | optional | member | `item-names` | Items gating this one. |
| `blocked-on` | optional | member | `text` | What the item waits on, in plain words. The waiting-replies registry includes the item while this key stands. |
| `spawns` | optional | member | `item-names` | Items spawned from this one. |
| `spawned-by` | optional | member | `item-names` | The item this one was spawned from. |
| `supersedes` | optional | member | `item-names` | Items this one replaces. |
| `superseded-by` | optional | member | `item-names` | Items that replace this one. |
| `epic` | optional | member | `word` | The epic blueprint the item belongs to, by its vault name. With no `approved-by` of its own, the item takes that blueprint's go. |
| `mdsc-select-projects` | optional | member | `project-ids` | The projects the item works on, a simple list: the same as the project selector with `--select-on` for each. |
| `mdsc-project-selector` | optional | member | `text` | The projects the item works on, as one project selector of the distro, written as its options. Read with `mdsc-select-projects` together. With neither key, the item belongs to the whole team. |
| `item-products` | optional | member | `product-ids` | The products an item belongs to where no project carries them, such as a management-level product with no source project. Read it with the products its projects declare. |
| `approved-by` | optional | member | `approval-ref` | Who gave the go, with the session and the time. Written with `approved-at`. |
| `approved-at` | optional | member | `date-time` | When the go was given. Written with `approved-by`. |
| `communication-channel-id` | optional | either | `channel-id` | The one external message the item traces to. A Slack message is `slack:<channel>:<thread root ts>`. `slack:<channel>` names a place and no thread. The tooling writes it at ingest, and a promoted item carries it unchanged. |
| `status` | optional | member | `text` | A state label in free text; dropped when stale. |
| `recheck-date` | optional | member | `date-time` | When the next iteration is due. Written with `condition`. |
| `condition` | optional | member | `text` | What the item waits for: `unmet: …`, `met: …` or `none: …`. An `unmet` one is written with `recheck-date`. |
| `session-id` | optional | member | `session-id` | The active coworking session. |
| `participants` | optional | member | `members` | Who worked on it, added as they join. |
| `restart-session` | optional | member | `members` | Members to spawn as a coworking session instead of running inline. |
| `review-by` | optional | member | `reviewer` | The reviewer of a `board-review` item. Unset, it is the run's `reports-to`. `none` means no review: the item closes straight to `board-processed`. |
| `handler-routine` | optional | member | `routine` | The routine that runs this item's next iteration, over its type's default. Never overrides a gate. Set only by grooming or `magic-coordinator`, with its reason in `## Decisions`. |
| `mark` | optional | member | `enum important, urgent, emergency` | The item's tier. Only `emergency` passes `holding`: its deadline has passed, so it starts at any hour, takes all attention and starts the owner's duty. `urgent` is needed now rather than as planned, so it goes before normal work and still waits for the pace. `important` matters with no deadline, and goes first among normal work. A subtask inherits its parent's tier, and finishing the item ends it. |
| `archive` | optional | member | `flag` | Keep this processed item permanently. |
| `outcome` | optional | member | `text` | What an advance pass did. Written by `magic-coordinator`. |
| `execution-receipt` | optional | member | `text` | The evidence for `outcome`, and for a move into `board-blocked`. Written by `magic-coordinator`. |
| `references` | optional | member | `item-names` | Items this one cites. A board item may cite vault and audit items. |
| `access-control` | optional | tooling | `item-access-rows` | The approved permission set the tracked session carries, written when the set is approved (`--request-permission-set`), in the rows of a routine's `access-control:`. `<granted-by>` is a holder, not the session's own member. |
| `processed-at` | optional | tooling | `date-time` | Stamped when the item is processed. |
| `resolved-at` | optional | tooling | `date-time` | Stamped when the item resolves. |
| `started-at` | optional | tooling | `date-time` | Stamped when work on the item starts. |
| `last-round-at` | optional | tooling | `text` | The UTC time, `YYYY-MM-DDTHH:MM:SSZ`, a round last visited the item. Stamped by the advance round and by nothing else. |
| `handback-given` | optional | tooling | `text` | The UTC time, `YYYY-MM-DDTHH:MM:SSZ`, the item's run gave its handback. Informational only. Stamped by the handback stamp. |
| `deliverables` | optional | tooling | `text` | The deliverables the run's routine declares, one item each, `;` between them. Stamped on the move of a handback into `board-review`; the reviewer judges these. |
| `groomed-at` | optional | tooling | `date-time` | Stamped at a grooming move. |
| `groomed-from` | optional | tooling | `text` | The board state the item was groomed from. |
| `approved-record` | optional | tooling | `text` | The item's record as its last approval into `board-pending` read it, then the `started-at` of that time. The next approval reads it. |
| `track` | optional | tooling | `flag` | Stamped by the tooling. |
| `spawn-id` | optional | tooling | `session-id` | The spawn that tracks the item, written when a spawn reuses the item as its tracking document. |
| `executing-workspace` | optional | tooling | `workspace-name` | The workspace that spawn executes in. Written with `spawn-id`. |
| `paying-workspace` | optional | tooling | `workspace-name` | The workspace that pays for that spawn. Written with `spawn-id`. |
| `member-workspace` | optional | tooling | `workspace-name` | The workspace the spawned member belongs to. Written with `spawn-id`. |
| `transcript` | optional | tooling | `audit-path` | That spawn's own log, `session-*.log`. Written with `spawn-id`. |
| `review-since-epoch` | optional | tooling | `epoch-seconds` | When the item entered review. Written with `review-reason`, removed when a verdict takes the item out of review. |
| `review-reason` | optional | tooling | `text` | Why it entered review, such as `handback`. Written with `review-since-epoch`. |
| `follows-up` | optional | tooling | `item-names` | The item this one follows up. Written by `--follow-up-review` on the item it creates in `board-pending`. |

## Value forms

- `literal` — exactly the text shown after it.
- `member` — one team member name, or `human-owner`.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation (Terminology `date-time`).
- `owner-name` — a `member`, or a non-acting owner such as an external contact.
- `item-names` — bare item names, no folder, no `.md`, comma-separated, no brackets.
- `approval-ref` — `<member> (<session-id>, <iso-utc>)`.
- `channel-id` — `slack:<channel>`, `slack:<channel>:<ts>`, `email:<…>`, or `rig:<client-id>` and `rig:<client-id>:<session-id>` for a document a rig client wrote (the client id is a contact id and the slug of its workspace label).
- `text` — free text on one line.
- `session-id` — one session id.
- `members` — comma-separated `member` names.
- `reviewer` — `human-owner`, a member, a session, `<session-id>:<member>`, a routine such as `grooming.routine`, or `none`.
- `flag` — the word `true`.
- `item-access-rows` — comma-separated rows `participants:allow-read:<target>:<granted-by>:<stamp>`, `participants:allow-write:<target>:<granted-by>:<stamp>` or `participants:allow-tool:<tool>:<target>:<granted-by>:<stamp>`, `<stamp>` as `YYYYMMDD'T'HHmm'Z'`, target %-escaped. A row holds for the session on the session's dispatch item, and for the task on the item it tracks.
- `workspace-name` — a workspace's basename, or `unknown`.
- `audit-path` — a path under the audit store, as the audit reader names it.
- `epoch-seconds` — whole seconds since the epoch.
- `routine` — a routine's file name without `.md`, such as `magic-team.research.routine`.
- `project-ids` — comma-separated project ids of the distro, each as the distro writes it (`<namespace>/<repository>/<project>`), no spaces, no empty entry.
- `product-ids` — comma-separated product ids, lowercase letters, digits and hyphens, no spaces, no empty entry.

## Body

- An `Audience:` line states who reads this, in a word or two: executive managers, developers, a team lead, general readers, the public. It is a hint its reader interprets, never a closed list. The text is formulated properly for that audience, and that is the hard rule.
- The leg floor, each section present from creation, in this order:
  - `# Question` — the question, the thing it is about, and what the answer is for.
  - `# Goal` — the exit conditions, each able to pass or fail; the round limit or time box; the walk-away point.
  - `# Current` — what is established so far: each finding labelled shown, inferred or assumed, with its evidence. Regenerated in place each round.
  - `# Next` — the next step, in one present-tense statement. A reader with no context takes it up from here.
  - `# Settled` — each settled part as one present-tense statement. Who settled it and when goes in `# Log`.
  - `# Open` — the open parts, nearest to closing first. `none` when nothing is open.
  - `# Log` — one line per round: what moved, what closed, what stays open. History lives only here.
- A `## Decisions` section, when present, is the one the tooling wrote: the heading is followed at once by `<!-- decisions-of: <item-name> -->`. A member adds to it only with `--record-decision`, never by hand.

## Rules

- `type` equals the type word in the filename (`investigation`).
- [store] A closed investigation names its vault `investigation-*` report in `references`.
- `approved-by` and `approved-at` appear together.
- `recheck-date` and `condition` appear together.
- [store] A `recheck-date` on a `board-pending` item appears only beside an `unmet` condition.
- [store] Only `magic-coordinator` creates or moves a board item.
- [store] A move into `board-blocked` carries an `execution-receipt`.
- [store] `blocked-by` is the one dependency field; the board computes what an item gates from the items that name it.
- [store] A member never writes a key whose writer is `tooling`.
