---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# board-item.dispatch — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the tooling's own form. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

The brief given to one spawned session, carried exactly as the spawner wrote it, with a dated log of its reports. Written by the spawner when it starts the session.

# Contract

- Kind `board-item.dispatch`: store board, type word `dispatch`.
- Filename: `dispatch-<stamp>-spawn-proxy-<pid>-<first 8 characters of spawn-id>.md` for a session the spawner started, `<stamp>` as `YYYYMMDD'T'HHmmss'Z'` (UTC). A reused tracking document keeps its own name.
- A document names this contract in `document-contract`, with the value `board-item.dispatch`. The writer fills it where missing.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check: the item's board state, its inbox, its writer or its authority. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind; `optional` is present when it applies. `writer`: `member` is written by a member; `tooling` is never written by a member. `either` is filled by the tooling where missing, and written by a member only to set another value.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `document-contract` | required | tooling | `literal board-item.dispatch` | Names this contract. The writer fills it where missing. |
| `type` | required | tooling | `literal dispatch` | The filename's type word, never a genre. Filled by the board writer where missing. |
| `from` | required | tooling | `member` | The author. Filled by the board writer where missing; a member sets another value only on another member's behalf. |
| `date` | required | tooling | `date-time` | Creation. Filled by the board writer where missing. |
| `owner` | required | tooling | `owner-name` | The member the session is run as: the caller named in the spawn request. |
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
| `request-thread` | optional | tooling | `channel-id` | The thread of the person's Slack message the session was started for, `slack:<channel>:<thread root ts>`. The spawn tooling writes it. |
| `status` | required | tooling | `text` | The run's state, set by the spawner and the review flow, such as `dispatch-started`. |
| `recheck-date` | optional | member | `date-time` | When the next iteration is due. Written with `condition`. |
| `condition` | optional | member | `text` | What the item waits for: `unmet: …`, `met: …` or `none: …`. An `unmet` one is written with `recheck-date`. |
| `session-id` | required | tooling | `session-id` | The session the spawn belongs to. |
| `participants` | optional | member | `members` | Who worked on it, added as they join. |
| `restart-session` | optional | member | `members` | Members to spawn as a coworking session instead of running inline. |
| `review-by` | optional | either | `reviewer` | The reviewer of the item. Written by the spawner only where the spawn request gave one; unset, the run's `reports-to` reviews. |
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
| `spawn-id` | required | tooling | `session-id` | This spawn's own identity. |
| `executing-workspace` | required | tooling | `workspace-name` | The workspace the session executes in. Always written, also where all three workspaces are one. |
| `paying-workspace` | required | tooling | `workspace-name` | The workspace that pays for the session. |
| `member-workspace` | required | tooling | `workspace-name` | The workspace the member belongs to. |
| `tracks` | optional | tooling | `item-names` | The item its session's work is tracked in. |
| `transcript` | optional | tooling | `audit-path` | The session's own log, `session-*.log`. |
| `description` | optional | tooling | `text` | The spawn request's one-line description. |
| `session-comment` | optional | tooling | `text` | The spawn request's session name or comment. |
| `tokens` | optional | tooling | `tokens` | The session's token totals, kept up to date by the tooling. |
| `review-since-epoch` | optional | tooling | `epoch-seconds` | When the item entered review. |
| `review-reason` | optional | tooling | `text` | Why it entered review, such as `handback` or `ended-without-handback`. |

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
- `tokens` — `in=<N> cache-read=<N> cache-write=<N> out=<N>`.
- `epoch-seconds` — whole seconds since the epoch.
- `routine` — a routine's file name without `.md`, such as `magic-team.research.routine`.
- `project-ids` — comma-separated project ids of the distro, each as the distro writes it (`<namespace>/<repository>/<project>`), no spaces, no empty entry.
- `product-ids` — comma-separated product ids, lowercase letters, digits and hyphens, no spaces, no empty entry.

## Body

- A first line `# Spawn-proxy dispatch: <caller member>`.
- An `Audience:` line names the one reader: the spawned session's member. The brief is written for it alone, which sets what it may leave unstated.
- A `## Brief` section carries the spawn request exactly as given. The spawner wrote that request: it is a direct message under `magic-team.basic.md`'s "Relay, direct, produce", stating its requirements in the spawner's own words for a worker with no context. It is never a relay of the human-owner's words.
- The brief tells the worker to keep its tracking document standing alone: the goal, why, the scope, the current state, the next step, the decisions taken and the open points, as plain present-tense statements. A session restarted a month later continues from that document alone.
- A `## Result` section, written by the tooling when the session ends, carries `status:`, `exit-code:`, `output-file:` and `completed-at:` lines.
- A dated log of the session's reports follows the brief.
- A `## Decisions` section, when present, is the one the tooling wrote: the heading is followed at once by `<!-- decisions-of: <item-name> -->`. A member adds to it only with `--record-decision`, never by hand.

## Rules

- `type` equals the type word in the filename (`dispatch`).
- `approved-by` and `approved-at` appear together.
- `recheck-date` and `condition` appear together.
- [store] A `recheck-date` on a `board-pending` item appears only beside an `unmet` condition.
- [store] Only `magic-coordinator` creates or moves a board item.
- [store] A move into `board-blocked` carries an `execution-receipt`.
- [store] `blocked-by` is the one dependency field; the board computes what an item gates from the items that name it.
- [store] A member never writes a key whose writer is `tooling`.
- [store] Created in `board-running`.
- [judged] A dispatch is the record of one session; it carries no work of its own beyond the brief.
