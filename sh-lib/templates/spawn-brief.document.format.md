---
maintainers: magic-coordinator, magic-librarian, magic-architect, keeper-myx, human-owner
---
# spawn brief — the mechanical part of a `spawn-prepare-brief`

Normative contract: this file's own `# Contract` section, at its end. Where it and the rest of this file disagree, `# Contract` wins.

Not a member/routine contract — this is the fixed text the tooling fills and emits as the mechanical half of a spawn brief. The spawning session still supplies the judgement half: which warnings are relevant, the held context, and what it checked.

## Contents

- Summary
  - Goals
  - Scope
- Skeleton
- Contract

# Summary

The part of every spawn brief that tooling produces the same way each time: the target member, the tool routing, the read-and-obey line naming the member's duty file and the session's routine, the routine's session kind and the routine that defines it, the routine's executors and invitees, and the open warnings.

## Goals

- A brief's mechanical parts come from a real, readable file, never from a hidden marker or text built inside code.
- Changing the wording is an edit to this file, not to the operation that fills it.

## Scope

- Does: fix the text and the slots of the brief's mechanical block.
- Doesn't: carry the judgement parts. `magic-coordinator.armed.md`'s `spawn-prepare-brief` step states those.

# Skeleton

```
SPAWN-PREPARE-BRIEF: {{member}}
tool-routing: use the tools and MCP this session was given, in the ways your instructions prescribe.
- Read --member-help {{member}} when unsure how a tool works.
- Follow what a refused call says: the tool to use instead, or the REFUSAL-ID to escalate by.
- Report a blockage the prescribed way, so the tooling can be polished.
- Never hack around it.
- Do not research source code unless it is the task.

[native] tools: first, in one call: ToolSearch select:mcp__myx_distro__Skill,mcp__myx_distro__Read,mcp__myx_distro__Grep,mcp__myx_distro__Glob,mcp__myx_distro__Edit,mcp__myx_distro__Write,mcp__myx_distro__execute,mcp__myx_distro__Wait,mcp__myx_distro__SendMessage,mcp__myx_distro__SubagentHandback
[native] skillset-reader: mcp__myx_distro__Skill {name: <member>, file: <file>}, for example {name: magic-team, file: magic-team.armed.md}
[own] skillset-reader: Skill {name: <member>, file: <file>}, for example {name: magic-team, file: magic-team.armed.md}

scratchpad: your own files go in the output/ folder this dispatch's own "## Your sandbox" section names

read-and-obey: read {{member}}.armed.md and {{routine}} through the skillset reader, in full, before you act. Obey them.
session-kind: {{kind}}, defined by {{kind-routine}}.
- Read {{kind-routine}} the same way.
- Its Opening steps run before the Opening steps of {{routine}}.
- Its Closure steps run after the Closure steps of {{routine}}.
- Its rules and tooling apply as well.
- `DistroAgentsSession.fn.sh --get-routine-text {{routine}}` prints the routine mixed in that order.

code-requirements: before you write or change code, read reference/code-craft.md and reference/shell.md of magic-developer through the skillset reader, in full, and obey every rule in them: hold every changed file against them rule by rule, and a changed line that breaks any rule is a defect to fix, never to keep.
- A fix removes or simplifies code, and never adds a cache, a fallback or a wrapper.
- Inline each trivial function at every call site, in whatever file the call stands.
- Put each operation in its own file, and load a file only where its call is reached.
- In bash 3.2, never slice long strings by pattern, and never read large files with `read -d ''`.
- Make each change through the apply line, with a check red on base and green on the lane.
- State each touched call's cost in milliseconds, before and after, in the handback.
- The work is done only when it works and no call it touches got slower.

Read these two sections of magic-team/magic-team.armed.md with section and not the whole file:
- {name: magic-team, file: magic-team.armed.md, section: Nothing stops on its own: log, escalate, resolve|Every message is addressed, tagged, and sent on a real channel}

[scan] input-scan: input-scan.md in your own input folder holds this routine's input scan ({{scan}}), taken at start, whose header carries that instant.
[scan] - Read it first, by line range, before anything else.
[scan] - Do not run the scan again.
[lock] routine-lock: {{lock}} -- the spawner holds this routine's lock for the session and gives it back at its end.
[lock] - Update that document only with `--update-routine-state` (DistroAgentsSession.fn.sh), as often as you have updates.
[lock] - Never lock or unlock it.

executors: {{executors}}
invitees: {{invitees}}

## open warning-* items
{{open-warnings}}
## standing directives in force
{{directives}}
## your access
{{access}}
When done, hand back and Wait until dismissed.
```

# Contract

- rule: `{{member}}` is the target member's bare name.
- rule: `{{routine}}` is the resolved routine's own filename.
- rule: `{{kind}}` is the session kind the resolved routine names in `requires-session-kind:`, and `{{kind-routine}}` is the filename of the bundled routine that defines that kind (the routine itself, for a kind routine).
- rule: `{{executors}}` is the resolved routine's own `executors` frontmatter value.
- rule: `{{invitees}}` is the resolved routine's own `invitees` frontmatter value, or `none` where that field is absent or empty.
- rule: `{{open-warnings}}` is one `- <warning-item-filename> [<state>]` line per open `warning-*` board item, across `backlog`, `pending`, `running`, `blocked` and `parked`, or `(none open)` where there is none.
- rule: `{{directives}}` is one line for each standing directive in force that is not a warning (the warnings are listed above): `- order <id> (until <date>): <text>` for an order of the human-owner, with no `until` where it has none, and `- note <item>: <heading>` for a coordinator note that stands; or `(none in force)`. It is read from the state-note and the coordinator's inbox (`AgentDispatcherTools.fn.sh --standing-directives`), and it is part of the brief's per-run text, so it is given in the task block of the first message and never in the system text.
- rule: `{{access}}` is the short block of the member's access, from the layers the holds check reads (`AgentsToolsPermissionAccessBlock`): a `refused tools:`, `refused reads:` and `refused writes:` line for the standing deny rows of the member and the deny rows of the routine (its `access-control:` rows for the member, `participants`, or `executors` where the member is one), an `always open:` line naming the session sandbox where a path is refused, a `your routine adds tools:`, `reads:` and `writes:` line for the routine's allow rows, and always the ask line that names RequestPermission and the human-owner. A line with nothing to say is left out.
- rule: `{{scan}}` is the scans the resolved routine's `input-scan-def:` lines name (its own lines, else its kind routine's), joined by `, `; a line tagged `[scan]` is emitted, without its tag, only for a routine that declares one.
- rule: `{{lock}}` is the resolved routine's `routine-lock-document:` value (its own, else its kind routine's); a line tagged `[lock]` is emitted, without its tag, only for a routine that names one.
- rule: a line tagged `[own]` or `[native]` is emitted, without its tag, only into a brief for that harness: `native` for a `*-native` client, `own` for the universal harness.
- rule: every line outside the slots is emitted exactly as written here.
