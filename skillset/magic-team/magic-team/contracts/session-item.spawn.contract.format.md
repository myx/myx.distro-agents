---
maintainers: magic-librarian, magic-coordinator, human-owner
---
# session-item.spawn — frontmatter contract

Normative contract: this file's own `# Contract` section, at its end. The document shape is the spawn record the proxy writes, in `AgentsTools.InternOpAgentSpawnProxy.exec.include`. The root-harness record and the agent-less parent record write a subset of the same keys. Read by the document validator, which the tooling runs.

## Contents

- Summary
- Contract
  - Keys
  - Value forms
  - Body
  - Rules

# Summary

One session's run record, `<session-id>.spawn.md` in the spawned store. Written whole by one of three writers at the start: the spawn proxy, the root harness, or the agent-less parent.

# Contract

- Kind `session-item.spawn`: store session, type word `spawn`.
- Filename: `<session-id>.spawn.md`. The id is letters, digits, dot, underscore and hyphen, not starting with a dot.
- The three writers write no `type` key and no `document-contract` key. The kind is read from the file's name and place.
- A key the Keys table does not name is not part of this contract. How a stored document that does not match is treated is set by the validator's per-rule disposition, not here.
- The validator reads the Keys table, the Body and the unmarked Rules. A rule marked `[store]` needs more than the file to check. A rule marked `[judged]` is for a reader to judge.

## Keys

`presence`: `required` is present on every document of the kind, so every writer writes it. `optional` is present when it applies, so one or two writers write it. `writer`: `member` is written by a member. `tooling` is written by the store, never by a member's hand.

| key | presence | writer | value form | rule |
|---|---|---|---|---|
| `session-id` | required | tooling | `word` | The session id, or `-` on a housekeeping record a launch never wrote. |
| `spawn-id` | required | tooling | `word` | The run id, the session id for a single-run session, or `-` on a housekeeping record a launch never wrote. |
| `owner` | optional | tooling | `owner-name` | The caller, a member or a console account. The proxy, the root and the parent write it. A housekeeping record a launch never wrote carries none. |
| `start-context` | optional | tooling | `enum spawned, joined, inline, root-harness, plain-agent` | How the run started. The proxy, the root, the parent and the plain-agent writer write it. A housekeeping record carries none. |
| `status` | required | tooling | `enum spawn-starting, spawn-started, spawn-succeeded, spawn-failed, spawn-ended-without-close` | The run's lifecycle word. Each writer sets one at start or at close. |
| `started-at` | required | tooling | `date-time` | When the run started. |
| `parent-spawn-id` | optional | tooling | `session-id` | The parent run id, or `none`. The proxy and the parent write it. |
| `tracking-name` | optional | tooling | `text` | The sandbox name. The proxy and the root write it. |
| `security-tier` | optional | tooling | `enum private, system, shared, public` | The session's security tier, the proxy only. |
| `host` | optional | tooling | `word` | The machine's short name. The proxy and the root write it. |
| `workspace` | optional | tooling | `workspace-name` | The workspace the record belongs to. The proxy and the root write it: the proxy from its executing workspace name, the root from the workspace folder name. Absent from an agent-less parent record. |
| `executing-workspace` | optional | tooling | `workspace-name` | The workspace the spawn executes in, the proxy only. The proxy writes the same value to `workspace` and to this key. |
| `paying-workspace` | optional | tooling | `workspace-name` | The workspace that pays for the run, the proxy only. |
| `member-workspace` | optional | tooling | `workspace-name` | The workspace the member belongs to, the proxy only. |
| `cli` | optional | tooling | `word` | The CLI service name, the proxy only. |
| `cli-setting` | optional | tooling | `text` | The CLI setting the launcher gave, the proxy only. |
| `cli-session-id` | optional | tooling | `session-id` | The id the launcher gives the CLI, the proxy only. |
| `start-state` | optional | tooling | `literal starting` | The start state when written, the proxy only. |
| `execution-receipt` | optional | tooling | `text` | The spawn's receipt id, the proxy only. |
| `routine-lock` | optional | tooling | `text` | The routine lock document, where the routine takes one. |
| `cache-prefix` | optional | tooling | `enum armed, routine, extended` | The cached prefix the run loads. |
| `prefix-routine` | optional | tooling | `routine` | A routine the run runs before its own. |
| `start-warning` | optional | tooling | `text` | One counted warning, repeated. |
| `override` | optional | tooling | `text` | One requirement override, repeated. |
| `parent-session-id` | optional | tooling | `session-id` | The session the run joins. |
| `reports-to` | optional | tooling | `reviewer` | Who the run reports to. The proxy and the parent write it. |
| `parent-member` | optional | tooling | `member` | The member whose call started the run. The proxy and the parent write it. |
| `for-member` | optional | tooling | `member` | The person the run serves. The proxy and the root write it. |
| `restarted-from` | optional | tooling | `text` | What the run restarted from. |
| `parent-thread` | optional | tooling | `text` | The parent's thread, a raw `channel:ts`. |
| `duty-cache-round` | optional | tooling | `text` | The duty cache round. |
| `duty-cache-life` | optional | tooling | `text` | The duty cache life. |
| `duty-cache-turns` | optional | tooling | `text` | The duty cache turns. |
| `preset` | optional | tooling | `text` | The preset the run uses. |
| `credential` | optional | tooling | `text` | The preset credential holder. |
| `cli-asked` | optional | tooling | `word` | The CLI service asked for. |
| `routine` | optional | tooling | `routine` | The routine the run executes. The proxy and the parent write it. |
| `routine-stack` | optional | tooling | `text` | One stack frame a line, bottom first. |
| `day-first` | optional | tooling | `word` | The day-first mark. |
| `output-file` | optional | tooling | `text` | The session log path. |
| `transcript` | optional | tooling | `audit-path` | The run's own log under the audit store. |
| `agent-log-thread` | optional | tooling | `text` | The tracking thread, a raw `channel:ts`. |
| `session-thread` | optional | tooling | `text` | The session thread, a raw `channel:ts`. The proxy and the parent write it. |
| `description` | optional | tooling | `text` | The dispatch description. The proxy and the root write it. |
| `session-comment` | optional | tooling | `text` | The session title or comment. The proxy and the parent write it. |
| `conversation-threads` | optional | tooling | `text` | The conversation threads the run reads, raw `channel:ts` each. |
| `spawns` | optional | tooling | `item-names` | The dispatch item the run spawns for. |
| `spawned-by` | optional | tooling | `item-names` | The board item the run works on. |
| `mdsc-select-projects` | optional | tooling | `project-ids` | The item's projects, copied as the item has them. |
| `mdsc-project-selector` | optional | tooling | `text` | The item's project selector, copied as the item has it. |
| `item-products` | optional | tooling | `product-ids` | The item's products, copied as the item has them. |
| `projects` | optional | tooling | `project-ids` | The older projects line. |
| `products` | optional | tooling | `product-ids` | The older products line. |
| `run-process` | optional | tooling | `text` | The root session's server process. |
| `agent-less` | optional | tooling | `flag` | `true` on an agent-less parent record. |
| `workers` | optional | tooling | `text` | The parent's worker count. |
| `pending` | optional | tooling | `text` | The parent's pending queue. |
| `children` | optional | tooling | `text` | The parent's children, empty at write. |
| `exit-code` | optional | tooling | `word` | The run's exit code, a whole number or `unknown`. The proxy and the plain-agent close write it. |
| `supervisor-process` | optional | tooling | `text` | The supervising shell, `<pid> <start>`. The proxy writes it at launch. |
| `resolved-at` | optional | tooling | `date-time` | When the record closed. The proxy, the plain-agent close and the parent write it. |
| `armed` | optional | tooling | `enum yes, no, unknown` | Whether the run read its armed file. The proxy writes it at close. |
| `armed-at` | optional | tooling | `date-time` | When the run armed. The proxy writes it at close. |
| `death-told` | optional | tooling | `text` | When a death was told, a UTC stamp. The death control thread writes it. |
| `death-asked` | optional | tooling | `session-id` | The open question about a death, its id. The death control thread writes it. |
| `end-told` | optional | tooling | `date-time` | When the end notice posted. The spawn proxy writes it. |
| `end-reason` | optional | tooling | `text` | Why the run ended, a signal or a refusal. The proxy writes it at close. |
| `killed-by` | optional | tooling | `text` | Who killed the run, the name of the console's user. The manager's kill and the harness stop write it before anything is signalled. |
| `killed-at` | optional | tooling | `date-time` | When the run was killed. Written with `killed-by`. |
| `restarts` | optional | tooling | `word` | How many times the harness restarted the run. The proxy writes it at close. |
| `likely-permissions` | optional | tooling | `text` | The permission entries the start named, `<tool>:<target>` each. The spawn-session writer writes it. |
| `document-contract` | optional | member | `literal session-item.spawn` | Names this contract. The writers write none. |

## Value forms

- `literal` — exactly the text shown after it.
- `text` — free text on one line.
- `enum` — one of the values listed after it.
- `session-id` — one session id.
- `member` — one team member name, or `human-owner`.
- `owner-name` — a `member`, or a non-acting owner such as an external contact.
- `reviewer` — `human-owner`, a member, a session, `<session-id>:<member>`, a routine, or `none`.
- `workspace-name` — a workspace's basename, or `unknown`.
- `word` — one word, no space.
- `flag` — the word `true`.
- `date-time` — `YYYY-MM-DD HH:MM ±HHMM`, numeric offset, never a zone abbreviation.
- `routine` — a routine's file name without `.md`, such as `magic-team.research.routine`.
- `item-names` — bare item names, no folder, no `.md`, comma-separated, no brackets.
- `project-ids` — comma-separated project ids of the distro, no spaces, no empty entry.
- `product-ids` — comma-separated product ids, lowercase letters, digits and hyphens, no spaces, no empty entry.
- `audit-path` — a path under the audit store, as the audit reader names it.

## Body

- After the frontmatter: a `# Spawn session: <id>` title line, or `# Agent-less parent session: <id>` on an agent-less parent record.

## Rules

- [store] A member never writes a spawn record. The writers write it whole at the start.
- [store] The scope lines are the board item's own scope lines, copied as the item has them.
- [judged] The body's level-1 heading names the session id.
