# MAGIC.md — myx.distro-agents

Maintainer notes for this package. Each entry is something that matters when you change the code and
that the code and docs do not readily tell you.

- How to install, configure and use the package: [README](README.md) and its [docs/](docs/) pages.
- Call contracts of public operations: `sh-lib/help/Help.DistroAgentsTools.help.md` (`--help`),
  `--member-help <member>`, `--help-setup-<domain>`, and the syntax of one operation, `--help-syntax [<op>]`.
- Internal operations (`--intern-*`) have no help. Their essentials are kept below, in the section of
  the subsystem they belong to.
- Team-wide rules (git, evidence, controls, wording) are in `magic-team/magic-team.armed.md`, not here.

## Contents

1. Dispatcher and code layout
2. Environment and context resolution
3. Shell and awk gotchas
4. Writing code here
5. Configuration and local state
6. Our data, and the files we generate for others
7. The `--owner-setup-*` family
8. Installation and integrations
9. Hooks and workspace restrictions
10. The agents console
11. Spawning and sessions
12. The main loop and the root harness
13. The `myx.distro` MCP server
14. The universal harness
15. Harness tools
16. Team data, board and inbox
17. Routines: locks, scans, day rhythm
18. Slack
19. Email, Trello, Atlassian
20. Questions, decisions and review
21. Permission refusals and grants
22. Test instruments
23. Owner resolutions, 2026-10-30 and 2026-10-31

---

## 1. Dispatcher and code layout

- **One dispatcher.** `DistroAgentsTools.fn.sh` has exactly one top-level function and one `case`, like
  every sibling `Distro*Tools`. New operations go inline in that `case`. Never a separate
  `DistroAgentsTools<OpName>` function per operation.
- **A helper shared by one family lives in that family's include**, not at file scope.
  `AgentsToolsAssertBareName` (in `AgentsTools.BareName.include`) is the bar for "general";
  it is not licence to add more file-scope helpers. The harness's `AgentsHarnessBareName` asks the
  same gate.
- **A source stays at the top only if every hot path of that file uses it.** Every entry script and
  shared include loads, before its `case`, only what each of its operations reaches: the context, the
  front door, the one family include. Anything else is sourced in the branch or function that needs it,
  in the form `type <Fn> > /dev/null 2>&1 || . "<path>"`, and repeated where two branches need it. A

  static list, or a value one branch reads, is written in that branch, never at file scope.
- **One arm per group of operations.** A family arm sources one include, or several when one gets too
  big. Size is the only reason to split. A family arm works only because every stub of that family
  lives in the include it sources. A stub placed in another file is not routed, and nothing reports it.
- **One include per operation, one per kind of source (S28.1).** A call reads only its own path.
  - The Slack router `AgentsTools.MemberCommsSlack.include` holds the stubs and one arm per operation. Each arm sources `AgentsTools.InternOpCommsSlack<Operation>.include`.
  - File-info has its own include, which `--slack-file-info` and file-fetch both load. Send carries the mention and presentation helpers.
  - A Wait runs `AgentsTools.MemberWait.include`, then `MemberWaitSources`, `MemberWaitRun` and `MemberWaitResult`. Each ends by sourcing the next.
  - `MemberWaitCore` holds the helpers the probes share. One piece per kind of source is read only when the wait holds a source of that kind: `Slack`, `Replies`, `Ask`, `Mentions` (mentions and tagged), `Dms`, `Chat` (chat and scan), `Local` (file, process, inbox, board, wake).
- **Order matters.** The comms routes come before the `--member-*` route, or the broader glob takes
  them. An arm that claims a prefix (`--intern-op-slack-*`, `--intern-op-permission-*`) must have any
  differently-routed op of that prefix above it.
- **Family routes.**
  - the coordinator's own comms operations → `AgentsTools.MagicComms.include`.
  - `--client-comms-*` → `AgentsTools.ClientComms.include`.
  - `--<service>-*` (the tool file of the platform) and
      `--intern-op-comms-<service>-*` share one arm per platform.
  - `--intern-op-atlassian-*` → `AgentsTools.InternOpAtlassianCall.include`.
  - `--magic-<routine>-*` → `AgentsTools.Magic<Routine>.include`, one explicit
      arm per op even where two arms are identical today.
  - `--manager-*` → `sh-lib/manager/AgentsTools.Manager.include`, one further
      include per subject, `AgentsTools.Manager<Subject>.include`.
- **One team, two organisations.** A call reaches our own organisation unless it is on the client
  side: a `--client-*` operation, or a `client:` address, of a `client-*` member
  (`AgentsTools.CommsSide.include`). A `client-*` member's own settings for an outside system are the other
  organisation's. They are read on the client side only, with nothing of the
  team's read in their place.
  The prefix and the address select the side, never a credential the member happens to hold.
- **All non-member Slack code is in `sh-lib/slack/AgentsTools.CommsSlack.include`**: the shared helpers, the
  in-context helper `AgentsToolsSlackCheck`, and `--intern-op-slack-call` and `-check-scopes` (whose
  `--scope-source` may name an `AgentsTools*` helper). The dispatcher holds no Slack code. Any include may source that file just for its helpers. It is a library: sourcing it defines its functions and runs nothing, and its two operations run through `AgentsToolsCommsSlackRun`. An unimplemented `--intern-op-slack-*` name is still refused there.
- **One operation calling another** recurses into `DistroAgentsTools` itself (the
  `DistroLocalTools --upgrade-installed-tools` precedent) when it needs what
  the dispatcher does on entry. Either the call is a root entry, or it names a
  member whose workspace can differ from the caller's. That is the
  member-workspace switch. Code already running in a set-up context, acting for its own member or for
  none, calls an in-context helper instead. That helper is an
  `AgentsTools<Area><Thing>` function in its family's include, sourced without
  running that include's `case`, with no `--` operation of its own.
- **An external caller runs a script; an internal caller sources the include in a subshell.** A script
  also sets up the execution context, which is why the MCP daemon execs the tooling. Re-entering the
  whole script makes an internal caller pay for option parsing twice.
- **An include is spelled `$MDLT_ORIGIN/myx/<package>/sh-lib/<folder>/<file>`**, whole, or after a
  `${MDLT_ORIGIN:-<default>}` default, `<folder>` being the file's folder under `sh-lib/`. No resolver and no map stand between the spelling and the file. A move of a
  file is one plain replace of the paths that name it.
  `AgentsOriginPathsExistCheck` (`sh-test/common/`) does the checking.
- **`--intern-` is a namespace, and the next segment is the kind.** `--intern-op-*` is operations,
  `--intern-tool` is tools (the harness arm that runs one tool and exits). `--intern-mcp-*` and
  `--intern-main-loop` follow the same shape. A new kind needs the human-owner's approval.
  The console's manager screen starts by `--manager`, which has help and is no `--intern-` kind.
- **Prefix rule for a new operation**: name it by who may call it. Older `--intern-op-*` ops used by tooling break it.
  - `--intern-*` when tooling uses it, even if member stubs call it too.
  - `--intern-op-*` only when member stubs alone use it.
  - `--member-*` for any member, the tooling checking access on its arguments.
  - `--magic-*` for the coordinator only.
  - `--owner-*` for the human.
  - `--manager-*` for the console itself, a member of nobody, taking no member as
    its second word. It is refused from inside any member's session, the
    coordinator's included (`AgentsToolsManagerCallerCheck`, asked once where
    the family is dispatched).
- **`--intern-*` is left out of the help.** Out of `Help.DistroAgentsTools.include` syntax lines and out
  of the help.md reference and examples. A public entry that must contrast itself with an internal op
  says so in behavioural terms, without naming the internal op.
- **`--help-syntax [<op>]` is the syntax lines, filtered** (`Help.DistroAgentsTools.include`). With no word it prints those of every operation. With an operation, it prints
  that one's. With a word ending in `-`, it prints those of every operation it
  begins (a family, `--magic-`). A word that names none is refused. Without it the syntax block is the
  entry points a reader starts from: every other operation's syntax sits behind `--help-syntax`, and the manual
  behind `--help`. The lines are the manual's own syntax lines, which the include's match one for one.
- **A tool file of the front table answers the three forms itself** (`AgentsToolsFrontSyntaxLines`, `AgentsToolsFrontHelp`).
  A bare call prints the syntax line of each of its operations, its first form
  where one has several. `--help-syntax` prints every form of every one of
  them, and `--help` renders its own manual. The syntax lines are read from that file's own manual, `Help.<file>.help.md`,
  and the shared include only where no manual is there to read. So one
  operation's forms cannot drift apart in two places. The manual's `##  Options:` says what each operation does, which is also what the tool
  index prints for it.
- **`--mdat-output-format json`, before the operation word,** wraps one of the
  operations that implement a harness or an MCP tool as one JSON object. That
  is `agentsToolOperations`, and it ends with that status. Those are the list
  `DistroAgentsTools.fn.sh` at the top of `execute`: those the harness's tools
  run, and the one behind `{"operation":<word>,"status":<rc>,"result":<its
  output>}`. Every other operation runs as without it, and a word but `json`
  is refused. `AgentsBatchToolsCheck` holds the list to the words the harness
  runs.
- **An operation renamed or retired is deleted, with no alias**: its name is not kept as a shim in the dispatcher. Its callers
  and the skillset are swept in the same change. A call by an old name is refused with the new name in the message
  (`AgentsToolsFrontRetired`, `sh-lib/harness/AgentsContext.FrontTable.include`), and does nothing else.
- **A process that loaded the dispatcher before a routing change keeps its old arm table.** A bare-name
  call there can route to an include that no longer exists. A call by full script path is not affected.
  The process must restart.
- **Comments**: one short line inside code, a few lines at most in a header. Anything longer belongs
  here. Large comment blocks cost load time.
- **The console launcher has no help pair of its own.** `DistroAgentsConsole.sh` is generated like the
  four sibling `Distro*Console.sh` launchers, and none of them implement `--help`.

## 2. Environment and context resolution

- **`AgentsContext.include` is a parallel kernel, not a subset of `SystemContext.include`.** It defines
  `Require`, `Agents` and `DistroAgentsContext` only. Inside `DistroAgentsTools` and on the MCP
  `execute` surface, `Distro`, `Action` and `DistroSystemContext` are undefined until bootstrapped, and
  `PATH` has no `sh-scripts` directory.
- **The bootstrap guard `[ -z "$MDLT_ORIGIN" ] || ! type DistroSystemContext` is what makes a later
  `Distro <Tool>` resolve.** Never remove it as redundant. A new site that needs those functions needs
  the same two lines.
- **`Require <Tool> ||:` comes before `Distro <Tool>`.** `Require` resolves by file through
  `$MDLT_ORIGIN`; `Distro` tries `type`, then `PATH`. The `|| :` leaves the verdict to `Distro`'s exit.
  Sourcing `SystemContext.include` alone is not enough: `Distro` still fails, because only a console
  session has `sh-scripts` on `PATH`.
- **This context keeps origin resolution local** and delegates the rest, because it must serve
  remote-only and deploy-only workspaces. Its `SetInputSpec` is the parent's with the tier half removed;
  it sets no `MDSC_*`. Making it an alias of the system context breaks `.local`-only workspaces.
- **An index read always goes through the system dispatcher.** `ListDistroProjects` and
  `ListDistroDeclares` call `DistroSystemContext` inside their own bodies.
- **Environment init in `DistroAgentsTools.fn.sh`.** `: "${MDLT_ORIGIN:=$MMDAPP/.local}"` at file load is
  only a default. The real init is in the tail guard (the executed-only `case "$0"` arm, above the help
  branch): `DistroAgentsContext --run-from-detect`, then `DistroAgentsContext --distro-path-auto`.
  `--run-from-detect` enters `AgentsContext.include`'s idempotence guard (`--init-variables|--run-from-detect`),
  which sources `AgentsContext.SetInputSpec.include` when `MDLT_ORIGIN` or `MDLT_OPTION` is empty.
  `--distro-path-auto` has no arm there; it falls to the `*)` delegation and reaches
  `SystemContext.SetInputSpec.include`, which reads `MDLT_CONSOLE_ORIGIN` and re-exports `MDLT_ORIGIN`.
  An operation arm cannot do this work: the bootstrap and the `MDAT_DATA_ROOT` preamble run before the
  `case`. A sourced caller must never trigger it.
- **The workspace-root guard does not stop the script by itself.** At the head of `DistroAgentsTools.fn.sh`, a
  missing `$MMDAPP/.local` is refused by an `exit 1` inside a subshell. What ends the script is the `set -e`
  on the line above it. Remove or reorder that line and the guard becomes a message the run walks past.
- **`MDLT_OPTION` is the only witness that resolution ran.** The file-load default always sets
  `MDLT_ORIGIN`, so a guard on `MDLT_ORIGIN` alone is dead code here. `DistroSourceTools.fn.sh` and
  `DistroDeployTools.fn.sh` do not default it, so the same test is live there.
- **A caller must not export both `MDLT_ORIGIN` and `MDLT_OPTION`.** That skips resolution and takes the
  pinned origin unchecked. An arm sourcing an include missing from the pinned tree exits 1 with a bare
  file-not-found, which an MCP host cannot explain. Where the include exists,
  a stale copy answers confidently. This is why the `myx.distro` MCP registration writes no `env` object.
- **The refusal has its own check**, `sh-test/harness/AgentsPinnedOriginRefusalCheck.test.sh`.
- **A command run through an operation inherits the resolved environment.** That is why the MCP
  `execute` lives here: `myx.common`'s MCP path does no environment init.
- **Reaching a `List*` tool.** `Require <Tool> ||:`, then `var="$(Distro <Tool> …)" || status=$?`,
  which keeps `ListDistroDeclares`' own `set -e` inside the subshell. Never spawn
  `ListDistroProjects.fn.sh` by path.
- **An `MMDAPP=` prefix on such a call is checked before it is dropped.** It is a no-op where the arm
  resolves through the distro context, and load-bearing where the arm reads `$MMDAPP/...` directly
  (`DistroSourceTools --list-namespace-roots`).
- **`myx.distro-.local` generates a wrapper named `DistroAgentsTools`** (`Distro<ITEM>Tools`). It is
  install-time and subshell-scoped and never meets this package's tool at runtime.
- **`myx.common`'s `setup/agentMcp` and `remove/agentMcp` are not for this package.** They act on the
  `myx.common` registration; `remove/agentMcp` would delete it. Call `myx.common` public commands only;
  copy an internal idiom rather than reach into it.

- **`MDLT_ORIGIN` is the folder whose child is `myx/`.** So `$MDLT_ORIGIN/myx/<package>/...` resolves: `$MMDAPP/source` for a source tree, `$MMDAPP/.local` for an install. Point it at the package root, and every include resolves under a doubled `myx/myx/`. The run then refuses at once with `No such file or directory`.

## 3. Shell and awk gotchas

- **An `EXIT` trap set inside an op replaces the caller's.** Every op is an arm of one function in one
  process, and `trap - EXIT` then clears the caller's too, silently. An op reached through `$( )` runs

  in a subshell and cannot do this; a plain call can. Explicit cleanup on every return path misses
  `set -e` aborts and signals. The form with neither defect is a trap inside a `( … )` subshell, armed

  before the file is created (examples: `--owner-workspace-forget`, `LocalTools.Config.include`).
  `--intern-op-slack-call` installs and clears its own trap, so callers of it install none.
- **A temp claim made inside `$( )` re-runs the caller's own `EXIT` trap when the substitution ends.**
  `AgentsToolsTempClaim` captures `trap -p EXIT` at claim time and chains it, so the enclosing caller's
  own cleanup fires early and deletes its file. So an op that sets its own `EXIT` trap must not reach a
  claiming op inside `$( )`.
- **`$(…)` returns when the pipe has no writers, not when the command exits.** Never capture an
  arbitrary or caller-supplied command that way: a background child holds the pipe open forever. Write
  to a file and read it back; `wait "$pid"` where needed. `$( )` is fine for our own self-contained
  commands. A `$( )` capture also truncates bytes at the first NUL.
- **`set -e` containment around executed code**: `(set -e; eval "$(cat)") || execStatus=$?`, then
  `set +e` before returning non-zero. Dropping the `||` kills a long-running server on any failing
  script.
- **A bracket range in a `case` pattern is collation-dependent.** Under `en_US.UTF-8`, `[a-z]` matches
  `A`. Enumerate every accepted character instead. Use named classes like `[[:cntrl:]]` only as a gate.
- **awk built-in names (`close`, `index`, `length`, `split`, `sub`, `system`) as parameter names are a
  parse error** with a misleading message. Two-word camelCase names cannot collide
  (`magic-developer/reference/code-craft.md`).
- **Never `RS='\0'` to slurp a file.** It becomes the empty string, which is paragraph mode: everything
  after the first blank line is dropped. Use `RS="\004"` or rejoin records.
- **Pass text to awk through `ENVIRON`, never `-v`.** `-v` decodes backslashes: paths break and a literal
  `\t` becomes a tab.
- **An awk function that is not loaded fails at call time, not load time** (exit 2 in gawk and
  one-true-awk). A stream whose first records do not reach the call runs fine, then dies.
- **`mv -n` returns 0 when it refuses to overwrite** (Darwin). Test `[ -e ]` before the move.
- **`mv` keeps mtime.** A file moved somewhere that starts a clock needs `touch`.
- **`stat(1)` differs by platform** (`-c` GNU, `-f` BSD). A file's mtime is read with `date -r FILE`,
  the same on all three platforms (BSD `-r filename`, GNU `-r FILE` = `--reference`), so it needs no
  `$OSTYPE` split and no probe. What `date` cannot read — a file's mode or owner — still goes through
  `stat`, its flavour decided by `$OSTYPE` or one probe against `/`, never by a `bsd || gnu` retry,
  which concatenates partial output. For ordering, `ls -tr` avoids `stat` entirely.
- **`date(1)` arithmetic is not portable** (`-v+30M` vs `-d '+30 min'`). Use `date +%s` and shell
  arithmetic.
- **`uuidgen` prints upper case**; a `--session-id` must be lowercased.
- **bash 3.2**: no `lastpipe`, so a `| while read` loop's variables are lost (use files). `wait` returns
  early when a trapped signal arrives; re-wait with `while kill -0 "$pid"; do wait; done`. Under
  `set -e`, an `EXIT` trap sees `$?=0` after a syntax error. A failed redirection on a special builtin
  ends a POSIX shell (FreeBSD `sh`).
- **A `${` followed by `$` is no shell, and `bash -n` reports the file clean.** It fails at run
  time with `bad substitution`, and no parse gate reaches it. `${${x##*/}}`, a two-step basename folded
  into one expansion, is the same shape. `sh-test/text/AgentsExpansionShapeCheck.test.sh` holds both
  spellings out of `*.sh` and `*.include`.
- **After `curl … | while read`, test `${PIPESTATUS[0]}`**, captured on the next line, not `$?`.
- **`mkdir` is the lock primitive.** `flock` is not on bare FreeBSD or Darwin.
- **A spin loop whose counter resets after each sleep is not bounded.**
- **`kill` a job's process group, not its pid**, and only while its leader is
  still the process that was kept as it was started
  (`AgentsToolsRunGroupBegan`). Once the leader has ended, what is left
  is ended one pid at a time (`AgentsToolsRunGroupLeft`). It never ends
  the group by a number that is no longer its own. Fork under `set -m` and put the whole pipeline in the
  backgrounded subshell, or `$!` names the last process while the group id is the first.
- **`nohup` sets `SIGHUP` to ignored in the child.** Use `SIGUSR1` to signal a holder.
- **`myx.common lib/catMarkdown` is the one Markdown renderer.** Its `--spans` output serves a program
  that draws the text itself, and the manager screen draws only that. It is plain POSIX awk.
- **A `DistroAgents*.fn.sh` sourced with an argument defines functions and runs nothing.** Its dispatcher
  sits at the foot behind a `BASH_SOURCE` test, so an argument reaches no operation. The sourced form's
  exit status is 0, and the silence of a write that never ran reads exactly like success.
- **An empty name probe is not an absent capability.** `command -v <name>` answers what a shell finds by a
  name, and says nothing about a known path. macOS ships `jsc` at
  `/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc`, and
  `sh-test/check-fixtures/vscode-panel-check.node.stub.sh` runs a script on it. Before reporting a
  capability absent, read the tree's own mechanism for it, and put one known positive through the probe.

## 4. Writing code here

- **Conventions come from `myx.distro-source` and `myx.distro-deploy`.** This package is the drifted
  one. A pattern found here is not precedent until a daily-used sibling confirms it. A count of sites
  in this package proves nothing.
- **Prefer awk or POSIX shell in `sh-lib/`.** Use Python only when needed, and say why at the call site.
  `python3` is a real runtime dependency of comms and session-context paths, but not of a bare
  `--owner-setup-*` run.
- **A parser already exists for every shape we read** (frontmatter, board headers, Slack JSON,
  markdown, RFC822). Extend one; do not write another. JSON field readers are copies of one engine
  (`AgentsSlackJsonField.awk` and its lineage, `AgentsHarnessJsonField.awk`).
- **`--intern-merge-md-files [--do-index] [--section-prefix <N>] [--section-limit <N>] [--mixin
  [--section-exclude <glob>]... [--section-include <glob>]... <file-name> "<result-section-name>"]...`
  has no help; its contract is here.** Its name is the human-owner's own, approved as an `--intern-`
  kind in the refactorings epic. It merges markdown files into one document on stdout, in one awk
  process (`LocalMergeMdFiles.awk`). `AgentsToolsMergeMdFiles` is the same merge for a caller in the
  same process. Every file comes in by a `--mixin`, which names the section it becomes. A plain file
  argument is refused. A mixin's section is at level `--section-prefix` (default 1, `#`), and
  `--section-limit` levels (default 3) are kept from there. A file's own heading levels are reworked
  to their place under its mixin. A section deeper than the limit is replaced by one line naming its
  heading and its file. `--do-index` puts a `Contents` section first. A mixin's `--section-exclude`
  leaves out each section whose caption matches the glob. Its `--section-include` keeps only the
  matching sections, with the headings above them. A `#` inside a code fence is no heading, and a
  leading front matter is left out. Anything refused is status 1 and one error line, with nothing
  merged. `AgentsMergeMdFilesCheck` is its test.
- **Tests and fixtures live in `sh-test/` and `sh-test/check-fixtures/`.** Anything production code
  calls stays in `sh-lib/`. A check is `sh-test/Agents<Subject>Check.test.sh`, in `sh-test/` or in a
  subfolder of it one level down. Its name is its own in the whole of
  `sh-test/`. Nothing but a check ends in `.test.sh`. A fixture is named by its type:
  `<name>.<command>.stub.sh` or `.stub.py` for a stand-in of a command or a
  module. `<name>.include.sh` marks a rig part a check sources,
  `<name>.driver.py` a driver, and `<name>.legacy.<ext>` a kept previous
  implementation. A data fixture is named by its own extension.
  `AgentsRunTestsSubfolderCheck` holds both.
- **Generated content has two shapes only**: a body file at zero indentation (the caller indents), or
  one `printf`. No heredoc, no stack of `printf` lines, no `eval`-expanded template. A runnable artefact
  is a real script installed by copying. A refusal message lives in the file that says it.
- **Installing a generated file over its target**: the writer emits, the caller installs, through a temp
  beside the target and a same-directory rename. Several temp spellings exist (`<t>.$$` in a trapped
  subshell, `<t>.$$.tmp`, `mktemp <t>.XXXXXX`, `<t>.tmp.$$` in `AgentsTools.Install.include`). Do not convert one to another. A new site uses its file's form. The exception
  is a new `$$` name, which is never that form: `mktemp <name>.XXXXXX` is the
  one correct idiom now. Never under `/tmp` (no atomic rename, symlink
  planting). Set a mode on the temp, never the target. Check the entry landed by re-running the
  idempotent writer and comparing.
- **Scratch paths**: a tool's own scratch goes in the calling session's `output` folder where there is one, and in
  the workspace's `.local/temp` otherwise. The rule is two lines at each site, with no include, function or
  variable for it (`AgentsTempNamesCheck` section 7 holds the sites).
  Below that folder a scratch dir is `mktemp -d "<base>/<name>-XXXXXXXX"` and a scratch file
  `mktemp "<base>/<name>.XXXXXX"`. Never `/tmp` or
  `TMPDIR`, so never `mktemp -d -t` or a `mktemp` with no template, which create there. The tooling
  uses neither: with no workspace, a call fails with a clear error. The harness's scratch is the
  spawn's sandbox `tmp/`, else `$MMDAPP/.local/agents/scratch/`. A name spelled with the shell's own process id (`<name>.$$`) is shared by
  every subshell of that one shell. So two writers of one call can collide on
  it. Such a name stands only where `AgentsTempNamesCheck` already lists it,
  with its reason. A new site that makes one fails that test.
- **A bash script of the package starts `#!/usr/bin/env bash`**, and the tooling
  starts one as `"$BASH" <script>`. That is the bash it runs in, never the
  script's path alone nor a fixed path to bash.
  Where `command -v bash` finds none, the tool, the harness and the generated console put the directory
  of the running bash at the end of `PATH`. The tool's entry exports `MDAT_BASH`, the running bash, which
  the Python starters (`LocalManagerScreen.py` of `myx.distro-.local`, `AgentsSlackSocketMode.py` here) start the tool with.
  `AgentsBashPathGuardCheck` lists the places left, each with its reason; `AgentsBashPathProofCheck`
  runs them on a `PATH` whose bash is a recording stand-in.
- **Severity marks**: `⛔ ERROR` for a fault, `🙋 WARNING` for a designed refusal. Keep the asymmetry. A
  warning inside a composed operation is lost in scrollback, so the closing summary repeats it.
- **The bare-name gate** (`AgentsToolsAssertBareName`) validates every member, item and document name.
  Never inline a `case "$x" in */*|.|..)` copy: it accepts spaces, `:` and a leading `-`. It returns 1
  and never exits.
- **A number is refused, never coerced** (`AgentsToolsAtlassianAssertNumber`). A value that reaches a
  query string unchecked can add parameters of its own.
- **Syntax lines**: `|` is exactly one of; `{a|b}` is at least one of; `[ ]` is
  optional. A set that is all required is joined with `/`
  (`JIRA_SITE/JIRA_USER/JIRA_API_TOKEN missing`).
- **Decide on structure, not message text**: an exit code, a field's presence, a status. Where text is
  all there is, match it exactly and anchored. A change whose scope was picked by a phrase silently
  misses sites that do not use the phrase.
- **`AgentsToolsClientToolPolicyFormatVersion` has no reader** and versions a record format that is gone.
  It stays until the human-owner says whether it is residue or intent.

## 5. Configuration and local state

User-facing behaviour is in [docs/configuration.md](docs/configuration.md).

- **Config lives in `$MMDAPP/.local/.agents/<entity>.agent.env`**, one scope per file, read through
  `--agents-config-option` at the moment a call needs it. Nothing is baked in at install time.
- **A read never creates a scope; a write does.** `LocalTools.Config.include` answers an absent scope
  directly. A typo'd or missing sub-command falls through to creation and then errors, leaving a
  phantom scope that looks like a configured member.
- **A new scope file is empty, mode 660 under a 770 directory.** Existence tells nothing; test `[ -s ]`
  or parse for the key. Any op that takes a member name checks
  `[ -d "$HOME/.claude/skills/<member>" ]` (or the member index) before its first config access.
- **Credential store guards.** `--owner-credential-store-verify` flags any `*.agent.env` not 660 and the
  directory not 770; it guards against chmod-ing the target instead of the temp. `-self-test` runs the
  chain under `umask 022` with a probe key. `-harden` fixes the two cases that never heal: a scope never
  written again, and a directory where no new scope is added.
- **`--owner-cleanup-purge` empties `$MMDAPP/.local/.cleanup` only, and takes no argument.** It exists
  because a blanket `rm` deny in the permission engine cannot be carved out by a narrower allow. It is
  not a general `rm` wrapper.
- **`.local/agents` is durable and nothing sweeps it.** The purge empties one folder; the team-data GC
  scans team-data locations only, plus `spawned/` folders linked to items it deletes. A new per-run
  directory under `.local/agents` needs its own named removal, decided before it is first written.
- **A console channel dir holds fifo, log, pid and meta only.** `--console-stop` removes it whole. A
  credential is sourced into the console environment, never staged there. `console.pid` and `holder.pid` each hold one line, `<pid> <start>`, written
  with one rename as the process starts. `--console-stop` and a start over a
  stale channel signal a process only while its pid is still that process. A
  file with no start is not signalled, and the operation warns and names the
  pid.
- **There is no file-drop queue**, by design. The FIFO plus a log sentinel is the queue for one producer.
  No queue/working/finished protocol exists in the family to follow.

## 6. Our data, and the files we generate for others

- **The rule: our harness and tools read only our own data and indices.** They never read back a file
  we produced for another product. The flow is one way: primary data → our index → derivative files.
- **Derivative, never input**: `.claude/settings.json`, `.claude/hooks/*`, `.local/agents/mcp.servers.json`,
  `.mcp.json`, `.vscode/mcp.json`, `~/.claude.json`, `.claude/copilot-add-dir.fragment`, and the member
  symlinks in the vendor link folders (`~/.claude/skills`, `~/.agents/skills`, `~/.copilot/skills`,
  `<ws>/.claude/skills`, `<ws>/.agents/skills`). A hook or server added by hand there reaches that
  external tool only. Reading one to verify it was written right is fine (`AgentsClaudeSettingsVerify.awk`,
  `AgentsMcpServerJsonVerify.awk`, the setup checks). The grants index builder is the one exception. It reads the HOME skills
  folder's own entries. Those tell a real skill folder from a link, and which
  workspace's source tree a link reaches (see "Places", below).
- **The harness `Skill` tool still serves a real folder** a user or vendor put in `~/.claude/skills`. A
  link there is ours and is skipped.
- **The comms cache** is the machine's own copy of every channel a member reads, one folder a channel:
  `$MMDAPP/.local/cache/comms/<service>/<channel id>/` (`AgentsTools.CommsCache.include`). The service is
  the partition, then the whole id as one filename-safe name, the service first: `slack/slack-<channel>`,
  `slack/slack-<channel>-<thread ts>`, and a direct conversation `slack-<user id>-<dm id>`, the user id
  the reading account's. A read through a `client-*` account carries that account first. Email keeps
  the same form, `email/email-<account>-<mailbox>`, a message keyed on its UID and its month the mail's
  own date (`AgentsTools.CommsEmail.include`).
  `.state.txt` is the head line of the read and how it is pulled, rewritten whole by the puller;
  `.pulling.txt` is the one-pull lock, made only where absent. The messages of a UTC month stand
  in its `YYYYMM` folder, one a line in `messages.txt`; a long body is its own file, and a file a
  message carried is fetched once, on demand. `.local/cache/comms/.interest/<service>-<id>` is the
  channel's last read. A read stops refreshing a mark once it is 48 hours old, and the hourly
  clean deletes one at 36 hours. Each reader keeps its own floor.
- **Primary sources and our indices** (in `.local/agents`):
  - hooks: `AgentsToolsClientToolPolicyHookRecords` (`AgentsTools.ClientToolPolicy.include`) →
    `harness.hooks.index`, valid while its version and the `cksum` of the policy and
    `AgentsHarnessHooksLoad.include` match;
  - MCP servers: `AgentsHarnessMcpServersPrimary` (`AgentsHarnessMcpConfig.include`) → `mcp.servers.index`;
  - access roots: `AgentsTools.ClientAccessRoots.include` → `harness.roots.index`.
  An index that does not vouch for this run is ignored, and the same producer code computes the answer.
  A stale index only costs time.
- **`harness.roots.index`** is written by `--make-harness-indices` with `MDLT_ORIGIN` empty, so one index
  serves every origin. Its fingerprint covers workspace, `HOME`, `MDAT_SKILLSET_ROOT`, the names
  under both member-link directories. It also covers the `cksum` of the
  include, the index code, the grants registries, the two place registries and
  `grants.index`. Origin-derived roots and a member's own scratch
  roots are merged at run time. It cannot see a link retargeted outside those directories, or one
  retargeted in the same second the index was written.
- **Where team data lives: two places.** A workspace's own data (`members.registry`,
  `permissions.registry`, `permissions-tags.registry`, `grants.index`, indices) is in `$MMDAPP/.local/agents`.
  `$HOME/.agents/magic-team/` holds only what exists and where to look. That is
  `members.registry` (member, workspace root, link kind, path, member dir,
  TAB-separated), `directories.registry` (pointers: place name, workspace
  root), `member-homes.registry` (member, home workspace root). Last comes
  `permissions.registry` (pointers to workspaces that publish grants, whose
  rows every `grants.index` joins). Defined in `AgentsTools.TeamRegistry.include`.
- **Places** (`LocalTools.Places.include (myx.distro-.local)`). A place is a `workspace` (always read-write) or a
  `directory` (`read-only` or `read-write`); registering one grants nothing. A workspace's own `.local/agents/directories.registry` holds its places for
  this host (name, kind, ceiling, path, declared-by), its own row first, from
  its `magic-team:directory:` and `magic-team:workspace:` declares. Host glob
  comes last, as for `team-member`. It also holds the owner rows of
  `--owner-workspace-upsert`.
  `--intern-directory-register` rewrites it on every update, and its pointers, each under its lock; an
  unread project selection keeps the declared rows. The merged list (`--owner-workspace-list`) reads
  every workspace's file through the pointers. The same name and path is one place; the same name with
  another path: the local row wins, else one warning and `name@workspace`. `--intern-directory-resolve` and `--intern-directory-of` (`name:relative`)
  resolve through it. Members read it by name only (`--list-places`,
  `--get-place-path`), and the projects by `--list-namespaces`. All three are
  routed with the place ops, and never switched to a member workspace. The workspace roots the member
  resolver and the `*` grant expansion walk are its `workspace` rows plus every pointer root.
  `known-workspaces.registry`, the earlier list, is never written. It is read as
  owner rows until the first registration or owner op imports it. Then its
  `.imported` marker ends its reading. Two names
  are built in, needing no registration: `.skillset-shared` is the machine's HOME skills folder;
  `.skillset-.local` is the workspace's own local skillset. Use either in a task, a document or a
  dispatch in place of a path. A custom place name may not start with a dot.
- **Member homes** (`AgentsTools.MemberHomes.include`). `--intern-member-home-register` registers the members a registered workspace
  without agents declares, by the member scan, as `source-declared` rows under
  that workspace's root. A `.` in their grants unrolls to it. Nothing is
  installed there, and their operations run where they are asked. It then picks each multi-workspace member's home. The order is a copy in a
  workspace with agents registered, then the most `magic-team:` lines naming
  it. After that comes a source link, then the first row. A member with no
  source copy, whose copies are all under a workspace's `.local`, has the
  newest of them as its home instead. That holds whatever their content.
  Nothing is warned. A warning prints only for two or more source copies, or for a copy of neither
  kind. One source copy with any number of `.local` copies says nothing. The machine `members.registry` keeps every row.
- **The member index** `$MMDAPP/.local/agents/members.index` and its `members/` view hold this
  workspace's own members only. Built by `--install-skillset-symlinks` and `--make-harness-indices`; a
  rewrite drops any link to another workspace's member. A member of another workspace is never materialised here. A reader that names
  one (routing, a spawn, the client sweeps) finds it through the machine-wide
  registry (`AgentsToolsTeamMemberDirectory`, the row holding its source
  preferred). Its operations run in its own workspace
  (`AgentsToolsMemberWorkspaceResolve`).
  `MDAT_SKILLSET_ROOT` defaults to `members/`; consumers read the variable and never spell the path.
  No fallback to a vendor link folder.
- **Sites that stay `$HOME` on purpose**: the `--scope user-home` fan targets, `~/.claude/settings.json`,
  `~/.claude.json`, and `~/.agents/magic-team/`.
- **`--install-claude-permissions` writes the machine-global `~/.claude/settings.json`** with the fixed
  grants only, and no file grant (`Read`, `Edit`, `Write`): the `PreToolUse` hooks decide.
- **The workspace set is a publication list, not team membership.** A member absent from the current
  workspace is not an error.
- **The access-root set is defined once, in `AgentsTools.ClientAccessRoots.include`.**
  `AgentsUniversalHarness.sh` uses it whenever no `--access-root` is given. The copilot fragment is a
  consumer, never a source. Where the include is missing, the harness refuses; it never falls back.
- **The workspace root is not in the access set.** Every `MAGIC.md` sits under `$MMDAPP/source`, which
  the unnamed set grants whole and a member reads by the floor's `source/**/MAGIC.md`. The workspace
  root holds nothing worth reading. Installed copies under `.local/myx/` are reachable only by a grant
  (magic-tester's). Do not widen the include.
- **A root flag replaces the whole default set**, and `--access-write-root` narrows writes to the roots
  it names. Adding one write root to grant a work directory revokes every other write, and the call
  still succeeds. The include keeps reads and writes apart; a verb-less flag like `--add-dir` cannot,
  so there a read root is also a write root. Writes are the work directories plus the roots a declared
  `Edit` grant names.
- **A grant's glob is decided per call** (the harness gate, the native hook). Only a `<dir>/**` row
  becomes an `--add-dir` root; the fallback fragment widens a glob to its literal base. A `namespace:`
  grant with no glob covers the whole namespace tree; give a glob, or use `project:` or `workspace:`,
  for a narrow grant.
- **Workspace paths are machine data.** `--owner-workspace-*` keeps them in the places registries
  above, never in a skill folder. A skill folder is a symlink into a repository's
  working tree, so data must never be written there.

## The comms event stream (S1.12)

- **The store is a stream of events, and nothing in it is ever rewritten.** A channel's folder holds
  `YYYYMM/events.txt`, one event a line, appended in arrival order. The month is a partition by the event's
  own arrival time, closed once the month has passed. A late event about an old message lands in the current
  month and names the older message in its `msg` column.
- **Sixteen TAB columns, always, in this order**: `id`, `e`, `msg`, `u`, `v1`, `v2`, `x`, `bot`, `sub`, `par`,
  `sender`, `track`, `sess`, `arun`, `adrun`, `body`. An empty column is the absence itself, so no reader
  counts fields to learn what it holds. Two escapes, applied to every column: `\037` for a newline, `\036` for
  a TAB, and `\r` dropped.
- **The kinds**, each with the columns it fills: `msg` (a message arrived, `v1` its own id), `rx` and `rx-`
  (a reaction appeared, and was taken away: `u` the reactor, `x` the name), `thr` (a thread's reply count in
  `v1` and its latest reply in `v2`), `thru` (a reply author, `u`), `fl` (a file: `v1` its id, `v2` its size
  and type, `x` its name), `att` (an unfurl: `v1` the target message, `x` its words), `edit` (`x` the new
  body), `post` (one of our own posts changed state).
- **`id` is when the event was seen, and it orders everything.** It is the `EventIdentifier` long form,
  `yyyyMMddTHHmmssSSSZ-` and six decimal sequence digits and three hex origin characters, 29 characters, so
  plain string order is time order. `--intern-comms-event-id` mints it: one thread a workspace, holding the
  last millisecond and the last sequence in memory, started on demand, answering through its request fifo and
  dying on idle. A thread and never a file, because a millisecond and a sequence cannot be kept by rewriting
  one, and because two passes inside one second must sort as time. The origin is the workspace's own number,
  read once for the thread's whole life.
- **A pointer is the last `id` seen, and it is exact.** `msg` keeps the message's own id, so an event about an
  old message takes a new id and reaches a reader that has already passed that message. The ingest's pointer is
  `.ingest.txt`, one line, and the ingest is its only writer: it never moves by itself, and a failed read leaves
  it where it was.
- **A removal is only observable by comparison.** Slack's read returns current state, so the ingest folds what
  the store already holds and emits `rx-` for a mark the store holds and the read no longer carries. A mark
  added and removed between two reads leaves nothing.
- **The threshold is 2,000 bytes, and it counts the text alone.** A longer text keeps a 400-byte head in `x`
  and its whole self in `<msg>.body.txt` beside the month's file, named by the `body` column. Annotations are
  their own events here, so they spend no part of that allowance.
- **The ingest is one operation, one source**: `--intern-comms-ingest --run <member> <channel id>`. It reads the
  history from its pointer's floor, reads each thread whose latest reply is newer than that floor, writes the
  events the store does not hold, and moves the pointer. Nothing about what is actionable lives here; that is
  the transfer's (§3 of the design).

## 7. The `--owner-setup-*` family

User grammar is in [docs/commands.md](docs/commands.md); per-domain manuals are `--help-setup-<domain>`.

- **A domain declares; `--intern-op-owner-setup` carries out.** Option handling lives in that one
  primitive, so a shared option is applied once. An option is accepted only by a domain that declares
  it; a flag accepted and then ignored is the failure this prevents. The engine's mode words
  (`--render-full`, `--render-missing`) are internal, with one exception: `reflection` takes
  `--render-missing` as its own sub-operation, because that read is its step 2 and a reader needs it
  before the domain will write anything. Every other domain still refuses it.
- **A setting is judged by its value at its use site.** Unset or empty is FAIL. A config file existing is
  never the check. An installation artefact (console script, access fragment) is judged by presence.
  The fragment, a fallback, only warns when missing or stale; it fails only where grants.index cannot
  give the roots either.
- **Settings and preconditions are separate lists.** A setting is a value the engine stores; a
  precondition is a state of the installation. `--apply` carries out both. For `claude`: settings are
  the workspace root and service selection; trust, console freshness and access grants are preconditions.
- **Workspace trust** is a boolean in `~/.claude.json`, not one of our options. `--apply` sets it first,
  because claude discards `permissions.allow` of an untrusted workspace. Writer
  `AgentsClaudeProjectTrustUpsert.awk`, reader `AgentsClaudeSettingsVerify.awk`; the replacement keeps
  the file's mode. An absent, symlinked or unparsable state file stops the run.
- **`--apply` sequence**: trust, then the engine call (subject and settings), then
  workspace integrations for a domain declaring `SPAWN_CLI_SERVICE`, only if
  the diagnosis fails first. The diagnosis comes last, and its status becomes
  the op's. Each step runs in its own subshell and is tested. So a step that aborts, as
  bash 3.2 suspends `set -e` in tested subshells, does not skip the handler
  that names it.
- **A bare call names one command: `--apply`**, plus `--set-as-default` where a selection must be
  repointed. It lists required-and-unset options only. An optional option shown beside a required one
  reads as a blocker. A step is printed beside `--apply` only where nothing can carry it out.
- **A `--service-key <KEY>` value is neither required nor optional.** `SPAWN_CLI_SERVICE` is declared
  `--allow`, because `--apply` writes it from `--service-value` and a `--require` would refuse the call
  that supplies it.
- **Every blocking finding is either carried out by `--apply` or yields a prose setup step.** The one
  `claude` finding nothing carries out: a member link pointing at a second copy, because
  `--install-skillset-symlinks` never moves an existing link.
- **A diagnosis answers about the current `$MMDAPP`.** `--all-workspaces` is opt-in and reads roots from
  the machine-wide `members.registry`.
- **`--install-command` is declared only where `myx.common` carries an installer.** With a probe and no
  command, the engine reports "is not installed and this domain declares no way to install it". A new
  CLI domain gets no install command until one exists.
- **Removing a setting has two spellings, and a fix covers both**: `KEY=` on stdin and `--<option> ""`.
  The front end tests a missing value by argument count, never `-z "$2"`. The engine refuses to remove a
  `--require`d key.
- **Removing works only where absence has a meaning.** Unset `TEAM_DATA_DIRECTORY` means the
  workspace's own store, `$MMDAPP/.local/agents/team-data-root`, resolved in
  `AgentsContext.UseAgentsTools.include`. Every reader follows that one answer; a check demanding the key
  reintroduces the refusal.
- **`--print-apply-command` renders placeholders single-quoted everywhere.** Bare `<` and `>` are
  redirections. A secret renders as a stdin-fed form (`KEY='<placeholder>'` lines into
  `--values-from-stdin --apply`). A value to store is refused here.
- **Per-domain manuals** are `sh-lib/help/Help.DistroAgentsTools-setup-<domain>.help.md`, routed by glob
  from `--help-setup-<domain>`, printed with `cat`, never `catMarkdown`. Their option blocks use the
  `--member-help` grammar (`##  Heading:`, two-tab flag line, three-tab prose), so the same awk can cut
  them. An option's `how-to-obtain` line in `AgentsToolsOwnerSetupOptionSpec` and its manual block are
  written separately; a new option gets both.
- **Help depths are separated in `Help.DistroAgentsTools.include`.** Every `echo` line there stays flush left, inside `case` arms too.
  `--member-help` cuts the file with a `^echo "` anchor, and an indented line
  is printed with its `echo "` prefix.
- **The copilot access fragment has no user-facing op.** `--install-copilot-access-fragment` is an
  internal step of `--install-workspace-integrations`; printed lines and remedies name
  `--make-workspace-integrations` instead.
- **`--owner-setup-scaleway`'s install probe is a file test**, appended after the shared
  `command -v` probe; the engine takes the last occurrence. No install command: the leg ships with the
  release.
- **`--owner-setup-scaleway --check` runs the harness instruments** (section 22), gated on `--check` so
  `--apply` neither pays for them nor fails on a diagnostic.

## 8. Installation and integrations

User steps are in [docs/installation.md](docs/installation.md).

- **`--make-workspace-integrations`** runs seven steps, in order. Workspace registration is this step's, never a
  member install's.
  - `--intern-directory-register` (the places).
  - `--make-console-command`.
  - the first part of `--install-workspace-integrations`.
  - `--intern-member-home-register`.
  - `--make-harness-indices`, once, with no name, so every index is built (its grants are unrolled over the places just registered).
  - the second part of `--install-workspace-integrations`.
  - `--install-workspace-restrictions`, only when `.claude/hooks/deny-native-tool-reroute.sh` exists.
- **`--install-workspace-integrations` runs in two parts, around the indices build.** The first part is the MCP registration and the member links
  (`--install-vscode-integrations`, `--install-skillset-symlinks`). The
  second, after the build, is the trust, the Claude permissions, the settings
  and the Copilot access (`--install-claude-workspace-trust`,
  `--install-claude-permissions`, `--install-copilot-access-fragment`). The Copilot access step writes `harness.roots.index` again, by
  its name, when it made a root. With `--install-workspace-restrictions` it is one of the two root
  install methods in the default syntax.
- **MCP registration targets this workspace only.** Never another workspace's origin or config. A host starts its server once per session with workspace variables unset, and
  its own project directory as cwd. So a server resolves its environment at
  its own entry. An `env` object freezes values at install
  time and goes stale silently.
- **A command path holding a `myx.common` directory component is pruned as a duplicate** by the
  myx.common writers. Keep other servers' binaries outside such a component. The `myx.common` entry
  points at `.local/myx/myx.common/`, never `$MYXROOT`.
- **`sh-lib/mcp/AgentsMcpServerJsonUpsert.awk`** upserts one entry by key, reads the whole file itself
  (default `RS`, `LC_ALL=C`), prints the new document, and never opens the target. Params through
  `ENVIRON`: `MYX_MCPUPSERT_TOPKEY`, `_ENTRYKEY`, `_COMMAND`, optional `_ARGS` (JSON array) and `_ENV`
  (JSON object). It splices, so other keys survive byte for byte. It prunes nothing. It fails closed:
  exit 1, one-word reason, empty stdout. `.vscode/mcp.json` is pruned earlier by `myx.common`'s writer.
- **An installer-owned MCP file that cannot be read or parsed, or whose top level is not an object, is
  removed** before re-registration. A valid file with a bad entry is repaired in place.
- **VS Code folder links.** The workspace root is never a VS Code folder. `AgentsToolsVscodeFolderLinks`
  links each authoritative path into every listed folder as `<folder>/<slot>`. A slot that already
  reaches the target (by any link) is kept; that check comes first, so a parent link cannot delete the
  original. A dangling link is reclaimed. Other installer output in a slot is replaced. A real folder
  holding the target itself is an error. A slot outside the workspace is left alone with a warning.
  Linked: `.agents/skills`, `.claude/skills`, `.vscode/mcp.json`, the panel.
- **The Magic-Team panel** is one unpacked copy in
  `.local/agents/vscode-magic-team-panel/`, rewritten when its `.payload-sum`
  changes, by two renames. It is linked as
  `.vscode/extensions/magic-team-panel` into every folder and the workspace
  root, and as `$HOME/.vscode/extensions/magic-team-panel`. Real content
  in `$HOME` is warned about, never removed. `extension.js` is a loader only. It loads `panel.js`, which picks the
  installed layout when `magic-team.basic.md` sits beside it, else the
  development layout through `../../skillset/magic-team/magic-team/`. It is
  read again from disk whenever it has changed.
  A panel change needs the install and a click on `Reload` in the panel; nothing is restarted.
- **The panel's webview gets its CSP as a `<meta>` tag, and that is the only path it has.** A webview is
  handed a string, not an HTTP response, so the team's header rule has no premise here. `panel.js` carries
  one meta with `default-src 'none'` and no `script-src`, and sets `enableScripts: false` beside it, so the
  surface stays script-free. The meta form cannot carry `frame-ancestors`, `sandbox` or a report target,
  and the host supplies those.
- **The panel's identity block is read from the skillset on every draw**, from `magic-team.basic.md`'s
  `## Public Information` section. To change what the panel says about the team, edit that skillset
  section: the next redraw shows it, with no extension change and no reload.
- **VS Code skill discovery** (read from the installed build; re-read before relying on it):
  - one directory level, a literal `SKILL.md`; built-in locations are `.agents/skills`, `.github/skills`,
    `.claude/skills` per folder and the same three under `~`;
  - `chat.agentSkillsLocations` is additive; relative keys resolve against every folder; `~/` keys once;
    absolute paths and glob characters are rejected and dropped with a log line;
  - the setting is `restricted`: an untrusted workspace shows no members;
  - a member is skipped for a missing or mismatched `name`, missing `description`,
    or a parse error. A duplicate `name` in a higher-priority location
    (workspace, user, plugin, extension) is skipped too. None of this is
    visible on disk; read what discovery decided.
  So workspace-root members reach VS Code by the home fan and by folder links. The emitted key
  `$MMDAPP/.agents/skills` adds no discovery; it exists because `AgentsTools.Install.include` checks the
  setting's name is present.
- **`.claude` is the primary of the three install names.** Rules and hooks live there; `.agents` and
  `.github` carry members only.
- **`--install-skillset-symlinks` has two flags.** `scanDiscoveryTrusted` (may an absence be acted on;
  drives removal) and `scanDiscoveryError` (did something fail; drives the exit). An empty project
  selection exits 0 but never removes, because a namespace without `repository.inf` is never scanned and
  looks the same. A real discovery failure exits 1. An empty selection is never passed to
  `ListDistroDeclares --select-from-env`.
- **`$workspace` is `${workspaceArg:-$MMDAPP}`** in the permissions and symlinks ops.
- **`--make-harness-indices [<name>...]`** (`AgentsTools.Make.include`) is the one operation that makes
  every index of the tooling. With no name it builds all eleven. With names, it builds only those, in their
  own order. A name that is none of them refuses the call before anything is
  built. The eleven are the stems `team-members`, `team-members-names`, `spawned-sessions`, `pending-replies`,
  `members`, `permissions`, `grants`, `tool-index`, `mcp.servers`, `harness.roots` and `harness.hooks`.
  `tool-index` comes after `grants`, which it reads to know who holds a tool (see "Harness tools").
  The four registries below -- `team-members.registry`,
  `team-members-names.registry`, `spawned-sessions.registry` and
  `pending-replies.registry` -- are each rebuilt by its own rebuild function.
  Each is built from the one list in `AgentsToolsRegistryAgentsIndicesBuild`
  (`AgentsTools.Registries.include`). A new registry is one line there plus
  `Rows`/`Rebuild` functions. Where a workspace has no session
  store, the last two are written with no rows, with a plain note and no error. A registry or index
  writer that holds no lock makes its temp file with `mktemp`, sets its mode, and renames it into place.
  Rows exist only for members with a path in this workspace. Names come from the member's `basic.md` (`- **Name**:` as plain words, split
  at the first space; alias and mark via `AgentsToolsCommsSlackMemberMarks`).
  The scope keys `FIRST_NAME`, `FAMILY_NAME` and `ALIAS` override them.
  Invalid values store `-`; a stored space is `_`. Every `client-*` row takes the persona member's values
  (`registryPersonaMember`). Missing fields warn on stderr, never fail.
- **It also builds the grants**: `AgentsTools.Grants.include` -- `permissions.registry` and its tags from the
  declares of this workspace and of every registered tooling workspace without agents. A declare takes
  these forms:
  - `.` there is that workspace.
  - `namespace` applies in every tooling workspace.
  - `workspace:<pattern>`, such as `*-testbed`, is every workspace place whose name matches, tagged
    `wildcard`. Where none matches, there is no error and no row.
  - `directory:<name>` resolves through the places, then is capped to read on a read-only one.
  - An unknown name is an `unresolved` row, warned.

  The registry also holds each acting member's own directory. It holds magic-librarian's read of
  `source/**` and its write of the `.md` files of a team-member skill. Such a skill is a real folder in
  the HOME skills folder, or a link there into this workspace's own source tree. A skill linked in
  from another workspace is still asked as today.

  The `magic-team:permissions:workspace:` lines of its project.inf are read through the distro door: off the source project.inf as it stands,
  or from the installed distro where the workspace has no source. The same lines are read off the `project.inf` of each package
  installed under the workspace's `.local/myx/`, so a rig with no `source/` holds them too. A workspace
  with neither holds them only through the registry of one that has them; `--make-agents-indices`
  says so.

  The lines of member `*` in this package's project.inf are the team floor, and no registry row. Its
  `allow-tool` ones are the floor's tools. `AgentsToolsPermissionOriginFloorTools` reads them from the
  declares of the workspace `MDLT_ORIGIN` belongs to, through that door and nowhere else: no list of them is kept in
  code. A floor that reads empty is refused, said, and no decision treats it as a floor naming no tool.
  A member `*` row of any other package is a standing row of every member. Then comes `grants.index`, every workspace's registry fully unrolled
  per member, with the places' ceilings, deepest first. It carries the floor:
  - a write of `.local/temp/**` in every workspace an index is built for, a rig's own included;
  - where agents are installed, a read of `source/**/{MAGIC.md,README.md}` and `source/**/docs/**.md`,
    and a write of `source/**/MAGIC.md`;
  - the readable member directories and reference roots.

  `grants.index` is never edited at runtime. A reader finding it stale (older than any registry it is
  made from) or missing rebuilds it the sibling way. The generator runs in a tested subshell into
  `<file>.$$.tmp`, then `mv -f`. The old file is kept on a failure, in memory where `.local/agents` is
  not writable. `source/**` is in no floor: other members read it by namespace grants.

### DeepSeek Harness

The integrations step installs this workspace's MCP server into the DeepSeek
Harness app and changes nothing else in the app. No preset is chosen and there
is no default preset. The app's own profile is not edited.

- **`AgentsToolsInstallDshHomePatch`** is a step of `--install-vscode-integrations`; that command runs
  in `--install-workspace-integrations`'s first part, which `--make-workspace-integrations` runs. It writes one `- insert:` row to the DeepSeek Harness home's
  `cordis.patch.yml`, the home-level patch DSH applies over every profile.
  Every chat of the app then gets this workspace's tools.
- **One managed block keeps the write idempotent.** Begin and end marker comments bound the row. An unchanged run leaves the file byte for byte and says it is current. Changed
  values replace the block whole. A markerless row the hand install left with
  our id is adopted, not duplicated. Other rows,
  comments and file content are kept. It runs no YAML reader: the row is plain block YAML, values single-quoted. A
  symlink, a non-regular file, a mapping or a non-empty flow list is refused
  with its reason and left unchanged. An empty flow list (`[]`) alone is
  replaced by the row.
- **A machine with no DeepSeek Harness home is reported and skipped, never
  failed**. The rest of the integrations run completes and no file is created.

## 9. Hooks and workspace restrictions

User view: [docs/installation.md](docs/installation.md#workspace-restrictions-optional).

- **Restrictions are a manual opt-in.** `--install-workspace-restrictions` writes the hooks, the
  `settings.json` entries and `autoMemoryEnabled: false`. Nothing installs them behind the user's back.
  Once installed (the reroute hook is present), `--make-workspace-integrations` keeps them current.
  `--install-workspace-integrations` passes an empty hooks list.
- **A hook binds every agent on the machine.** Wiring one is the user's decision. An op that silently
  wires a hook is a defect.
- **Each hook is one real script in `sh-lib/client-hooks/`, installed by copying.** Nothing is templated
  into it. The harness runs the package's script, never the `.claude/hooks` copy, with
  the bash it runs in (`"$BASH" <script>`). A hook starts `#!/usr/bin/env
  bash` for the clients that run the copy by its path.
- **A deny hook uses shell builtins only.** A missing external binary yields empty stdout and exit 0,
  which reads as allow. Fail closed on anything unparsed.
- **Two kinds of deny hook.** A REROUTE drains stdin unread, denies every call alike, and names the MCP method
  to use instead; it applies to `*-native` clients only. A CONDITIONAL guard reads the payload, matches
  one thing, allows the rest, and applies everywhere, our harness included. Do not mix them. A reroute is
  a router, not a security wall.
- **The grant hook**: `allow-granted-native-tool.sh` (class `native`: the harness makes the same decision
  itself) answers only in a spawned member session. It reads its session permission index. Its answers:
  - a write in a read-only place: `deny` first;
  - a granted native file call: `allow` (an allow-once used up through the tooling first);
  - anything else: no answer, left to the client rules and the `PermissionRequest` hook.

  Another hook's deny wins over its allow.
- **The root-session hooks** `root-session-end.sh end` (`SessionEnd`) and `resume`
  (`SessionStart`, matcher `resume`), class `native`, act only for a session
  with no spawn record and no `MDAT_SPAWN_SESSION_ID`. The end arm writes
  `sessions/<id>/ended` and touches the store. Then, detached, it runs
  `--mark-ended` and the transcript END. A resume removes the marker. Nothing on stdout (a `SessionStart` hook's stdout joins the context).
- **`AgentsTools.ClientToolPolicy.include` is the single source** of the reroute set, hook paths, every
  hook record with its class, and entry keys. The refusal wording lives in the hook script. The script's
  last arm denies loudly, since no decision reads as allow.
- **The reroute set carries only tools whose native-call test passes** in
  `sh-test/harness/AgentsHarnessNativeCallCheck.test.sh`, because the twin becomes the only path. `AskUserQuestion`
  and `PushNotification` are off it (different argument shapes). `Bash` is on it with twin `execute`;
  native `timeout` (ms) and `run_in_background` differ from `execute`'s `timeout` (s) and `background`,
  awaiting a ruling. Removing a tool stops new installs writing it; an existing entry stays, so the
  script keeps its arm.
- **A tool needs a matcher and a `tool_input` arm to be routed.** `Skill` has neither today, and presents
  `name`/`file`/`list`, not `file_path`. Whether it should be routed is open.
- **Retiring a hook takes the file and its `PreToolUse` entry.** An entry running a missing file exits
  127: a native client reads that as allow, the harness refuses every matched call.
  `AgentsToolsClientToolPolicyRetiredHookNames` drives both; files are deleted after `settings.json` is
  rewritten. `AgentsToolsClientToolPolicyRetiredDenyEntries` lists old static denies to drop by exact
  match. Those are the merge's only removal paths.
- **A registered hook script that is missing or not executable fails the install and the
  `WORKSPACE_HOOK_SCRIPTS` check**, foreign hooks included.
- **Memory guards.** The client's machine-local memory (`~/.claude/projects/*/memory/`, `MEMORY.md`) is not
  team knowledge. `deny-memory-md-read.sh` refuses `Read`, and `Glob`/`Grep` reaching into the store;
  `protect-memory-md.sh` refuses `Edit`/`Write`. They decide by spelling, resolved location and `-ef`.
  Class `all`. They do not see shell commands or a store moved by `autoMemoryDirectory`. They answer
  with where team knowledge lives (MAGIC.md, reflection, inbox note, escalation).
- **Copilot memory**: every `copilot-native` launch passes `--excluded-tools=` from
  `AgentsToolsClientToolPolicyCopilotExcludedTools` as one comma-joined token (the variadic form swallows
  later arguments).
- **A hand-wired entry is recognised by its key** and adopted as the policy's own, with its script
  replaced.

- **The DeepSeek Harness app is covered by a bridge plugin, which this op installs.** The app has no per-tool hook seam of its own, so `sh-lib/harness/AgentsHarnessDshHooks.include` installs `@deepseek-ai/dsh-hooks-claude-code` into the desktop profile with pnpm.
  It then writes one managed row in the home patch naming this workspace's `.claude/settings.json` as the bridge's `configPath`. The app reaches every hook above through that row.
  Where the PATH holds no pnpm the step uses the copy the app ships in its own runtime, and fails where neither is there. The plugin version is pinned to the app's own.

## 10. The agents console

User view: [docs/use.md](docs/use.md#running-the-agents-console).

- **It starts an agent CLI, not a shell dispatcher.** A piped line is a prompt. A read-only tooling call
  through it costs a full model round trip. Run `DistroAgentsTools.fn.sh` directly for reads. Whether a
  write is equally safe by the direct path is not established (the console may supply identity or locking).
- **A leg is a file.** Any `sh-lib/harness/Agents<Name>Harness.sh` declaring `HARNESS_PROVIDER_NAME=` is leg
  `<name>` (lower-cased): today `claude`, `copilot`, `grok`, `scaleway`. `AgentsUniversalHarness.sh` and
  `AgentsAnthropicStub.sh` are not legs. A new leg is one new file; it joins the auto-scan and the
  non-interactive set at the tail.
- **`DAGC_NONINTERACTIVE_CLIS`** is `copilot copilot-native claude claude-native grok scaleway`, plus any
  discovered leg. `grok-native` is not in it (a real interactive binary not proven non-interactive). A
  leg has no interactive shape; `--cli <leg>` without `--non-interactive` is refused with a stated reason.
- **A start on a terminal that names no CLI starts the manager screen**, whatever
  service is configured, a native one included. `--cli-auto` and
  `--cli-configured` name none. A vendor's own
  console starts only where it is named: `--cli claude-native`. With no terminal, and with
  `--non-interactive`, a start is what it always was. A console generated before this keeps its old
  default until it is made again (`--make-console-command`).
- **`--manager` starts the console's manager screen in place of a CLI**, whatever service is configured.
  It takes nothing after it, and is refused together with `--non-interactive`.
- **`DistroAgentsTools.fn.sh --manager [--style <name>]`** is what the console's `--manager` runs, and
  has help. It is no `--manager-*` operation: its own arm of the caller check admits every caller. It
  runs `sh-lib/manager/LocalManagerScreen.py` of `myx.distro-.local` with Python. The style is, in this order: `--style`, the environment's `MDLT_MANAGER_STYLE`, the
  user's saved `MDLT_MANAGER_STYLE` (`<workspace>/.local/home/<user>/MDLT.settings.env`), the screen's
  default. It ends with status 1 and one plain line where Python, its `curses` module, or
  a terminal is missing. It ends with status 0 on Ctrl-X (or Alt-X).
  The interface settings are `.local`'s own, declared in its `sh-lib/manager/LocalTools.ManagerInterface.include`.
- **A console screen's roots are a plugin's `mount`.** `Optional Features` is a root of the screen's `setup` group because `.local`'s features
  plugin, `LocalManagerScreen.Features.py`, carries no `mount`. A feature moves in the list by changing that one word. A test that walks a level moves
  with it: a row leaving a level shifts both a pane line number and a key step.
- **An unmounted plugin takes its whole level with it, and a dropped place leaves no note.** `pluginsOrdered` takes a plugin only where its
  `mount` is absent or names a plugin already built, and returns the rest as `PLUGIN_UNMOUNTED`. An unmounted plugin contributes no root, row, command
  or registry, so its level is absent rather than empty. A place in a command's `on` that names a level of an unregistered plugin is filtered out
  with no entry in `PLUGIN_NOTES`. Compare a command's place count across two apps before reading a difference as a mount fault: a plugin's own
  `apps` declaration moves that count too.
- **`--manager-session-list [--active]`** lists the coworking sessions with their runs. It is the only one of the three session operations that
  rebuilds the `spawned-sessions` and `pending-replies` registries at every call. An `unknown-foreign` session, another host's, is `closed` at both
  doors, a live one too: nothing can be done with it from this host.
- **The two session reads take a registry as it lies only while it still matches
  the store**. They compare its names and counts against the store's own,
  never a time. What a record itself says is read
  from the record fresh at every call.
- **`--manager-routine-list`** reads the routine files at each call, with no registry or index. A routine is startable where its file names its
  executors as a plain list of existing members. The spawner's own rule for a start with no member named is the same function,
  `AgentsToolsSpawnRoutineExecutorsRoster`, which the spawner and this list both ask.
- **`--manager-spawn-agent [--cli-service <cli>]`** starts a bare agent: a prompt,
  on stdin, a file or `--goal`, to a CLI service with the tools of the
  workspace. It has no team member, no session and no record (sketch 5.1,
  "logged the fact only"). The record is one start line and one end line in
  `.local/agents/bare-spawn.log`. It starts the console (`DistroAgentsConsole.sh --non-interactive`), the layer
  below the spawn proxy, by the one function that starts the console for every
  spawn, `AgentsToolsSpawnConsoleLaunch`
  (`sh-lib/spawn/AgentsTools.SpawnConsoleLaunch.include`). The proxy, its
  retry and both resumes use that function too. It passes
  `MDAT_SPAWN_BARE=true` and an empty `MDAT_SPAWN_AGENT`. The console's
  template skips the coordinator default and the roots of a member for it.
- **`--manager-spawn-member <target-member>`** starts one member with a prompt, in a new coworking session
  of its own, and does not wait. The prompt comes on stdin or from a file, never as an argument. It
  brings no member itself: the spawn proxy brings it, and asks of it the same check every start asks.
  The kinds of start the console's Launchpad offers are options of this one operation: `--kind coworking` (the default; `--also a,b` joins more
  members), `standalone`, `work-duty` (refused while that member's duty runs) and `free` (a prompt and no routine).

  `--goal <text>` gives the prompt as an option. Every member is asked before the first is started. A start
  with no member at all is not offered: the spawn proxy starts no agent without one.
- **The preset names no endpoint**: the `local` CLI service defaults to `http://127.0.0.1:8181/v1`, where local AI serves its chat models
  (`AgentsLocalHarness.sh`). `PRESET_ENDPOINT_URL` is an https URL, and http only for `127.0.0.1`, `[::1]` and `localhost`
  (`AgentsTools.Preset.include`).
- **A member's send into the event-track channel keeps the channel's outbox
  rules** (`AgentsTools.InternOpCommsSlackSend.include`, before its POST). What is
  queued for the channel is drained first, then the 7 s window since its last
  message is waited out. The moment of the post is noted. The post is the member's own, not a tracking post, and is not
  collected with others. `AgentsEventTrackMemberSendCheck` holds it. The spawn proxy's root post stays direct.
- **No start starts an identity record.** A member whose `SKILL.md` says `status: reference-only` is
  never started, by any start: the spawn proxy refuses it before anything is made
  (`AgentsToolsTeamMemberStartCheck`). `--spawn-session` asks this check of every member before
  its first spawn. `--manager-routine-list` says `not-startable` for a routine whose `executors` names
  such a member. `AgentsSpawnReferenceOnlyCheck` is the rule's own test.
- **`--manager-config-digest [--full] [<subject>...]`** prints the settings as they are, by subject; every
  row ends with its `<label>`, from the one declaration `sh-lib/manager/AgentsManagerConfigLabels.awk`. Without
  `--full` the rows keep their earlier fields, on purpose: a screen of before reads the label as the last
  field. A credential reads `secret-set` or `secret-missing` and is printed in one form only (**A credential
  is printed in one form**, below).
- **A credential is printed in one form, and
  `sh-lib/config/AgentsTools.CredentialDisplay.include` is the only place that
  defines it**. The form is the first quarter of the value, rounded down, not
  less than 4 and not more than 20 characters. A `*` then stands for every
  character after them, even for a long key. A value of fewer than 4
  characters is all `*`. A password inside a URL (`scheme://user:password@host`) is masked
  alone, the rest of the URL as it stands. Whatever prints a credential, in a row, a message or a file, asks that file
  for the form and makes none of its own. Which key is a credential is each
  console plugin's to enumerate (`AgentsToolsManagerConfigKeySecret`). The URL mask is in full only: `--manager-config-digest --full` and
  `--manager-team-member-read --full`, which the screen's reads pass. A read
  without `--full` shows a URL whole under a key that is no credential. The mask is no security
  boundary: a shell read of the value (`--agents-config-option <scope> --select <key>`) shows it.
  `AgentsCredentialExposureCheck` is the guard.
- **`--manager-session-kill --session-id <id> [--run]`** ends runs the hard way: no closure of a
  routine runs, and no agent is asked anything. A session's id ends every live run of it; `--run` ends
  the founder alone. The ending is recorded first, under the name the console's user has in the
  operating system: the record carries `killed-by` and `killed-at`, reason
  `manager-kill`. Then a polite end goes to the run's own processes, and the
  hard kill to what is still there two seconds later. Who carries it out: the session's control thread, where one lives, by
  `control/request` and a `USR1` wake, its own `control/outcome` read back.
  Else the call itself, directly, each ending printed on stderr. A request the thread has not taken within `SESSION_CONTROL_REQUEST_SECONDS`
  (5) is taken back by one rename and carried out by the call. The thread's
  own call ends its work at `SESSION_CONTROL_KILL_SECONDS` (30). The thread sends no signal itself. The handback retry never
  resumes a record that carries `killed-at`. Its own bound ends with its
  own sleep, and the lines of a missing handback are said only after the record is closed
  (`AgentsToolsSpawnProxyHandbackNotice`). A killed run is told as killed, by `killed-by` and at `killed-at`, in the
  thread of the session that requested it. That notice takes the place of the
  line of a missing handback, and comes also where it had handed back
  (`AgentsToolsSpawnProxyEndNotice`, block `run-killed`).
- **A kill and `TaskStop` find a run's processes by one walk**,
  `AgentsToolsRunProcesses`: the run's own processes and every process
  they started, to any depth. It never finds a process group, the run's own
  supervising shell, or a run of another spawn. A process that left the run's tree before the kill
  is not found. What a stop signalled and found still there is kept in the run's store, the
  file `stop.left`. The next `TaskStop` or `--manager-session-kill` of that
  run ends what the file names. An entry counts only while its pid is still
  the process that began then. The file is removed when nothing of it is left. `TaskStop` with force now ends a started process that ignores the polite end.
  Neither a stop nor a kill ever reaches a session's control thread. It is no
  child of a run, and walking from a run's own processes never finds it. `AgentsSessionControlStopKillCheck` is the test. A
  `--manager-session-kill` asking the thread to carry out a kill is the thread acting, by request, never
  a signal sent to it.
- **`--manager-keys-list` and `--manager-keys-read <key>`** look for the deploy key of the account under the current user's HOME: `deploy-keys/<account>`,
  `.ssh/id_ed25519` and `.mdci-source-repos.txt`. The code uses no `MDCI_HOME` and no fixed `/usr/local/mdci`. On mdci, HOME is `/usr/local/mdci`.
- **The manager screen is the entry `sh-lib/manager/LocalManagerScreen.py` of `myx.distro-.local` plus its parts**, the files
  `AgentsManagerScreen.<Part>.py` here beside this package's own list. The entry holds the start, the list of parts each package
  declares in its `sh-lib/config/screen-parts.list`, and `loadParts()`. The entry runs each part in its own namespace, so

  the screen stays one module whatever its files are. A declaration names a
  function by its name (`globals()[name]`), and a test replaces a function of

  the screen by assigning it to the module. A part is plain text of the screen and is
  never run by itself. The declarations come first (`Looks`, `Roots`, `Styles`, `Windows`, `State`).
  Then come the engine and the kinds of view, then the root sections of the
  list, then what every one of them uses. Declared as data are its styles (`STYLES`), windows (`WINDOWS`), menus
  (`MENUS`), commands with their keys (`COMMANDS`), reads (`READS`), calls
  (`CALLS`), summaries (`SUMMARIES`) and dialogs (`DIALOGS`). A new root, key
  or dialog is a declaration.
- **`MDLT_MANAGER_SPACERS=disable` and `MDLT_MANAGER_MOUSE=disable`** turn off the spacers (blank lines between groups of rows) and the screen's mouse
  reporting. Both are console settings of `.local`, the user's own, beside `MDLT_CONSOLE_HISTORY`, and no agents setting. `--manager` hands the saved one
  to the screen where the environment names none.
- **Markdown and the help are drawn by `lib/catMarkdown --spans`** of myx.common. The screen holds no renderer of its own. Where no catMarkdown with
  `--spans` is found, the text shows as it is.
- **`MDAT_<NAME>_HARNESS` points one leg at another file**: a bare filename in
  `sh-lib`, or an absolute path. A relative path with `/` is refused, since it
  would resolve against `$MMDAPP`. It must exist and be
  executable. Install probes and `AgentsToolsSpawnCliPresent` test the default file, not the override.
- **The console passes no flag to the CLI.** After `--non-interactive` the rest of argv is the prompt.
  Anything the CLI must be told travels as an exported variable.
- **A generated console is a snapshot** of `AgentsConsoleShellScript.template.sh`, rewritten only by
  `--make-console-command`. It resolves awk paths at run time but bakes in its own invocation. So changing
  a `-f` list does not reach a console until it is regenerated. Staleness is normal; design
  changes to work with old consoles.
- **claude-native streaming.** `DagcRunClaudeStreaming` runs claude with
  `--verbose --output-format stream-json`, backgrounded, and pipes it through
  `awk -f AgentsProgressLineSafe.awk [-f AgentsClaudeStreamJsonTranscript.awk] -f AgentsClaudeStreamJsonFormat.awk`
  under `LC_ALL=C`. Progress goes to stderr; the final `result` text to stdout; exit from `is_error`.
  Other CLIs are `exec`'d directly.
- **Ctrl-C stops a run only if the trap chain is unbroken**. The console traps
  TERM/INT onto claude's pid right after capturing it. The spawn proxy's
  `--wait` traps onto the console, and the main loop traps onto its pass. That
  loop sends `kill -TERM -- "-$pid"` to the process group (the real proxy is
  one pipe deeper).
  Each layer re-waits after `wait` returns early. The console's own trap names claude's pid only until
  claude has been waited for; the variable is emptied then, and a later TERM signals nobody.
- **Claude sign-in (claude-native).** The console asks `claude auth status`, and the answer never refuses a launch.
  A login that expired, or one the probe cannot read, is the CLI's own to
  report, and its error is what a caller sees. Signed in: nothing is exported, even with a key configured, because Claude Code
  prefers a key and would move spawns onto API billing. Signed out, `--non-interactive` only: it exports the
  first configured `ANTHROPIC_API_KEY` or `CLAUDE_CODE_OAUTH_TOKEN` from magic-team scope and says which.
  An interactive console is warned, and no path exits 6 for a sign-in reading. Unknown output never gates.
  Spaces are stripped before matching.
- **Console channels have no per-caller isolation.** The channel id is a fixed prefix, the workspace
  slug and the console name. Two callers on one workspace and console share one channel and can tear
  down each other's session (`channel_not_found`, a console dying mid-use).

## 11. Spawning and sessions

- **The spawn proxy does not run a CLI.** It pipes its context into
  `DistroAgentsConsole.sh --cli-configured --non-interactive`. Both its waiting and background branches
  inherit the exports.
- **Every start that does not wait is detached, whatever its caller**. A caller
  with no session id is included. Such a start gets its own process group,
  hangup ignored, its output in its session log. Only a `--wait` start
  with no parent session stays in the group of its caller. Its shell also holds a polite end, an interrupt and a quit until its close is
  done (`AgentsToolsSpawnProxyHeld`). That hold covers a signal sent to it and
  one sent to the group it leads. Each one is said in the run's log. The hold
  comes off once the record, the item and the posts are done.
- **A detached spawn closes every descriptor it inherited**: `4>&-` on each
  backgrounded launch, its output tail and its event-track feed loop. One
  descriptor stays open in the caller, to learn when a whole process tree has
  exited. A child meant to outlive that caller never leaves it open. So a
  review reading for that close gets its verdict back at once. It no longer
  waits on a descriptor nothing will ever close. Its standard input is `/dev/null`.
- **`MDAT_SPAWN_SESSION_ID` is a uuid minted by the proxy**, which writes it to
  the dispatch item's `session-id`. It is the only join between the dispatch
  record and hook reports. Lowercase it.
  No uuid, no spawn. The caller's previous value, else `CLAUDE_CODE_SESSION_ID`, becomes
  `parent-spawn-id`.
- **`MDAT_SPAWN_AGENT`.** For claude-native the console builds an inline `--agents` document and selects
  it with `--agent`, so hooks report the member as `agent_type`. The name is checked against a bare-token
  set before it enters JSON. No standing agent file: a member must not exist twice. Legs take both
  variables. A CLI that cannot honour one reports it as dropped. `--help` exits 0 before `--agents` is
  validated, so it proves nothing.
- **A harness session that never armed is recorded as failed**, whatever its exit code
  (`AgentsToolsSpawnProxyOutcome`): a `<session>.harness` marker and no `<session>.armed`. Native
  sessions keep the exit-code rule.
- **Arm before acting.** In a spawned harness loop, the tools below are redirected until the session
  has read its own `mcp__*__execute` to the end through Skill. They are Write,
  Edit, Bash, SendMessage, AskQuestion, ConfirmReadback, EscalateDecision,
  RequestPermission, ProposeApprove, Agent and any `<member>.armed.md`. That
  read is by `name` and `file`, or by a whole `skill=` read of its own skill
  with the armed file merged in. A ranged read carries no truncation footer
  and must together reach the last line. A partial
  `skill=` read never arms it. Read-only tools,
  served `--intern-tool` calls and non-spawned sessions are never gated. The first redirect posts once to
  event-track. The close records `armed: yes|no|unknown` (`unknown` where no harness loop ran, i.e.
  native CLIs).
- **Sandbox `input/`** is a container, and `input/<spawn-id>/` is the one run's own folder
  (`AgentsTools.SpawnSandbox.include`). Co-spawns of one session share the sandbox, its `output/` and
  its records, never an input folder: a spawn fills and empties only its own. That folder holds `dispatch.md`
  and a copy of the board item. It also holds `MAGIC.<package>.md` copies of
  the nearest MAGIC.md above every named path, never above `source/`, and
  `pointers.md` naming skillset files to read through Skill. A routine is
  never copied: the live file is read. Last comes `conversation.md` for a
  spawn continuing a thread, newest 50 per thread,
  `MDAT_CONVERSATION_HISTORY_MAX`. It is made read-only by file mode, because a verb-less access flag
  grants it for writing. Credentials are never copied. A run's own close empties its own folder.
- **The session record** `<sandbox>/<spawn-id>.md` sits outside `input/` and `output/`, so the session
  cannot forge it. Its frontmatter rebuilds the spawned-sessions registry. Fields, in the order they are written:
  - `supervisor-process`: `<pid> <start>`, the shell that supervises the run and closes this
    record. The process the proxy starts for a run that is not waited for, the process the call
    runs in for a waited one. The handback retry leaves it as it was, and it is kept on the
    closed record.
  Which shell supervises is read before the launch (`AgentsToolsSpawnProxyShellNote`), not looked up
  again after it. Beside it: `event-track.thread` and `session.thread`
  (`<channel>:<ts>`). A coworking session shares one sandbox named by the session id. The start post
  names `paying-workspace` and `member-workspace` only where either differs from the workspace the
  session runs from.
- **The routine stack** (`AgentsTools.RoutineStack.include`, S6.27): `routine-stack:` lines on the session
  record, one a frame, the bottom first, `<routine file>:<state>`. The start writes the starting frames only:
  the chain `--routine-chain` declares, else the routine's own `routine-chain:`, else the one routine in
  force, the first frame `current` and the rest `pending`. A run joining a session keeps the frames its
  record already holds. The same frames go in the session thread's root post as its `Routines:` line, so a
  reader sees the path at the session's head.
  The four moves of `--routine-stack` (ThisSession) each append one line of their own, `routine-stack-push:` and its three siblings, which are never frames: the reader of the frames takes `routine-stack:` alone.
- **Where a run reports to** (`AgentsToolsRunRoute`, `AgentsTools.SpawnSandbox.include`): its record's
  `reports-to`. Its handback goes there. So do its asks and escalations that name no target, and the
  notices of its end and its death. Unset, it is the initiator: the member that brought the run in
  (`parent-member`). That means it reports in the session `parent-session-id`
  names, where that member has a live run there. Else that session's executor, where it is live. Else a live `magic-coordinator` run, in that
  session or in this run's own, never this run itself. Else the human-owner. A member is named, never
  a run, so any live run of it takes the matter. `reports-to: none` is a run that reports to no one.
  It may send a handback as its final report, then it closes without waiting for dismissal. Its end
  is told to no one, and an ask of its own with no target goes where an unset `reports-to` would.
- **The request thread** of a run is the thread of the person's Slack message it was started for. It is one address, `<channel>:<thread root ts>`.
  The item carries it as `communication-channel-id: slack:<channel>:<thread root ts>`, written at ingest by `AgentsTools.CommsTransfer.include`. A dispatch item carries it as `request-thread`, since the sweeps read the other header as a reply-pending thread.
  A start takes it from `--conversation`, or from the `# arrived on:` line of a relayed Wait result. A `[reply-to:]` mark or a permalink in a brief only joins a session.
  The spawn record keeps it in `conversation-threads:`. `AgentsToolsRequestThreadInto` returns the one word of that list that is also the run's session thread.
  A thread joined from a brief is no request thread. Several words name none.
  The session thread opens as a reply inside it. A start that cannot use it prints a warning, sets `request_thread_not_used:` in the brief, and opens where it did before.
- **Where an answer to a person goes** follows one order everywhere. First the newest reply the member owes (`schedule/owed/<member>`), then the request thread, then the session's own thread.
  A plain `SendMessage` follows it, for an owed line younger than three times `MDAT_OWED_REPLY_SECONDS`. A top-level `--slack-send-message` to a conversation follows it too, for an owed line of that conversation noted within three times `MDAT_OWED_REPLY_SECONDS`.
  `--told` and `--update-ts` keep a post as written. A handback and a question go into the request thread only where its person is the human-owner or holds tier-client or above (`AgentsHarnessRequestThreadTakes`). A question there is addressed to that person.
  For any other person they keep their usual place, the coordinator duty thread for a handback. `--set-session-topic` leaves the text of a root the bot did not post, and says so.
- **A session's opening and status posts** go into the request thread whoever wrote it. Only a handback and a question are gated by the tier of the person.
- **Who holds the authority over a run** (`AgentsToolsAuthorityHolds`, `AgentsTools.Authority.include`): the
  caller that an address of the holder names, or one a grant in the session names. The root
  `magic-coordinator` holds throughout, as the human-owner's representative. Where the run's parent session
  has ended, the ladder: the owners role (`HUMAN_OWNER_MEMBERS`) and the console mapped to the human-owner
  (`HUMAN_OWNER_CONSOLE_ACCOUNT`). Any other caller is gated (`AgentsToolsAuthorityGate`): the owner's
  console confirms with him in his own channel, and another console or member is refused, or asks the
  holder with `--escalate-wait` or `--escalate-enqueue`. A person at the console holds nothing by being
  there.
- **Children lists.** The spawn op appends the child's record path to `.local/agents/children/<parent>`.
  The main loop rebuilds all lists each iteration (`AgentsTools.ChildrenIndex.include`) and marks
  `children/.indexed`. Without the mark, a harness scans every record. Not under `sessions/`: a file
  there counts as session activity for the advance pass. `sessions/<id>/control/` falls under this
  too: a start of its control thread and a change of its `state` are such activity, a tick is none. A
- **`ListAgents` reads the spawned-sessions registry**, rebuilt from sandboxes on each call, the same rebuild `--make-harness-indices` also runs. Its columns are positional: a caller gets `session-state` and `session-state-at` only by asking for sixteen (`registryColumns=16`). Liveness is measured live, never stored.
- **A run is alive by one rule only, and every reader asks it.** A process of this host runs as a spawn when the value of its own
  `--session-id` or `--resume` argument is that spawn's id, matched whole. The
  first of the two on its line is the one that counts. An id standing anywhere
  else on the line is no run. Neither is a command line of the tooling itself
  (`DistroAgentsTools.fn.sh`, the command or its interpreter's script). The
  exception is a line with an option of the interpreter before the script,
  which still reads as a run. The control thread's own line, carrying `--session-id <session>`, is none, so it is never
  mistaken for the run it watches. A run is alive by its own word this way, or else by the process its
  record names, while that is still the same process. `TaskOutput`, the sandbox sweep and the ending of
  a dismissed run all ask this one rule now; no reader keeps a match of its own. A line that only
  carries a run's id holds no sandbox.
- **`AgentsToolsRunRecordedSupervisor <record>`**
  (`AgentsTools.Registries.include`) says whether a record's
  `supervisor-process` still lives: `alive`, `gone` or `unknown`, rc 0 for
  each. A record with no such header, of another host, or cut short reads
  `unknown`, never `gone`. The advance pass
  asks it now, to tell the end of a dead run only where its supervising shell is not alive. The control
  thread of a session asks it too, at every read in full, for each run of its own that is gone.
- **The end of a run is told** (`AgentsToolsSpawnProxyEndNotice`,
  `AgentsTools.SpawnSandbox.include`; `AgentsToolsSpawnProxySessionNotice`
  stands there too). It is posted by the route (see "Where a run reports to"),
  in the thread of the session the run reports to. There it is addressed to
  its member, unless that thread already shows the member's own handback. One of six lines: `handback-missing`, `run-ended`, `run-killed` (by
  `killed-by`), `run-stopped` (by whoever ran `TaskStop`), `run-bound` (ended
  by the tooling's own bound), or `run-died`. The last is told by the control
  thread of the session, where its process is gone and nothing closed its
  record. A run no
  session requested is told once, to the human-owner, with an added sentence naming its session. The shell tells it at its own close, or else the advance pass does, never
  both. For a death, the control thread of its session tells it. That thread
  then holds the run from the advance pass while it lives. A record that
  carries `death-told` is told by no other closer.
- **A `--dispatch-doc:none` spawn writes nothing under `$MDAT_DATA_ROOT`.** Under `--wait` its output
  goes to the caller's stderr. Async, it goes to `$MMDAPP/.local/agents/sessions/<spawn-id>/session.log`,
  never to a returned caller's stderr (a `2>&1` capture would hang). The launch marker separates a real
  failure from a silent no-op.
- **Routine resolution** (`AgentsTools.SpawnRoutine.include`, function-only): a selector matches by
  substring against `*.routine.md` filenames under member folders; zero or several matches are refused
  with candidates named. `--routine-default` picks the routine of the `coworking` kind. The kinds are one list the tooling owns (`AgentsToolsSpawnRoutineKinds`):
  `coworking` and `standalone`. Each is defined by a bundled routine
  (`magic-team.coworking.routine`, `magic-team.standalone.routine`) that holds
  its rules, steps and default settings, `executors:` among them. A routine names its own in
  `requires-session-kind:`, mandatory, and is never started without it. A routine run inline inherits from
  `magic-team.inline.routine` in place of its kind's. A routine needs a frontmatter block and non-empty
  `executors`/`maintainers`, the kind routine's defaults counted; missing `invitees` reads `none`.
  `--intern-op-spawn-prepare-brief` needs exactly one of the two options; the spawn proxy takes neither or
  one.
- **What every spawn gets.** The harness `Agent` tool prepends the spawn-prepare-brief block itself, unless
  the prompt already starts `SPAWN-PREPARE-BRIEF: `. If it cannot be built,
  the spawn still starts with a `NOTE:`. The proxy appends `## Staying on the task`: a spawn hands back, keeps
  `Wait`ing, and ends only on `DISMISSED`. A `--wait` spawn is the exception (its caller is blocked), so
  the proxy exports `MDAT_SPAWN_CALLER_WAITS=true`.
- **`DISMISSED` is recognised by its tag, never by the posting account** (spawner
  and child may share a bot). The addressees come from the send header: from
  the send's own `address_to`, or a typed `DISMISSED <member>`.
  One addressed to someone else, to nobody (`@here`), or sent with no `address_to`, dismisses no one. One function, `dismissalOf` in `AgentsDismissalMatch.awk`, also used by
  `AgentsSlackThreadAnswers.awk` so the own-post skip never drops it. `TaskStop` is the last resort for a run that keeps responding.
  `--manager-session-kill` is the console's own hard ending, outside the
  routine and reasoning paths entirely (see "The agents console").
- **A member holds one seat in a session** (`AgentsTools.SpawnSandbox.include`): the file
  `sessions/<S>/seats/<member>`, naming the run that holds it. A run takes it at its first read of the session or post to it (the served
  `Wait` and `SendMessage`). A start by the spawn proxy takes it at once. The first run to take it holds it; start times play no part. A holder that no longer runs holds
  nothing, and a run's close gives its seat up. A second start of a member whose seat a live run holds is
  refused by the proxy, naming the holder and `<S>:<member>`. A restart takes the seat over from the run
  it replaces, by `restarted-from:` on its record, and the replaced run is dismissed by the tooling.
  **There is no seatless run.** A run that finds its member's seat held by a live run is refused outright
  (`AgentsHarnessSeatRefuse`). It meets this at its first read of the session
  or post to it. The call answers with a refusal naming the holder and
  `<S>:<member>`. Nothing of the session is read or posted. The run then ends
  the one way a run is ended, a dismissed mark with its handback marked. The
  harness acts on that once the call is over.
- **No dismissal comes early.** A session's executor, the run that founded it, is not dismissed while
  another participant of its session runs, whatever dismisses it. No run is dismissed while a live run
  names it in `reports-to` or in the `review-by` of its item. A dismissal held so is kept in
  `sessions/<spawn-id>/dismiss-held` and given at the run's first `Wait` once those runs have ended.
  The review-wait limit dismisses no run while another participant of its session runs. A run without
  its seat is no running participant.
- **`--spawn-session`** resolves the routine once and spawns the executors, or the
  explicit members, async with `--dispatch-doc:create`. The first starts the
  session, and the rest join by its `SESSION_ID=`.
  A coworking routine's session always holds a `magic-coordinator` instance as
  its executor. Where the members started do not name it, it is seated first; in
  a partitioned run each child seats its own once its member started it; a join
  adds none.
  A `<type>-*` in the routine's executors or the caller's also partitions the
  run, as do two or more members the caller names. That gives one session per
  member under an agent-less parent, whose id is the `SESSION_ID=`. The parent carries `reports-to:` the caller's `<session>:<member>`, else
  `user-<account>`. Each child carries `reports-to:` the parent's session.
  `AgentsToolsRunRoute` takes it one hop on, to where the parent reports,
  never a second hop. So handbacks, escalations and the answers to them pass by the route, and review
  stays with the caller. The parent's `sessions/<id>/session.thread` is the caller's thread. At most
  `--workers <n>` children are open at once (default 4, as lib/parallel); the rest wait as `pending:`.
  `--partition-scope <text>`, repeatable, partitions by scope too. It gives one
  child per member and scope, deduped by routine × member × scope. Its brief
  starts with `scope: <text>`, and its record says `scope:`. The tooling never resolves a caller's `<type>-?`, from the caller or a routine
  header, even with one member. The start is refused and lists the candidates,
  one a line (`AgentsToolsSpawnRoutineEntryMembers`, the one rule of both
  sides). The parent's record is written before the first child. It names the children
  started, and `start-failed:` where a start failed. A failed start does not
  stop the rest, and the error names the children started.
  The parent's watcher runs detached in a process group of its own and is the record's one writer from then on. Housekeeping starts a gone watcher again (`AgentsToolsSpawnSessionParentRevive`), or closes the parent once nothing is open or queued (`AgentsToolsSpawnSessionParentClose`). The handback then lands in the caller's thread, naming each child and its outcome. Scans that take an open magic-coordinator-owned record as a coordinator run skip `agent-less: true`.
  A wildcard or prose `executors` value is refused. The one function behind
  this, `AgentsToolsSpawnRoutineExecutorsRoster`, is also what
  `--manager-routine-list` asks to say whether a routine is startable. Every member of the call is asked three things before the first is started: a
  plain name, a member at all, and no identity record. A call with one wrong
  name starts nobody.
  Invitees are never spawned here. It takes
  `--spawn-settings-workspace <name>` and `--spawn-cli-service <name>`, the same as the Agent tool's own
  `settings_workspace` field beside `cli_service`.
- **Who may call.** `AgentsToolsActingMember`: `MDAT_SPAWN_AGENT`, else the harness agent, else the owner
  of the spawn record. No such session means the console, which passes every check. `--member-*` ops
  whose member is a credential or identity refuse a session naming another member
  (`AgentsToolsActingMemberCheck`). `--magic-*` refuses any session acting as another member
  (`AgentsToolsMagicCallerCheck`), with no exemption: `--magic-*` is `magic-coordinator`'s alone. Its refusal
  names that owner and says to ask the session's `magic-coordinator`, as the `--client-*` refusal names its way. `--client-*` naming a client runs only for that client in its own session.
  Nobody else gets it, and there is no exemption for `magic-coordinator`. It
  is checked once where the operation is dispatched. `--manager-*` is the console's
  own, nobody's member: refused from inside any member's session, the coordinator's included
  (`AgentsToolsManagerCallerCheck`, asked once where the family is dispatched). Tooling
  acting for another member calls the `--intern-op-*` form directly. The caller-check layer is one
  side-effect-free file, `sh-lib/member/AgentsTools.CallerCheck.include`: the acting-member helpers
  (`AgentsToolsActingMember`, `AgentsToolsActingSession`, `AgentsToolsActingMemberCheck`) and the three checks
  above. `AgentsContext.UseAgentsTools.include` sources it, and so may any `.fn.sh` that asks them alone;
  `AgentsCallerCheckSharedCheck` is its test.
- **`--client-operation-run <team-member> --client-<operation> [<argument>...]`**: `magic-coordinator`'s
  own way to a client's operation. The named team member is the client, dispatched in its own session as the
  named `--client-<operation>` itself would be. `magic-coordinator` never runs
  a `--client-*` operation directly. A coordinator's comms operation stays our own side, whatever member runs it.
  It no longer reaches the other organisation for a client. The communication
  sweep reaches each `client-*` member through this operation instead.

## 12. The main loop and the root harness

`--intern-main-loop`, `--intern-root-harness` and `--intern-session-control` have no help; their
contracts are here.

- **`--intern-main-loop (--run|--one)`**, no member argument. Anything else prints syntax and exits 1, so
  a bare call never hangs. `--one` runs the iteration body once, without sleep or backoff state; it is
  how to exercise the readiness gate by hand.
- **Readiness is checked once, before the loop.** `--intern-op-check-configs` probes (all `--optional`)
  `SLACK_CHANNEL_MAGIC_TEAM`, `SLACK_CHANNEL_HUMAN_OWNER`, `SLACK_CHANNEL_EVENT_TRACK`,
  `SLACK_CHANNEL_EVENT_ALERT`, `SPAWN_CLI_SERVICE` in magic-team scope; the arm adds
  `TEAM_DATA_DIRECTORY: OK` from the resolved root. `AgentsMainLoopReadinessReport.awk`'s exit
  (`PIPESTATUS[1]`) is the gate. The floor is team data, basic comms and `SPAWN_CLI_SERVICE`. A floor item
  probed but missing from the awk's `addItem` list lets the loop start and fail every iteration.
- **`SPAWN_CLI_AUTHENTICATED` is a diagnosed item that never gates**: `claude auth status` (`loggedIn`),
  stdin closed. Any case it cannot read is `SKIP`. A new CLI's probe is a branch in the arm's `case`.
- **Everything the loop says goes to stderr**, the readiness report included.
- **Each iteration** runs these in order: team-data sync (when
  `TEAM_DATA_GIT_REMOTE` is set), children index rebuild, the board's
  housekeeping (below), and pending-reply collect and remind. Then comes the
  check of the control threads. It writes one stderr line when it started any,
  logged in `AgentsToolsSessionControlCheckWorkspace` and never fatal. Last
  come the source collector, the configuration check and, when it passed, the
  schedule's steps (autorun, work duty, learning). The loop starts no agent of its own: what the schedule
  declares is started through the spawner. Nothing starts `magic-coordinator.advance.routine` by itself
  (`runs-at: none`): a console starts it by hand, and the coordinator's work duty takes its rules.
- **The board's housekeeping is the loop's, by script** (F3.1, F7.12), at each
  iteration and before the duty reads the board. It closes what a dead spawn
  left open (`AgentsToolsAdvanceSpawnHousekeeping`,
  `AgentsTools.SpawnHousekeeping.include`). That covers a started record whose
  session is dead, and the dispatch item it links. It also covers a running
  dispatch item whose record ended, and a review item whose reviewer ended.
- **The coordinator's work duty is `magic-coordinator.work-duty.routine`**, which
  declares `includes: magic-coordinator.advance.routine.md: Steps, Routine's
  local procedures, Routine's local rules, Routine-specific tooling`. The
  mix-in engine puts those sections after its own (`--get-routine-text`, the
  brief and the cached prefix read the same bytes,
  `AgentsToolsSpawnRoutineMixIncluded`). The file named is part of the
  checksum of a cached text. The rules stand in the advance routine alone.
- **The loop's restart backoff** starts at `MAIN_LOOP_RESTART_DELAY_SECONDS` (default 29), doubles on failure, caps at `MAIN_LOOP_RESTART_DELAY_MAX_SECONDS` (default 1200) and resets on success. A permanent misconfiguration therefore shows as failures then silence, not a loud exit.
- **The configuration check is a script, no agent**: `--config-check`, run by the iteration
  after the housekeeping. It runs at most once in 30 minutes while it passes. In every iteration while
  its last result is a failure, it runs too
  (`.local/agents/main-loop.config-check.last`: the answer, then the epoch).
  A FAIL line is said on stderr with its reason. A failed check fails the
  iteration, and the backoff applies. The schedule's starts are skipped in it,
  the housekeeping having run.
- **A team-data store that is a clone refreshes by merging, whatever its origin did**: `myx.common git/cloneSync`
  merges origin in, never a fast-forward only pull, so a store diverged by its own writers keeps its commits
  and gains the others'. The push after it sends them. A merge `cloneSync` cannot settle is taken again by
  `AgentsToolsTeamDataMergeAgain`, and a merge left unfinished is aborted first, so the store is never left
  half-merged.
- **A team-data store with content but no `.git` is adopted** by `myx.common git/cloneSync` into an empty
  remote only; `clonePull` never makes it a clone. `TEAM_DATA_BRANCH` travels as `init.defaultBranch` via
  `GIT_CONFIG_*`, or the push fails and `clonePull` then deletes the checkout. A remote with history plus
  local content is adopted into nothing and reported, to merge by hand.
- **`--commit-pending` commits, then syncs by `myx.common git/cloneSync`**, with
  `pull.rebase=false`: it pulls by a merge and pushes, with no push loop of its own. A real conflict
  leaves the merge in the store (`MERGE_HEAD`) and the call ends with status 1. A store that has no
  `README.md` gets an empty one from `cloneSync`, once. The store's branch must track its origin.
- **`--intern-root-harness [--routine <selector>] [--non-interactive] [--wait]`**, no member argument.
  The console no longer runs it; its caller is a person by hand.
  It spawns `--spawn-prompt magic-coordinator`. Interactive (default) loops in its own thread in `magic-team` and always
  waits, as the foreground job of its terminal. Ctrl+C reaches the proxy,
  which stops the session and closes it. `--non-interactive` runs one loop and
  posts to `event-track`, and needs `--routine`. The brief is the static `root-harness-session-start.prompt-packet.verbatim.md` with an
  `INTERACTION-MODE:` line (and a `ROUTINE:` line) prepended; no templating inside it.
- **The `🤖 AI service used:` line** is the spawn proxy's, read from the child's `DISTRO_CONSOLE_EXEC=`.
- **`--intern-session-control (--run|--one) --session-id <id>`** is a plain monitor, one per live
  session: no agent, no run. It keeps `control/` inside the session's folder: `lock` (a symlink naming
  `<pid> <start>`), `pid`, `state` and `log`. `state` holds `state:` (`running` or `finished`), then
  `state-at:` and `reason:`. A second start for the same session is refused while the first lives; a
  dead thread's lock is taken over by the next start. `TERM` is its only ordered end. It also ends by itself, with status 1, at the
  first tick that finds the folder of its session gone. That folder may be
  gone alone, or with the store above it. It then makes nothing again and
  writes one line on its standard error. A `control/` folder removed while the
  session's folder stands is still made again.
- **Who starts a control thread**: the one function `AgentsToolsSessionControlStart`, detached. The console starts it by name, and so do the one check (`AgentsToolsSessionControlCheck`) for `--all`, the advance lock take, the main loop and the spawner. The spawner never calls it for a start its caller waits on. Which sessions need one is judged from the rows. A session is left alone for five minutes after the last write of `control/log`.
- **A death is told by the thread's own `--death` call**, apart from its tick. A run of the session is a death only where all five conditions hold. No process runs as it. Its record still says `spawn-started`. It carries no `killed-by`/`killed-at`. Its supervising shell reads `gone`, or `unknown` for at least `SESSION_CONTROL_CLOSING_SECONDS` (300). A second look agrees. The question is recorded with `question-key: death:<run id>` and is asked once, whatever ends the post that asks it. An answer that could not be carried out gains `not=<answer>,...` instead of settling. The same reviewer is asked again, once for each failure, under a new question key (`death:<run id>:<number>`), and no try is made without a new answer. An item a failed restart left in running with no run is put back in review.
- **A shell cannot give back a signal it inherited ignored**, so the `--death` call starts through `python3 sh-lib/run/AgentsSignalReset.py`, which resets them and execs it. With no `python3` it starts as it is.
- **A fourth mode, `--request`**, takes a kill request the console placed, carries it out, and answers. `SESSION_CONTROL_REQUEST_SECONDS` (5) is how long the thread has to take a request, and `SESSION_CONTROL_KILL_SECONDS` (30) bounds the call's own work. The state's `finished` reason names a kill of the whole session and who asked it, where that is how the session ended.

## 13. The `myx.distro` MCP server

`--intern-mcp-server` and `--intern-mcp-execute` have no help; their contracts are here.

- **`--intern-mcp-server --run`**; without `--run` it prints syntax. Registered with args
  `["--intern-mcp-server","--run"]` and no `env`.
- **stdout is the JSON-RPC wire only.** Diagnostics go to stderr. Responses are written by the `printf`
  builtin, one physical line each; escaping is done into a variable before the lock.
- **The server is a launcher.** `AgentsTools.InternMcpServer.include` reads one message at a time and
  starts `--intern-mcp-request <server pid> <seq>` in a fresh background process.
  `AgentsTools.InternMcpRequest.include` reads the tool floor, identity, roots and context per call, so
  edits apply on the next call. Only a launcher change needs a host restart.
- **Before each request, values the server derived at start are unset** (`MDAT_DATA_ROOT`, `MYXROOT`,
  `MDSC_*`). `MDAT_SKILLSET_ROOT` is kept.
- **The wire is fd 3 in a request; the request's stdout is stderr.** Children get fd 3 closed, so a left
  job cannot hold the host's pipe. Each request parses into shell variables, one per field, and writes no file.
- **Responses are serialised by a `mkdir` lock on `wire.lock`**, held for one `printf`. The fork is before
  the lock. A lock whose recorded holder (`wire.holder`, a pid) is gone on two looks in a row is taken over. So is a lock with no record. A killed handler never holds the wire. A live holder is waited for 30 s, then the response is dropped. The server never exits on it.
- **A message with no id is a notification** and is never answered.
- **The floor is rendered on every `tools/list` and `tools/call`.** `initialize` declares
  `tools.listChanged` false, and no `notifications/tools/list_changed` is sent: the list is fixed for the
  run.
- **`execute`**: `command` starts, `job` addresses an existing job (read first), so `required` is empty.
  Foreground `timeout` defaults to 600 s, capped at 3600; a bad value takes the default. On expiry the answer goes out at once. It says the call was asked to end, and
  that whatever of it is left is killed five seconds after. The partial output is kept at a named path.
  `background:true` returns job id, pid and log. `job` polls by byte cursor.
  `action:"kill"` signals the job's group only while its leader is still the
  process `jobs/<id>/pid` names (`<pid> <start>`). For a file with no start it
  answers `NOT signalled`, as an error. `rc` is written by the job; no `rc` means
  stopped, never an exit code.
- **`workspace`** re-runs the call in a fresh process with `MMDAPP` moved and `MDLT_ORIGIN`,
  `MDLT_OPTION`, `MDLC_INMODE` unset, so that workspace resolves its own origin. Per-request isolation is
  a boundary: in-process it would poison the server's `MMDAPP`.
- **`--intern-mcp-execute`** takes the script on stdin and nothing else; stdout carries only the
  script's output; status is the script's. Never call it from a shell, routine or board item.
- **A bare apostrophe in trailing argv breaks the outer `eval`** before any op parses it. There is nothing
  to fix inside the Slack includes. Callers send message bodies with `--from-stdin`.
- **`RootSession`** is this server's own tool, beside `execute` and off the harness floor: the one
  root-harness session a server instance carries. It serves `operation=mint`, `adopt` and `info`.
  `mint` returns `SESSION: <id>` and `TOKEN: <token>`. `adopt` takes an id and
  the token mint printed, and refuses an id without its token or one this
  workspace does not hold. `info` returns the session the server carries. Every result also carries `USE:`, where to use the id, named as this server's
  session, and never a filesystem path. A refusal is fixed text and never
  repeats the operation, id or token a caller sent. The id is a bare lowercased UUID, the spawner's own form.
  A second `mint` in the same server returns the same id and token and creates nothing. Reached through another server (`MDAT_MCP_SERVED_MARKER`), the whole floor is withheld and only `execute` is served.
- **A served call carries the root session the server holds** (F1.2). Each `--intern-mcp-request` reads the server's `root-session` store. Where it
  holds one, the request exports `MDAT_SPAWN_SESSION_ID` with its id, which is
  what `AgentsHarnessSessionKey` reads ahead of the client's
  `CLAUDE_CODE_SESSION_ID`. So `Wait`, `CheckList`, `Skill`, `execute` and every other served call run as
  that session's member (`MDAT_SPAWN_AGENT`, else the root session's
  `magic-coordinator`). They have no console, no spawn record and no session thread behind them. With no store nothing is set and every served call executes as before.
- **The served floor is static.** The same tool block is listed from the server's first `tools/list` to its last, for the input cache the host keeps on it. A mint adds no tool and sends no `list_changed`. `CheckList` refuses at execution where the harness knows no member or no place for its list, and a hint then names the way out (`RootSession operation=mint`, or `operation=adopt` for a session that already exists).
- **A harness tool joins the served floor by default.** `mcpUnservedToolNames` is the only subtraction.
  A tool that takes a command, or returns a handle only its own process can resolve, belongs there.
  `Bash` is unserved (callers use `execute`; native `Bash` is rerouted).
  `WorkspaceContextExecute` is unserved beside `Bash` for the same reason: it runs a caller-supplied
  script, and this server serves its own `execute` as the twin.
  Unserved means listed, with a description that says where the tool runs, and refused on call, where
  `tools/call` names the alternative. The harness and the MCP server list the same tools: a tool only one
  side serves is listed on the other the same way (`AgentsHarnessUnserved.include`).
- **The secondary tools are one tool per tool file that reaches outside the team's own process-flow.**
  `agentsFrontSecondary` (`AgentsContext.FrontTable.include`) names the files,
  and `AgentsMcpSecondaryMirror.sh` renders them from the same front table
  that routes their operations, so the catalogue stays short. The operation is
  an argument, `operation`, with the operation's own positional arguments in
  `args`. The whole call runs through `DistroAgentsTools <operation> <args…>`
  under its own watchdog. The board, inbox, dispatcher, questions, grants, session and testing files, and
  `Knowledge` (whose own entry is a query engine), are never served. Through another server they are
  withheld with the harness tools.
- **A registration that freezes a path plus an env value validates only the path.** A stale value
  surfaces later as an unrelated error.

## 14. The universal harness

- **Three layers.** A value that changes per vendor is a specific and lives in a stub (endpoint, host,
  credential names, tier models, self-name). Behaviour that stays the same is logic in the core (round
  cap, access roots, tools, retries, result caps). Anything whose shape the endpoint fixes is wire, in an
  adapter.
- **`AgentsUniversalHarness.sh` is the core and is never run directly.** A stub sets `HARNESS_*` and
  `exec`s it, so `$0` is the core's directory for its `.awk` siblings. It is standalone (own `set -e`),
  reads credentials from its environment, never resolves config itself.
- **Stubs**: `AgentsScalewayHarness.sh`, `AgentsGrokHarness.sh`, `AgentsCopilotHarness.sh`,
  `AgentsClaudeHarness.sh` (the live Anthropic leg). `AgentsAnthropicStub.sh` is a non-working design record kept by the
  human-owner's decision. Its constraints block lists the `AgentsWire*` roster
  an adapter must define. Re-derive it from the core's call sites; an omitted
  function fails at call time.
  A stub must not grow into a selector.
- **`HARNESS_WIRE` names `sh-lib/harness/Agents<Wire>Wire.sh`** (`OpenAiChat`, `AnthropicMessages`).
  `HARNESS_TOKEN_EXCHANGE` names an optional `Agents<Name>Exchange.sh` (none ship); with one, an
  auth-class error body drops the bearer and re-exchanges within the retry bound.
  `HARNESS_EXTRA_HEADERS` are whole lines, checked at startup, sent on the `-H @-` stdin channel.
- **Copilot leg**: complete declarations, never exercised against the endpoint; blocked by
  `COPILOT_GITHUB_TOKEN`. Whether a token exchange is needed is open; one real round decides it. It
  declares the service's 128000-token context and 16384-token output ceiling, so the restart threshold
  is 111616 rather than the core's 400000 fallback. That Copilot speaks OpenAI chat-completions is
  documented, not confirmed.
- **Scaleway facts**: OpenAI Chat-Completions with SSE, `tools`, `tool_choice`; no Responses API (so Codex
  CLI cannot target it). Never sent: `frequency_penalty`, `n`, `top_logprobs`, `logit_bias`, `user`. Ids
  are bare. Scaleway is a hosting provider, not a model. A key is scoped by Project and
  policy, never by model, so there is one credential, `SCALEWAY_API_KEY`. The
  model is the preset's `PRESET_MODEL_OR_MACRO`. The stub names one model of its own, `deepseek-v4-flash-0731`, for both tiers --
  a default, never a roster -- and `heavy` adds `reasoning_effort:"high"`. Its error body is flat
  `{"status","error","message"}` with no `ok` key, which is why `AgentsHarnessJsonField.awk` drops the
  Slack reader's `ok` gate and adds `<path>.__count` leaves.
- **xAI facts**: `POST https://api.x.ai/v1/chat/completions`, `XAI_API_KEY`, no exchange. A refusal is
  `{"code","error"}` with no final newline; the chat wire keeps an unterminated last line. No output
  maximum is declared.
- **Field names in an adapter are observed, never documented.** DeepSeek documents
  `prompt_cache_hit_tokens`; Scaleway-hosted DeepSeek emits `prompt_tokens_details.cached_tokens`.
- **Rounds.** A run stops itself at 2000 rounds by default (`MDAT_HARNESS_MAX_ROUNDS`; 0 = off). Reaching a cap makes one closing request with `tool_choice` off, never
  removing `tools`, which some wires validate and which is in the cache
  prefix. It then prints the model's account, and exits 3. The closing round itself is
  unprotected.
- **Context.** The threshold is the preset's `PRESET_CONTEXT_MAX_SIZE` (exported by the console) or the
  operator's `MDAT_HARNESS_CONTEXT_TOKENS` (0 = off), else a stub's per-tier window less `max_tokens`.
  At it the model writes its own handover, and a fresh leg starts from the
  original task plus that summary. That summary is `AgentsWireInitMessages`
  from unchanged `$harnessSystemText` and `$harnessPrompt`. A threshold less
  than half that window is warned of at start, since it restarts the run
  early. The signal is one round's `total_tokens`, not the running sum. An empty summary ends
  at exit 1. `MDAT_HARNESS_MAX_RESTARTS` bounds restarts, 12 by default and 0 for off. With no usage
  reported, round 1 warns once. One round can still overshoot. The Messages wire requires `max_tokens`;
  the chat wire omits it where undeclared.
- **Streaming.** `curl -N` SSE. One awk per round consumes the stream
  (`AgentsOpenAiChatStream.awk`, `AgentsAnthropicMessagesStream.awk`, loading
  the JSON field and slice libraries) and writes `stream.*` files. The shell
  only shows live output. Wait for `data: [DONE]`, not `finish_reason`: a
  usage chunk can follow. A mid-stream disconnect retries the whole round, max 3
  (`harnessStreamMaxAttempts`), never counted against a round cap. Stall bound
  `--speed-limit 1 --speed-time 45`; no `--max-time`.
- **Prompt caching is a byte-prefix match.** The tools literal is rendered once; the request appends in a
  fixed order. A re-serialised array stays valid and silently loses the cache; on the Anthropic wire a
  changed set mid-leg is a 400 at replay. `stream_options.include_usage` is sent, and every bound states the spend it stopped.
- **Every bound states the spend it stopped.** `AgentsHarnessSpendSay` prints one `SPEND:` line at each bound that closes the run with tools off: the round ceiling and the restart ceiling. The line carries the rounds, the figures `in cache-read cache-write out`, their total and the bound that fired, summed from `stream.usage.detail` across the leg. The same line is appended beside the run record as `<session>.spend`, where the `.restarts` and `.refused` markers already sit. The start line states both ceilings, so a default nobody chose is visible before it stops anything.
- **A quiet run stops idling.** Twenty idle-wait keepalive rounds in a row, with nothing arriving, end a duty's idling: `harnessQuietRounds` stays 0 until a keepalive comes back with no arrival. The run then reaches its plain-reply end, which gives the handback and the CheckList gate.
- **`AgentsAnthropicMessagesWire.sh` replays the assistant turn byte for byte**, thinking block and
  signature included, in stream order (GAP-2 in the Anthropic stub's record). The one exception is a
  `tool_use` name the provider broke with its own markup: the API matches it against the declared tools,
  so that block alone is built again under the name the core cut it back to, and every other block still
  goes back as streamed. A round with no such call takes the untouched path, so the prefix and the cache
  are unchanged.
- **A busy or empty provider pauses the run, not the round (S6.18).** `HARNESS_BUSY_BUDGET` seconds is one
  budget for the whole run: it stands outside the round loop, a busy answer and an empty stop spend the
  same one, and a value that is not a whole number of seconds is 21600. A status line is read as its
  number, with the transport's `\r` taken off, so a bare `HTTP/1.1 503` is still 503.
- **Progress lines.** `AgentsHarnessAnnounceTool` prints before each call. Every value (tool name too) goes through `progressLineSafe` in
  `AgentsProgressLineSafe.awk`. It is one line, C0 and DEL folded to space,
  cut at 120 bytes on a UTF-8 boundary, keeping a path's end. This stops injected values forging the
  display. Our own ANSI is deliberate; any escape from untrusted data is neutralised. Check a display
  change against this first. Colour needs `[ -t 2 ]`, no `NO_COLOR`, ≥ 8 colours.
- **`progressLineSafe` is its own file.** `-v progressLineCap=<bytes>` makes it render stdin standalone;
  loaded with `-f` ahead of a formatter, it is a library. A formatter loaded without it dies at the first
  call.
- **`Bash` tool**: output to a scratch file, never `$`; containment
  `( cd … && set -e && eval … ) || status=0`; only its cwd is bounded to the roots. Its watchdog
  `sleep` must redirect `>/dev/null`, or it holds the capture pipe for the whole timeout. Bound only
  where `MDAT_HARNESS_RUN_TIMEOUT` or the call's `timeout` sets one; Darwin has no `timeout` binary, so
  the shell watchdog is the live path.
- **A harness path is absolute and already normalised, and its refusal does not say so.** `Bash`'s
  `cwd`, and the paths `Read`, `Glob`, `Grep`, `Edit` and `Write` take, pass `AgentsHarnessPathAllowed`
  first (`sh-lib/harness/AgentsHarnessAccess.include:67-73`): a relative path, a `.` or `..` segment,
  and a bare name are refused before the access roots are read. The refusal quotes the path as typed,
  so a dotted path under a granted root reads exactly like a genuine miss.
- **Wait bounds**: `MDAT_HARNESS_WAIT_TIMEOUT` caps a harness `Wait` (unset: wait until something
  arrives). A served call returns by `MDAT_MCP_WAIT_BOUND` (1700, under the native 1800 s idle cutoff),
  or `MDAT_MCP_WAIT_BOUND_PROGRESS` (14400) with progress notifications every
  `MDAT_MCP_PROGRESS_SECONDS` (60).
- **A session's `Wait` returns after one round when nothing arrived**, rather than
  holding the whole bound. A round is a little shorter than the calling CLI's
  own cache lifetime, set per CLI service. `WAIT_ROUND_SECONDS` overrides it. The empty result is one plain line naming the call to go on with.
  A `Wait` of interest to the session also wakes an ask tool's own inner wait.
  That wait then returns `ASK-RESULT: ARRIVED-OTHER`, its own question still
  open, with the exact next call on its last line.
  An answer, once it comes, is taken once and confirmed once in its own thread.
- **Access roots** are rendered by the console into each client's flag (`--add-dir`, `--access-root`).
  They are the roots the spawned member is granted, off the grants index
  (`AgentsToolsClientAccessMemberRoots`). Its rows name a whole `<dir>/**`,
  never all of `source/` unless granted. A globbed row (the source docs floor)
  is decided per call. A leg gets the read and write sets apart. claude-native and copilot-native get
  one `--add-dir` set, every root the member may read or write, a read-only
  place included. With no index, they fall back to the install fragment.
- **`--agent <name>`** reads `$MDAT_SKILLSET_ROOT/<name>/<name>.basic.md` as the system identity and tells
  the model to read its `.armed.md` with the `Skill` tool. A missing `.basic.md` is exit 1. `--session-id` is announced as
  `🔗 session <id>`.
- **The symlinked access-root case is unconfirmed live.** `AgentsHarnessContainmentCheck.test.sh` holds
  it offline.
- **`AgentsHarnessJsonField.awk`** holds input in 256-byte chunks (awk string ops cost the whole string).
  `jfLibrary = 1` in a later file's BEGIN makes it a library (`jfParseText`, `jfLeaf`, `jfLeafSeen`).
  `AgentsHarnessJsonSlice.awk` returns raw values (`mode=raw`) and key names (`mode=keys`) undecoded;
  `jsLibrary = 1` likewise. rc: 0 found, 3 absent, 1 not JSON, 2 usage. `LC_ALL=C` required.
- **`context.jsonl`** (`AgentsHarnessContext.include`) is the exact message array a harness spawn sends,
  kept in its sandbox; not for `--wait` or native spawns, or with `MDAT_HARNESS_CONTEXT=off`. Transcript
  rounds are rendered from it at milestones.
- **Resume on review return** (`AgentsTools.HarnessResume.include`): same cli, non-native leg, same host,
  a parseable kept `context.jsonl`. `MDAT_HARNESS_RESUME_CONTEXT` checks model, service, host and wire,
  loads the array and appends the corrections, keeping the old request as a byte-exact prefix. rc 7
  (refused before any request) falls back once to a new process. **Every kept record is scanned for a call
  with no result** (S6.16), not the last alone: a death after a result leaves that result last, and both
  the chat wire's `tool_calls` and the Messages wire's `tool_use` blocks are read, with `tool_call_id` and
  `tool_use_id` taken as the answers.
- **A resume refuses a file whose writer still runs.** The context header names its writer, `writer_pid` and
  `writer_start`: the harness process and its start. `AgentsHarnessContextResume` refuses with rc 7 while that same
  process runs, so the proxy starts a new process, and each `context.jsonl` has one writer. `AgentsHarnessContextCheck`
  holds both directions.
- **Hook payload** is built from values already parsed; `session_id` and `cwd` are escaped once at source
  time. Decision and reason come from one read through `AgentsHarnessHookDecision.awk`. Hooks are
  fail-closed: unreadable config, a hook that does not finish, or an unreadable answer refuses.
- **MCP client** (`AgentsHarnessMcpClient.sh`). With no `--mcp-server`, the set is the keys of
  `mcp.servers.json` minus `myx.distro` (enumerating itself recurses). A run with no server opens no file;
  the offline checks depend on that guard. One process per enumeration: `initialize`, `notifications/initialized`,
  `tools/list` are written first. Stdin is held open until the awaited id
  appears. Closing it first leaves `myx.common`'s background answer unsent. Answers are read from a
  file. Enumeration is bounded by `MDAT_HARNESS_MCP_ENUM_TIMEOUT` (30); calls by the run bound. Names
  outside `[A-Za-z0-9_.-]` are dropped; `.` becomes `_` in `mcp__<server>__<tool>` (the wire rejects dots).
  Credentials go via `env`, so `command` must be absolute. A degrade is stated on stderr and in the
  system text.
- **Re-enumeration** happens only when `AgentsHarnessMcpStale` says so: `mcp.servers.json` changed, a
  server was unavailable, or a call failed or named an unknown tool (`mcp.call.fault`). Servers launch
  from `mcp.servers.index` while the JSON is byte-identical to what it carries.
- **MCP tools on the wire** are declared one per tool by `AgentsWireToolDeclaration`, spliced into the
  literal at one place. One `mcp__*` arm in dispatch and announce, after every static arm.
  `AgentsHarnessMcpCall` is outside the `AgentsHarnessTool*` family on purpose. Every failure is an
  `ERROR:` tool result, never an exit. A hook's `*)` arm receives the real arguments under `tool_input`;
  `{}` there would fail open.
- **Exit status**: the `EXIT` trap keeps 0 only when the run reached one of its two clean exits
  (`harnessExitClean`).

## 15. Harness tools

- **The harness tool set** (`harnessToolsJson` in `AgentsOpenAiChatWire.sh`) is declared once. Each tool has four sites: the declaration, and in the core the announce arm, the dispatch arm and the function.

- **The tools literal is one bash single-quoted string.** An English possessive closes it
  (`HARNESS_PARSES` catches this; the site check does not). A missing comma between declarations passes `bash -n` and the site check, and
  fails only at the endpoint as a 400. `HARNESS_TOOLS_JSON` catches it by
  comparing text and parsed counts. Run it after any declaration change.
- **A parameter the dispatcher reads must be declared in `harnessToolsJson`, or every call carrying it is refused.** `AgentsHarnessRunTool` refuses a
  top-level key the tool's `parameters.properties` does not name, before anything runs. The names are cached in
  `$MMDAPP/.local/temp/mdat-harness-tool-args`, built again when the wire or its two readers are newer. An `mcp__*` tool is its server's to check.
- **Addressing.** `SendMessage`, `SubagentHandback`, `PushNotification`, `ReportFindings`, `Artifact`,
  `AskQuestion`, `ConfirmReadback`, `EscalateDecision` and `RequestPermission` share one `to`
  resolver, which reads one of these forms:
  - named conversations, a bare id, or `<channel>:<ts>`;
  - `session-parent`: the thread of the session the run reports to, by the route, see "Where a run
    reports to", section 11. None is an error, never another thread.
  - `session-current`: the session thread of the coworking session the member works in now. Both
    names resolve in the one resolver, for every operation that takes them, not only these.
  - `client:<conversation-id>`, `client:<channel>:<ts>` or `client:<user-id>`, a `client-*` member's
    own addresses into the other organisation. Refused on every other member, and refused back
    onto our own named conversations and session addresses, each with the one line naming the side.
  - or a member name, its DM via `AgentsToolsCommsSlackMentionUserId`. An ask naming a member instead
    replies in the session thread, addressed to that member, the thread itself unnamed. No Slack
    account means an `inquiry-*` in its inbox, which `AskQuestion` refuses.
  
   An empty `to` is the session thread (`AgentsToolsSessionThreadFind`), resolved
  inside `--slack-send-message` so MCP gets it too. The same holds in a native
  session that is itself the coworking session. The ask tools follow the same
  rule. `SubagentHandback` defaults to `session-parent`. `ProposeApprove` keeps its own `to`: the
  human-owner by default, or a named conversation -- never a thread, since its first message opens one.
- **`address_to` names who a post is for, apart from `to`'s target.** `SendMessage`, `SubagentHandback`,
  `ReportFindings`, `PushNotification` and `Artifact` take it, as the ask tools already did (`--address-to`
  at the CLI). The tool tags the real mention itself (see "Send header"); nothing is typed into the body.
  A thread post with none is headed `@here`, read as for nobody. `SendMessage` to a session thread with
  `address_to` naming a member and the body `DISMISSED` dismisses it; with no `address_to` it dismisses
  no one. A `SubagentHandback` naming nobody is addressed to the member the run reports to, by the
  route (`AgentsToolsSessionParentMember`; see "Where a run reports to", section 11).
- **Identity on a served call**: `MDAT_SPAWN_AGENT`, else `magic-coordinator` for a root session, kept only
  if that `.basic.md` is readable; otherwise sending tools refuse. The session it acts in is
  `MDAT_SPAWN_SESSION_ID`, which a request sets from the server's `root-session` store when it
  holds one (section 13). A model run without `--agent` refuses
  to send. Text goes on stdin; no credential in argv.
- **`NEXT:` lines.** A result the model must act on ends with one `NEXT:` line naming the call,
  added after the existing lines, in the core only. That line carries `Wait`
  stateful TIMEOUT/RECEIVED/DISMISSED, `SendMessage` posted,
  `SubagentHandback` from a non-blocked spawn, and `AskQuestion` left open
  with `WAIT-ID:`. It stays the last line of the result. The date is never a line before it, for
  it is no part of a tool's output (next bullet). A `Wait` TIMEOUT is its one line, the `NEXT:` part last.
- **`BatchTools` is one call that calls several tools and returns their results in
  call order**, to save rounds. The harness makes each call a served call of
  its own, and the MCP server a request of its own
  (`AgentsTools.BatchTools.include`). A call is any tool the server serves, so batches nest.
- **`Wait` tool** calls `--wait-for-input`, which takes `slack:session-current`
  and `slack:session-parent` itself, the same as the other four built-in
  aliases and their `:<ts>` form. It adds only three things: `mode`
  (`default`/`continue`/`close`), reaction id sets, and `DISMISSED` detection.
  arguments stays stateless. A send records every post in `sessions/<id>/last-own-post`, one line each,
  latest first, its first line what it was before.
- **A session's `Wait` always carries `replies:<session>` first, the floor**
  (`--wait-default` or `--wait-continue` with `--wait-session-id`;
  `AgentsWaitProbeReplies`, `AgentsTools.MemberWaitReplies.include`). That floor is
  the replies to the run's own posts, whatever tool posted them, read from
  `last-own-post`. A named set is the Wait's own (sketch 3.2: "either OWN set / either adding OWN implicit floor to
  current set"). The sources a call names replace the defaults: the session's own thread, or none where no thread
  is on record. Those defaults stand only where none is named. The floor is added
  either way. It is every way a person may reach the member:
  - the replies;
  - the session chat (`chat:`);
  - the DMs (`dms:`);
  - the mentions (`mentions:`, not for a client-* member);
  - the wake marker (`wake:`).
- **A dismissal ends the run.** The session keeps its own dismissed mark, so every later `Wait` on it
  returns `DISMISSED` at once with no further read. The tooling ends the session once its handback is
  given, or at once if it had already handed back.
- **`Skill` reaches the whole skillset, deliberately outside the access roots**, because member folders
  are symlinks into their source trees. Containment is lexical (gated charset, no `..`, no leading `/`).
  A symlink planted inside a member tree or the skillset root pointing outside the skillset is followed
  (`-f`, `cat`, `find -L` all follow). Today no such link exists; the first one reverses this
  acceptance. The fitting guard, if needed, resolves after the lexical gate. It then
  requires the result under the resolved member folder (a resolved
  skillset-root prefix admits only one member). `Skill` shares
  `offset`/`limit` with `Read` via `AgentsHarnessReadRange`; without `limit` it reads to the end within the
  byte cap.
- **The tool index** (`--intern-op-tool-index [--ensure]`, no help;
  `AgentsTools.InternOpToolIndex.include`) is `.local/agents/tool-index.md`,
  one section per team member. It is generated and never written by hand, from
  the template `sh-lib/templates/tool-index.document.format.md` filled by
  `AgentsToolIndexFill.awk`. The same inputs give the same bytes: no date or time. `--ensure` makes the grants index current and rebuilds this one only where it is missing, in another format or older than what it is made from. `--make-harness-indices tool-index` builds it too.
- **`Edit`** replaces an exact literal that occurs exactly once, counted with the same `index` that
  substitutes (never `grep -c`). One call carries one edit, or a list of them in `edits`. Each is read as the
  top level is and applied in order, each to the text the edit before it left.
  Uniqueness is required per edit, unless that edit's own `replace_all` lifts
  it. All or nothing: every edit in the list applies to a scratch text before
  anything reaches the file. A failing edit is named by its position (`edit N
  of M failed, none was applied`). Text through `ENVIRON`; output with
  `printf "%s"` so no newline is added. **Write and Edit replace by rename under a per-target lock** (a symlink in
  `.local/agents/locks/<cksum>` naming the pid; dead holders broken; 30 busy
  polls then error). The lock is taken once for the whole call, list or
  single. Known limits: hard links break. A kill mid-way leaves
  `.<name>.mdat-write.<pid>`/`.<name>.mdat-edit.<pid>`. Ownership changes to
  the writer. Two breakers can both win. A pid reuse keeps a lock looking
  held.
- **`Grep`** runs `grep -E` with `\d \s \w` (and negations) translated; a negated escape inside `[...]` and
  `multiline` are refused. `type` uses `AgentsHarnessGrepTypeGlobs`. **A search with no hits says so in
  words** (`No matches found`, `No files found`); the MCP server treats empty output as an error.
- **`Glob`** tests its root first, so a missing directory differs from no match; `long` lists details.
- **`WebFetch`** never applies its `prompt` on a served call and says `PROMPT WAS NOT APPLIED`. It fetches
  only under allowed prefixes (built-in `https://wikipedia.org/`, `https://freebsd.org/`; magic-team
  `WEB_ALLOW_PREFIXES`, `WEB_DENY_PREFIXES` with deny winning). No cross-host redirects.
- **`WebSearch`** uses the keyless DuckDuckGo Instant Answer API, which answers named things and returns
  nothing for ordinary multi-word questions. Whether that is acceptable is open.
- **`SessionTranscriptAppend`** appends one NOTE line to the current session's transcript through
  `--append-transcript` with no `--transcript-name`.
- **`ThisSession`** is the session's own channel as one tool, the operation its
  argument, like the subsystem tools. `post` sends `message` to the session
  thread and nowhere else, `address_to` naming who it is for. The message is
  recorded in the session chat file first and posted after.
  `routine-run-inline` runs a routine of this session. A session with no thread is refused with `ERROR`, and nothing is
  posted. It has no read: every `Wait` already brings the thread's replies.
- **`Artifact`** announces a `url` as it always did, ungated. With `file` (and `files`) it publishes first. `AgentsHarnessArtifactPublish`
  checks `AgentsHarnessGranted Artifact publish` (not on the floor: a standing
  `allow-tool` row or a task or session grant), and runs the read gate on
  every file. It then calls `--intern-artifact-publish` and posts what it
  printed (`ARTIFACT_URL`, `ARTIFACT_TITLE`, `ARTIFACT_KIND`). A publish that fails after the document exists says its URL and posts nothing.
  The publish never goes through the `--magic-`/`--client-` page-create stubs: it is the caller
  acting with its own credentials, gated by the permission alone ().

### The Wait includes: the notes their comments held

The shell lexes every comment of a file it sources, on every Wait. So `AgentsTools.MemberWait.include`, `AgentsTools.MemberWaitCore.include`, `AgentsTools.MemberWaitRun.include` and `AgentsTools.MemberWaitSources.include` keep one line a comment (S28.7).
The longer text of each comment is kept below as it was written, under the code line it stood above. Code lines are quoted as they were when the notes moved.

#### `AgentsTools.MemberWaitCore.include`

- Above `agentsWaitCovered=""`

~~~text
The conversations and threads the other sources of this wait read, found from agentsWaitCoverSources (the
wait's sources, set before it polls) when a post needs them, `?` until then: `<channel>` for a whole
conversation, `<channel>:<thread>` for a thread, spaced.
~~~

- Above `AgentsWaitTsNewer(){ ## candidate, floor`

~~~text
Whether Slack ts (or epoch seconds) $1 is strictly newer than $2. Seconds as a number,
microseconds as a fixed-width string, never a float -- the AgentsSlackThreadAnswers.awk rule.
~~~

- Above `agentsWaitImmediateGap=15`

~~~text
The TTL of a source. The timing of a source is a TTL and no interval: Wait loops, and a source whose previous check is
still inside its own TTL is skipped on that pass. The TTLs are hardcoded, in seconds, and each is where its source is read:
  - the session thread, read into the chat file (AgentsWaitChatTopUp) when no other source of the wait reads it: after 3, and 1
    more for every 20 it has been quiet, from its newest message in the file, to 60 at most, so it is looked at ever more
    rarely and stays watched;
  - the replies to the run's own posts, a post at a time (AgentsWaitRepliesLookRead): 5, backing off linearly to a ceiling of
    100 (20 times the base) once quiet reaches 1000 (200 times the base), never past it;
  - the tags and mentions, and with them the team channel and the DMs they read (AgentsWaitProbeTagged): 15;
  - a scan (AgentsWaitProbeScan): 300, how long an unchanged scan is left to stand. It is no floor on noticing a
    message: a wake marker runs the scan at once (THE SCAN IS WOKEN AND NOT ON ITS TTL).
The inbox, the board, a file and an ask are read at every pass, and so is a Slack source a caller names, at the divider of its
kind (agentsWaitKindEvery, 1): the caller chose where to look. Email has no source of its own in Wait; its TTL, and Trello's, are in the table all the same,
for the collection of the sources a scan reads.
~~~

- Above `agentsWaitImmediateGap=15`

~~~text
The immediate sources of a work-duty: its DMs, mentions and tags are read at the DM poll, never on the mentions' own 60 s TTL
nor on the slow gap, which grows to 300 s. The poll is 15 s, and that is the longest a message for the member can wait.
A plain session keeps every source's own TTL: its own thread and its open asks are its immediate sources, and both are read every round.
~~~

- Above `AgentsWaitFloorAdvance(){ ## session, source (slack:<channel>:<ts>:conversation), ts`

~~~text
Advances a stored wait's own floor for one slack:<channel>:<ts>:conversation source, to the ts the session's own
floor (AgentsToolsSessionChatFloor, a tool return) just delivered on that same thread -- never backward
(AgentsWaitTsNewer), and never where wait/state has no floor line for that exact source already: a source this
wait never watched, or a session with no stored wait yet (no --wait-for-input of it ever ran), is left alone, so
--wait-continue's "no stored wait" error is never changed by the floor's own side of this fix. Every other line of
the file -- sources, addressee, include-own, mode, ttl, and every other source's own floor -- is kept untouched.
~~~

- Above `AgentsWaitOwnFile(){ ## a file a step of this wait wrote -- rc 0 while it is there`

~~~text
What a step of a wait wrote is there when the next step reads it. Where it is not -- the
directory was taken from under the wait, or one file of it was -- the wait cannot tell an
arrival from nothing: a rendering that is not there differs from every baseline, and was
returned as RECEIVED with nothing in it, or its probes failed round after round and the
wait stood deaf to its bound. So a step notes the first file it misses (AgentsWaitOwnFile),
and the wait ends at once on WAIT-RESULT: ERROR and one line that names it. Nothing that
arrived is taken as read by that: no floor moved, and the next wait reads from the same
place. A directory that still stands is not removed then: it is kept as it stands, with
`kept` saying what was missed and when, and its path is in that line.
~~~

- Above `AgentsWaitSeenDrop(){ ## the source's kind, its rendering file`

~~~text
A rendering without the person's messages this member was already handed (its seen claim, schedule/seen/<member>/<ts>): a source left with none renders empty and is no arrival.
Only a wait that keeps state drops: an asking call and a collect keep to their own records. A section line waits for a message kept under it. Run in the wait's own scope.
~~~

#### `AgentsTools.MemberWait.include`

- The head of the file

~~~text

AgentsTools.MemberWait.include -- --wait-for-input: one bounded long
poll over a list of input sources, returning the moment any of them changes.

The waiting happens HERE, in the shell, which is the whole point: a caller
that would otherwise burn a round trip per check spends one call and one
result, and its context does not grow while nothing is happening.

A TIMEOUT IS NOT A FAILURE. "Nothing arrived within N seconds" is a normal,
successful outcome, and a caller must be able to tell it apart from "the
probe could not run" without guessing -- otherwise it cannot choose between
waiting again and escalating, which is the only reason this operation exists.
So stdout ALWAYS opens with exactly one marker line:

    WAIT-RESULT: RECEIVED   -- something arrived; the detail follows
    WAIT-RESULT: TIMEOUT    -- the bound expired with nothing new; normal. No --wait-timeout
                               is no bound, so then only an unreadable first round returns it
    WAIT-RESULT: ERROR      -- the wait could not be performed; see stderr
    WAIT-RESULT: CLOSED     -- --wait-close ended the stored wait; nothing was waited on

RECEIVED, TIMEOUT, CLOSED, ADDED and DROPPED all return 0, because all are answers. ERROR returns 1.

    WAIT-RESULT: ADDED      -- --wait-add put its sources into the stored wait; nothing was waited on
    WAIT-RESULT: DROPPED    -- --wait-drop took its sources out of it; nothing was waited on

MODES, mutually exclusive, each needing --wait-session-id: --wait-default waits on the
sources and filters it is given (or the default ones), --wait-continue repeats the stored
sources and filters, --wait-close removes the state. With none of them the call keeps no state.

LOSSLESS BY DESIGN. Neither --wait-default nor --wait-continue drops a stored per-source
floor: a Slack source the session already waited on resumes after the last message a
wait returned on it, so a post that landed while the caller was busy between two calls
is returned by the next one, whichever mode it names. Only an explicit
--wait-since-utime replaces those floors, and only --wait-close (or --wait-drop) removes
them. A tag, a direct message and a mention keep a floor the same way (`floor
tagged:<member>`, `floor dms:<member>`, `floor mentions:<member>`), so a message posted
into any of them between two calls is not lost either. A :conversation thread with no stored floor starts at the session's own last post

in that thread (sessions/<id>/last-own-post, written by the harness send), else at the
spawn's launch (the mtime of $MDAT_SPAWN_LAUNCH_MARKER), whichever applies and is older
than the wait; every other source with none starts at the wait's start. A floor only ever advances to the newest
message a result actually carried. On an arrival from a Slack source the wait settles
for $MDAT_WAIT_SETTLE_SECONDS (default 3) and re-reads, up to
$MDAT_WAIT_SETTLE_ROUNDS (default 3) times while more keeps arriving, so a burst
returns together, oldest first.
--wait-add appends sources to the stored wait, creating it when there is none, and
--wait-drop removes them, removing the wait once none is left: this is how an asked
question's wait item (ask:<pending-id>) joins the session's wait and leaves it once
answered. Neither takes a thread source, since, addressee or include-own: those are
shared by the whole stored wait, which a source joining it must not change.
Message ids named in --wait-react-seen|note|done|wait are reacted to before anything else.

--unwait <kind>:<target> is a named shorthand for --wait-drop --wait-source <kind>:<target>:
nothing more than that, and returns the same WAIT-RESULT: DROPPED. Dropping a source from
the stored wait is never blocking it: a later call naming the same source explicitly,
whatever mode it uses, reaches it exactly as if it had never been dropped.

A source never read once during the wait is named on the line right after it:

    WAIT-NEVER-READ: [<kind>:<target>] ...

absent when every source was read at least once. It changes neither the outcome
nor the return code; a caller watching one thread reads it to tell a quiet
thread from one it could not see at all.

A NAMED SET REPLACES THE STORED SET, THE FLOOR IS ALWAYS ADDED, A CLOSED ASK LEAVES (; sketch 3.2: "either OWN

set / either adding OWN implicit floor to current set"). A --wait-default call that names sources watches those in place of the defaults
(the session thread, or none), which it watches where it names none; the floor -- the replies to its posts, its session chat, and the DMs,
tags, mentions, wake marker and inquiries its routine's `wait-sources:` names -- is added either way, and what the stored wait holds comes beside
it only where the call names no source of its own: a named set replaces the stored one, which is how a stale thread leaves it. An open
ask:<pending-id> is carried either way, its answer having no other watcher. A floor lives for a
source of the stored set alone and advances at every wait that watches it; the floor of a source that left the set is
dropped at the next write, and a source that comes back starts at the wait's start: what came in the gap is not replayed.
A closed ask leaves the stored wait: an answered one is carried by the one call that shows its closed note, then stored no more, and a
later reply in its thread reaches the asker as the session floor's (replies:, chat:), never as a CLARIFIED of the question.
The header says which session thread is on record for the session (`# session thread:`), or that none is.

RECEIVED on a thread source (slack:<channel>:<ts>, or its :conversation form)

also names the newest message it just printed:

    WAIT-LAST-TS: <ts>

Pass that ts back as the next call's --wait-since-utime to keep reading
forward without re-parsing the body for it. Absent on a bare conversation or
file source: neither prints one message per line, so neither has a single
ts this line could name.

SOURCE ADAPTERS -- the extension point.

A source is named `<kind>:<target>`. The kind selects a probe function by
name, `AgentsWaitProbe` + the kind with its first letter uppercased, and
$agentsWaitSourceKinds lists the kinds this build carries. Adding an input
source -- an IM bridge, a portal interaction feed, anything later -- is one
new function plus one word in that list. Nothing else in this operation, in
the Wait harness tool, or in the harness self-check knows a source kind.

The adapter contract is deliberately narrow:

    AgentsWaitProbe<Kind> <team-member> <target> <since-epoch> <render-file> <addressee>
        rc 0 -- <render-file> now holds this source's current state for
                <target>. An empty rendering is a legitimate state.
        rc 2 -- the probe could not run. <render-file> is not a rendering
                and is not compared against anything.
~~~

- Above `AgentsWaitActivityIdle{ ## the sources of the wait, as they stand after the floor is added`

~~~text
A WAIT ON ITS FLOOR ALONE IS IDLE (S27.4). The harness marks a Wait call `tool Wait`, which the registry reads as `waiting`. Where every source of
the wait is the floor (replies, chat, the sources its routine's `wait-sources:` names, the scans and the session's own threads), the run is idle:
the mark is rewritten, in the round it holds, as `idle`, which the registry reads as `idling`. A mark that is not
`tool Wait`, and a run with no mark (a native client's), is left alone. The harness writes `thinking` again when the run's next round begins.
~~~

- Above `local waitKeepList waitKeepAt waitKeepCount=0 storeIndex=0 storeAsk="" storeSource`

~~~text
WHAT IS STORED IS WHAT IS STILL OPEN. A closed ask leaves the stored wait (): its record is closed, so

nothing it watches can still answer it. The one call that shows its closed note carries it (AgentsWaitProbeAsk), and this write
is that call's own, so it is stored no more. A kept source keeps its base and floor files at the place it takes in the STORED
list, which is the place the next call reads them by, so the place it had in this call's round is kept beside it (waitKeepAt).
~~~

#### `AgentsTools.MemberWaitRun.include`

- Above `local waitDir waitDirWhy="" agentsWaitLost=""`

~~~text
mktemp, never `$$`: this operation is a shell function inside a long-lived
process, so every call in that process shares one PID. Two concurrent waits
by one member then share a directory, and the first to finish removes the
other's state mid-poll -- which surfaces as a missing base file, not as the
collision it is. Coworking makes concurrent waits the normal case.
~~~

- Above `local waitFloorOf= waitFloorNew= waitFloorsUsed="" floorIndex=0 floorStored floorStoredIndex floorStoredSource`

~~~text
One floor per source. LOSSLESS: a stored floor is never dropped. Without an explicit
since it is the floor; with one, a plain question thread takes the since (its own
question is the root an answer must follow), and any other Slack source takes the
OLDER of the two, so a since newer than the stored floor -- the ts of a reply the
caller posted after the last wait returned -- cannot skip what landed in between.
With neither, a :conversation thread starts at the session's own last post in

that thread, else at the spawn's launch, and every other source at the wait's start.
Every Slack source's baseline is empty: its rendering holds only what is after its
floor, so whatever is there is new, including a post made before the first read.
A continued wait, and a default one over a source the stored wait already had,
also start a non-Slack source from its stored baseline.
~~~

- Above `if [ "$roundKind" = "scan" ] && { [ "$waitOutcome" = "RECEIVED" ] || { [ -n "$waitDeadline" ] && [ "$roundNow" -lt "$waitDeadline" ] && [ $((waitStart + SECONDS - waitSecs0)) -ge "$waitDeadline" ]; }; }; then`

~~~text
A ROUND READS EVERY SOURCE IT HOLDS (). An arrival already in hand is returned once the round has

read the rest of them, and a probe that cannot finish inside the bound is handed to the task wrapper as it always is
(roundProbeTimeout). A source the round could not read -- a probe that failed, or a scan not begun -- shows in WAIT-NEVER-READ.
A scan takes minutes, so one that has not begun is not begun once something has arrived in this round (the arrival wakes
the caller, and the scan is read at the next wait, its report being compared with the one last given), nor once the
bound has passed in it. It then shows in WAIT-NEVER-READ.
~~~

- Above `waitNap="$waitPoll"`

~~~text
THE NAP IS THE TICK. A local source was read this round and is read again in a second; a costly one
waits for its own slow gap, which the round gate above holds it to, so no read of the team's Slack
budget is made more often than before. A caller's own interval (waitBackoff false) is the nap, as it
always was.
THE NAP STARTS NO PROCESS (S12.7). It is `read -t` on a fifo the wait holds both ends of, descriptor 6,
and not a `sleep`: a sleep a tick is a fork a tick, and an idle run waits for hours. Measured on this
estate, one file source, 15 further poll rounds: 1.00 processes a round before, 0.00 after; the whole
21-second call spent 0.51 s of CPU before and 0.35 s after. The fifo is made in the wait's own folder
and the descriptor is closed before the result is written. A wait that cannot make the fifo falls back
to `sleep`, so a read-only temp folder costs the old one fork a round and nothing more. The read
returns 1 when it waited out its time, as `sleep` returns 0: the guard `|| :` carries that, or `set -e`

ends the wait at its first quiet second. A read of 300 seconds is woken by TERM as promptly as a sleep
is (measured on bash 3.2.57), so a wait is still ended the way it was.
~~~

#### `AgentsTools.MemberWaitSources.include`

- Above `if [ -z "$waitSources" ]; then`

~~~text
Defaults. A caller inside a coworking session defaults to that session's
own thread, any post but its own -- the common "tell me when this session
moves" case. One shared by every entry point that reaches this operation,
harness and MCP twin alike, since the default lives here and not above it.
Absent a session thread, no team conversation: a session reads one only
where its routine's `wait-sources:` or its call names it.
A NAMED SET IS THE WAIT'S OWN SET (sketch 3.2: "either OWN set / either adding OWN implicit floor to current set"): the sources a
call names replace the defaults, and the floor below is added to them whatever is named. The defaults stand only where nothing is.
~~~

- Above `if [ "$waitMode" = "default" ] && [ -n "$waitStoredSources" ]; then`

~~~text
An asked question's wait item (ask:<pending-id>) is carried while its record is OPEN, a named set included: its answer has no
other watcher. A CLOSED one leaves the stored wait at the next write (AgentsWaitStateStore), which is the write of the one call
that shows its closed note (). A later reply in that thread reaches the asker as the session floor's,

replies: or chat:, never as a CLARIFIED of the question.
~~~

## 16. Team data, board and inbox

- **A session in a just-agents workspace files team data with `MMDAPP` at its team rig.** The gate
  (`AgentsTools.TeamDataGate.include`) asks the mode of the workspace the call runs in, while the store is
  the one `MDAT_DATA_ROOT` names: run the item operation with `MMDAPP` at the team rig, and unset
  `MDAT_DATA_ROOT` so the rig's `TEAM_DATA_DIRECTORY` is resolved.
- **`--get-inbox-item` is given the item alone, and its own name before it is dropped.** The front door inserts the calling member and drops a name the caller spelled first only where it is that same member. Any other name stays the first positional and is read as the item, which the bare-name gate refuses. Reading another member's inbox takes `--team-member <member>` ahead of the item. Every flag comes after the item: a flag in the item's place is refused as a name.
- **Every tooling writer commits** the paths it wrote through `AgentsToolsTeamDataCommitPaths`
  (`AgentsTools.TeamDataCommit.include`). A close point (spawn close, main-loop iteration)
  pushes through `AgentsToolsTeamDataPushIfAhead` under the `team-data-push` lock: fetch,
  `merge-base --is-ancestor`, merge with `pull.rebase=false`, read back. `AgentsToolsTeamDataDirtyWarning`
  states an uncommitted or ahead store. The store is cloned at dispatch once per process tree
  (`MDAT_TEAM_DATA_CLONE_TRIED`), never into a nested repository.
- **`AgentsToolsItemUpsert`: the commit gate is `.git`, the push gate is `TEAM_DATA_GIT_REMOTE`.** No repo:
  write. Repo, no remote: write and commit. Both: write, commit, push, resync, read back. `--no-push` has
  its own message. Without a remote a lock is local and unverified.
- **`--intern-op-board-upsert-move-edit` is the one board move primitive.** It commits both ends (gated on
  `.git`, never pushing); an untracked source is left out of the pathspec. Subject
  `* board-upsert-move-edit: <item> <from> -> <to>, <context>`. A move deletes the old copy; it never
  writes to `trash/`. It accepts `review` as a state.
- **Every logical move stamps its target state's date field** in that primitive: `processed` →
  `processed-at`, `running` → `started-at`. Suppressed when the caller names the field in any `--header:` op (`:remove:`
  too). Also suppressed on a same-state edit, when there is no complete
  frontmatter, and for `processed-at` when already present. `--create` stamps. Presence is checked with
  `AgentsBoardItemFrontmatterFieldProbe.awk`, never a match anywhere in the body.
- **Creation headers are the tooling's.** Board create and inbox create fill `type`, `date`, `from` (and `owner` for
  inbox) as `default` header ops. These are set only when neither the body nor
  a `--header:` names them. Updates are never stamped. The name is the caller's; `AgentsToolsItemNameShapeCheck` only warns.
- **`--recheck-in <minutes>[±<jitter>]`** on board ops is resolved once in the primitive into a UTC
  `recheck-date`, by `AgentsToolsRecheckDate` (`AgentsTools.RecheckDate.include`). Do not inline the
  arithmetic.
- **List-shaped headers** (`blocks`, `blocked-by`, `supersedes`, `superseded-by`, `spawns`, `spawned-by`)
  are `a, b, c`, no brackets (`AgentsBoardItemHeaderOpsApply.awk`). There is no `references` field.
  `participants`/`restart-session` are space-separated, a separate convention.
- **`--move-to-blocked` and `--grooming-to-blocked` stamp `execution-receipt: blocked:<ts>`**
  unless the caller supplies one; the check is a scan of that call's passthrough, in each arm. This
  header is written by several paths and is not yet in the armed file's header list.
- **A state move belongs to the routine that makes it.** `--grooming-to-parked`,
  `--advance-to-parked`, `--move-to-parked` stay separate stubs; each stamps its own
  provenance. Grooming stamps `owner`, `groomed-at`, `groomed-from`, `track`; a create stamps no
  `groomed-from`. `--grooming-to-backlog` clears `approved-by`/`approved-at`. An approval into pending writes `approved-record`, the checksum of the item's condition and body with its start stamp. The next approval is refused where a run started since and that record is the same, unless `--reason` is given (`AgentsTools.ApprovalRecord.include`). `processed-at`, not
  `groomed-at`, answers how long an item has been processed.
- **`board-review` is entered only by the spawn proxy** (`AgentsToolsSpawnProxyCloseDispatch` create mode
  passes `review`, with `review-by` only from an explicit `--review-by`), and by a dead run's `resume` or
  `fresh` on an item in `processed`, which moves it back to `review` with its reason first. An item's reviewer is its
  `review-by`. Unset, it is its run's `reports-to` (`AgentsToolsItemReviewer`). A reviewer of `none`,
  given or by default, means no review: the item closes straight to `processed`, with `review: none`
  in its Decisions. Entering review, where the reviewer is `human-owner` or `user-<account>`,
  posts that person one review prompt, kind `review`: 👍 accepts, ↩️ returns, ❌
  rejects. A reply starting `accept`, `return` or `reject` does the same. A review settled another way closes the
  open prompt; every other reviewer gets none. A reviewer's accept moves review → processed. A return moves it to running,
  the same session, with comments. A reject moves it to pending, for a fresh
  session. A dead run's own control thread asks its item's `review-by` a decision
  instead, kind `decision`, options `resume`, `fresh`, `close` and `kill`.
  Where no reviewer is set there is no question, and the record is simply
  closed. The answer is carried out by the review's own operations:
  - `resume` and `fresh` by `--intern-op-review-return` (`AgentsReviewRestart`; `fresh` sets
    `MDAT_REVIEW_RESTART_FRESH` to start a new process on purpose, taken out of the environment
    there);
  - `close` by `--intern-op-review-accept`;
  - `kill` by `--manager-session-kill`.
  Nothing is started while a process still runs as the run it would replace.
- **The approval cascade** (`AgentsToolsApprovalCascade`, `AgentsTools.ApprovalCascade.include`) fires
  when an `approval-*` arrives in `board-processed` carrying `approved-by` and `approved-at`. Each `blocks`
  item takes those values as `default` ops; a stamped `board-blocked` item whose every `blocked-by` is
  processed, archived or retained moves to pending. Bad entries are reported and skipped; never fatal;
  idempotent. Paths join the approval's commit.
- **`--intern-op-board-trash`** is the one implementation behind
  `--librarian-inbox-item-trash` and `--trash-inbox-item` (wrappers pass `--context`). Subject
  `- <invoked op>, <member>`. Without `.git` it creates `trash/`, tests `[ -e ]` before `mv`, and
  `touch`es the item so its trash clock starts now. With `.git` it deletes and commits.
- **`--intern-team-data-final-gc-deletion`** retention is keyed on document type (`warning-*`,
  `reflection-*`: 1 day; others 7), the same in each inbox's `processed/`, `board/processed/` and
  `trash/`.
  - In an inbox only `processed/` is collected, and `incoming/` never, whatever it holds. An item of
    `processed/` with `processed-at` is clocked by that stamp; a bad stamp keeps the item with a warning.
    One with no stamp is clocked as elsewhere, below.
  - Elsewhere the clock is the latest commit for the path, else mtime (a checkout resets mtime). One
    `git log --name-only` per directory, never per item.
  - `trash/` is collected at once when `TEAM_DATA_GIT_REMOTE` is set; otherwise it follows the table.
    An absent `trash/` is not reported.
  - Ask git what the index holds and what HEAD holds before `rm`; an item staged but never committed must
    not reach the commit pathspec.
  - Diversions: `archive: true` → `board/archived/` first; else an item named by a live item's
    `blocked-by`/`spawned-by` → `board/retained/`. Live is backlog, pending, running, blocked, parked,
    archived. Markers are read only when an item is due, bounded to frontmatter, in shell. Diversions are
    board items only, go through the move primitive (which commits), and create their state directory.
  - `rc` is 2 when nothing was deleted (a divert-only pass included), 0 otherwise; a diversion sentence is
    added. The `.git`-gated commit with message `- team-data-final-gc-deletion` is required by the
    specification; do not remove it.
  - A deleted processed or trashed item takes its spawn sandbox folders
    (`spawn-id`, `spawns`/`spawned-by`). It keeps them when a record is still
    `spawn-started`, has no status, or another item links the folder. Unlinked
    sandboxes are never removed; synced copies may return.
- **`--intern-team-data-reflection-sweep <member> [--days N]`** is the safety net
  for reflections nobody handled, tooling retention like the final GC. It acts
  on every inbox under the caller's name, and moves only reflections. A
  `reflection-*.md` in an inbox's `incoming/` dated more than 35 days ago (by
  default) is moved to that inbox's `processed/` as discarded. It is appended
  at the end of its frontmatter exactly as the mark op appends
  (`processed-at`, `disposition: discarded`, `discarded-by:
  reflection-sweep-<N>d`). The final GC takes it a day later. The date is the `date:` header's, else the NAME's (`reflection-<YYYYMMDD>T<HHMM>Z-…` or the old `reflection-<YYYY-MM-DD>-…`). A file with neither is given the day of the sweep, and kept. The stamp is `<YYYY-MM-DD> 00:00 +0000` UTC, the same all day, so two rigs sweeping one shared store write the same bytes. One commit for the run; `rc` 2 when nothing was swept.
- **Retention is run by the main loop**, at most once an hour. The clock is
  `AgentsToolsRetentionRun`, `AgentsTools.Retention.include`, the time of the
  last run in `.local/agents/retention.stamp`, written before the run.
  `MDAT_RETENTION_INTERVAL` seconds overrides the hour. The sweep runs first,
  then the final GC. Each
  step is tried whatever the other did; a failure is a line, never fatal. The GC is otherwise run only at
  the close of a routine lock and from the console menu.
- **`--upsert-inbox-inquiry … --from-reflection <reflection-file>`** is a
  reflection's exit at filing. The reflection of the filing member's own
  `incoming/` is checked before anything is written. It is marked processed
  after the inquiry is written, in the same call (`disposition:
  filed-as-inquiry`, `filed-as: <inquiry>`). A name that is no reflection there, or is another member's, refuses the call whole.
- **Every delivered inbox block closes with the inbox instruction** (`AgentsToolsInboxInstruction`,
  `AgentsTools.InboxPlace.include`): what the reading run does with each unprocessed item. Its places are
  the input scan's own inbox sections, the acting member's alone (a widened read-only inbox carries none,
  its items being nobody else's to mark), and the `Wait` result's `# arrived on: inbox:<member>` block,
  printed by `AgentsWaitArrivalsOrder.awk` from `-v inboxLine`. The wording is `magic-librarian`'s: it
  changes in that one function and nowhere else.
- **The GC and the trash op are separate mechanisms**: one deletes on a clock, the other relocates one
  named item.
- **Inbox items live in `incoming/` and `processed/`** (`AgentsTools.InboxPlace.include`, the one answer to
  where an item is: `AgentsToolsInboxDir`, `-DirFor`, `-Folders`, `-ItemFind`, `-ItemProcessed`, `-NotePath`).
  An inbox is two folders, and an item's `processed-at` stamp decides its folder: no stamp, `incoming/`; the
  stamp, `processed/`. The stamp stays the GC clock. Every store is split since F4.3's one-time move: no inbox is read or written
  at its root. A folder that is not there yet is made by the first write into
  it, git keeping no empty folder. Readers never see the folders. An operation names an item, never its folder,
  and sees `incoming/` alone unless it is given `--include-processed`. The
  trash takes `--exclude-incoming` instead, for a processed item only. The input scan lists `incoming/`, and the processed items only in its wider
  inbox breadth. `Wait` lists `incoming/` alone. An item in `processed/` wakes
  nothing. Marking an item handled, which moves it out of `incoming/`, is the
  waiting member's own act and never an arrival. A standing note, a routine's state and lock among them, carries no
  stamp and lives in `incoming/`.
  `--intern-op-inbox-to-processed` finds the item in `incoming/` (in
  `processed/` too with `--include-processed`), and stamps `processed-at` as a
  `default` op. It writes it in `processed/` through a sibling dotfile and a
  rename. Only then does it take the item out of `incoming/`, so it is never
  in neither. It commits alone.
- **Published documents** (`--intern-artifact-publish`, `AgentsTools.InternArtifact.include`):
  - The type table is `AgentsToolsArtifactTypes`, one `<code> TAB <name>` row per
    numbered type. A kind matching a code or name (any case) is numbered.
    Anything else is free text with no number.
  - The team place is Confluence when `CONFLUENCE_SPACE` is set, else Google. A
    Confluence key reads the caller's own scope first, one member such as a
    `client-*` member beside a Google team. Then `magic-team`, a general team
    key. With no key, Artifact names the human-owner. The caller's own credentials for that place are
    required, and their absence is rc 6 naming the keys. The Google team root is listed, never
    configured: the one folder named `magic-team` the caller sees (none or several is rc 6).
  - One audit item per document, `audit/artifact-<date>-<number or title slug>.md`, its frontmatter
    number, kind, title, url, member, session, date and state (`reserved`, then `published`).
  - The number is the highest `number:` there plus one, `%03d` (four digits after
    999). It is secured before anything is published
    (`AgentsToolsArtifactClaim`). The reserved record is committed and pushed,
    under the `team-data-push` lock, which orders writers sharing one
    checkout.
    The push is the race between hosts. A host rejected because origin moved drops
    its own commit, resyncs with `cloneSync --no-push` and claims the next
    number, up to five times. An unreachable origin secures nothing and
    publishes nothing. The record is completed after the publish, or
    deleted when nothing was published, then pushed with `AgentsToolsTeamDataPushIfAhead`.
- **Vault and audit reads**: `--get-vault-item` and `--get-audit-item` check the caller;
  `--intern-op-vault-item-read` and `--intern-op-audit-item-read` (`AgentsTools.InternOpVaultAudit.include`)
  resolve and read, so a new back end changes only there. The writes are `--upsert-vault-item` and the
  typed `--upsert-vault-<kind>` ops (`--intern-op-vault-item-write`, the same include), whole or by patch.
  A vault item is a file with an extension, since the vault holds many kinds of file: a name given with
  none is the Markdown document of that name, `.md`, on the read and on every write
  (inline at each reader, in `AgentsTools.InternOpVaultAudit.include`).

## 17. Routines: locks, scans, day rhythm

- **A routine locks its own fixed note**, named in its `routine-lock-document:` (`inbox:<member>:<note>.md`,
  a comma-separated list where it runs another routine inline), never by caller argument. The spawner takes it while it starts the routine, or the start fails
  (`AgentsToolsRoutineLockAcquire`, `AgentsTools.RoutineLock.include`), before
  the input scan. It gives it back once the last run of the session has ended
  (`AgentsToolsRoutineLockRelease`, called where a run's record closes). A
  receipt goes in the document first. A participant never locks or unlocks. A lock reads as held for 120 minutes
  (`AgentsToolsRoutineLockMinutes`) without a state write. The four standing notes of
  advance, daily, grooming and retro must exist; any other locking document is made by the
  routine's first start. An inline run (`--routine-run-inline`) takes no lock.
- **`--update-routine-state` (ThisSession) is the one write of a locked document**
  (`AgentsToolsRoutineSessionStateUpdate`, `AgentsToolsRoutineStateWrite`).
  Any participant of the locked session calls it, with no routine name or path
  (`--document <note>` only where the session locked several). The lock-owned fields (`type`, `from`, `date`, `owner`, `state`,
  `recheck-date`, `session-id`) stay as the document has them, whatever the
  content says. So a caller cannot pin the lock open or give it back. While
  `state` is `<routine>-running`, each write refreshes `recheck-date`. Each is committed, and
  pushed where a remote is set, before it returns.
- **A whole-record state write carries only the headers its body names.** `--update-routine-state
  --from-file <body>` rebuilds the frontmatter from the seven lock-owned fields plus the body's own
  non-lock headers (`AgentsToolsRoutineStateWrite`). A header the body leaves out is gone, silently,
  `phase` and `last-round` included. Copy the stored header block into any body you send, and use
  `--header:upsert:<name>:<value>` alone for a header change, since `--from-file` and `--header:` are
  refused together.
- **`--magic-<routine>-close-state-and-unlock`** writes closing content, finished state and unlock in one
  `AgentsToolsItemUpsert` call. Unlock order: GC, lock write, one push, resync. No routine calls it any more: the spawner's unlock does, for the five standing
  notes (`AgentsToolsRoutineLockOwnWord`), so what it does under the lock
  still happens. Any other locking document is closed by the spawner with a
  `last-receipt` and `<routine>-finished`.
- **Advance lock paths** run `myx.common git/cloneSync --no-push` when a remote is set, for every lock the
  spawner takes. Acquire runs: state check, resync, state check, head comparison against
  `FETCH_HEAD:<path>` (never `origin/<branch>`), then write. Then a fetch that
  must read this session in the published note (`LOCK_NOT_PUBLISHED`). `LOCK_CONFLICT` (merge, marker, local edit), `LOCK_STALE` (local commit is not
  head), `LOCK_UNCHECKABLE` (could not answer, or no named branch) all refuse. A push or resync failure at
  unlock warns and still closes.
- **The state note and its lock share one note.** The coordinator's state note (the file name keeps "heartbeat-state-and-lock";
  it holds the standing directives, F7.9) is taken with
  `--state-note-lock-acquire`. It is written through
  `--intern-op-state-note-upsert`, which takes a whole-record body and splices
  in seven lock-owned fields read from the target. Those seven (`type`,
  `from`, `date`, `owner`, `state`, `recheck-date`, `session-id`) are excluded
  from the caller's body. While the state is `heartbeat-running` (the stored value of a held lock) each write refreshes `recheck-date` to now + 15 min. No routine locks this note: only the directive writes of the coordinator's surface and the test report write it. So the read-then-write gap races only itself.
- **`last-close-date`** is stamped by the grooming and daily closes. Dates are local (the workday is the
  human-owner's); lock dates stay UTC; never compare the two. The test report (`--send-report`, by hand or from a console, never scheduled)
  is built from the board's counts and active items (`AgentsToolsBoardCounts`,
  `AgentsToolsBoardActiveItems`). Those list item names only.
- **No input scan is an agent's call.** A scan is the operation `--intern-op-<scan>-input-scan`, named by a routine's
  repeatable `input-scan-def: <scan> [--option value ...]` line (`none` alone

  for no scan). The spawner runs it at start, after the lock, in the order
  written, for the member of the start. The results are saved to
  `input/<spawn-id>/input-scan.md`, in the run's own input folder, and named in the brief. One parser reads the
  line for the validator and the spawner (`AgentsToolsInputScanDefWords`, `AgentsTools.InputScanDef.include`;
  `AgentsToolsInputScanNames` is the list of scans). A value that exists only at session time is a macro: `{{<option-name>}}` over
  the five names of the common option set. It is written only where the
  operation cannot take it from its context. The `--magic-*-input-scan` and `--member-*-input-scan` wrappers are deleted,
  no alias left. A caller wanting another shape calls `--intern-op-session-context-scan`.
- **`--intern-op-morning-review-input-scan`** reads board headers only
  (`AgentsMorningReviewStateShape.awk`), capped per section, cut off at
  `last_reviewed_ts` of the routine's locked state, advanced only at close.
  The scan prints the `--update-routine-state
  --header:upsert:last_reviewed_ts:<next>` that does it.
- **`--intern-op-sweep-input-scan`** sweeps the team and each `client-*` concurrently and prints the team first.
  `lib/parallel` runs in a nested subshell because it installs an `EXIT` trap. This is safe because
  `--intern-op-slack-call` waits out rate limits (`ratelimited`/429, `Retry-After`, up to 5 attempts,
  `AgentsToolsSlackRateLimitWait`).
- **`--intern-op-doc-comments-input-scan`** lists the page comments still open, one row a comment: `PAGE_ID`,
  `COMMENT_ID`, `AUTHOR`, `CREATED`. The pages are the `--page-id` values of the definition line, else the workspace
  setting `CONFLUENCE_PAGE_CHECK_PAGES`, the one `--confluence-page-check` checks: a page id belongs to the estate
  that sets it, so a second install names its own. Each page is read through `--confluence-comment-read --inline`,
  never a second reader, and a row is `open` on its `RESOLUTION_STATUS`. A reply carries no status, so it is no row
  of its own. A page set naming no page is rc 6, never an empty scan. A page that cannot be read is a
  `**NOTE:** partial` line and rc 2, and the other pages' rows still print. Read-only.
- **`--intern-op-routine-lock-take advance` closes dead spawns** after a successful take, and only then, as
  housekeeping the tooling does itself. Its lines go to the daemon line and the caller's event-track
  thread (`AgentsToolsHousekeepingReport`), none to its output. Dead on this
  host: no live process, no open ask, nothing changed under its sandbox or `sessions/<id>/` for 15 min.
  Elsewhere: no open ask and nothing changed for 24 h. It then starts the control thread of each session that is not finished and has
  none alive. It prints one housekeeping line when it started any, and a
  failure as one warning on the daemon line. A dead spawn's created dispatch item moves running
  → review. A review item whose `review-by` session has ended gets `review-by: magic-coordinator`.
  The board sections of the coordinator's work-duty scan
  (`--intern-op-work-duty-input-scan`, which the work-duty, the advance
  routine's manual start and the daily declare) are a pure read. They change
  nothing, post nothing, and never accept an item. The advance scan (`--intern-op-advance-input-scan`) is retired.
- **A work-duty is one session with one thread (S4.6).** The schedule starts a member's duty again after a cache-keep, on demand or on a tag
  (`AgentsToolsScheduleSpawn`, key `work-duty.<member>`). The first start keeps its session id in `schedule/duty-session/<member>`, and every
  later start brings the member into that session with `--spawn-session --join-session <session-id>`. The duty's session thread is in the owner's
  conversation, opened by its own start post, and its tooling thread stays in event-track (S23.4). The
  thread says once that the member joined, not at each start. A join the proxy refuses ("refusing to
  join") drops the kept id, and the next start opens a session again. `AgentsWorkDutySingleThreadCheck` holds it.
  The kept id ends with worktime: out of its flags, with no duty running, the member's id goes, and its next worktime opens a session.
  A duty is also never ended to be started again. The schedule no longer
  restarts an ended duty to keep its cache warm. The cache is kept inside the
  running session by the keepalive of `--idle-wait`. And a work-duty's
  plain-text reply no longer ends a harness run. The harness makes the
  idle-wait itself, and asks the model again. Only a dismissal ends it. `AgentsHarnessDutyNoQuitCheck` and `AgentsDutyCacheKeepCheck` hold it.
  After each working loop the duty's wait returns the conversation to the held checkpoint, also when the run bounds its waits (sketch 7.3).
  The spawn proxy keeps one duty per member: the session id is recorded under `work-duty-session-<member>`'s lock, and a start racing another's is refused.
  An executor of any routine (a member spawned or joined into a session) is not
  dismissed unless it is the last one running (sketch 5.3). Its plain reply
  makes the idle-wait while another run of its session is going
  (`AgentsHarnessOthersRunning`), and the quiet round asks again.
  The Member+ layer of a work-duty (sketch 8: "`Memeber+ layer` - `-extended`
  (for work-duty sessions) - more preloaded member static skill/knowledge") is
  real. It is built from the skillset's existing text. The member's
  `reference/*.md` are taken in the order of their names, merged by
  `--intern-merge-md-files` with `--section-limit 3` (a file reference for
  what lies deeper). It sits right after the member's armed content and before
  the session layer (`AgentsHarnessMemberPlusText`). A routine asks for it with `cache-prefix: extended`, the sibling of `armed`
  (the default) and `routine`. Both work-duty routines declare it, and the
  harness reads the key and no file name. The dispatch then carries the routine alone, and the member's reference
  has one copy. The Team+ layer is as it was (the optional file `magic-team/magic-team.armed-extended.md`, empty).
- **The floor after a compaction.** Our harness keeps its layers. The team layer is the system message of every
  request. A summarise-and-restart builds the first message again
  (`AgentsWireInitMessages`) with the member layer, the prefetch and the task,
  the summary after them. A restart comes near the service's real window: the threshold is the window
  less the output limit (`AgentsUniversalHarness.sh`). A threshold under half
  the window is warned of. A native client's compaction
  replaces the history with a summary, so the floor a spawned member loaded may be gone. `sh-lib/client-hooks/floor-after-compact.sh` tells it to load the floor again:
  - Claude Code: a SessionStart hook with the matcher `compact` prints a pointer
    on stdout. It is a native record of the client tool policy, installed with
    the others.
- **A member's own incoming is cached locally and refilled on a call when stale (T2)**: personal mail, tags and mentions, DMs, and the session chat, each by its own TTL of the one table (`AgentsTools.SourceTtl.include`). There is no proactive pull where no main loop runs: the one background thread (`AgentsTools.CollectThread.include`) is wanted by the main loop or a scan. `--intern-op-member-incoming-sync <team-member>` refills the member's mailbox and Trello now, force-reads its tags, DMs and session chat, and prints one line a source (`AgentsTools.Incoming.include`). The spawner runs the sync's `start` scope before its input scans: the personal mail alone. Each source keeps its own pointer per session and per member.
- **`--routine-run-inline <routine>` is a routine run in the calling session**
  (ThisSession, `AgentsTools.RoutineRunInline.include`). It hands back the
  routine's Steps, without its frontmatter and Maintainer Notes. The Opening
  steps, Closure steps, local rules and tooling of `magic-team.inline.routine`
  are mixed in, in place of those of its kind's. It takes no lock. The routine's own `input-scan-def:` scans run now, by the runner the spawner
  uses, for the calling member. They are saved to
  `input/input-scan.<routine>.md` of the caller's sandbox, named in a line
  ahead of the steps; from no sandbox the result follows the steps. A scan
  that fails stops nothing, and the file says so. A call from no member's
  session for a routine that declares a scan is refused.
- **A routine's keys are read by the tooling, and `magic-team/contracts/routine.contract.format.md` is the one list of
  them.** The validator is `--intern-doc-validate routine`, which `DistroAgentsTesting.fn.sh
  --skillset-validate-routine` stubs. `requires-session-kind:` (mandatory, no default) names a kind of the list the
  tooling owns. With it the routine inherits from the kind's routine: one
  level, and never a chain. The kind's Opening steps come first, then the
  routine's own. The routine's Closure steps come first, then the kind's. The
  kind's local rules and tooling block apply. Any key the routine leaves out
  (`AgentsToolsSpawnRoutineMixText`, `AgentsRoutineMix.awk`).
  `skips-inherited:` names the kind's steps that do not run; prose in the local rules stands in for none
  of it. `tracking-item:`, `operations:` and `start-context:` are decided by one
  evaluator, `AgentsTools.RoutineRequirements.include`, at three sites (save,
  spawn, start) and in the order validate, automate, help, reject. A key left
  out means any, and `operations:` is reported, never enforced.
  `review-by:` is `inherit` (the review follows the run's `reports-to`), `none` or a reviewer.
  `runs-at:` and `runs-after:` are the autorun keys, checked on save and read by nothing yet.

### `--intern-op-session-context-scan` (no help; essentials)

The document format is `sh-lib/templates/session-context.document.format.md`. The flags are parsed in the
op's own option arm.

- **Call shape**: `<team-member> (--all-types|--type-prefix:<v>...)`, then section flags. `--do-*` requests a
  section, `--no-*` declines it (no heading at all), neither prints the heading with
  `**NOTE:** not requested`. A wrapper passes both halves. A breadth pair (`-active|-all`) is exclusive;
  `--do-x` with `--no-x` is refused. Exit: 0 all sources scanned (or none), 3 some, 4 none, 1 failed.
- **A wrapper passes its own cut-off.** With none, IM falls back to a recent window. `--comms-since-utime 0`
  means "trim nothing"; history is read unpaginated, one page deep. The value used is stated in each
  section's `instrument:` line.
- **`--do-board-related-*` owns the state set and owner filter.** A `--state` list beside it must
  byte-match, order included. A different `--filter-owner` beside it is refused.
- **Relatedness is `owner:` only.** `participants:` and `restart-session:` are not matched, and the empty
  NOTE says so. Free-text `status:` is never parsed; `-active`/`-all` reads only tool-stamped markers.
- **An unconfigured comms source is not a failed source**; the scan reads that scope's keys first, and
  the section names the unset keys.
- **Every section carries a `scope:` line**; the board one whenever it has content. An empty section's
  NOTE has a denominator and a filter.
- **Inbox**: four sections (inquiry, reflections, notes, other), the last catching every other prefix.
  Capped at 64, NEWEST kept in full and shown oldest first by mtime; the board is never capped. The
  older items are one `older: inbox/<name>` line each, the next 64 by name, then one
  `older: (+N more, not listed)` line. Reflections are capped at the newest 5, each cut at 1024 bytes,
  and the older ones are a count in the `truncated` NOTE, no names. Each block carries the whole item
  framed by `body-lines: <N>` (always the last key), because bodies may contain `## ` lines. One awk
  per section (`AgentsInboxItemBlockPrint.awk`, `RS="\004"`). Per-item byte cap 8192 marks
  `body-truncated:` inside its framing, cutting whole lines. A fence-less item is all body.
- **A marked item's bytes and mtime are the mark's**: the rewrite sets mtime and ends with one newline.
- **`--item-include-inbox`** extends named-item lookup to the acting member's own inbox only. A named
  item is included once, exempt from the cap; a missing one gets its own line. It applies to the display
  call only, never to a discovery phase, whose line-anchored harvesters would read body text as headers.
- **Email** blocks are rendered by `AgentsSessionContextEmailItem.py` (headers only, no body; RFC2047
  decoding needs Python). The sweep fetch is one IMAP session (`AgentsImapSweepFetch.py`,
  `BODY.PEEK[]`, nothing marked seen).
- **Slack reads**: a roster widened to channels keeps only channels the identity
  is in (`is_member`). A thread whose `latest_reply` is at or before the
  cut-off is not read, but still counted. The IM section shows at most 128
  conversations, and reads threads newest first, stopping below the cap with a
  `**NOTE:** capped` line. Each `## slack-message` block carries `author:` and `addressees:`, parsed from
  the team send header only when it is the text's first line.
- **Rejection messages name what was actually wrong** (`--intern-op-client-sweep-input-scan` and
  `--client-sweep-config-check` are client-only).

## 18. Slack

- **Target grammar has one resolver** (`DistroAgentsToolsResolveTarget`). A bare conversation id (≥ 9
  chars, uppercase letters and digits, first a letter) posts at top level. Its arm comes after `*:*`, so
  the two grammars are disjoint. The id is never trimmed or repaired. An addressee word is read as a Slack id only by that whole shape. A word that
  is neither a known member name nor one fails the send with one plain line,
  never a guess.
- **The root-native printback kind is a channel-id, `printback:<session>`** (F2.2). A send operation takes it ahead of any Slack grammar, so nothing of Slack
  stands behind it. The message is printed to the operation's own output, and
  that output is its external copy. It is recorded in that session's one chat
  file, with the channel-id as the block's conversation and `printback` as its
  origin. No Slack
  call, no thread, no send log and no outbox. A member reads it through `Wait`'s `chat:<session>` source, like every block
  of the session (a DISMISSED addressed to it dismisses through it). A served
  call prints the new block beside its result. The driver is
  `sh-lib/comms/AgentsTools.CommsPrintback.include`; the kind is a service of the channel-id abstraction
  (`AgentsToolsCommsChannelDrivers`), so a project may declare a channel on it.
- **Six built-in aliases name a place without a channel id**: `session-current`, `session-parent`,
  `magic-team`, `human-owner`, `event-track`, `event-alert`. Send, read, react, edit, delete, file-share,
  the four ask tools, the five posting tools and `Wait` sources all take any of them. `<alias>:<ts>` names the message with that ts in the conversation the alias
  names. A send or an ask to it is a reply in that message's thread. An alias naming nowhere, or a conversation alias with no setting, fails with one
  plain line. Refused where it cannot make sense. A search needs one thread or one message.
  A react, edit or delete needs more than a bare conversation alias. An ask to
  `event-track` or `event-alert` needs `address_to`.
- **A `client:` marker resolves on the other organisation's side.** The resolver strips it, and resolves the rest by the same grammar. It keeps
  the marker on the result's `CHANNEL=`, so whatever reads it next stays on
  that side. `client:client:*` is refused, rc 2. The marker on a call no `client-*` member is running is refused, rc 3. It
  names the operation and its `--member-*`/`--client-*` twin in one line
  (`AgentsToolsSlackOneWayLine`). The same holds for a client-side call naming
  one of our own aliases. A `--client-comms-slack-*` operation reaches the other organisation this way:
  send, read, search, react, edit, delete, file-info, file-fetch, file-share,
  profile. `--slack-*` reaches our own team instead, posted as the team bot,
  whichever member is acting. The credential never makes this
  choice: the operation's own prefix and the address do.
- **`session-current` and `session-parent` resolve in the same function**, each
  one thread, with no `:<ts>` of its own. A `:<ts>` suffix on either is
  refused, rc 3, naming itself and that it takes none.
  `session-current` names the session thread of the coworking session the member
  works in (`AgentsToolsSessionCurrentThreadFind`). `session-parent` names the
  thread of the session the run reports to, by the route
  (`AgentsToolsSessionParentThreadFind`), and also resolves a parent session
  id. A name that resolves to no recorded `<channel>:<ts>` is refused the same way,
  rc 3. It names why in one line, and that `<channel>:<ts>` is the way around
  it. On success both print `CHANNEL=` and `THREAD_TS=`;
  `session-parent` adds a third line, `PARENT_SESSION_ID=`, when it has one.
- **A session's channel kind is its record's to say (F2.3, F3.1).** A root-harness session minted by `RootSession` records its kind at mint, from
  this workspace's `ROOT_HARNESS_VERBOSITY`, in
  `sessions/<session>/root-session.kind` beside the token. The kind is `none`,
  `track` or `full`. It is one line, set by
  `AgentsTools.RootHarnessKind.include`: `--manager-config-set
  ROOT_HARNESS_VERBOSITY <value>`, a magic-team setting of the workspace shown
  by the digest. `none` applies where nothing sets it. A value that names no
  kind is read as `none`. The kind is a channel, never a level, and it is read once, at mint;
  adopting a session never rewrites it.
  - `none`: the session's external side is the root-native printback channel,
    `printback:<session>`, with no thread and no Slack call. Both session
    addresses resolve to it (`AgentsToolsCommsPrintbackSessionInUse`):
    `CHANNEL=printback:<session>` with an empty `THREAD_TS=`, and no `:<ts>`
    taken.
  - `track`: the external side is the session's tooling thread, the event-track thread every tracking
    post already goes to (`sessions/<session>/event-track.thread`). No session thread is opened, and no session root post is made. Both session
    addresses resolve to that thread (`AgentsToolsCommsPrintbackTrackThread`),
    so the copy of a message the session sends is posted there. That copy is a
    helper's handback, or the root's DISMISSED, and its one chat file still
    records it. A tracking thread is never a session thread; here it is the session's external channel.
  - `full`: a session thread in the team channel, opened as for any session that brings a member in.
  - A session with no kind record, one minted before this feature, is inferred by
    F2.3's mark. The token in its folder and no session thread on record is
    the printback kind. An explicit kind always
    decides over that inference, in either direction.
  - The dispatch handed to a helper states the kind and the channel it is named by in its
    `## Your session thread` section (`--intern-op-agent-spawn-proxy`). A message that names no address goes on the session's own channel, by the same
    kind. `none` prints and records it on `printback:<session>`. `track` posts
    it into the tooling thread and records it. `full` posts it into the
    session thread and records it.
- **`<channel>:<ts>` needs a real Slack channel id and a real timestamp.** A malformed value is refused
  the same way as an unresolved name. A Slack error on a post is final, except a rate limit, which is
  retried (`AgentsToolsSlackRateLimitWait`).
- **Identity selection is in `--intern-op-slack-call`, once.** No `--identity`: a member with
  `SLACK_USER_TOKEN` acts as itself, otherwise the bot; a `routine-*` author is always the bot. Passing
  `--identity user` turns the fallback into a hard error; use it only where acting as the bot is
  unacceptable (profile ops). A read takes the same fallback. `--slack-read` under the user identity that
  Slack answers `channel_not_found` or `not_in_channel` is read once more
  under the bot. So what a send posted under the bot is read back
  (`MDAT_SLACK_READ_FALLBACK_DONE` stops a second try). `--identity-bot`
  asked is final.
- **Bot token**: the member's own `SLACK_BOT_TOKEN`, then `magic-team`'s (`AgentsToolsResolveSlackBotToken`,
  prints `member-bot-token|shared-bot-token <token>`). Never keep the team's token in a member's scope.
  `magic-team` is an identifier; read `magic-team/reference/skill-folder-model.md` "Identifier and identity" before renaming.
- **Workspace domain** for `X-Request-Detail`: the member's own `SLACK_WORKSPACE_DOMAIN`, then
  `magic-team`'s (`AgentsToolsResolveSlackWorkspaceDomain`). It is persisted by
  `--intern-op-check-configs <scope> --resolve-slack-workspace-into SLACK_WORKSPACE_DOMAIN` (user token
  first) on that scope's config-check pass (`--config-check`,
  `--client-sweep-config-check`). A member without its own pass gets the team's domain, which is wrong if its
  token is in another workspace. Add a pass, never a per-call `auth.test`.
- **`X-Request-Detail: slack-workspace=<v>; client-member=<v>; channel-id=<v>`** goes on stderr ahead of
  `KEY=value` fields, at every attributable call site. Text only. `client-member` means the acting member,
  not a `client-*`. Unresolved values are `<lookup-failed>` or `<none>`. Scope polls and the domain
  resolve carry none. `channel-id` is read at emit time.
- **Form values go in the POST body, never `-G`.** A long message in the query string hit a 414.
- **`ok:false` requires a Slack verdict.** A body `AgentsSlackJsonField.awk` cannot read is a transport
  failure (`RESPONSE_BODY_STATE=none`).
- **Upload mode** (`--upload-file <name>=<path>`): multipart, curl sets the boundary, not combinable with
  `--json-body` or `--fetch-url`. Reports `UPLOAD_HTTP_STATUS=` and `UPLOAD_BYTES=` (bytes sent;
  `not-reported` when curl wrote nothing). No content type field: the JSON verdict suffices. The body goes
  to its own file with `-o`.
- **`AgentsToolsUrlPostBytes --url <url> --body-file <path> [--context <op>]`** POSTs raw bytes with no
  credential. Its own include never sources `AgentsTools.CommsSlack.include`, and its name stays out of
  the Slack family, so nothing credential-bearing is defined by loading it. The URL is a bearer capability: never in diagnostics, curl stderr discarded, body printed
  only on 2xx. `POST_HTTP_STATUS=`, `POST_BYTES=` (sent). Transport failure writes `000 0`. https only. No
  `EXIT` trap. The URL stays in argv by decision (single-use, short-lived).
- **A reaction is read as a verdict only from before the addressee's first reply in the thread.** Once a
  reply stands, a later click is never read, even where the ask's kind declares that reaction a verdict
  (see "20. Questions, decisions and review").
- **Send header.** `--slack-send-message` always prepends the sender's mark, bold name and
  `@alias` before `→`, naming the addressees its call's `address_to` (or `--address-to`) gave it. A member addressee becomes a real `<@U…>` mention via
  `AgentsToolsCommsSlackMentionUserId`. A member is named by `auth.test` on
  its own user token, and the human-owner by `SLACK_CHANNEL_HUMAN_OWNER` (a
  user id). Anything
  else degrades to `@alias` text. `users.list` resolves nobody. A member with no Slack account of its own posts as the team bot. The same
  header lets its own reply be read as its own answer, with no Slack identity
  of its own needed.
- **`--update-ts <ts>`** edits that message in place (`chat.update`) instead of
  posting a new one. It sends the same text, blocks and author line this send
  would post, under the same floor. It carries none of `thread_ts`,
  `reply_broadcast` or `metadata`, which only a new post takes. Slack's answer to an edit is a verdict, not a transport outcome. Only a rate
  limit is retried, and every other refusal is final: no bot-join, no identity
  swap. Those recover a post, never an edit.
- **The output-style floor holds a message back, never refuses it.** A text over a limit this caller gates on is not sent. The outcome starts with
  the fixed word `CORRECTION`, rc 6, one line naming each fault. Then a
  `NEXT:` line tells the sender to rewrite and resend. It is never worded as a
  refusal or a denial, and has no cap on attempts
  (`AgentsTools.OutputStyle.include`). Only the member's own Slack send (and only when `MDAT_SEND_FLOOR=hold`) and
  the member's own email gate on anything. Every other caller passes gating
  predicates of `none`: measured and recorded, never holding a send back.
  Those callers are the tooling's own sends, a board/inbox write, a spawn
  brief and a Trello comment. Also among them are the team roster, the state
  note and the sweep state.
- **The checker measures only the writer's own prose**
  (`AgentsOutputStyleCheck.awk`). A fenced code block, an inline code span and
  a quoted line (`>`/`&gt;`) are left out. So is a list item that is one bare
  path, name or identifier with no space in it. Nothing in them can be
  rewritten by the sender.
- **Mention cache** `.local/.agents/slack-mention-ids.cache`, keyed by `cksum` of the advance lock note
  and the state note (so it resets each lock cycle). Rows `member=id=handle=real=display=domain`; the
  id stays field 2; `-` for none. Writes are `|| true`. `AgentsToolsCommsSlackMentionFindByName` searches it.
- **The send reads presentation from `team-members-names.registry` only**
  (`AgentsToolsCommsSlackMemberPresentation`). An external `client-*` send (own user token, or own bot
  token) shows the persona row's names and refuses if they are missing. Other gaps degrade quietly.
  External sends carry no default `magic_sender` metadata, and client addressees
  stay plain text, since their ids are in another workspace. The bot swap
  after `channel_not_found` is skipped unless the bot is the member's own. Email shows only the address. An invited member is shown with the mark and alias of the
  workspace it is set up in, not the running session's own. A member's alias inside the team can be its own member name, for a `client-*`
  member's team-side presentation. The header then shows that name once rather
  than doubling it. A person tags the member by that same name.
- **`AgentsSlackDate.awk` is the one helper for every date or time the tooling writes into Slack
  text** (`AgentsToolsSlackDateToken`, `AgentsTools.SlackDate.include`). `sldToken` renders a fixed style (`time`, `time-secs`, `date-time`,
  `date-time-secs`, `date`). `sldTokenAs` takes any caller-given token string
  instead (`{date_short_pretty} at {time}`, `{ago}`), and is refused when it
  holds `|`, `^`, `<` or `>`. The fallback is always the same moment as plain UTC text, which `sldFallbacks`
  restores when a sent message is read back. `sldKeep` re-escapes everything
  except a token of this exact shape. Already used by the main loop, pending-reply remind, the spawn proxy and the
  event-track post contract (`sh-lib/templates/event-track.post.format.md`). A
  new site writing a date into Slack text goes through it, never a literal
  string.
- **`AgentsSlackBlocksBuild.awk`** (markdown → Block Kit):
  - Backslash escapes run before every other branch, including code spans. The
    punctuation set is spelled out there, not taken from `isPunctCh()`, which

    drops backtick and quotes on purpose.
  - only `"# "` makes a `header` block; deeper headings become bold lines;
  - empty nodes are what Slack rejects as `invalid_blocks`; empty fence lines, headings and bullets emit
    nothing; `appendElem` keeps commas right.
- **`AgentsBlockKitValidate.py`** walks the payload actually sent (after splices) and holds the three
  table maxima. `TOPLEVELTYPES` is top-level blocks only: a new block type must be listed there; a new
  rich_text element need not. Not caught: 50 blocks, 150-char header, caller payload fields.
  `AgentsSlackBlocksTextVersion.py` has no `table` arm; a hand-written table gets `[table]` text.
- **`invalid_blocks` is a verdict, not a transport fault**: no retry, no "stuck" email. The exhausted-retry
  arm returns 1 whatever the notification email did.
- **Profile ops** (`AgentsTools.MemberCommsSlackProfile.include`, routed inside the member Slack include):
  persona identity only, three layers (`--identity-bot` refused, `--identity user` always, `routine-*`
  refused). An empty string is a value. Up to four calls; all fields validated before the first; each
  facet reported `applied|failed|not-requested`; no rollback. The avatar is always its own `users.setPhoto` upload: upload wins at the
  transport and would drop JSON fields. Its path may not contain `;` or `,`. `profile-get` exits 0/3/4/1 by facets read. Not in the configuration check's scope list.
- **Slack profile facts**: a profile is per workspace. Which of `display_name`/`real_name` renders is a
  viewer preference. `display_name` is the `@handle`; never change it to fix rendering. `title` is a
  workspace custom field; where it is not writable, `users.profile.set` answers ok and discards it (test
  with a plain field like `phone` first). Custom field ids differ per workspace (`team.profile.get`).
  `status_text` and `status_emoji` must travel together; the error fires only when one travels alone and
  empty.
- **Presence** (`--slack-presence-*`, no help pair): held by a websocket, never set
  (`users.setPresence` has no `active`). User token only (`rtm.connect` refuses bots). Keyed by
  `<team_id>:<user_id>`, one holder per account, found by argv match, start under a `mkdir` lock,
  extended with `SIGUSR1`, TTL 300 s default.
- **Socket mode** (`--slack-socket-*`, no help pair): `SLACK_APP_TOKEN` (member, then team);
  keyed by the token's scope, since Slack delivers each event to one connection. The token reaches the
  holder (URLs expire and refresh); envelopes are acknowledged on arrival; continuation frames are
  reassembled. Only `app_mention` is consumed, filed as an `inquiry-*` in `magic-coordinator`'s inbox
  with `communication-channel-id`. No TTL. No log of its own: rows go to the workspace Slack log,
  `comms-slack-send.YYYY-MM.log`, in its eight columns. These are target
  `socket`, column 6 the event kind
  `connected|reconnect|received|error|stopped`, reason never a body or token,
  session `-`. `--status` reads them from there. Its framing is separate from the presence holder's on purpose.
- **File share**: three calls (get upload URL, raw POST via `AgentsToolsUrlPostBytes`, complete).
  `files.upload` is retired. Target resolved before step 1; `SLACK_CHANNEL_HUMAN_OWNER` is a user id and
  must be opened as a DM. `thread_ts` must be the parent ts (normalised via `conversations.replies`).
  `blocks` is ignored beside `initial_comment`, so `--comment` is a separate message after the share.
  Length is bytes (`wc -c`, `LC_ALL=C`). `is_public:false`, `file_access:visible`. No `EXIT` trap.
- **A member needs no user token to post under its own name**: the app has `chat:write.customize`
  (`username`, `icon_url`). No op uses it yet. A user token is for what a bot cannot do, like presence.
- **`--intern-op-contact-digest-send <member> <origin> (--resolved|--needs-ruling) <text...>`**: stub over
  the send. The origin is any member, carried in `--address-to`. `--needs-ruling` goes to the human-owner's
  DM under the user identity; `--resolved` to the bot's conversation with him (`--identity-bot`). Public
  wrappers: `--send-contact-digest` (origin given) and `--send-contact-digest` (origin is the
  caller). See the floor rule `non-owner-contact-tiers-and-escalation`.
- **The session comms reader is bounded on every pass, and takes the console first**
  (`AgentsTools.SessionComms.include`, `AgentsTools.InternSessionComms.include`). A pass takes the `chat.inbox` of every session the
  console's writer marked (`comms/work`) before any session's turn, so a console message waits one pass. Its cache push is `agentsSessionCommsPostsPerPass`, a
  running total over the channels. Its session turns stop at `agentsSessionCommsPassSeconds`. Its watched-channel pull is
  every 30 s and `agentsSessionCommsPullsPerPass` channels. The log is bound on every pass. These numbers exist because an
  unbounded push drained a backlog of thousands of event-track feed posts in one pass, and no console message or thread
  read happened for the length of it. Raise one only with a measurement of the pass it makes.

- **A post the writer gives up is stamped, and its sender is told.** `AgentsToolsSessionCommsOutboxMark` marks the block `refused` where Slack said no.
  It marks it `unknown` where a failed curl may have reached the message.
  One line then goes into the sending session's chat file, addressed to the member it was sent as.
  A block left at `-` with nobody told is the fault this serves.
- **The reader starts at most once a minute, and `agentsSessionCommsStartGap` holds that gap at 60 seconds.** `.starting` keeps the moment of the last start and is never removed.
  A reader that died on its first pass is therefore not replaced by a process per caller.
  A caller that arrives inside the gap is answered `recent`.
- **A `D` target is read as the user first, and as the bot only where the user identity cannot open it.** `AgentsCommsIngestSlack` keeps its channel recipe's bot field at `false` on that pass.
  Its events, its pointer and its due test therefore stay in the one folder the pass lists.
  A thread read as the bot records `true` in the fourth field of its own `slack-thread` recipe.
  The two identity records are separate layers, and a DM the user identity cannot open needs both.

## 19. Email, Trello, Atlassian

- **Email send** is `multipart/alternative`, plain first, UTF-8. `markdown` mode renders both parts:
  the plain one through `myx.common lib/catMarkdown` (the console's own renderer), the HTML one through
  `myx.distro-.local`'s `LocalMarkdownHtmlDocument.awk`. `text` mode keeps the body in the plain part and
  escapes-and-linkifies it with `AgentsEmailHtmlBuild.awk`, which escapes HTML once, in `wrapStyle`;
  bare URLs link, bare addresses are bold blue with no `mailto:`. `AGENTS_EMAIL_SEND_BUILD_ONLY=true`
  builds without sending.
- **Email reads** fetch in a subshell redirected to a file (a `$` loses NULs and leaks `set +e`).
- **`--get-path-history`** runs `git log` only, with `GIT_OPTIONAL_LOCKS=0`, no pager. Containment is on the resolved path against the workspace plus
  `AgentsToolsClientAccessRoots read`. Symlinks and `..` are refused. Empty
  root lines are skipped, since an empty root matches everything. "outside the
  readable roots" is fixed in the machine access-roots config.
- **Atlassian layout.** All logic is in one internal op per call in
  `AgentsTools.InternOpAtlassianCall.include`, over `AgentsToolsAtlassianCall`, behind one arm. Public
  `--member-`, `--magic-` and `--client-comms-jira-*|confluence-*` are stubs. A product-specific internal
  op names its product; `-call` and `-check` take `--product`.
- **A stub is a fixed mapping.** It admits exactly its shape and refuses anything else before a call:
  "<name> missing", "--flag value missing", "unexpected: <word>", or "not accepted: <arguments>". No
  explanation, no syntax tail. It forwards `--member` and `--context`; the internal layer refuses a second
  of either. Diagnostics use the stub's context. A stub prints nothing itself and never calls another stub.
- **Keys**: `JIRA_SITE/JIRA_USER/JIRA_API_TOKEN` and `CONFLUENCE_SITE/CONFLUENCE_USER/CONFLUENCE_API_TOKEN`,
  read in one order and never crossed: the environment, then the acting member's own scope in this
  workspace, then this workspace's `magic-team` scope. A set is taken whole from one rung, so a
  borrowed key never outranks a team key and a client-side call takes no team rung. Separate sets let
  one be rotated alone.
- **Exit codes** (Atlassian transport only). Faults ⛔: 1 contract error before any call; 3 no usable
  answer (transport, unreadable body, 3xx, 5xx); 4 credential rejected (401). Designed refusals 🙋: 5 conflict (409), 6 not configured, 7 forbidden (403).
  Then 8 not found or invisible (404), and 9 any other 4xx
  (400, 410, 422, 429). One branch sets mark and code together. `page-update` compares rc
  to `5`; rc 5 elsewhere in the package means "no CLI selected", which is why "not configured" is 6.
  `AgentsAtlassianJsonObjectMerge.py` exit 3 means a forbidden key, a different producer.
- **A failure is one stderr line**: mark, op name, status, and the site's body verbatim.
- **Jira gotchas**: `/rest/api/3/search` is retired (410); use `/search/jql`, which refuses an
  unrestricted query (400), pages by `nextPageToken`/`isLast`, has no total. An unresolvable JQL returns
  200 with no rows, so an empty result says nothing beyond that query. A bad token gives 401 on `/myself` but 404 on a private issue (anonymous).
  `--intern-op-atlassian-check --product jira` is the credential check. For a
  `client-*` member run on our own side it answers the own-side line instead
  (`AgentsToolsCommsOwnSideCheck`/`AgentsToolsCommsOwnSideLine`), naming the
  `--client-*` twin to use. A
  null description is a real answer. Default format `adf` (writable back);
  `rendered` is offered.
- **Jira project delete prints before it deletes.** `project-delete` reads
  `/rest/api/3/project/<key>` first, prints the project's own `KEY` and `NAME`, and only then sends the
  `DELETE`. The printed row is the whole confirmation the operation gets, so nothing else asks. A
  print-back that cannot be written is refused with 1 and the delete is never sent, and a read
  answering without both is UNKNOWN with 3, never a delete. The `DELETE` carries `?enableUndo=false`:
  a deleted project is restorable from Jira's own recycle bin only while that window is on, so the
  operation turns it off and says so in its help. Coordinator-only, with no client twin, as
  `space-create` is, because a project is the site's own top-level container.
- **Jira writes**: `issue-create` never calls createmeta; extra fields via `--fields-json`, merged by
  `AgentsAtlassianJsonObjectMerge.py` (no text splicing). Never auto-retry a create with an unknown
  outcome (no idempotency key). `issue-update` takes `--fields-json` (full replace per field) and/or
  `--update-json` (add/remove/set); `status` is refused locally; `notifyUsers` defaults to false.
  `issue-transition` always looks up transitions and matches `to.name` exactly; zero or several matches
  fail before the POST. `comment-add` has no `visibility`.
- **Jira labels are set membership.** `project = MAGIC AND labels = "<value>"` matches every issue carrying that value, never one issue alone. The match ignores case. A whole-label write through `--fields-json` replaces the list. An add/remove pair through that path answers 204 while writing nothing.
- **Jira lists**: paging values are whole numbers, refused when wrong. Every list states
  `more: no|yes|unknown`. `sprint-list` checks the board type and the `SPRINTS` feature first: kanban
  and disabled simple boards print an empty list with `more: no`. It never
  matches localised error text.
  Agile reads return the site's JSON; Confluence listings render TSV.
- **Confluence gotchas**: REST v2 has no rendered form (`storage` or `atlas_doc_format`). `page-search`
  and `comment-read` have no completeness signal (`more: unknown`); `space-list`
  (`/wiki/api/v2/spaces`) terminates via `_links.next`, and its cursor passes through verbatim.
  `space-create` is that endpoint's `POST`, coordinator-only and with no client twin: its documented
  404 is the account lacking permission to create spaces, so it is a refusal and never a missing
  space. Its `--key` is the space's own address, so a key outside letters, digits, `-` and `_` is
  refused before anything is sent.
  `page-create` needs the numeric space id (`--space <key>` looks it up, refusing 0 or many matches).
  `page-update` is version-gated: the caller passes `--version <n>`, the op
  sends `n+1`, and never re-reads, since that would defeat the lock. It is a
  full `PUT`, so `--title` and `--status` are required. On 409, re-read, never
  resubmit. `comment-add` is storage only; a reply's parent on another page is refused.
  Write bodies are assembled by hand with `AgentsMcpJsonEscape.awk`; every field has its own flag.
  An attachment is `AgentsToolsAtlassianCall`'s seventh argument: one file,
  multipart under its base name with `X-Atlassian-Token: no-check`, never with
  a JSON body. A path holding `;` `,` or `"` is refused (curl `-F` syntax). The v1 `/wiki/rest/api/content/<id>/child/attachment` takes it.
- **Google publish ops** (`folder-find`, `folder-create`, `file-upload`,
  `doc-import`, `file-trash` in `AgentsGoogleApiCall.py`) have no stub.
  Tooling calls them in context through `AgentsToolsGoogleCall`
  (`--intern-artifact-publish` the first four), which is why
  `AgentsTools.MemberCommsGoogle.include` is dual-use like the Atlassian one. `file-trash` is `files.update` with `trashed=true`, restorable;
  the worker has no `files.delete` and none is to be added. `permission-domain` makes one `type=domain`, `role=reader` permission for the
  caller's own account domain, from `about.get`, never configured, and never
  `type=anyone`. It sends no `sendNotificationEmail`, which Drive documents as
  for users and groups only. The publish applies it to every folder it makes and every file it publishes,
  not trusting inheritance alone. A published document left unshared is rc 3,
  and is not announced.
  The team root is made by people, so sharing it is theirs (or a one-off call of this op). Uploads are one
  multipart request, at most 5 MB. A folder search spans every drive the account sees (`allDrives`).
  Whether stored refresh tokens may create Drive files is not confirmed live.

## 20. Questions, decisions and review

- **`--read-pending-reply`'s list first rebuilds the pending-replies registry**,
  by the same rebuild `--make-harness-indices pending-replies` makes, so the
  file is current after any list. A read by one `<pending-id>` rebuilds
  nothing. Each open record also prints `asker-live:` before `question:`, whether the run
  that asked it is alive, measured as the read is made and stored nowhere.
  That is `running` (a process of this host runs as it), `no-process` or
  `session-ended` (nobody is there to take the answer). Or `no-spawn-record`,
  `other-host`, `host-unrecorded`, `no-session-id`, or `not-measured` (this
  read measured nothing, as when the registry could not be rebuilt). The record's `session-id` is the id of the run that asked, never of the
  coworking session that run joined. The asker is matched by it.
  The read itself acts on nothing: it closes, withdraws and re-asks nothing.
- **The `AskQuestion` wait** takes only the addressee's replies and judges every reply since
  `question-ts`. Its own outcome, `ASK-RESULT:`, is one of `RECEIVED`, `TIMEOUT`, `DISMISSED`,
  `CLOSED` or `ERROR`. It is never `UNCLASSIFIED`, which is only ever an
  internal placeholder. Where a verdict read still carries it, it is folded
  into `RETURNED` before anything is printed. A typed verdict is the reply's first word when that word stands alone on the
  first line. It is also the verdict when a punctuation mark follows it and
  then the comment (`allow-once, only this file`; `deny. The path is wrong`).
  A word followed by more words with no mark is not a verdict. It may also be a declared reaction
  (`AgentsEscalationVerdict.awk`); no negation parsing. A numbered `decision` option keeps its own, more
  lenient match: `2 please` still answers option 2. A reply that names none of the answers returns `VERDICT: RETURNED` with
  `WAIT-ID:` and `NEXT:`. Re-waiting is the agent's choice. `pending_id`
  re-waits without posting, for the asking session only.
- **A member answering for someone else writes the word, a mark, and who decided**
  (`allow-once. The owner decided it`). A member with no Slack account of its own may answer with a plain reply in the
  session thread. The tooling knows who answered by the sender its post
  recorded, never by a Slack account.
- **The ask's wait is the session's `Wait`**: the item `ask:<pending-id>` joins
  the stored wait (`--wait-add`). It is resolved by `AgentsHarnessAskResolve`,
  called by both `AskQuestion` and `Wait`. Because of this, anything else of interest to the session can return the ask
  call first, as `ASK-RESULT: ARRIVED-OTHER` (see "Wait bounds"). The ask's
  own question stays open. **An answered question keeps its thread watched**: every close that answers it
  (the harness, collect, the escalation read, an escalation answer, a
  readback) sets `follow-floor`. That is the newest message of its own thread
  already read and kept, else the question. Its item stays in the Wait set
  until the session ends (or it expires, below). `AgentsWaitProbeAsk` then reads only what follows the
  floor, so a later message arrives as `ASK-RESULT: CLARIFIED` and is kept with the answer. **This "no
  closed line" is true of a thread-answered question only.** One answered by the team operation (`answered-session` set) gets its closed
  line every poll regardless of `follow-floor`. Nothing a person wrote ever
  announces that close, so the line is the one signal of it. Emitting it once
  is the content-diff layer's job below, not this probe's.
  such call. Settled, withdrawn and Decisions-closed questions set no floor and leave the Wait set.
  **Two more ways an `ask:` item leaves a stored wait, besides the session
  ending**: `--unwait <kind>:<target>` (shorthand for `--wait-drop
  --wait-source <kind>:<target>`) drops it on demand. `--wait-drop` naming it
  does the same. An answered one is never dropped by age: however long it is quiet,
  a later reply in its thread still arrives. Dropping never blocks naming the same source again,
  explicitly, on a later call.
- **One question, one thread of its own** (`AgentsTools.AskThread.include`). To a person or a conversation the question itself is one new top-level
  message, with no opener, in the member's DM or the bot's (`as_bot`). Its
  thread is that question's whole conversation, and is never joined by another
  question. Only `to=<channel>:<ts>`, or any built-in alias with `:<ts>`, posts inside an
  existing thread. Only such a question is numbered, `Q<n>` per addressee
  under the ask lock. A top-level question carries no number, and its record
  has no `question-tag`. An identical open question returns `ALREADY-OPEN`
  and posts nothing. The same question asked again once closed (`SAME`; another session, since the
  asking session gets `NOT ASKED AGAIN`) goes into that question's own thread.
  It carries that question's number and the identity it was asked with. That
  is offered only where the asker can post again: asked as the bot, or by this
  member. A question asked with `to=<channel>:<ts>` naming the thread a question opened for itself is a
  follow-up on it and takes no new number (`AgentsToolsAskThreadRootTag`). A leading `Q<n>` in the question text is removed.
- **Who answers**: the human-owner's account always answers, after any member addressee (`AgentsToolsAskAnsweringAccountsInto`), and the account that posted a question never answers it.
- **`AgentsSlackThreadAnswers.awk`** skips a member's own send header first
  (`memberSendHeaderLength`, `AgentsDismissalMatch.awk`). It does so on the
  head line, or on the first non-empty line under it where the header fills
  the head line. Without it, the header's own mark read as the reply's
  first word made every numbered reply from a member read as unnumbered.
- **First line, then clarifications.** A reply's first line is its answer or verdict -- its first line
  that is no quote of the question. A ``` fenced block and lines starting with `>` or `&gt;`
  heading the reply are skipped (`firstUnquoted`, the same in the verdict, answer-text and
  clarification readers). The rest of that reply and every later reply from the person in the
  question's thread are kept as clarifications
  (`AgentsPendingReplyClarifications.awk`, `--intern-op-pending-reply-clarify`). They land under the
  record's own `## Clarifications`, and as `clarification` lines on its item's `## Decisions`,
  once each by ts. The
  harness, collect and the escalation read all keep them when they close a question.
- **A verdict-bearing reply's own words are returned too, never only the verdict.** Words in the same
  reply, beyond the verdict itself, print as `VERDICT-TEXT:`; a later reply in the same thread prints as
  `CLARIFICATION:`. A line of that text may read like one of the reader's own markers (`VERDICT:`,
  `WAIT-ID:`, `NEXT:`, `ASK-RESULT:` and the like). It is printed one space
  indented, so it is never taken for a real one.
- **A search of a thread shows each reply's own verdict mark ahead of its text**.
  So a scan finds the answered ones without opening each reply in turn.
- **A reply is its head and every line under it, up to the next head** (`AgentsSlackThreadAnswersSince.awk`'s
  rule). Every line is judged by the reply it belongs to, never by what the line itself starts with.
  A later message, kept as a clarification, is recorded whole.
- **The verdict reader skips the member send header**
  (`AgentsEscalationVerdict.awk`'s `sendHeaderLength`). A member's own reply
  starts with the team send's own header line, no part of the reply. So the
  first word judged is the first one after it.
- **A click is read only ahead of the addressee's first reply.** Once a reply stands in the thread, a later click is never read as a verdict.
  That holds even where the kind declares that reaction a verdict (see "18. Slack").
- **The asker's readback** (`--readback-escalation`, EscalateDecision `pending_id`
  + `readback`) applies once a decision's reply names no option. Then its
  asker may post, in the question's thread under the ask's identity, which
  option it takes the reply to mean. The record closes with that verdict, `closed-by:
  readback` (on its Decisions line too) and `follow-floor: <readback ts>`; the replies are kept as
  clarifications. As for any answered question, a later objection arrives as `ASK-RESULT: CLARIFIED`
  and is kept. The asker only, never a permission, never before a reply, never over a reply that names
  an option.
- **Withdraw** (`--settle-pending-reply --withdraw`, AskQuestion `pending_id` + `withdraw`): the
  asker discards its own open question of any kind. Status `withdrawn` is a close status of its own, with `withdrawn-by` and
  `withdraw-reason`, never a verdict. So it answers, grants and decides
  nothing. Reminders stop, its Decisions line is `dismissed`, and a note goes
  into its thread. Its `ask:` item leaves the Wait set. The escalation read reports it `closed withdrawn`. The same question asked again
  after a withdraw is a new top-level post, never that thread's own reask.
- **A run that ends settles what it still has open**, at the close of its record, through this one operation (`AgentsToolsSpawnProxyWithdrawAsks`). An answer already given outlives the run that asked: each open record is read once by the collect's own reader (`AgentsToolsPendingReplyCollectOne`) before anything is taken away, and an answer standing in its thread closes the record `reply-received` and goes to the asker's inbox as the note of an answer that arrived after its session ended. A readback, decision or permission is read the same way, by the escalation read that applies a verdict (`--intern-op-escalation-read`), which takes a verdict only from an account that may give one. The asker's other open questions close as withdrawn. A question the tooling asked about the run (a review prompt, kind `review`) is not the run's and stays open. A Permission set that names a board item is the item's and not the run's (`AgentsToolsPendingReplyOutlivesRun`): the close reads it and does not withdraw it, so a later run of the item is given the open ask or the answer already on record.
- **Collect** (`--intern-op-pending-reply-collect`, `AgentsTools.PendingReplyCollect.include`), no model:
  reads each open plain question once with a zero-bound wait. Readbacks, decisions and permissions are
  never collected by default. Runs at `SubagentHandback`, at spawn close (marking `collect: ended`) and in
  the main loop (`--ended`, answers go to the asker's inbox).
- **Remind** (`AgentsToolsPendingReplyRemindRun`, `AgentsTools.PendingReplyRemind.include`), tooling only,
  every main-loop iteration: at 30 min, 2 h, and daily after 09:00 local for asks 4 h+ old
  (`.local/agents/pending-remind.daily`). Always a reply in each ask's own thread, never a top-level
  message (`digests=` stays 0 in its summary line). Sent as the ask's owner under `ask-identity`. A failed
  send stamps nothing.
- **A pending record never expires by age**, and a reminder never closes one. Every close holds the
  record's lock; `--if-open` makes a second closer get `ALREADY-CLOSED`. A resolved question gets
  reactions (`:eyes:` on the answer, `:white_check_mark:` or `:ballot_box_with_check:` on the question);
  a failed reaction never undoes a close. `ProposeApprove` is the exception: it puts no tooling mark on its root at all,
  in open or resolved state. The owner's own reaction there is the verdict
  itself, not a mark read back from one the tooling placed.
- **Decisions** (`AgentsTools.ItemDecisions.include`): a pending record links its item (`task_ref`, else the
  session's `spawns:` item). Every close appends one line to the item's `## Decisions` (marked `<!--
  decisions-of: <item> -->`) via `--intern-op-decisions-append` under a
  per-item lock. A dispatch item's line also goes to its `tracks:` task. A received answer clears matching `blocked-on`/`condition`.
  `--intern-op-pending-reply-earlier` stops asking the same thing twice (`NOT ASKED AGAIN`). Decisions are
  shown first (30 lines) in briefs, `conversation.md` and scans.
- **Review** (`AgentsTools.ReviewFlow.include`): only a `running` item enters `review` of itself (handback,
  child ended without handback, `--wait` pass ended, `--request-review`). A verdict that starts its run again,
  a dead run's answer or a review return, first puts the item into `review` from whatever state it stands in
  (`AgentsReviewPutIntoReview`). The review limit
  (`REVIEW_WAIT_LIMIT`, default 3600 s) is enforced by `Wait` itself, returning `DISMISSED`, so it needs
  no main loop. It dismisses no run while another participant of its session runs (section 11). It does not run while a question about the death of a run stands open in the
  waiting run's session (`AgentsReviewWaitLeft` asks
  `AgentsToolsSessionControlDeathQuestion`). It counts again from that
  question's close. Verdicts `--accept-review|close|return|reject|follow-up` (`--intern-op-review-*`).
  An accept names `--claim-checked` once for each claim, with what was read or run for it.
  `--close-review --reason` ends a record whose work is not accepted: a run with no handback, a
  duplicate, or one round of a task that stays open. Its Decisions line reads `verdict: closed:
  <reason>`, and it marks no epic step or tracked task done. A
  return restarts the session through the proxy's join path.
- **An accept needs both of the item's reads on record, and a cycle to date them inside.** The two are `review: conventions: <member>:<session>` and `review: code: <member>:<session>`, each written by `--record-review-read <item> --read conventions|code`. A read settles nothing dated before the item's `review-since-epoch`, or before the newest `verdict: returned:` line, so a read from before a return is not read again. Every move into review writes `review-since-epoch`, and an item that carries none is refused outright, naming the stamp. The refusal names the read still owed, and a check that puts an item into `board/review` by hand writes that stamp itself. One arm is exempt: the review prompt's accept, which reaches the flow as `pvBy="human-owner"`, and a member's own accept never is.
- **Session transcripts** (`AgentsTools.SessionTranscript.include`): one per spawn in
  `audit/YYYY-MM/session-<startUTC>-<member>-<sid8>.log`, rolled at 8 MB (`MDAT_TRANSCRIPT_ROLL_BYTES`),
  named before the dispatch item exists, located via `.local/agents/sessions/<spawn-id>/transcript`. No
  pointer, no writes. One formatter, `AgentsSessionTranscriptFormat.awk`. Never file content. A native
  claude spawn is written from its stream (`AgentsClaudeStreamJsonTranscript.awk`, marks
  `transcript.stream`). Commits at milestones only. `sessions/<sid>/tokens` becomes the item's `tokens:`
  header; rollups are summed when shown, never written up the chain.
- **The event-track thread is the session's debug feed**
  (`AgentsTools.EventTrackFeed.include`). It is one open post, sent 7 s after
  its first line and sent early by no line. An error, a refusal or a session event waits with the rest. It is rendered as Slack `container` blocks by subject. A post whose blocks Slack refuses goes once more as plain text, cut at 4000 characters, with a warning. No post is ever edited. A later fact, such as a different CLI launched or the end, is a reply in its thread.
- **One outbox paces every post into the event-track channel**
  (`AgentsTools.EventTrackSend.include`). Each post is queued under the
  channel's own append lock, numbered in the order it was made, and drained by
  one sender at a time. That covers the feed's collected lines, a start or end
  post, a refusal, a grant, a denial, a notice, and a handback. It also covers
  the activity lines of a batch. The oldest goes first, and never two messages closer than 7 s (fixed in code).
- **One event-track thread per coworking session, one record**:
  `sessions/<session-id>/event-track.thread`
  (`AgentsTools.EventTrackThread.include`). That module is the only reader or
  writer of it. The first post to open it wins, and the first record stands.
- **The feed is one poster per participant**, with its own buffer `sessions/<own
  id>/feed` and switch `sessions/<own id>/feed.open`. Only what starts a
  poster switches the feed on. So a thread recorded for a session with no
  poster buffers nothing. It posts into the session's thread, never one of its own.
- **Event-track subjects are `session` and `run`.** The thread's root post is the session's start, and the starting spawn's own
  run start sits inside it. A spawn that joins an already-running session
  posts its own start as a reply, never a root. A run's end is that one
  participant's own end, never the session's.
- **Task text has one reader, `AgentsTools.TaskText.include`** (`AgentsTaskText.awk`): a board item's
  title and a few-sentence text, cut at a sentence end, both redacted. The event-track start post and the
  Permission set post each fill their own text through it, never their own reading of the item.
- **A session alone has a tracking thread only, in `event-track`; it has no session thread.** The first
  member it brings in opens the session thread, in `magic-team`, addressed to that member. A thread of
  the `event-track` conversation is never a session thread and never a parent thread. The notices `handback missing` and `question open` go to the tracking thread.
  The session thread instead gets a message addressed to the member that
  brought the run in.

## 21. Permission refusals and grants

- **A refusal is a recorded fact.** A harness Write/Edit is refused by the write-root check or the unattended
  team-store rule. A Read/Grep/Glob is refused by the read-root check
  (`AgentsHarnessReadGate`: read roots, else `AgentsHarnessGranted`, the same
  grant-read the write gate and the native hook ask). It writes
  `.local/agents/sessions/<id>/refusal-<uuid>.md` first
  (`--intern-op-permission-refusal-log`), then posts to event-track. The result adds `REFUSAL-ID:`
  (`none` without a session or record).
- **A skill linked in from another workspace still needs an ask.** magic-librarian's standing `.md`-edit
  grant covers only a real skill folder in the HOME skills folder, or one linked there into this
  workspace's own source tree. From this workspace that excludes the `client-*` members, every
  `keeper-*` but `keeper-myx`, and the partner members, linked in from elsewhere.
- **A permission post shows its target as `<place>:<relative path>`** where it
  lies in a registered place
  (`AgentsToolsPermissionPlaceHint`/`AgentsToolsPermissionShownTarget`).
  Otherwise it shows the target as given, never the absolute path beside it. One resolver serves every permission post, the Permission set post included
  (`sh-lib/templates/permission-set.post.format.md`, which groups its asks by place).
- **Grants are keyed by session, member, tool and target** (resolved path, or exact command bytes), taken
  from the record, never the ask's text. Allow-once is spent by one `mkdir consumed/<id>` when the gate admits the
  call. An unused one lapses `MDAT_PERMISSION_ONCE_TTL` seconds (default 300)
  after its grants-line stamp. That holds for reads and writes alike
  (`AgentsToolsPermissionOnceLive`). Planned allows come from the session's dispatch item (matched by `session-id:`
  or `spawn-id:`) and its `tracks:` item, `session` or `task` entries. They
  are never signed by the session's own member, nor by one who does not hold
  the entry.
- **What a member holds is one computation**
  (`AgentsTools.PermissionHolds.include`, `--intern-op-permission-holds
  <member> <tool> <target>`, `HOLDS <layer>` or `NOT-HOLDS`). The first layer
  is human-owner: his name or `SLACK_CHANNEL_HUMAN_OWNER`. Then the `floor`
  layer: the team tools, the member's floor rows of `grants.index`, and its
  session's own sandbox. Then the `standing` layer: its own rows of
  `grants.index`, with every `*` row unrolled there. A `write` row, from
  `allow-write`, is every file tool on its glob. A `read` row, from
  `allow-read`, is Read/Grep/Glob only. `tool` rows `<tool>[:<target>]`, from
  the `allow-tool` declare verb, are never projected into Claude settings. A
  permission is decided on the real file, and a link and its target get the
  same answer. Then come `set`/`passed`/`granted` session or task grants. No write tool is held in a read-only place, through any layer. `cred` and `spend` skip floor and
  standing. Grant-read admits floor and standing as `GRANT: standing`.
- **No approving what you don't hold.** `grant-open` returns rc 3 with `NOT-HOLDS:` and `HOLDERS:`. The escalation
  verdict path checks first whether the named addressee holds the call and can
  be reached. If not, it re-addresses the ask to a holder running in this
  coworking session (`AgentsToolsPermissionHoldersPrint`). Failing that, it
  forwards the ask to the human-owner. The ask stays open. Each
  re-address adds one `NOTE:` line telling the asker who it went to and why.
- **A grant can say `approve`.** An `Edit` or `Write` it covers is neither refused nor applied: it is
  held. The call returns `HELD` at once with a `WAIT-ID:`; nothing is written, and a `Read` still shows
  the file as it stood. The team bot posts "Change for approval" to the human-owner, with the diff; he
  answers `approve` or `reject`, by click or by word. On `Wait` the member gets his verdict, with his own words. It also says
  whether the change was applied, dropped, or could not be applied because the
  file changed meanwhile. In that last case the member makes the change again. One `Edit` call, its `edits`
  list included, is one change and one held prompt. A grant given for one task, one session or one call
  comes ahead of the `approve` kind: under it, an `Edit` writes at once.
- **Kind `task`** lives while its item is in an open board state (`<refusal>.task` sidecar or the
  record's `task:`). Passed (`pass-<uuid>.md`) and set (`set-<uuid>.md`) grants are records like a
  refusal's, `owner:` the receiver. They are kept in the coworking session's
  store. A session reads its own, its coworking session's and its parent's
  store, its own grants only. A passed or set target may be a
  `<path>/**` or a `<url-prefix>*` pattern; a refusal's grant is exact.
- **Harness read and write roots are per member**. A named member's declared
  grants are its own rows and every row declared for `*`, that is every
  member. So it reads the read floor plus those `Edit` and `Read` rows, and
  never the harness index's union. A served call with no `MDAT_SPAWN_AGENT` keeps every member's rows: the
  human-owner's own session, under the default identity. A native client gets
  its member's roots (section 14).
- **A named member's file tools are decided by its session permission index** when
  the harness is given no root flags. That index is
  `sessions/<id>/permissions.<member>.index`: the member's rows of
  `grants.index`, joined with the session's own grants. Those are the session,
  task and once grants, from its own, coworking and parent stores.
- **A session grant ends with the session whose store holds it**. That is its
  spawn record (`spawned/*/<store id>.md`) closed with a `spawn-*` status
  other than `spawn-started` (`AgentsToolsGrantsSessionEnded`, builtins only). Checked on read (`AgentsToolsPermissionGrantScan`,
  and the matching session row of the session index, since a joined store's end touches nothing);
- **A restart on the same board item keeps its session and task grants.** A session grant given to a member's run on a board item holds for its other
  runs on that item too. Those are the runs a review return or a resume starts
  under a new id, in the same coworking session. It holds until the item is
  closed or that session ends (`AgentsToolsGrantsItemRuns`). The call checks a
  `runs` row of the index, the item and that session. A task grant given to that run holds the same way, while the item it names stays
  open: a `task` row like any other. A run started since the index was built is found on the way to a
  refusal (`--intern-op-permission-grant-read`).
- **The set an item carries admits the run that tracks it, session or not**
  (`AgentsToolsPermissionItemRunsScan`). The arm resolves the item a run works
  by `AgentsToolsPermissionRunItem`: its record's `spawns:`, else `spawned-by:`,
  and for a dispatch item the item it `tracks:`. It then reads that item's own
  `access-control:` rows, for a member the item takes part in (its `owner:` or
  `participants:`), while the item is open. So a run alone in its own session is
  admitted where `AgentsToolsGrantsItemRuns` finds no store to share. A row
  signed by the member itself admits nothing, and a row's target written as
  `<place>:<relative>` is resolved through `AgentsToolsPermissionPlacePath`.
  The grant reads `planned <item>`.
- **A write grant reads too.** A session, `runs` or `task` row for Edit, Write or Execute admits a Read,
  Grep or Glob of the same target as well (`AgentsToolsGrantsToolCovers`). It never works the other way
  round.
  rc 1 when no row admits the call. magic-librarian's own standing `write` row for a team-member skill's
  `.md` files admits the same Read, Grep and Glob of it, the same way.
- **Revoke** (`--revoke-permission <ref>`, implemented as `--intern-op-permission-revoke`):
  `<store>/revoked/<ref>`, a file (awk tests it by `getline`, which cannot tell a directory), then
  `AgentsToolsGrantsStoreTouch`. Every reader skips it. A task grant's entries also leave its item's `task:` through the board edit
  primitive. Those are its `allows:` grants lines without the trailing ref,
  the form set-apply writes. A `verdict` line goes on the item's Decisions,
  best effort.
- **A request rerouted up the chain gives no verdict in its own thread.** Reading it prints `VERDICT: RETURNED` with a reason naming why it was
  re-addressed and who it is addressed to now. So a reader never mistakes
  "nobody has answered yet" for "the reply named none of the answers."
- **An ask addressed to a routine** (`to: <name>.routine`, typed kinds only) posts
  nothing. The harness records it with `address-to` the routine, and waits on
  the record. That is as for a member with no Slack account.
- **The coordinator's work-duty scan lists the open asks addressed to magic-coordinator**, of any kind and any owner, under
  `## open asks addressed to magic-coordinator`. It reads the kept `pending-replies` registry: the ask rows with status `reply-pending` and
  blocked-on `reply_from_magic-coordinator`. It never walks the store. An ask's open and its close rebuild that registry
  (`AgentsToolsRegistryRebuild pending-replies`), so a new ask is listed at once and the duty's wait wakes on it.
  `AgentsWorkDutyCoordinatorScanCheck` holds it.
- **`RequestPermission` itself takes `entries`** (`Tool,Tool:<place or
  folder>/**`, one `purpose:` line covering the entries above it). So it
  becomes one Permission set for the asking member's own task. No `to` is
  needed, and one answer grants all of it. A second single-call ask from the same session for the same task returns a
  correction. It orders a set instead, once the owner has answered the first
  ask.
- **A member's own set does not ask again for what is held** (`--intern-op-permission-set-ask`). An entry the
  asking member holds now, through the session's grants among others, is not asked: the answer is
  `PERMISSION-SET: held`, nothing posted, no permission edited. Every entry it holds, its own floor row and
  standing row included, leaves the ask itself, so a mixed set asks only the rest and the post's
  `Already held` group names a participant that passes the entry on, never the asker's own grant. An entry another participant with a live run in the session holds returns a
  correction naming that participant. Ask them, or have them pass it on. A request sent again is
  no override: the same correction comes back. The call says `--escalate`, or `escalate: true`,
  when the member needs the access itself, and it is asked as it stands.
- **A further refused call joins a session's already-open permission question**
  instead of asking anew (`--intern-op-escalation-permission-add`). That turns
  the open prompt into one Permission set. An answer already given to it is
  not widened by a later join. An entry's tool is any name the gate can decide,
  an `mcp__` tool name included; an unknown name returns a correction, posting nothing.
- **Place names at request time.** `--request-permission-set` takes `<tool>:@<name>[:<glob>]`,
  resolved by `--intern-directory-resolve` and `pwd -P` to the path it is asked for; an absolute path
  stays allowed. A write in a read-only place is refused there and in `grant-open`, before the
  holds check. The human-owner holds everything, and the harness would refuse
  the grant anyway. The refusal names the route. The `name:relative` hint (`--intern-directory-of`) is printed as `PLACE:` and recorded as
  `<ref>.places` (natural target, TAB, hint) beside the grant's record, the way `.task` is.
- **Escalation kinds** readback, decision, permission and proposal always wait. `AgentsTools.MemberEscalation.include` applies a verdict once, under a claim.
  That claim is `<record>.answered/holder.<n>`, a symlink naming the process
  that applies it as `<host>:<pid>:<start>`. The holder in charge is the one
  of the highest `<n>`. A holder found gone is taken over by the next number while the record is still
  open. Gone means no such process on this host, or one that started at
  another time. A holder still alive is respected, and so is one on another
  host, which cannot be seen from here. `mkdir`-ing the claim directory only marks who made it first; the real
  arbitration is the holder chain.
- **Asking the human-owner.** A member with no Slack account of its own has every ask posted by the team
  bot: question, readback, decision, permission. A plain message goes the same
  way. It lands in the bot's own conversation with him, with the answer emoji
  placed on an ask. No relay through a session's
  `magic-coordinator` stands between: each member reaches him this way directly. A `RequestPermission` goes there the same way whatever the asking
  member holds. A resolved question's own marks are placed under the identity its record names, not
  necessarily the asking member's own. A refusal that one open ask would already answer names it instead of inviting
  a second one. Those are the `OPEN-ASK:` lines of the grant read. Wait on
  that ask's id and retry the call.
- **An answer applies in a fixed order**. The verdict is noted, the grant an allow
  carries is written, then the record closes. It carries the verdict and who
  gave it (`AgentsToolsEscalationApply`/`AgentsToolsEscalationApplyFinish`). A read that finds an apply stopped partway completes it from
  where it stands, rather than redoing it. An allow whose grant cannot be written is not applied at all. The note and the
  claim are given back, and the request stays open, read as `VERDICT:
  RETURNED` with the reason.
- **Attended only for an interactive Claude Code client**: `CLAUDE_CODE_ENTRYPOINT` `cli` or
  `claude-vscode`, no `MDAT_SESSION_UNATTENDED=true`, no spawn id. To admit a new surface, add it to the
  `case` in `AgentsHarnessUnattended` and in `sh-lib/client-hooks/permission-request-escalation.sh`. An
  unattended session never Writes/Edits the team store or session store.
- **The boundary is honest agents with an audit trail.** All of this is plain local state; `execute` can
  write any of it.
- **Targets are stored natural.** The record escapes `%`, newline, CR and edge whitespace only
  (`AgentsToolsPermissionEscapeRecord`); the grants file also escapes `,` and `:`
  (`AgentsToolsPermissionRecordToGrantField`). `AgentsHarnessRefusedTargetDecode` is the exact inverse,
  `%` last.

## 22. Test instruments

Each instrument states what it proves and its red recipe in its own header. What a maintainer must know:

- **The suite line is more than one lane, and the lane count comes from the pace a tool call finds.** Every run, of
  the whole suite or of named tests, waits its turn machine-wide, in arrival order (`AgentsRunQueueTurn`, ticket
  files under `$HOME/.agents/magic-team/suite-queue`, never under the package). A run then takes a lane, of as many
  as `$HOME/.agents/magic-team/suite-lanes` allows, and gives it back when it ends. The count is the machine's own
  ceiling: `suite-lanes/max`, else `MDAT_SUITE_LANES`, else 3. This workspace's own pace measure (`MDAT_TOOL_PACE_*`) can narrow it to one lane. A test whose header carries `## lane: alone` measures its own timing, so its run takes every lane while its alone tests run. A run has one worker unless `-w` is given. A lock taken by hand (`mkdir $MMDAPP/.local/temp/suite-run.lock`) shuts every lane, and so does the lock of a runner from before the lanes, which writes no `lanes: yes`.
- **A lane is given back once its own record names a run folder holding a receipt for every check it took the lane to run**, whatever its holder's process does then. That holds on lane 1 and on every numbered lane alike.
- **The lane's record carries `checks=` and `rundir=`**, written when the lane is taken and again when the run list settles.
- **Freeing a lane also takes that run's ticket out of the machine's line**, so no waiter stands behind a turn that never comes.
- **A lane read stays free of folder walks.** `AgentsRunLaneFree` runs on every wait pass, so the folder and the count come from the lane's own record. Its `tests.list` is read only where the record names a folder and no count.
- **Nobody sits on a wait.** A run that must wait for its turn, and was not given `--wait`, starts a run of itself
  detached, which takes its very ticket over, so the line keeps its order. The call then names the ticket and the run
  folder, and returns 75 with no result yet: `progress.txt` there fills as checks end, `summary.txt` comes once the run
  has ended, and `runner.log` holds its own lines. A caller that needs the verdict in the same call, as the retest drain
  does, passes `--wait`. `AgentsRunTestsNoWaitCheck` holds it.
- **The retest queue is machine-wide too**, beside the suite queue at
  `$HOME/.agents/magic-team/retest-queue` (`AgentsTools.MemberRetest.include`), shared by the live tree
  and every scratch copy. A session that changed something asks for what to retest and goes on:
  `--retest-queue` waits for no test. The tester takes everything that waits as one batch
  (`--retest-drain`), each test once however many requests named it, and who asked reads the outcome by
  its id (`--retest-result`). A request is `<field>: <value>` lines, put in place whole by one rename,
  and it stands in `waiting/`, then `running/`, then `done/` for seven days. The rename into `running/`
  is what makes it part of that batch and of no other. A changed test is covered by itself. Of any other
  file the queue takes the checks whose own text names that file or its basename. A file no check names
  gets a `no-cover:` line, and nothing runs for it. The result answers that same file with a `not-run:`
  line.
- **A check that guards an include names it on one `## Guards:` line in its own header, package-relative.**
  The retest queue finds a changed include by reading each check's whole text for that path or its
  basename, so any mention of it works. The line is what makes that mention a declaration a maintainer
  can find and keep. A check that guards prose names the behaviour instead.
- **The tester family is one thin stub per testing operation.** `DistroAgentsTools --tester-<operation>` is
  `DistroAgentsTesting.fn.sh --<operation>` and nothing else, for the 13 operations of the one list in
  `DistroAgentsTools.fn.sh` (`agentsTesterOperations`). A name outside it is refused with the list.
- **A test is a session of its own.** `AgentsRunTests.sh` hands a test nothing of the session it was started in.
  Every `MDAT_SPAWN_*` and `MDAT_SESSION_*` variable and
  `MDAT_CONVERSATION_THREADS` are taken out, and its session id is
  `rig-run-<test>-test-only`. So the suite gives the same result from
  a spawned member's session as from any other. `AgentsRunTestsIdentityCheck` is the test for this.
- **A run that stands still is ended with status 124.** The window is the test timeout, plus
  `--stall-margin` (120 seconds by default), plus the yield's whole budget of three 120-second
  phases. A run counts as standing still once nothing changes in its run folder for longer than
  that window. The yield is why: a run that gave its lanes up leaves its run folder unchanged while
  it waits. `summary.txt` then gets a `STALLED` line, and `stalled.txt` in the run folder names what
  never ran and what never ended.
- **A check that calls the advance lock take, the main loop or the console's
  control-thread start ends the control threads of its own rig**. It does so
  through `sh-test/check-fixtures/rig-control-threads.include.sh`
  (`rigControlThreadNotes`, `rigControlThreadsEnd`, called in its `EXIT`
  trap). The guard for this is in `AgentsSessionControlStartCheck`, which
  fails a check of `sh-test` that names any of these outside a comment.
- **A stand-in blocks on a pipe, never spins.** A rig process that waits with
  `while : ; do sleep 1 ; done` burns a wake-up a second for as long as it

  lives, and it lives past its check whenever the check is killed. It blocks on
  a read of a pipe instead, with the check holding the writing end
  (`sh-test/check-fixtures/rig-blocking-stand-in.include.sh`, `rigBlockingStandIn`): the
  kernel closes that end when the check's process ends, however it ends, and
  the stand-in exits by itself. No trap is relied on for it.
- **Four rig traps make a check lie.** A stand-in session needs `--session-id <id>` on its own command
  line, because the registry finds a session by it, and `bash -c 'sleep N'` alone execs the sleep and
  loses the flag: `bash -c 'sleep 600; :' <id> --session-id <id>` keeps bash in place

  (`sh-test/check-fixtures/manager-screen.live-rig.include.sh`). A liveness answer is served from
  `.local/agents/liveness/` for `AGENTS_LIVENESS_TTL` seconds, 30 by default, so a check that starts a
  stand-in and reads at once fails by timing: settle first, or read again. A scratch origin holds only the
  levelled packages, so a test that reads another package fails for no reason of the change: compare each
  failure against a run on live from the same hour. A new empty
  `.local/agents/spawned/.housekeeping.txt` breaks every "nothing else was written" assertion: treat it as
  baseline, or assert on content rather than on the file set.
- **A check run by hand stands in the machine's line of test runs.**
  `rigTempDir` (`sh-test/check-fixtures/rig-temp.include.sh`) takes a ticket in
  `$HOME/.agents/magic-team/suite-queue` before it makes its folder, the same
  line `AgentsRunTests.sh` stands in, so one check runs at a time however it was
  started. A ticket of the waiter's own session is no ticket ahead, which is why a check may start a suite and its own tests need no shared variable. **There is no switch to keep a check out of the line.** The check of the line runs against a rig with its own `HOME`, which is another line.
- **A place in the line is its run's, never a process's, and a place is given up rather than held by the gone.** A
  ticket carries `session=<session-id>`, the run's own id, and a `since=` second. Pids are never written on it: a number
  is given to another process, so a ticket naming one reads alive when its owner has long ended. A ticket standing ahead
  is given up, and taken out, when the workspace's records say its run has ended -- a spawn record settled, or a session
  store with the end marker -- and when it has held the line past `MDAT_SUITE_QUEUE_HOLD_SECONDS`, 21600 by default,
  however alive its run looks. A ticket that names no session at all was never written whole, and holds nobody's place.
  One naming `none`, a run the tooling gave no id, is judged by its age and beat alone, since no record of it exists to
  read. A run that waits writes a `beat` line each pass, and a beat that has stood still past
  `MDAT_SUITE_QUEUE_STALL_SECONDS`, 3600 by default, gives up its place: that bounds a holder that stopped working. A run
  holding a lane is running, not waiting, and neither bound judges it. The line says who holds it, from which copy, and
  for how long, and says so again when a place is given up.
- **A run refuses rather than waits for ever in the line.** It waits
  `MDAT_SUITE_QUEUE_LIMIT` seconds, 900 by default, then says in one line whom it
  waited behind, runs nothing, and gives its own ticket back.
- **The runner fails a test that leaves a process behind, and names it.** The
  slot keeper reads the test's tree and process group just before it ends what
  is left, and writes `leak-pids: <pid>...` and a `leak-pid: <pid> <command
  line>` for each, then exits 1. A rig that outlived its check therefore reports
  red and says what it leaked, instead of passing green.
  `AgentsRunTestsLeakCheck` holds it.
- **The runner's keepers run on the python this machine has, not the one on
  PATH.** `/usr/bin/python3` here is 3.9.6 and a rig may reach it first: its `os`
  has no `waitid`, and `os.waitpid` refuses `WNOWAIT` on Darwin. The slot keeper
  therefore reads an ended and unreaped leader from the process table (`ps -o
  stat=`), which works on 3.9 and on 3.14, on Darwin, FreeBSD and Linux.
- **A test signals a process it kept only through one helper**,  `sh-test/check-fixtures/rig-processes.include.sh`. The helper notes a
  process with when it began, and signals it later only while its pid is still
  that same process. Process ids come round within about a minute here while
  tests run, so a kept number can belong to a stranger by then. `AgentsTestSignalsCheck` holds the helper. It is also the guard that fails on
  a new `kill`, `pkill` or `killall` in the tests that is not on its list.
- **`AgentsHarnessContainmentCheck.test.sh` is wired into nothing** and runs only by hand. It tests
  `AgentsHarnessResolveDir` and `AgentsHarnessPathAllowed` together, in both polarities.
- **The manager screen's tests** here are every `sh-test/AgentsManagerScreen*Check.test.sh`, 31 of them, all
  through the driver `sh-test/check-fixtures/manager-screen.driver.py` and the stand-in dispatcher
  `sh-test/check-fixtures/manager-screen.tools.stub.sh`.
  The screen starts on Manuals (Help), so a screen check that needs the first root selected says `root dashboard`.
  `sh-test/check-fixtures/rig-distro-workspace.include.sh` builds the distro workspace a check needs for
  `ListDistroProjects`; `AgentsManagerManualReadCheck` is its first user.
- **A screen check passes against the stand-in dispatcher, so a dummy passes too.** Nothing in those 31
  checks calls a real operation, so they prove the screen's own drawing and nothing downstream. A real
  run is what finds a dummy: a clean `env -i` scratch workspace as
  `sh-test/check-fixtures/rig-retest-machine.include.sh` builds, a real pseudo-terminal, and a logging
  wrapper between the screen and `DistroAgentsTools.fn.sh`.
- **Diff checks hold a rewrite to its previous implementation**, kept only as fixtures in
  `sh-test/check-fixtures/*.legacy.*`: `AgentsWireStreamDiffCheck`, `AgentsHarnessJsonFieldDiffCheck`,
  `AgentsHarnessHooksDiffCheck`, `AgentsRegistryRowsDiffCheck` (also `--live-copy-from <workspace>`).
- **Reaching a gated harness path offline**: set the dummy `HARNESS_*` a stub sets, put a fake `curl` first
  on `PATH`, use a `.invalid` host. The resolved roots travel in the system prompt, so the recorded request
  body is the observation. `--intern-tool` reaches no endpoint, so the tool gate itself is observable.
- **Three ways a probe passes and proves nothing**. First, a control that runs a
  different command shape (`find -L -type l` reports only dangling links).
  Second, a rig that lifts functions and silently misses a dependency (exit
  127, empty output, success). Third, a fixture under `$TMPDIR` that the
  access roots refuse, stubbed past. A rig must relocate the gate onto its fixture (`MMDAPP="$rigTmp"`, or pass the
  fixture as the allowed root). Or it must use the granted work directories
  `$MMDAPP/.local/temp/team`, `.../member/<member>`, `.../task/<member>`.
- **`sh-test/AgentsSweepTimingInstrument.sh` asserts nothing** and is kept off `.test.sh` so no sweep runs
  it: `MMDAPP=<ws> sh-test/AgentsSweepTimingInstrument.sh [<latency> [<dms> [<clients>]]]`, `INST_KEEP=<dir>`
  keeps output.

- **A `.fn.sh` run by its relative path exits 0 and does nothing.** The file ends with a `case "$0"` guard
  that matches `*/myx/<package>/sh-scripts/<Tool>.fn.sh` and no other spelling, so a call made as
  `bash sh-scripts/<Tool>.fn.sh` from inside the package defines the functions, matches no arm, and exits 0.
  Call the bare function, or the absolute path, and read the output rather than the status.
- **A failing command inside a probe ends the probe, so guard it in place.** The harness shell runs bash under
  `-e`, so an unguarded `false` stops the run there and every section written after it is absent. An absent
  section reads as "nothing to report". Write `cmd || rc=$?` and read `$rc`, and read the output for the headings the probe promised, never for the ones that arrived.
- **`mark` refuses a scratch copy that is not live's text, so the recovery is a one-step window.** `DistroAgentsTestingApplyMark` refuses when the scratch file differs from live. Dropping the path's line from `changed-files.txt` and marking it again works only while the scratch still holds live's text: one edit after that recovery brings the refusal back, and the path then sits in neither list. Recover, then level and mark before editing again.
- **`level` has four behaviours, and only one of them is silent.** A marked file live moved under is `CONFLICT`, rc 1, the edit kept. An unmarked file that no longer matches its `levelled.sums` row is `EDITED UNMARKED`, rc 1, the edit kept. An unmarked file with no `levelled.sums` row is overwritten from live and the level still ends `LEVEL: OK`. A file live does not hold and no level put there is `new, unmarked`, and kept. Only the third is silent, so `LEVEL: OK` is no evidence that no edit was lost. The guard's predicate is the `levelled.sums` row, so a file no level wrote is outside the guard.
- **`plan` refuses an apply order that is not the changed list, and `mark` writes only the changed list.** `DistroAgentsTestingApplyPlan` returns 2 when `apply-order.txt` and `changed-files.txt` differ as sets, and `mark` appends only to `changed-files.txt`. A scratch carrying a marked file and no apply order therefore stops plan, and the two lines have to be made equal by hand before the next step.
- **A run with no watch left beside it is ended, and hands out no further check.** The runner's main shell holds its
  driver as a background job, and on each pass reads whether its own stall watch is still one of its jobs. A watch that
  is gone leaves the run with nothing to end it, so the shell ends the run through `AgentsRunStallEnd 0 gone`, which
  writes `watch-gone=yes` and `stalled.txt`, and the run exits 124. A worker hands out no check once that note is there.
- **The yield point's wait for a lane is bounded at `runYieldBound`.** A worker waiting for the mark to come off, or for
  its lanes to come free, stands at most 120 s. So a run whose every check holds its receipt and whose one worker
  stands there ends at that bound instead of standing for the life of the lane. `AgentsRunTestsYieldBoundCheck`,

## 23. Owner resolutions, 2026-10-30 and 2026-10-31

Standing decisions of the human-owner. Each holds until he changes it.

**Grants and places**
- A grant is declared as a directory, a workspace or a namespace. The index resolves every form to absolute paths internally.
- An ask is written and shown in place form, `<place>:<relative>/**`, named by the asking member's own grant. A name is never guessed back from a path.
- Declarations come only from the authoritative copy of a repository. A stray copy in another workspace never feeds grants.
- Every `keeper-*` holds standing write on its own workspaces and namespaces.
- The Bash working directory follows the live grant decision, the same as the file tools.

**Comms and Wait**
- A reply to a member's own post is always read. `replies:` stays beside `chat:`.
- The communication id of any message is its full pointer, `<driver>:<container>:<message-id>`, never the container alone. Slack is `slack:<conversation>:<ts>`, and email is `email:<account>:<message-id>`. The comms cache's `communication-channel-id`, Wait output, feeds, records and reply targets all use that one form.
- A read of a bot-started DM thread falls back to the bot on `thread_not_found`.
- A member posts under its own user token. The bot posts only for a member with none.
- A child's escalation reaches its caller through the parent's `owner:`.
- A session whose own chat, roster or log is newer than its spawn record is not ended.

**Changing the tooling**
- An include, a function or a variable is made only where it brings a gain, names a non-obvious gotcha that needs its comment, or holds real substance. One or two trivial basic lines, such as a path like `$MMDAPP/...`, are written inline wherever they are used. A wrapper around them costs speed, readability and maintainability, and adds coupling.
- A member's scratch goes in its session's `output/` folder, the only writable one. `.local/temp` is for temporary files, never a work folder.
- No member, tool or test ever creates a symlink. A delete or a copy that follows a link acts on the real tree behind it. A test that needs a tree copies it into its session's `output/` folder.
- The one approved exception is the ssh short-path link in `myx.distro-system/sh-lib/DistroImage.SyncScriptMaker.include`. That package's MAGIC.md says why it stays.
- Every tool except `DistroLocalTools.fn.sh` follows `myx.distro-system/sh-scripts/ListDistroDeclares.fn.sh`. That means the six-line validator testing `.local` at the top, and the context block only in the `.fn.sh` arm. `DistroLocalTools.fn.sh` is the installer and runs bare, so it is the one exception.
- A tool that calls its own family's context, such as `DistroDeployContext`, loads that context both in its function and in its `.fn.sh` arm. Any console can call the function, and the arm sets it at the root. One comment line in the arm marks it as special. A generic tool needs only SystemContext, which every console has.
- A change that replaces working code names what the old code does, what the new code does, and why, before it lands.
- A change goes through a sandbox and `DistroAgentsTesting.fn.sh --apply-tool`. A file a running session reads is never rewritten in place.
- **`--apply-tool` without `--repository` prints `LEVEL: OK` and levels nothing.** The default repository is
  `$MMDAPP`, which holds no `source/` in a workspace without the packages. `level` skips every package it
  cannot find live (`DistroAgentsTestingApplyLevel`) and still ends at `OK`. Pass `--repository` with the
  root that holds `source/`, and read the returned state rather than its success word.
- `DistroAgentsTools.fn.sh` loads its context at file scope. It is called as `Distro DistroAgentsTools`, by name, or by full path.

## Member installs are links, made only by the installer (2026-11-01)

- Each member under `.local/agents/members/` is a link into its skillset, made by `--install-skillset-symlinks`. These are installation links, not sandboxes.
- A sweep that removes every link under `.local/agents` removes every member install with it. No member can then be started in that workspace.
- Put them back with the installer, never by hand: `Distro DistroAgentsTools --install-skillset-symlinks --workspace <workspace>`.

## The CheckList gate (S22 items 3, 4 and 7)

- **A spawn seeds its executor's CheckList.** The spawn proxy writes the list once, after it fills the sandbox and before the member's first turn. The items, in this order, are: the `- ` lines under `## Formal task` in the text the spawner gave (the brief, or the tracked item); the numbered items of the one epic feature that text names, by an epic file it names and the feature id after the word `feature` (S24.19), which seeds nothing when either is absent; the duties of its routine, one for each step of its Opening steps, Steps and Closure steps in the order the routine is read (a numbered `**name**` line, or the deepest heading of a group); and one for each `--checklist-item <text>` argument. A work-duty's routine gives none, because a duty is a loop that no list can finish. Every item is pending. The seed adds an item whose text the list does not hold. It never closes, rewords or moves a line it finds, so a second spawn in the session adds nothing. `sh-lib/session/AgentsTools.CheckListSeed.include` holds it. The heading and the `--checklist-item` argument are names the owner has not yet approved. A tracking document's own contract section joins when a contract declares one.
- **A dismissal wins over the list.** A dismissed session ends on its plain reply, whatever its CheckList holds. The quit nudge is for a session that is not dismissed. The items stay beside the session as its state, for the reviewer.
- **A list that stops moving gets one message.** A run whose own list has not changed for 30 minutes, with at least 15 tool calls other than Wait since, is given one plain message as its next chat message. It is given at most once per 30 minutes, and a list write resets both the count and the clock. The clock is the list's own modification time, and the half hour is kept in `checklist.nudge` beside it. `AgentsHarnessCheckListNudgeWanted` in `sh-lib/harness/AgentsUniversalHarness.sh` holds it, and `sh-test/harness/AgentsHarnessCheckListNudgeCheck.test.sh` is its test.
- **A long tool returns a handle at its own window.** The table is `sh-lib/harness/AgentsHarnessToolWindow.include`. `sync` and `async` override it. A tool that blocks by design carries no row.

## The queue, the liveness and the duty's inputs (S23, S4)

- **The cap counts registry rows, never the process table.** `AgentsToolsRegistryRunningRows` counts this host's rows of the spawned-sessions registry whose record names them `spawn-started`, whose state column reads `running`, and which carry exactly 17 columns, one place for each spawn-id. A row of another width counts nothing, since its columns past a value holding a space are its own. It answers 0 where the workspace has no registry or the host name does not read. The cap is `SPAWN_LIMIT` of the team scope, `MDAT_SPAWN_LIMIT` over it, and `agentsSpawnLimitDefault` (12) where neither names one. A value of 0 is no cap. `AgentsToolsSpawnLimitReached` prints `<running> <limit>` where the cap is reached, and returns 1 where it is not. Its optional first argument is the board item the start is on, so an item marked `emergency` is never held. The scheduler gives it the pending item it starts, and the spawner gives it `MDAT_SPAWN_START_ITEM`. `AgentsSpawnLimitRegistryCheck` holds the number, the population, the settings, the emergency exemption, the absent process-table read and the empty registry. `AgentsSpawnQueueCheck` holds the queue. Both seed their store through `sh-test/check-fixtures/spawn-limit.rig.include.sh`.
- **The CheckList is also the queue.** At the cap a `--spawn-session` makes no spawn. `AgentsToolsSpawnQueue` files the request as an inquiry in magic-coordinator's inbox and adds an item naming it to the CheckList of the coordinator's running work-duty. The call prints `SPAWN_QUEUED=true`, `SPAWN_QUEUE_ITEM` and `SPAWN_QUEUE_CHECKLIST`, and exits 0. A work-duty's own start, a start that joins a session, and a start whose own board item carries `mark: emergency` are never queued.
- **The schedule's pending start meets the same limit.** `AgentsToolsScheduleStartPending` asks `AgentsToolsSpawnLimitReached` once, when an item is ready to start. At the limit it moves nothing and starts nothing, so the item stays in `board-pending`, which is the queue. It starts the first item of its order: emergency, then urgent, then the rest, each tier oldest first by the stamp in the file name (`AgentsSchedulePendingOrder.awk`). `AgentsStartPendingLimitCheck` holds it.
- **A hold stops new work and nothing else.** With `holding` set, the pass still runs `AgentsToolsScheduleWorkDuty` and `AgentsToolsScheduleIdleRunsEnd`. A dead duty is closed, a live duty keeps its lifetime rule, and a finished run is told to go. Only magic-coordinator's duty starts, and only while the board has news (`AgentsToolsScheduleBoardDemand`), so a handback is reviewed. `AgentsScheduleHoldFloorCheck` holds it.
- **A parent adds to its executor's CheckList.** The CheckList tool takes `append` (item texts), `member` and `session`. The caller's session must be the `parent-session-id` of the named session, and `member` its executor. With no `session` the items go to the caller's own list. They are written pending, under a lock, to the end of `<member>.checklist.md`, and noted in `<member>.checklist.md.added`. The owner's next whole-list write keeps any of them it was not shown, and its next read clears the note.
- **Liveness is a cached reading.** `AgentsToolsLivenessOf <spawn id> [<record>]` prints `alive`, `gone` or `unknown`, rc 2 for unknown. `alive` and `gone` are kept in `.local/agents/liveness/<spawn id>` for `AGENTS_LIVENESS_TTL` seconds (30). Unknown is never read as gone, so nothing closes or restarts on it, and never as alive. The duty scan, the stale close of a duty record and the board item holders ask it. A holder whose run is gone holds nothing. The loop's work-duty step closes a duty record whose run and supervising shell are both gone, so the restart rule reads an end.
- **A handback addressed to the duty is a ready input.** The work-duty scan lists the review items with `review-by: <member>.work-duty.routine` under `## Handbacks ready for the duty` and a `# ready: <N>` line. A Wait on `scan:work-duty` returns with the report again while N is above 0, until the duty takes the item out of review.
- **A context refusal withholds tool results.** The harness records each tool result of a leg. A refusal for length withholds the results of the round that overflowed, and a refused summarise round is asked again once with every result withheld. A withheld result is a notice that the call ran.
- **A duty's start does not wait for Slack news.** The spawner marks its real run of a scan `MDAT_SCAN_AT_START=1`, and the duty scan then reads Slack once with a one-second window. A Wait's own scan keeps `WAIT_COLLECT_SECONDS`.
- **An epic is a vault item, and any member reads it.** `vault-item.epic-blueprint` is the vault's type for an epic, written by `--upsert-vault-epic-blueprint` as `epic-blueprint-<date>-<matter>.md`, and `epic` keeps its shape. `AgentDispatcherTools --epic-read <epic-file|epic-item> [--feature <id>]` and `--epic-list [<folder>]` serve any member: a vault epic blueprint's bare name, or a path under a `todo-sketchpad` folder with no `..` part. `--epic-update` stays magic-coordinator's, and writes a vault item through `--upsert-vault-epic-blueprint`, so its contract check and its commit happen at that one write.
- **A run's words are one word each (S27.4).** The `live` column reads `running`, `gone`, `remote` (the record names another host) or `unknown` (it names no host or no run). The `state` column reads `thinking`, `tool`, `waiting`, `idling`, `parked`, `finished`, `failed` or `unclosed`, plus `starting` for a run its start has not yet shown. A run on another host with an open record reads `unclosed`. `AgentsToolsRegistryMeasureRows` derives both, and `AgentsToolsRunDeriveState`, `AgentsToolsRunDeriveStateFromSet` and the legacy fixture of the diff check must give the same words. `idling` is a Wait whose sources are all the floor: `AgentsWaitActivityIdle` rewrites the run's `tool Wait` mark as `idle`, and the harness's idle-wait writes `idle`. A session's own state words (`running`, `waiting`, `awaiting-review`, `unknown-foreign`) are the console's and stay. The `ListAgents` filter `running` keeps every row whose `live` is `running`, and the `waiting` ones.

## A session's root message shows its end (S6.37)

- **The marks go on the session's root post, never on a tracking post.** The root is the one `sessions/<session>/session.thread` names, and a thread of the event-track conversation is refused by `AgentsToolsSpawnProxyRootMarkTarget`. The event-track end post keeps its own `checkered_flag` and is a different fact.
- **One close places them, and a second adds nothing.** `AgentsToolsSpawnProxyRootMarks` is called from `AgentsToolsSpawnProxyCloseSandbox` after the first close that succeeds. The settled guard at the head of that function is what makes a reopen-and-close react to nothing.
- **`checkered_flag` when no run of the session is left, and the tick or the stop sign by its outcome.** `white_check_mark` where every record of the session closed `spawn-succeeded`, else `octagonal_sign`. A run still open withholds both.
- **What Slack took is `root.end`; what it refused is `root.want`.** A reaction that fails leaves the want whole, and `AgentsToolsSpawnProxyRootMarkRetry` places it again from the advance pass over dead records. The session's control thread asks it at every tick, so a rate limit costs the mark a tick and never loses it.
- **A restart or a resume clears them.** `AgentsToolsSpawnProxyRootMarkClear` runs on a start that names `restarted-from` or a resume, taking both marks off and cancelling a want nobody placed.
- **A pause is separate state and its own reaction.** `double_vertical_bar` while `sessions/<session>/paused` stands, asked at every tick of the session's control thread, and removed once that file is gone. `root.pause` says what the message currently carries.
- **A mark is never an arrival, and no member spends a round on one.** The root post carries `[tracking: session-root]`, so `AgentsTrackingDrop.awk` drops it whole and its marks with it, `AgentsSessionChatImport.awk` records it as `history` for every floor, and `AgentsWaitOwnPostReplies.awk` reports a reaction set only for a post the member itself made. `sh-test/session/AgentsSessionRootMarkReadsCheck.test.sh` pins the three, with controls that show each reading able to see the root when the mark is not there.

## A wait's first look reads from the run's beginning (S6.39)

- **A post never looked at starts at the run's own beginning.** A record line's thread and conversation floors are `-` until a first look, and that look read from the post's own ts. What stood after the post but before the run began was handed over as new and took a seen `eyes`: 373 of 373 claims written on MDV on 3 November were for messages over six hours old, and 684 of 813 on MEL. `AgentsWaitRepliesStart` (`sh-lib/wait/AgentsTools.MemberWaitReplies.include`) reads the launch marker once a wait, and the look starts there where the post is older. A run launched through no marker keeps the floor its line carries.
- **History is dropped, work is not.** A message after the run began is still returned and still marked, and a later look returns what arrived while the run worked. `sh-test/member/AgentsWaitRepliesFirstLookCheck.test.sh` holds both directions, and the react log below.
- **The seen path logs one line an attempt**, `comms-slack-react.YYYY-MM.log` beside the send log: `<stamp> <member> <target> <identity>:<account> <ok|failed> <reason>`. A mark that fails leaves no claim, so this log is the only record of it.
- **The second identity is spent only where it can help.** `AgentsToolsSeenHopeless` lists the reasons no identity of ours can change, `already_reacted` among them; the react path stops after the first failure for one of those instead of calling again as the bot.

## A session or a run is paused (S19)

- **The flag is one file, and its folder is what it holds.** `sessions/<id>/paused`, one line of `<when> <by>`, written by `--manager-session-pause` and removed by `--manager-session-resume`. A session's own id in that folder holds every run of it, and a run's own id holds that run alone. `sh-lib/session/AgentsTools.SessionPause.include` is its one home: `AgentsToolsSessionPauseHeld`, `AgentsToolsSessionPauseOwn`, `AgentsToolsSessionPauseWait`, and the set and clear.
- **Every point asks the run and its session, and there is one loop.** `AgentsToolsSessionPauseOwn` asks the harness's own run id and the coworking session it joined, so no point restates the chain; `AgentsToolsSessionPauseWait` is the 5-second look, shared by all of them.
- **The start of a call and its exit are different pauses.** Read and Wait hold at their START, so a paused run reads nothing while it holds. SendMessage, SubagentHandback, Bash, WorkspaceContextExecute, Write and Edit hold at their EXIT, so the work is done and its result waits. `execute` (`--intern-mcp-execute`) is checked at its start and then REFUSED with PAUSED, exit 75, so nothing ran and the run calls it again.
- **`paused` is a state word of the registry, never a busy one.** `AgentsToolsRunDeriveState`, `AgentsToolsRunDeriveStateFromSet` and the one awk pass in `AgentsToolsRegistryMeasureRows` all read it before the activity mark, for a live run only, at the same two ids the park mark is read at. A held run is therefore never `stuck`, `dead` or `idling`, and the console counts it apart: `sessions-paused` and the session's own `paused` state.
- **Nothing ends a held run.** `AgentsToolsSessionControlRelease` turns away from a run a pause holds and drops its release mark, so the closing time counts again from the resume. The control thread's own judging keeps the session `running`, so no thread calls it finished.
- **Two marks wait on it, and both are wired to this file.** S6.37's `double_vertical_bar` (`AgentsToolsSpawnProxyRootPauseMarks`) and S13.18's `paused=yes` with its `waiting` verdict (`AgentsSuperviseScan`) ask the same flag, and neither keeps a copy of its path.
- **A pause is said where its members read it.** The operation writes one block into the session's chat file as `console`, and the work-duty scan prints one `PAUSED:` line naming the session.

## One team-data committer, runs that nobody ends, one audit log (S12.4, S5.6, S12.5)

- **A writer of the team data runs no git.** `AgentsToolsTeamDataCommitPaths <context> <path>...` leaves one entry file in `team-data-commit/` of the store's git directory. It starts the thread where none lives, and asks it through the store's `request.fifo` (the shared on-demand thread, below). The thread takes the entries oldest first, commits each as its own commit, and pushes once. A lock another writer holds can no longer fail a write. A thread that cannot be started leaves no entry unseen: the writer commits in its own process.
- **A close that cannot be recorded drops its own commit, never another writer's (S12.10).** `item-upsert` stays outside the thread, so it commits in its caller and discards that commit when the close then fails. That discard was `git reset --soft HEAD~1` with no test of what HEAD was, so a commit another writer made in between was the one dropped. `AgentsToolsItemUnlockKeep` and the sync-failure arm now read HEAD's subject first, and reset only where it is this call's own commit message. Measured in the live store on 2026-11-04: `board/review/.unseen-dispatch-20261103T225226Z-spawn-proxy-68534-637d5076.md` was committed at 04:30:28 and dropped by such a reset one second later, and reached no commit for the next 50 minutes. `sh-test/team-data/AgentsCloseKeepsOtherCommitCheck.test.sh` holds it. Not fixed here: the close's own commit stays on the branch below the other writer's, so the history keeps a close whose note was put back.
- **The thread is one a store.** Its lock is `thread.lock`, holding `<pid> <start>` (`AgentsTools.ThreadLock.include`, which the three older threads do not use yet). It ends by itself once no request came for `MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS` (60), and it gives the lock back first. A request left in that moment starts it again. `thread.log` is cut back to 64 KiB when it passes 128 KiB. `--intern-team-data-commit --one` makes one pass, for a check.
- **A failed commit stays owed.** `AgentsToolsTeamDataCommitPathsNow` keeps the paths in `.local/agents/team-data-commit.owed`. The thread runs the same pass once a second with no request, so the debt is tried again every 30 seconds, and it does not keep the thread alive. A path that is gone and that git never knew is left out of a commit, since it fails the whole add, and so is a path that changed nothing.
- **Path lists reach git on stdin.** `add`, `commit` and `rm` take them by `--pathspec-from-file=- --pathspec-file-nul`. `diff --cached` and `status` take no such list, so each reads the folder whole and one awk keeps the paths asked for. Git is asked once per folder the paths sit in, with `ls-files`, `ls-tree HEAD` and `check-ignore --stdin`, and one awk pass classes every path. So a list of any length commits, and the git calls grow with the folders, not the paths. `AgentsTeamDataWritersCommitCheck` holds a list past the limit.
- **A resync settles the writers before it moves the tree (S12.4).** The store's checkout is also its writers' work tree, so a writer's file waiting for its commit is an uncommitted change to it. Git refuses to move a tree that holds such a change to a file origin changed too, which is how a duty start met `LOCK_UNCHECKABLE` and a retry a minute later passed. `AgentsToolsAdvanceCloneSync` calls `AgentsToolsTeamDataSettle` first: it asks the thread to commit what waits and holds for its answer, then commits anything still waiting itself. A store with nothing waiting costs one `git status`. A sync that still fails is a merge to settle, as the close push settles one, and the sync runs a second time. `sh-test/team-data/AgentsTeamDataResyncRaceCheck.test.sh` holds it. A head that moved under the pull, where a writer's commit landed between the sync's fetch and its merge and git says "fetch updated the current branch head", is a writer's transient of the same kind: the sync runs again, up to five times two seconds apart, before the failure is reported.
- **The store's own `.local` is no team data.** A data folder with no repository of its own, inside another repository's work tree, is not that repository's: `AgentsToolsTeamDataCommitPathsNow` commits nothing where `MDAT_DATA_ROOT` is no repository root. A path under the store's `.local` is refused too, unless git already tracks it, so an existing stray leaves through the same step and no hand git is needed. A check rig lives under `$MMDAPP/.local/agents/scratch`, and `rigTempDir` refuses a `MMDAPP` that is the team-data store or inside it.
- **`MDAT_TEAM_DATA_COMMIT_THREAD=off` commits in the writer's own process.** `AgentsRunTests.sh` sets it, so no check starts a thread. The check of the thread unsets it. `MDAT_TEAM_DATA_COMMIT_WAIT=yes` before the call holds the writer until the thread has answered its request, for at most 30 seconds, and past that the commit is made in the writer. `board-trash` uses it, since the history of a file must be made before the file goes.

## The on-demand thread (S12.11)

- **One thread a task, started on demand and ended on idle.** `AgentsTools.OnDemandThread.include` holds four functions and knows no owner: `AgentsToolsOnDemandThreadStart <folder> <operation>...`, `AgentsToolsOnDemandThreadAsk <folder> <bound|-> <field>...`, `AgentsToolsOnDemandThreadRequest <folder> <bound> <operation>... -- <field>...`, and `AgentsToolsOnDemandThreadServe <folder> <idle> <handler> <tick|-> <once|no>`. The owner supplies the handler (one request's work) and the tick (a second's work with no request). The team-data committer is the first use; the write-up for a later one is `s12-11-on-demand-thread.form.md` in session 61538551's sandbox.
- **A caller asks through `Request`, and the restart is that one function's.** It asks, starts a thread where none answered, and asks once more: a caller keeps no retry loop and no reply fifo of its own. It prints the answer, rc 0, and prints nothing with the reason on stderr where no thread answered, rc 1. The operation to start stands after the bound and before `--`, and the request's fields after it, so a field and an operation word never stand in each other's place.
- **A request is one line of tab-separated fields, and the caller's own reply fifo is its last field.** A field of `-` asks for the work and no answer. The start holds `request.fifo` open read-write before it forks, and hands that descriptor to the thread, so the fifo is never without a holder and a request written the moment a thread is born waits for it. A reply fifo is opened read-write by its caller, so a caller whose thread died cannot hang either.
- **The loop reads one second at a time, because bash 3.2 refuses a shorter read.** `read -t 0.3` is `invalid timeout specification` on 3.2, and a TERM trap fires inside a one-second read but not inside a read of a minute. So `Serve` reads `read -t 1` in a loop and tests the idle bound and its lock every thirtieth pass.
- **Descriptor 3 is always open, at `/dev/null` except while one request's answer is served.** A handler writes its answer to `>&3` and never tests whether anyone is there. That is why a fire-and-forget request needs no second branch in the owner's code.
- **A request the thread cannot answer costs the caller its wait, never its work.** A caller that wanted an answer falls back to doing the work itself when none arrives in its bound. The team-data writer commits the entry in its own process, and the thread's own tick is its own pass, so the entry would commit within the second anyway.
- **An answer ends with the terminator line `.`, and the thread writes it.** A caller reads lines until it, so an answer of several lines arrives whole. The terminator alone is a served-and-empty answer: rc 0, nothing printed. A caller that reads neither is told nobody answered in its bound, rc 1 with a line on stderr, so the three outcomes separate. The terminator belongs to the thread, never to a handler, so a handler that says nothing still ends its answer. A request field holding a tab or a newline is refused, because a request is one tab-separated line.
- **The idle bound belongs to the thread's folder.** `Serve` writes the bound in force to `thread.idle`, and a start over a living thread reads it and reports it: `alive <pid> bound <n>s in force, this start discarded its own`. A start can no longer claim a bound its own call would have set.
- **The four older threads are self-pipes, so they do not move here.** Each holds a pipe of its own that nothing writes, so a long read is woken without a process. There is no request, no owner handler and no second caller. The assessment the epic asks for is recorded: the pattern does not apply to those four. A caller and its thread on different hosts are not supported either, and a use that needs it is a new piece of work.

- **The writers that stopped running git** are the board ops that committed in their callers: upsert, move and edit, `member-inbox-upsert`, `inbox-to-processed`, `board-rename`, `board-trash`, `item-rename` and the final GC. Three groups still run git in the caller, and the owner rules on them. `item-upsert` stays, since its commit, its push and its read back are one lock protocol: it runs its `add` and `commit` again for ten seconds while another writer's `index.lock` stands. `--commit-pending` and the pushes of the closes, the main loop, the collector and the set-up stay as they were: they serialise on the push lock.
- **A run its item no longer wants is ended by the control thread of its session.** A tick that reads in full asks `AgentsToolsSessionControlRelease` (`AgentsTools.SessionControlRelease.include`) about each live run. A run whose dispatch item is in processed or archived, or waits in review past `REVIEW_WAIT_LIMIT`, is ended once `SESSION_CONTROL_CLOSING_SECONDS` have passed since the thread first saw it so. A run that another run needs is not ended. The thread starts `--intern-session-control --release` apart from the tick, which kills the run as the console does, under the name `session-control`.
- **A killed run's open record is closed by the thread.** A record with `killed-by` is no death and asks nobody. A supervising shell that lives past the closing seconds without closing the record counts as none: the run is a death then, as one with no shell is. The thread closes that record itself as an ordered end, and asks nothing about it.
## Three run-lifecycle rules (S5.2, S5.4, S5.5)

- **A closed session's leftover processes are closed by the advance pass.** A detached command a run started is kept in
  its session's `processes/`, and nothing ended it when the session did. `AgentsToolsAdvanceSpawnHousekeeping` walks the
  folder of each session whose rows say nothing is alive, and signals each process only while its pid is still the one
  whose start is kept beside it, its group first and then the pid. A `.closed` mark with the two byte counts keeps the
  next pass from signalling a number again.
- **An addressee with no live run is said where the message is sent.** `AgentsToolsCommsSlackUnreachableReport`, called by
  both send paths, prints `SENT_MESSAGE_UNREACHABLE_MEMBERS=<member>...` for every addressee whose records show no live
  run. It names no sender and changes nothing about the post: the message stands, and that member reads it at its next
  start.
- **A start's read of the member's incoming is bounded.** `AgentsToolsIncomingSyncBounded` gives the read
  `SPAWN_INCOMING_SYNC_SECONDS` (20 by default, 0 for none) as the leader of a group of its own, and the spawn goes on
  without it once that has passed, saying so. Its notes are read at that member's next scan.

- **Every harness writes one audit log.** A harness that keeps its context writes the lines of each new record as the record is kept (`AgentsHarnessContextFeed`), to the transcript and to the event-track feed, from the one reader `AgentsHarnessContextTranscript.awk`. Its milestones only commit. A tool line names the tool without its `mcp__<server>__` prefix, for both writers.

## The schedule as a service thread (S12.12)

- **The schedule runs in a process of its own, on the shared on-demand thread.** `--intern-schedule --run` serves `AgentsToolsScheduleThreadPass` (`sh-lib/schedule/AgentsTools.ScheduleThread.include`), the schedule's steps (`AgentsToolsScheduleLoop`) and the board's dependencies (`AgentsToolsBoardDependencies`), on the one thread `AgentsTools.OnDemandThread.include` gives. `--one` makes one pass and ends, for a check by hand. Its files are in `.local/agents/schedule-thread/`: `request.fifo`, `thread.lock`, `thread.log`, `thread.wanted` and `thread.asked`. A `--run` claims `thread.lock` at its head, before it opens that log, so one workspace runs one schedule thread and a second start refuses on its own stderr with the holder's pid.
- **The passes are minutes apart, and the includes are parsed once.** A pass runs when `MDAT_SCHEDULE_PASS_SECONDS` (180) have passed since the last one, so with a morning review at 09:00 and grooming at 09:00 a rig's schedule is checked within a few minutes of its time, and the cost of a rig that does nothing is one pass every three minutes. The includes a pass needs are read once, at the thread's first pass, and the variables survive between passes: that is the profit over the main loop's iteration, which parses them at each turn.
- **One ask starts it, and the ask is throttled.** `AgentsToolsScheduleThreadAsk` is the only way it is started or put back. It reads `thread.lock`, answers `alive <pid>` where the process it names still lives, and otherwise starts the thread. It looks at the lock no more than once in `MDAT_SCHEDULE_ASK_SECONDS` (300), so a place that asks often spends one file test. It says one line: `off`, `waiting`, `alive <pid>`, `started <pid>` or `failed - <why>`.
- **Three places ask, and none is a watcher of its own.** A session's control thread asks at its read in full, which comes once a minute at most. That is S12.12's "logically cheap place", as that same thread and the spawn path start the communications reader.
- The spawn proxy asks at a start, so a rig where nothing else runs still starts its schedule at its first spawn.
- The main loop asks at each iteration whose configuration check passed, and runs no schedule step of its own.
- So a live session keeps the schedule running, an ended duty is put back by the next ask, and a rig with no session and no main loop runs no process of it.
- **It ends on idleness and is put back by the next ask.** No pass asks for itself, so the shared thread's own bound ends it once no ask came for `MDAT_SCHEDULE_IDLE_SECONDS` (600), and the next ask starts it again. A pass that starts a routine through the spawner is unaffected by that end: the start is a detached spawn of its own.
- **`MDAT_SCHEDULE_THREAD=off` leaves the steps in the main loop.** With it off, `--intern-main-loop` runs `AgentsToolsScheduleLoop` in its own process at each iteration, as it did before. `AgentsRunTests.sh` sets it, so no check starts the thread, and `sh-test/check-fixtures/rig-schedule-loop.include.sh` sets it in its own rig. The check of the thread unsets it, and ends what it starts.
- **What rides with it, and what does not.** The board's housekeeping and the source collector already have a caller outside the loop: `AgentsToolsRegistryHousekeepingDue` starts the advance housekeeping and the pending-reply collect from any registry read, and `AgentsToolsCollectThreadCheck` starts the collector from any scan. So they do not stand still with no loop, and the schedule's thread carries neither. The steps that only the loop ran, and so stood still with it, are the schedule's own, and those are what the thread now runs. `sh-test/session/AgentsScheduleThreadCheck.test.sh` holds the operation, the pass, the ask, the kill and put-back, the interval, the off switch and the loop's two modes.

## A tool's context is loaded in both its function and its arm

- **A console sources the context file and calls the function, so the `.fn.sh` arm never runs there.** That is why a family context is loaded in two places: the function serves any console that calls it, and the arm sets it at the root of a tool run bare. `DistroDeployContext` is the shape. One comment line in the arm marks it as special. A generic tool needs only `SystemContext`, which every console has.

## The typed vault write and the plain-document contracts

- **The typed vault write stamps a frontmatter block that two contracts forbid.** `--intern-op-vault-item-write` writes `type`, `document-contract`, `from` and `date` through its header ops (`AgentsTools.InternOpVaultAudit.include:142-143`) on every typed create. `vault-item.planning` and `vault-item.tracking` each state at their own line 30 that the document "carries no `---` block, and names no `document-contract`". So a `planning-*` or `tracking-*` item written through its typed op lands with four `contract-unknown-key` rows and one `contract-frontmatter` row, and no write path satisfies the contract. Measured 2026-11-12 in a copy of this tree: the two ops answer rc 0 and the name stores, so the fault is the stamped block, not the operation. A new vault kind whose contract wants a plain document needs a per-kind stamping list, or a frontmatter block in the contract.

## The team-data pull: settled writers, and no refusal over a file it did not write (S12.4, task-20261113T1619Z)

- **A pull settles every writer before it moves the tree.** `AgentsToolsTeamDataPrepareSync` asks the one commit thread to commit what waits, then commits anything still waiting itself, so a path any member's run left uncommitted is a commit and not a refusal. It then reads what origin moved and carries every one of those paths this store still holds uncommitted, untracked ones included, as this store's own commit. A path this store's own rules will not commit is named in one line, and nothing is moved over it.
- **A pull that stopped on a conflict is settled and run again.** `AgentsToolsTeamDataMergeAgain` takes origin's branch and settles the conflict inside the file, as the close push already does, and the pull runs once more. One item both sides changed no longer leaves the store behind its origin.
- **The audit log family is out of the tracked set.** A live session appends to `audit/<month>/*.log` for its whole run, so a tracked one is dirty whenever any session runs and the set rotates each pass. `AgentsToolsTeamDataAuditUntrack` commits whatever those logs hold, takes them out of the index with `git rm --cached`, and writes `audit/**/*.log` into the store's own `.gitignore`: the files stay on disk, their history stays in the branch, and no pull moves them. A store that tracks no log is left untouched.
- **The removal lands after the merge, never before.** A log both sides appended is merged line by line first, so the crossing loses no line, and only then does the family leave the index. A removal done first turns the two sides into a modify/delete conflict the merge settle cannot work, and origin's copy wins over the local one.
- **Every caller pulls through one function.** `AgentsToolsTeamDataSyncWithRemote` wraps myx.common's `git/cloneSync`: the settle and carry first, cloneSync's own pull and push, the settle-again and the untrack after a pull that landed. The board resync in `AgentsToolsAdvanceCloneSync` and the read-back sync of `item-upsert` both come through it, so one rule holds at every caller.
- **A landed write is never reported as a failure.** The read-back sync of `item-upsert` runs through the same wrapper, so another member's uncommitted path, or a session's own append to a log, no longer makes a write that stands on origin read as `LOCK_UNCHECKABLE`.

## For magic-developer

- **A rig that copies this package alone fails every send, and the failure names a settings variable.** The copy's own siblings are invisible from that error, so the list below is the one thing a rig needs and cannot learn from the message. The general rule is `magic-developer/reference/code-craft.md`, "A check is code, and it is proven by its red".
- **The packages this tree names** are `myx.distro-.local`, `myx.common`, `myx.distro-system`, `myx.distro-source`, `myx.distro-deploy` and `myx.distro-remote`. A count of files naming a package says nothing of the send path, so which of them a send specifically needs is unread.
- **A cache folder of a direct conversation resolves through `AgentsToolsCommsCacheSlackDir`, and `AgentsToolsCommsCacheDir` names another folder there.** The generic call drops the reading account, so a DM resolves to `slack-<dm id>`. The real folder carries that account first: `slack-bot-<dm id>` as the bot, and `slack-<account user id>-<dm id>` as a member account. A rig that seeds the generic path seeds a folder no reader opens, which is why `rigOwnerCommsState` seeds through the slack-aware call. Measured 2026-11-23 01:35 +0200, at `sh-lib/comms/AgentsTools.CommsCache.include:24` and `:35`: a channel agrees under both calls, and both DM forms differ.

## A retest by name, and the `--project` that widens it

- **`--retest-queue --project <p>` adds every test registered for that project.** A test named on the command line is queued beside them, never instead.
- **The request takes them from the testbed, not from the argument.** `AgentsToolsTestbedProjectTests` supplies them, and each name it prints is appended to the request.
- **The help does not say so.** `DistroAgentsTesting.fn.sh --help-syntax` prints `[--project <p>]` after `--why`, in the shape of an option that narrows.
- **A retest of named tests therefore carries no `--project`.** Name the tests and stop. The tester's next batch runs everything the request holds, so the project is paid for there.
- **A project with no registered test refuses the whole request.** Named tests are refused with it, and nothing is queued.

## A state note's patch is matched against its body, not a read-back

- **A patch anchor is matched against the stored body, so a count taken over a read-back capture answers about the capture.** `--get-inbox-item` writes `SystemContext:` lines ahead of the document, then its frontmatter. A line number, a length or an `old` count over that output is not one over the body the patch is applied to. Measured on `note-20261020T000000Z-work-duty-state-and-lock.md`, 2026-11-18: an anchor asserted unique over the capture was refused as `old text not found`, then as `matches 3 times` once shortened.
- **Anchor on one line, then read the body back.** The one-line anchor landed first time. The multi-line forms built from the capture did not. `--edit-patch-from-stdin` takes a JSON array of `{"old", "new", "replace_all"}` and applies each in order, so a multi-step repair is one call.
- **`--header:` and `--edit-patch-from-stdin` are mutually exclusive.** So are `--from-file`, `--upsert-from-stdin` and the patch mode. A call naming two is refused before anything is written.

## The P4 duplicate class compares invocation text, so a copied `.awk` file is invisible

- **What the class reads.** `sh-test/solid/AgentsSolidBreachScan.sh:219` selects every file whose `awk` invocation opens its program quote within 40 characters. The reducer at `:220` reads each selected file whole and walks the quoted program on to its closing quote, so a program split over several lines is one row, keyed on the program text alone. The argument list after the closing quote plays no part, which is epic S1's own words for `duplicate`: the same awk program in more than one file. Re-measured 2026-11-26 16:29 +0200.
- **A program's opening quote within 40 characters of the word `awk` is the shape of an inline program.** That bound keeps a program held in a variable out of the class.
- **So it reports one thing: the same awk program written in two `.include` or `.sh` files.** A `.awk` file holds a program, and the selection never takes one, so this class has nothing to match in it.

## The P5 fabricated class reads a literal store path

- **The P5 `fabricated` class reads a literal store path, so a path built in a variable is never a row.** `sh-test/solid/AgentsSolidBreachScan.sh:210` selects `>` or `mkdir -p` followed by `system-index`, `/board/`, `/inboxes/`, `/vault/`, `distro-declares` or `distro-projects`. A check that writes `rigBoard="$rigTmp/data/board"` and then `> "$rigBoard/running/x.md"` prints nothing. The pattern also names no session or spawn store.
- **The store rule exempts a word ending `sh-lib`.** `word !~ /sh-lib$/` at `:176` is what keeps a load of board code out of the `foreign-store` rows. `sh-test/solid/AgentsSolidBoardLoadCheck.test.sh` holds it, and its red arm removes that exemption.

## A load covers a call only in its own branch

- **A load covers a call only where it sits before the call and in the call's own branch or an enclosing one.** A load inside an `if` block, a `case` arm or an `else` reaches that branch's calls alone. It never reaches a call after its `fi`, or a call in a sibling branch.
- **A file that defines a function runs its file-scope `if` block at load, so there its load covers the whole file.** A fragment defines no function, is sourced inside a function, and its blocks are branches.

## One frontmatter headers reader for the whole package

- **One frontmatter headers reader serves the whole package.** `sh-lib/core/AgentsFrontmatterHeaderValues.awk` prints the first line of each named key of a file's first frontmatter block. It prints one value a line, and an empty line for a key the block lacks. `-v keys=` takes the keys, space separated, under `LC_ALL=C`.
- **`AgentsSessionRunHeadersInto` and `AgentsToolsBoardItemHeadersInto` both run it with `-f`, and neither carries a program of its own.** A third reader of a frontmatter key runs this file too, never a copy.
- **The board item lookup takes its order from the board's own two lists.** `AgentsToolsBoardItemInto` searches `$agentsBoardActiveStates` and then `$agentsBoardStates`, both of `sh-lib/board/AgentsTools.BoardStates.include`. So the five live states answer before the backlog.

## The ask tools run as tasks, the rest bypass the wrapper

- **The five ask tools run as tasks: `AskQuestion`, `ConfirmReadback`, `EscalateDecision`, `RequestPermission` and `ProposeApprove`.** Each takes `background`, `sync`, `async` and `timeout_action`. Its own `timeout` still means its seconds per waiting round. `sh-lib/harness/AgentsHarnessRun.include` carries that arm.
- **`Wait`, `ThisSession`, `TaskOutput`, `TaskStop`, `SubagentHandback` and `BatchTools` still bypass the wrapper.** Their names stand in two lists that move together: the dispatcher arm, and the skip list of `sh-lib/harness/AgentsHarnessTaskArgsFill.awk`.

## A tool call's streams are named on the command that runs it

- **No process of the harness stays between it and the command.** The run subshell sets its stderr and `exec`s the command, so the command's parent is the harness.
- **The command's `cd` and `set -e` stay inside its own `bash -c`.** Run them in the harness's shell and the change of directory outlives the call.

## The session chat's ts and conversation are stamped beside the index

- **A post's ts and its conversation go into `session.chat.stamps`, one appended line a block:** `<block>	<ts>	<conversation:thread>	<seen>`. `session.chat.index` keeps the `-` it was written with.
- **A reader of a record's ts or conversation reads the resolved index, `AgentsToolsSessionChatResolve`, never the index file alone.** A check that reads the index file directly sees `-` for both fields. Measured 2026-11-17 in a rig: the index line read `1 - - own 1 -`, where the stamps line read `1	1760000001.000002	CRIG00001:1760000001.000001	-`.
- **A send is counted by the log rows that name it.** A whole-log total moves by rows the tooling appends itself, such as the event-track notice, so a before-and-after total is no measure of one send.

## Close refusals, the owner-ruling guard and the decision strike

- **The board writer refuses a close while the item's `condition:` stands, and a close of an item in `board-parked`.** The three closing states are processed, archived and retained. The refusal reads the item as the write would leave it, so a close that clears the condition in the same write still lands. A move out of `processed`, which housekeeping makes into archived or retained, is no close of a live item.
- **`--record-decision` records a line only through a confirmed readback on the same item.** A line that tells a decision by the human-owner also needs the message or the ask's verdict it came from. That goes in `--source`, or a readback he confirmed carries it.
- **`--record-decision --strike <exact line> --reason <text> --readback <id>` marks a recorded line struck in place.** It appends one `dismissed` line naming what was struck and why.
- **A strike is put only to the line's own confirmer, the human-owner, or an account holding tier-admin or tier-owner over the item.** Where the line records its confirmer, a `--with <party>` naming anyone else is refused at ask time, so no readback is opened whose own close would throw its answer away. The refusal names the confirmer. The close-time test runs again, on the account that answered the readback.
- **The confirmer is read from the line's own tail**, as `(readback <id>, confirmed by <account> at <time>)` or `(his message slack:..., by <account>)` (`sh-lib/board/AgentsTools.InternOpDecisions.include`).
- **A strike asks before it marks.** A party let through leaves its line unmarked and opens one readback, and only that readback's `allow` strikes the line. `sh-test/board/AgentsDecisionStrikePartyCheck.test.sh` holds the refused parties against the ones that must be let through.

## The epic go is read live from the blueprint

- **The go of an approved epic is read live from its blueprint, never copied onto a child.** `AgentsToolsBoardItemEpicGo` (`sh-lib/board/AgentsTools.BoardItemHandler.include`) prints the blueprint's `approved-by`, and `AgentsToolsVaultItemKey` (`sh-lib/vault/AgentsTools.VaultPlace.include`) is the vault's own frontmatter reader.
- **A board item names its epic in `epic:`, a bare vault item name in `item-names` form.** Two readers take the go from it: the start gate in `sh-lib/schedule/AgentsTools.DispatcherSchedule.include`, and the recall refusal in `sh-lib/board/AgentsTools.InternOpBoardUpsertMoveEdit.include`.
- **A recall to `board-backlog` is refused where the item names an epic whose blueprint carries `approved-by`.** `--grooming-to-backlog` and `--move-to-backlog` both reach that one point.

## The knowledge index is built on a schedule and kept fresh

- **`AgentsTools.KnowledgeIndexPlace.include` is the one place the index root and its two stamps are spelled.** `AgentsToolsKnowledgeIndexRoot` and `AgentsToolsKnowledgeIndexStamp` live there, and every caller loads it on its own path.
- **`AgentsToolsKnowledgeWantedMark` touches `wanted`.** `AgentsToolsItemUpsert` calls it for the board, the vault and the audit, and the member inbox upsert calls it for every inbox. `AgentsToolsKnowledgeIndexBuild` writes `built` only after a build that finished, so a refused build leaves the next pass to try again.
- **`AgentsToolsScheduleThreadKnowledgeKeep` runs once in each schedule pass.** It rebuilds when `wanted` is newer than `built`, or when `built` is older than `MDAT_SCHEDULE_KNOWLEDGE_INDEX_SECONDS` (900, and 0 turns it off). The 900 s bound catches a hand edit to a project `MAGIC.md`, which no writer marks.
- **A write and a build inside one second cannot be ordered by mtime, so the pass rebuilds unless `built` is strictly newer than `wanted`.** That costs at most one extra build an hour.
- **The query names its source on stderr, beside the dropped-sections count:** `answered from the index`, or `answered from the text alone` with the reason. The answer text is unchanged by that line. `AgentsKnowledgeIndexKeepCheck` (`sh-test/team-data`) holds all of it, 13 assertions offline.
- **`AgentsKnowledgeStore.py query` takes `--sources <file>`, the refs the caller may read, one a line**, and filters rows on them before `--limit`. A row outside them is filtered before the limit rather than dropped after it, so it never spends the answer.
- **The index groups are coarser than a caller's own files.** The index holds every project's docs and every member's inbox, where a call reads the projects it selected and its own inbox.
- **A ref is the path below the root it stands under, as `AgentsKnowledgeScan.awk` writes it.** `AgentsTools.Knowledge.include` builds that file from its own list, stripping `MDAT_DATA_ROOT` first and `MMDAPP` second, and passes it for `--add-source-docs` and `--add-inbox-items` only. `AgentsToolsKnowledgeFiles` prints absolute paths, so the strip is what turns them into refs. A source under neither root contributes no ref, and an empty list answers nothing.

## The rigs list and the scan's every-rig default

- **`--supervise-rigs` (`AgentDispatcherTools`) prints the rigs the team runs, one line a rig:** the workspace root, a TAB, and its owner account or `-`. It is read only.
- **A rig is a workspace whose own settings make it a team rig and run the team duties.** That is `MDAT_WORKSPACE_MODE=team-rig` of its `magic-team` scope, read through `AgentsToolsWorkspaceMode`. A workspace naming an owner account but running no schedule is no rig.
- **The roots come from the places list's workspace rows, this workspace first.** A workspace the machine does not know is never a rig, and the mode test keeps a run's sandbox and a check's rig out.
- **`--supervise-scan` with no `--workspace` scans every rig that list names.** With no rig found it prints one `error` line and fails, rather than printing nothing. A `--workspace` that is no rig is refused in one line naming it, and the call fails.
- **Each rig's owner account is the rig list's answer, and the scan passes it to the `owner-owed` reading.** That reading reads the rig's own conversation with its owner. A rig naming none is still scanned, with no `owner-owed` line.

## The supervisor reads owner-owed from the comms cache

- **The supervisor reads `owner-owed` from the comms cache, never by a Slack call of its own.** `--supervise-scan` carries the line for each message of the human-owner that no other account answered in its own thread. The cache is `$MMDAPP/.local/cache/comms/slack/<service>-<id>/YYYYMM/messages.txt`.
- **A cache folder's conversation and thread come from its own `.state.txt` pulling line** (`slack-conversation <target>`, `slack-thread <channel>:<thread ts>`), never from its folder name. The store owns that fact, as the cache-to-inbox transfer reads it.
- **A conversation counts for `owner-owed` when its target is the team channel (`SLACK_CHANNEL_MAGIC_TEAM`) or a direct one (`D…`).** Another channel holds no conversation of his, and the mentions and search partitions hold none at all.

## An include file's header names only the functions it defines

- **An include file's header names only the functions that file defines.** `sh-lib/session/AgentsTools.SessionStore.include` named `AgentsSessionDeathFile`, which no file defines. Its header now names `AgentsSessionStoreDirInto` and `AgentsSpawnedStoreDirInto`, the two forms the file does define. `sh-test/session/AgentsSessionStoreHeaderCheck.test.sh` holds it.

## The review wait limit counts from an answer to the run

- **The review wait limit counts from the later of two moments.** One is the item's `review-since-epoch`. The other is the newest answer to an ask of the run's session.
- **That answer is read from `.local/agents/pending/answers/<session>.epoch`.** The ask store's own close writes it, and never lowers it. So a run that has its verdict and is applying is never ended mid-apply.
- **`AgentsToolsPendingReplyAnswersSeed` writes those files once, from every answered record.** That covers the answers closed before the measure existed. It is a one-off at the change, never a schedule step. A session with no file reads as no answer, so its limit counts from review entry as before.
- **A record's frontmatter field is read with `AgentsToolsFrontmatterKey`, never an inline awk.** Two inline copies of the session-id read stood in this package, and the SOLID gate reported them as a P4 duplicate. `AgentsTools.Grants.include` and `AgentsTools.InternOpPendingReplyClose.include` both call it now.

## The scan prints the live SOLID gate's kept reading as `solid-delta`

- **`--supervise-scan` reads the live SOLID gate's kept reading, and prints it as one `solid-delta` line a workspace.**
- **The marker is `<workspace>/.local/agents/solid-gate.last`, four lines: `total`, `at`, `zero-at` and `package`.** It sits under `.local/agents`, beside the tooling's other `.last` measures.
- **One writer and one reader carry it.** `AgentsToolsSolidGateMarkerWrite` writes the marker and `AgentsToolsSuperviseSolidDelta` reads it, both in `sh-lib/supervise/AgentsTools.SuperviseSolidDelta.include`.
- **A later run that reads rows leaves `zero-at` standing.** The delta then spans every file the tree has moved since it last read 0.
- **The gate keeps the reading only under `--record <workspace>`.** `sh-test/solid/AgentsSolidBreachScan.sh` then writes the marker, and exits 1 where it cannot.
- **A workspace with no marker prints no line at all.** An absent `solid-delta` is a gate that never kept a reading, never a clean tree.
- **A tree that never read 0 prints `zero=none files=0`**, rather than naming every file it holds.
- **A marker naming a folder this host cannot read prints its age with `-unread` after it.** That is never a zero, which would read as a clean tree.

## A voice clip is read only where the local AI feature is installed

- **A voice clip is read into text only where the local AI feature is installed on the machine.**
- **Where the command is absent, the annotation reads `[voice: untranscribed]`.** One line on stderr names the feature.
- **The untranscribed state is kept beside the clip.** It is at `.local/agents/schedule/voice/<member>/<file-id>`, so no later poll looks it up again.
- **One clip is transcribed once.** Its words live in that same file, as the seen reactions live in `schedule/seen`.

## A workspace's own namespaces (`--list-places`)

- `DistroAgentsKnowledge --list-places` prints a fourth tab-separated column for a workspace place: its own namespaces, by the mdci convention. A place with none prints its three columns, as before, so readers of three columns keep working.
- First choice: the namespaces whose `util.repository-<namespace>` project the workspace's `source` holds. That project is the namespace's whole maintainer.
- Second guess, marked `~`: the namespace folders of its `util.workspace-*` projects, such as `~myx` for `myx/util.workspace-myx.devops`.
- Another namespace's tree is read in its own workspace, through `--get-place-path <workspace>/<relative>`. A copy of it in your own workspace is not its tree.

## Stage origins for a check

- A check runs on an origin made of real copies: `myx.distro-agents` plus its six sibling packages, `myx.distro-.local`, `myx.distro-system`, `myx.distro-source`, `myx.distro-deploy`, `myx.distro-remote` and `myx.common`, each by `rigCopyTree`. It syncs each into a lane of its own with `rsync -rtLO --delete --exclude=.git`, sending only what changed, and clones the lane into the rig. That is about 108 MB.
- A package-only origin gives false results: a check that reaches a sibling fails on `No such file`, and with no config there is no remote.
- A copy of the whole `source/myx` tree is far too large to stage. Never copy it whole.
- An origin holds no link into a source tree. Check with `find <origin> -type l` before the run, and remove the origin once its run is read.
- A pair runs red then green in one job, so it holds one ticket of the machine's test line at a time.

## An ended run's next step goes by `--return-review`

- A run that handed back has ended. Its next step, a gate verdict included, reaches it only by `--return-review <item> --message <step>`, which restarts it in its own conversation.
- A message to the ended run's session thread is stored and read by nobody, whatever the send reports.
- Before writing to a run, read its state: `--supervise-read <run>` shows `END outcome=...` once it has ended.

## The spawned/ store's stamp

For developers of this package. Every list kept against the spawned/ store keys on one stamp, so no reader walks the store to learn whether it changed.

- **The stamp is spawned/ itself: its mtime.** `AgentsSpawnedStoreStampInto` (`sh-lib/session/AgentsTools.StartedRecords.include`) reads it with one stat and no walk. No other file holds it.
- **Two store functions move it, and nothing else writes a record.** Both live in `sh-lib/session/AgentsTools.SessionStore.include`, and each touches spawned/ only after its rename or `rm` succeeded.
  - `AgentsSpawnRecordWrite <run|record path> [folder] [text]`: every create, rewrite and close, the record's whole text on stdin, in one rename, mode 644. A run id writes `spawned/<folder, else the run>/<run>.spawn.md`. A path must lie in a spawned/ store. Given a text, the record is replaced only while it still holds that text.
  - `AgentsSpawnRecordRemove <folder>`: every removal of a folder of spawned/, with its records.
- **What the stamp means.** It changes after the tooling creates, rewrites, closes or removes any record.
  - A reader holding an equal stamp may conclude that no tooling write happened since it took its key, and nothing more.
  - False positives are allowed: a moved stamp may mean nothing this reader cares about changed.
- **How a reader keeps a key.**
  - Compare by inequality only, never by order or `-nt`.
  - An empty or unreadable stamp means walk.
  - Read the clock first, then the stamp, and keep the key only where the stamp is older than that clock. Mtime has a 1 s resolution, so a write later in the stamp's own second leaves it as it was.
- **The readers.**
  - `AgentsToolsSpawnedSessionRecords`: `records.kept` of the session, first line `stamp:<stamp>`.
  - `AgentsToolsSpawnedStartedRecords`: `schedule/started.records`, its TTL as well.
  - `AgentsToolsCommsActivityPass`: a variable of the comms thread, for its idle shortcut.
  - The spawned-sessions registry: `AgentsToolsRegistrySpawnedSessionsRebuild` sets its mtime to the stamp it was built against, in UTC. A stamp not kept dates it one second earlier, which no later stamp equals. `AgentsToolsSpawnedRegistryFile` rebuilds it where the two differ.
- **The safety net.** `AgentsToolsAdvanceSpawnHousekeeping` checks every record in its pass over the store. A record newer than the stamp is reported as a missed write, and the stamp is then touched.
- **Gotcha: the static check knows a record parameter only by its function's comment.** Name such a parameter a spawn record, run record, parent record or tracking file in the `## ` comment of the function line.

## A live team-data thread shows parent 1, and the store lock is held only for a pass

- **A `--intern-team-data-commit --run` process has parent 1 by construction.** `AgentsToolsOnDemandThreadStart` forks the thread in a background subshell and returns without waiting (`sh-lib/common/AgentsTools.OnDemandThread.include:117`). The thread then takes `/dev/null` as its input and a log of its own (`sh-lib/team-data/AgentsTools.InternTeamDataCommit.include:80`). The shell that started it ends, so the thread is reparented to 1.
- **`thread.lock` and `store.lock` answer different questions.** `thread.lock` holds `<pid> <start>` of the living thread for its whole life, so one held for half an hour is normal. `store.lock` is the git lock, taken for one commit pass and given back at its end (`sh-lib/team-data/AgentsTools.TeamDataCommit.include:85`, `:90`, `:134`, `:139`).
- **Two parent-1 threads are not a wedge, and one store gets one thread.** Each thread holds its own store's `request.fifo` and `thread.log` open, so its descriptors name the store it serves. Read them with `lsof -a -p <pid> | grep team-data-commit` before calling two threads a conflict: they are usually two stores.
- **A long-lived parent-1 thread is not a wedge on its own.** The thread ends by itself once no request came for `MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS` (60), so one alive for many minutes is serving requests or is stuck. `ps` alone cannot tell the two apart. Read `store.lock` beside `ps`.
- **The fault is a `store.lock` whose holder still answers `ps` after minutes and is never seen absent.** A healthy pair leaves the lock absent between passes.

## sh-test/AgentsRunTests.sh — the test runner

AgentsRunTests.sh -- runs sh-test/*.test.sh and sh-test/*/*.test.sh in parallel (myx.common lib/parallel) and keeps
one log and one receipt per test in a run folder, in the folder the run was started from: the
session's own output folder where a session runs it, the workspace's .local/temp otherwise:
  <that folder>/mdat-tests/<UTC-stamp>/<test>.log      the test's whole output
    (<UTC-stamp>-<pid> for a run started in the same second as another)
  <that folder>/mdat-tests/<UTC-stamp>/<test>.receipt  rc, seconds, last line
  <that folder>/mdat-tests/<UTC-stamp>/summary.txt     PASS / FAIL per test, each failure with its owner and reason, totals
  <that folder>/mdat-tests/<UTC-stamp>/runner.pid      the pid of the run that holds the folder
and points <that folder>/mdat-tests/latest at it. A run's end keeps the newest 40 run folders of that mdat-tests
folder and removes the older ones, bar its own and any whose runner.pid names a live process.

Usage: AgentsRunTests.sh [--wait] [-w <workers>] [-t <timeout-seconds>] [--stall-margin <seconds>] [<name-substring>...]
       AgentsRunTests.sh --passed [<name-substring>...]
       AgentsRunTests.sh --sweep-rigs-list [<hours>]
       AgentsRunTests.sh --sweep-rigs [<hours>]
  --sweep-rigs-list runs nothing: for each rig folder under $MMDAPP/.local/agents/scratch/sh-test older
  than <hours> (24 unless given) that no process names, it prints one line, `sweep: would remove <rig>`;
  a rig a process still names, and a rig holding a link that reaches a source tree, are printed as kept
  with the reason. --sweep-rigs removes those same rigs, immutable flags and read-only modes cleared first,
  and prints one line each and a summary; the kept ones stay. A check ended by KILL runs no trap, so its
  rig stays until this sweep (board task 20261107T1905Z).
  no substrings: every *.test.sh of sh-test and of its subfolders, one level down (a test is
  known by its name, so no two share one); otherwise the tests whose name contains any of them.
  --passed runs nothing: for each of those tests it prints one line, `<test> <when>`, the
  time it passed on the very state it would run on now, or `<test> -` where no such pass
  is on record (the pass record, below).
  Workers: one unless -w is given.
  Each line of the run list is `<test> <timeout-seconds>`; -t sets the timeout written
  into each line (default 900).
  Status: 0 every test passed, 1 a test did not or the run was refused, 124 the run stood
  still and was ended (A RUN THAT STANDS STILL, below), 75 the run was queued and goes on detached, with no result yet.
  --wait: a run whose turn has not come waits for it in this call. Without it, the run never holds its caller: it
  goes on detached in its place in the line, and this call names where its result will be (NOBODY SITS ON A WAIT, below).
  A run left detached waits up to 3600 s for its turn unless the machine sets MDAT_SUITE_QUEUE_LIMIT, since nobody waits on it.

Each test gets a test-only session identity, so no test can write into a live session store.
And nothing of the session its runner was started in. A member's session that a spawn started
holds more than its id and its member: its coworking session and that session's thread, the
conversations it continues, its sandbox, its launch marker, whether its caller waits. Every
MDAT_SPAWN_* and MDAT_SESSION_* variable is taken out, and MDAT_CONVERSATION_THREADS: a rig
that found them was no session of its own. Its spawn joined that session and took its thread,
its question to a member went there, its harness kept its scratch in that member's sandbox.
And each test is handed the member folder of the workspace the run is in, never the one the
session that started the run serves: a test that read that one would act as a member of another workspace.
And its waits remind no ask (MDAT_WAIT_REMIND=off, AgentsTools.MemberWait.include): the asks of
a rig carry the ts its fake Slack gives, years old, so every wait that brings nothing would
remind them, one more post than a scenario counts. A test of the reminders unsets it.
And no test starts the communications reader (MDAT_COMMS_READER=off, AgentsTools.SessionComms.include):
a detached process of the tooling that a rig's spawn would leave running after the rig is gone. The
check of the reader unsets it, and ends what it starts.
And none starts the thread that updates the sources a scan reads (MDAT_COLLECT_THREAD=off, AgentsTools.CollectThread.include): the same
kind of process, left running after its rig is gone. The check of the thread unsets it, and ends what it starts.
And none starts the thread that commits and pushes the team data (MDAT_TEAM_DATA_COMMIT_THREAD=off, AgentsTools.TeamDataThread.include): with it off
a writer commits in its own process, as before the thread. The check of the thread unsets it, and ends what it starts.
And none starts the schedule's service thread (MDAT_SCHEDULE_THREAD=off, AgentsTools.ScheduleThread.include): with it off the main loop runs
the schedule's steps in its own process, as it always did. The check of the thread unsets it, and ends what it starts.
And a rig that sets no workspace mode is a team rig (MDAT_WORKSPACE_MODE=team-rig, AgentsTools.TeamDataGate.include): its mode is the
default the one reader of the mode gives, which a setting of the rig stands ahead of. Unset, a rig is just agents and keeps no team
data (F13.1). The checks of the gate and of the digest set or unset it themselves.

WAITING IN THE LINE, IN ARRIVAL ORDER, AND MORE THAN ONE LANE. Every run, of every test (no name
given) or of named tests, waits its turn in arrival order and says in one line that it waits and
behind whom, across every builder of the machine. The line is one folder on the machine,
$HOME/.agents/magic-team/suite-queue, never a folder of the package: a runner started from any copy
of the package (MDLT_ORIGIN) stands in the same line. A ticket is a file named by its arrival time, holding
the session of its run -- `session=<session-id>` -- and one whose run has ended is taken out by whoever waits
behind it, so no turn is held by the dead. A ticket that has held the line past MDAT_SUITE_QUEUE_HOLD_SECONDS
gives it up too, however alive its run looks, and so does one whose waiting holder stopped beating past
### MDAT_SUITE_QUEUE_STALL_SECONDS.

A RUN GIVES ITS LANES UP BETWEEN ITS CHECKS WHILE ANOTHER WAITS FOR THEM. At each boundary between two of its checks a
run that holds lanes reads the line: a check started by hand behind it, or a run behind it with no lane free, waits for
it. Its workers stop at their boundaries, its lanes go back, and `<ticket>.yield` tells every waiter to pass it by. Once
each ticket it yielded to holds a lane, has won its turn or is gone, the mark goes and it takes free lanes again; it never
waits for such a run to end, and waits 120 s at most in all. It yields only to a waiter of its own tier, so an urgent
run never gives its lanes to an ordinary run behind it. It runs a check between two yields, so it is
never starved, and its order, logs, receipts and summary are as they were. At its turn a run writes `rundir=` on its
ticket, so a waiter says of it how many of its checks are done.

NOTHING RUNS AROUND THE LINE. A run that cannot be given a lane says so and refuses; a test started by
a run carries that run's ticket (MDAT_SUITE_QUEUE_TURN) and stands in no line of its own, and a ticket
that is no file of the line buys no run anything.

ONE BUDGET OF TEST WORKERS FOR THE WHOLE MACHINE, shared by every runner, of a full suite
or of named tests, from any copy of the package: a test takes a worker slot before it
starts and gives it back when it ends, so the tests running at once on the machine never
pass the budget, whatever each runner's own number of workers. The budget is half the
machine's cores unless $HOME/.agents/magic-team/suite-workers/budget holds a number. Slots
are asked for in arrival order, across runners, so a run of named tests is not starved by
a full suite; the runner says in one line when a test of its waits, and how many slots
are in use. A slot is held by the test's own process: one whose process no longer exists
is given back by whoever asks next. Tests run at a lowered priority (nice 10, or the
runner's own where that is lower still), so a person's own work on the machine comes first.

THE DRIVER IS HANDED ITS WORKERS, NEVER THE TESTS. lib/parallel starts a job for each line
it reads and, once as many run as it has workers, waits to be told that one has ended
before it reads on. It is told through a helper process of its own, and a driver whose
helper is gone is never told: it waits for ever with no test running, and no job is left
to wake it. So the
driver reads one line for each worker and no more: it starts them all at once and has
nothing to wait for but their end. Each worker takes the tests of the run list one after
another, each time the first that no worker has taken, until none is left. A test is
taken by whoever makes its log, which is made whole or not at all, so no test is run
twice and none is left out. What runs at once, and the order in which the tests start
and ask for their slots, are as they were: as many tests as workers, in the order of the
list.

A RUN THAT STANDS STILL IS ENDED, AND SAYS SO. Every start and every end of a test is
written in the run folder, and so are each line a test prints and the note, made again
each minute, that a test waits for a slot. A watch beside the run looks at the folder.
Once nothing in it has changed for longer than a test may take (-t) and a margin more
(--stall-margin, default 120 seconds), no test of the run is running and none waits, so
the run is ended: the driver is stopped with what is left under it, the summary is written
with what did end, the tests that never ran and those that started and never ended are
named, in the output and in <run folder>/stalled.txt, and the status is 124. The watch
counts the time as it goes and never reads it off the clock, so a machine that slept is
not taken for a run that stood still. A margin under 61 seconds is for a rig alone: a
test that waits for a slot is seen to wait once a minute. A run whose tests have no time
limit (-t 0, or no number) has no watch: there is no time by which a test must have ended.

A PASS IS KEPT BY THE CONTENT IT WAS EARNED ON. After a test passes, the pass goes on
record under a key made from the content of everything the test can read: every file of
the copy of the package this runner is in (its tests and their fixtures, sh-lib,
sh-scripts, the skillset, the docs, project.inf, this runner), every file of the tooling's
other packages under the same source root (myx.distro-*, myx.common), of myx.common as it
is installed (MYXROOT), and of the member folder of the workspace the run is in, which this
runner resolves for its tests, with the shell and the system the tests run under. Paths below
those roots and content only, never where a root lies: a copy that is byte for byte another
shares its passes. The key is made before the test starts and again once it has passed, and the
pass is kept only where the two agree, so a pass on a tree that moved under the test is
kept for no state. Only a pass is kept: a failure is no record, whatever made the test
fail. Not in the key: the workspace's own data and the machine's state, which the rigs of
the tests stand in for. The record is one folder on the machine,
$HOME/.agents/magic-team/suite-results, a folder for each test and in it a file named by
the key; a pass is believed for seven days, and every run removes the ones older than
that, of every test. A run reads none of it and runs what it is told: `--passed` is the
one reader, for whoever decides what is left to run, as the retest queue does
(sh-lib/member/AgentsTools.MemberRetest.include).

## sh-lib/team-data/AgentsTools.TeamDataGate.include

AgentsTools.TeamDataGate.include -- THE MODE OF THE WORKSPACE (F13.1) and THE GATE it carries: which workspaces keep team data, and the
writers that refuse where one does not. Sourced, never run. Functions and declarations only, and nothing runs at the sourcing.

THE MODE OF THE WORKSPACE, the owner's: what this workspace is to the team, one of three, set by the installer of the workspace in the
settings of the team, where the tooling keeps the workspace's own settings (the magic-team scope), and read by AgentsToolsWorkspaceMode
alone, for the digest of the console and for the gate alike. `just-agents`: not a team with infrastructure here. The team's members and
their skills are here and nothing else of the team: it works inline and starts sessions with the native consoles of this computer. Slack
and the other outside systems still work where they are set up. `rig-client`: it will start sessions on a remote rig or dispatch
documents to it; declared and not built, it acts as `just-agents`. `team-rig`: it is a rig itself, which uses and maintains the team
data here, with a shared persistence for it or none; no server setup makes one so, its installer does. Where nothing sets one of them
it is `just-agents`: nothing is inferred. A rig that sets no mode is given the mode MDAT_WORKSPACE_MODE names as its default, which
only the test runner exports (AgentsRunTests.sh gives `team-rig`), and which a setting of the workspace stands ahead of. A FULL TEAM RIG
is a `team-rig` whose team data has a shared persistence configured, today a git remote: only a full team rig checks the main loop and
judges it. Only a team rig has a main loop at all.

WHAT `just-agents` MUST NOT DO. It keeps no local team data, so it never creates or changes:
  - a board item, in any state: not by a board op, not by a grooming, advance, sweep, daily or retro pass, nor by the
    review of a run (the primitives are the gate's list, below);
  - an inbox item: a note, an inquiry, a reflection, a routine's lock note, a reply left for a member;
  - an audit item: the transcript of a session, the record of a published artifact;
  - a vault item, a contact or an organisation, a trash entry, or the README of a store;
  and it never clones, initialises, commits or pushes a team-data store (TEAM_DATA_GIT_REMOTE is not read), and runs no main loop.
A session it starts keeps no tracking item and no transcript in the team data: the spawn runs as `--dispatch-doc:none`, which the spawn
proxy already has, and a start that asks to reuse a tracking item is refused, since that item would be of a store that is not here.
It still keeps what a session needs to run and be found, which is no team data: the session records and stores under .local/agents.

THE GATE. One list, agentsTeamDataGateOps, of the operations that create or change team data, asked in one place, where the tooling
dispatches an operation (DistroAgentsTools.fn.sh, after the caller checks, and the front door of each tool file, AgentsContext.FrontDoor.include): a workspace that is no team rig refuses them there, before
the operation makes a folder or says a word. The list holds the primitives every item passes (so an op that reaches an item by way of
them is refused at the first of them, whatever its name) and the families that are the board's own machinery. Three writers have no
primitive to pass, and ask the gate where they write: the contacts store (AgentsToolsContactsWriteFile), the clone of a team-data store
(AgentsToolsTeamDataEnsureClone), and the spawn proxy, which degrades as said above. A reader is never refused: a store that is not
there reads as empty.

## sh-lib/harness/AgentsContext.FrontTable.include

AgentsContext.FrontTable.include -- the tool files and the operations each of them owns (F1.4 of the refactorings epic). Sourced, never run.
Declarations and functions only.

agentsFrontTable is one line a name: the entry function of the tool file that owns it (the file is sh-scripts/<function>.fn.sh), the name, and who
may call it, `member` (any member) or `coordinator` (magic-coordinator's only, as the --magic-* operations were). A tool file asks AgentsToolsFrontKnows
first; DistroAgentsTools.fn.sh has one rule for the names of the table, AgentsToolsFrontRoute, and no arm for any of them.
The names the operations had, and the refusal of one, are in AgentsContext.FrontTable.Retired.include: only a call of a
name this table does not hold, under a --member-* or --magic-* prefix, reads it.

## Call paths: what one call parses

The fresh-rig column is larger because a rig has no store: a call there takes the branch that builds and commits team data, which a working
workspace takes only when the store is missing. A budget is set on the environment it was measured in, and the rig is the repeatable one.

A call path starts no process of its own either: the check counts every `awk`, `grep`, `sed`, `tr`, `date` and `ps` a call runs, and holds each path
to the number it measured (front door, permission gate and ask: none; start/spawn: the one `date` it stamps with; Wait and schedule: two, the
resolve's awk and the name's `tr`). Re-measure: a path's budget is the number above plus a margin, and the check that holds all five paths is `sh-test/harness/AgentsCallPathIsolationCheck.test.sh` (budgets in its own rig: front door 80,000, permission 190,000, ask 150,000, start/spawn 575,000, Wait 285,000).
A load added at a file's top on one of these paths moves its number, which is the regression this table detects.

## sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include

AgentsTools.InternOpAgentSpawnProxy.include -- internal spawn-proxy
primitive for agent/routine wrappers. No --help entry.

WE RUN FROM HERE: the member's session starts in this workspace, with this workspace's
settings, skillset and access rules for it, as its records, dispatch items and board
are this one's. A member set up only in another workspace on this machine is
invited: it reads its own skillset from there (AgentsToolsMemberSkillsetBring), and
the spawn stops only when that part cannot be brought, with the message that names
what is missing and where it was looked for. A client-* member is invited like any other.
THE THREE WORKSPACES OF THIS RUN, each kept on its records and said in its start post,
below: which EXECUTES it, where its console starts and its operations run; which PAYS
for it, whose CLI service and credentials it is started with; and the MEMBER'S, where
the member is set up and its skillset is read from.
THE PRESET CHOSEN FOR THIS SPAWN (F10.2), settled here after the workspace that pays and exported for the rest of
this spawn as that workspace is: `<preset>[:<effort>]` from the tier settings, the member's ahead of the team's
(AgentsToolsPresetChosen); nothing where none is set, and `-<service>` where the caller named a CLI service of its own, which
is not a preset's spawn. Never taken over from the session this spawn is made from. Every read of a spawn setting
then comes from that preset (AgentsToolsPresetOverlay). The models a leg exports for its own run are not handed on
to this one: the console gives its leg the model of its tier, and a stub takes an exported one ahead of its own.
A console carrying --cli-configured but no --cli) arm would fall out of
its own option loop on this flag, run its hardcoded default
interactively and STILL print the success sentinel -- the same failure
the vintage guard above exists to refuse, reached by a different door.
So the arm this spawn is about to use is checked, not assumed from the
other one being present.
Configured-only: an agent-initiated spawn starts the CLI named by
the preset's CLI service or it starts none. A console without the --cli-configured
arm cannot answer that -- it breaks out of its own option loop, runs its
hardcoded default interactively and still prints the success sentinel -- so
it is refused here rather than invoked.
STILL GREPPED FOR, and deliberately, even when this spawn names its own
service and will pass --cli instead: this string is what establishes the
console's VINTAGE, not what selects the mode. Dropping it because the
command line changed would retire the guard silently, which is the shape
of breakage nothing reports.
The coworking session's own id, settled here -- before the dispatch item
below, which needs it too -- rather than only later beside where its own
thread gets opened. THE SESSION THAT SPAWNS IS THE COWORKING SESSION, and the
tooling decides which that is, never the caller's memory of an id:
- an explicit --session-id joins that session;
- --session-new starts one of this spawn's own, and so does
  --session-thread:event-track, the main loop's own solitary pass: its session-id
  is its own spawn-id, the shape a lone spawn always had;
- an inherited id means the caller is inside a session, and this spawn joins it;
- a caller with a session of its own and no coworking session to hand down -- a
  native client session, never spawned through this proxy -- IS the coworking
  session: its own session id names it, the first member it brings in opens its
  thread, and every later one joins that thread (sessionOfCaller);
- a caller with no session id at all, a bare command line, starts one as before.
WHAT THE ROUTINE REQUIRES OF THIS START, asked of the one evaluator (AgentsToolsRoutineRequirement) now
that the start's context is settled and before anything is made: a refusal leaves no record, no item and
no brief handed to a console, and names the start to use. The tracking item is attached where the
dispatch is created or reused; `required` with none attached is supplied here, as the dispatch the
spawn creates, and `forbidden` with one attached is refused.
THE PROXY PROCESS IS ITS OWN SHELL, NOT A RUN OF THIS SESSION (S12.15): every send it makes is a
session's own tooling post, so the proxy carries the session's id and thread in its environment for
the sends it makes, and a send into the session's own thread is seen as that session's own, never
copied back as `delivered`. Nested sends inherit them, so the not-yet-seen ones are covered too.
A spawn with no routine of its own -- an ad-hoc helper the handling decides to prepare, record and spawn (the Agent
tool's case) -- made from a session whose routine declares `cache-prefix: routine` reuses the parent's routine prefix
and the routine that prefix mixes, so its first round is a cache hit on the parent's prefix. A spawn that carries a
routine of its own keeps that routine's own policy, whatever the parent's. A work-duty is `cache-prefix: armed` now,
so its subtasks start on the bare armed floor.
THE VARIABLES OF A WORK-DUTY RUN, LAST IN ITS DISPATCH (F10.7): session id, spawn id, started-at and the scan's
result. Everything above them -- the routine, the member's static guidance and the mechanical brief -- is the same
bytes on every work-duty run of the member, so it caches after the first; the sandbox block before them is this run's
own roots and opens the variable tail.
THE EXECUTOR'S CHECKLIST IS SEEDED HERE, once, before its first turn (S22.4), as pending items of the member this spawn runs, mixed from every source
the spawn has: the steps of the spawner's text under `## Formal task`, the open work of the epic feature that text names (S24.19), the duties of its
routine (never a work-duty's, a loop that no list can finish), then the items its arguments gave. The executor never seeds its own list.
The duties are kept as `step` and everything else as `parent` (S6.27), so a later `replace` knows which items were the replaced routine's.
THE PRESET'S EXTRA SPAWN LINE (F10.1): the one line the human-owner wrote in the preset the spawner chose for this
spawn, put into the dispatch here, as it is crafted, after the standing text and under no heading: no member is told
where it came from. MDAT_SPAWN_PRESET is `<preset>[:<effort>]`, as the spawner set it for this spawn. It is read in
the workspace that pays (MDAT_SPAWN_SETTINGS_WORKSPACE, settled above), and it is not in the sandbox's input/.
A start is an agent CLI launched, so the receipt waits for it, while the run is alive. A run too
quick for this poll says which in its own exit status, and one that never launches is the error it
is. Nothing else bounds the wait: a console that hangs before a launch holds the answer, as its run
holds its own. The launch marker is the fast path; the status is what settles a race with it.

## sh-lib/session/AgentsTools.SessionStore.include

AgentsTools.SessionStore.include -- where a workspace keeps its sessions and its spawn records: the one answer, so no other part
builds the path. Sourced, never run. A session's folder is `<sessions store>/<session id>`, a spawn's `<spawned store>/<spawn id>`.
The files inside a session's folder are the session subsystem's own; another part asks for what it needs rather than reading them.

Every path here is built by printf -v, never by a command substitution, so a call in a hot path forks no process; each printing
query has an `...Into <variable>` form for a caller that wants the path without a fork.

THE RECORD FILE OF A RUN, found the one way: a file named <spawn-id>.spawn.md in whatever folder of spawned/ holds it --
spawned/<run>/ first, else a session's folder (spawned/<session>/<run>.spawn.md). The folder's own name is NOT the id: a
relocated or renamed sandbox keeps its record's name. A file whose own `spawn-id:` names another run is not its record.
Read with the shell's own `read`, so a lookup on a Wait round starts no process. rc 1, the variable empty, where the run
has no record. The record is a handle for a reader of a record (AgentsToolsRunRoute and its kin), never a path to build
on. The workspace is this one (MMDAPP) unless one is named.
Whether a live run sits inside a call waiting on a person, into the named variable: `waiting` when the last line of its milestones is
`wait going idle`, which a Wait writes as it starts, and its wait/state, which a wait writes as it ends, is older than that line or
was never written; or when the last line is `ask going idle`, an ask that writes that as it starts and ends the block with a line of its
own; `working` otherwise, a run with no milestones among them. Working is one thing here: no file of a run's store says a tool call
from thinking. Asked of a live run only. A run of another workspace is a run here has no store, which reads working.
THE SESSIONS AND THEIR RUNS, into the named array, one element a row: the registry's measured rows, as the store measured them. A row
carries its run's id, its session's id, its owner, whether it is live and the state derived for it, and its dates, so a reader joins a
session to its runs on the session field and asks no file again. The registries are rebuilt for this workspace alone; another workspace
is read as it lies. rc 1 where they could not be rebuilt, and the array is then empty.
Writes a spawn record, its whole text on stdin, in one rename, then moves the store's stamp: a reader sees the old record or the new
one, never a part. The record is named by its run, in the run's own folder or the folder given, or by its path in a spawned/ store.
With the text the record must still hold, it is written only where it still holds that text. rc 1 where it was not written, the
record then left as it was. A record named outside a spawned/ store, `<workspace>/.local/agents/spawned/<folder>/<run>.spawn.md`, where
every reader looks and the stamp is, is refused, and the refusal says so on stderr.
The store's facts of the ids read on standard input, one id a line, read by one awk that opens each id's files once:
`<id> TAB <fact> TAB <value>` a row, the rest of the row the value, which may be empty.
A session costs a fixed few processes however many runs it holds: the second a named file last changed is read for all of
them in one stat, and the last lines of their feeds in one awk of its own. Each pass is paid only on a call that names its
facts. Neither pass is handed a file on standard input, which stays the caller's ids, so every id reaches the pass that
answers its own facts. The facts asked for by name:
  tokens, usage-limit, chapter, model   the first line of that file
  milestone                             the last line of `milestones` that is not empty
  wait                                  what the stored wait's `sources:` line says
  log, transcript                       the file itself, where it is there; the transcript's pointer read first
  mark                                  every marker of dismissed, dismissed.handback, ended and review-expired the store
                                        holds, one row each as `mark:<marker>`, its first line the value
Nothing is printed for a fact the store keeps none of.
The headers of the record of each run read on standard input, one run a line, each record found the one way
(AgentsSessionRunRecordInto) and read once: `<run> TAB <n> TAB <name> TAB <value>` a row, in the record's own order.
A header is a line of the record's first frontmatter block with a `:` past its first character, its value trimmed.
Nothing is printed for a run whose record is not there.

## sh-lib/team-data/AgentsTools.TeamDataCommit.include

AgentsTools.TeamDataCommit.include -- the commit step of every writer into the team-data
store, and the push. Sourced, never run. Functions only.

A writer leaves an entry, and the one team-data thread commits it and pushes
(AgentsToolsTeamDataCommitPaths, AgentsTools.TeamDataThread.include). The gate is a
git directory under $MDAT_DATA_ROOT, independent of TEAM_DATA_GIT_REMOTE. A failed
commit warns on stderr and never fails the write that came before it: the write has
happened, and the dirty-store warning at a spawn close names what is left. The closes,
the main loop and the set-up push through AgentsToolsTeamDataPushIfAhead as before.

With TEAM_DATA_GIT_REMOTE set, the store's step of the set-up and the close push call
myx.common's git/cloneSync for a store that has a remote, as the main loop's pass does,
and a store with no origin, or another one, is given the remote first.

THE STORE'S WRITERS ARE SETTLED BEFORE ANYTHING MOVES ITS TREE (S12.4). The store's checkout is also its writers' working tree, so a
writer's file that waits for its commit is an uncommitted change to that tree. Git refuses to move a tree whose file origin changed
holds such a change, which is how a duty start met LOCK_UNCHECKABLE and a retry a minute later passed. So a caller about to move the
tree settles what waits first. A store with nothing waiting costs one git status and no process.
rc 0 where nothing waited, or everything did and is committed; rc 1 where a writer was still uncommitted at the bound.
With the thread off, as the checks have it, the writers are committed here: there is no thread to ask. A thread's own pass
asks nobody either: it runs the same commit path a request to it would, so every writer keeps the context it left. And a
caller that HOLDS THE STORE LOCK commits here too: the thread takes that same lock for itself, so asking it from inside a
hold is a process waiting on a lock its own caller holds (AgentsTools.TeamDataStoreLock.include).
A PULL MOVES A TREE, AND NEVER OVER A PATH IT DID NOT WRITE (task-20261113T1619Z). Every caller that pulls the store comes through
AgentsToolsTeamDataSyncWithRemote below, so one rule holds at all of them: the writers are settled first, so a path any member's run left
uncommitted is a commit rather than a refusal, and a path origin also moves that is still uncommitted here is carried as this store's own
commit, untracked ones included. A path this store's own rules will not commit is named in one line a caller can act on, and nothing is
moved over it.
The store's one lock held for the whole prepare, which settles the writers, fetches and commits what origin also moved.
ONE PULL OF THE STORE, AND EVERY CALLER'S. myx.common's git/cloneSync does the pull and the push, as before; this adds the three steps
the store needs around them, in the only order that loses nothing. The writers are settled first, so no member's uncommitted path refuses
it. A pull that stopped on a conflict is taken again by the tooling's own merge and settled inside the file (AgentsToolsTeamDataMergeAgain),
as the close push settles one, and the pull runs once more: a store whose two sides both changed one item still comes level. The audit log
family leaves the tracked set only after that: a log both sides appended is merged line by line first, so the crossing loses no line.
Flags go before the three paths, as cloneSync takes them.
The store's one lock held for the whole sync: the prepare, the pull, the settle of a conflict and the audit untrack are one span.
A write into the team data that is to be committed and pushed. The writer runs no git: the paths and what to say of them are left as
one entry file in the thread's folder (AgentsToolsTeamDataThreadDir), and the one thread that commits and pushes (--intern-team-data-commit,
AgentsTools.InternTeamDataCommit.include) is started where none lives and asked to commit. A lock another writer holds can no longer
fail the write, and the thread commits one entry after another. Never fails its caller.
The context is the subject of the commit, `* ` before it unless it starts with `+ `, `- ` or `* `. MDAT_TEAM_DATA_COMMIT_WAIT=yes in front
of the call keeps it until the thread has committed the entry, for a writer that deletes what it has just written: the history of a
file is made before the file goes. With MDAT_TEAM_DATA_COMMIT_THREAD=off the commit is made here, in the caller, as the rigs and the
checks have it.
A COMMIT THAT COULD NOT BE MADE IS OWED, LIKE A PUSH. This system runs unattended: a lock,
a full disk or a concurrent writer must not leave a write that "warned" and never landed. The
paths are recorded here, and the NEXT commit call of any kind picks them up and commits them
with this one, so the store heals itself on the next run instead of waiting for a person to
read a warning. A path is dropped from the debt only once a commit has actually carried it.
A STALE index.lock IS NOT A FAILED WRITE, IT IS A LOCK NOBODY HOLDS. An index upsert that
was killed leaves one behind, and every commit after it fails "Unable to create .git/index.lock"
-- the write lands on disk and NEVER reaches the branch, which is how items sat uncommitted
for days while each tool run reported a warning nobody could act on. So when the add fails
and the lock is there, ask whether a live git holds it: if none does, the lock is stale, it is
removed and the add is tried ONCE more. A live holder is never touched.
A merge the sync left unfinished -- origin and the local commits changed one file -- is settled here, inside the file itself, with no
person and no extra file: a conflict is never committed, no line of either side is lost, and the local commits can go out.
The conflicting blocks of a file (git merge-file, the 3-way merge) are resolved by what the block is:
  - line records, every line of the block starting with a timestamp (logs, registries): the lines of both sides, each once, in time order;
  - the header of a document: a key both sides changed ends with one line, the value of the side whose own last-change stamp is later
    (AgentsToolsTeamDataChangeStamp), origin's where neither has one; a key only one side holds stays;
  - the body of a document: origin's block, then the lines of the local block it does not already hold -- both versions in the one file,
    with no marker.
A file that one side deleted and the other changed keeps the changed one. The merge is then committed. rc 0 where no merge was in
progress or it was settled; rc 1, the merge left as it was and one warning, where it could not be.
THE MERGE TAKEN AGAIN, where the sync gave up on a conflict: cloneSync aborts a merge it cannot settle and leaves no MERGE_HEAD behind,
so origin's branch is merged here by the tooling's own merge, which the settling engine (AgentsToolsTeamDataMergeSettle) can work, and a
merge left with no conflict is committed. One step for every caller that integrates origin: the close push and the checkout repair.
rc 0 where the merge is committed and nothing is open; rc 1 where a conflict stays, the merge aborted and the checkout as before.
The store's one lock held for the whole re-taken merge: the fetch, the merge, the settle and its commit.
Pushes the store's branch when it is ahead of origin, at a close point, never per
write: one push carries everything committed since. A conflict between origin and the local commits is settled and
committed first (AgentsToolsTeamDataMergeSettle), so the commits always go out and none is committed with a marker in it. The primitive is item-upsert's:
push origin HEAD; when the remote moved, integrate with myx.common git/cloneSync
--no-push and push once more; then read origin back and require it to equal HEAD.
Never a reset or a force, and local commits are never discarded: a failure is a
stated warning naming the reason and the ahead count, and the next close retries.
Pushes only when the store is its repository's own root; an origin that is not
TEAM_DATA_GIT_REMOTE is set to it first (AgentsToolsTeamDataRemoteAlign), where before
it returned there and said nothing. Always returns 0.
One process at a time moves the store's branch: every close can call this, async spawn
closes concurrently, and item-upsert pushes from its own process, so the body runs under
the store's one lock (AgentsTools.TeamDataStoreLock.include), keyed to the store's own
git directory. A BUSY LOCK IS A PUSH OWED, NEVER A SKIP: the holder's `git push origin
HEAD` may have resolved HEAD before this process committed, so returning quietly leaves
this process's commits local with nothing recorded to bring them out -- which is how five
commits sat local and unmerged from August to October. So a call that finds the lock busy
records the debt and goes; the NEXT push waits the holder out (a push is bounded) and
carries the debt to the remote, and the debt goes only where the store is verified not
ahead. A debt left unpaid is therefore re-attempted on every later push.
cloneSync's pull needs a reconcile mode when the two sides diverged: a merge,
which keeps both sides' commits and rewrites none. No merge was in progress
above, so one present after a failure is this call's own, and only that is aborted.
cloneSync aborts a merge it cannot settle and leaves no MERGE_HEAD behind, so the conflict is taken again
here, by our own merge of origin's branch, which the settling engine can work. A merge that came in clean is
committed too, so the push below runs on a store with nothing left open.
A store that is a repository of its own and has no origin, or another one than
TEAM_DATA_GIT_REMOTE, is given the remote as its origin, and one line says so. Such a
store was made before the remote was set: myx.common's git/clonePull and git/cloneSync
only `remote set-url origin`, which fails where there is none, and the close push skipped
a store whose origin was another. Its branch, never renamed, is told to follow its
namesake at the origin, which their `git pull` needs. Never a force; a store inside a
larger repository is never touched. rc 0 where the origin is the remote, now or already.
THE STORE'S OWN CONFIG IS THE STORE'S TREE'S: written under the one lock, as every commit and push is, so no process reads a half-written
remote (AgentsTools.TeamDataStoreLock.include). rc 0 where the origin is the remote, now or already.
When TEAM_DATA_GIT_REMOTE is set and no local board exists yet -- the store is
missing or empty -- clones it with myx.common git/clonePull, the main loop's own
primitive, on TEAM_DATA_BRANCH. A store holding content that is not a clone is left
alone and said: adopting it is the main loop's decision, never a writer's. Returns 0.
The store step of --owner-setup-storage --apply. MDAT_DATA_ROOT is an explicit input: the set-up
front resolves it (AgentsContext.UseAgentsTools.include), which also clones a missing or empty store
when a remote is set. With no remote the store is initialised. With a remote set, a store holding
content that is not a clone is handed to myx.common git/cloneSync, as the main loop's pass hands it; a
store that is a repository is given the remote as its origin where it has none or another
(AgentsToolsTeamDataRemoteAlign) and pushed (AgentsToolsTeamDataPushIfAhead, which integrates a remote
that moved with git/cloneSync). The configured author identity is written into the store repository's
own config. The board is made ready by the set-up front after this returns, never here. Non-zero only
on a failure.

~~~text
A CALLER THAT HOLDS THE STORE LOCK COMMITS HERE: the thread takes that same lock for itself, so a request to it from inside a hold
is a process waiting on a lock its own caller holds. The commit path is re-entrant, so it runs under the caller's hold.
~~~

~~~text
THE STORE'S OWN HISTORY, OR NONE. A data folder with no repository of its own, placed inside another repository's work tree, resolves
that repository: committed there its files become the other repository's history, which is how a check rig's scratch file reached the
shared store. A store that is no repository root commits nothing, and says so once.
~~~

~~~text
THE STORE'S OWN .local IS NO TEAM DATA: it holds the local state of the workspace that runs the tooling. One already tracked
is let through, and only so that its removal can be committed by this same step, which is how a stray leaves.
~~~

## sh-lib/member/AgentsTools.MemberWorkspace.include

AgentsTools.MemberWorkspace.include -- the workspace a team-member operation runs in.
Functions only; sourced at the entry of DistroAgentsTools, before its context is resolved.

THE THREE WORKSPACES OF A RUN. EXECUTES: the workspace an operation is run from -- its
team data and board, its temp, its sessions and sandboxes, its comms settings. PAYS: the
same one, unless another is named to pay (SPAWN SETTINGS, below) -- the CLI services and
their credentials a member is spawned with. THE MEMBER'S:
the workspace the member is set up in, which it brings two things from, its skillset
folder and its default access, the standing access that is its own there. So no
operation is carried to another workspace as a whole: a member set up only elsewhere on
this machine is invited here, and only its skillset source follows it, and those of its
own settings this workspace holds none of (SETTINGS FALLBACK, below). A client-* member
is invited like any other: which organisation its operation reaches is said by the
operation's prefix and its address (AgentsTools.CommsSlack.include), never by a workspace.
The member's part of one operation: prints `<skillset root><TAB><member's workspace>` for
a member set up only in another workspace on this machine, and nothing for one set up
here, or unknown to the machine's members index, whose operation reads this workspace's
as it always has. rc 1, with one message naming the member, the workspace we run from,
what is missing and where it was looked for, only when the member's part cannot be
brought: its workspace is not on this machine, or its skillset cannot be read. The
invited member works from the member set view of the workspace it is set up in, whole,
so that view must hold the team's own folder (magic-team) too: checked here, once, so no
later reader of the team's files meets a half view and goes on with an empty result.
The view is resolved here, per call, from the member registries' answer for where the
member is set up: a member set root a caller carries is never read for it, so no caller
decides which folder an invited member's skillset is read from.
THE INBOX WRITES READ NO SKILLSET OF THE MEMBER THEY NAME. --upsert-inbox-inquiry names the
member whose inbox it files INTO, and the note and reflection name the writer: each writes into
the team data of the workspace the call runs from, and reads not one file of that member. A
bring here would gate the write on a skillset it never opens, and refuse it for a member set up
in a workspace the caller's own view does not cover. Nothing is brought, and the call runs on.
The intern op is named too: it is the operation these three reach the writer under, at both the
tool file's door and the dispatcher's.
The workspace an invited member is set up in, as a path, for a reader of that member's
own facts there: its mark and alias, which are its row of that workspace's names registry
(AgentsToolsCommsSlackMemberPresentation). Nothing printed, rc 1, for a member that is
not invited. Silent, as AgentsToolsMemberInvited is.
The workspace a member is set up in, from the machine-wide member directory, the
member homes and the workspaces this machine knows, all in $HOME/.agents/magic-team
(AgentsTools.TeamRegistry.include, AgentsTools.MemberHomes.include, LocalTools.Places.include).
Order: the current workspace when the member is there, else the member's home, else the
known workspace where the member is a source link, else the first known workspace that
has it. A member registered only from a workspace without agents (source-declared) runs
where it was asked. Prints the path to switch to, and nothing when no switch is needed:
the member is in the current workspace, is not in the directory (its operation refuses
as it always has), or the current workspace is not in it. Refuses, naming the cause, when
the member is in no known workspace or the chosen workspace is not on this machine.
A workspace known on this machine, by its name: the root, among those this machine knows
(LocalToolsPlacesWorkspaceRoots, from $HOME/.agents/magic-team), whose last segment is
that name; the name of the workspace we run from is that workspace. Prints its path.
rc 1 where the name names none, the reason printed in the path's place: no bare name, no
known workspace of that name, several of them, or a path not on this machine.
SETTINGS FALLBACK. A setting is read from the workspace we run from. One exception: a
member's OWN settings of a system, where this workspace holds none of that system for
it, are read from the workspace the member is set up in on this machine. System by
system, and each whole: one setting of a system held here, and that system is read here
alone, what it lacks here too, so no credential is ever put together from two
workspaces. A system is one comms family of the dispatcher (--<system>-*),
and its settings are the keys that begin with its name. Never borrowed: the team's own
settings (the magic-team scope), a key that is no system's, and anything of a member
that is set up here. The tooling says so in one line, where the member is invited
(AgentsToolsMemberSettingsBorrowedSay).
For a line that says a member's own settings are read from the workspace it is set up in:
a client-* member's own settings are the other organisation's, read on the client side
alone (AgentsTools.CommsSide.include), and such a line is said before the side of the
operation is known, so for such a member it says which side reads them. Nothing for any
other member.
The workspace named to pay for one spawn of a member, as a path: the name given for
this one spawn, else the payer the calling session inherited, else the member's own
setting. Nothing printed where none of them names one: the workspace's own naming, if
it has one, then decides. One function for the spawn and for the brief built ahead of
it, so both settle the same payer. rc 1, with one message under the caller's label,
where a name names no workspace this machine knows.
An inherited payer is a path already, settled by the spawn this one is made from:
it holds for every spawn below that one until one of them names its own. Checked as
a name is, because every other rung refuses a payer it cannot resolve: a path that
is no directory would otherwise pay this spawn from the caller's own default.
The line of a write that ends a borrowing. A setting of a system written here for an
invited member, whose settings of that system were read from the workspace it is set up
in until then, makes the system this workspace's: it is read here alone from then on, and
what that workspace holds of it is no longer read. Said once the write is made, on
stderr, by key names only, never a value. Nothing where the write left this workspace
without the system, or where that workspace holds no other setting of it.
Its mirror, the line of a delete that begins a borrowing. The last setting of a system
this workspace held for an invited member is deleted here, and the workspace the member
is set up in holds settings of that system: they are read from there from then on. Said
once the delete is made, on stderr, by key names only, never a value. Nothing where this
workspace still holds a setting of the system, or where that workspace holds none of it.
Where one option is read from when it is not this workspace's own scope, in
agentsConfigOptionElsewhere (a path, or empty: the option is this workspace's): a spawn
setting or a team tier setting, from the workspace that pays; a member's own setting of a
system this workspace holds none of, from the workspace the member is set up in (both above).
rc 1 where the workspace that pays names none.

## sh-lib/questions/AgentsTools.PendingReplyCollect.include

AgentsTools.PendingReplyCollect.include -- collects the answers to AskQuestion
questions nobody is waiting on. Definitions only, sourced by the
--intern-op-pending-reply-collect arm (AgentsTools.InternOpPendingReply.include).

Each open record is read once and never waited on: one --wait-for-input round
with a zero bound, over the question's own thread, since the question -- the same
probe and the same answer rules a live wait uses. A plain question its item's Decisions
already answer is closed from there. A readback, decision or permission is read only by
the main loop's pass over ended and stale records, through the escalation op that reads
and applies every verdict; a session's own collect never reads, closes or grants one.

Pure tooling, run by the tooling itself: no model is called anywhere here.

## sh-lib/grants/AgentsTools.Grants.include

AgentsTools.Grants.include -- the grants: declared, unrolled, and per session.

Three files, each built from the one before, never edited at runtime:
  $MMDAPP/.local/agents/permissions.registry   this workspace's declared grants, one row
      `member:workspace:kind:grant` each, written by --make-agents-indices from project.inf
      (AgentsToolsGrantsRegistryWrite). The rows of the registered workspaces without agents
      are written here too, `.` unrolled to their own root. The machine-wide set is every
      workspace's own file, through the pointers in $HOME/.agents/magic-team.
  $MMDAPP/.local/agents/grants.index   every member's rows, fully unrolled: `*` one row per
      member, the floor, ceilings, unresolved names kept as rows that admit nothing
      (AgentsGrantsIndexBuild.awk). A grant written `approve:Edit(/glob)` is a write BY
      APPROVAL, a read row and an `approve` row: the member reads those files, and its Edit
      or Write of one is neither refused nor applied but HELD, shown to the human-owner and
      applied when he approves (AgentsTools.InternOpChange.include) -- unless a grant given
      for its task, its session or the one call allows it. What the member holds standing,
      or by the floor, never comes ahead of the approval.
      Built by --make-agents-indices; a reader finding it stale or missing rebuilds it
      (AgentsToolsGrantsIndexEnsure).
THE TESTING DIRECTIVE, `magic-team:testing:<project-glob>:<sh-test-path>:<host-glob>` in the Declares of a
project, and its one reader. It names the sh-test folders of the projects of the declaring workspace whose
name (the last segment of the id) the glob matches, and it is read for two ends alike: magic-tester's write over
them (AgentsToolsGrantsDeclaredText) and the folders eligible for the testing system (AgentsToolsTestingFolders).
The host glob is the last field and works as a place directive's does, so a path keeps its own colons. A line for
another host gives nothing; a malformed line, and a path that leaves its project, are skipped with a warning; a
glob no project matches gives no row.

## sh-lib/member/AgentsTools.MemberWorkspace.Settings.include

AgentsTools.MemberWorkspace.Settings.include -- the settings a spawn reads from the workspace a member is set up in, and the record of
what was read: split from AgentsTools.MemberWorkspace.include, because the member-first paths bring a member and never settle a spawn's
settings, and this half is parsed only by the spawns that do.

Whether a key of the magic-team scope is a spawn setting: the CLI service, the harness
tier, the model of the light or main tier (F10.2), the endpoint a preset names for its service
(HARNESS_ENDPOINT_URL, read of its PRESET_ENDPOINT_URL), the restart threshold a preset names
(PRESET_CONTEXT_MAX_SIZE), the lifetime of the input cache, or a credential a harness leg declares for itself (HARNESS_CREDENTIAL_NAMES, the
names the console exports, which are the vendor CLI's own two as well).
The workspace spawn settings are read from, where it is not the one we run from: the path
the spawn operation exported for its spawn, else the workspace this one's own magic-team
scope names for every spawn. Prints its path, and nothing where this workspace pays for
itself. rc 1, with one message, where the workspace named for every spawn names none.

## sh-lib/slack/AgentsTools.InternOpCommsSlackSend.include

AgentsTools.InternOpCommsSlackSend.include -- --slack-send-message, with the mention and presentation helpers only it uses.
Sourced lazily from AgentsTools.MemberCommsSlack.include by its own arm, and only by it; relies on being
dot-sourced for $1/$@/$MDSC_CMD. Rationale and mechanism: myx.distro-agents/MAGIC.md.

No target named: the session's own channel, by the kind it recorded (F3.2). One rule for every
entry point that reaches this operation, harness and MCP twin alike: `full` the session thread,
`track` the tooling thread, `none` the root-native printback channel -- and, for a session with
no kind recorded, the session thread where one is on record, else F2.3's printback mark
(AgentsToolsCommsPrintbackSessionOwnTarget). An ad-hoc/solo spawn holding no channel of its own
keeps today's explicit-target requirement exactly -- the error just below fires as it always has.
The session's own channel is our own organisation's, so it is no default on the client side.
EVERY MEMBER POSTS IN ITS SESSION'S THREAD, NEVER AT THE ROOT OF THE TEAM CHANNEL (his design: the team channel is open, and a
report, findings or handback is internal): a magic-team target from any member, in any session, is delivered to its own session thread, else its
parent session's thread, else the coordinator's duty-session thread, else the human-owner's conversation with the bot, addressed to magic-coordinator unless it names someone.
Only a step told to post in the channel passes: --told in argv, or a work-duty's day-first greeting (its record carries
`day-first: yes`, and its first post to magic-team this month is that greeting).
THE ROOT-NATIVE PRINTBACK KIND THROUGH A SESSION ADDRESS (F2.3): where a session's
external side is its printback channel, session-current and session-parent resolve to
`printback:<session>` and the message goes by that driver, exactly as one naming the
channel-id itself does (above): no Slack grammar, setting, identity or call stands
behind it. The send's own arguments are the driver's to read.
A PERSON OUTSIDE THE TEAM IS ANSWERED IN THE THREAD OF THEIR OWN MESSAGE, AND ONLY A KNOWN PERSON IS WRITTEN TO (the team
rules, Channels and threads): a top-level send into a conversation goes into the thread of the newest message the person
asked this member in, the one the Wait handed it (schedule/owed/<member>). It must have been noted within three times MDAT_OWED_REPLY_SECONDS.
With none, it goes into the thread the session was started for, where that thread is in the conversation.
With neither, it opens a new subject as named. `--told` and `--update-ts` keep the post as written.
The contact store must know the person, else the send is refused (AgentsToolsContactAssertKnown, the one gate).
The human-owner's conversation and a team account's are not this case for the gate. They follow the thread rule all the same.
Slack's own chat.postMessage `metadata` object. Every send carries
one identifying its own acting member, read back by
AgentsSlackMessagesFormat.awk's `[sender: X]` annotation -- this is
what tells one member's post from another's under the one shared
bot account. An explicit --metadata below replaces it outright;
bareness of $memberName is already asserted above, so it never
needs JSON-escaping here.
What the tooling sends itself is marked `tracking: tooling` (a member's own send, MDAT_SEND_FLOOR=hold, set by its stub, is not): the readers that
decide whether something is input leave a tooling post that is not addressed to the reader out (AgentsTools.TrackingDrop.include).
THE ORIGIN OF THE POST (epic S6, "a post outside its own session thread states its origin routine and its real sender
member"): the routine of the run that sends, read once from its own spawn record, short (`work-duty`,
`supervision-session`); `console` for a send from no run. Three coordinator runs, a duty, a supervision and a console,
post under one name and one alias, and the owner could not tell which spoke. The origin travels in the metadata here
and in the author line below, as `@alias/origin`, a form `memberSendHeaderLength` accepts (`@[^ ]+`) and the mention
converter skips (a slash is outside a member name).
The sender a message carries is its acting member, whatever metadata the send is
given: a reader tells whose answer a post is by it (AgentsSlackThreadAnswers.awk).
No backslash escape is taken, so a key cannot be written another way, and every
`sender` in it names the acting member.

THE TYPE COMES FROM SLACK, NOT FROM THE ID. Only the `U…` shortcut
below is sound -- that target IS the party, so it can never be
anything else. Every other prefix is an assumption Slack does not
honour: a modern mpim is issued a `C…` id, so the arm that used to
read `C…` as "a channel, never a DM" and skip the lookup made the
mpim branch UNREACHABLE -- measured live on two real mpims, both
`C…`, both rendering "@here". `conversations.info` is asked instead
and its own `is_im`/`is_mpim` answer routes the rest.

The cost is one `conversations.info` per send that names no
addressee, a real channel included -- there is no cheaper test that
is also correct, because the id prefix is precisely the thing that
turned out not to carry the type. Worth paying: the fallback it
replaces is "@here", which in an mpim pings every participant in a
live client conversation on behalf of a message addressed to nobody.
That is the harm this lookup buys off, not merely a vaguer header.
A lookup that answers nothing still leaves "@here" rather than
failing a send over a header field.
Whether the addressees are ids the send read itself, below, and not words of its caller.
The reply goes to its author, set here from what it answers: the caller's addressees do not replace it. A person who is not the
human-owner is written to only as a known contact (AgentsToolsContactAssertKnown, the one gate), in a channel as in a direct
conversation; an unknown author is refused with the escalation the gate writes.
A post whose caller names someone is never re-addressed to the human-owner: he is tagged only by a message for him.
The sender is not addressed to itself, in ANY conversation type.
Compared against the account this send actually posts under --
auth.test on the identity the send itself uses, the same identity
selection the two calls above make -- never the member's roster
id, which is a different account whenever the posting one is not
the member's own: under --identity bot, and for a member holding
no user token at all, which falls back to the bot with no flag
involved and whose roster id reads back empty, so the old test
matched nobody and the sender addressed itself. In a one-to-one
DM the counterpart is the other party by construction and this is
a no-op, which is why it is written once for every shape rather
than once per shape.
A DIRECT MESSAGE HAS ONE OTHER PARTY (a reply to one person went out headed for another): in a
one-to-one conversation an account the caller names as the addressee is re-addressed to that other party, and the send says whose
conversation it is. A word that is no account (a team member's name) is not judged here. In the human-owner's conversation nobody is
re-addressed to him: he is tagged only by a message for him.
Every addressee that resolved to a real Slack account, which is the value a
wait qualifies an answer against. A roster alias with no account of its own
adds nothing here: it can be addressed, and it cannot be recognised as an
author, so a caller is told the list is empty rather than given a name that
would never match.
What the word is. An account or a conversation only by the whole shape of a Slack
id: upper-case letters and digits and nothing else, nine characters or more, as
the one address resolver holds a bare id (DistroAgentsToolsResolveTarget), a U
first for an account and a C, D or G for a conversation. Never by its first letters
alone: a word that only began like an id reached the header and the blocks as it
was given. An id the send read itself, the other party of a direct message, keeps
the length it came with, and is held to the letters and digits all the same.
AN ID A CALLER NAMES IS ONE THE TOOLING HOLDS: a run tags a person only where it read that
account, so the same gate a reply's author and a member's name pass is asked of it here. The
conversation this send resolved to, and an id it inferred, are its own reads and are not
asked. An `<@U...>` the caller only quotes, in the body, is never looked up at all.
The handle half of the field, in the two forms the same
field takes. Where the member has a Slack account, both
are that account and Slack renders its real handle; where
it has none, both stay the roster alias as plain text.
A client is the exception: its only Slack account is in
another workspace, where a foreign id renders wrongly, so
it keeps the plain alias; the one id used is the sender's
own in an external send, the account it posts as. In an
external send a client addressee reads under the names of
its own row, or of the sender's external presentation when
its row lacks one, and never under its identifier.
No named addressee: the message is for whoever the conversation holds -- EXCEPT IN A
THREAD. A thread reply already reaches the people in that thread and nobody else, so an
"@here" there is at best noise and at worst a channel-wide ping from a message that was
only ever meant for a handful: on 2026-10-27 ninety-seven thread replies carried
"→ @here" into a client's channel because this default applied to them. A reply says who
it is for in its own words, or names them, and gets no default addressee.
@HERE ONLY WHERE THE CALLER MEANT IT (--address-to @here). A reply is addressed to the author of the message it answers (above).
A bare message naming nobody heads itself to "this conversation" in plain text, which pings nobody.
The newline is deliberate: Slack flattens it to one space, which is
exactly the ". " seam, and where no blocks travel and nothing
flattens, the body still starts on its own line.
A REPEATED MESSAGE IS A LOOP, NOT A CORRECTION (his ruling): the same body to the same place within the half hour is refused unless
--again says the repeat is meant. It is judged after the floor, so a body the floor holds back comes back as its CORRECTION, never as
a repeat; and on the whole body, not its first line, so two asks under one caption are two messages. The last fifty sends of the
run are kept by the session store (AgentsSessionSentRecentAdd) as `<epoch>\t<place>\t<cksum of the body>`.
One line per send outcome in a durable local log, as console.log is for a
console: a session that did not send can still read what happened. Outside
the team-data store, so a send adds no commit. Target, identity and outcome
only -- never the body, never a token, never Slack's raw response.
Rolled over monthly, like audit/: comms-slack-send.YYYY-MM.log, the UTC
month of the line's own time. Columns: time, member, target, channel,
identity, ok|failed, reason, session id (last, so positional readers of
the first seven keep working; '-' when no session is known). The session
is resolved by the same rule as AgentsHarnessSessionKey.
A message recorded before its post (F9.1) whose post failed stays in the chat file. A `retry` goes into
the cache outbox of its channel (S21.13, AgentsTools.CommsCache.include): one queue per channel, pushed
by the communications reader, posting the very payload that failed. `unknown` where it may have been
reached (never posted again), `refused` where Slack answered and said no (never posted again), stay
verdict records of the session. Quiet, and the send fails as it did.
THE BLOCK IS THE SESSION'S FROM NOW, WHETHER SLACK ANSWERS OR NOT: its conversation is the thread already, its ts is set by the
writer when it has posted. A reader's floor passes a block with a conversation, so a slow or failing Slack holds nothing back and
the order of the file is the order everyone reads (AgentsSessionChatRead.awk). The copies of it in another session's file keep
their rows for the writer, which sets the same ts on them.
WHAT WAS POSTED, AND TO WHOM, as named fields a caller reads rather than a
response body it has to parse. The pair this feeds is a question and its
answer: the answer arrives in the thread of THIS message, after THIS ts,
from the party named here -- so all three are reported by the side that
already resolved them, and the wait reads the same values instead of
resolving them a second time and possibly differently.

On stderr, beside the other diagnostic fields this operation family emits:
stdout stays the response body byte for byte, which is what every existing
caller already reads.
THE ARRIVAL IS WRITTEN WHERE THE WAIT WATCHES IT (AgentsTools.WakeMarker.include): a message to a member
wakes that member's waiting session in about a second, on a source it reads out of a file, instead of it
waiting for the wait's next look at the costly Slack source. A post into a thread, addressed to a member
there, wakes it the same way: `address_to` names who it is for, exactly as a DM does. An edit is no
arrival, and a post naming no member at all has none to wake. Quiet and best effort: the message is
posted, and the marker only shortens the wait for it.

## sh-lib/wait/AgentsTools.MemberWait.include

The comments of this include are kept in "The Wait includes", section 15.

## sh-lib/wait/AgentsTools.MemberWaitRun.include

The comments of this include are kept in "The Wait includes", section 15.

## sh-lib/wait/AgentsTools.MemberWaitSources.include

The comments of this include are kept in "The Wait includes", section 15.

## sh-lib's folder list, and the check that names it

`sh-test/common/AgentsShLibFoldersCheck.test.sh` names fifteen folders plus `templates/`, `help/`, `client-hooks/` and `vscode-fragments/`. The tree holds further folders with real content outside that list, and the check's `common/` rule is a default list too. Both lists are the check's own stated defaults for the maintainers to review; widening either is a ruling, not an agent's edit.

## sh-lib/common/AgentsTools.CommonOptions.include

AgentsTools.CommonOptions.include -- the common option set of the commands of myx.distro-agents (F2.2 of the refactorings epic), and the operation that
shows the context they resolve (--intern-context-show). Sourced for its functions only.

THE FIVE OPTIONS, given as a run directly after the operation word, never later (the value of another option can be spelled the same):
  --team-member <team-member>                      implied from MDAT_SPAWN_AGENT; at the console user-<account> (USER); with no account, nothing, and the call is refused
  --session-id <session-id>                        implied from MDAT_SESSION_ID
  --spawn-id <spawn-id>                            implied from MDAT_SPAWN_SESSION_ID, or `shell-console` for the shell CLI (the record's `spawn-id`; not the session id)
  --select-workspace <place-name|absolute-path>    implied by MMDAPP, resolved to an absolute path on input
  --tooling-origin <spec|absolute-path>            implied by MDLT_ORIGIN, resolved to an absolute path on input; the spec is `source` or `.local` of the workspace
Each entry point of the tooling takes them at the head of its main function (AgentsToolsCommonRun); the operation never sees them.

THE MEMBER POSITIONAL IS RETIRED, FOR GOOD (S21.3, the owner's ruling). An operation whose help syntax says `<team-member>`
(or `<member>`) first (the one list, the 📘 syntax index of Help.DistroAgentsTools.help.md) gets the resolved team member
placed in that place always, from --team-member or the environment, so no operation body changes and its own checks
(AgentsToolsActingMemberCheck, AgentsToolsClientCallerCheck, the caller-check layer) see the very value they saw. A caller
still naming the member positionally gives the operation one argument too many, which that operation's own check refuses.

WHAT A MEMBER SESSION MAY NOT DO. A spawned session acts as one member (AgentsToolsActingMember): for an operation that takes no member positional, a
--team-member naming another is refused as AgentsToolsActingMemberCheck refuses it, and the console may name only its own default, user-<account>, never
another member (F6.10: a console answers as user-<account>); --session-id and --spawn-id may only restate its own; --tooling-origin may
name only the origin (`source` or `.local`) of a workspace this machine knows, as a gate run from a tree the member controls would bypass every gate; and
--select-workspace may name only the workspace it is in or the one the member-workspace resolution (AgentsTools.MemberWorkspace.include) gives the member.
The console, a call from no member's session, is unrestricted in these; for the member it answers as user-<account>.

Whether an operation REQUIRES a common option where the context does not hold it: its help syntax writes the option unbracketed with its common placeholder
(`--session-id <session-id>`), where the bracketed `[--session-id <session-id>]` is implied from its variable and may be left out.
ONE pass answers all three, into agentsCommonNeeds: the caller asks once for each option, and a pass each read the 487 KB help file three times
on every tool call. agentsCommonNeeds is space-padded, so a membership test is `case " $agentsCommonNeeds " in *" $opt "*)`.

- **The common option set is placed in front of an operation only where its first word is the member.** `sh-lib/common/AgentsCommonSyntaxIndex.awk:17` marks a row `agentsCommonFirst=yes` where the first word of its syntax line is `<team-member>` or `<member>`.
- **A bracketed member may also open the line, under one condition.** `:18` marks the row where the first word is `[--team-member` and the word two places on is not `[--session-id`. A line whose member option is followed straight away by a session option states no member position to fill.
- **Every other line is marked `no` and gets no member in front of its arguments.** `--upsert-inbox-inquiry <target-member>` is the instance: its first word is another member, so the acting member is never placed there.
- **The mark is read once, by the front door.** `sh-lib/common/AgentsTools.CommonOptions.include:224` places the resolved member only where `agentsCommonFirst` is `yes`. The index serves the mark from the kept manual, so a rule there is read from `Help.DistroAgentsTools.help.md` and not from each tool file.

## The ladder, and what a call path may read

A call path takes a kept measure or an index, never a walk of a store. The ladder, from the cheapest rung:

1. **The live list**, `.local/agents/live-sessions`: one line per session whose control thread holds it, written where the thread takes
   the session and removed where it leaves. Eleven lines on a store that has held thousands.
2. **The session's own prepared files**, `.local/agents/sessions/<id>/control/`: `state`, `pid`, `lock`, and `live.rows` -- the session's
   rows as the registry renders them, written where its state is written.
3. **The registry**, `.local/agents/spawned-sessions.registry`: the stable, conservative rows -- tracking name, session, parent, host,
   owner, status, exit, spawn, agent-log, session-thread, workspace. Built by a walk once. A record written does not rewrite it:
   it rewrites that run's own block, `.local/agents/spawned-rows/<tracking name>.rows`, in the registry's seventeen columns
   (`AgentsToolsSpawnRowsBlockWrite` in `AgentsTools.SessionStores.include`, called from `AgentsSpawnRecordWrite`). No reader walks for what a file already says.
4. **Unprepared session data**, read only where the rungs above do not answer.

Presentation data -- a title, a chapter, a comment, a tally -- is not a registry column: a tool call never reads it, and the readers that
show it take it from rung 2.

## What the pass reads, and what it cost

The advance pass asks the registry render for `live` and gets the live list's rows from their prepared files: no registry read, no
  rebuild, no measure.

## States a session shows

`running`, `busy`, `starting`, `waiting`, `paused`, `awaiting-review` are active; a session that ended within **ten minutes** stays in
the active list with its own `finished` or `failed` state, read from the minute its last run closed, and leaves after that. Dead history
is asked for by name (`--all-sessions`), and `AgentsSpawnedRetentionPrune` removes a dead run's folder once nothing has written it for **14 days**, twenty a pass.

## The console app's own screens, and what their checks stand at

- **a session row printed before the phase column existed was taken as closed.** `parseSessionRows` now reads the phase from the
  row's own state when the row carries none (`running`, `busy`, `starting`, `waiting`, `paused`, `awaiting-review`, and
  `unknown-foreign`, which is another host's and not this console's to close). That one change took `Control` from 35 of 47 red to
  green and `Pane` from 21 of 63 red to green.
- **another host's session is active, and closed excludes it**: `Active Sessions` keeps `unknown-foreign` although its own row says
  closed, because nothing on this host can have seen it end; `Closed Sessions` never holds it, and its tail keeps its own state
  rather than a false "ended just now". `ActivityCheck` holds this at 53 of 53.
- **A screen whose case starts a stand-in live session or drives a real terminal cannot run in this sandbox**: `/bin/sh: /bin/ps: Operation not permitted`, and `pty.openpty` raising `OSError: out of pty devices`. That is a fact about the machine, not a licence for the code.

## Open: the Activity root still reads the session list

The shape that removes that read is built and measured: the root reads one prepared line (`--manager-session-summary`, a file, no store walk) and the six
sections stand on one list read of their own. With it the root makes **0** list calls and `Activity` passes 53/53, twice measured. What blocks it is the
count the other checks make: the shared list is started **once per level** that shows it, so a case visiting two lists counts two calls, and the list is
re-read where the tree has one read for all. A shared cache key -- one key several levels stand on, read once and held by its `period` -- is what settles it.

## What one look of the screen costs, measured

The list the screen reads, `--manager-session-list`, is prepared once and kept five minutes beside its target, per question. The schedule ask that runs beside the list keeps its minute in `schedule-thread/ask-due.stamp`, with no per-process counter deciding it.

## The screen's reads, and what a look costs

The manager rows are built once and kept thirty seconds, written aside and put in place by one rename. The active and waiting lists keep their own copy, each named by its own question. The selection rest before the left pane reads an item is 250 ms (`REST_SECONDS = 0.25`), so a selection running down the menu reads nothing for the rows it passes. An operation the screen asks for at its root is replaced with what the screen already holds where one exists; `list:activity` stays the session list, and the six sections of `Activity` are its rows.

The board status read, `--tasks`, is kept thirty seconds in `.local/agents/tasks.ready`, written aside and put in place the same way. `MDAT_TASKS_REBUILD=1` forces the read, for the checks.

## A wide retest request yields to the narrow ones waiting behind it

- **A retest drain's own runner stops at a check boundary when a narrower request waits.** The drain names the queue's waiting folder in `MDAT_RETEST_YIELD_DIR` (`sh-lib/member/AgentsTools.RetestQueue.include:60`, `:62`). A plain run and a check name nothing, so the boundary is a drain's alone.
- **Narrower means fewer tests than the request in flight has still to run.** The runner counts its own receipts for what is left, in `AgentsRunNarrowWait` (`sh-test/runner/AgentsRunExecute.sh:1006`). A request naming no test is the widest there is, and any request naming tests narrows it.
- **The stop is the worker's next check, never a test already running.** The note `retest-yield.txt` is written by the first worker to reach it. Every other worker reads it before handing out a check (`AgentsRunExecute.sh:1035`).
- **What a stopped run did not reach returns to `waiting/` as a new request with a new id.** It carries the original's `by`, `why`, `about`, `origin` and `workspace`, and `returned-from` naming that original (`AgentsTools.RetestQueue.include:447`). The original's verdict reads `YIELDED` (`:194`). Both carry the bare request id, which is what `--retest-result` takes, never the `.request` filename.
- **The narrow request runs inside the same batch.** What waits for that copy is folded in and the batch goes another round (`:453` to `:465`). Ten rounds is the cap, and a batch at the cap puts what it never reached back into `waiting/` (`:463`).
- **A drain that is signalled ends its own runner tree.** The runner starts in a process group whose pid and start time go into `drain.lock/run` (`:239`, `:297`). The group is signalled only while the system still knows that pid as that process.
- **A drain that takes a stale lock ends the dead batch's runner before it starts its own.** The same function runs on the stale-lock path (`:342`) and from the drain's own EXIT trap (`:349`). So a drain told to end leaves no lock standing.
- **`AgentsToolsRetestDrainEnd` reads `drain.lock/run` and not the holder.** A lock without that record therefore signals nothing, and the next drain only removes the lock.
- **The boundary is a drain's, never a run's.** Section 15 of the check holds it. A plain `AgentsRunTests.sh` run goes on to its next test while a narrow request waits, and answers no request.

## AgentsToolsScheduleWorkDuty: the emergency floor admits only an inquiry the coordinator sent

- **The emergency floor admits a member other than the coordinator three ways.** One is a pending board task it owns carrying `mark: emergency` or `mark: urgent`. The marks are read into `dutyOwners` by the awk at `sh-lib/schedule/AgentsTools.DispatcherSchedule.include:1949` to `:1953`, and the ownership test is at `:1966` and `:1993`. Another is an item of kind `inquiry-*` in its own `incoming/` carrying `from: magic-coordinator`, read at `:1967` and `:1994`. The third is a call by name, which is not this floor's business.
- **An item's kind is its filename prefix, never its `type:` field.** So a `note-*` the coordinator sent starts nobody. An `inquiry-*` from any other member starts nobody either.
- **The admission line is a byte-for-byte grep over `"$dutyInbox"/inquiry-*.md`, at `:1969` and `:1995`.** Three spellings of the sender line therefore refuse a task its reader meant to take. They are `From:` with a capital F, a trailing space, and a CRLF ending.
- **An inquiry file that cannot be read refuses too.** The grep exits 2 there, and the line still refuses. An inquiry from the coordinator alongside a note from it admits, so the note is neither a help nor a harm.
- **The order a duty works that input in is the routine's, not the scheduler's.** For `magic-coordinator` the routine is `magic-coordinator.work-duty.routine.md`, written under `magic-librarian`'s pen.

## harness: an answer stopped empty at the provider output limit

- **A run whose answer the provider stopped empty at its own output limit continues once, instead of ending.** The limit is `finish_reason` `length` on the chat wire. It is `max_tokens` on the Messages wire.
- **The continuation writes a `CUT:` line and starts a fresh leg.** That leg carries the original task, the CheckList, and the dispatch item's Decisions (`AgentsHarnessStateOnDiskText`).
- **A second such end with no round between stops the run.** The cause is kept in `<session>.refused`, and `harnessCutRound` measures the round between the two.

## comms: a contact's own address in CommsResolveTarget

- **`AgentsTools.CommsResolveTarget` resolves a contact's own address from `contact:<id>`, with or without `:<ts>`.** It prints `client:<value>`. The value comes from that record's `slack-id`, else its `slack-conversation`, with the record's team label dropped (`sh-lib/comms/AgentsTools.CommsResolveTarget.include:155`).
- **The address is on the other organisation's side.** A contact is reached through the `client-*` member of its organisation, and that member is recorded on the contact.
- **A record with no Slack coordinate, or with several, answers rc 3 with one line saying so.** The person is never guessed between them. The line names the coordinates the record holds, or the tool that records one.

## sh-lib/schedule/AgentsTools.DispatcherSchedule.include: start-failure escalation hold

- **A start-failure hold is written only after the coordinator inquiry landed.** So a refused filing is retried at the next failure, not hidden for six hours. `AgentsToolsScheduleStartFailed` counts a key's failures in `starting/<key>.fails` and stops early while the count is under the limit (`sh-lib/schedule/AgentsTools.DispatcherSchedule.include:707`, `:723`, `:724`).
- **At `MDAT_SCHEDULE_START_FAILS_ESCALATE`, three by default, it calls `AgentsToolsScheduleStartEscalate`** (`:729`, `:736`). That function builds the inquiry's own name and text, and returns the filing's rc (`:739`, `:741`).
- **Only that rc 0 touches `starting/<key>.escalated`, which is the hold** (`:729` to `:731`). A refused filing prints one line naming it and writes nothing, so the next failure in the streak files again.
- **The hold lasts `MDAT_SCHEDULE_START_FAILS_HOLD_MINUTES`, 360 by default, and is aged on the pass clock** (`:752`, `:753`, `:765`). A success clears both the count and the hold. A start the routine's own lock refused is a wait, not a failure, and counts for nothing (`:711` to `:719`).
- **A hold made before the schedule thread started is lifted on that thread's first probe of the key** (`:756` to `:760`). Such a hold is a verdict on code the thread no longer runs.

## myx.distro-agents: the comms sweep's cut-off floor

- **A comms sweep source takes its floor from the cache folder when that folder has never completed a read.** The ingest reads `.ingest.txt` for its pointer (`sh-lib/comms/AgentsTools.CommsIngest.include:143` to `:145`). With no pointer it takes the newest message the folder holds, from `.state.txt` (`:149` to `:152`).
- **Without that fallback the two states feed each other.** The pointer is written only after a read succeeds. So no pointer means a whole-history read, which dies on the page cap, which leaves no pointer again (`:146` to `:148`).
- **The `.state.txt` value is used only when it reads as a Slack timestamp.** Anything not made of digits and dots is dropped at `:151`, and the pointer takes over from the first read that completes.

## Session delivery: where to start

A question about how a message, a wake or a tool call reaches a session has one file to open. This table is the index; the page it points at names the function that owns each claim.

- **Start here: [docs/session-delivery.md](docs/session-delivery.md).** One page: the four files of a session's chat, the single reader, the control thread, the tool dispatch, the one channel address, the wait sources, and the registry.
- **[docs/session-delivery-vocabulary.md](docs/session-delivery-vocabulary.md)** carries the overloaded words, one sentence each with its code home. Read it before a source header, not after.

| The question | Open this |
|---|---|
| Where is a session's incoming message stored, and what reads it? | `sh-lib/session/AgentsTools.SessionChat.include` |
| What happens to a message for a member whose run has ended? | `sh-lib/wait/AgentsTools.WakeMarker.include` and `sh-lib/session/AgentsTools.RegistrySpawnedSessions.include` |
| What watches a session's runs over time, and what does it do when one dies? | `sh-lib/session/AgentsTools.InternSessionControl.include` |
| Can a tool call return before it finishes, and how is its result collected? | `sh-lib/harness/AgentsHarnessRun.include` |
| What is the one address a message carries across Slack, the cache, a board item and the chat? | `sh-lib/comms/AgentsTools.CommsChannel.include` |
| Which floor sources does a participant get, and which does a duty get? | `sh-lib/wait/AgentsTools.MemberWaitSources.include` |
| How do I decide which session owns a thread? | `sh-lib/session/AgentsTools.RegistrySpawnedSessions.include` |
| What is the difference between a session wake and a duty rewind? | `sh-lib/harness/AgentsHarnessCheckpoint.include` and `sh-lib/wait/AgentsTools.WakeMarker.include` |

This table is a pointer, never a copy. Where a mechanism needs its detail, the owning file is the authority, and the page links to it rather than restating it.

The drift check `sh-test/magic/AgentsSessionDeliveryDocsCheck.test.sh` holds both pages: every cited path, line and function name, every bare `:NN` continuation, and every sentence's named function to that function's own body.

## The hold floor lets an emergency through and nothing else

- **An emergency item is still confirmed and advanced under a hold. An important or urgent item starts nothing.** The schedule's important-and-emergency step reads the hold from the pass's own flags (`sh-lib/schedule/AgentsTools.DispatcherSchedule.include:2119`, `:2125` to `:2137`). The pass calls it at `:2631` and `:2641`.
- **Every emergency item is confirmed, never only the last of them.** The step collects each into `markEmergencyItems` and runs the confirmation over the whole list (`:2141` to `:2143`).
- **A confirmation posts once per item and sets the emergency flag for 3600 s.** `AgentsToolsScheduleEmergencyConfirm` keeps one mark per item under `.local/agents/schedule/emergency-confirm` (`:2156` to `:2171`). The flag goes in through the schedule's own override. A post that fails removes its mark, so the next iteration tries that item again.
- **The rule it builds is that only `emergency` passes `holding`, and `urgent` still waits for the pace** (`skillset/magic-team/magic-team/reference/board-model.md:92`).

## A killed run reads finished, and the kill mark decides it

- **A killed run reads `finished`, never `failed`.** The console writes `killed-by` and `killed-at` on the run's record before it signals (`AgentsToolsManagerKillMark`, `sh-lib/run/AgentsTools.ManagerSessionKill.include:35`). The run's supervising shell then closes that record `spawn-failed`, the word a start that died on its own leaves. So the status word cannot tell an ordered end from a death.
- **`AgentsToolsRunKilled` reads the mark from the record's frontmatter**, at rc 0 where either `killed-by` or `killed-at` is present (`sh-lib/run/AgentsTools.RunState.include:61` to `:73`).
- **All three derivations ask it before they answer `spawn-failed`.** They are `AgentsToolsRunDeriveState` (`:83`), `AgentsToolsRunDeriveStateFromSet` (`:132`), and `killedOf` inside the row derivation of `sh-lib/session/AgentsTools.RegistrySpawnedSessions.include` (`:256`, asked at `:280`).
- **Liveness is read first, so a live run carrying the mark is never `finished`.** Each of the three tests liveness before the mark (`:83`, `:132`, `:280`).
- **The other two places that read a killed run's end agree.** The on-demand thread closes a record carrying the mark itself, as an ordered end, and asks nobody about it. A killed run is told as killed, by `killed-by` and `killed-at`, in the handback notice.

## The scan's cost, and the rows it skips

- **The scan reads the live and open run records alone.** Every record of the store passes one awk first, and the runs loop reads only the rows whose record is `spawn-started` or whose process is alive.
- **What is left is command count, not I/O.** A cut here is fewer commands in the per-record walks, and `PS4='+${SECONDS} ' bash -x` is how the walk is read.

## No known failures are carried

No failing check is carried as known. A red check is a bug, fixed in the change that found it, or a check that is wrong and changes with its reason written.

The runner refuses to run when a `known-failures.txt` sits beside it, and says so in one line. Its FAIL lines carry no owner and no excuse.

## The P4 duplicate class compares awk program text, so a copied `.awk` file is invisible

This heading is the corrected name of the section whose heading still reads `## The P4 duplicate class compares invocation text, so a copied .awk file is invisible`, which stands earlier in this file with the class's whole description. `--magic-section-upsert` writes a section's body only: no operation renames one, and none removes one. So the corrected name sits here, and the body stands under the old name until that gap is closed.

## A git write over a source tree is refused, on every shell channel

The human-owner's ruling of 2026-11-26: running git over the source is intentional damage. The enforcement is `sh-lib/common/AgentsTools.GitWrite.include`, and `sh-test/harness/AgentsBashGitWriteGuardCheck.test.sh` holds it.

- A SOURCE TREE is refused: the workspace's `source`, the tooling origin's `myx`, the installed `.local/myx`, and the source of each workspace beside this one, each outside a sandbox tree. `AgentsToolsGitSourceRoots` owns that answer and reuses `AgentsToolsSourceRoots`, so a rig's own copy is that rig's content and never the tree protected. `MDAT_GIT_SOURCE_ROOTS` adds a tree the answer cannot compute, and can only add a refusal.
- A subcommand that destroys what stands in a tree is refused: reset, checkout, restore, clean, stash, revert, commit, and every subcommand the list has never seen. add, pull, fetch, clone, push, merge, init and the read forms run anywhere.
- Two layers. The served Bash call's text is read before anything runs, with a shell function's body read as the commands it holds and the wrapper words before a command skipped, so `sudo git`, `GIT_DIR=x git`, `echo a | git` and `git -C <path>` are each read as the git command they are. Then a guard `git` goes first on the run's PATH, exported, so a wrapper whose text hides the word -- a script, an alias, a function from another file -- meets the guard at the write itself.
- The three shell channels share that guard, because the export happens in `AgentsUniversalHarness.sh` before any server is launched: the Bash tool, `mcp__myx_distro__execute`, and myx.common's own `lib/execShStdin`, whose shell this package never sees. A fourth channel added later inherits it by being started under the same harness.
- The boundary with the tooling's own git paths: those act on the team-data store and on rigs, which are no source trees, so `reset --hard` in `AgentsTools.TeamDataCheckoutRepair.include` and `reset --soft` and `checkout --` in `AgentsTools.InternOpItem.include` run unchanged. `AgentsTeamDataWritersCommitCheck.test.sh` proves the store-commit path still commits (41 assertions).
- The boundary with the sanctioned pull: `git clone`, `fetch` and `pull` run anywhere, and `GitClonePull`'s default `--on-conflict-fail` returns before it touches anything, so the palette tasks' pull keeps working. Its conflict branches do not: `--on-conflict-stash` stashes and `--on-conflict-discard` resets and cleans inside the source tree, and both now meet the guard. That is the intent, because both hide or destroy the uncommitted work this rule exists to keep.
- A refusal prints its tree, its subcommand and its rule, and returns 0 as every gate refusal in this harness does: the calling run goes on, and ending a run is the manager's walk, not this gate's. The stop is recorded by `AgentsToolsGitWriteRefused` in the run's audit log and its session thread, and the record is best effort, so a record that fails never lifts the refusal.
- A new guard `Make` follows `AgentsToolsLnGuardMake`: the text is compared, a changed one is written, and the guard folder is the one `guard-bin`.

## The apply lane: where `--repository` names, and what a scratch carries

- **`--repository` names the workspace root, never a tree inside it.** The lane resolves live as
  `$applyRepo/source/<namespace>/<package>/<relative-path>` (`DistroAgentsTesting.fn.sh:225`, `:347`,
  `:405`, `:491`). A repository below the workspace root therefore makes every listed path read as
  absent on live, and `plan` names a file that is there as gone.
- **A scratch for one change carries five things beside `source/` and `base/`.** `packages.txt` holds
  `<namespace>/<package>`, one a line (`:248`, `:254`). `changed-files.txt` and `apply-order.txt` hold
  the same paths as sets, and both `plan` (`:396`) and `apply` (`:462`) refuse a scratch where they
  differ. A `base/` copy of live's text, taken before the edit. And `source/`, holding this work's file.
- **`mark` is the only writer of the changed list, and it refuses a scratch copy already edited.**
  The one append is at `:235`, and `:227` is the refusal. So a scratch copy edited before it is marked
  cannot be marked at all: level it, then mark, then edit.

## A duty's cycle ends by its declared count, and starts on a scan taken for it

- A work duty's open CheckList items are its next cycle's input once it declares their count at its idle wait (`checklist_pending_count`). `AgentsHarnessIdleOpenRewind` (`sh-lib/harness/AgentsHarnessCheckpoint.include`) returns the conversation to the checkpoint with them only where the count equals the pending count, the routine's state note was written in this cycle, and no item is in progress. Otherwise the items come back in the conversation with one sentence in `harnessOpenNote`.
- No spin: `harnessOpenLast` holds the open-items text of the last such return, compared as text, so the same list is not rewound for twice. Any other wait result clears it.
- Every return to the checkpoint and every restart in place takes the routine's scan again (`AgentsHarnessScanFill`) and gives it inline after the cached prefix, up to `agentsDutyScanInlineBytes` (300,000) cut at a line. A quiet keepalive return takes none. The spawner gives the first cycle its scan the same way, by the file a start in place reads.
- A blocked or parked item's scan entry carries the state of the run its `blocked-on` names, its review word read from the run's dispatch item.
- The schedule's member flags live in `sh-lib/schedule/AgentsTools.ScheduleMemberFlags.include`, so a path that needs a flag (an inquiry filing) loads only that, never the whole schedule.

## The rules gate: a cut, the files served since, and the acts refused

Audience: developers of this package. A run that lost its context must hold its rules again before it writes, reviews or applies. The tooling records the cut and the files served since, and refuses the acts below until every rule file was served after the last cut. Nothing in text reminds the run.

- **The record** is owned by `sh-lib/session/AgentsTools.SessionRules.include`, three files in the session's folder.
  - `rules.cut` is one line, `<n> <UTC> <reason>`. `n` counts the cuts, the reason is `compact`, `restart` or `rewind`. A session with no `rules.cut` has no record and is never gated.
  - `rules.served` has one line a rule file, `<n> <file> <reach> <total>`: the cut it was served after, the last line served in one run from line 1, and the file's line count. A line of another `n` is stale, so a new cut re-arms every file with no write to this one. A changed total starts the reach again.
  - `rules.served-at-<checkpoint>` is the served set kept when a harness checkpoint is taken (`AgentsHarnessSnapshotTake`). It goes with its checkpoint (`AgentsToolsSessionRulesKeepOnly`, at a rewind and at `exit`).
  - `rules.wanted` has one `<skill>/<file>` a line: the run's set of rule files besides its own armed file, written at the cut (`AgentsToolsSessionRulesCut`). A rewind keeps it.
- **The rule files** are the member's own armed file and the run's set in `rules.wanted`: `magic-team.armed.md` and every `references:` line of the routine its spawn record names. Where `rules.wanted` is absent (no routine known, an old record) the set is the fixed list `agentsRulesKeys`: `magic-team.armed.md`, `magic-developer/reference/code-craft.md`, `magic-developer/reference/shell.md` and `magic-tester/reference/code-review.md`. A whole read of a skill bundle (`skill=<member>`) serves the team's armed file, and the member's own where the reader is that member.
- **The session** of a record is `harnessSessionId`, else `MDAT_CLIENT_SESSION_ID`, else `MDAT_SPAWN_SESSION_ID`, else `CLAUDE_CODE_SESSION_ID` (`AgentsToolsSessionRulesKeyInto`). The MCP request exports `MDAT_CLIENT_SESSION_ID` from the client's handshake id and blanks it where the client named none, so a child never reads its parent's record. The hook payload's `session_id` is the same id.
- **Who records a cut.**
  - The native client's compaction: `client-hooks/floor-after-compact.sh` (`serve` for Claude Code, `mark` for Grok Build and Copilot CLI). It works for any session, spawned or not. A session with no member is told as `magic-coordinator`, the identity a served call resolves.
  - A harness run's restart leg (both places in `AgentsUniversalHarness.sh`) and its rewind (`AgentsHarnessRewindTo`). A harness cut leaves the team's armed file served, because the harness sends it with every request, and each whole read in its prefetch reads.
  - A rewind names its checkpoint: the set kept for it is served again under the new count, since the context it returns to still holds those rules. A rewind to a checkpoint with no kept set cuts alone.
  - A fresh session, a fresh harness start and a native rewind record nothing: no hook event exists for the last, and a start is not a cut.
- **Who records what was served.** `AgentsHarnessToolSkill` (the harness and the MCP `Skill`) reads the footer of the text it returns, `... read N line(s) from line F; the file has T lines ...`, and calls `AgentsToolsSessionRulesServe`. A read of sections serves nothing. Pages read in order extend the reach; a read that starts past the reach does not.
- **The acts refused** while any rule file is not served since the last cut. Each refusal names the files and the one call that reads them, a `BatchTools` of `Skill` calls, each from the line it reached.
  - `Edit` and `Write` of a code file (`agentsRulesCodeKinds`: sh, include, awk, py, js, ts, go, java, xsl, css, html, sql and the like), in `AgentsHarnessToolsFile.include`. Markdown, JSON and every read pass. A change the owner approved is applied as it was shown.
  - `DistroAgentsTesting.fn.sh --apply-tool apply`. `mark`, `level` and `plan` stay free.
  - The accept verb of a review (`AgentsTools.InternOpReview.include`).
  - A dispatch that names a code file: the prompt of `AgentDispatcherTools --spawn-run`, and the goal and act-on of `DistroAgentsDispatcher --send-duty-dispatch`.
- **The first message after a cut** says that the rules are gone and what is refused, names the plans to read whole (the sketch, the sprint or epic and the board item the open work serves), and with open CheckList items says to continue the list, with their count and the item in progress: the hook's output for a compaction, the first message of a harness restart leg (`AgentsHarnessRunNotesBuild`), and the input of a rewind where one arrived. A rewind with no input puts back the very request it returned to, byte for byte, so it carries no note, and a keepalive is no arrival.

## A decision rewrites the item text it binds

- `--record-decision` of a member that lands at once (with a deciding party, his own message or his answered ask) takes `--rewrite-from <exact text it binds> --rewrite-to <corrected text>`. Without them it is refused, and nothing is recorded.
- `AgentsToolsDecisionsRewrite` (`sh-lib/board/AgentsTools.ItemDecisions.include`) replaces the exact text where it stands, under the item's `decisions-<item>` lock, then the receipt line is appended to `## Decisions`.
- The text must occur once, above `## Decisions`: absent, twice, or inside `## Decisions` is refused, and the item is unchanged.
- A confirmed readback (`--readback`) and the tooling's own `--intern-op-decisions-append` land as before, with no text to rewrite.
- The write keeps the item's inode and mode: the new text goes to a temp beside the item, and is copied over it with `cat`.

## A work duty's parent items never hold its rewind

- `--idle-wait` refuses a run whose CheckList holds open items its parent set (marked `parent` in the list's `.checklist-sources.md`), except a work duty.
- A work duty carries its parent's open items across its rewind as it carries its own: it declares their count with `--checklist-pending-count`, and the harness returns its conversation to the checkpoint with them.
- The test is `AgentsHarnessWorkDuty` (`sh-lib/harness/AgentsHarnessSpawn.include`), loaded only where parent items are open.

## A run reads the output of a run its member started

- The read gate (`AgentsHarnessReadGate`, `sh-lib/harness/AgentsHarnessAccess.include`) lets Read, Glob and Grep reach `<spawned store>/<run>/output/` when that run's record names this run's member as its `parent-member`. A review then checks the handback against the work itself.
- Read only, and the output folder only: the run's record, conversation and other files stay refused, and so does the output of a run another member started.
- It is decided on the refusal path alone, so an allowed call pays nothing for it. The store path comes from `AgentsSpawnedStoreDirInto`, the record from `AgentsSessionRunRecordInto`.

## His message is answered by the member he addressed

- In the human-owner's direct conversation (a `D…` id), a member's own reply (`MDAT_SEND_FLOOR=hold`) in the thread of his message is sent only where that message names the member or mentions its Slack account. `magic-coordinator` is not looked at: its work-duty answers a message that names nobody.
- A thread under his message in a team channel is the work's own: the member doing that work reports there, and the guard does not look at it.
- The thread's first message is read from the comms cache (`.local/cache/comms/slack/slack-*<conversation>*/*/messages.txt`, `<ts> | <author> | <text>`). A thread whose first message is not his, or is not in the cache, is not looked at.
- A refused reply names magic-coordinator and says nothing was posted. The member hands what it has over with `post-inquiry`.

## S16 stage 4 item 2: the urgent tier in the scheduler

- The queue's tier rank is `emergency` 0, `urgent` 1, `important` 2, untiered 3, in `sh-lib/schedule/AgentsSchedulePendingOrder.awk:7` and `:16`. It matches `sh-lib/board/AgentsTools.OpBoardQueue.include`.
- A hold lets `urgent` and `emergency` through the pending start, and nothing else, at `sh-lib/schedule/AgentsTools.DispatcherSchedule.include:2570`. The loop reaches the pending start inside its hold branch at `:2709`.
- The important-and-emergency step reads the hold for the important tier alone, and `urgent` passes it, at `:2163`.
- A created dispatch item takes the `mark:` of the board item the spawn `tracks:`, read by the shell at `sh-lib/spawn/AgentsTools.SpawnProxyDispatchCreate.include:22` to `:41`. Its names are the proxy's locals at `sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include:1243`.

## A refused Confluence page delete names the right it lacks

Confluence answers `DELETE /wiki/api/v2/pages/<id>` with `404 NOT_FOUND` whether the page is absent
or the identity may not delete it. Nothing in that answer separates the two, so the delete path reads
the page back before it reports.

- `GET /wiki/rest/api/content/<id>?status=any&expand=space` is the read that separates them. `200` is
  a page that reads, so the right it lacks is `delete` and the space key is in `space.key`. `403` with
  `confluence.content.restricted.inherited` is a page behind a restriction, so the right it lacks is
  `view`, and that body names no space. `404` is a page that really does not read back.
- `status=current`, the v1 default and what a v2 page read uses, hides a restricted page as `404`.
  `status=any` is what makes its `403` visible.
- v2 names the space as `spaceId`, which a person cannot use. The space key comes only from the v1
  read.
- The v1 delete route, `DELETE /wiki/rest/api/content/<id>`, answers `404` for a restricted page as
  well, so changing route is no substitute for the read-back.

## `runs-at:` is optional, and the scan's `none` line belongs to the tool

- **A routine without `runs-at:` runs on demand only.** The due check answers `1` and `NOT-DUE: <routine file>: it declares no autorun (no runs-at: it runs on demand)`. The autorun's scan skips the routine, so it starts nothing. Only a `runs-at:` of the wrong form answers `3`, and that is the file's fault.
- **An absent `runs-at:` is not an invalid file.** `--skillset-validate-routine` reports no `runs-at` row for it, where the same file with `runs-at: nonsense` gets one. The contract's mandatory list names no autorun key.
- **The scan's `none` line is the tool's, not the scan function's.** `--supervise-scan` in `AgentDispatcherTools.fn.sh` prints it when the scan function returned no line and no failure, so `AgentsToolsSuperviseScan` itself prints nothing on an empty rig. A caller that reads the function rather than the operation gets the blank it prints.
- **A failed start leaves the routine due.** The history's `started` mode skips a `spawn-failed` row, and a second failure inside the hour holds it, so a failing start is retried rather than counted as the day's run.

## A dismissal and a handback are two marks, and either order ends the run

- **The dismissal's record is two files in the session store, and the pair is what ends a run.** `dismissed` holds who dismissed the run. `dismissed.handback` beside it says the run has handed back. `AgentsHarnessDismissedAfter` reads the pair, so a run with both marks ends after its call finishes.
- **Either order writes the pair, so no reader may key on which came first.** A handback delivered after the dismissal writes `dismissed.handback` itself (`AgentsHarnessReports.include:385` and `:393`). A dismissal that arrives after the handback writes it in `AgentsHarnessDismissedKeep`, by testing the checklist folder's `handback.given` (`sh-lib/harness/AgentsHarnessWait.include:26` and `:28`). The two marks live in different folders: `handback.given` is in the checklist's own folder, `dismissed.handback` in the session store.
- **The Wait's own last line comes from `AgentsHarnessDismissedNext`, never from a literal.** It is the one place that answers whether the handback is already given (`:130-138`), and the Wait's dismissal branch now calls it (`:739`), where a literal stood before. A printed literal there reads the same as the correct answer and tells a run that already handed back to hand back again.
- **A dismissal addressed to another member ends nothing and marks nothing.** The pair is written from the `WAIT-DISMISSED-BY` the wait resolved for this member, so a message for someone else never reaches these two writers.

## A session address names its member, and the rig that proves a delivery

- **A target of `<session>:<member>` fills the addressee with that member**, so the copy written into that session's chat index is a block from the sender to them. Before the fill the copy read `-> all`, and the run there never read its own dismissal. The site is the branch that fills `addressToList` after the target resolves in `sh-lib/slack/AgentsTools.InternOpCommsSlackSend.include`. A caller's own `--address-to` still wins.
- **A rig that builds a session writes a `spawned-sessions.registry` row beside it.** `AgentsToolsSessionChatThreadSessions` finds a session that keeps a thread through that row and nothing else, so a rig without one fails every delivery assertion for want of the session rather than for the fault under test.
- **A delivered copy's `ts` is a stamp, not a position.** Read a chat index through `AgentsToolsSessionChatResolve`, never as the raw file, or the row reads as a ts that no block carries.

## The supervisor scan's frame stall

- **`--supervise-scan` prints three frame kinds, and only one of them is a stall.** `frame` gives where each live run's routine stack stands. `frame-repeat` marks a frame pushed or rewound more than once, so a loop stays visible. `frame-stall` marks a frame in force that has not moved.
- **A frame's bound is the constant 3600 s, written at its one site.** `sh-lib/supervise/AgentsTools.SuperviseScan.include` tests a frame's age against `3600`.
- **`MDAT_SUPERVISE_STALL_SECONDS` is the run-silence bound, and never a frame's age.** It is read once at the top of the scan, and used for a run's own readings. A frame's age and a run's silence are two measures, and one threshold cannot serve both.
- **A base frame is never `frame-stall`.** The `open` count is the number of frames left below it, and the frame-stall test passes only above zero. No move advances a base frame while its session lives, so a stuck duty is left to the run's own `stall` line.
- **A paused run, and one holding an `awaited:` item, print no stall** (the same test).

## The comms ingest's kept list

- **The kept list is `$MMDAPP/.local/cache/comms/.ingest-pass/sources.txt`, one TAB row a channel source:** `<member>`, `<target>`, `<folder>`, `<as bot>`.
- **A pass rebuilds it in three cases only:** no list yet, the store folder `$MMDAPP/.local/cache/comms/slack` newer than the list, or the list itself over an hour old. Every other pass keeps it, at `sh-lib/comms/AgentsTools.CommsIngestPass.include:34` to `:36`.
- **The freshness test must ask whether the list is OLD, not fresh.** `find "$srcPath" -mmin -60` reads the list's own mtime, at `:35`, and that mtime moves on every rewrite. The form `[ -z "$( find … )" ] || return 0` keeps a fresh list. The inverted `[ -n … ] || return 0` keeps a stale one and rewrites a fresh one on every pass.

## The send's author line and the person a run serves

- **A post outside its own session thread carries one parenthesised tail after the sender's alias.** The routine comes first, then the person a root-harness start serves, then the member that posted where it is not the member the line names. The builder is `sh-lib/slack/AgentsTools.InternOpCommsSlackSend.include:610` to `:622`.
- **One tail only, never two clauses.** Both header readers accept a single parenthesised tail: `memberSendHeaderLength` in `sh-lib/questions/AgentsDismissalMatch.awk:29`, and `sendHeaderLength` in `AgentsEscalationVerdict.awk`, kept there because that reader runs with no library loaded. A second clause outside the bracket makes both readers refuse the line, and a reply then reaches no run.
- **The person lives on the run's record as `for-member: user-<account>`, beside `parent-member:` and `reports-to:`.** No environment word carries it. A root-harness record writes the key from `AgentsToolsConsoleAccount`, at `sh-lib/member/AgentsTools.ActingMember.include:97`.
- **A spawn reads the key off the calling record and writes it on the record of the run it makes,** at `sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include:940`, `:952` and `:1541`. A chain of starts therefore keeps one person.
- **The send reads the key from the run's own record,** one head read it already made for the routine (`AgentsTools.InternOpCommsSlackSend.include:307`).

## Two checks hold one start's failure and its success

- **A start's two behaviours sit on two code paths, so two checks hold them.** The failure path is `AgentsToolsScheduleStartFailed` with `AgentsToolsScheduleStartHeld`. The success path clears the count and the hold, and no check of the failure function can reach it, because that function is not on the success path. A red recipe names the branch it deletes.

## A session that ended in the last minute stays in the active list

- **`recentlyEnded` keeps a session of any ended state in the active list for one minute.** `sh-lib/manager/AgentsManagerSessionRows.awk:65` to `:68` answers for `finished` or `failed` whose last run closed with a difference of 1 or less. Its row is marked ended with its age, and the counters leave it out.
- **A check that ends a session and then reads the list pins `MDAT_MANAGER_NOW_MINUTES`.** Inside that minute the session stands there, so an unpinned clock answers whatever time of day the check ran. With the variable unset, the awk takes a stand-in from `srand()`, at `:66`.
- **A check that reads the list at two clocks sets `MDAT_ROWS_REBUILD=1`.** The list keeps its rendered answer for thirty seconds (`sh-lib/manager/AgentsTools.ManagerSessionRows.include:114` to `:122`), so the second clock would otherwise be served the first clock's rows.
- **`AgentsHarnessGrepFifoCheck` holds the guard's own rule,** at `sh-test/harness/`: `-D skip` goes on a recursive grep only, and a process substitution reads its payload through the guard.

## The console kill, and what a session's close reads

- **A kill records the run's own ending before it signals, so the finish reads that ending rather than the process list.** `AgentsToolsManagerKillMark` writes `killed-by` and `killed-at` at `sh-lib/run/AgentsTools.ManagerSessionKill.include:35`, called at `:196`, `:273` and `:279`.
- **A run this call signalled therefore reads as ended to the finish,** whatever the process list measured before the signal. Its questions are the questions of an ended run, and the record it leaves open is this call's to close.
- **A plan counts every run it would end and reads no record to do it.** `--plan` sets `killPlan` at `sh-lib/manager/AgentsTools.OpManagerSessionKill.include:26` and ends nothing, so its own reading of the run family is the whole answer.
- **A question waiting on the human-owner outlives every end of the run that asked it.** `AgentsToolsPendingReplyOutlivesRun` answers from the record's own frontmatter, at `sh-lib/questions/AgentsTools.PendingReplyRecords.include:115` to `:129`: a `blocked-on: reply from human-owner` line carries it, and a `kind: permission-set` with an `item:` naming a board item carries that case.
- **One traversal decides both, and the fields may stand in any order.** The reader tracks its own fence count and takes each key where it finds it, so no fixed field order is owed.
- **A run's close never withdraws it, and the next coordinator run reads the answer.** `sh-lib/spawn/AgentsTools.SpawnProxyClose.include:416` and `:467` ask the same function before a withdrawal, and `sh-lib/board/AgentsTools.BoardHousekeeping.include:70` asks it before the housekeeping leaves a permission set alone.

## A run is recognised by the CLI session id its record states

- **A run's spawn record states the word on its CLI's command line, `cli-session-id:`.** The spawn proxy writes it beside `cli:` and `cli-setting:`, from `MDAT_SPAWN_SESSION_ID`, the value the launcher passes as `--session-id` (`sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include`, `sh-lib/manager/AgentsConsoleShellScript.template.sh`).
- **For a joined leg that word is its session's id, not its own run id.** A joined leg keeps its session's record file and writes its own run id as `spawn-id:`.
- **`AgentsToolsRunProcesses` reads the word from the record it is given**, and the id given where a record states none (`sh-lib/run/AgentsTools.RunProcesses.include`). It never derives the word from the record's file name.
- **The store's reader takes a record whose `session-id:` is the id asked** as well as one whose `spawn-id:` is (`AgentsSessionRunRecordInto`, `sh-lib/session/AgentsTools.SessionStore.include`), so a joined session's record is found by its session id.

## Under a hold no duty is kept

- **Under `holding: yes` the schedule tells every live duty to go, the coordinator's included** (`AgentsToolsScheduleWorkDuty`, `sh-lib/schedule/AgentsTools.DispatcherSchedule.include`). `AgentsToolsScheduleDismiss` acts only on a run that waits idle, so the dismissal reaches it at its idle-wait floor and never interrupts a loop.
- **Under a hold no team tag is read and no duty starts, except the coordinator's on a direct message to it.** The pass prints the rule on its `holding:` line.

## Apply gate

- `bash {root}/sh-test/solid/AgentsSolidBreachScan.sh {root}`
- **The gate asks the permission model, one question per listed live path.** `DistroAgentsTestingApplyGrantRefused` (`sh-lib/schedule/AgentsTools.ApplyTool.include`) calls `AgentsToolsPermissionHolds <member> Write <path> <session>` once for each path. A write the model holds is a write the apply accepts. `DistroAgentsTestingApplyPathRefused` calls it, after the path's shape and its package membership are settled.
- **The layers are the model's own:**
  - the floor's tools.
  - a standing row.
  - the session's own sandbox.
  - the routine this run carries.
  - the session's grants.
  - the grants of the run's other runs on the same board item.
- **The model's refusals hold here too.** A deny row in `project.inf` wins over every allow but an approved session or task set. A routine's deny row wins over every layer below it, the session grants included. A read-only place is written by nobody. A session's own `input/` and `output/` are exempt from every deny row.
- **A member at the console acts as no member, and is refused nothing.** Where `AgentsToolsActingMember` answers empty, the gate returns 1 and the apply goes on.
- **A refused path prints two lines.** One reads `GRANT REFUSED: <path> -- <member> holds no grant for it`. The other is `REFUSAL-ID: <id>`, whose `--intern-op-permission-route` names a party that can answer it. Where recording the refusal fails, the line reads `REFUSAL-ID: none` and says why, so nobody escalates by an id that does not exist.

## The trivials scan cannot see a name held in a dispatch table

`AgentsSolidTrivials.py` masks each mention line before it searches it, so a function named only inside a quoted dispatch table is invisible to `mentionsElsewhere`, and the `holds` kind never fires. The row then printed for such a function is a false positive: the name is reached through a variable, which `code-craft.md` names as an API form and keeps.

`AgentsWaitProbeInquiries` is the instance: `agentsWaitProbeOf` holds `inquiries:AgentsWaitProbeInquiries`, and the call site slices the name out and runs it.

A fix widens the mention scan only on a `name=` assignment, and only for a word that is one colon- or space-separated token of that value. Widening it to every masked string makes each comment and message naming a function count as an API, which hides real trivial functions instead of reporting them.

## A shared include on the common prefix costs every caller

A repeat moved into a file every caller already parses is a new load in front of every path, not a saving. The wait roster gave the case: three probes each read the DM roster, a merge put that read into `AgentsTools.MemberWaitCore.include`, and every wait probe sources that file, so code three paths needed became code every path lexed. The repair is not to forbid the include: the shape that serves three probes is a small file sourced at each of the three call sites, and nothing else parses it.

The deciding question is what the running path gains, never how alike the text looks. Two copies on two paths are two paths paying for what each uses. One copy on the common prefix is every path paying for what it does not, and the fan-out multiplies that.

So a step that looks repeated across probes stays where it is. The rule against duplication binds code that must change together, inside one path or one operation family, not similar steps on separate paths.

## The owed replies a member keeps

The store is the member's, not the run's: another run of the member may answer what one noted. A line is a person's when it carries a reply address and none of the tooling's own marks (`[tracking:`, `[author-run:`, `[addressee-run:`, `[sender:`), which every post of the tooling carries (`AgentsSlackMessagesFormat.awk`). A member's own posts never reach a Wait with `include-own=false`, so they are not noted.

Only a message that needs an answer is owed, and the member is asked in it. A post of the team bot's account, one of the member's own account or name, a commit notice (a text that opens with `COMMIT:` in a code mark) and a review verdict (a text whose first word is accept, return or reject) are not owed: the verdict is itself an answer. A message Slack gives a kind of its own is a notice that asks nothing, so a join, a topic change and a bot's line are not owed either; the kinds that still carry a person's own post are `file_share`, `thread_broadcast` and `me_message` (`[subtype: <kind>]`). A store line of our own post, `[local: <id>]`, is no message anyone else sent.

ONE RULE decides whether a row addresses the member, and every read of the store applies it: the owed block a Wait prints, a later noting pass over the stored rows, and the pick of a place to answer. A row addresses the member where it is a reply under its own post or an inbox item it owns (its fifth field is `own`), where its text carries `[ask: ` or `[inbox: `, where its address is a direct conversation, or where its text names its account id `<@U...>`, its handle `@<member>` or the tooling's `*_<member>_*` header. A mention by account id needs the member's id, so a member whose id no cache holds cannot be named that way, and the noting pass says so once on stderr.

THE RULE STANDS IN TWO TEXTS, AND BOTH MUST ANSWER ALIKE. `owedAddressed`, in `AgentsOwedRepliesRule.awk`, is the rule for the two reads that run awk, `AgentsOwedRepliesNote.awk` and `AgentsOwedRepliesPrint.awk`. `AgentsToolsOwedRepliesNewest` writes the same clauses as shell `case` arms, because its call path starts no process. `AgentsOwedRepliesRuleParityCheck` runs both texts over one corpus and asserts they agree. Drift then shows as a red, never as a wrong pick at runtime.

A ROW IS PROVED ONLY WHERE ITS TIME STAMP MAY NAME NO MESSAGE: an ask row, whose record keeps the ts of its first post through a revise, and a whole-second ts, which is the local mirror's own store line. The proof is `chat.getPermalink` on that exact message, the one call that answers about a message itself: an answer carrying a permalink means the message is there, `message_not_found` means it is not, and any other answer proves nothing either way. Only `message_not_found` sends the row to `<member>.dismissed`; an `ok:true` with no permalink keeps it, and so does a `thread_not_found`, which `conversations.replies` answers for messages Slack holds too. A verdict is kept in `<member>.proved` or `<member>.dismissed`, so no later pass asks again. AN ANSWER THAT PROVES NOTHING EITHER WAY KEEPS THE ROW OWED AND IS ASKED AGAIN, and the walk then goes on past it: `<member>.proveat` names that row, so the next pass begins after it and the bound is never spent on the same row twice running. ONE PASS PROVES AT MOST `MDAT_OWED_PROVE_MAX` ROWS, four unless set and none at zero: a row past the bound is owed and listed already, so it waits a pass at no cost to the member. The addresses in `<member>.dismissed` are read at every noting pass and every block: they are never noted, and their stored rows leave the store.

A SEND THAT ANSWERS A MESSAGE CLOSES IT FOR GOOD. `AgentsToolsOwedRepliesClear` drops the row and records its address in `<member>.dismissed` in the same call, once, because the store's own dedupe leaves with the row.

ONE MESSAGE IS ONE ROW. The local mirror stores a post before Slack gives it a ts, so one message can arrive as a whole-second row and again under its real ts with the same user and the same text: the whole-second row leaves the store once the real one is there.

One message is noted once, by its time stamp as well as its reply address, whatever conversation id it arrives under. The human-owner's account is never passed over, whatever a cache names it. A noting pass drops the stored rows whose user is an account it would skip, or the member's own name, or whose address is dismissed, or that do not address the member by the rule above, and rewrites the store only then.

The file is `schedule/owed/<member>`, one line an owed reply: `<epoch> TAB <reply address> TAB <user> TAB <first 120 characters>`, and a fifth field `own` where the message names nobody yet addresses the member. `<member>.dismissed` and `<member>.proved` stand beside it, each `<epoch> TAB <reply address> TAB <why>`. The store exists because of one incident: a person's question was read by three runs and answered nowhere, and his quote of it four hours later got two status replies in his thread (`task-20261109T1606Z`). So every Wait that hands a person's message over notes it here, a send of the member into that thread clears it, and every Wait result opens with the ones older than `MDAT_OWED_REPLY_SECONDS` (1800) until they are answered where they were asked.

## sh-lib/schedule/AgentsTools.DispatcherSchedule.include: a build or an investigate never starts on the coordinator alone

**A build or an investigate does not start on the coordinator alone. Every other routine still does.**
An item's members are its `restart-session` group, else its `owner` (`sh-lib/schedule/AgentsTools.DispatcherSchedule.include:2550`, `:2551`). Where every one of them is `magic-coordinator`, and the resolved handler is `magic-team.epic-build.routine.md` or `magic-team.investigate.routine.md`, the start pass starts nothing (`:2554` to `:2562`).
- **The refusal is `no-builder`, said through `AgentsToolsScheduleSkipSay`.** The item is not moved, so it stays in `board-pending` (`:2562`).
- **The handler's spelling does not matter.** `AgentsToolsBoardItemHandler` resolves the name through `AgentsToolsRoutineFileOf`, which adds `.md` where it is missing (`sh-lib/board/AgentsTools.BoardItemHandler.include:38`). The pass compares the filename that resolution returns, so either spelling matches the same arm.
- **The class is a `case` arm naming those two routine files** (`:2556`). A third routine that builds for a board item is added to that arm alone.
- **The refusal cannot name a member, because nothing in the tooling maps a domain to one.** Its message says the item's `owner` or `restart-session` needs the member that owns its domain. The fix on a stuck item is one header naming that member.

## A record is open until its writer names it closed, and the scan, the close and the kill agree

- **Only three status words name a run's record closed**: `spawn-succeeded`, `spawn-failed` and `spawn-ended-without-close`. A record with no status, or with any other word, is open. The duty scan's control-thread check reads that rule from the record table (`sh-lib/supervise/AgentsTools.SuperviseScan.include`). The orphan close reads the same three words (`sh-lib/supervise/AgentsTools.SuperviseClose.include`).
- **A control thread lives by its pid and the moment that pid began.** The scan's `control-stuck` reads the pair through `AgentsToolsSessionControlLive` (`sh-lib/supervise/AgentsTools.SuperviseScan.include`), and its `rig-orphan` compares the pair against one list of every process and its start. A pid the host has since given to a later process names no thread, so neither reader reports one.
- **A kill reaches no run of another host.** A start that died before writing its record is closed by its session's id, and that branch reads the record's `host:` header first. A record of another host, or one that cannot be found, is kept and not closed (`sh-lib/run/AgentsTools.ManagerSessionKill.include:251` to `:256`). Two checks hold this: `sh-test/session/AgentsSupervisePidFileCheck.test.sh` section 7 and `sh-test/manager/AgentsManagerSessionKillCheck.test.sh` section 21.

## The console summary reads each run's store row, and adds the last five events

- **A run's `store` row carries five fields past its transcript path.** The five are its activity word, the round that wrote it, and three seconds. `storeRow` builds them (`sh-lib/manager/AgentsManagerSessionRead.awk:80`, emitted at `:111` to `:113`). Each is `-` where the store keeps nothing.
- **The three seconds are the activity's write, the wait's last change and the refusal flag's write.** Each is a whole second since 1970, never a date. The wait's and the flag's are the mtime of the run's `wait/state` and `usage-limit` files (`sh-lib/session/AgentsTools.SessionStore.include:523` to `:529`).
- **The activity word is the rest of the run's `activity` line, after `<round> <second>`.** It can be two words, such as `tool Read` (`AgentsManagerSessionRead.awk:100` to `:107`).

## A name a file guards its load on is never also a lazy stub's name

- **A lazy stub is a function that sources the file defining it, so the file loads on first call.** When the loaded file also guards on that same name, the stub satisfies its own guard and is never replaced. Every call re-enters until the shell dies at 139 with nothing on stderr.
- **Every post tool on that route then answers `could not be filled from its template` with an empty reason.** `SubagentHandback`, `ReportFindings`, `PushNotification`, `Artifact` and each ask tool's own post are served by that fill (`sh-lib/harness/AgentsHarnessReports.include:393`, `:522`, `:545`, `:568`, and `sh-lib/harness/AgentsHarnessAsk.include:714`).
- **A lazy stub names a function its target file defines and no other file defines, or the load is unconditional.** `sh-lib/harness/AgentsHarnessAsk.include:7` and `:8` state that reason. Its own four guarded loads at `:9` to `:12` name one function each, defined in the file that load names.
- **The harness's six ask stubs load `AgentsHarnessAsk.include`, and its two pending-reply stubs load `AgentsHarnessAskResolve.include`** (`sh-lib/harness/AgentsUniversalHarness.sh:1201` to `:1206`, and `:1207` to `:1208`).
- **`AgentsHarnessAskPost` is guarded at `sh-lib/harness/AgentsHarnessAsk.include:10`, and nothing may stub it.** The guard alone is harmless, and the pair is the defect that row 4 of the check keeps apart.
- **The fill is `AgentsToolsAskPostFill`, a name only its own file defines.** `AgentsHarnessFormalBody` loads `questions/AgentsTools.AskPost.include` behind it (`sh-lib/harness/AgentsHarnessReports.include:15`, definition at `sh-lib/questions/AgentsTools.AskPost.include:70`).
- **A check that delivers a handback sets `MDAT_SPAWN_CALLER_WAITS=true` in its rig call.** Without it the run parks after handing back with a sleeper behind it, so the slot keeper fails the check for leaked processes while every assertion passed (`sh-test/harness/AgentsHarnessReportFillCheck.test.sh:105` to `:114`).

## A comment states a durable fact, and one check holds it

- **A comment states a durable fact or convention, and never narrates a run.** A red or green outcome, a date, and a state the code once had all stay out of it (`magic-developer/reference/code-craft.md`, "Comments: quantity and content are two separate checks").
- **The same rule reaches a builder in its brief skeleton** (`sh-lib/templates/epic-build-brief.document.format.md:50`).

## sh-lib/run/AgentsTools.RunLeft.include

#### `AgentsToolsRunLeft`

~~~text
WHAT IS LEFT OF A RUN after it was signalled, for the caller that signalled it and kept what
it signalled as AgentsToolsRunProcessesBegan gave it, each process with when it began:
those of them that are still the processes they were, and whatever the walk gives for the
run now. The first is what tells a process the run had started and that outlives it: once
the run's own process is gone, nothing under the run's name leads to that one any more, so
a walk alone would read it as gone. A kept pid that another process has taken since began
at another time: it is none of them, and is never signalled for the first. One place, for
the manager's kill and for a stop alike. One pid a line.
~~~

#### `AgentsToolsRunLeftFile`

~~~text
WHAT A STOP OR A KILL LEFT OF A RUN, KEPT IN THE RUN'S OWN STORE:
.local/agents/sessions/<spawn id>/stop.left, a line a process, `<pid> <start>`, the start
as AgentsToolsRunProcessesBegan gives it. A process the run started that outlived a
stop stands under no process of the run any more, so no walk from the run finds it again:
this file is what the next stop or kill of that run finds it by.
An entry is a process only while its pid is still the process that began when the entry
says. One whose process is gone, and one whose pid another process has taken, are nothing,
and are never signalled. So the file needs no clearing when the run is started again: what
an earlier life of the run left behind in name alone is told by its start time, and what
it left behind alive is still this run's to end. The file is removed by the read that
finds nothing of it left, and by the stop or the kill after which nothing is left.
~~~

## sh-lib/run/AgentsTools.RunProcesses.include

#### `AgentsToolsRunWords`

~~~text
HOW A RUN IS RECOGNISED, the one place, by a fact of the run's own and by nothing else: its
own word on its own command line (here), or, where its CLI is given no such word, the
process its launch started, kept on its record (AgentsToolsRunRecorded below).
Prints the ids the processes of a process list run as, one per line; stdin is
the list, a line a process, which may start with its pid. That word is the value of the
process's own --session-id argument, or of its own --resume argument -- the first of the
two on its line, as the launcher writes them (AgentsConsoleShellScript.template.sh): a run
resumed carries its id in --resume, and one resumed and forked names the session it forks
from there and itself in the --session-id after its --fork-session. The value is matched
whole by whoever compares it. Everything after it on the line, the agent definition and
the brief, is text: an id quoted there is no run, and neither is one standing inside
another word, such as the session folder path every participant's line holds, which is the
founding spawn's id. A command line of the team tooling itself (DistroAgentsTools.fn.sh,
the command or its interpreter's script) is no run either: an operation names the session
it works for or joins, the spawn proxy among them for as long as its member runs. The text
reaches awk on stdin, never through `-v`, so no backslash in it is read as an escape.
With one spawn id given, the pids of the processes that run as it are printed instead, a
line that starts with no pid giving none (AgentsToolsRunPids below); the id is
compared as text, and reaches awk in its environment.
~~~

#### `AgentsToolsRunRecordedSupervisor`

~~~text
WHETHER THE SHELL THAT SUPERVISES A SPAWN'S RUN STILL LIVES, asked of the spawn's own record:
`supervisor-process: <pid> <start>`, written beside `run-process` and by the same writer
(AgentsToolsSpawnProxyRunRecord, AgentsTools.SpawnSandbox.include) in the shell that
started the console. That shell waits on the run and, once the run has ended, resumes it
once for a missing handback, posts the end and closes the record, some seconds to minutes
later. So a run whose process is gone and whose record is still open is told apart: it is
being closed while that shell lives, and nobody will close it once that shell is gone.
The same pid begun at another time is another process, and one that has ended and is not
yet collected by the process that started it is none (AgentsToolsRunProcessesBegan).
Prints one word, rc 0 for each:
  alive    the process the record names is still that same process;
  gone     it is no process of this host any more: also what a closed record reads once
           its shell has ended, which is no error;
  unknown  nothing here can tell, and it is never read as gone: the record names none
           (the line is not kept, or its launch has not written it), names it in no form
           this reads, is of another host or names no host, is cut short (its frontmatter
           not yet whole), or is no file.
Whether the record is open is the caller's own question.
~~~

#### `AgentsToolsRunProcesses`

~~~text
THE PROCESSES OF ONE RUN on this host, for a caller that ends the run: ONE WALK, for the
manager's kill and for a stop alike (AgentsTools.ManagerSession.include,
AgentsHarnessSessionPids of AgentsUniversalHarness.sh). First the run's own processes, by
the one reading above and no other: those whose own word is the `cli-session-id:` the run's record states, where a
record is given and states one, else the id given; where
none does, the process its record names as the one its launch started, while that is still
the same process. Then every process those started, to any depth, as the process list
stands at this moment: what a run started ends with it, its helper servers, a tool command
and the child of that command that hangs.
Never among them, though they stand under the run:
- a process that runs as another spawn by its own word, with what that one started:
  a member this run brought in is a run of its own, whoever started it;
- the process that started such a run, with everything else under it: that is the shell
  that supervises the other run, and it must live to close that run's record;
- the asking process and every process it descends from, with what stands under them: a
  command line that carries the id as the argument of an operation is that operation's
  caller, no run. The asking process is this one unless one is named; `-` names none, for
  a caller that may itself stand under the run it ends.
The run's own supervising shell is never reached: the walk only goes down from the run's
own processes, and that shell is the process that started them, above them; and it is none
of the run's own processes, since its command line is the tooling's, which the one reading
never takes for a run. No process group is read or signalled: the group of a run holds its
supervising shell too.
A process that left the run's tree before this moment, its starter gone and itself handed
to the first process of the host, is not found: nothing on a process says that the run
once started it.
One pid a line, the run's own first; nothing when the run has no process here.
~~~

#### `AgentsToolsRunGroupBegan`

~~~text
THE MEMBERS OF A PROCESS GROUP THAT A KEPT PROCESS LEADS, each with when it began, for a caller
that ends the group by its number. `kill -- -<pid>` reaches every process of whichever group
has that number at that moment, so the number is the caller's only while the leader is the
process it kept and is still itself. The leader is given as it was kept, `<pid> <start>`, as
AgentsToolsRunProcessesBegan gave it when it was started. The members are read from the
process list first and their starts after, the leader's among them: a leader that still began
when it was kept lived through the first reading, so every member read then is of its group.
Prints them `<pid> <start>` a line, the form a process is kept in, rc 0. Prints nothing, rc 1,
where that pid is not that process any more, or no start was kept: the group of that number
is then nobody's to signal.
~~~

#### `AgentsToolsRunGroupLeft`

~~~text
WHAT IS LEFT OF SUCH A GROUP ONCE ITS LEADER HAS ENDED, for the caller that kept its members as
AgentsToolsRunGroupBegan gave them while the leader lived. The number of the group is
then no longer the caller's: the system may give it to another process, and as a group it
would be every process of a stranger's. So what is left is named one process at a time: those
of the kept members that are still the processes they were, and every process of that group
those started since, to any depth, as the process list stands at this moment. A kept pid that
another process has taken began at another time: it is none of them, and nothing it started
is. One pid a line; nothing where none is left.
~~~

## sh-lib/run/AgentsTools.RunState.include

The file's own header states what it does.

## sh-lib/run/AgentsTools.ManagerSessionKill.include

#### `AgentsToolsManagerKillOwnChain`

~~~text
What --manager-session-kill does: ends the runs an id names, the hard way. No closure of
a routine runs and no agent is asked anything; the confirmation is its caller's.
The runs are those the read of one session finds for the id (AgentsToolsManagerSessionScope):
the id of a session names every run of it, the own id of a run that joined one names that
run alone, and with "run" the id is a run's own alone, also where it is its session's, as
it is for the run that founded one. The registry of the runs is rebuilt first, always: a
member that joined the session since it was last built has its record in a folder that
was there already, which the read of one session does not look into, and no run of a
session may be missed here. A run is signalled only while it is alive on this host by
the list's own measure, and what is signalled is the run with what it started, by the one
walk a stop uses too (AgentsToolsRunProcesses, run/AgentsTools.RunProcesses.include):
its own processes by the one rule a run is recognised by, and every process those
started, to any depth, at this moment: a helper server, a tool command, the child of that
command that hangs. Each by its own pid, never a process group: the group of a run holds
its supervising shell. That shell is never reached, standing above the run's own
processes, and so still closes the record of its run. Nor is a run of another spawn, or
the shell that supervises one, though the killed run started them.
For each such run the ending is recorded first, as TaskStop records one, under the name
the console's user has in the operating system; then TERM; then, once the polite time
has passed for all of them together, KILL to what is still there: the processes that
were signalled, each still the process it was, the same pid begun at another time being
another process, and whatever is the run's by then. Nothing is said to have ended until
that was read again and nothing is left. What is left after both is kept in the run's own
store, as a stop keeps what it left (AgentsToolsRunLeftKeep); and what an earlier
stop or kill kept there is ended with the run, also where the run itself is alive no more.
Prints one row a run the id names, TAB-separated, in the form the help entry gives. rc 1
with nothing printed where the registry cannot be rebuilt or the id names no record; rc 1
after its rows where a run could not be ended.
Where the control thread of the session carries the kill out for a console, the name the
ending is recorded under is the one the request of that console gives
(AgentsTools.SessionControlRequest.include).
THIS PROCESS'S OWN CHAIN IS NEVER SIGNALLED: a pid that is this process or one it descends from is the console
that asked. A recognition list can carry one -- the tool call's own command line names the session id it is
killing -- and a TERM there ends the caller instead of the run. Read at the
signal, so no list can leak one through.
~~~

#### `AgentsToolsManagerSessionFinish`

~~~text
WHAT THE KILL OF A SESSION FINISHES, once what lived of it is ended: the session is left
with nothing pending. With "plan" nothing is done, and the same rows say what would be.
Run by the console's own call, never by the control thread: it ends no process.
THE QUESTIONS. Every question that still waits and was asked by the session or by a run of
it is dismissed, through the one dismissal the console has (--manager-pending-reply-dismiss),
with the reason that the session was killed from the console, and by whom: so it is
withdrawn by `console:<account>`, and its trace stands in its own thread, as that path
leaves it. No record of a question is closed here. For one run alone, the questions that
very run asked, once it is ended: nobody is left to hear their answer.
THE RECORDS, for a whole session alone. A record of it that is still open, with no process
behind it and no supervising shell alive to close it, is closed as the tooling closes a
run that ended without its close (AgentsToolsSessionControlDeathClose, the two closers of
the advance pass), its dispatch item with it, and marked first as killed from the console:
`killed-by`, `killed-at` (AgentsToolsManagerKillMark), and the ordered ending on its item
and in its transcript where this kill did not record it (AgentsToolsManagerKillRecord).
Its end is told to whoever requested the run, as every closer tells one: as a run that was
killed where this or an earlier kill ended its process, and else as a record that was
closed from the console, its run having ended before. A record whose supervising shell
lives is that shell's to close: it is waited for a few seconds, and left to it.
Never of another host: a run this host cannot measure is not touched, nor its questions.
A run that still lives is not touched either: its kill said that it could not be ended.
Rows, TAB-separated, after the rows of the kill: `dismiss` a question, `close` a record,
and for a whole session one `finish` row last, which sums it: how many runs were ended,
how many questions dismissed, how many records closed, and the state the session reads
now. A second kill of the same session finds nothing left, and its `finish` row says so.
~~~

## sh-lib/routine/AgentsRoutineCoworkingReferenceNames.awk

#### `The head of the file`

~~~text
AgentsRoutineCoworkingReferenceNames.awk -- reads an --intern-op-session-context-scan
document (## <state>/<item> blocks restricted to `blocks:`/`blocked-by:`
headers) on stdin, and prints one bare item-name per line for
every value found across both fields, every block -- including
comma-separated list values (`a, b, c`, the encoding
AgentsTools.InternOpBoardUpsertMoveEdit.include's own --header:append
produces) and plain scalar values alike. The leading-`[`/trailing-`]`
strip below is a no-op on current-format values -- kept only so a
still-bracketed legacy value parses the same way. Duplicates are expected and
normal (dedupe with `sort -u`, not this script's job); the caller unions
this against the originally-given item-name set, normalising a bare name to
the `<name>.md` form --item compares against, to build
--intern-op-routine-coworking-session-input-scan's phase-2 --item list. See
AgentsTools.RoutineCoworking.include's own header.
~~~

## sh-lib/routine/AgentsTools.DutyRoutine.include

The file's own header states what it does.

## sh-lib/routine/AgentsTools.RoutineLock.include

#### `AgentsToolsAdvanceCloneSync`

~~~text
THE WHOLE STORE'S RESYNC, AS ONE REQUEST OF THE STORE'S THREAD. Caller declares advanceSyncOut.
It settles every writer, settles a merge the pull could not, runs the pull again, takes the audit log family out of the
index and pushes what it left ahead. It is the FALLBACK of a start's guard and never its normal path: it moves the
whole store, and its caller waits for that, which is the wait a spawn may not have. A start's own git runs under the store
lock, so it never runs beside the thread's (AgentsToolsAdvanceLockSync).
~~~

#### `AgentsToolsAdvanceBranchBring`

~~~text
THE BRANCH IS BROUGHT LEVEL WITH ORIGIN BY A FETCH AND A FAST-FORWARD. The lock a start guards is read
on this branch alone, so this moves the branch alone: no writer is settled, no merge is settled, nothing is pushed, and the
store thread is not asked. Prints `ok`, or `failed` and its reason, and answers that as its status. Four states of a store are
that failure, and each is the caller's signal to fall back to the whole sync: a branch holding its own commit on a path origin
moved, a path it holds edited while origin moves it, a branch origin does not have, and a branch the fast-forward leaves level
with nothing while it still holds commits of its own. A HEAD that is not the fetched commit is that last state: the merge
answers `Already up to date`, so the tip is compared here rather than trusted to git's status.
~~~

#### `AgentsToolsAdvanceLockSync`

~~~text
THE GUARD OF A START'S LOCK: the branch is brought level with origin, and the whole sync is asked for only where that is
refused. Caller declares advanceSyncOut. The store lock is taken for the bring as for every move of this tree, since a
fast-forward writes the tree. The take is re-entrant, so a call already holding it takes it again for free; a lock another
process holds is a fallback too, since the thread waits its turn for that same lock anyway.
~~~

#### `AgentsToolsAdvanceLockStateCheck`

~~~text
ONE REQUEST OF THE STORE'S GIT: AgentsToolsTeamDataRequestAsk (AgentsTools.TeamDataThread.include) starts the thread where none lives,
asks it, and answers the verdict as its status with the reason on stdout. With the thread off, as the checks have it, it runs the
request in this process.
~~~

#### `AgentsToolsRoutineLockFill`

~~~text
THE LOCK IS NAMED PER MEMBER. A routine that more than one member runs names the document of the member of the start
with the macro `{{team-member}}` (the name of that option of the common option set, as in `input-scan-def:`), written in the
static routine file: `inbox:{{team-member}}:<note>.md`. Two members then hold two documents and never contend on one fixed note.
The spawner fills the macro with the member it starts, before it takes the lock, and the filled value is what the run's record,
the brief and every later reader keep.
~~~

#### `AgentsToolsRoutineLockAcquireOne`

~~~text
THE SPAWNER'S LOCK: takes the locking document for a session while a routine starts, or fails. rc 0 when this
session holds it afterwards (taken now, or already held by this very session: another member joining it), rc 1
with the reason on stderr, naming the document, when another session holds it or it could not be taken. The
document is committed and pushed where a remote is set, after the advance protocol's checks.
The lock is `state: <routine>-running`, `session-id: <this session>`, `recheck-date:` ahead; a state ending in
`-finished`, or a recheck-date that has passed, is free.
~~~

#### `AgentsToolsRoutineLockAcquire`

~~~text
THE SPAWNER'S LOCK of a routine: every document its `routine-lock-document:` names (a comma-separated list: a routine that runs
another inline names that one's lock too), in order; one that cannot be taken gives back the ones taken before it. Sets
agentsRoutineLockTaken (yes where this call took at least one) and agentsRoutineLockOutput (what the routines' own acquire
operations printed that the run reads).
~~~

#### `AgentsToolsRoutineLockUnlockOne`

~~~text
THE SPAWNER'S UNLOCK of a locking document held by a session: the end recorded in the document (a receipt: what ended,
how, when), then the final unlock, commit and push. A document already finished, or taken over by another session:
nothing to do, rc 0. A write that did not land is one warning and rc 1: the lock is KEPT, and the caller must not
read the release as done.
~~~

#### `AgentsToolsRoutineLockReleaseConsole`

~~~text
THE CONSOLE'S RELEASE of a lock whose holder has no record: the console read the document's state and session-id,
found no spawn record still naming that session as the holder of the document, and gives the lock back. A document already
finished, or holding no session-id, is refused; one whose holder still has a record is refused. A state write that did not
land is a refused release too: an error and rc 1, never the `released:` word.
~~~

#### `AgentsToolsRoutineSessionLockValue`

~~~text
THE LOCKING DOCUMENTS OF A SESSION: the `routine-lock:` value (a list) of the record of the run that took the lock, found
from the calling run's own record by the session the two share, as `<session id><TAB><value>`. rc 1, nothing printed,
where the session holds no lock (a participant's record carries none of its own).
~~~

#### `AgentsToolsRoutineLockRefreshOwn`

~~~text
THE LOCK OF A LIVE SESSION, KEPT HELD (no agent): a run that works for hours writes nothing to its locking document, and a lock reads as held for
( printf '%s\n' 120 ) after its last write. The wait of the run (AgentsTools.MemberWait.include) calls this at each round, and the lock
documents of the session that are held by it, `<word>-running`, whose last write is older than half the hold have their recheck-date put ahead again:
one commit, with its push where a remote is set, in half a hold, for each live run. A document another session holds, or one that is finished, is left.
Never fails its caller.
~~~

#### `AgentsToolsRoutineStateWrite`

~~~text
THE WRITE OF A LOCKED DOCUMENT: the whole record `content` replaces the document's own fields and its body, and the
lock-owned fields (type, from, date, owner, state, recheck-date, session-id) are carried over from the document as it
stands, whatever the content says for them, and so is `processed-at`, which a lock note in `processed/` carries as the
stamp of that folder. While the state is `<word>-running` the write refreshes the recheck-date, as
the spawner's own take set it. Committed, and pushed where a remote is set, before it returns.
~~~

## sh-lib/routine/AgentsTools.RoutineRequirements.include

#### `AgentsToolsRoutineSecurityTier`

~~~text
THE SECURITY TIER A ROUTINE NAMES: its own `security-tier:`, else its kind routine's, as `requires-session-kind:` is
inherited. One of `private`, `system`, `shared` or `public`; rc 1 with nothing printed where neither names one, and
where the word is none of the four. The last default belongs to the start that asks, so a silence is never a tier.
~~~

#### `AgentsToolsRoutineDeliverablesInForce`

~~~text
THE DELIVERABLES IN FORCE FOR A SESSION: the `deliverables:` lines of the routine its stack has on top,
else of the routine its record names, as its run reads them. The tooling copies them, so a handback and a review carry
the routine's own declaration and never the member's account of it. Nothing where the session records no frame and
names no routine, and nothing where that routine declares none.
~~~

#### `AgentsToolsRoutineOverride`

~~~text
OVERRIDING A REFUSAL: a refusal of one requirement at a start is overridden by a PERMISSION, never by a flag the acting
member passes to itself. It is the grant of the tool `override` for the target `<requirement>:<routine file>`, asked through
the chain that grants everything else (RequestPermission), one requirement at a time, and held by the member that makes the
start from what it was given: a member gives it only from what it holds, by an explicit pass, never wider or longer than
its own, so the check is of the member making the call and the session it works in. `operations` is not overridable at all:
the override cannot reach the system whose refusal that row predicts. Prints how it is held and rc 0, or rc 1.
~~~

#### `Above: local dlBad="" dlLine dlScope=0`

~~~text
ONE ITEM A LINE, AND NO ITEM HOLDS THE LIST'S SEPARATOR: the item a review judges keeps
them joined by `;` on one header line (AgentsReviewToReview), and reads them back by that same
character (AgentsReviewPromptPost), so an item holding one would reach the judge as two.
The routine's own lines are read here, builtins only: a start is a call path, and the shared
reader would fork. A kind routine's lines need no second read, because that file is a routine
itself and this same requirement is asked of it where it is saved.
~~~

## sh-lib/routine/AgentsTools.RoutineRunInline.include

The file's own header states what it does.

## sh-lib/routine/AgentsTools.RoutineStack.include

#### `AgentsToolsRoutineStackFrameClosed`

~~~text
AN ACCEPT CLOSES THE FRAME IT REVIEWS: the top `current` frame becomes
`done`, and the count of frames still `current` or `open` is printed. A run whose count is not 0 stays live on its
accept, because a frame below it still asks for work. A session whose record carries no frame prints 0 and closes as
any session did before the stack existed. rc 1, nothing printed, when the record cannot be written.
~~~

#### `AgentsToolsRoutineStackFrameRow`

~~~text
ONE RUN'S FRAME AS THE SUPERVISOR READS IT: `<the routine on top><TAB><epoch when it came into force, or -><TAB><frames
still open below it><TAB><push and rewind moves that named the routine on top>`. A frame's instant is its last move line's `at:`,
and where the session has never moved it is the record's own `started-at`, which the record already carries. One awk of the one
record and then the package's own ISO reader, so a scan pays two processes for the runs that are live. A record with no frame
prints `-` for its routine.
~~~

#### `AgentsToolsRoutineStackMove`

~~~text
THE FOUR MOVES: `push`, `replace`, `rewind`, `return` and `return-to` change the
frames of the calling session's record, record one line of their own, and post it into the session's event-track thread.
Nothing is refused for want of authority: the design records who moved and asks for a reason, which the whole
requirement is. A replace skips the routine in force, so its reason is required. A replace writes the executor's
CheckList, because the replaced routine's `step` items go; every other move leaves the list alone. Its result names
the frame's steps and the step the run starts at, and a replace says how many items it dropped and kept.
THE MOVE'S OWN INSTANT IS ON ITS LINE: `routine-stack-<verb>: <routine> at: <date-time> by: <who>
reason: <why>`. Nothing else in the record says when a frame moved, and the supervisor's `frame-stall` has no other
source for its window than this line. The instant is the record's own date-time form, the one `started-at` carries.
~~~

#### `Above: moveTopFile="$( AgentsToolsSpawnRoutineResolve "$moveTopName" 2> /dev/null )" ||`

~~~text
A REPLACE REWRITES THE LIST BY ITS MARKS: the replaced routine's `step` items go, the new routine's steps
are added before everything kept, and every other item keeps the source it had. Every other move leaves the list alone.
~~~

## sh-lib/knowledge/AgentsKnowledgeScan.awk

#### `The head of the file`

~~~text
AgentsKnowledgeScan.awk -- the sections of markdown files that answer a query (TeamKnowledge, DistroAgentsKnowledge.fn.sh, whose
include AgentsTools.Knowledge.include runs it). stdin: the files to read, one path a line.

THE QUERY is in the environment, KNOWLEDGE_QUERY, one token a line, in the order the options came:
  `kw <text>`   a line holds the text, upper or lower case alike       `re <text>`   a line matches the extended regular expression
  `gl <text>`   a whole line matches the shell glob (`*`, `?`, `[...]`)
  `open and` / `open or` ... `close`   a group, all of its terms hold / any of them holds; the query as a whole is a group of `and`
THE UNIT is the section: the lines of a heading down to the next heading of any depth, the heading line included; the lines ahead of a file's first
heading are a section of their own, with no caption (a file with no heading is one). A term holds of a section when a line of that section answers
it. A file's leading front matter, `---` down to the next, is not read; a `#` inside a code fence is no heading.

OUTPUT, by -v format=:
  list   a line for each section that answers: `<path><TAB><source><TAB><store><TAB><caption>` (an empty caption: the lines ahead of the first heading)
  json   {"entries":[{"source":..,"store":..,"section":..,"snippet":..}]}, the snippet the section's own text (cut at 4000 bytes, "truncated":true then)
  index  {"sections":[{"path":..,"source":..,"store":..,"heading-path":..,"heading":..,"text":..}]}, every section with the query not applied: the heading path
         is the chain of captions joined by `>`, deepest last. This is the index engine's input.
  check  nothing read and nothing printed: each `re` and `gl` term is compiled once, and awk ends at 2 on one it cannot
         compile, so a caller refuses that term before the scan would fail it as an empty answer
  rc 3   a source file could not be read, so the answer covers only the files that were. Each is named on stderr, and the
         count closes them. A caller must not read that answer as a complete one.
-v wsRoot=<workspace>/ and -v dataRoot=<team data root>/ turn a path into its source, relative to the one it lies under; the store is `board`,
`vault`, `inbox` where the path lies under the team data root's board/, vault/ or inboxes/, and `docs` for any other.

Every closing `}` below is preceded by a `;` (magic-developer's reference/shell.md axiom).
A SOURCE FILE THAT CANNOT BE READ IS NAMED ON STDERR, and counted in one closing line: without it the file
answers as one with nothing in it, and a query that answered nothing reads as a complete empty answer.
~~~

## sh-lib/knowledge/AgentsKnowledgeStore.py

#### `Above: textIds = set()`

~~~text
THE FLOOR IS THE FULL-TEXT LEG. A fused rank answers with a row for everything it is shown, so its score
says a row's place in the ranking and never whether the query was found: a term no section holds scores
exactly as a rare term does. A row counts only where the full-text leg matched it, so a query nothing holds
answers nothing, and each row that answers carries the words the query shares with it.
~~~

#### `Above: clauses = []`

~~~text
The predicates filter the rows before the limit, so the limit is spent on the rows the caller may read.
THE GROUP IS COARSER THAN THE CALLER'S FILES for docs and for the inbox: the index holds every project's
docs and every member's inbox, where a call reads the projects it selected and its own inbox. So the caller
passes those files as --sources, and a row of a file it may not read must not spend its limit.
~~~

## sh-lib/knowledge/AgentsKnowledgeStoreSpread.awk

The file's own header states what it does.

## sh-lib/knowledge/AgentsTools.InternOpMagicSection.include

#### `The head of the file`

~~~text
AgentsTools.InternOpMagicSection.include -- --magic-section-upsert: the one write a member makes to a
MAGIC.md, by section. This operation replaces the body of one section, at any level from 2 to 6, or appends the
section where the file has none, and never more. Sourced by DistroAgentsKnowledge.fn.sh for the arm below.

  DistroAgentsKnowledge.fn.sh --magic-section-upsert <MAGIC.md path> --section <heading> (--from-stdin|--text <text>)

The path names a MAGIC.md (its last segment), a regular file that stands and is no link. The heading is
the text after the heading's marks, matched whole, case and spaces as given; the first level-1 heading (the title) is never a
section here, and a later one named, where no section of the name came before it, is a stray, written as the `## ` section it should be. The body is the text given, and may head deeper parts of its section: a body heading a section at or above its
level would be a rewrite of the file, and is refused. The file is written whole into a temp beside it and
renamed into place, its mode kept. Prints one line: `MAGIC-SECTION: updated <heading> in <path>` or
`MAGIC-SECTION: added <heading> in <path>`. Every refusal says why and writes nothing.
~~~

#### `Above: local upsertDir upsertRel upsertBehind=""`

~~~text
CURRENT WITH ITS UPSTREAM FIRST: a MAGIC.md in a git checkout that is behind its upstream for this file, as last
fetched, and carries no local change, is not edited: the edit would collide with upstream work and block the next pull. A
file with a local change is the member's own work in progress and is edited. No fetch runs here: a write path makes no
network call, so the upstream read is the checkout's last fetch, and the refusal says to pull.
~~~

## sh-lib/knowledge/AgentsTools.Knowledge.include

#### `Above: type AgentsToolsKnowledgeIndexRoot > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.d`

~~~text
BOTH INCLUDES ARE ASKED HERE: the place include carries the index's own root and stamps, the store include the model. Each is
loaded for the function this path calls, so a query never depends on what else a caller happened to load.
~~~

#### `Above: if [ -n "$knowIndex" ] ; then`

~~~text
THE INDEX ANSWERS when it stands and every term is a keyword: the fused call ranks the sections by full text
and vector, and each hit is read out as its own section. A hit counts only where its file is one the text path
reads for the sources added (AgentsToolsKnowledgeFiles): board and vault whole, the acting member's own inbox,
the selected projects' docs. One rule for both paths. A file Read grant is no test here, since members reach
the team data through the tooling and hold no file grant on it, so that test dropped every board hit.
~~~

#### `Above: knowIndexSources=""`

~~~text
THE FILES THE CALL MAY READ, for the two sources whose group is coarser than them: the index holds every
project's docs and every member's inbox, where this call reads the projects it selected and its own inbox.
A source ref is the path below the root it stands under, as the scan writes it, so a row of a file
outside these is filtered before the limit rather than dropped after it (AgentsKnowledgeStore.py --sources).
~~~

#### `Above: case "$knowIndex" in`

~~~text
WHICH SOURCE ANSWERED says itself on stderr, beside the dropped count, so a thin answer reads as the corpus it came from
rather than a store that silently did not stand. The answer text is left byte for byte as it was.
~~~

## sh-lib/knowledge/AgentsTools.KnowledgeStore.include

#### `AgentsToolsKnowledgeIndexBuild`

~~~text
THE PRODUCTION BUILD OF THE INDEX: every section the query can be asked for -- the source docs of every
project, the board, the vault and every inbox -- is split by the one scanner and handed to the one build, under its own
lock. The build keeps a row whose text is unchanged, embeds the changed ones and deletes the rows of sections gone, so a
run is safe to repeat. Every inbox is indexed: which hits count is decided at query time, by the sources the query added.
~~~

#### `Above: type AgentsToolsKnowledgeIndexRoot > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.d`

~~~text
THE ONE PLACE THE INDEX'S PATHS ARE SPELLED is the place include, and this operation asks it: the build's own root, and the stamp
a finished build leaves. Loaded before either is asked, so the call never depends on what a caller loaded first.
~~~

#### `Above: buildListSum="$( printf '%s\n' "$buildFiles" | LC_ALL=C sort | shasum 2> /dev/nu`

~~~text
NOTHING CHANGED, NOTHING IS BUILT: the stamp's first line is the digest of the sorted file list, so a move or a
removal changes it, since a move keeps its mtime. With the same list and no file newer than the stamp, the stamp is
renewed and nothing is read or written.
~~~

## sh-lib/contacts/AgentsContactsIndex.awk

The file's own header states what it does.

## sh-lib/contacts/AgentsTools.Contacts.include

#### `The head of the file`

~~~text
AgentsTools.Contacts.include -- the functions of DistroAgentsContacts.fn.sh: the people subsystem. Sourced for its functions only;
$MDSC_CMD is the caller's.

THE STORE is the team data root's `contacts/` (committed with the rest by the team data commit): one file a person,
`contacts/persons/<id>.md`, and one an organisation, `contacts/organisations/<id>.md`. A person is a contact of the team, not of a member:
`reached-by:` lists the members that hold it. A record is written whole by this file's functions, a rename in its own folder, and read by
AgentsContactsIndex.awk; nobody keeps it by hand. A person's front matter, in this order (an empty value is not written):
  type contact; contact-id; display-name; organisation (an organisation's id, or none); role; relationship; is-owner (yes|no); reached-by
  (members, comma-separated); slack-id, slack-handle, slack-conversation (each entry `<team>:<value>`, the Slack team being the identity scope
  of the workspace the value belongs to: an id is unique within one workspace only); email; how-to-meet; allows (what the contact may ask for,
  written by the permission model's grant-open and read by its chain, never by this file).
The body is a title and `## Log`: one dated line for each change, each note and each escalation, in the order they happened.
ACCESS IS NOT HERE. A contact's access level is read from the permission model (the `allows:` entry above and the grants of a session
given to `contact:<id>`), never stored a second time; this file asks the chain.
~~~

## sh-lib/contacts/AgentsTools.ContactsCollect.include

The file's own header states what it does.

## sh-lib/contacts/AgentsTools.ContactsTiers.include

#### `Above: type AgentsToolsPendingRecordPathInto > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/my`

~~~text
HIS ANSWER IS SPENT ONCE IT HAS SET A TIER: the mark is set on the request he answered, so a second run of this action, and any
later call reading that request, finds it used and asks him afresh instead of standing as if he had just answered. A closed record lives in
pending/closed/, so its path is asked for rather than built here.
~~~

## sh-lib/contacts/AgentsTools.InternContact.include

#### `Above: local assertOwn assertOwnName assertOwnRest`

~~~text
The team's own configured addresses, compared regardless of case:
the human-owner's own EMAIL_USER and his Slack account -- magic-team's
SLACK_CHANNEL_HUMAN_OWNER, the user id every human-owner send already
resolves -- and the own EMAIL_USER of every member of every workspace,
from the member directory (AgentsTools.TeamRegistry.include). No member
scope holds a Slack account id of its own (that is resolved from its
token), so a member is matched by its address only. Each read is
--agents-config-option's, so a member is read in the workspace this runs from.
~~~

## sh-lib/team-data/AgentsDocContract.registry

The file's own header states what it does.

## sh-lib/team-data/AgentsDocSelfCheck.awk

#### `The head of the file`

~~~text
AgentsDocSelfCheck.awk -- the text half of the rule set `document` of the one validator, read in ONE pass over
ONE document. A document is checked against itself: what it cites, what it counts, what it adds up, what it says twice.
Needs no store, no model and no decision. Run by AgentsToolsDocValidateSelfCheck (AgentsTools.InternDocValidate.include),
which answers the records that ask the filesystem, the board or the places; this file reads text only.

Prints tab-separated records, one a line:
  ROW   <line> <rule> <text>        a fault the text alone shows (the rules count, arithmetic, heading, order, replaced)
  FILE  <line> <token>              a file cited in backticks: is it there
  BOARD <line> <item name>          a board item cited in backticks: is it on the board
  PLACE <line> <name>               a workspace or a place cited: is it registered
  RULE  <line> <name> <file token>  a rule cited as **name** (`file:line`): is the NAME in that file (the line is a hint only)
A file token of a RULE that is `:N` alone keeps the file of the RULE before it on the line.

What is read: the lines after the frontmatter and outside a code fence. A sentence ends at its full stop, its question or
exclamation mark (with the closers *, ), " and ' after it); at the end of a bold run that is the whole sentence so far; and
at the end of a line that ends a bold run. A list item, a table row and a heading are blocks of their own, so a line
without a full stop ends there.
~~~

## sh-lib/team-data/AgentsDocTypeCheck.awk

The file's own header states what it does.

## sh-lib/team-data/AgentsEpicCheck.awk

The file's own header states what it does.

## sh-lib/team-data/AgentsRegistryHeaderRows.awk

The file's own header states what it does.

## sh-lib/team-data/AgentsTeamDataMergeSettle.awk

#### `The head of the file`

~~~text
AgentsTeamDataMergeSettle.awk -- the text of `git merge-file -p -L ours -L base -L theirs` on stdin, its conflict blocks resolved in place, no marker left.
ours is the local side, theirs is origin. A block whose every non-blank line starts with a timestamp is a block of line records (logs, registries): the
file is then a file of line records, and its timestamped lines are each kept once, in time order, between the lines before the first of them (a header)
and the lines after the last. A block in the header of a document (between its first two --- lines) is settled by key: a key both sides changed ends
with ONE line, the value of the side whose own change stamp (-v oursStamp, -v theirsStamp) is later, origin's where neither has one or they are equal;
a key only one side holds is kept. Any other block is a document's body: origin's lines, then the lines of the local side that origin's do not hold, so
both versions stand in the one file and none is lost.
~~~

## sh-lib/team-data/AgentsTools.DocGuard.include

The file's own header states what it does.

## sh-lib/team-data/AgentsTools.DocValidate.include

#### `The head of the file`

~~~text
AgentsTools.DocValidate.include -- the functions of the ONE validator of a document (`--intern-doc-validate`,
AgentsTools.InternDocValidate.include) that more than the validator's own arm calls. Sourced, never run. Functions only.

THE KINDS. `routine` and `document` (the self-check) have their rule sets in AgentsTools.InternDocValidate.include. Every
team-data type is a kind, `<store>-item.<type>` (`board-item.task`, `inbox-item.note`, `audit-item.transcript`), and its rule
set is its contract: ONE reader (AgentsDocTypeCheck.awk) reads the contract's Keys table and unmarked Rules in
magic-team/contracts/<kind>.contract.format.md, and the document with them. A document names its kind in `document-contract`.

THE DISPOSITION belongs to the rule and the call site (AgentsToolsDocValidateDisposition): `check` is the validator called,
`write` is a writer's gate. A refusing rule's row stands as it is and refuses; a reporting rule's row is a row of a
`report-` rule, said and refusing nothing. A rule moves from reporting to refusing only on evidence, once it scores no
row against text a reader judges correct (magic-tester's run).

THE WRITE GATE (AgentsToolsDocValidateGate) is the one place a writer of an item asks whether the write may go on. It runs the
validator twice, on the item as it is and on the item as it would be, and refuses only a refusing fault the write
introduced: an untouched line can start failing when a line above it moves, so a fault is its rule and its text, never its
line. A reporting fault the write introduced is said and the write goes on. Both are the same row, said the same way.
An inbox item asks its frontmatter block on a create. Asked `whole`, the inbox writer's gate asks it and the required keys at every write.
~~~

#### `AgentsToolsDocValidateGate`

~~~text
THE WRITE GATE. The document as it will be written is on stdin. Returns 1, having said why, where the write introduces a
fault whose rule refuses at the `write` site; returns 0 otherwise, having said each reporting fault it introduces.
  op       the operation as it names itself in its lines (board-upsert-move-edit)
  label    what a line says it is about (`--create`, `new item`, or the item's name)
  store    board, inbox or vault
  name     the item's file name
  before   the file the item is now, or empty where there is none
  mode     create (the rules of a new item are asked too: the naming Rule, and the type for the store) or change
  rules    whole (an inbox item's frontmatter and required keys are asked at every write, never excused as there before), or empty
~~~

#### `Above: local gateLogSkip=""`

~~~text
AN AUDIT SESSION LOG IS NAMED BY ITS SESSION, NOT BY THE CONTRACT: `session-<ts>-<member>-<sid8>.log`
and its `-part<N>` rolls are checked against `audit-item.transcript`, and the two rules the log cannot carry -- the type
word, which is `session` here, and the frontmatter block, which a roll has none of -- are not asked of it. Every other
rule of the contract still is.
~~~

#### `Above: if [ "$gateStore" = inbox ] ; then`

~~~text
AN INBOX ITEM ASKED WHOLE IS WHOLE AT EVERY WRITE: its frontmatter block and the keys its contract requires are asked of the item
as it would be, never excused as faults it already had. A type with no contract is asked its block alone, on a create or asked whole.
~~~

#### `Above: if [ "$gateRule" = contract-frontmatter ] && { [ "$gateMode" = change ] || [ "$g`

~~~text
A CHANGE THAT DROPS THE FRONTMATTER REFUSES: the item had a complete block (the fault is new to it), and a write without it would
take its creation facts -- from, date, owner, the contract -- which no later update stamps again, so its author could not
write it back. A create keeps the table's report: a body whose block never closes is written as it was, outside an inbox.
~~~

## sh-lib/team-data/AgentsTools.DocValidateRoutineScan.awk

The file's own header states what it does.

## sh-lib/team-data/AgentsTools.DocValidateRuleSets.include

#### `AgentsToolsDocValidateSelfCheck`

~~~text
The rule set of the `document` kind: the document checked against itself, in one pass of AgentsDocSelfCheck.awk over its
text. The awk prints the faults the text alone shows and the citations that need asking: a file, a board item, a place, a
rule name in a file. They are answered here, and every row is a row of a `report-` rule, said and refused by nothing. A place
is asked only where the registry can be read.
A BOARD ITEM IS THE CALLER'S ANSWER. Documents is layer 1 and the board layer 2, so the question stays here and the answer comes
in through `agentsDocValidateBoardAsk`, a function name the caller sets that takes an item name and answers 0 where the board
holds it. With none set, every citation is reported UNCHECKED: an absent answer never reads as a clean one.
The rows are printed in the order of the lines they sit on, then of their rule and text, so the same document gives the same rows.
~~~

## sh-lib/team-data/AgentsTools.InternDocValidate.include

#### `The head of the file`

~~~text
AgentsTools.InternDocValidate.include -- --intern-doc-validate <kind> <file|--from-stdin>: the one
validator of a document against its contract. Read-only: it reads the document and prints
one row per fault, `<file>:<line>: <rule>: <text>`, and exits non-zero where it printed any. It
needs no store, no model and no decision. Sourced from its arm of DistroAgentsTools.fn.sh, so
$1 is the operation and `local` is the operation's own. Its rule sets, one for each kind, are
AgentsTools.DocValidateRuleSets.include. Kinds built so far: `routine`, the contract of a `*.routine.md` skillset file
(magic-team/contracts/routine.contract.format.md); and `document`, the self-check of any document
against itself: what it cites, counts, adds up and says twice; and `epic`, an epic against its contract
(magic-team/contracts/epic.contract.format.md, AgentsEpicCheck.awk), whose structural rules refuse; and every team-data type, `<store>-item.<type>`
(`board-item.task`), whose rule set is its contract (AgentsTools.DocValidate.include). The rules of `routine`
refuse; the rules of `document` arrive REPORTING, rows of a `report-` rule that refuse nothing; each rule of a
type has its disposition in the one table, per rule and call site.
The thin stubs of other surfaces, such as DistroAgentsTesting.fn.sh --skillset-validate-routine, call this and carry
no logic of their own.
~~~

#### `AgentsToolsDocValidateBoardAnswer`

~~~text
THE BOARD'S DOOR FOR THE DOCUMENT RULE SET: this front holds it, documents asks it, and no store path crosses.
rc 0 the board holds the item, rc 1 the board does not, rc 2 there is no board to ask. No process: the board's own lookup is
a test of the nine state folders, and one document may ask it a hundred times.
A BOARD THE RUN DOES NOT HAVE IS NO ANSWER, never an empty one: a missing store says the same words as an absent item,
and a citation reported "not there" over a board nobody read is a fact the run did not establish.
~~~

## sh-lib/team-data/AgentsTools.InternOpDataRead.include

#### `AgentsToolsAuditMonth`

~~~text
THE AUDIT LOOKUP: the one mapping of an audit item's name to the folder it is filed in,
which its writers file by and all its readers look it up by. A name with a date of its own has
a month folder, audit/<YYYY-MM>, from that date: a transcript named by a dashed date
(transcript-YYYY-MM-DD-...) or by a compact stamp (transcript-YYYYMMDDT...), and a session's own
transcript (session-YYYYMMDDT...log, the one a spawn record names in `transcript:`). Any other
name has none. An item is looked for in its month folder first, then in the audit root.
~~~

## sh-lib/team-data/AgentsTools.InternTeamDataCommit.include

#### `The head of the file`

~~~text
AgentsTools.InternTeamDataCommit.include -- the one thread that commits and pushes the team data, run on the shared
on-demand thread: a shell process of the tooling and no agent. Sourced from
DistroAgentsTools.fn.sh's `--intern-team-data-commit` arm; needs $1/$@/$MDSC_CMD from dot-sourcing. What a request does and
where the thread keeps its files: AgentsTools.TeamDataThread.include. A sibling of --intern-source-collect: a usage blurb on no
mode, the same set +e/set -e discipline, `--run` stays and `--one` makes one pass and ends.

ONE A STORE ON A HOST: its lock is thread.lock in team-data-commit/ of the store's git directory, held for the life of the process
(AgentsTools.ThreadLock.include). It starts where a writer asks for one and none lives, and ends by itself once no request came for
MDAT_TEAM_DATA_COMMIT_IDLE_SECONDS (a minute), and on TERM. It runs as no member.
~~~

## sh-lib/team-data/AgentsTools.InternTeamDataFinalGcDeletion.include

#### `AgentsToolsFinalGcDivertBoardItem`

~~~text
Diverts one board/processed/ item to board/<to-state>/ through the package's
own board-move primitive; this op does not hand-roll a move. One helper for
both destinations -- archived/ and retained/ differ in which question sent
the item there, never in how it travels.
THE PRIMITIVE COMMITS BOTH ENDS ITSELF, so neither end is recorded here: by
the time this returns the source is gone from the index and the destination
is in HEAD, so handing either to this op's own `git add` would be a pathspec
matching nothing -- the failure that destroys an item and then reports it.
The destination state's folders are made by the board's own ready step, and each path a failure line prints is built by
the board's own answer, so this front names no board folder.
Sets: nothing on success; on failure gcScanFailedPath and gcScanFailedWhat.
~~~

## sh-lib/team-data/AgentsTools.Registries.include

The file's own header states what it does.

## sh-lib/team-data/AgentsTools.RegistryMemberNames.include

#### `AgentsToolsRegistryTeamMembersNamesRows`

~~~text
team-members-names -- the display names of this workspace's team-members.
Columns: member mark first-name family-name alias

One row per team-members row. The names are the member's own basic.md bullets
(Name split at its first space, Alias), each replaced by the member's scope key
FIRST_NAME, FAMILY_NAME or ALIAS when that key is set. A field that is absent,
`not decided yet`, or cannot be stored is `-` and warns, unless the member is
reference-only or is magic-team or human-owner, which have no person name by
design. Every client-* has the persona member's values instead: its own
files and scope are not read, and a persona field that is `-` makes every client
row `-`, with one warning naming the persona member and the field. The Slack
send reads this file and nothing else for a member's names, and for a member
invited from another workspace the same file of the workspace it is set up in.
~~~

## sh-lib/team-data/AgentsTools.RegistryPendingReplies.include

The file's own header states what it does.

## sh-lib/team-data/AgentsTools.Retention.include

#### `The head of the file`

~~~text
AgentsTools.Retention.include -- the team data's retention, run by the main loop (AgentsTools.InternMainLoop.include) and by no agent:
the 35-day sweep of the reflections nobody handled (--intern-team-data-reflection-sweep) and, after it, the final GC of the processed
items (--intern-team-data-final-gc-deletion). Sourced for its function only; relies on DistroAgentsTools being the caller's own function,
as the main loop has it.

AT MOST ONCE AN HOUR. The loop turns far more often, and the work is of days. The time of the last run is one epoch in
$MMDAPP/.local/agents/retention.stamp, written BEFORE the run: a run that fails or is killed is tried again in an hour, never on every
turn of the loop. MDAT_RETENTION_INTERVAL (seconds, default 3600) sets the hour, for the tests and for a rig that wants it otherwise.
The GC otherwise runs only at the close of a routine lock and from the console menu, so a rig that holds no lock for a day collected
nothing for that day; and the sweep has no other caller.
~~~

## sh-lib/team-data/AgentsTools.StrayStore.include

#### `The head of the file`

~~~text
AgentsTools.StrayStore.include -- THE STRAY STORE OF A WORKSPACE THAT KEEPS NO TEAM DATA: work written into
`<workspace>/.local/agents/team-data-root` before the team-data gate stood, or under a data root inherited from the wrong
workspace. A tool lists it and returns it, never a hand. Sourced, never run. Functions only.

WHAT IS STRAY. A workspace whose mode is not `team-rig` keeps no team data, so everything under its default data root is
stray: board items, inbox items, audit records. A workspace whose mode is `team-rig` is refused here, whatever its root
holds: that root is a real store, and this tool never touches one.

WHERE A FILE GOES BACK. A dispatch item names the rig it was paid by in `paying-workspace:`, as a workspace's own name; the
rig is the workspace of that name under the same parent folder as the stray workspace, and its team data is what
AgentsToolsTeamDataRootOf resolves for it. An inbox item names its writer (`from:`) and its moment (`date:`) and no rig: its
rig is read from the session that wrote it, the one rig whose board holds a dispatch item of that writer whose run
(`started-at:` to `resolved-at:`, else `processed-at:`, else now) covers that moment. Two rigs that both do leave it
`ambiguous`, none leave it `-`, and either stays here. An audit record is the floor's own refusal and stays. The file goes to
the same path under the rig's root: `board/<state>/<file>`, `inboxes/<member>/<state>/<file>`.

THE RIGS are the sibling workspaces of the stray one, under the same parent, whose mode is `team-rig`, read by
AgentsToolsWorkspaceMode as the gate reads it. A rig's runs are the board's own table of its dispatch items,
`owner <tab> start <tab> end` in seconds (AgentsToolsBoardDispatchRunsTableInto), read once per call. This is an owner's tool,
run once: its reads are no call path.

THE RETURN IS A PLAN FIRST. Without `--apply` nothing moves: each row says what would happen. With it, a file absent at its
destination is moved there, one identical to the file there is removed here, and one that differs is left and said, for a
judgement: a merge is never this tool's.

ROWS, tab-separated, one a file:
  list:    <kind> <state> <owner> <rig, ambiguous or -> <path under the store>
  return:  <verdict> <path under the store> <destination or ->   verdict: move | same | differs | unplaced | moved | removed
~~~

## sh-lib/team-data/AgentsTools.TeamDataCheckoutRepair.include

#### `AgentsToolsTeamDataStoreShapeOk`

~~~text
THE STORE'S ONE LOCK SPANS THE WHOLE OPERATION (AgentsTools.TeamDataStoreLock.include): every git step it runs moves or writes the
store's tree, and no other writer may commit or push inside that span.
Whether a repository root is a team-data store: the store holds board/ and inboxes/ at its root, and a source checkout holds neither.
The repair resets the repository it is handed, so this is the shape test that keeps a mis-set data root from handing it one.
~~~

#### `Above: if [ -n "$repoRoot" ] && ! AgentsToolsTeamDataStoreShapeOk "$repoRoot" ; then`

~~~text
THE ROOT MUST BE A TEAM-DATA STORE: `--take-remote` resets whatever repository it is given, and a data root inherited from
another checkout, or set to a source tree, hands it a repository that is not the store. A store holds board/ and inboxes/.
~~~

#### `Above: if [ -n "${MDAT_DATA_ROOT:-}" ] && [ -d "${MDAT_DATA_ROOT:-}" ] ; then`

~~~text
THE ROOT IS TESTED BEFORE THE STORE LOCK, not only inside the operation: the lock waits up to 300 s for the live rig's
writer, and a caller handed a root that is no store waited that out before being told nothing could be repaired.
~~~

## sh-lib/team-data/AgentsTools.TeamDataCommitPending.include

#### `AgentsToolsTeamDataCommitPendingRun`

~~~text
THE STORE'S ONE LOCK SPANS THE WHOLE OPERATION (AgentsTools.TeamDataStoreLock.include): every git step it runs moves or writes the
store's tree, and no other writer may commit or push inside that span.
~~~

## sh-lib/team-data/AgentsTools.TeamDataRoot.include

#### `The head of the file`

~~~text
AgentsTools.TeamDataRoot.include -- the team data store of a named workspace, asked of any workspace on this machine and not only
the one a call runs in. Sourced, never run. Functions only.

ONE IMPLEMENTATION, two readers: the resolution every operation makes for the workspace it runs in
(AgentsContext.UseAgentsTools.include, MDAT_DATA_ROOT) and the supervisor's operations over another rig
(`AgentDispatcherTools` `--supervise-resume` and `--supervise-commit-transcripts`, through AgentsTools.SuperviseResume.include
and AgentsTools.SuperviseCommit.include). A supervisor reads several rigs from one session, and its board reads must find each
rig's own items; a second copy of the resolution would drift from the first. The scan itself resolves no store: it reads the
workspace's own `.local/agents` and names none.

THE RULE (unchanged from its first home): TEAM_DATA_DIRECTORY of the workspace's magic-coordinator scope, where it is
set -- an absolute path as it is, a relative one looked for under the workspace and then under its source/ -- else the
workspace's own hidden store, .local/agents/team-data-root.

The caller reads it through a command substitution, so a wrong answer shows as an empty one; a workspace that does not
exist has no store and prints nothing, rc 1.
~~~

## sh-lib/team-data/AgentsTools.TeamDataStoreLock.include

The file's own header states what it does.

## sh-lib/team-data/AgentsTools.TeamDataThread.include

#### `AgentsToolsTeamDataThreadRequest`

~~~text
THE STORE'S OWN GIT IS THIS THREAD'S WORK: `sync <store> <origin> <branch>`, `head <lock path> <branch> <blobs|session>` and
`push <branch>`. A lock's resync, its head fetch and its push leave the acquiring process and arrive here, on the queue that already
serialises every commit and push of this one checkout. The answer's first line is `ok` or `failed`, then the reason or the values read.
~~~

#### `AgentsToolsTeamDataRequestAsk`

~~~text
ONE REQUEST OF THE STORE'S GIT, ASKED OF THE ONE THREAD: the thread is started where none lives and asked; with the thread off, as the
checks have it, the request runs in this process. Prints the answer after its verdict, and answers the verdict as its status.
~~~

#### `Above: askAnswer="$( AgentsToolsTeamDataThreadRequest "$@" )"`

~~~text
THE THREAD TAKES THE STORE LOCK FOR ITSELF, so a caller that holds it asks in its own process: the work is the same and the
exclusion is already this caller's (AgentsTools.TeamDataStoreLock.include).
~~~

#### `AgentsToolsTeamDataThreadPass`

~~~text
A pass over the entries that wait, oldest first, each committed as its own commit, then one push. An entry already gone when the
pass reaches it is nothing to commit, so a pass run twice for one request commits it once. `done` goes to descriptor 3, which the
shared thread points at the caller's fifo for a request and at /dev/null for a tick.
THE WHOLE PASS RUNS UNDER THE STORE'S ONE LOCK (AgentsTools.TeamDataStoreLock.include): the thread is the store's normal holder, so no
writer commits or pushes between its steps, and each step inside is re-entrant and costs no second take.
~~~

#### `Above: case "${1:-}" in`

~~~text
THE TICK NEVER WAITS: it runs once a second inside the serving loop, so a tick that waited on a writer would hold up the requests
behind it. It takes the lock or leaves the work for its next second. A request is a caller waiting for its own answer, and a commit
request among them, so a request waits its turn out.
~~~

#### `Above: case "${1:-}" in`

~~~text
A REQUEST OF THE STORE'S GIT IS SERVED HERE TOO: a lock asks for its resync, its head read and its push, and this pass
runs them, so no second process moves the checkout the commits below move. A word this thread does not know is refused by name:
it is never taken for a commit pass, which would answer `done` to a request nobody served.
~~~

#### `Above: while IFS= read -r owedPath ; do`

~~~text
EVERY PATH THE DEBT HOLDS, not only its first line: a commit that failed with several paths owed the store all of them,
and reading one line left the rest owed for good while each retry reported a commit made.
~~~

## sh-lib/team-data/AgentsTools.TeamRegistry.include

#### `The head of the file`

~~~text
AgentsTools.TeamRegistry.include -- where the team's data lives, and the member index.

TWO PLACES, NEVER A THIRD ():

  $MMDAPP/.local/agents/              ALL of a workspace's own data: its member
                                      registry, its grants and tags, its indices.
  $HOME/.agents/magic-team/           ONLY the machine-wide directory of what exists
                                      and where to look: which members each workspace
                                      publishes and that workspace's root, the tracked
                                      workspaces, and which workspaces publish grants.
The vendor link folders ($HOME/.claude/skills, $HOME/.agents/skills,
$HOME/.copilot/skills and a workspace's .claude/.agents/skills) are generated from

this data for the vendors' clients, and nothing of ours reads them back.

Files, by function:
  members.registry   one row per member a workspace publishes, TAB-separated:
                       member, workspace root, link kind, path relative to the kind's
                       base, member directory
                     $MMDAPP/.local/agents/members.registry -- this workspace's rows
                     $HOME/.agents/magic-team/members.registry -- every workspace's
  directories.registry   the registered places: $MMDAPP/.local/agents/ -- this workspace's,
                         $HOME/.agents/magic-team/ -- pointers, name and workspace root
                         (LocalTools.Places.include); known-workspaces.registry, the
                         earlier list of tracked workspaces, is read only until imported
  member-homes.registry   $HOME/.agents/magic-team/ -- each multi-workspace member's home
                         (AgentsTools.MemberHomes.include)
  permissions.registry   $MMDAPP/.local/agents/ -- this workspace's declared grants,
                         `member:workspace:kind:grant`; $HOME/.agents/magic-team/ --
                         only pointers: one workspace root per line that publishes one
  permissions-tags.registry   $MMDAPP/.local/agents/ -- this workspace's grant-root
                         provenance tags, `member:workspace:tag:root`
  grants.index           $MMDAPP/.local/agents/ -- every workspace's grants, unrolled per
                         member, with the floor and the ceilings (AgentsTools.Grants.include)
  members.index + members/   $MMDAPP/.local/agents/ -- THE MEMBER INDEX: this
                         workspace's own members only; members/<name> links to each one's
                         directory, and is what MDAT_SKILLSET_ROOT names. A member of
                         another workspace has no row, link or folder here: a reader that
                         names one finds it through the shared members.registry
                         (AgentsToolsTeamMemberDirectory below).

Dot-sourced; functions only.
~~~

#### `AgentsToolsTeamMemberIndexText`

~~~text
THE MEMBER INDEX, on stdout: `member<TAB>directory<TAB>workspace root<TAB>link kind`.
This workspace's own members only, from its own members.registry: a member of another
workspace never has a row here. Rules files are not members and are never listed.
Each name once.
~~~

#### `Above: while IFS= read -r directoryEntry || [ -n "$directoryEntry" ] ; do`

~~~text
A ROW COUNTS ONLY WHERE ITS FOLDER IS ON THIS MACHINE: a workspace moved or a volume unmounted leaves its rows in the shared
registry, and the first row of a member may be one of them while a later row is real. A builtin test a row, no process.
Inside this substitution a case pattern opens with its own paren, and no comment holds a quote mark.
~~~

#### `AgentsToolsTeamMemberStartCheck`

~~~text
NOTHING RUNS AS AN IDENTITY RECORD. The one check of a start: rc 1, and one plain line on
stderr that names the member, where its directory is a reference-only one; rc 0, and
nothing said, for any other. The one place every start goes through asks it before it
makes anything (--intern-op-agent-spawn-proxy). An operation that would make something
first, or start one member before it reaches another, asks it too, ahead of that
(--spawn-session, --manager-spawn-member): never a check of its own.
NOR AS THE TEAM ITSELF, which is no member of it (AgentsToolsTeamMemberIsTeam, below):
asked first, of the name alone, so the team is refused in a line of its own whether or
not a folder was found for it. --spawn-prompt asks this check too, ahead
of its own list of who it starts for.
~~~

## sh-lib/google/AgentsGoogleApiCall.py

The read-side Google API worker behind the `--google-*` operations of `AgentsTools.MemberCommsGoogle.include`.

- **A Python helper, not curl.** `jq` is no dependency of the package, and JSON work is done by stdlib python3 helpers. Every call needs an OAuth2 refresh-token exchange first, and the access token it returns is carried into a second request without reaching a command line. Two curl calls would pass it through a shell variable and risk argv; one process does not.
- **Credentials arrive only through the environment, never argv**, the convention of `AgentsImapFetchMessage.py`: argv is world-readable through `ps`. No secret is written to a file either: the token-exchange body is built in memory and posted directly.
- **Content for a write arrives on stdin**, never in the environment or argv: TSV rows for `sheet-write`, plain text for `doc-write` and `comment-post`, HTML for `doc-import`. Credentials go the other way, environment only, so the two channels never carry the same kind of thing.
- **The API status code is not the answer.** A failed exchange or a failed call means the answer is unknown, never empty. Every failure path exits non-zero with the reason on stderr. A successful call that found nothing exits 0 having printed nothing, and the two states are never rendered alike.
- **Exit statuses:** 0 the question was answered (possibly with an empty but real answer); 1 usage or contract error, nothing attempted; 2 the refresh-token exchange failed, no API call made; 3 the exchange succeeded but the API call failed, the answer is unknown; 4 the credential is dead (`invalid_grant`) and a human must re-issue it.
- **Environment:** `AGENTS_GOOGLE_CLIENT_ID`, `AGENTS_GOOGLE_CLIENT_SECRET`, `AGENTS_GOOGLE_REFRESH_TOKEN` and `AGENTS_GOOGLE_OP` (`whoami|file-find|sheet-read|sheet-info`, and the write and folder operations below) are required. By operation: `AGENTS_GOOGLE_QUERY` (file-find); `AGENTS_GOOGLE_LIMIT` (file-find, default 50); `AGENTS_GOOGLE_FULLTEXT`, `AGENTS_GOOGLE_INCLUDE_TRASHED` and `AGENTS_GOOGLE_RAW_QUERY` (file-find, `true` to enable: body text too, trashed files kept, query forwarded verbatim); `AGENTS_GOOGLE_SHEET_ID` (sheet-read, sheet-info, sheet-write, sheet-clear); `AGENTS_GOOGLE_RANGE` (sheet-read, sheet-write, sheet-clear); `AGENTS_GOOGLE_RENDER` (sheet-read, default `FORMATTED_VALUE`); `AGENTS_GOOGLE_APPEND` and `AGENTS_GOOGLE_USER_ENTERED` (sheet-write); `AGENTS_GOOGLE_DOC_ID` (doc-read, doc-write); `AGENTS_GOOGLE_FILE_ID` (comment-read, comment-post, file-trash, permission-domain); `AGENTS_GOOGLE_NAME` and `AGENTS_GOOGLE_PARENT_ID` (folder-find, folder-create, file-upload, doc-import); `AGENTS_GOOGLE_UPLOAD_PATH` (file-upload, the local file sent as it is).
- **No stub** for `folder-find`, `folder-create`, `file-upload`, `doc-import`, `file-trash` and `permission-domain`: tooling calls them in context, as the caller, through `AgentsToolsGoogleCall`, all but `file-trash` for `--intern-artifact-publish` (`AgentsTools.InternArtifact.include`). `file-trash` moves to the trash only, and nothing here deletes for good. `permission-domain` shares with the caller's own organisation only, never with anyone holding the link.
- **Defaults that carry a reason.** Trashed files are excluded from `file-find`, since a deleted file would otherwise read like a live one. The limit is validated as an integer, so a bad value is refused in the caller's words and not as an opaque HTTP 400. `FORMATTED_VALUE` returns what a reader of the sheet sees, where `UNFORMATTED_VALUE` turns dates into serial numbers. A range with no data omits `values`: a real, complete answer, zero rows with exit 0. `RAW` is the write default for safety: under `USER_ENTERED` a cell starting with `=` becomes a live formula in a document real people open, and `USER_ENTERED` stays for the case where a formula or a locale-parsed date is intended.

## sh-lib/email/AgentsEmailHtmlBuild.awk

Turns agent-written text (stdin) into an HTML fragment (stdout) for `--email-send`, which splices it into the `text/html` part of a `multipart/alternative` message beside the unmodified plain-text part. It is called with `-v format=markdown|text`, matching the `--format` flag of `--email-send`.

- **`format=text`:** every line is HTML-escaped. A bare `http://` or `https://` URL becomes a real link, and a bare `local@domain` address becomes bold blue text with no anchor. Detection, trailing-punctuation and lone-bracket stripping, and the rule that a URL wins over an address on `https://user@host/path` are those of the bare-URL and bare-address branch of `AgentsSlackBlocksBuild.awk` (`parseInlineStyles`). There are no code spans, fences, emphasis or `[text](url)` links, since plain text has none of those constructs.
- **`format=markdown`:** the same bare-URL and bare-address rule, plus the CommonMark subset `AgentsSlackBlocksBuild.awk` honours: code spans (verbatim, never re-scanned), `[text](url)` links, a fenced block (verbatim, toggled on and off, flushed as one `<pre>`), and `*x*`, `_x_`, `**x**`, `__x__` emphasis with CommonMark delimiter runs and flanking rules, ported from `parseInlineStyles` and `processEmphasis` there. Tables, headings and lists are not offered. HTML nests, so bold and italic together become a real `<strong><em>`, where Slack flattens them into one combined style set.
- **Paragraphs:** a blank line ends the current paragraph or fence run. Consecutive non-blank lines in one paragraph join with `<br>` inside one `<p>`, and a fenced block becomes one `<pre>` escaped verbatim.
- **Escaping** covers exactly `&`, `<`, `>` and the double quote, in text and in `href` values alike. It is done once, in `wrapStyle`.
- **Fences** toggle only under `format=markdown`: in `format=text` a line of three backticks is ordinary text. Fence content, and code-span content, is taken as written: HTML-escaped and never re-parsed.

## sh-lib/email/AgentsImapFetchMessage.py

Fetches one full RFC822 message by UID and writes its raw bytes to stdout, with `imaplib`. curl cannot do it: it has two IMAP fetch routes and both are wrong here.

- **curl custom request** (`--request "UID FETCH <uid> BODY.PEEK[]"`) prints the untagged response header line and stops: it never consumes the IMAP literal that follows, and exits 0 against a message that arrived intact on the wire.
- **curl URL addressing** (`imaps://host/INBOX;UID=<uid>`) does consume the literal, but issues a plain `FETCH BODY[]` and exposes no `BODY.PEEK` variant, so it sets `\Seen` as a protocol side effect. That would silently consume the unseen state that `--email-check` reports and `--email-mark-seen` owns.
- **imaplib** gets both halves right: `EXAMINE` opens the mailbox read-only, so the server cannot set `\Seen` even in principle, and `BODY.PEEK[]` asks for the body without the flag side effect.
- **Credentials arrive only through the environment, never argv**, since argv is world-readable in the process list. The caller reads them through the sanctioned `--agents-config-option --select` reader and hands them over; this file names no credential variable from `.local/.agents`.
- **Exit statuses** keep nothing-there distinguishable from broken: 0 fetched, raw bytes on stdout; 2 connection, login or protocol-level failure, nothing read; 3 the server refused the FETCH (`NO` or `BAD`), nothing read; 4 the UID does not exist in the mailbox, a real, empty, non-error answer reported as its own status and not as success with no bytes. A missing UID is an `OK` response whose data carries no literal part at all (`imaplib` renders it as `[None]`).

## sh-lib/email/AgentsTools.CommsEmail.include

The email driver of the channel-id abstraction: what reaches an `email:<address>` channel. It sits behind the registry (`AgentsTools.CommsChannel.include`), is reached through the channel-id parse and never as a member's own surface (that is `AgentsTools.MemberCommsEmail.include`), and holds functions only, sourced and never run.

- **Channel-id.** A channel-id of the `email` service is `email:<address>`. The address is where the team's own send writes. The send is the one real email send the tooling has (`--intern-op-comms-email-send`), reached with the address the channel-id names. A reply target is the thread's own message id, which the channel-id parse gives as its ts, so a reply is threaded under the message it answers.
- **Message cache,** the form every service keeps: `<service>/<service>-<id>/YYYYMM/messages.txt`, one line a message, the whole body in `YYYYMM/<uid>.body.txt` where a line would pass the cap, and `.state.txt` for the pointers. Email keys the cache on its account and mailbox, a message on its UID, and a message's month on its own date, since a mailbox's UIDs say nothing of when a mail came. Nothing of a body is ever cut away, a 25 MB mail included. A second pass rewrites no body: a UID the folder already holds is left as it is.

## sh-lib/email/AgentsTools.MemberCommsEmail.include

The raw per-member email operations (IMAP check, read and SMTP send), and the in-context helper `AgentsToolsCommsEmailMarkSeen`, which has no operation of its own. Dual use: a name that is not its own runs nothing, so a caller sources it for the helper: `type AgentsToolsCommsEmailMarkSeen > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/sh-lib/email/AgentsTools.MemberCommsEmail.include"`.

- **A send carries the floor of the Slack operations.** Email reaches people outside the team, so the subject is measured on its own, not folded into the body's sentence budget, and no Slack identity is resolved here, so no token source is passed. `sentence-cap` is not among the predicates this site refuses on, since it cannot tell a prose paragraph from a block written one fact per line.
- **Both parts of a message** come from one body and one format. In markdown mode the plain part goes through `catMarkdown` of myx.common, the renderer the console's Markdown view and every `--help` read through, and the HTML part through `LocalMarkdownHtmlDocument.awk`, which carries headings, lists, tables, fences, quotes, links and emphasis. `--format text` says the body holds no Markdown: its plain part is the body itself and its HTML part is escaped and linkified by `AgentsEmailHtmlBuild.awk`. Neither needs a credential or the network, and both run before the build-only check, which is what makes the build callable offline.
- **The message file** is the one thing a variable cannot carry: curl's `--upload-file` takes a path, and stdin is spent on the password. It holds no secret, and the password never reaches the disk. Its whole life is its own subshell, so the trap is the subshell's: it cannot replace the caller's, which a console session and the MCP server both keep, and it fires on every way out. The file comes from `mktemp`, never from `$$`, because two sends from subshells of one shell share one `$$`.

## sh-lib/team-data/AgentsTools.RegistryTeamMembers.include

The file's own header states what it does.

## sh-lib/email/AgentsImapSweepFetch.py

The whole email read of the session-context scan in one IMAP session: one login, one `EXAMINE`, one `UID SEARCH`, then a `UID FETCH` per message the scan renders. The read discipline is that of `AgentsImapFetchMessage.py`: `EXAMINE` is read-only and `BODY.PEEK[]` fetches without the `\Seen` side effect, so unread stays unread.

- **Environment** (credentials only ever here, never argv): `AGENTS_IMAP_HOST`, `AGENTS_IMAP_USER`, `AGENTS_IMAP_PASS`; `AGENTS_IMAP_MAILBOX` (default `INBOX`); `AGENTS_IMAP_SINCE` (optional `dd-Mon-yyyy`, adds `SINCE` to the search); `AGENTS_IMAP_MAX` (how many of the found UIDs to fetch, in search order); `AGENTS_IMAP_OUT_DIR` (where `<uid>.eml`, raw bytes, and `<uid>.rc` land); `AGENTS_IMAP_AFTER_UID` (optional: only the UIDs above it are fetched, the search answer still names every one found); `AGENTS_IMAP_SKIP_UIDS` (optional, space-separated: UIDs not fetched because the collection holds them already).
- **stdout** is the search answer as one `* SEARCH <uid>...` line, the shape the scan reads. Per fetched UID, `<uid>.rc` holds 0 (fetched), 3 (the server refused that FETCH) or 4 (no such UID), the codes of `AgentsImapFetchMessage.py`. A UID whose turn never came because the session broke has no `.rc` file at all, which the scan states as not read.
- **Exit:** 0 when the search answered (fetches may still have failed one by one); 2 when connection, login, `EXAMINE` or `SEARCH` failed and nothing is known.

## sh-lib/knowledge/AgentsTools.KnowledgeIndexPlace.include

The file's own header states what it does.

## sh-lib/contacts/AgentsTools.ContactsAccess.include

The file's own header states what it does.

## sh-lib/contacts/AgentsTools.ContactsContactedBy.include

#### `Above: local byProfileMail="" byProfileOrg=""`

~~~text
AN ORGANISATION CONTACT IS RECORDED ON CONTACT, by ANY of: the profile's e-mail domain is the `domain:` of an organisation
record (recorded), or the person is a full member of the workspace (implied, below). Anyone else is left unrecorded, and the
escalation note below carries the profile to the run.
~~~

#### `Above: local byLock="$contactsPersons/.record-$byValue.lock" byLockTries=0`

~~~text
ONE RECORD PER PERSON, whatever number of runs meet them at once: the record is made under a lock of this account, and a
record that already holds the account, made by another run meanwhile, is that person's.
~~~

#### `Above: local byMailRecord=""`

~~~text
AN UPSERT, NEVER A SECOND RECORD OF ONE PERSON: the record of the same e-mail is theirs; so is the record of the same name
that holds no Slack account yet (one recorded by hand). Only a record of the same name holding another account is another
person, and the new one takes an id of its own.
~~~

## sh-lib/contacts/AgentsTools.ContactsCoordinates.include

#### `AgentsToolsContactsSlackTeam`

~~~text
THE SLACK TEAM OF A COORDINATE is the Slack workspace the value belongs to, named by the first label of its domain (`ndms` for
ndms.slack.com), because an account id is unique within one workspace only. A team given as a member's name is that member's
workspace: its own SLACK_WORKSPACE_DOMAIN (CLIENT_SLACK_WORKSPACE_DOMAIN first for a client member), else magic-team's. A member is
a name the machine-wide members.registry lists. Any other word is taken as the workspace label it already is. Lowercase, printed.
~~~

## sh-lib/contacts/AgentsTools.ContactsQuery.include

The file's own header states what it does.

## sh-lib/contacts/AgentsTools.MagicContact.include

The file's own header states what it does.

## sh-lib/contacts/AgentsTools.MemberContact.include

The file's own header states what it does.

## sh-lib/atlassian/AgentsConfluencePageCheck.py

The mechanical page rules of magic-librarian's documentation convention, over the bodies of a checked set, run by `AgentsTools.ConfluencePageCheck.include` (`--confluence-page-check`). Read-only: it reads pages and writes none.

- **Input** is one stream on stdin. Zero or more lines `<title> TAB <version>` give the current version of every title the checked set's spaces hold, which R9 compares a link's pin against. Then one record per page: `U+001E <page id> TAB <read rc> TAB <header>`, a newline, and the body. `U+001E` is a byte an XML document cannot carry.
- **Output** is one row per failing page and rule: `<page id> TAB <rule> TAB <finding>`. A page that cannot be read is a failing row, never a skip. A 404 is a missing page and an invisible one alike, and the row says both.
- **Python, not awk,** because a link's attributes and the ordered header fields are captured groups, and the fleet's awk has no `match(s, re, arr)`. The rows come from one process over one buffered stream, the earned file of `shell.md`'s second case: a whole document is buffered before any of it is emitted, so a run that fails partway leaves no rows that read as a result.

## sh-lib/atlassian/AgentsConfluencePageRender.py

One Confluence page body, rendered from its one source on stdin, for `AgentsTools.ConfluencePageRender.include`. Python for the reason `AgentsConfluencePageCheck.py` is: the inline conversions are capture-group matches over markdown, the hand-edit report is a line diff, and the fleet's awk has neither.

- **Environment:** `AGENTS_RENDER_HEADING` is the heading whose section is rendered (empty for the whole source). `AGENTS_RENDER_LIVE_FILE` is optional: a file holding the live body, for the hand-edit report. `AGENTS_RENDER_LIVE_HEADER` is optional: that body's own read header, which carries its version.
- **Deterministic by construction.** No timestamp, version number or counter is emitted, so two renders of one source are byte-identical and a whole-body write is safe when its sources did not change. The page's own last-reviewed field carries whatever date the source states, and nothing here reads the clock.
- **One output line per block,** so a change to one source line changes exactly one output line, and a hand edit to a live page reports as the block the render did not produce.

## sh-lib/atlassian/AgentsTools.ConfluencePageRender.include

`--confluence-page-render`: one Confluence page body, rendered from its one source by `AgentsConfluencePageRender.py`. Print-only: it writes the body to stdout and never to a page.

- **The source is named, never searched for.** A spec is one of three shapes, each resolved through the store's own owner function: `board:<state>/<item-filename>[#<heading>]`, `vault:<item-name>[#<heading>]`, `<absolute path>[#<heading>]`. The heading is the text after the last `#`. With a heading, that one section renders. Without it, the whole document renders and its frontmatter is left out.
- **The page's one source line is the source's own.** The render composes no `Source:` line, so a page names the one source its body's header block names, never this call's input spec.

## sh-lib/atlassian/AgentsTools.BoardJiraReflect.include

One board item's state, reflected on its Jira issue in the same step that moved it. Sourced, never run; functions only, each loading what it calls.

- **The mirror is a setting.** The step runs only where `REFLECT_MODELS` names the jira board half, read at every write, so turning that half off stops it with no other change.
- **The board is the record,** and a Jira fault never fails the move that already landed. Keeping the two in step is the mirror's own next write, which asks the site first and sends only what differs.
- **One label is the key:** `magic-item-<item filename>`, lower case and without `.md`, because a Jira label query folds case (vault record `adr-20261120T1520Z-jira-board-issue-to-team-board-item-mapping`). The state rides a second label, `magic-state-<board state>`, since the project's three statuses cannot carry nine states. A label write replaces the whole list, so the issue's other labels are carried across it and never dropped.
- **Every write goes through the gated front,** `DistroAgentsAtlassian.fn.sh`: an Atlassian write runs behind that front and nowhere else, so the coordinator-only gate decides it and a refusal is recorded.
- **The resolved key is kept** in `jira-mirror.index`, so no later write of the same item pays the search again, and the search stays the fallback. A new item has no issue yet, so its first write goes straight to the create.

## sh-lib/atlassian/AgentsTools.InternOpAtlassianCall.include

The shared Atlassian layer, for both products and both directions. Credentials reach curl on its stdin only: never argv, never a file.

- **The outcome is classified on the HTTP status, never on the body's length.** A write answers 204 with no content, so an empty body is a real answer and exits 0. Classifying on emptiness would report every write as a failure.
- **Dual use:** dispatch, and definitions-only sourcing, the shape of `AgentsTools.CommsSlack.include`. Never widen the `--intern-op-atlassian-*` arm: a sourcer whose own `$1` matched it would dispatch here and again in its own case, twice, with rc 0. The helper takes every value as an argument and reads nothing from a caller's frame, so no arm owes it a `local` declaration.
- **Exit marks follow the class, never the number.** 0 answered. Faults, `⛔ ERROR`: 1 contract error, 3 answer unknown, 4 credential rejected (401). Designed refusals, `🙋 WARNING`, where the site answered and the answer is no: 5 conflict (409), 6 not configured, 7 forbidden (403), 8 not found or invisible (404), 9 the site answered and refused and no retry of the same request will change it (every other 4xx, 410 included).
- **A definitions-only source loads every part.** A caller that needs one helper sources the part that holds it: `AgentsTools.AtlassianRequest`, `JiraReads`, `JiraFields` or `ConfluenceReads`.

## sh-lib/atlassian/AgentsTools.InternOpAtlassianConfluencePageUpdate.include

The R5 last change-log line is this write's own. A body generated from its source carries the source's change log, and no source can name the version this write produces. Only a body whose last section is a change log takes the line: an index page has no change log for it to end, and the line would be a visible paragraph nobody wrote. A body already carrying the line gains this write's in place of it, so one composed line ends any body. The awk that composes it hands back the body first and its own word on the last line: the body trimmed, and for one that already carried the line, without it. The body comes first because an empty body has no line of its own.

## sh-lib/atlassian/AgentsTools.InternOpDocCommentsInputScan.include

`--intern-op-doc-comments-input-scan`, sourced by the scan arm of `DistroAgentsTools.fn.sh` and by the wait's probe arm. A routine's `input-scan-def: doc-comments [--page-id <page-id> ...]` receives, in its input scan, one row per page comment still open in the pages the scan covers: `PAGE_ID`, `COMMENT_ID`, `AUTHOR`, `CREATED`.

- **The pages are the scan's own question.** The `--page-id` values of the definition line are the set, and with none the workspace setting `CONFLUENCE_PAGE_CHECK_PAGES` names it, the same setting read by the same operation as `--confluence-page-check`. A page id belongs to the estate that sets it, never to this package.
- **The comments are read through `--confluence-comment-read --inline`,** the read that already exists, never by a second reader. Its `RESOLUTION_STATUS` is what open means, and a reply carries none, so a reply is no row of its own. Read-only: it reads pages and comments and writes neither.
- **No page is a refusal, never an empty result:** a scan with no page to read would look exactly like an estate whose comments are all closed, and the gathering pass would never run again.
- **Exit status:** 0 every page read; 2 some page not read (each a `**NOTE:** partial` line, so the rows that did read still reach the run); 1 no page read at all or a call that is no scan; 6 no page named, which is never reported as a page set with nothing open.

## sh-lib/atlassian/AgentsTools.JiraFields.include

The fields a Jira write sends: an ADF document checked, and an assignee resolved, under the learning rule.

- **A human assignee below tier-client, while `learning` is on,** needs a one-time permission, and one-time means each assignment. A contact is a person of the other side by definition, since the store keeps persons and never our members, so the tier is the whole test: `tier-client` and `tier-admin` are allowed standing, and anything else asks the human-owner. `is-owner: yes` is the human-owner's own record and asks nobody.
- **The ask is posted directly, not through the authority rule,** since a coordinator holds that rule over any run and this permission is the human-owner's own whatever the caller is. It is posted in his own conversation and keeps the refused call as its action, as the tier ask keeps `--intern-op-contact-tier-apply` (`AgentsTools.Contacts.include`). His answer runs that call once, and `AgentsToolsAuthorityApproved` is what lets this very call through when it runs as that action. It lets one call run and never a second. One open ask per contact and project: a second call of that assignment joins it.
- **The ask keeps the call one word a line,** so a value holding a newline cannot be carried. It is refused where the ask is the only reason, and said rather than replayed wrong.
- **The assignee account id.** `--assignee me` is the acting identity's own account, and any other word is a contact's id whose recorded e-mail address the site answers an account for. The contacts store keeps no Jira coordinate, and an account id is the only handle the assignee field takes. The words after the four named arguments are the calling operation's own, which its permission ask keeps as the action to run. The site answers one bare array where the package reader takes one object, so the body is wrapped under one key before it is read.

## sh-lib/event-track/AgentsTools.EventTrackThread.include

- A caller names a session by its id, with the workspace that keeps its store where that is not MMDAPP, never by a store folder: the session store answers where a session's folder is (`AgentsSessionFolderInto`, `AgentsSessionRunRecordInto`).
- The record is the file `event-track.thread` in the session's folder, one line `<channel>:<ts>`, keyed by the session a run belongs to: its own `session-id` where it starts one, the joined session's where it joins. The first record stands and every later post is a reply there.
- A session's own folder holds the thread; a run's folder holds none and the run's record names its session. A run of an older release carries its thread in its record alone (`agent-log-thread`), read from there where nothing else names one. Nothing writes `event-track` any more, and a store still holding one is read as it is.

## sh-lib/event-track/AgentsEventTrackFeedPlan.awk

- A unit is one line with its `> ` body lines. A TOOL line and the message events of the same call next to it (MSG-OUT, HANDBACK, WAIT-RESULT, DISMISSED, ASK, ANSWER, SPAWN) are one unit, so one call is never cut between two posts.
- No kind of line ends a post: errors, refusals and session events included. Every unit joins the open post, whoever it regards and whatever it says; the post's blocks say that.
- Only the run's own window ends a post: 7 seconds after the open post's first line, fixed in code in `AgentsEventTrackFeedRun`, or `ETF_ALL=1`, the post the run makes as it ends.

## sh-lib/event-track/AgentsTools.EventTrackFeed.include

- One thread per coworking session, one feed and one poster per participant. Each participant has its own buffer and poster, which posts that participant's lines and no other's into the session's thread (its one record: `AgentsTools.EventTrackThread.include`). So the rules hold per poster: one open post, the order of its own lines kept, none lost or delayed by another participant's. Two posters never share a post.
- Each operation is one line by its own template (`sh-lib/templates/event-track.post.format.md`), never a raw line and never a code block.
- The feed is `<its own session folder>/feed`, written only while that participant's feed is switched on (`feed.open` in the same folder, `AgentsEventTrackFeedOpen`, from the spawn proxy). Its writers: every transcript event and tool line (`AgentsTranscriptFeed`), a native spawn's stream writer, and a universal-harness session's kept context (`AgentsHarnessContextFeed`). Every writer appends through `AgentsEventTrackFeedAppend`.
- The feed is a buffer, never a log: the poster takes it whole (renamed to `feed.posting`, so the next write starts a new feed) and removes it once every line is read into the poster. On disk the feed holds only lines not yet posted.
- The lines collect into one open post in the order they happened, whoever they regard; the post's own blocks say that. The open post goes on whichever comes first: 7 seconds after its first line, even when nothing follows (the poster never sleeps past that moment), or the size limit, where the post op cuts it between boxes into posts of at most 50 blocks, a box's children counted too, Slack's limit for a message.
- No line ends a post early, an error, a refusal or a session event included: Slack takes about one post a second to a channel and every session posts into one, so they all wait for their window.
- The window collects one participant's lines. What paces, orders and collects the posts of a channel is the channel's outbox (`AgentsTools.EventTrackSend.include`), which every post goes through once, so two posters of one session never send at once.

## sh-lib/event-track/AgentsTools.EventTrackSend.include

- Every tooling post into a coworking session's event-track thread is queued here and the outbox is drained afterwards, whatever asked for it: a start post, an end post, a refusal, a grant, a denial, a notice, a handback, the housekeeping report, the feed's collected lines and the activity lines of a batch. The sender is the bot, and the member a post is about is in its text and its boxes. This file joins and orders records; it never renders one.
- Why: Slack rate-limits a channel to about one message a second, and the tracking posts come in bursts from processes that know nothing of one another. Posting each the moment it is ready sends a burst as a burst, and a later post can overtake an earlier one. The outbox gives all of them one collection and one pacing.
- The outbox is `$MMDAPP/.local/agents/event-track-send/<channel>/<seq>/`, one directory per waiting post: `meta` (member, kind, session id, target, channel and thread, one tab-separated line), `fields` (the post's name=value fields, each ended by a NUL, empty when it has none), `lines` (what the post is about, as the caller gave it, may be empty).
- The number is given under the outbox's append lock, so posts are numbered in arrival order and every reader takes them in that order. A record is written in a scratch directory and renamed into place, so a half-written record is never seen, and a record already there is never overwritten.
- The drain runs one sender at a time under the send lock. (1) It takes the oldest record and every record after it bound for the same thread of the same channel, in arrival order, up to the group's size: the same member, kind, session and target with no fields have their lines joined into the one before; any other travels beside the lead in `also/`, and the sender renders it as itself and packs all the parts into messages up to Slack's block limit. (2) The window is waited out before the group is chosen, so what queued during the wait is collected too. It opens at the later of the last message into the channel and the lead record's own arrival, so a post that finds the channel quiet waits its own 7 s and collects the burst it leads. A feed post is exempt: its poster already collected its lines over their own window, and two participants' feed lines never share a post. (3) The sender renders and posts the record, cutting it at Slack's own limits when too long, and paces each of those posts the same way.

## sh-lib/slack/AgentsBlockKitValidate.py

The Block Kit validator for `--slack-send-message`. It reads the final blocks array on stdin, already confirmed syntactically valid JSON and array-shaped by the caller, and prints one line per problem, each naming the path it sits at. It prints nothing and exits 0 when the payload is clean. It exits non-zero when the walk itself could not complete, so a crash cannot read as a pass. The caller treats a non-zero exit and any stdout content alike as a rejection.

- **It walks the whole payload,** not the top level alone: Slack rejects an empty text string and a childless elements array wherever they sit, and a top-level check reports clean on exactly the payloads that come back `invalid_blocks`.
- **It does not promise that a Slack rejection is impossible.** The empty-node rule is in none of Slack's published Block Kit pages, so the rule set is open by construction. Every rejection class met so far is caught; a class nobody has met yet is not.
- **Known uncaught,** all documented by Slack and none of them a per-node property this walk can see: the 50-block cap per message, the 150-character header maximum, the per-type required fields of blocks a caller supplies verbatim, and any value Slack resolves rather than shapes.
- **A table's three documented maxima are checked,** unlike the 50-block cap: a row count and a cell count are properties of the node, and the character budget is a sum over the array this walk already holds.

## sh-lib/slack/AgentsSlackBlocksBuild.awk

Converts markdown-ish plain text (stdin) to a Slack Block Kit JSON array (stdout), for `--slack-send-message --format markdown`. It is a deliberately small, restricted syntax, not a general markdown parser. The `--slack-send-message` section of `Help.DistroAgentsTools.help.md` holds the user-facing rules and a worked example.

- **Recognised per line:** `# text` is a `header` block (plain_text). `## text` and deeper is a bold paragraph line, since Slack's `header` block has no H2 or H3 and a raw `##` prefix would otherwise show. `- text` is a top-level bullet, `  - text` an indent-1 bullet (exactly 2 leading spaces) and `    - text` an indent-2 bullet (exactly 4); 6 or more leading spaces is no bullet and falls through to a paragraph. Three backticks toggle a fenced code block, whose language tag is discarded and whose lines are taken verbatim into one `rich_text_preformatted` block on close; a blank line inside a fence is content. A pipe row is a table row only once a `|---|---|` delimiter line arrives under it, which is the recogniser: without one the pipe lines stay paragraph text. A blank line ends the current run, and anything else is a paragraph line.
- **Recognised inline,** never inside a `# ` header line, whose `plain_text` has no style support: a backslash escape over the ASCII punctuation set, taken ahead of every branch below; a backtick code span, verbatim and never re-scanned; a `<!date^...>` token, as a real `date` element (`AgentsSlackDate.awk`), consumed in one step and left as text in a code span or fence; `@name` as a real mention where the name resolves, and `<@Uxxxx>` or `<@Wxxxx>` as a mention carried through verbatim with no lookup; `[text](url)` as a `link` element, consumed in one step so the url's own `_` and `*` never open a delimiter run; a bare `http://` or `https://` URL as a `link`, scanned to the next space or tab and trimmed of trailing punctuation, the URL check first so `https://user@host/path` stays one link; a bare `local@domain` as a bold `text` element, since rich_text has no colour field, with a `mailto:` span left unchanged; `*x*` and `_x_` as italic, `**x**` and `__x__` as bold.
- **Emphasis is CommonMark, not an invented subset.** Delimiter runs and the left and right flanking predicates (`processEmphasis`) follow CommonMark's emphasis section: one delimiter is italic, two is bold, and both `*` and `_` carry both meanings. `_` takes the stricter open and close predicates, so an intra-word run such as `some_var_name` stays literal by the spec and not by a guard. The spec wins over any example: `*x*` is italic and `__x__` is bold. It was verified differentially against pandoc's CommonMark reader.
- **The one departure:** `isPunctCh` drops backtick, apostrophe and double quote from the ASCII punctuation set, so a delimiter beside one of them gains no flanking boundary, and an underscore pair inside double quotes stays literal where the spec would emphasise it. It is deliberate and must not be fixed back as an oversight.
- **Unmatched delimiters** and a pair with nothing between (`****`) are never consumed and pass through as literal text. Slack's rich_text cannot nest emphasis, so nested emphasis flattens into one combined style set. The input grammar and the output are different things and neither constrains the other.
- **A malformed link** stays literal text and never fails the send, like an unresolvable mention: a missing `]`, a `]` with no `(` behind it, a missing `)`, an empty label or an empty url. Whitespace in the url is CommonMark's rule for a bare destination, and it keeps prose such as `the array [1](see below)` out of a link.

## sh-lib/slack/AgentsSlackConversationCounterparty.awk

Reads one single-line Slack `conversations.info` JSON response on stdin, under `LC_ALL=C`, and prints the conversation's own counterparty, the `channel.user` field of a DM, and nothing else: one line for a DM, none for anything with no single counterparty (a channel, an mpim).

- **It parses and never pattern-matches.** A BRE `.*` is greedy, so reading the counterparty with `sed -n 's/.*"user":"\([UW][^"]*\)".*/\1/p'` captures the last `"user"` of the payload. A DM response carries several (`channel.user`, `channel.latest.user`, `channel.latest.bot_profile.user_id`), so that reads the most recent speaker or a bot profile, and it can pass a check by coincidence when the newest message happens to come from the expected party.
- **No cleverer regex.** `sed` has no non-greedy quantifier in BRE, and the GNU-only constructs that fake one (`\|` alternation, PCRE `.*?`) are what this family forbids for Darwin, FreeBSD and Linux parity. The payload is parsed structurally by full key path, so `channel.user` is the only match and the other paths are ignored by construction. Do not simplify it back into a one-liner.
- **Full-path equality only,** never a substring or prefix test. Fields are recorded in the node hook and judged in `END`, since Slack's field order is not something to depend on: `is_im` may arrive after `user`.
- **Could-not-parse is distinct from parsed fine with no counterparty.** Every real response carries an `ok` key and a channel object, so reaching `END` with neither means a truncated body, an HTML error page or an empty read, and that must not read as a channel with no single counterparty.
- **Positive tests on presence:** a DM says so with `is_im:true` and carries the party in `channel.user`. A conversation missing either prints nothing, never a guess from elsewhere in the payload.

## sh-lib/slack/AgentsSlackDate.awk

Slack's date format, the one implementation for every date or time the tooling writes into text it sends to Slack: `<!date^<epoch seconds>^<token string>|<fallback text>>`. Slack shows it in the timezone of each reader's own device, and a client that cannot render it shows the fallback, the same moment as UTC text. It is a control sequence: it works only unescaped, outside a code span or block, and in mrkdwn text. In a rich_text block the same moment is a `date` element, which `AgentsSlackBlocksBuild.awk` makes from this token. Run under `LC_ALL=C`.

- **A library first.** Every function is prefixed `sld`, so it loads beside another program (`awk -f AgentsSlackDate.awk -f AgentsEventTrackPostFill.awk`) without a name clash, and its own rules run only in standalone mode. `sldStandalone=token` reads `<moment><TAB><style>` a line and prints each token; a moment or style it cannot read prints nothing and exits 1, never a plausible wrong date. `sldStandalone=fallback` reads a text and prints it with every date token as its fallback text. The shell wrapper is `AgentsToolsSlackDateToken` (`AgentsTools.SlackDate.include`).
- **A moment** is epoch seconds (a Slack ts loses its fraction), or a date-time as this tree writes one: `YYYY-MM-DDTHH:MM:SSZ`, `YYYY-MM-DD HH:MM +HHMM`, a truncation of either (a bare date is 00:00:00), with an offset of `Z`, `+-HH:MM` or `+-HHMM`, none reading as UTC; or the name form `YYYYMMDDTHHMM[SS]Z`. Integer arithmetic only, with the rule and the reason of `LocalIsoToEpoch.awk` and `LocalEpochToIsoDate.awk`: no `date(1)`, no `strftime`, no `$TZ`.
- **Styles** keep what their site showed before it was a token: `time-secs` is `{time_secs}` (fallback `06:02:30 UTC`); `time` is `{time}` (`06:02 UTC`); `date-time` is `{date_num} {time}` (`2026-10-09 05:10 UTC`); `date-time-secs` is `{date_num} {time_secs}` (`2026-10-09 05:10:42 UTC`); `date` is `{date_num}` (`2026-10-09 UTC`). A range is two tokens with the site's own separator between them. No label follows a token: the reader sees local time, and the fallback says UTC itself.

## sh-lib/slack/AgentsSlackHistoryThreadTargets.awk

Reads one raw Slack `conversations.history` JSON response on stdin and prints one `<channel>:<parent-ts>` target per parent message whose thread activity is worth a follow-up `conversations.replies` read.

- **Selection.** A parent message with `reply_count > 0` is emitted when either holds. Fresh: with `-v oldest=<ts>`, its `latest_reply` is newer than that (with `oldest` empty, every thread-having parent counts as fresh). Vane hit: with `-v vaneId=<user-or-bot-id>`, the parent was posted by that id, or the id is in the parent's `reply_users`, or the parent's text holds a literal `<@vaneId>` mention. A vane hit bypasses the freshness gate only where the parent carries no `latest_reply` to judge it by: a thread whose latest reply is known to be no newer than `oldest` holds nothing a cut-off read could show, and expanding it costs one `conversations.replies` read (limit 999) whose every message the caller's trim then drops.
- **`-v stale=1`** also prints each skipped vane-hit thread as `stale <channel>:<parent-ts>`, so a caller counts it as assessed, not unread. Without it nothing is printed for them. **`-v latest=1`** appends ` <latest_reply>` to each printed target whose parent states one, so a caller can rank threads by recency before reading any.
- **Reach.** This is a best-effort widening of the watched-channel sweep, not a global mention search: it sees only parent messages present in the current history page. Older thread parents outside that page stay undiscoverable without a search-capable token; workspace-wide tagged-anywhere coverage needs a user token with `search:read`.
- **Multi-document input.** A fan-out read (`AgentsToolsSlackCheck`'s two-DM merge, `--raw` mode) concatenates two `conversations.history` responses on stdin, each preceded by a `## dm=<id> identity=<name> ...` marker line already present in that data. Every per-message array is scoped to the current document and reset at each marker (`flushDoc`, `resetDoc`), so a second document's message index 0 never overwrites the first's. A single-document input carries no marker and stays one implicit document.
- **The marker rule matches more than one line per document, on purpose.** The `--raw` fan-out carries four `## dm=` lines for a two-leg read: a provenance summary line per leg (`status=ok`) before any blob content, then an inline marker before each leg's own raw JSON. The extra, earlier matches are harmless: `flushDoc`'s `linesSeen` guard makes closing a not-yet-started document a no-op. The rule is matched before the catch-all parse rule, as `commsCutoffTrimAwkProgram` orders its heading rule, so a marker closes the previous document and then lands in the new one.
- **Could-not-parse is distinct from parsed fine with nothing to report.** Every real response carries an `ok` key, so reaching the end of a document with no `ok` and `msgCount == 0` means the input was not the JSON this script parses (a truncated body, an HTML error page, an empty read), which must not propagate as a confident no open threads. `msgCount == 0` is required beside it: a response whose messages array came through did parse, and a missing `ok` there is a Slack-side shape change to notice separately, not a parse failure to abort on.

## sh-lib/event-track/AgentsTools.InternOpEventTrackPost.include

- The op posts in a coworking session's event-track thread, which every participant posts into, and nowhere else: never a post in a session thread, where what a participant must be told is a message addressed to it (`sh-lib/templates/tooling-note.post.format.md`, `# Session`). `--session-id` names the run a post is about, the participant's own id; which thread it goes to is the caller's (`AgentsTools.EventTrackThread.include`). The renderer and the sender are `AgentsTools.EventTrackPost.include`, functions only; a caller of those loads that file, never this one.
- The text is the tooling template `sh-lib/templates/event-track.post.format.md`, read from this package's own sh-lib, so the template and the code that fills it are the same version. `AgentsEventTrackPostFill.awk` fills its slots: blocks, each a subject then its lines, every line given becoming one operation's line by its own template, never posted as it came and never as a code block.
- A post goes as Slack blocks, each block one box (a `container` block: a title, a subtitle with the time of its first line, its lines, its secondary details small and grey), with a short text beside them for a notification. The limits are Slack's, fixed in code: 3000 characters to a section, 10 children to a box, 50 blocks to a post with a box's children counted too; what is beyond goes in the next post. A post whose blocks Slack refuses goes once more as plain text, each block under its header line, in posts of at most 8192 characters, with a warning, so nothing is lost.
- A post is made once and never edited: what is learned later is a new post, a reply in the thread. Nothing of the member send's addressing runs: no addressee, no author line, no conversation lookup.
- When it goes is not this op's to decide: every post is queued in the outbox of its channel and drained from there with everything else bound for that channel (`AgentsTools.EventTrackSend.include`). A start post, a refusal, a grant, a notice and the feed's collected lines all wait in that one queue; none jumps it. So nothing here posts directly: the sender `AgentsEventTrackPostSend` is called by the drain, never by a caller, and waits and notes the same window around each of its own parts. The member a post is about, and the bot identity it goes under, are those of the template and the send log.
- A thread post is queued in the comms outbox and the call returns. A session's first post must be waited for, because its caller records that ts as the session's thread (`AgentsToolsEventTrackThreadPost`); one not waited for leaves the session with none, and every later post opens another thread. `MDAT_EVENT_TRACK_POST_NOWAIT` spares the wait for a root post only where it opens no session's thread.

## sh-lib/slack/AgentsSlackMessageSelect.awk

Reads one raw Slack `conversations.replies` (or `conversations.history`) JSON response on stdin and prints the same response narrowed to exactly one message: the element whose own `ts` equals `-v wantTs=<ts>`, byte-verbatim, re-wrapped as `{"ok":true,"messages":[<that message object>]}`. `LC_ALL=C` is required, as for the engine: every offset is a byte offset.

- **Why it exists.** `conversations.history` returns no thread replies: asked for a reply's own ts it answers `{"ok":true,"messages":[],...}`, success with an empty array, which a caller reads as no reply yet instead of the wrong endpoint for the question. `conversations.replies` answers for a parent ts, a reply ts and a plain non-threaded ts alike, so it can see everything it is asked about. It returns the surrounding thread, not one message, so a single-message read has to pick its own message back out of the thread, which is this file's whole job. Without it, moving the read onto the right endpoint would change the operation's contract from one message to a thread.
- **Three outcomes, distinguishable by exit status and never by an empty stdout.** rc 0 read-and-found: the requested ts is present and its message object is printed. rc 1 read-but-absent: the response parsed but no element carries the requested ts. That is a could-not-read, never no messages, since a caller must not conclude nothing is there from a call that could not have seen the thing it asked about. rc 2 could-not-parse or `ok:false`: the input was not a usable API response (a truncated body, an error page, an empty read) or Slack itself refused. It stays distinct from rc 1, so the read worked and the message is not there never reads as the read did not work.
- **Selection is an exact ts match,** tested positively on the presence of a matching element, never as a negation against an empty array. Both sides are forced to string comparison (the `x ""` concatenations), because a ts such as `1786361564.517149` is a strnum to awk and a numeric comparison would equate two distinct ts values that differ only past the float's precision.
- **The output envelope.** The message object is reproduced exactly as Slack sent it, every field, reaction, block and attachment untouched, since it is a raw substring of the response and not a re-serialised copy. The envelope around it is synthesised and carries only `ok` and `messages`: the response's own `has_more` and `response_metadata` describe the thread's pagination, and would describe something the output no longer contains beside a single selected message.
- **The walk is the package's one JSON engine** (`sh-lib/harness/AgentsHarnessJsonField.awk`), loaded with this file and handing every node to `jfNodeHook`. It holds the body as a chunk table and copies whole runs, so one body costs one pass. Walking one whole-body string by index is quadratic on BWK awk, where every `substr()` costs the whole string's length, and must not return.

## sh-lib/slack/AgentsSlackMessagesFormat.awk

Parses one single-line Slack `conversations.history` or `conversations.replies` JSON response (stdin, `LC_ALL=C`) and prints one clean `ts | user | text` line per message. It lives in this package because it is Slack and `DistroAgentsTools` specific, and only understands the flat `messages[]` array shape Slack's own API returns. Consumers: the two `AgentsToolsSlackCheck` reads in `AgentsTools.CommsSlack.include` (the per-DM fan-out leg and the single-conversation path), the escalation-thread read in `sh-lib/questions/AgentsTools.Escalation.include`, and the Wait thread probe in `sh-lib/wait/AgentsTools.MemberWait.include`. `--intern-op-sweep-input-scan` never invokes it: that operation feeds `AgentsSessionContextCommsItems.awk`.

- **Annotations go on the head line, before the text.** A message's `reactions` array and its `reply_count` and `latest_reply` fields sit directly on the message object in both APIs. When present they appear as `[reactions: NAME xCOUNT (USERS)]`, one bracket per distinct reaction, and `[thread: N replies, latest at TS]`. They stand before the text, not after, because message text can carry an embedded newline: appended, the annotation would strand itself on a trailing physical line, where the fan-out tagger reads it as a continuation. The thread annotation names no author, since `conversations.history` has no field naming the latest reply's author and `reply_users` is not parsed.
- **Further annotations:** `[file: <id> <name> (<size> bytes, <type>)]` for each of a message's `files[]`, so a reader and the comms cache know it carried one (the id is what `--slack-file-info` takes); `[quoted: slack:<channel>:<ts>] <text>` for each of its `attachments[]`, a shared or quoted message, so a reader sees what a follow-up question is about; `[sender: X]` from `chat.postMessage`'s `metadata.event_payload.sender`, present only when the sender asked for it and the read asked `include_all_metadata` back; `[author-run: ...]` for the run that wrote a tooling message and the run it was for, which lets one run of a member dismiss another run of that member and never itself; `[tracking: <kind>]` from `event_payload.tracking` on the tooling's own tracking posts, so a reader that decides whether something is input tells them by this annotation, never by their text.
- **An event-track post's body is in its blocks,** its `text` only the line a notification shows. The text leaves of its blocks, a block to a line, stand in for its text, so a read of a tooling thread carries what it says. A `tooling` send keeps its own text, whole, with the header `→ *_member_*.` that `AgentsTrackingDrop.awk` and `AgentsSessionChatImport.awk` parse.
- **No line of a text reads as a message head, and no text starts as one of the formatter's own annotations.** Message text carries embedded newlines, and every reader of this rendering knows a message by its head line, `<ts> | <user> |`. A line of text shaped like one was read as a message of its own, by whoever it named at the ts it named, so anyone who could post in a thread could put a reply there in another's name, a verdict on a permission included. Such a line is printed one space in, where no reader takes it for a head, and nothing else of the text changes. A text that itself starts as one of the annotations is printed one space in too, since a reader tells who sent a post, and what was clicked under it, by the annotation ahead of the text (`AgentsSlackThreadAnswers.awk` takes the answer of a member with no account of its own by `[sender: X]`), so that place holds the formatter's word only.

## sh-lib/slack/AgentsSlackProfileCustomFields.awk

Joins a workspace's custom profile field definitions with one account's values in them, and prints one tab-separated record per field: `<id>`, `<label>`, `<value>`, `<alt>`. Two environment variables carry raw Slack response bodies: `MDAT_CF_DEFS` (`team.profile.get`: `profile.fields` is an array of `{id,label,...}`) and `MDAT_CF_VALS` (`users.profile.get`: `profile.fields` is an object keyed by that id).

- **Read from the environment,** never with `-v`, which backslash-decodes and would corrupt an escaped body, and never from a file: the caller already holds both bodies in variables.
- **A dedicated reader.** `AgentsSlackJsonField.awk` answers one fully qualified path and cannot enumerate keys it was never told the names of. Custom field ids are workspace-defined (the same Title label is a different `Xf...` id in each workspace), so the key set is not knowable in advance and no fixed path reaches it. It is a different question from the one that file answers, not a shortcoming of it.
- **Ids are unioned,** not taken from either side alone. A definition with no value is a field the account left empty. A value whose definition is missing is a field defined after the definitions were fetched, or one this identity cannot see. Both are real states, and an emitter iterating only the values would report an empty fields object as no custom fields exist, a different and false claim.

## sh-lib/slack/AgentsSlackResolveUserMatches.py

Reads shrunk `users.list` rows from stdin, one member per line, tab-separated `id`, `name`, `display_name`, `real_name`, `email`, as the records mode of `AgentsHarnessJsonField.awk` projects them (`AgentsToolsCommsSlackResolveIds`, `sh-lib/comms/AgentsTools.CoordinatorComms.include`). The full `users.list` JSON never reaches it: it stays in the shell, shrunk before this runs.

- **A row carries the name, the real name and the e-mail,** so a reader never has to look an id up again. The id route in the shell prints the same row shape, and this one must not fall behind it.
- **Capped at `MATCH_MAX` matches in all,** across every named query together. It is a fixed bound and not a setting: one bounded, un-paginated fetch already limits the rows this sees, and this is the second, independent limit on what is returned.
- **A capped result and a total miss each end with one `SEARCH_HINT` line:** how many users this one page held, that repeating the same call changes nothing, and to narrow the term or give a known id instead.

## sh-lib/event-track/AgentsEventTrackPostFill.awk

- The file renders one tracking post from the template `sh-lib/templates/event-track.post.format.md` (`AgentsTools.InternOpEventTrackPost.include`), as its `# Contract` says: blocks, each a subject then its lines; every operation one line by its own template, from its parsed fields only, so no line given is posted as it came and nothing is a code block. A post is written as Slack blocks, each block one box (a `container` block: a title, a subtitle with the time of its first line, its lines in sections, its context lines small and grey) or more where it outgrows one, with the short text that goes beside them, and once more as plain text, each block under its header line, for a Slack that refuses the blocks.
- Load order: after the transcript formatter (redaction and tool names), the Slack date helper (every time a post shows: a subtitle's date, a plain-text header's span, a date token a field gives) and the shared template filler (slots and groups): `LC_ALL=C awk -f AgentsSessionTranscriptFormat.awk -f AgentsSlackDate.awk -f AgentsToolingTemplateFill.awk -f AgentsEventTrackPostFill.awk <template> <lines>`.
- Slack's limits are fixed here, counted in characters as Slack counts: a section's text is at most 3000, a box has at most 10 children, a post at most 50 blocks with every box's children counted too, and a plain-text post at most 8192, a message's `text`.
- Exit 3: the template has no block for the kind. Run with `LC_ALL=C`: lengths are bytes, and `charLength()` counts the UTF-8 characters.

## sh-lib/slack/AgentsSlackSearchMatches.awk

Parses one `search.messages` JSON response (stdin, `LC_ALL=C`) and reports that page's matches. It is the reader `--slack-search-messages` uses, and the only thing in the package that understands search's own `messages.matches[]` envelope.

- **A separate reader,** because neither existing one fits. `AgentsSlackMessagesFormat.awk` is anchored on `messages.<idx>.`, the flat array `conversations.history` and `conversations.replies` return, while `search.messages` nests its array one level deeper at `messages.matches.<idx>.`. Re-anchoring it would make one file serve two response shapes Slack does not promise to keep alike. `AgentsSlackJsonField.awk` reads one fully qualified scalar path by equality and cannot enumerate an array of unknown length; driving it from a shell loop would mean one process and one full re-parse of a hundred-match payload per field per match.
- **The parent thread ts is not a top-level field on a match,** and recovering it is what this reader exists for. A match object carries no `thread_ts` of its own. It appears only inside the match's `permalink`, as a query parameter: `https://<team>.slack.com/archives/C.../p1786394209731199?thread_ts=1786394109.813549&cid=C...`. The JSON is walked structurally by the engine, the permalink arrives as a decoded scalar, and only then is its query string split on `?`, `&` and `=` and each pair's name compared by equality, never a search for `thread_ts=` anywhere in the URL, so a future `parent_thread_ts` parameter is never mistaken for it. Nothing reaches into the raw JSON body with a pattern: a greedy BRE reading the last `thread_ts` in the payload is the bug class `AgentsSlackJsonField.awk` documents, and every one of a hundred matches carries a `thread_ts`-bearing permalink. A match whose parent ts equals its own ts is the thread's parent, not a reply, told apart by that positive comparison, never by assuming a `thread_ts`-bearing permalink means reply.
- **Exit status** is the answer to the caller's question, never Slack's own `ok` flag restated. rc 0: parsed, and at least one match survived the cutoff. rc 3: parsed fine and no match survived. That is a real, positive answer, this page holds nothing in range, and it is deliberately not rc 0, so a caller cannot read absence as presence by ignoring status; `mode=meta` returns it identically. rc 1: the input is not a parseable `search.messages` response, or Slack answered `ok:false`, so nothing is known about presence or absence.

## sh-lib/slack/AgentsSlackThreadAnswers.awk

Reads one `AgentsSlackMessagesFormat.awk` rendering of one thread and prints only what answers the message named by `-v rootTs=<ts>`. That message itself is dropped, and so is anything older: an answer to a question is always after the question.

- **Why the wait cannot be correct without it.** A wait compares a rendering against a baseline, and the question-and-answer caller starts from an empty baseline so that an answer arriving while the send is still in flight counts as an arrival, not as scenery. A rendering that carries the question itself is never empty, so that wait returned `RECEIVED` on its own question, on its first poll, every time. Rendering the answers only makes an empty baseline mean what it says, nobody has answered yet, with no baseline race traded against it.
- **A reaction on the question is an answer,** and often the fastest. The reaction annotations the formatter puts on that message are kept while its text is dropped, only those an addressee made, the same rule a reply is held to. Its thread annotation is not kept: a reply is already printed as its own line, and `reply_count` would report that one arrival a second time.
- **The rooted message must be present in the input.** Absent, this exits 1 rather than printing nothing, because nothing printed reads as nobody has answered yet, which cannot be claimed from a rendering not known to be that message's thread at all. In conversation mode `rootTs` is a floor, often now, never a message the thread must carry, and the read has already succeeded.
- **ts comparison** is seconds as a number and microseconds as a fixed-width string, never a float: near 1.8e9 a double cannot separate two ts a microsecond apart. The same rule and reason as `AgentsToolsSlackTsNewerThan` in `AgentsTools.CommsSlack.include`.
- **A numbered question** (`-v tag=Q<n>`, the number its post carries): a reply starting with this question's number answers it, and the number is dropped from what is printed so the reply reads as it would with none. In a thread that has held this question alone, every other reply is printed whole, one starting with another number too. With no tag, nothing here changes.
- **A thread several questions share** (`-v threadCount=<questions it has held>`, `-v others="<ts>/<state> ..."` from `AgentsToolsAskThreadOthers`): once it has held more than one, a reply starting with another question's number is not printed. A reply with no number answers this question only where no other stood open in the thread when it came. Where several did, no question takes it, and for a reader that asks (`-v whichMark=1`) its head is printed once as `AMBIGUOUS-REPLY `, so its author is asked which one it answers. A reaction answers the message it is on, as ever. Held, not open: a late reply numbered for an answered question never answers the one still open.

## sh-lib/slack/AgentsSlackThreadAnswersSince.awk

Reads the answers `AgentsSlackThreadAnswers.awk` printed for one question and keeps the reaction lines and only the replies written after `-v sinceTs=<ts>`: a reply whose head `<ts> | <user> | <text>` is at or before that ts is dropped whole, and a later one is kept whole.

- **Every line is judged by the reply it belongs to,** never by what the line itself starts with. A reply is its head and every line under it up to the next head: its own ts says whether it is kept, and its lines go with it, `# ` and `reaction on the question: ` lines too, since a person writes such lines. Only the lines ahead of the first reply are the question's own reactions, and they are kept as they are.
- **Why.** A proposal (`ProposeApprove`) is answered on its root alone. Its root is read as the question, so the clicks counted are those under the root and never those under the proposal reply, which the human-owner may react on without giving a verdict. The replies that count are the ones after the live proposal reply: what was written before it was already given back to the asker, and the proposal was changed from it.
- **ts comparison** is seconds as a number and microseconds as a fixed-width string, never a float, the rule of `AgentsSlackThreadAnswers.awk` for the same reason.

## sh-lib/slack/AgentsTools.CommsSlack.include

Every piece of non-member Slack code of this tool family lives in this file: the shared helpers, the in-context helper `AgentsToolsSlackCheck` (one conversation or thread read, with no operation of its own, section 1), and the two operations that reach api.slack.com on the team's behalf rather than on one member's. The member stubs, a member's own surface, keep their own arms in the dispatcher and source this file.

- **A library.** Sourcing it defines its functions and runs nothing, and its two operations run through `AgentsToolsCommsSlackRun`. An include may source it at its own top and get every helper defined with nothing dispatched; sourcing it more than once is harmless. A name that is not one of its operations is reported by `AgentsToolsCommsSlackRun`, never swallowed. It is sourced lazily via the standard `$MDLT_ORIGIN` path and has no `--help` entry: internal plumbing. Every channel alias resolves through the one alias-to-channel-setting map, so no channel-setting literal stands in this file.
- **Both read endpoints page backwards,** but only one is paged here. `conversations.history` pages backwards: page 1 is the newest `limit` messages, its body is ordered newest-first, and the cursor walks into older material, so a backwards bound is meaningful. `conversations.replies` also pages backwards, with page 1 carrying the newest replies, but its body is ordered oldest-first and it repeats the thread parent at the head of every page. Walked with `limit=1` over a 3-message thread, page 1 is parent plus newest reply, page 2 parent plus middle reply, then `has_more:false`: every reply appears exactly once across the pages, and the parent is the single duplicate. Paging it correctly would mean dropping the repeated parent from pages 2 to N, which edits a `messages` array inside a raw body, JSON surgery this family avoids. So a thread is read in one call at the ceiling (999). Because the endpoint pages backwards, that call returns the parent plus the newest 999 replies, the end a sweep needs, never an old prefix. If Slack still reports `has_more` the read fails, rather than passing a partial thread off as whole. `ENV_MAGIC_SWEEP_SLACK_THREAD_TRUNCATE_OK=true` downgrades that to a loud note keeping the newest 999, for an operator who would otherwise have a thread go partial on every pass with no way to clear it. It is opt-in, because the default must not decide for a reader that the tail is enough.
- **Return codes of the paged read.** rc 0: the conversation was read to its end. rc 1: it was not, and nothing partial is passed off as complete. A page that failed, a cursor that could not be read, a thread longer than one high-limit call and a conversation unfinished at the page cap are all hard failures, because a short answer must never mean the reader stopped looking.
- **A bound stops paging once the window is covered,** otherwise paging to the true end re-reads every watched channel from its first message on every pass, since the sweep deliberately sends no Slack `oldest=`. It applies to paging only: the straddling page is kept whole, so a parent below the bound is still discovered. It is reachable only for `conversations.history`, whose formatted page really starts at its own oldest message. An unreadable page ts is not treated as covered: paging continues and the page cap stays the backstop.
- **A read of ours never outlives its reader and never runs unbounded.** `AgentsToolsSlackReadBounded` starts the read in the background, watches it, and ends it when its own caller has gone (the parent changed, so the run that asked is dead) or the wall-clock bound passed. Both were live defects: a `--slack-read` ran 32 minutes at 97% CPU on a long thread after its parent had gone. rc 0: the read finished inside its bound, its bytes in the output file and its stderr in the error file, both named by the caller. rc 1: it was ended, and why, in one line on this shell's stderr, never a quiet empty result. The error file is a file of its own, because a caller whose own stderr is that same file would otherwise have the file copied onto itself, which grows without end; the caller makes both files with `mktemp` and the function only writes to them. `$PPID` is the parent as bash recorded it at start, and a subshell inherits it, so the read would never see it change: `ps` reads the real parent now.
- **Two askers are their own,** so the parent tests stand down for them and the wall-clock bound still applies. The detached communications reader (`--intern-session-comms --run`, `AgentsTools.InternSessionComms.include`) is started disowned, so its parent is 1 by design once the shell that started it has gone, and no run waits on its answer but itself. A control thread's own worker (`--death`, `--request`, `--release`, `AgentsTools.InternSessionControl.include`) is a disowned subshell that execs the tool, asks as a process with no parent at all, and posts and reads for the session that thread belongs to; its mark is set where those three modes are parsed. Any other shell whose parent is already 1 was started by one that has gone, and that is the incident the guard exists for.
- **The side of a Slack call** is which organisation it reaches, as every outside system reads it (`AgentsTools.CommsSide.include`): ours, unless the call is a `--client-*` operation, or has a `client:` address, of a client-* member. The refusing line for an address on the side it does not work on is printed with rc 3. The team's own named conversations, the two session addresses, a team member's name and the session thread are our own organisation's, and only a client-* member has a `client:` address.
- **Tokens.** `AgentsToolsResolveSlackBotToken` gives the member's own `SLACK_BOT_TOKEN` when it has one, the shared team token when it does not, by the side of the call: a client-* member's own token is the other organisation's, read on the client side only, and the team's token never stands in for it. The line a member resolved to is kept in memory, one slot by member, so a process that makes many Slack calls reads the config once; a miss resolves and keeps what it got, and a resolution that found nothing is not kept, so a token set later is found. The workspace domain for the `X-Request-Detail` header is a two-tier fallback of the same shape; a scan that makes many calls for one member resolves it once and declares `AgentsToolsSlackDomainCacheFor` and `AgentsToolsSlackDomainCacheValue` local, so every call under it reads that answer. The domain for one named config scope comes from a token that scope holds itself and no other scope's, since the value is persisted into the scope: either token kind answers, as `auth.test` returns the same `url`, and the user token is tried first. The team bot's own account id is kept a day in `slack/.user-id-magic-team.txt` as `<epoch> <U-id>`, so a wait that reads it starts no request of its own.
- **Rate limits and retries.** Slack answers a rate limit with HTTP 429, error `ratelimited` and a `Retry-After` in seconds; it is waited out as asked, with a stated line, never failed at once. A transport failure is retried after 3 s, then 10 s, three attempts in all: a connection never made (curl 6, 7) for any method, since nothing reached Slack; a timeout or dropped connection (curl 28, 35, 52, 56) only for a read, since a post or an edit may have landed.

## sh-lib/slack/AgentsTools.CommsSlackPresentation.include

The rows a Slack send shows a reader: a member's presentation, the alias it is shown by, who is unreachable, and the resent marks. Split from `AgentsTools.InternOpCommsSlackSend.include`, whose operation body was over the size gate with them inside it.

- **A member's presentation row** comes from one `team-members-names` registry and nothing else: no member file, no config, no check that the registry is current. Its mark and alias are those of the workspace the member is set up in, so a member invited here and set up only in another workspace on this machine is read from that workspace's registry. A member with no row in either, or no registry at all, has no presentation. The registry holds a name's spaces as underscores, turned back for the two name fields.
- **A member as our own team sees it** is a mark and an alias, neither ever empty: what the author line shows for a sender and for a member addressed, in every send that is not a client's presentation to the other organisation. A member's own mark is the one shown, and only a member with no mark at all is shown with the default icon of its prefix group (`AgentsToolsTeamMemberKindIcon`). Every client-* member goes by its own member name here, since its row alias is its persona's, for the other organisation alone, and no alias may name two members. A member invited from another workspace whose alias a member here already goes by is shown by its member name, with one line on stderr. A member with no row anywhere is shown by its member name, and for a sender one line on stderr says so.
- **The alias beside the name** is `@<alias>`, and nothing where the alias is the name itself, which the line then says once. What reads the line (`memberSendHeaderLength`, `AgentsDismissalMatch.awk`) takes both forms and tells a member by its name between `*_` and `_*`, never by its alias.
- **Addressees with no live run** print as `SENT_MESSAGE_UNREACHABLE_MEMBERS`. A message addressed to a member reaches a run of that member's, and one with none reads it at its next start. Saying so where the message is sent shows the fault then, not hours later at the far end, and changes nothing about the post. Every message of every member takes this path, so the open runs of all the addressees come from one read of the spawned-sessions registry (`AgentsToolsSpawnedOpenRecordsOf`), and only the records of an addressee still open are asked to be live; only a workspace with no registry reads every record, once for all the addressees. A scan per addressee would make a post to three members cost three reads of the whole sandbox.

## sh-lib/slack/AgentsTools.InternOpCommsSlackDelete.include

`--slack-delete-message`, sourced lazily from `AgentsTools.MemberCommsSlack.include` by its own arm and only by it; it relies on being dot-sourced for `$1`, `$@` and `$MDSC_CMD`.

- **A handful is a repair; a sweep is an incident.** A loop over a text pattern deletes every message whose text matched a word, threads and all, and Slack cannot restore a deleted message (`chat.update` answers `message_not_found`). So a single call deletes at most five targets. More than five needs `--bulk-confirmed`, a deliberate second word in the command, and the count and the targets are still printed before anything is touched. A deletion is chosen from a reviewed list of ts values, never derived by a match.
- **An open ask is not deleted, and neither is an answered message.** The question of an ask that still waits is where its answer will be, and a message with replies is a conversation somebody took part in. Both are refused before `chat.delete`. The store answers the first through its own reader, and no second reader of it is made. A message's reply count is read from Slack by the one call this family reads a single message with: `conversations.replies` anchored at the message's own ts, the JSON engine printing one row per message, its ts and its reply count.
- **Both the response and the diagnostic are needed as values.** The stdout contract is `DELETE_TARGET`, `DELETE_STATE`, then the raw response, and a substitution yields one capture, so the second stream needs a real sink: one file for the whole run, made by `mktemp` and never named by `$$`, which every subshell of one shell shares. It is read back with a tested step, so nothing between the file's creation and its removal can abort under `set -e` and leave it behind.

## sh-lib/slack/AgentsTools.InternOpCommsSlackFileFetch.include

`--slack-file-fetch`, sourced lazily from `AgentsTools.MemberCommsSlack.include` by its own arm and only by it; it relies on being dot-sourced for `$1`, `$@` and `$MDSC_CMD`.

- **Through the comms cache** when the caller names the message this file came with (`--channel` and the message ts, optional and only together): the file is fetched once there (`AgentsToolsCommsCacheSlackFile`), and every later ask for it is a copy, not a fresh GET. Any cache miss falls through to the direct fetch, which is also what runs with neither given.
- **The partial download's whole life is one subshell,** so its trap is the subshell's own: it cannot replace the caller's, which a console session and the MCP server both keep, and it fires on every way out, including a failure not enumerated. Every check below therefore states only what went wrong; none of them removes the file itself, and after the `mv` nothing is left at that path to remove.
- **Fetch mode writes the bytes to `--fetch-to` and nothing to stdout,** so the merged stream is the diagnostic entire, re-emitted and read below for the content type the server sent. It is cleared first: a claiming operation inside a command substitution chains this trap and re-runs it early.
- **Every step states its own failure** rather than leaning on `set -e`: bash 3.2 suppresses errexit inside a subshell whose status is tested, so an unchecked step would be skipped in silence. Digits are enumerated, never a bracket range.

## sh-lib/undo/AgentsTools.OpUndoPlan.include

- `--undo-plan <record-id> [--session-id <id>]` is read-only. It says what the inverse would take, or `not ready` and why the operands have moved since the act. A change of several parts is ready where any of them can be taken, and names each part that cannot.
- Its step lines are `  step <tool> <operation> <argument>`, and a part of a change of many carries its own key after them: `  step <tool> <operation> <argument>  [part <n>.<n>]`.

## sh-lib/undo/AgentsTools.OpUndoRecord.include

- `--undo-record` keeps the inverse of one act, and holds the acting run's sandbox material until the owner answers. `--change <record-id>` appends the act to a change already open as its next part, so one logical change carries one record, one hold line and one prompt whatever its part count.
- It prints `RECORDED <record-id> <state>`, and `PART <record-id> <n>` where a part was appended; rc 1 where the kind is not on the list, or the change names no open record of this workspace.

## sh-lib/undo/AgentsTools.OpUndoSettle.include

- An epic's judgement lands on a change: each part it names carries `settled`, no ask to the human-owner is opened, and a change every part of which carries a verdict closes `settled` with its hold released. The epic item and feature id are the change's own, kept on its record by the path that lands the judgement.
- This lane is a call path, so it carries the one authority it needs in one place: magic-coordinator's, and no other member's. It prints what the settle core prints; rc 1 on the branch of the gate that refused.

## sh-lib/undo/AgentsTools.UndoHold.include

- A marker is `undo.hold` in the folder it protects, one line per open record, and a line is `<session-id>/<record-id>`. Presence alone decides nothing: a cleaner asks what its lines name, and a line naming no open record keeps the material and says which record it wanted. An empty marker holds, and names nothing.
- The file is functions only, so a cleaner, the GC and the owner's purge all load it with no other effect.

## sh-lib/undo/AgentsTools.UndoRecord.include

- A record lives in the store of the session whose identity performed the act: `<workspace>/.local/agents/sessions/<session>/undo/<record-id>/`.
- The marker `undo.hold` in the acting run's own sandbox root is written by `record` and read by every cleaner: one `<session-id>/<record-id>` line per open record, and nothing else. A record whose promise ends (run, purged, refused) takes its line out again.
- The inverse list is closed: `AgentsToolsUndoKinds` in `AgentsTools.UndoHold.include`. An act outside the list is refused when recorded and the kinds are named. An act inside it whose inverse no operation of this tree carries is recorded `refused` with why, and holds nothing: a record never promises what no tool can do.

## sh-lib/slack/AgentsTools.SlackIdentities.include

The Slack identity directory: which Slack account each member of the team is, kept as the agents subsystem's own cache. Sourced, never run. This include alone reads and writes the store and knows its format; every other part asks it.

- **The store** is `<workspace>/.local/agents/cache/slack-identities.cache`: a generation line, then one row a member, `member=user id=handle=real name=display name=workspace domain`, with `-` for a value Slack does not give and `member=-` for no account. A row always holds `=` and the generation line never does, so a reader knows a row by that and not by its line number. It moves once, on first use, from its former place in `.local`'s settings folder, which is `.local`'s and never held a cache of ours.
- **Functions.** `AgentsSlackIdentityId <member>` is the member's cached user id, nothing for none, with no lookup. `AgentsSlackIdentityMember <id> [--not-owner]` is the member a user id is, nothing for an account of no member. `AgentsSlackIdentityTeamIds` is every member's user id, one a line. `AgentsSlackIdentityOwnIdsInto <var> [--not-owner]` fills the team's own accounts, the members' ids and the tokens' own ids, each once, a space at each end and between; `--not-owner` leaves the human-owner's out. `AgentsSlackIdentityKnown <id>` is rc 0 where the id is a member's, and `AgentsSlackIdentityOwn <id>` rc 0 where it is one of the team's own accounts, a member's or a token's own. `AgentsSlackIdentityPairs` is `id=member` a line for each member with an id, and `AgentsSlackIdentityRows` the rows with the generation line left out, for a bulk reader. `AgentsToolsCommsSlackMentionUserId <member>` is the user id resolved through Slack and cached once a lock cycle. `AgentsToolsCommsSlackMentionFindByName <text>` is `<member> TAB <id>` for each member whose handle, real name or display name is the text, in any case.
- **Mentions.** A member name renders as a real Slack mention only where the member has a Slack account of its own; otherwise the plain `@alias` text stays. The id is cached in the identity directory and re-resolved once per lock cycle, never per message. Only a user id, `U` or `W`, is an account: a DM conversation id is not one, so the member degrades to plain text rather than mentioning a channel. A client-* member's only account is the other organisation's, so on our own side nothing is read or cached for it.

## sh-lib/slack/AgentsTools.SlackSenderMark.include

Who each person in a Slack response is, from the contact store. Definitions only. Applied by the one Slack call every read goes through (`AgentsTools.CommsSlack.include`, `--intern-op-slack-call`), and kept for a line-format input (`<ts> | <user> | ...`, the `[sender: ...]` mark of `AgentsWaitSenderMark.awk`).

- **Every message a person wrote carries who that person is,** from the contact store, in every Slack response as in the Wait (`AgentsWaitSenderMark.awk`, `AgentsTools.MemberWaitResult.include`). A read handed over bare account ids leaves a run to name the author by a guess. Each account the read shows is asked of the store once: a raw JSON read gains `user_record` beside each `user`, a line read the `[sender: ...]` mark. An account the store does not hold is recorded on contact from its Slack profile, and its label says so and names the next step; one whose profile cannot be read reads `do not address by name, escalate`. The human-owner and the team's own accounts (the mention cache) are never marked.
- **A reaction on the team's own post is a learning signal.** A positive or negative reaction by a person of the standing the learning flag asks, with learning on tier-client and above, with it off tier-owner and the human-owner, marks the session that posted the message (its learn record, `AgentsSessionLearnAdd`, one line a reaction, never twice), so the retro analyses that session (`AgentsToolsScheduleLearning`). It is read from any Slack response that carries reactions, and the session comes from the send log by the ts. A team member's own reaction is never one, since the retro learns from the people the team works for.
- **The runtime signal** is inline and holds whatever the learning flag: a reaction by a proper participant that is negative (a correction), accepted (an OK, as a short reply: the message landed) or of no known class (the run reads it and decides) tells the posting run on its floor at once. Neutral ones reach nobody. A proper participant is a contact of tier-client or above (team, project or product), the human-owner, magic-coordinator, a team member taking part in the posting session, or an addressee of the message. Once a reaction, never twice.
- **A reaction on the question of an open ask is its answer,** never a reaction of no class: the pending record whose question-ts is this post names the ask, and a number emoji names the option. The run is told to take the verdict now, with the one call that reads the click; until it does, the ask stands open and nothing it gates moves.
- **The marks of a session** live in its own folder. The store answers every path into it (`AgentsSessionFolderInto`), so no part of the path is built here, and the builder fills a variable by `printf -v` with no process. `AgentsSlackLearnMarked` answers whether a session carries a learning signal, since Slack owns the mark and no other part builds its path.

## sh-lib/supervise/AgentsSuperviseOwnerOwed.awk

- The reading prints `owner-owed <ws> <conversation>:<ts> age=<n>m <first words>` for each of the owner's messages that no message of another account follows in its own thread. A message's own thread is the conversation it was read in; for a message a thread folder carries, it is that thread.
- A conversation is read when it is the team channel or a direct one and nothing else: another channel, and a mentions or search partition, hold no conversation of his.
- The folder's conversation and thread come from its own `.state.txt` pulling line, `slack-conversation <target>` or `slack-thread <channel>:<thread ts>`, as the cache-to-inbox transfer reads them, or from the line of a thread folder our own post made, `slack-local-thread <channel>:<thread ts>`, which nothing pulls (`AgentsToolsCommsCachePostStore`). The store owns that fact, and a folder's name is no second owner of it.
- A direct conversation is one exchange: the cache keeps each post of it as a thread folder of its own, so his message in the thread of our earlier post is answered by our next post, which stands in another folder. There a message of another account in the same conversation answers it when it follows within `exchangeSeconds` (default 3600): a later post on another matter answers nothing of his, and a late answer clears the line only by standing in his own thread. The team channel keeps the thread rule, since a later post of anyone there answers nothing of his.

## sh-lib/supervise/AgentsTools.SuperviseClose.include

- `--supervise-close-orphans [--execute] [--workspace <path>]...` prints one line an orphan: `rig-orphan <workspace> <id> pid=<pid> <path> <verdict>`, a test rig's control thread alive inside a run's own output folder after that run's record closed. A session's control thread that outlived its session, the scan's `control-stuck`, reads `control-stuck <workspace> <id> pid=<pid> <verdict>`; it is sent TERM only and reads `would-close`, then `closed`, or `still-alive` on every pass, never KILL.
- Without `--execute` it is a readout: `would-close` for one whose process is the one its pid file names, `kept-unverified` for a pid file with no began moment to check against, `kept-mismatch` for a pid the host has given to another process since, `would-kill` for one an earlier pass sent TERM and left alive.
- With `--execute` a `would-close` one is sent TERM and reads `closed`, or `still-alive` where it did not end within two seconds, and that pass leaves a note naming the process beside its pid file. The next `--execute` pass that finds that same pid and began moment named by the note ends the process with KILL, reading `killed` or `survived-kill`. The note goes once the process has, and a pass that finds the process gone clears it with no signal, readout or `--execute`.
- The pid is checked against the process before a signal: the pid file holds `<pid> <began>`, as `AgentsToolsRunProcessesBegan` writes it, and the began moment of the live process must be the same, or the number names a stranger. The note is read the same way: a note naming another pid or another began is a rig gone by, it is removed, and nothing is signalled on it.
- A workspace with nothing to close says so: `none - - no rig-orphan`. The rigs' control threads are the spawn sandbox's rows.

## sh-lib/supervise/AgentsTools.SuperviseCommit.include

- A line written once a run has ended (a verdict, a dismissal, a death note) is committed by the writer that wrote it (`AgentsTranscriptEventAfterEnd`) and by nothing else. A writer that failed, a run killed before its last milestone, and a transcript touched by any other hand stay dirty in the store for ever. This sweep closes them.
- Only audit transcripts: the sweep commits what `audit/` holds and nothing else. The board, the inbox and the vault have their own writers, and a sweep over them would take another writer's half-finished work.

## sh-lib/supervise/AgentsTools.SuperviseDutyDown.include

- Why: a duty that is not running reads as quiet: no run, so no stall, no failure and no line. A duty that runs in another session than the kept one is counted by the schedule as the member's duty, so it starts none, and the kept one stays a name nobody runs.
- The test: the schedule keeps the session of each `magic-*` and `keeper-*` member's duty (`.local/agents/schedule/duty-session/<member>`), the members that hold one, and drops it when the member's flags end the duty. A kept session with no duty open and the newest duty record older than twenty minutes is `duty-down`. A kept session with a duty open in another session is `duty-detached`.

## sh-lib/supervise/AgentsTools.SuperviseFault.include

- `--upsert-inbox-inquiry` files an inquiry into a member's inbox and makes no link, and an inquiry holds no key the inquiry contract does not name. So the link to the run the fault blocked is made where a ruling on the work is read: one line in the `## Decisions` of the run's dispatch item, through the same decisions writer every verdict uses.

## sh-lib/supervise/AgentsTools.SuperviseGuide.include

- This is not a `--manager-*` operation: those post as the account at the console and are refused from inside a member's session (`AgentsToolsManagerCallerCheck`). The supervisor is magic-coordinator's own run, so the guide posts as magic-coordinator, through the one path a message of a session takes: the thread where the session has one, the chat file otherwise (`AgentsTools.SessionComms.include`).
- The CheckList is the run's own. `CheckList append` adds items to the list of a child's executor only, from that session's parent (`AgentsHarnessBatch.include`). A supervisor founds no such session, so it adds through that file's one appender (`AgentsHarnessCheckListAppendLines`), which takes the list's lock, marks the item `parent` and wakes its owner.

## sh-lib/supervise/AgentsTools.SuperviseOwnerOwed.include

- The reading uses local files only, so the scan makes no Slack call of its own: the single ingest and the supervisor's rig put every message in the comms cache. A message's own thread is the thread folder that carries it where one does, and its conversation itself where none does; the folder's own `.state.txt` pulling line names both. A conversation counts when it is the team channel or a direct one; another channel holds no conversation of his, and a mentions or search partition holds none at all.
- The reading itself is `AgentsSuperviseOwnerOwed.awk`'s; this file finds the cache, the two ids and the store's month files.

## sh-lib/supervise/AgentsTools.SuperviseRead.include

- This is not a `--manager-*` operation: those are the console's own and are refused from inside a member's session (`AgentsToolsManagerCallerCheck`), so `--manager-session-read` and `--manager-session-checklist-read` are closed to the supervisor, magic-coordinator's own run. `AgentsToolsSurfaceCaller` admits exactly that caller.
- One run is one row a section, TAB-separated: `run <run-id> <member> <session> <status> <live>` (what the record and the process list say); `transcript <path|->` then `tail <line>` (the last `--tail` lines of every part of it); `thread <channel:thread|->` then `message <speaker> <text>`; `checklist <member> <path|->` then `item <line>`; `log <path|->` then `logline <line>` with `--log`. A `-` in a path column says the run keeps none of that, and its rows are not printed.

## sh-lib/supervise/AgentsTools.SuperviseRigs.include

- One implementation, two readers: the scan's pass with no `--workspace` and the coordinator's `--supervise-rigs` operation, which the supervision routine's first step reads.
- A rig is the workspace that runs the team's duties, which is the mode `team-rig` of its `magic-team` scope (`AgentsToolsWorkspaceMode`): one workspace of a machine keeps a board, an inbox, an audit and a team-data store, and runs the duties on them. A workspace naming an owner account but running no schedule is no rig, and neither is one that runs a schedule for no owner. The roots are the places list's own workspace rows (`LocalToolsPlacesMergedText`), this workspace's first; the mode test settles the rest.
- The owner account is `SLACK_CHANNEL_HUMAN_OWNER` of the same scope, in the account-id form every send and every ask reads it, and it is what each rig's own conversation with its owner is read by. A rig naming none is still a rig: it prints `-` there and is scanned.

## sh-lib/supervise/AgentsTools.SuperviseSolidDelta.include

- The scan prints kind `solid-delta` from the gate's kept reading: the gate's total, and the files changed since it last read 0.
- The marker is `<workspace>/.local/agents/solid-gate.last`, four lines: `total`, `at`, `zero-at`, `package`. The gate's own run writes it (`sh-test/solid/AgentsSolidBreachScan.sh --record <workspace>`) and the scan only reads it, which keeps a scan to four reads: the gate itself costs half a minute over the whole package. A gate that never read 0 keeps `zero-at -`, since a tree that was never clean has no delta to measure from.
- The files are found by their modification time against that instant, never by git: no git runs over a source folder.
- One instant the tooling keeps is epoch seconds: no portable `date` prints one, so both spellings are tried.

## sh-lib/supervise/AgentsTools.SuperviseStaleRules.include

- Why: a run reads its skillset once, when it starts. A long duty keeps working on the rules it loaded, so a rule landed since does not bind it, and nothing on screen says so. The kind names each such run, so the supervisor can guide it to reload.
- The kind is reported where a session's oldest open run started before the newest change under the skillset (default: this package's skillset). The record table is `<sandbox> <name> <written> <spawn-id> <session-id> <owner> <status> ...`, TAB-separated.

## sh-lib/supervise/AgentsTools.SuperviseStartFailing.include

- Why: a session whose every start fails reads as a session starting, and a duty can be down for an hour while each scan shows it starting again. The kind names it: two or more failed starts in the last hour, and no run of it open now. A run open now is the test, never the newest record, since a session's own first record is rewritten when its last start fails.
- The record table is `<sandbox> <name> <written> <spawn-id> <session-id> <owner> <status> ...`, TAB-separated.

## sh-lib/supervise/AgentsTools.SuperviseWorkspace.include

- Why: a supervisor reads and guides a run by its id, and looks for the run in its own workspace. The root harness supervises the rigs it is not in, so the read, the guide, the CheckList add, the fault and the copy could never reach a run of a rig; only the scan, the resume and the transcript commit took a workspace. This gives the other five the same option, as the scan has it: the run is looked for in that workspace, whose team data store the operation then works in. A workspace this machine does not know is refused, and nothing is done.
- A run is stored in either place the record lookup reads (`AgentsSessionRunRecordInto`): its own folder, `spawned/<id>/`, or the folder of the session it runs in, `spawned/<session>/<id>.spawn.md`. A session folder carries the id of its first run, so a run found both ways is counted once.

## sh-lib/supervise/AgentsTools.SuperviseBoard.include

- Every board item is read through the board's own walk (`AgentsToolsBoardItemsInto`), every run record through the session store's record rows (`AgentsToolsSpawnedRecordRows`); nothing here builds a path into either store.
- Kinds:
	- `epic`: every epic blueprint of the vault not marked superseded: `<ws> <epic> edited=<n>m moved=<n> running=<n>`, and `still` last where no board item naming it changed in the last hour and the blueprint itself is older than two hours, or `done` where a line stands under its own `## Done`. An epic is the owner's goal, so a still one is read and moved, never left.
	- `pending-skipped`: an approved board-pending task the schedule's start pass leaves in silence (`AgentsToolsScheduleStartPending`): `<ws> <item> recheck=<date>` for a recheck-date not yet due beside an unmet `condition:`, `<ws> <item> verify-before-build` for a task whose routine falls to the table's verify row (no handler-routine) and that no run has ever worked.
	- `recheck-unreadable`: an approved board-pending task whose recheck-date its reader cannot take: `<ws> <item> <date>`. Such a date holds nothing, so the item starts as if it had none; the date is rewritten in the board's `date-time` form.
	- `accepted-unlanded`: a dispatch accepted in the last day whose run left a stage, a patch or a diff in its output and whose item records no landing: `<ws> <dispatch>`. An accept is a review verdict; the change reaches live only when it lands.
	- `running-idle`: a task in board-running that no live run names and whose owner holds no live duty run (`<ws> <item>`): the start pass reads board-pending alone, so nothing starts it again. Moved back to pending, it starts by its handler.
	- `blocked-owner-idle`: an urgent or important task in board-blocked whose owner holds no live run on this rig, the human-owner aside: `<ws> <item> owner=<member> mark=<mark>`. Its condition is a decision or an answer only that owner gives, and a partner or a keeper with no duty gets a session from nothing but a dispatch, so the task never moves by itself.
	- `leftover`: a run whose record is still open a day after it started: `<ws> <spawn-id> <member> started=<date>`.
- Accepted, not landed: a store sync or a git fetch rewrites old files and moves their mtime, so the day is read from the dispatch's own name. The six processes are one find for the day's dispatches, one grep for the accepted ones, one for those with no landing recorded, one awk that names each one's run folder, and one find and one awk over all those runs' outputs.

## sh-lib/supervise/AgentsTools.SuperviseCopy.include

- Why it is not `cp`: a supervisor may copy between two runs' sandboxes with its own shell, and every shell it has sits in a workspace whose files are the human-owner's. A `cp -a` there may link, and a `ln` looks like a copy in a listing. So the copy is made here, and then proven before it is put in place: a regular file, no link, a device and inode of its own, and a body identical to the source's.
- The read-only `input/` folder: a spawn sandbox's `input/` carries no write bit at all (`chmod -R a-w`, `AgentsTools.SpawnSandboxFillInput`), so a plain copy into it fails for every caller, the supervisor included. It is the folder a supervisor most needs to reach: a brief's own material, corrected. So the write bit of each existing folder on the way down is lifted and put back exactly as it was found. A folder the copy has to make is made with the rule the way down already carries: below a read-only folder it takes no write bit either, and the file does not. A copy never widens the rule of the folder it lands in, whatever subfolder it names.
- No `stat(1)` anywhere: two files are the same file exactly when `-ef` says so, a builtin of the shell this file already runs in, and `stat` differs by platform (section "stat(1) differs by platform"). A `bsd || gnu` retry is worse than none: on Linux `stat -f` is `--file-system` and succeeds, so the retry reads filesystem numbers as a file's device and inode.
- The paths are the sandbox's: each side is `<run-id> <path>`, the path relative to that run's sandbox root. A path is refused when it is absolute, when it has a `.` or `..` part, or when it is blank: nothing here resolves a path out of a sandbox, because a sandbox's root is the whole of what a supervisor was given.
- One row, TAB-separated: `copy <from-run> <source> <to-run> <destination> <new|replaced> <bytes>`.

## sh-lib/supervise/AgentsTools.SuperviseResume.include

- What it is for: a run that ends without a handback leaves its item in `review`, put there by the close with the reason `ended-without-handback`. Nobody is coming back to it: its member has no live run, and no handback exists to review. The supervisor returns that item, which starts the member again in the same session, sandbox and item (`AgentsReviewRestart`), from the context it kept where that can be resumed.
- What it leaves alone:
	- a live run (a record still open, or a process of this host that answers for the run as its own): nothing ended;
	- a run the owner dismissed, by the session store's `dismissed` mark or `schedule/dismissed/<id>`: a dismissal is the owner's own word and is never undone by a rule;
	- a run the owner killed, by the `killed-at` mark on its own record: the owner's own word as well, whether the run had an item or none. The mark is read among the record's other fields, in the one read of them all, so no store is walked;
	- a run that ended inside the fixed sleep: a run that died a moment ago may still be writing its record, and the sleep is the one a duty's restart waits (`DUTY_RESTART_SECONDS`, 300 by default; `SUPERVISE_RESUME_SECONDS` replaces both);
	- a work-duty run: the scheduler's own case of this same rule (`AgentsToolsScheduleDutyRestartDue`, `AgentsTools.DispatcherSchedule.include`), which reads the same sleep and the same dismissal marker, so it is not resumed twice from two places;
	- an item in any state but `review`, or one whose `review-reason` is not `ended-without-handback`: a handback waiting for its reviewer is that reviewer's;
	- an item whose own `spawn-id` names a live run newer than the dead one: the answer is already being carried out.
- One line a run it looked at, `<word> <ws> <id> <member> <detail>`: `resumed` where the return started the member again, and `held` with the reason, the kill mark among them. A live run, a dismissed one and a run that handed back are said nothing of.
- For a rig other than this one every board read is of the store the named workspace keeps, resolved by `AgentsToolsTeamDataRootOf`, so `--workspace` finds that rig's items and never this one's. The rest of the operation reads the workspace's own `.local/agents`, which is already that rig's.

## sh-lib/supervise/AgentsTools.SuperviseScan.include

- `--supervise-scan [--workspace <path>]...` prints one line a finding, `<kind> <workspace> <id> <detail>`, for each workspace named, else every rig the team runs (`AgentsTools.SuperviseRigs.include`). A rig is the workspace that runs the team's duties, which is the mode `team-rig` of its own settings; a `--workspace` that is no rig is refused, naming why, so a scan never reads a workspace the team does not run.
- Questions and messages:
	- `ask`: an open question to magic-coordinator or the human-owner. `ask-clarified`: such a question that already holds a reply kept as a clarification, with the newest one, to be closed with those words. `unposted`: an open question whose post never landed. `orphan-ask`: an open question to another member that has no live run to answer it.
	- `msg`: a post addressed to magic-coordinator in any session chat since `--since <epoch>`.
	- `owner-owed`: a message of the human-owner no other account answered in its own thread, `<ws> <conversation>:<ts> age=<n>m <first words>`, read from the comms cache and never by a Slack call of the scan's own.
	- `owner-ask`: an open question to the human-owner, with how long it has stood and how often it was reminded: `<ws> <id> age=<n>m reminders=<n>`. The plain `ask` line stays beside it.
	- `ask-thread-noise`: an open question whose thread another open question also names, so a reply in it can answer the wrong one: `<ws> <id> thread <ts>`.
	- `parent-ask`: an open question to the human-owner whose asking run's parent session is a live magic-coordinator's, so the parent can settle it: `<ws> <id> <to> by <member> parent <id> <member>`. The plain `ask` line stays beside it, since the question is open either way.
	- `gate-as-message`: a live run whose latest post opens a gate (`gate: <feature-id>`) with no ask behind it: `<ws> <id> <member> <feature-id>`.
- Runs:
	- `dead`: a record still started whose run has no process, and is neither parked nor dismissed.
	- `run`: where each live run stands, `<ws> <id> <member> <active|waiting|stuck|dismissed-silent> tool=<name> age=<n>m paused=<yes|no> asks=<n> msg <who>: <text> plan: <text>`. `dismissed-silent` is a run told DISMISSED after its last round, with no round for `MDAT_SUPERVISE_DISMISSED_SILENT_SECONDS` (600) since.
	- `idle-done`: a live run that handed back and has nothing pending. `no-plan`: a live run older than ten minutes with no CheckList of its own. `stale-plan`: a run active in the last ten minutes whose CheckList is unchanged for an hour.
	- `stall`: a live run silent past the stall bound, still counting as not working, with items pending on its own CheckList: `<ws> <id> <member> age=<n>m pending=<n> plan: <text>`. The bound of a run's own readings is `MDAT_SUPERVISE_STALL_SECONDS` (600 where unset, the same one the `stuck` verdict reads).
	- `frame`: where each live run's routine stack stands, `<ws> <id> <member> <routine> age=<n>m open=<n> repeat=<n>`: its frame in force, how long it has held, the frames still open below it, and how often it has been pushed or rewound. `frame-stall`: a live run whose frame in force has not moved inside the frame bound of 3600 s (the constant at its one site), `<ws> <id> <member> <routine> stalled=<n>m open=<n>`. `frame-repeat`: a live run whose frame in force was pushed or rewound more than once, `<ws> <id> <member> <routine> repeat=<n>`; a loop is a real path, and this keeps it visible.
	- The remedy of `frame-stall` differs from `stale-plan`'s: a stalled plan asks the chair to close a step, a stalled frame asks whether it should be replaced or skipped. Its window is the frame's last move line (`routine-stack-<verb>: <routine> at: <date-time>`, `AgentsTools.RoutineStack.include`), since nothing else in the record carries an instant and a move's event-track post would walk a second store on every scan. A frame held on an awaited contribution is held and never stalled, so a run whose whole CheckList is awaited items is left alone, and a paused run is left alone as it is everywhere. A base frame, with no live frame below it (`open=0`), is never `frame-stall`: nothing can move it while its session lives. A frame's age and a run's silence are two measures, and one threshold cannot serve both. A record with no frame prints none of the three.
	- `track`: an event of a run's event-track thread since `--since`: a failed or refused tool call, an ask, an answer, a handback, a final answer, a model change.
	- `control-stuck`: a control thread whose session has no record left open at all and whose log has not been written for `SESSION_CONTROL_NO_RUN_END_SECONDS` plus five minutes, a thread that should have ended itself and did not. `rig-orphan`: a control thread inside a run's output folder, a test rig, alive after that run's record closed.
	- `ended-open`: a session whose control thread lives while every run of it has ended: `<ws> <session> control=<pid>`. `leftover-group`: a process group of an ended run, still holding a process: `<ws> <id> pid=<n> age=<n>m`.
	- `start-failing` (`AgentsTools.SuperviseStartFailing.include`), `duty-down` and `duty-detached` (`AgentsTools.SuperviseDutyDown.include`).
- Review and the machine:
	- `review-waiting`: a board item in review with no verdict, its age there and its reviewer's rung: `<ws> <item> age=<n>m rung=<duty|owner|none|member>`. `duty` is magic-coordinator, `owner` the human-owner, `none` nobody named, else the member that reviews it. `review-limit-near`: such an item whose run still lives and whose review-wait limit is close: `<ws> <item> left=<n>s rung=<...>`.
	- `retest-queue`: the machine's retest queue, once a scan: `<ws> waiting=<n> oldest=<n>m holder=<alive|stale|none>`, and while a batch runs, ` done=<n>of<n>` of the tests it has answered (its run folder's own progress, named in the lock).
	- `solid-delta`: the live SOLID gate's kept reading: `<ws> total=<n> at=<n>m zero=<n>m files=<n>`, and a second line naming up to five of the files changed since it last read 0 (`AgentsTools.SuperviseSolidDelta.include`).
- Then each workspace's board (`AgentsTools.SuperviseBoard.include`), and last `checklist`, `checklist-doing` and `checklist-open`: the calling supervisor's own CheckList as a digest, once a scan.
- A `run` line reads no file's date: its age is the run's own activity mark, else the stamp of its own transcript. The transcript is read for a name alone between tools, since a long call leaves no line there until it returns, and every part of it is read. Liveness is the process and the record's own `run-process`, never the status word, which answers one question only: whether the record is open. A record closed while its run lives still gets its line, and a closed record with no process gets none.
- A frame in force: a frame held on an unmet contribution is held and never stalled, so a run whose own list holds an `awaited:` item is left alone.
- Every reading of the session store is its owner's (`sh-lib/session/`): the record rows, the marks, the logs, the chats, the feeds, the CheckLists and the control threads come back as data, and nothing here names a file of that store.

## sh-lib/grants/AgentsPermissionHookInput.awk

A native PermissionRequest, walked once by the field reader's streaming form (jfDocLine, jfDocConsume and a jfNodeHook), for every field --intern-op-permission-hook decides on. It replaces one reader process a field.

- rc 1, nothing printed, where the input is not one JSON object. rc 0 otherwise.
- stdout is a separator line, then five values joined by that separator: session_id, tool_name, tool_input.file_path, tool_input.command, and tool_input as its own source bytes. A value that is absent is "".
- The separator is chosen to occur in none of the values, so the shell splits them with builtins alone, as it does for AgentsHarnessHookDecision.awk.
- The first value of a path is the one taken, as the field reader reports a duplicate path.
- LC_ALL=C is required, as it is for the reader this loads.

## The accept gate: both reads, inside the review cycle

- **An accept needs both of the item's reads on record.** The two are `review: conventions: <member>:<session>` and `review: code: <member>:<session>`, each written by `DistroAgentsItems.fn.sh --record-review-read <item> --read conventions|code`. A refusal names the read still owed.
- **A read dates inside the item's review cycle.** One dated before the item's `review-since-epoch`, or before the newest `verdict: returned:` line, settles nothing. Every move into review writes that stamp, and an item carrying none is refused outright with a message naming it, so a check that puts an item into `board/review` by hand writes `review-since-epoch:` itself.
- **One arm is exempt: the review prompt's accept.** It reaches the flow as `pvBy="human-owner"` (`sh-lib/board/AgentsTools.ReviewFlow.include`), and `AgentsToolsPermissionIsHumanOwner` skips the gate for that name. A member's own accept is never exempt.

## sh-test/member/AgentsInquiryFromCommentCheck.test.sh: an inquiry is read back through the inbox owner

See the check's assertion messages.

## `AgentsTools.OpOwnerSetup.include`: the notes its comments held

The contract is "The `--owner-setup-*` family" above. A bare call, `--check`, `--apply`,
`--print-apply-command` and `--wizard` are the five states.

### Arguments and declarations

- **A domain option's key is its flag** without the dashes, uppercased, dashes as underscores. The front
  end knows no option name; the engine holds the catalogue and refuses a name the domain has not
  declared, which is where a typo is caught. `KEY=` (an empty value) removes the setting, as a stdin set
  does.
- **A domain declares** its option set, what installs its subject and which values only make sense
  together. A domain's subject is its own name. A new domain is a new declaration, never an engine change.
- **A directory an agent may reach is a registered place with a grant on it**
  (`--owner-workspace-upsert`, `magic-team:permissions:directory`), never a setting.
- **`reflection --render-missing`** is that domain's step 2: the keys the chosen halves need and the
  workspace lacks, one line a key. The model is the one supplied, else the stored one, and the exit status
  is the readiness a caller reads. A model that names a half keeps the wizard going only once that half
  can be used.
- **`SPAWN_CLI_SERVICE` belongs to the workspace, not to a CLI domain.** It is declared shared, so each
  domain's rendered command stays that domain's own syntax. It is not required, since the service
  selection writes it. Unset, it blocks a spawn and is reported as needing `--apply`.
- **A harness-leg domain has no binary.** `sh-lib/harness/Agents<Name>Harness.sh` is the leg `<name>`,
  by the console's own filename convention, and its presence is the install probe. The probe ignores
  `MDAT_<NAME>_HARNESS`: it asks whether the release reached the workspace, not which variant a console
  run selects. A `-native` domain's subject is the vendor binary, spelled without the suffix.
- **A CLI credential keeps the CLI's own variable name**, which the generated console exports. None is
  required: claude's two are alternatives, and a CLI already signed in needs none, so authentication is
  asked of the CLI. `claude-native` declares no credential. A Scaleway key is scoped by Project and
  policy, never by model, so the model is the preset's `PRESET_MODEL_OR_MACRO`.
- **`SLACK_USER_TOKEN` is not declared by the `slack` domain**: it is held in each member's own scope.
- **The `reflection` domain declares only workspace settings.** The token sets of each half are
  member-scope keys. `REFLECT_MODELS` is held back from the settings write and written last, so a half
  that fails its live read leaves the value unchanged. `--print-apply-command` shows the whole set.

### `--apply`

- **Order is by dependency**: trust, because claude discards `permissions.allow` while untrusted; the
  settings the integrations are built from; the integrations, whose console the verification reads.
- **Workspace trust is not a catalogue option**: it lives in claude's machine-global state file.
  `claude-native` is the same binary and needs it too. `--print-apply-command` does not set it.
- **Each step is a tested subshell of its own.** On bash 3.2 the outer subshell is tested by the caller,
  which suspends `set -e` in it, and a step that aborts by itself, as a redirection of
  `--make-console-command` can, would take that subshell down and skip the handler naming the step.
- **The console is tested directly**, not inferred from the domain's verdict: absent, not executable or
  missing its markers, it is regenerated, quietly even when unreadable.

- A CLI's key is read from `preset-<cli>` and no other scope: the spawn's preset chain reads it there
  (`AgentsToolsPresetOverlay`), so a key left in the team scope reaches no spawn.
- A `--select` through `--agents-config-option` creates the file it reads, so a scope is read only where
  it already exists: a diagnosis writes nothing.

## `AgentsTools.OwnerSetupRows.include`: the notes its comments held

- **Console drift** is `cmp` against the template `--make-console-command` rewrites it from, a plain
  `cat`, so a current console is byte-identical. The marker greps see only their named tokens. Current
  workspace only: `$MDLT_ORIGIN` is this process's.
- **The grants index is usable** when it is there or can be computed, and testing that writes nothing.
  The access fragment is then only a fallback, so a missing or stale one is a warning.
- **A missing hook script exits 127**, which a `*-native` client reads as no decision, an allow. Every
  command hook under `.claude/hooks` is checked, this package's or not. Our own harness never reads
  `settings.json`.
- **`MCP_REGISTRATION`** reads the `myx.common` and `myx.distro` entries of `<workspace>/.mcp.json`, both
  servers enabled in `~/.claude/settings.json`, and `myx.common` in `~/.claude.json`'s workspace entry.
  The upsert awk verifies an entry the way the installer does: an upsert that changes nothing.
- **The trust verifier** says OK or MISSING per asserted setting and never echoes a value. A structural
  failure prints neither, which tells "not trusted" from "could not be read".
- **An unset spawn tier is closed by `--apply`**: the domain declares `--service-key SPAWN_CLI_SERVICE`,
  and the engine's service selection writes `SPAWN_TIER_NORMAL` where nothing is selected.

## `AgentsTools.OpOwnerSetupCliAuto.include`: the notes its comments held

- `--owner-setup-cli-auto` asks which vendor CLI the console starts, `claude-native` or `copilot-native`,
  is installed and works on this machine.
- A bare call and `--check` are read-only. `--apply` carries out `--owner-setup-<that CLI> --apply`, so the
  one mechanism makes the preset named as that CLI and points `SPAWN_TIER_NORMAL` at it.
- A spawn never detects: it resolves its tier's preset and scans no PATH (`AgentsReviewCliResolved`).
- Written is not in effect, so after `--apply` the CLI a spawn resolves is read again, and a tier preset
  standing ahead of the setting just written is reported as an error.
- Its arm stands ahead of `--owner-setup-*)`, which would take it for a domain of that family.

## `AgentsUniversalHarness.sh`: startup, the notes its comments held

**Design decisions.** 1: a mid-stream disconnect discards partial state and retries the whole round; a
partial stream is never spliced. 2: such a retry consumes no round against the cap. 3: a full context is
met by summarise-and-restart, never by eviction. 4: a spawned session keeps the exact message array it
sends in its sandbox (`context.jsonl`, `AgentsHarnessContext.include`), and `MDAT_HARNESS_RESUME_CONTEXT`
resumes from it, the stored array byte for byte and then the corrections as a new user turn.
Endpoint-shaped code lives in the wire adapter named by `HARNESS_WIRE`.

- **Git guard.** Running git over the source is damage. The guard `git` goes first on PATH, so the Bash
  tool's shell, the MCP servers for `execute` and myx.common, and the shells they start all meet it,
  `lib/execShStdin` included. Its rule is in `AgentsTools.GitWrite.include`.
- **The `universal` leg** takes every value from its preset's environment. The console reads
  `PRESET_ENDPOINT_URL` as `HARNESS_ENDPOINT_URL`: a base ending `/anthropic` speaks Anthropic Messages and
  gains `/v1/messages`, one ending `/v1` speaks OpenAI chat and gains `/chat/completions`, any other base
  gains the path its leg's wire asks for.
- **Served identity** is resolved on every call, so the MCP server carries none: `MDAT_SPAWN_AGENT`, then
  `MDAT_TEAM_MEMBER`, then the acting member, then `magic-coordinator`. Not in the skillset, it stays
  empty: the sending tools refuse and every other tool is served.

## `AgentsUniversalHarness.sh`: model, limits and access roots, the notes its comments held

- **Team text first.** `magic-team/magic-team.basic.md` opens the system text of every team-member run of
  the model path, so all open with the same bytes, the prefix the input token cache shares. It is moved
  there, not added: such a run does not read it again in the default skill bundle, while a served call
  keeps it in its bundle. Not read for `magic-team` itself, nor with no agent.
- **Limits.** A model's limits travel with it. Empty output tokens leave the wire to send none where it
  may; an empty window leaves the core's floor. The restart threshold is `MDAT_HARNESS_CONTEXT_TOKENS`,
  else `PRESET_CONTEXT_MAX_SIZE`, else the tier's window less its output maximum; 0 turns it off. Limits
  and effort come from `HARNESS_MODEL_TABLE`, else the pair the leg declares for the tier.
- **Access roots** are defined once, in `AgentsTools.ClientAccessRoots.include`. `.claude/copilot-add-dir.fragment`
  and `mcp.servers.json` are outputs we publish; nothing of ours reads them as a source. A named member
  reads its floor and its own Edit and Read rows; a read outside them is asked of the grants and, refused,
  recorded (`AgentsHarnessReadGate`). Its declared grants are its own rows only, and it writes its own
  directory without a grant.
- **Writes** narrow to the write reference roots plus declared Edit grants, so the skills root stays
  read-only. A partial set is announced: member roots drop out when the skillset root is unresolved.
- **Index rewrite.** The roots and hooks indices vouch only while their fingerprint holds; after an edit to
  the producer or the grants every served call would compute them again, a fork per root.

## `AgentsUniversalHarness.sh`: scratch, gate, held changes and dismissal, the notes its comments held

- **Scratch** is the spawn sandbox's `tmp/`, else `$MMDAPP/.local/agents/scratch`, which no member's floor
  grants. With no workspace there is no run, and a served call says so on stdout. A batch entry takes it
  from the context.
- **Grant reads.** An Allow once is used up by the call. A refusal names the open asks that would allow
  that same call, as `<id> <kind> <who it waits on>`.
- **The file gate.** For a member with no root flags: the ceiling first (a write in a read-only place is
  refused with its route, never recorded), then the session permission index by builtins, rebuilt only when
  newer grants exist; then this run's children folders, sandbox and member directory. Others: the roots
  given at start. Only on the way to a refusal, the layers no index holds (routine and dispatch allows),
  which fork. rc 0 admitted, `harnessResolvedPath` set; 1 refused; 2 for the caller to record; 4 held for
  approval, which standing or floor holdings do not skip.
- **Held change.** A Write or Edit covered only by an approve grant is kept, shown to the human-owner and
  applied on approval exactly as shown. `MDAT_CHANGE_APPLY=<folder>` is that approved change made again,
  applied only where each edit still matches, else `STALE:`. `MDAT_CHANGE_HOLD_ONLY=<file>` is a native
  client's call from its permission hook, held where the gate says approve and the file created, else
  `NOT-HELD:`.
- **Dismissal.** A spawned session whose Wait returned DISMISSED keeps `sessions/<spawn-id>/dismissed`. Its
  Wait never waits again, its handback says to end, and after `dismissed.handback` the harness ends it.
  Only a spawned session keeps the mark, and it is never taken back. A served call cannot stop its run
  from inside: after `MDAT_DISMISSED_END_GRACE` seconds (60; 2 if it waits again) a separate process sends
  TERM, recognising the run by its own command-line word (`AgentsToolsRunWords`), else by the process its
  launch started.
- **Seat.** One run of a member holds its seat in a session, taken at the first read or post. Another live
  holder refuses and ends the newcomer. A run restarted over is dismissed. A dismissal waits while runs
  that need it still run.
- **Checklist place.** The session is the one the spawn proxy named, else the spawn record's, else its
  own; the place is the founding spawn's sandbox root, else `sessions/<id>`. With no place the tool stays
  listed and the call is refused with the hint.

## `AgentsUniversalHarness.sh`: prefetch, arguments, replies and loading, the notes its comments held

### The prefetch

A spawned member's reads on its way to armed are made for it before its task: its armed file, the sections
of the team's armed file its task names (`{name:, file:, section:}` in the spawn brief), and, where the
spawn record asks for the routine's prefix, the routine text mixed with its kind routine. The text goes
first in the first message as its own block with the wire's cache marker (`AgentsWireInitMessages`). The
Skill tool's own answers are used, so the skillset stays the one source.

- Each read is cached under `.local/agents/prefetch/`. An entry carries a stamp (checksum, size, path of
  every source file and of the code) and is used only while the stamp matches; else rebuilt and renamed over.
- The run is armed at once (`AgentsHarnessArmNote`), a later same read is answered in one line, and the
  member layer says so (`harnessArmedSentence`).
- None for a served call, a native client, a run with no spawn, a resumed context, a member with no armed
  file, or `MDAT_HARNESS_PREFETCH=off`. Nothing is written into the dispatch or spawn record; the routine
  text leaves a marker in the sandbox root (`AgentsToolsPrefetchMarkerWrite`).
- Prefix layers: team, tool floor, member, session. A work-duty session adds Team+
  (`magic-team/magic-team.armed-extended.md`) and Member+ (`<member>/reference/*.md`), both in the first
  message's member text so the tool floor stays shared. `cache-prefix: routine` is the one policy that
  preloads a routine.

## `AgentsUniversalHarness.sh`: servers, hooks and the request layers, the notes its comments held

### Request layers, for the input token cache

The provider caches the exact prefix, so the request is ordered most-shared first, each layer opening with a
label: the tool floor, the team layer in the system message, the member layer opening the first user message,
then the run's own text in the task block.

- The system message is the team layer only: the team's basic, the team's armed file, and the generic harness
  paragraph. A member byte there ends the tool floor's shared prefix (measured; `AgentsPromptCacheLayersCheck`).
  The provider and access roots stay with the member layer.
- The armed sentence is one conditional sentence, since naming what a prefetch carried would differ between
  two sessions of one member.
- Run-only text: the run's roots (sandbox, results, children), the spawned-session sentence and the note of
  an unavailable MCP server. Built at start, so a rewind renders the same first message, and again at a
  restart. A root that appears later is told by the message that brings it (`AgentsHarnessContextResume`).

### Waiting to be dismissed

A spawned session never ends on its own: its spawner dismisses it. Not one whose caller blocks on it
(`MDAT_SPAWN_CALLER_WAITS`), nor one that reports to no one, which ends on its report. A root run that leads
a coworking session has no spawner, so it is checked against the session's other live participants.

## `AgentsUniversalHarness.sh`: the round loop's bounds, the notes its comments held

- **Cache watch**, before every request: `sessions/<key>/effort` (`unset`, `none`, `low`, `normal`, `high`,
  written by `--manager-session-effort`) is read each round, the run's store first. Unset sends nothing;
  `none` is a level of its own. A mid-conversation effort change silently invalidates the input cache;
  effort in a system message is untried, needing a measured trial with a real key, so the change is said.
  Before round 1 an asked effort is the starting one. A changed tool set or system text is said the same way.
- **Restart threshold**: the model judges what to carry, so nothing is dropped by age. The stub's window
  less its output maximum, and 400000 only for a stub declaring none.
- **Reply reserve** is a policy number, not the model's maximum: a request is refused when prompt plus
  reserve passes the window, so a maximal reserve leaves the restart no room to fire.
- **Too-long request**: each tool result's place, call id and date are recorded. The first refusal withholds
  the overflowing round's results, a refusal of the summarise round all of them.
- **Output-limit cut** continues the run: the leg spent the reply's whole allowance, so the same request
  meets the same bound. A round that produced anything spends the continuation.
- **Fresh leg** reads its CheckList and its dispatch item's Decisions, so a ruling the handover dropped
  survives.
- **Checklist nudge**: the list's modification time is the clock, so a write resets count and clock.

## `AgentsUniversalHarness.sh`: replies, plain endings and tool calls, the notes its comments held

### A plain reply

- A work-duty is a loop in one session that only a dismissal ends. The idle-wait is made as the model would
  have made it, the conversation returns to its checkpoint where held, and the model is asked again. A
  dismissed run, a run that is no work-duty, and one answering plain ten times with no tool call between end.
- A run whose session has another run going waits as a duty does. A root executor has no spawn record, so
  it is checked live against `harnessExecutorRecord`.
- **Items still open**: the counter beside the list is `<hash of pending set> <left>`. A changed set shows
  1 of 5 without spending; a matching one spends first; at 0 the run ends. An item naming the handback is
  not counted. A dismissal wins over the list.

### Retries

- A disconnect discards partial output and retries the whole round: 6 attempts from 5 s doubled, capped at
  30 s a wait. A busy provider and a request that never connected use their own budgets and no attempt.
- The HTTP status settles retryability; only a refusal with none is read by its words.

### Tool calls

- A tool name broken by provider markup keeps its id, gets a refusal as its result, and is sent back under
  its repaired name. A hook's or the arm gate's refusal stands over the broken-name one.
- An unarmed redirect is posted once to the coworking session's tracking thread.
- The transcript line and the kept context record the reply the model is given.
- The image of a Read rides the tool_result on the Anthropic wire; chat-completions needs a user message.

## AgentsEventTrackPostCheck: what it holds

See the check's assertion messages.

## The schedule include: settings and starts

`sh-lib/schedule/AgentsTools.DispatcherSchedule.include`.

### Convention, flags and settings

- Scheduling is frontmatter a routine declares (`runs-at: <days> <HH:MM>`, `runs-after: <routine>`) plus
  settings; Dispatcher owns the runs and when one starts.
- `AgentsToolsScheduleLoop` runs in the schedule's service thread (`AgentsTools.ScheduleThread.include`,
  `--intern-schedule`), started on demand. The main loop asks for that thread and runs the steps itself only
  where `MDAT_SCHEDULE_THREAD` is `off`, as every check has it. Each step prints what it did or could not
  and is never fatal; a successor routine is due the first iteration after its predecessor closed.
- Flags are derived, never stored. Settings, magic-team scope: `MDAT_SCHEDULE_COUNTRY`, `_TIMEZONE`,
  `_WORKTIME` (`<start> <until> <days>`), `_WEEKEND`; overrides `_EMERGENCY`, `_OVERTIME`, `_HOLIDAYS`
  (`until <epoch>` or `on`), `_LEARNING`, `_SUPERVISED`, `_IDLE_TASKS` (the daily may assign idle tasks).
- `supervised` keeps one supervision run alive while on. `holidays` makes worktime read `no (holiday)` and
  overrides nothing else. `holding` starts no new work and no duty: the dead are closed, the finished
  released, only the human-owner's direct message wakes the coordinator's duty.
- Days are `workdays`, `weekend`, `daily` or a list; workdays and weekend read the weekend setting. The
  zone offset is that of now. No `date(1)` arithmetic.

### Starts

- A start is made in the background, because the spawner runs the routine's input scans and the work-duty
  scan collects over a window. Its result is kept in `schedule/starting/<key>.rc` and `.out` and reported if
  failed. An unended start is not repeated for ten minutes, and a failed one is held that long (`.hold`).
- A work-duty is one session with one thread: `work-duty.<member>` joins the session of its previous start
  (`schedule/duty-session/<member>`). A refused join starts a new session in the same attempt.
- Failures in a row are counted (`.fails`). At `MDAT_SCHEDULE_START_FAILS_ESCALATE` (3) one inquiry goes to
  magic-coordinator and the key is held (`.escalated`) for `MDAT_SCHEDULE_START_FAILS_HOLD_MINUTES` (360).
  A lock refusal counts for nothing; a success clears. The pass report names held keys.
- A pending item's start passes `MDAT_SPAWN_START_ITEM`, goes back to pending on failure, and gets
  `execution-receipt: spawn:<session>:<utc>` written by the schedule on success.

## The schedule include: the autorun and the duty records

`sh-lib/schedule/AgentsTools.DispatcherSchedule.include`.

### Autorun

- A routine declares `runs-at: <days> <HH:MM>` (or `none`) and, apart from it, `runs-after: <routine>`. The
  day is the period, in the team's zone: it runs once on each of its days, from its time on.
- Where a predecessor is named it is the trigger: due when the predecessor completed (spawn-succeeded) that
  day, and the time is then a not-before. The run history is Dispatcher's.
- A due routine is started with `--spawn-session --routine <file>`, which takes its lock and starts its
  executors. One whose executors are any member is not started: the spawner needs members named.
- A stopped chain says ESCALATE, an unknown predecessor says so, a chain waiting for one is quiet.

### Duty records

- A pass asks for a member's live duty once per pending item; the answer is kept for the pass until its one
  start.
- A closed duty is restarted on one rule whatever ended it: killed process, provider refusal, context limit.
  A dismissal marker (written only where the tooling told the run to go) stops it.
- A duty inside another session works that session's rounds, so past `MDAT_DUTY_BLOCKED_SECONDS` (900) it is
  blocked and its lock refuses every new start. The detach marks the record `duty-detached` and drops the
  kept session, so the next start is a separate instance. The detached run keeps its session and work.

## The schedule include: tags and DMs

`sh-lib/schedule/AgentsTools.DispatcherSchedule.include`.

### Tags

- `tagged:<member>` is one source: a team-channel mention or a DM. The untagged channel is read only by the
  work-duty scan in worktime.
- `tags/<member>` holds the newest calling message; `handed/<member>` the newest given to a duty, moved too
  by the duty session's own pointer (`collect:<member>:tagged:<member>`).
- `tags-person/<member>` holds the newest a person typed (no `[sender: ...]`). Out of its flags only that one
  starts a member, so night talk among members starts no duty.
- The channel read has a one-minute TTL for all members; the live Wait floor is separate (15). A duty's own
  round posts go to its tooling thread, so it cannot wake itself through the channel.

### DMs

- Looked at per member, from its floor `dms/<member>`; a first look reads from now. Once a minute within
  flags, once in five minutes out of them. Tooling posts and own posts are none.
- `MDAT_SCHEDULE_DM_BUDGET_SECONDS` (60, 0 none): after it no read starts, the rest stay unstamped and go
  first next pass. A forced look has no bound.
- The roster is kept in `dm-roster/<member>` for `MDAT_SCHEDULE_DM_ROSTER_SECONDS` (3600), first line the
  read moment. A stale one is used and reread beside the look: all expire together and read in turn they
  would spend the whole bound.
- `MDAT_SCHEDULE_DM_PARALLEL` (4) history reads run at once; a team-bot conversation is read once a pass for
  all members listing it.

## The schedule include: a duty's lifetime

`AgentsToolsScheduleDutyLifetime` in `sh-lib/schedule/AgentsTools.DispatcherSchedule.include`. It decides only for
a duty sitting in its Wait.

- It stays while the flags allow it (worktime; the coordinator also emergency and overtime). Out of them it
  stays while it has input or takes part in a session, and ends after an hour idle (3600).
- Whatever the flags, a duty whose last wake read nothing from the cache ends after 20 minutes idle (1200):
  each wake would be paid whole.
- Keep-or-stop: where the run wrote cache numbers on its record they decide. It stops once the gap to the next
  work time reaches break-even count times the round, where a round outlasts the cache, or where the last wake
  read nothing; a keep verdict holds it whatever its idle time. Without numbers the limits above decide.
- Idle counts from the first `wait going idle` line of the stretch ending its milestones.
- A member on vacation is told to go now. Out of worktime another member returns only by a dispatch.

### DM read fan-out

A team-bot conversation is read once from the lowest floor of the members listing it, each member's floor and
filter applied to that text. A member with a read not started inside the bound keeps its floor and loses its
stamp, so the next pass rereads from the same floor and no DM is passed over.

## The schedule include: starting the duties

`AgentsToolsScheduleWorkDuty` in `sh-lib/schedule/AgentsTools.DispatcherSchedule.include`.

- A standing member holds a duty during worktime, magic-coordinator during worktime, emergency and overtime.
  Partner, warden and client members, oncall, expert and identity records hold none.
- A duty is started on demand, never while the member holds one, and never to keep a cache warm: its cache is
  kept inside its session by the keepalive round of `--idle-wait`.
- Out of its flags a member is called by a person's tag only; an untagged message, inbox item or board news
  starts nothing. A running duty is not dismissed at once; its lifetime rule decides.
- Out of worktime the coordinator alone is started on demand, to decide what comes next and dispatch.
- A closed duty is started again by the restart rule; the dismissal marker keeps it down.
- The kept restart session ends with worktime.
- For a person's message the duty thread opens under it: the newest Slack note in the member's inbox, newer
  than the tag pointer and no older than three owed-reply bounds, else passed over and said. A `[sender: `
  line or a team account is the team's own. With none, the thread opens in the owner conversation.
- The coordinator's direct task is an `inquiry-` file with a `from: magic-coordinator` line; a note starts
  nobody.

## The schedule include: supervision and learning

`sh-lib/schedule/AgentsTools.DispatcherSchedule.include`.

### Supervision

- While `supervised` is on, one run of `magic-coordinator.supervision-session.routine` is kept alive; the flag
  going off ends it. It starts as the coordinator, on its tier's preset, asking for no service.
- Its session is kept in `schedule/supervision-session/magic-coordinator`, so a start after a crash posts into
  the same thread.
- A run the owner dismissed is never restarted; an ended one waits the resume sleep first.
- The emergency confirmation's flag TTL is 3600 s.

### Learning

- With learning on, each session ended since the last look gets one inquiry to magic-librarian, from the
  `Schedule/learning-inquiry` block. With it off nothing is sent, then or later. A session whose only member is
  magic-librarian is not sent.
- The look runs beside the thread's pass: `schedule/learning.looking` holds the looker's pid; a dead looker's
  mark is taken over, one without a pid is stale after ten minutes. `learned/` marks are noclobber.
- The offset `learned/.closed-at` moves past whole lines only, and only past a read whose every inquiry was
  filed.
- A learn mark is `sessions/<id>/learn`, where a reaction signal lands. A refusal is no signal.

## The schedule include: starting pending work

`AgentsToolsScheduleStartPending` in `sh-lib/schedule/AgentsTools.DispatcherSchedule.include`. It is the duty
routine's **start-pending** done by the thread, with no agent.

- A candidate is a `board-pending` item with `approved-by:` (its own or its epic's), no `blocked-by:` entry
  that holds it, a `recheck-date:` absent, due, unreadable or beside no unmet `condition:`, and a resolving
  next-iteration routine.
- A blocker holds when it names an open item, is no bare item name, or names none any state folder holds. A
  concluded name holds nothing.
- The item moves to `board-running`, then its `restart-session` group, else its `owner`, is spawned. The spawn
  limit holds a start like a dispatch; no inquiry is filed for it.
- A member already running a session gets another only while the median tool call is 5 s or less, or for an
  emergency item or flag.
- An item on `magic-team.inline.routine.md` is moved to running, receipted `duty:<owner>:<utc>`, and the
  owner's live duty is woken; the spawn limit and session throttle do not hold it.
- The retest drain: a killed drain's lock does not stop the next start, as the drain takes it over.

## `AgentsOpenAiChatWire.sh`: the notes its comments held

- What belongs in a wire is what the endpoint's schema fixes; policy such as a byte cap stays in the core.
  Field names are observed on real responses, never taken from documentation.
- The tool files `agentsFrontSecondary` names stand last, each taking an operation as its argument in the shape
  the MCP server serves, so a leg with no MCP server still has them. Tool names also appear in prose the model
  reads, which no check sees.
- Layout of a request: the system message is the team's basic and armed files only. The first user message holds
  the member layer, the prefetch, then the run's own task block (on a work-duty the dispatch first, run notes
  last). The endpoint caches by prefix.
- DeepSeek wants `reasoning_content` on a tool-call turn even where the round gave none; a family with no
  thinking, or thinking off, gets no field.
- `agentsWirePromptCacheKey` is computed at source time, after the tier picked the model.
  `HARNESS_PROMPT_CACHE_KEY=off` leaves it empty. xAI also takes it as the `x-grok-conv-id` header.
- `harnessReasoningEffort` empty omits the key, as this wire rejects an empty string. `harnessMcpToolsJson` is
  enumerated each round, so `tools` stays byte-identical while the set is unchanged. A run with
  `MDAT_HARNESS_TOOLS_OFF=yes` sends no tools.
- Server families switching thinking off by the chat template use the none form `thinking:template`.

## AgentsMemberWorkspaceCheck: the rule it holds

See the check's assertion messages.

## AgentsHarnessWaitCheck: what it guards

See the check's assertion messages.

## The spawn proxy: notes its comments held

`sh-lib/spawn/AgentsTools.InternOpAgentSpawnProxy.include`.

- Another workspace's data root, inherited from whatever asked, is never this spawn's; `MDAT_DATA_ROOT_OF`
  travels with the root so every later call keeps it on one compare.
- A kept session's read pointer into the tagged source is folded before the id is dropped.
- The tooling's `SPAWN-PREPARE-BRIEF:` block, up to "When done, hand back and Wait until dismissed.", lists the
  team's open warnings no spawner named; a block that never closes is read after all.
- A seat a killed run left behind holds nothing, else it would refuse every start of the session.
- The launch marker is written by the launcher only, so no agent output reaches it.
- A restart reuses its session's folder name, so a record goes inside a directory of that name.
- A `--wait` caller's blocking is its dismissal; a run reporting to none is never dismissed or reviewed.
- A scan wait runs before the lock: an empty scan waits for input, and a start nothing came to makes no lock,
  record, sandbox or agent.

## Review and ordered endings

The contract of `sh-lib/board/AgentsTools.ReviewFlow.include`.

- States of a dispatched item: `running` (asks included), `review` (a handback arrived, or the child ended with no verdict), `processed` (accepted), `pending` (rejected, for a fresh session). Only a `running` item enters `review` of itself. A verdict that starts its run again puts the item into `review` first, from whatever state it stands in (`AgentsReviewPutIntoReview`).
- Every entry, verdict and ending is one line in the item's `## Decisions` and one in its session transcript: REVIEW, VERDICT or ENDING.
- A handback that moves an item into review copies the routine's `deliverables:` onto it, never the handback's own account of them.
- The review wait limit does not run while a question about the death of a run stands open in the session. See "The review wait limit counts from an answer to the run".
- A restart reuses the coworking session, sandbox and board item. It resumes the native claude transcript where eligible, else a kept universal-harness context, else a new process. `MDAT_REVIEW_RESTART_FRESH` forces a new process and is unset before the start, so the new run does not inherit it. Paying workspace, `cli-asked` service, parent session and `reports-to` come off the old record. A session is joined by its id; a native session resumes only where it has a thread to join.
- A resume compares the CLI and a CLI setting: the preset, `+`, a short checksum of the vendor binary's `--version`.
- A handback's parent thread is the parent record's, else the one of its coworking session, else that of the newest live `magic-coordinator` run with one. Never a tracking thread.
- The review prompt is posted only for the reviewer `human-owner` or `user-<account>`, as the team bot, with a pending record of kind `review` owned by the member that handed back. Only the human-owner's own click or reply is a verdict; a click alone returns or rejects with a fixed text. A review settled another way closes its open prompt.
- An accept needs `--claim-checked` lines and a close needs `--reason`. The reads an accept asks for are in "The accept gate: both reads, inside the review cycle".
- An accept closes the record of the run it settles, unless that run's dismissal is held or it still runs.
- A closing executor dismisses only the runs it brought in (`parent-spawn-id`); a participant's close ends that run alone.
- A returned or rejected verify is re-armed to the routine that produced the work.
- The shutdown operation is a readout without `--execute`.

## The claim and the verdict note of an applied answer

How `sh-lib/questions/AgentsTools.Escalation.include` applies one answer once.

- The claim is `pending/<id>.answered/`. Each process that held it left one `holder.<n>`: a file whose text is `<host>:<pid>:<start>`; a symlink of that name is read too. The highest number is in charge. A holder is created under `set -C`, so one number goes to one answer, a takeover alike. Nothing is renamed or removed to take a claim over.
- A holder that is gone (no such process on this host, or one started at another time) is taken over while the record is open. A live holder, or one on another host, is respected. A claim with no holder named is respected for 30 seconds.
- The claim directory stays in `pending/` after the record moves to `pending/closed/`, so an apply can still be finished.
- The note `<id>.answered/verdict` holds `<key>: <value>` lines (verdict, by, text, session, closed-by, floor, then grant-stamp and grant). The holder writes it before anything else, replaces it whole, and renames it `verdict.applied` when all is done. The next holder completes the verdict noted, never another one.
- Order of an apply, each step safe to repeat: note the verdict; write the grant, or give the review or change verdict; close the record; keep the rest. So a record never says allow with no grant behind it, and a grant is never written twice. A step that cannot be done leaves the request open (rc 5).

## AgentsTestSignalsCheck: what it holds

See the check's assertion messages.

## AgentsRunTestsQueueCheck: what it holds

See the check's assertion messages.

## AgentsTools.ContextScanComms.include

The comms sections of `--intern-op-session-context-scan`, sourced as part of that operation's body only when comms are asked for.

**Floors and bounds**

- Each Slack source reads from its own floor where the caller stated one for its source key, else from the pass cut-off. The paging bound, the item trim and the thread floors use that one value. The scan keeps no position of its own.
- Slack, email and Trello each have a launch bound (`ENV_MAGIC_SWEEP_<LEG>_LEG_SECONDS`). Past it a source is reported unreached. A call already in flight is bounded by its transport alone.
- `--page-until`, not `--oldest`: paging stops at the floor, and thread discovery still sees parents older than the cut-off, which is applied client-side.

**The Slack source set**

- With the bot token: the `magic-team` channel, the `human-owner` DM and the bot's own DMs. With a persona's user token: all of its DMs and mentions.
- A source spec is `identity|target|label|source-key`. The label is the `source:` value and the group key, and carries the persona. The source key is `<auth-id>-<conversation-id>`, or `<identity>-<target>` for a source named by config.
- A `client-*` member reads under its own user token only, since the bot leg would be the shared team bot of another workspace. Its channels are enumerated live too, and one named in `SLACK_CONVERSATIONS` is read once.
- Every DM is enumerated from `conversations.list` each pass. Presence addresses a DM. The `vaneId` test of `AgentsSlackHistoryThreadTargets.awk` only widens.
- A roster of rc 0 is complete, rc 3 is partial and said, anything else is an unknown inventory, never an empty one. The `human-owner` DM is left to its alias, which reads both identities with a counterparty control.
- `search.messages` refuses a bot token, so bot mentions are seen only in conversations already read. Hits become thread targets. The search starts a day early, as `after:` is day-granular. One page is read and a larger count is said.

**Mail, Trello and inboxes**

- Mail and Trello are collected into the member's inbox (`AgentsTools.Collect.include`), and the scan reads that. An unconfigured optional source enters no counter.
- An inbox section shows its newest items in full and names the older ones, reflections by count only. Lean-scan notes are one line each unless changed since the previous kept view.
- A widened inbox is read and shown, never acted as or written. Only the acting member's own sections carry the closing instruction.

## `Above: local dlBad="" dlLine dlScope=0`

- `AgentsReviewPromptPost` is `sh-lib/board/AgentsTools.ReviewPromptPost.include`.
- `AgentsPendingAsksForRoutine` is `sh-lib/questions/AgentsTools.PendingAsksForRoutine.include`.

## AgentsTools.Authority.include

The authority to resolve, dismiss or end another run's question or the run itself, and the request that escalates it. Sourced, never run; functions only (`sh-lib/questions/`).

- Over a run: whoever it reports to (`AgentsToolsRunRoute`). Over a whole session: whoever its founding run reports to.
- The owners role (`human-owner`) tops every chain, and acts only through its own authenticated channel: the answer of its own Slack account in a request's thread.
- Anyone else holds it where the owners role granted it by a recorded permission: a refusal of this rule, logged (tool `authority`), and granted with `--intern-op-permission-grant-open`. Never by a built-in equality.
- The authority over a session is asked of its founding run's record. Where no run of it is known as founder: a run of it the caller does not hold the authority over, else any run, so ending it takes the authority over every run it has. Records come from the kept per-session list, never a grep of every record on an ask.
- A session is named in a request as `<comment or id> (<founding run's routine>, <members with a run in it>)`.
- An address is held by the person it names (`user-<account>`, or `<session>:user-<account>`), or by its member (`M`, `S:M`, or `S` where the caller founded `S`).
- The ladder, only where the run's parent session has ended (it has no live run left): the holder it named holds nothing, so it passes to the root coordinator, the owners role and the console mapped to the owner. Elsewhere a console is gated as the gate says.
- A holder of `none`, or a run with no parent session (the schedule started it), has only the owners role above it: the role's members and the mapped console hold it.

A spawned member's run is that member in its session (`agentsAuthorityCallerKind` member, `...CallerId`, `...CallerRun`, `...CallerSession`, `...CallerRecord`). Anyone else is the person at the console, `user-<account>`, and never the owners role. For this authority a console account mapped to an owner (`HUMAN_OWNER_CONSOLE_ACCOUNT`, scope `magic-team`) only sends a confirmation to that owner's channel, a second factor, and only the owner's answer there acts. One account is mapped, unset maps none, and `AgentsToolsAuthorityOwnerAccount` is the one read of it. By the same mapping a verdict only the owner gives (review, held change, proposal) is his own when given at that console (`AgentsToolsPermissionIsHumanOwner`); that grants nothing over another run.

- Members are `HUMAN_OWNER_MEMBERS`, one a line, each an authenticated account, Slack or mail. A console account (`user-*`) is never a member. Unset, the role is the one `SLACK_CHANNEL_HUMAN_OWNER` account.
- `AgentsToolsAuthorityOwnerMembers` drops console accounts and adds no channel: the caller adds `SLACK_CHANNEL_HUMAN_OWNER` beside them, never in place of them.
- `HUMAN_OWNER_QUORUM` holds `<kind>=<rule>`: `all`, `first`, `any-approves`, `any-rejects`, `majority`; `first` where the kind is unnamed. Any other rule is refused, naming kind and word, never carried or read as unset.
- Votes are `<member>=<verdict>`, one per member. A verdict approves (an approving word, a decision's chosen option, a question's text) or refuses. `any-approves` is permit-overrides, `any-rejects` deny-overrides, `all` unanimous with a veto, `majority` more than half. The result is `APPROVED|DENIED <verdict> <member>` (the first such member in member order) or `OPEN`. A rule that cannot be applied returns 1, never `OPEN`: `OPEN` says members have not answered, which a waiter with no timeout takes as no answer at all.
- A role case asks the role, with more than one member and a rule other than `first`. Otherwise, or where the rule cannot be applied, the single-answer path is used.

- Without the authority nothing is disabled: a bare call fails (exit 3), naming the authority and its two options, said on the tool result (`agentsAuthorityStream` out) or stderr, and logged as a grantable refusal.
- `--escalate-wait [--timeout <s>]`: ask and wait. 0 approved and acted, 1 denied, 124 at the timeout, where the request is withdrawn and kept, so nothing acts later.
- `--escalate-enqueue`: first line `PENDING <id>`, exit 0; acted on when answered, by the answer or the pending-collect sweep.
- `--escalate-stop`, with wait: TERM, INT or HUP withdraw the request, exit 130; USR1 leaves it pending (`ENQUEUED <id>`), exit 0. A wait ended by a signal withdraws even without `--escalate-stop`, so no open request is left for a sweep to act on. An answer standing on the record wins over a signal.
- `--timeout` is a whole number and goes with `--escalate-wait`. The parsed words are `agentsAuthorityMode`, `...Timeout`, `...Stop`, `...Rest`.

A refusal grants nothing, so a console person may deny any permission, permission-set or authority request, and dismiss any question, whoever it was asked of. Only approving needs the authority. A review, a held change and a proposal stay the human-owner's own verdict (`AgentsToolsManagerPendingOutcome`). `AgentsToolsAuthorityRefusing` is the one place that says which word refuses. A caller that says its call is a refusal (`agentsAuthorityRefusing`, taken once) is not gated.

`AgentsToolsAuthorityGate` is asked by every operation on another run or its question. Outcomes: `act`, `pending`, `refused`, `denied`, `timeout`, `withdrawn`; `AgentsToolsAuthorityExit` turns them into the operation's code. Order: an approved request of this original (`MDAT_AUTHORITY_REQUEST`, taken once and marked acted, so it lets one action run); the holder; the question's `address-to`; a mapped console confirms in the owner's channel; a verdict only the human-owner gives (`agentsAuthorityForceConfirm`) is always a confirmation. A run with no record here is a session of its own.

A call asks once: asked again for the same action on the same original, it joins the open request, and an enqueued one becomes waited. Where no main loop has swept this host, an enqueued call says so.

## AgentsHarnessToolsBash.include

This include owns the session's `processes/` folder.

- Reports: tracking notices into the event-track thread with no addressee, else the session thread. Still running every MDAT_PROCESS_ALIVE_SECONDS (600; 0 for none); possibly waiting for input after MDAT_PROCESS_INPUT_IDLE_SECONDS (30) of quiet on an unfinished line; the end with its status and last lines. A process the caller stops is not reported as ended.
- A call that returns early is published as a handle whose files point into its run folder.
- Refused before anything runs: a kill by pattern or of a pid the run does not own; a recursive grep or find over a whole workspace, store or source root; a git write over a source tree; an index or cache folder without a Bash grant on it.
- No command runs where the ln, grep and git guards cannot be made.
- Where the workspace does not run from `.local`, an absolute path into `.local/myx/` is rewritten to MDLT_ORIGIN; a relative one is refused from the workspace root.
- A lone foreground call that only reads is answered with the batched form instead of run, except inside BatchTools, in a served call or in an emergency.
- A call is held at its exit while the session is paused. `execute` has its own start check.

## AgentsTools.SessionComms.include

- **One reader a host** (`--intern-session-comms --run`). Its files are in `.local/agents/comms/`, outside every session folder, so an empty look is no session activity.
- Files there: `lock` (`<pid> <start>`), `log` (an event a line), `calls` (read epochs of the last minute, the budget), `pause` (post nothing before it: Slack's Retry-After), `looked/<session>` (`<last read> <gap> <quiet since>`, which a wait reads to stand down), `sessions` (live sessions and threads), `work/<session>` (something left to deliver), `activity/<spawn id>` (last window and lines read).
- A failed post waits as `chat.outbox/<block>.<state>`: line 1 member, identity, method, local id; line 2 why; then the payload, never a token. `retry`: Slack was not reached, posted again. `unknown`: curl failed after it may have arrived. `refused`: Slack said no. The last two are never posted again.
- A console message is `chat.inbox/<name>.msg`: `<from> -> <to>:` and the body.
- A session is read every few seconds while a wait is blocked on it or its chat just changed, else less often the longer it is quiet. Activity is judged against the reader's ring of beat files, so a pass stats and starts nothing per session.
- Started beside the control thread and by the console's inject, never where `MDAT_COMMS_READER` is `off`. It ends on TERM, after `MDAT_COMMS_IDLE_SECONDS` with nothing to do, or when its folder or lock is gone. A dead one is not put back: a wait reads the thread itself.

## AgentsTools.PermissionHolds.include

A permission is `<tool>:<target>`. The tool is Read, Edit, Write or Execute with a path or a `<path>/**` pattern; any other tool name with an optional target (WebFetch with a URL prefix written `<prefix>*`, WebSearch, Agent); `cred` with a secret's name; `spend` with a budget or target.

A member holds one through the first of these layers that has it:

- **human-owner** holds everything, as the name itself, as the configured `SLACK_CHANNEL_HUMAN_OWNER` account, or as the console account mapped to him (`HUMAN_OWNER_CONSOLE_ACCOUNT`).
- **floor**: the tools the origin's `project.inf` declares for every member, and the member's floor rows of the grants index, with its session's own sandbox and this origin's skillset added here.
- **standing**: the member's rows in the grants index, `*` rows unrolled. A write row is every file tool on its glob, a read row the read tools only, a tool row `<tool>[:<target>]`.
- **routine**: the allow rows of the `access-control:` of the routine the session runs, for that session's participants only.
- **set, passed, granted**: grants of a session or a task in the session store, never `once` ones, and those of the member's other runs on the same board item.

No file tool writes in a read-only place through any layer. `cred` and `spend` are held by the human-owner only, unless a session or task grant, or the allows of a routine he maintains, names them. A routine's allow and a session or task grant to Edit or Write a path read it too, never the other way.

Deny rows: the member's own (`project.inf`) win over every layer except a grant of an approved set; a routine's deny rows win over every layer. The session's own sandbox, `input/` and `output/`, is exempt from both.

**Grant scan** (`AgentsToolsPermissionGrantScan`). A grant answering a refusal matches its exact target; a passed or set grant matches by cover. Every grant is the member's own, signed by someone else, and none once revoked. A session grant lives while its store's session runs, a task grant while its item is open, a `once` only in mode `use`, for its own tool. Mode `item-runs` reads another run's session grants, which end as the caller checked, and its task grants; `item-runs-task` the task grants alone.

**Other runs of the same item** (`AgentsToolsPermissionItemRunsScan`). A review return or a resume starts the run again under a new id: what was allowed it for the session holds until the item closes or the coworking session ends. The tracked item's own `access-control:` rows are a set for the run that tracks it, for the members the item takes part in; such a grant prints `planned <item>`.

**Routine maintainers**. A routine changes only with all its maintainers agreeing, so its allows count as approved by them. With `human-owner` among them every entry stands; without, a `cred` or `spend` entry is ignored and any other is honoured only when one maintainer holds it.

## AgentsTools.RoutineLock.include

A routine names its lock document in `routine-lock-document: inbox:<member>:<note>.md`, a comma list where it runs another routine inline. A routine that several members run writes `{{team-member}}` in place of the member, so each holds its own document; the spawner fills it with the member it starts, and the record, the brief and every later reader keep the filled value.

The spawner takes the lock while it starts the routine, or the start fails. It gives it back when the last run of the session ends. Participants never lock or unlock: they write the locked document with `--update-routine-state`, each write committed, and pushed where a remote is set, before the tool returns. A writer that does not hold the lock has its write kept in its own session folder until it does.

A lock is `state: <word>-running`, `session-id:` and `recheck-date:` ahead. A state ending `-finished`, or a passed recheck-date, is free. The date bounds only a holder that died unclosed: a live run's wait puts it ahead again.

With a git remote every take runs one protocol: refuse an unmerged or uncommitted copy, bring the branch level, refuse again, refuse a copy that is not the head's, write, then read the published `session-id` back. A lock that did not reach the remote is removed. Bringing the branch level is a fetch and a fast-forward under the store lock; the store thread's whole sync is asked only where that is refused, or the store lock is held. See also "The advance lock paths: resync, conflict check, and the unlock order".

`advance`, `daily`, `grooming` and `retro` keep standing notes with their own take and close, which the spawner calls: the advance's resync and housekeeping, the daily's `first-today:`, the last-close stamp of the daily and the grooming. A workspace that keeps no team data takes no lock.

## AgentsConsoleShellScript.template.sh

**Harness legs.** `sh-lib/harness/Agents<Name>Harness.sh` that declares `HARNESS_PROVIDER_NAME` is the leg `<name>`: adding a leg is adding that file, and no name in the console changes. The universal core declares no provider name, so the same glob leaves it out. A `-native` name means the vendor's own CLI and wins over leg resolution. `MDAT_<NAME>_HARNESS` points one leg at another file, so one workspace can run a candidate while others on the same tree keep the default: a bare filename in `sh-lib/harness/`, or an absolute path. A relative path with a slash is refused, as it would resolve against the workspace. The file must exist and be executable, checked at the top, or a bad value reads as a leg that is not installed.

**Starts.** `--manager`, and an interactive start with a terminal and no `--cli`, open the manager screen before any CLI is selected, so a workspace with no service, or one that cannot start, still opens it. `--cli-auto` and `--cli-configured` name no CLI. An interactive start of a leg is the screen as well: a leg has no interactive shape, and the root session is started from the screen like any other. A vendor console is started by naming it.

**Access roots.** A leg takes separate read and write roots from the member's grants. With no write flag the core makes writes as wide as reads, so one write root passed alone would collapse every other write while still reporting success. A client flag with no verb gets one set, and falls back to the install fragment `.claude/copilot-add-dir.fragment` where the grants index cannot be read. Fragment roots tagged `own` or `explicit` are trusted; `wildcard` and untagged ones are checked to exist, as a missing root fails the whole spawn.

The run's own sandbox is not named on a leg's flags: the harness appends it after it has taken the roots the system text names, because a path of one run in the system text ends the input token cache there. The sandbox root itself is granted on neither side, as the session tracking file lives in it.

**Member names** are checked character by character against letters, digits, `.`, `_` and `-`, with `.` and `..` refused, never by a bracket range. claude gets the member as an inline agent definition; copilot only where `~/.copilot/agents/<member>.agent.md` exists; a leg resolves the member from its own skill directory.

**Text others read.** Callers decide what an installed console can do by searching it for `--cli)`, `cli-configured`, `MDAT_SPAWN_LAUNCH_MARKER` and `MDAT_SPAWN_PARTICIPANTS`, and the settings reader parses the `DAGC_KNOWN_CLIS=` and `DAGC_VENDOR_CLIS=` lines.

## AgentsHarnessRun.include

The harness's tool dispatcher: argument reading, the announce line, arming, and the run of each call.

**Every call is a task** (`AgentsTools.ToolTask.include`). The call runs in a subshell and the shell waits for it. It returns early with `TASK-ID=process-N` on any of these:

- the caller set `background` or `async`;
- the tool's window passed (`AgentsHarnessToolWindow.include`);
- the caller's `timeout` passed;
- a message for the member arrived in the session chat. An ask is exempt, because that chat carries its answer.

`sync` runs the call to its end with no window. Not wrapped: `Wait`, `ThisSession`, `TaskOutput`, `TaskStop`, `SubagentHandback` and `BatchTools`.

`Bash`, `WorkspaceContextExecute` and the ask tools keep their own `timeout`. It becomes the task's only where the caller names a `timeout_action`.

**Background ask.** The asker's words are measured against the output floor before a task starts. A message over it returns the correction and starts nothing. A call with `pending_id`, `withdraw` or `readback` is measured by its own send.

**Secondary tools** run their tool file sourced in a subshell, so a client it forks ends with the call. `--help-syntax` takes no `--team-member`, because it reads the next word as a name.

**Truncation.** `LC_ALL=C` makes lengths count bytes. Under a UTF-8 locale they count characters, and a long path then passes the byte cap.

**Arming** needs the member's armed file read whole. Read ranges are kept until their union covers every line. A Skill call inside `BatchTools` arms as it would alone.

**Dismissal.** A `DISMISSED` goes into the session chat before it is posted, with both runs. The form is the delivered one, so the floor hands it to the member it names.

## AgentsClientSidesCheck: what it guards

See the check's assertion messages.

## AgentsPromptPrefetchCheck: what it guards

See the check's assertion messages.

## AgentsMemberPendingReplyCheck: what it guards

See the check's assertion messages.

## AgentsManagerTeamMemberCheck: what it guards

See the check's assertion messages.

## AgentsMagicSpawnSessionCheck: what it guards

See the check's assertion messages.

## AgentsSessionAddressCheck: what it guards

See the check's assertion messages.

## AgentsTools.CommsCache.include

One folder per channel for the machine: `.local/cache/comms/<service>/<service>-<id>/`.

- `.state.txt`: `<pulled at> <covered from> <newest>`, the read's head line, and the pull recipe `<how> <target> <member> <as bot>`.
- `.pulling.txt`: the one-pull lock with its epoch.
- `YYYYMM/messages.txt`: one line per message, oldest first, continuations joined by \037.
- `YYYYMM/<ts>.body.txt`: the whole text of a message over the line cap.
- `YYYYMM/<file id>.<name>`: a file a message carried, fetched once.
- `.local/cache/comms/.interest/<service>-<id>`: the channel's last read and TTL. It is deleted at 36 hours, and not refreshed past 48.

A direct conversation's id carries the reading account's user id, `bot` for the team bot. A `client-*` read carries the client account first, because its ids are its own workspace's.

**Waiting.** A reader that misses waits on the folder's fifo `.ready` after adding a line to `.waiting`. The puller writes one character per line. The fifo is opened by the redirection of the read or write alone, since an `exec` would take a caller's descriptor.

**Outbox.** One record a line: session, block, member, identity, method, payload. `why=` and `local=` ride in front of the payload, so older records still parse. The pusher moves the file to `outbox.pushing.txt` and keeps `<sent> <retry-at> <attempts>` in `.push.txt`. A record left for later holds its place.

**Own posts** are stored once as they are posted, tagged `[local: <id>]`. The Slack ts is a second line with the same tag. A read serves one line per tag, and skips an untagged copy of a recorded ts.

A thread folder made by our own post gets a `slack-local-thread` recipe, which no puller polls.

## AgentsAuthorityResolveCheck: what it guards

See the check's assertion messages.

## AgentsTools.ThisSession.include

ThisSession's operations act on the session of the call and take no session, thread or target. Nothing existing is renamed into it. Each is a name of its own over the same machinery: the session chat file, Wait's `chat:` source, the Slack send.

`--get-session-channel-id`, `--post-session-channel`, `--post-tier-message`, `--get-session-thread [--own]`, `--wait-session-channel`, `--get-dispatch-text`, `--get-uninvited-participants`, `--executor-checkpoint-push|-rewind|-exit`, `--idle-wait`, `--state-line`, `--session-floor-remove`, `--set-session-topic`, `--set-session-chapter`, `--list-session-runs`.

**Checkpoint.** A shell call has no hand on the conversation, so it writes `sessions/<spawn id>/checkpoint.request`, read by the harness at the round's end. A native client's run, or a routine that does not allow it, gets a notice with rc 0, so a routine's `push opening` step is harmless everywhere.

**Idle wait.** It waits on the floor, the routine's `input-scan-def:` scans as `scan:` sources, its `wait-sources:`, and the run's own wake marker. It returns to a checkpoint only for a single-participant routine or a run with no routine. Others keep their conversation. It marks the run idle. Open CheckList work is given back instead, except the wait-for-more item. A work duty holding a checkpoint may declare the count of its pending items and carry them across.

**Topic and chapter.** The executor sets them. Anyone else escalates to the executor and up. The topic is `session-comment` on every record, and the thread root post is edited to match where the bot posted it.

## sh-lib/manager/AgentsTools.ManagerSettings.include

- Credentials: printed in one form only (`AgentsToolsCredentialShown`): the first quarter, then `*`. A password inside a URL is masked alone (`AgentsToolsCredentialUrlShown`), in the digest in full only. Which key is a credential is decided in `AgentsToolsManagerConfigKeySecret` alone: what the owner setup catalogue marks secret, and what a harness leg declares.
- `.local` calls those three functions by name through the `secret` row of `sh-lib/config/scope-settings.list`, after sourcing the include that row names. That include must load all three: where one is missing, `.local` prints the value as it is.
- The library loads each other include where its function calls it. The subject readers only the digest uses are the case arms of `AgentsTools.OpManagerConfigDigest.include`; the CLI and main loop readers stay functions, the dashboard reading them too.
- Labels (`agentsManagerConfigLabels`): a row with no group and no key names the subject; with a group and no key, the group. `*` stands for any, a word ending in `*` for every word beginning so. The first row that fits wins, so a row of one key stands ahead of a row for any. A label is capitalised words, more than one; `{words}` is the key's words, `{name}` the key or group as written. `belongs` is `settings` (a user changes it, read at its next use, a row of the changeable settings) or `configuration` (deployed or measured). A description never holds a value, a digit, a path or an assignment. Every key this code prints under its own name has its own row.
- Changeable settings (`agentsManagerConfigSettings`): `read from` lists `environment`, `user`, `system` (the workspace settings file), `team` in reading order; it is saved in the first of `user` and `team`, or in the file its last field names. `takes` is `<value>=<label>,...` or `<smallest>..<largest>`; no value or label holds `,`, `=` or `|`. A setting is here only where the tooling reads it at its next use, a wrong value cannot be saved and no running session breaks. No secret is kept here. An empty value removes the key.
- Not changeable here: the CLI service, the harness tier and the wait round (a round longer than a CLI allows ends the waits of running sessions), and the other seconds of a control thread.

## AgentsSessionControlStartCheck

See the check's assertion messages.

## AgentsSessionControlDeathAnswerCheck

See the check's assertion messages.

## sh-lib/manager/AgentsTools.ManagerScopeAgents.include

- The functions are called by name from `sh-lib/config/scope-settings.list`. `.local` sources this file for the `secret` row, so the credential and settings loads stay at its top.
- A key row's kind is `choice`, `number`, `text`, `tier` or `locked`. What it takes is `<value>=<label>,...`, `<smallest>..<largest>`, `-`, or the reason. No value holds a blank, `,`, `=` or `|`.
- A preset takes the preset parameters, with the lists the preset include holds. The team and a member take the tiers, each `<preset>[:<effort>]`.
- The efforts offered are `agentsPresetEfforts` in its order. A value already held is shown as it is, an older name included.
- A preset that extends inherits the endpoint, and a service with its own endpoint offers none: both rows are locked and edited by hand.
- `HUMAN_OWNER_CONSOLE_ACCOUNT` is the account whose console answers are the human-owner's. The owners role rows name authenticated accounts only, never a console account.

## sh-lib/member/AgentsTools.LibrarianWork.include

- The queue is magic-librarian's inbox, with no store of its own. A request is an `inquiry-*` carrying `update-kind` (document, knowledge or skill), `update-target` and `update-form` (message, text or edit).
- The tooling records `update-target-date` and `update-target-checksum`; a requester never gives them. A request closes into `processed/` with `update-outcome` and `update-result`.
- A text is the whole new skill file and an edit is an old and a new string, each between marker lines of the body. The librarian applies, refuses or closes. A note goes back only where the request asked with `--reply`.
- A skillset write goes to the skill's source copy found through the member registry, never to an install or the HOME skills folder. Only magic-librarian calls it, only while learning is on, and it asks no permission.
- `--doc-drift` compares each doc with the package's newest code file.
- `--queue-ask` opens one pending question whose requester is the librarian: allow runs `--queue-done --apply` from the action kept beside it, deny leaves the request waiting, and an answer to a closed request does nothing.

## AgentsManagerSessionReadCheck

See the check's assertion messages.

## sh-lib/mcp/AgentsTools.InternMcpRequest.include

- Scratch lives under the server's root, `agent-mcp.<server pid>`, in the calling session's output folder where it has one, else `.local/temp`.
- Pace lines go to `schedule/pace.mcp`; the file is counted on a server's first request and every hundredth. The execute tool is left out, its time being the command's.
- The wire lock is never taken from a live holder: the writer may be blocked on a pipe the host stopped draining, so a timeout drops the response.
- Watchdog: it keeps when the call began and signals the group by number only while the leader is still that process. After the TERM it ends what is left one pid at a time. One whose handler was killed hard wakes later with a number that may be another process.
- The root session RootSession keeps becomes `MDAT_SPAWN_SESSION_ID` and its member is read from its own folder. A store-less server sets none of it. The token is not read: serving a session proves nothing about adopting it. A pending mint is waited for up to a minute, then the call is refused.
- Wait and asks: the bound is `MDAT_MCP_WAIT_BOUND` (1700 s, under a client's idle cutoff of about 1800 s). With a progress token a frame goes every `MDAT_MCP_PROGRESS_SECONDS` (60) and the bound is `MDAT_MCP_WAIT_BOUND_PROGRESS` (14400).
- A path tool's request and result summary come back through the `.head` file as their own content part.

## AgentsSpawnEndNoticeCheck

See the check's assertion messages.

## sh-lib/spawn/AgentsTools.SpawnProxySessionThreadOpen.include

- Above `local rootTitle="$sessionCommentKept"`

~~~text
The team-channel root is not the tooling
thread. One short human line, titled by --session-name-or-comment or
else the routine's name and the member -- no id block, no host, no timestamps. That detail
lives in the agent-log-thread's own session start post below.
The root is the session's own post, seeded by the tooling, never a member's
message: it names the session, by its name or comment, else its id, and who
started it where that is known -- the member whose session brings the others in.
Its text is its own template's (sh-lib/templates/session-thread.root.format.md),
and the name, free text a caller chose, reaches Slack as itself
(AgentsToolsSpawnProxySessionRootPost). The thread under it is the participants' own.
Posted where this spawn runs, as its other settings are read: this workspace, so the
token and the conversation are always one Slack's.
The title is the session's own: the one its opening run gave it, read off its records where this run only joins it.
A work-duty's root is posted in the owner's conversation and every other session's in the team's.
~~~

- Above `local rootStack="$routineStackLines"`

~~~text
The frames this session begins with, as its own record will carry them, so the opening post
says the path the session starts on. Read from the session when it already has them.
~~~

- Above `if [ -n "$sessionThread" ] && { [ -n "$sessionJoined" ] || [ -n "$workDutyDispatchFile" ] || [ -n "$openRequestUsed" ] ; } ; then`

~~~text
Recorded at once as the session's, so the member brought in next finds it, and the
session that brought this one in does (session-current, AgentsToolsSessionCurrentThreadFind).
A duty records it for its own session too, which it starts alone and restarts into.
~~~

## sh-lib/spawn/AgentsTools.SpawnProxyClose.include

- A dismissal is the run's own `dismissed` mark in the session store, which its harness reads first, and a `DISMISSED` block in the session chat with ts `-`, which a waiting run reads at its tick. A restart takes a new spawn id and carries no mark.
- `run-process:` is the launched console, which lives as long as the run; `supervisor-process:` is the shell that waits on it, retries a missing handback, posts the end and closes the record. A record is put back only while it is still what was read, three tries at most.
- At a close every open question of the run is read once as the collect reads it. An answer standing there closes the record and goes to the asker's inbox; a permission set naming a board item stays for the item's next run; `kind: review` is about the run, not its own, and is left. The rest are withdrawn.
- A park mark left beside a record an accept settled holds its session in `awaiting-review` for good, so housekeeping removes it; other settled and open records keep theirs.
- A run's end clears the `status` sentence, `condition` or `execution-receipt` by which an open item waits on it. A `met:` or `none:` condition holds nothing; other mentions stay.

## sh-lib/session/AgentsTools.SessionControlDeath.include


The death of a run of a coworking session. Functions only: the operation of the control thread cannot be sourced for a function, and the advance pass asks one of these too.

- What a death is, judged by the thread at its tick: the process of a run gone, its supervising shell gone, its record still open, and no word on the record that it was killed.
- `control/dead` of the session's folder holds a line a death, written whole by the tick alone: `<run id> member=<member> role=<executor|participant> found=<moment>`, then the marks, each added once.
  - `told=<moment>|none`, `asked=<pending id>|none`, `answer=<option> answered=<moment>`, `settled=<moment> how=<word>`.
  - `not=<answer>,<moment>,<item put back in review, or ->,<why>`: an answer that could not be carried out. `asked=` and `answer=` then stand more than once, each read as it stands last.
  - `how=told`: told, nothing to ask, record closed. `how=closed-elsewhere`: another closer closed the record first.
- Where a death stands, by its counts: as many questions as failed answers, a question is due; one question more and no answer more, its answer is awaited; one answer more, it is carried out.
- `control/gone`: `<run id> <epoch>`, when a run whose record names no supervising shell was first seen gone. `control/post.<run id>` is `<pid> <start>` of the one post in flight, `.result` is what it left (`<key>: <value>` a line), `.sent` is what the send of the question answered.
- The record of the dead run carries `death-told` and `death-asked`, so no other closer and no restarted thread says it twice.
- Who speaks: while the thread lives, an unsettled death it keeps is its own, and the advance pass neither closes nor tells that run. With no thread alive the pass closes and tells as before, but never a run whose record carries `death-told`. The thread tells nothing of a run another closer closed first.
- The message is the note of an end in the words of a death (`## run-died`), by the one function that tells every end. None is posted where the question stands in that very thread, nor where the question goes to a person while no member of the requesting session runs.
- The question is a decision, posted as the team bot in the name of the dead member, with a pending-reply record of kind decision carrying the session id. Its words are blocks of the note template (`# Death`), never text in code.
- Whom it asks: the reviewer, where the run works an item and the run that brought it in still runs in its parent thread; every other death magic-coordinator, never the human-owner. The question is posted to the session's event-track thread, else the event-track channel; the place `AgentsToolsSessionControlDeathWork` computes only decides whether a separate note is posted.
- Asked once, whatever ends a try half way: the record carries `question-key: death:<run id>` (`:<number>` when asked again), and a record with that key, open or closed, is the question; `.sent` keeps a post whose record could not be written yet.
- Asked again after a failed answer: the block `question-again`, naming the answer, the reason, the item put back, and, from three equal failures in a row, saying so first. The tooling retries no answer by itself.
- The answer is read only by `--intern-op-escalation-read`.
- `resume` and `fresh`: the record is closed, the item put into review from whatever state the close left, then returned (`--intern-op-review-return`), which restarts the member. Nothing starts while a process still runs as the replaced run; where the item already names a newer live run, the answer was carried out. A restart that failed after the return puts the item back in review, so every option of the next question works on it.
- `close`: record closed, item closed as not accepted. `kill`: every live run of the session killed from the console path, record closed.
- The review wait limit holds while a death question of the session is open, and counts from the close of the last one.

## sh-test/session/AgentsSessionCommsCheck.test.sh

See the check's assertion messages.

## sh-lib/harness/AgentsHarnessSpawn.include

Agent spawns, dispatch records, task output and stop, work duty. Sourced by the harness, definitions only.

- A handle is a session id (as ListAgents prints) or a dispatch item filename (as the Agent result names it); nothing mints an identifier of its own.
- With `every`, `AgentsHarnessDispatchItemPath` chooses nothing for its caller: `file <path>` for a filename; for an id every item that names it, in board order: `own` (its spawn-id), `sole` (its session-id, no spawn-id, written before the two were split), `shared` (its session-id, another spawn-id: a participant).
- A spawn is always made with `--dispatch-doc:create`: that item carries the session id TaskOutput resolves and TaskStop acts on. A helper with none can be neither read nor ended by them.
- The brief goes in on stdin, never argv. The output goes to a file, never a capture: the operation backgrounds a child, and a capture returns on pipe EOF.
- The session that spawns is the coworking session; the proxy decides which, and the first helper opens its thread.
- A process runs as a spawn only by its own `--session-id` or `--resume` word matched whole; a line that merely holds the id is none of it. `ps -ww` keeps a long CLI line from losing the id.
- A stop signals the run asked for and all it started, to any depth, never another spawn or its supervising shell. A member may stop the run it stands under.
- An id that items name only as the session they joined is refused with those items listed; one that no item and no spawn record names is not reached.
- A stop keeps what it signalled with when each began; what is left is read by those processes and the run's walk, so a child that ignores TERM is still named, and a pid begun at another time is never signalled for the first. What remains is kept in the run's store for the next stop or kill.
- A signal delivered is not a process ended: STOPPED is said only after the process list is read again.
- TaskOutput's outcomes are worded so they cannot be read alike: a window that ends is not the session ending, and an empty log is not a session that produced nothing.

## sh-test/config/AgentsTempNamesCheck.test.sh

See the check's assertion messages.

## sh-test/member/AgentsRetestQueueCheck.test.sh

See the check's assertion messages.

## sh-test/team-data/AgentsRegistryRowsDiffCheck.test.sh

See the check's assertion messages.

## sh-lib/harness/AgentsHarnessToolsFile.include

The file tools Read, Write, Edit, Glob and Grep. Definitions only.

- A line range is the only way past the byte cap, so it states what it showed. Read passes numbered, Skill does not.
- The served path's image side file comes from `MDAT_MCP_RESULT_IMAGE_FILE`; the model path stages `mime<TAB>base64` in the run's scratch only for a preset whose model takes images.
- A MAGIC.md changes through `DistroAgentsKnowledge --magic-section-upsert` alone; Write and Edit refuse it by name.
- A skillset file changes by its maintainers' agreement and magic-librarian writes it; the root coordinator writes under the human-owner's grant; a member's inbox folders stay its own.
- Edit's uniqueness is required: a silent first-of-several substitution is unrecoverable, and identical lines are common. It reads the whole file itself, so it changes a file too long for Read.
- Writes replace by rename; edits work on scratch texts under the lock and reach the file once.
- Glob uses `find -L` because a glob cannot recurse and an unmatched one expands to itself; `date -r FILE` reads an mtime the same way on all three platforms; a slash pattern is matched against the root-relative path as an anchored ERE passed in ENVIRON.
- Grep keeps `-D skip` for fifos in a walk; `--include` takes no braces, so one `{a,b}` group becomes one `--include` per branch; with `-o`, context is dropped because BSD and GNU differ there.

## sh-lib/common/AgentsTools.LocalLock.include

The one local lock primitive: the harness's per-target write lock, the board's Decisions, the duty dispatches and the service threads take it. It is local to this host; nothing in it coordinates two hosts.

- A lock is a file `$MMDAPP/.local/agents/locks/<key>` whose text is the holder's pid. `set -C` makes it and never writes over one already there, so there is never a lock without a holder.
- `AgentsToolsLocalLockTakeInto <variable> <key> [tries] [label]` fills the caller's variable with the lock's path, empty where not taken. The caller hands that path to `AgentsToolsLocalLockGive`, so a lock taken while another is held never loses the first.
- The holder written is the taking process. Every subshell of one bash shares `$$` (bash 3.2.57 has no `BASHPID`), so a take at a shell's own level and one in a subshell write different values.
- A lock whose holder is gone is claimed by renaming it to a name of the breaker's own, made by `mktemp` and never from `$$`: two breakers in subshells of one shell share `$$`, and one would remove what the other had just moved. Only one rename of one path succeeds. The breaker that moved the dead lock takes the next pass free, because the state it tested is gone, so the loop still ends; anyone else spends a try.
- A fresh lock moved by mistake, taken between the read and the rename, is recreated for its holder.
- Two older forms are cleared on sight: a directory, and a link whose target is the pid.

## sh-lib/session/AgentsTools.SessionChat.include

The session chat file and its one reader. The session comms channel, though it is a Slack thread, is recorded in a file of the session's folder and served to members from it.

- **One file a session**, since the tooling keeps one message record per session, never one per thread: `$MMDAPP/.local/agents/sessions/<session>/session.chat`, the session being the team session (`MDAT_SESSION_ID`) of a run, else its spawn, else the client's own (`AgentsToolsSessionChatKey`, the chain `AgentsToolsSessionCurrentThreadFind` reads `session.thread` by). Its name is the one constant `agentsSessionChatName`; the index and the pointers beside it are named by it.
- **A message is one block**: a header line `<iso-time> <from> -> <to>:`, then the body in a format based on the source's own (Markdown where it matches, else the source's format, such as an email's HTML), then a blank line. A body line that reads as a header is kept one space in (`AgentsSessionChatBody.awk`), so only a header line begins a block. From is the sender as the team knows it, never the bot account; to is comma-joined, `all` where it names none.
- **The index** `session.chat.index` has a tab-separated line a block, in file order: block number, Slack ts or `-`, `<conversation>:<thread>` or `-`, origin, line of its header, seen. A sent message is recorded before it is posted (`AgentsToolsSessionChatSend`), so it has no ts until Slack takes it (`AgentsToolsSessionChatStamp`).
- **Origin**: `own` the run's own send; `slack` read from the thread; `history` there before the run began, never new to a floor; `reply:<member>` a reply to that member's post; `console` the console's message to a session with no thread; `printback` the root-native printback channel's, conversation `printback:<session>`, which never opens a thread; `delivered` sent into this thread by another session (`AgentsToolsSessionChatDeliverCopy`); `notice` a background notice of the spawn proxy; `dm:<member>` an imported direct message, delivered to that member's floor alone.
- **Seen** is the members whose own Wait delivered the block, comma-joined, `-` for none. The notice digest marks a notice there too, so it surfaces once.
- **A floor never delivers a `notice` block**: the next foreground call's digest surfaces it as one line and marks it (`AgentsToolsCommsPrintbackNoticeDigest`).
- **The pointers** `session.chat.pointers`, `<reader><TAB><value>` a line, keep where a reader has got to: `read:<member>` a member's floor (last block read), `import:<conversation>:<thread>` when the thread was first read in. A member with no pointer gets one at the end of the file at its first read.
- **A member's own pointers** are in `member-pointers/<member>.pointers`, read and moved by every session of the member: a member holds one duty session, and a pointer per session would hand one message to two runs. The exception is the session-thread macro, kept in the session for each participant: `import:`, `topup:`, `read:`, `remove:`. A collect's key names its member second (`collect:<member>:<source>`), every other last. A member's position only goes forward; a value that is no position (a scan's `<cksum>-<size>`) is replaced as given. A pointer not in the member's file yet is read from the session's.
- **The floor** (`AgentsToolsSessionChatFloor`) is what a run's tool returns and Wait deliver from the pointer forward (`AgentsSessionChatRead.awk`): the executor gets every message of its thread (with no thread, its `local` console message), a participant those that tag or mention it, every run the replies to its own posts, and the session's printback message either way. It reads the file and no network. A block with no ts is a post not yet made: a floor does not pass it for five minutes at most, until it has a ts or its conversation reads `refused` or `unknown`. A printback block is no post and is read at once.
- **The floor's own outputs**: `agentsSessionChatNewest` is where the pointer moves once delivered (`AgentsToolsSessionChatDelivered`); `agentsSessionChatFilter` (words `me`, `here`, `any`) reads the session thread by those words in place of the floor's rule, the pointer then stopping before the first owed block they passed over, and `agentsSessionChatSeen` naming blocks delivered beyond it. A session with no session thread but a tooling thread (the `track` kind of a root-harness session) reads its own blocks back through that thread. A delivery also moves a live wait's floor for the same thread (`wait/state`), so it is not read twice.
- **Filled by** the write path, the root-native printback kind, and whoever reads the thread or a reply from Slack (`AgentsToolsSessionChatImport`): a run's Wait and the communications reader (`AgentsTools.SessionComms.include`), which also posts what could not be posted when sent. A thread's first import treats messages at or before the run's launch as history.
- **Writes** take the session file's one local lock for one append, stamp, import or pointer. An append and an import go through the chat writer thread where it is on (`AgentsTools.SessionChatWriter.include`), with the locked write as the thread's own hand and the fallback. The request of an import carries the rendering's absolute path and the caller's launch marker, which the thread does not have.
- **A stamp and a pointer are written directly**, not through the thread. A stamp lies on the delivery path of a Wait's chat probe: through the thread, its first request in a workspace starts the thread inside the probe, which then misses its bound (`AgentsThisSessionCheck`, `--to-@any`: 7 s of a 5 s bound). An ask costs five processes against the direct write's three.
- **A stamp is one appended line** in `session.chat.stamps` (`<block> <ts> <conversation:thread> <seen>`, tab-separated); the index is never rewritten. The reader's view (`AgentsToolsSessionChatResolve`) lays the stamps over the index: the last stamp of a block wins on ts and conversation, every seen line adds its member. That view is kept as `session.chat.resolved` and made again only unless newer than both the stamps and the index.
- **The waiting marker** (`AgentsToolsSessionChatWaiting`) tells the communications reader a wait is blocked on the session: it is fresh for 15 s and touched at most every 5 s. The reader keeps its last look in `comms/looked/<session>`, outside the session folder, so a look that finds nothing is no activity of the session.

## sh-lib/harness/AgentsHarnessCheckpoint.include

Snapshot and rewind of the model path. Sourced by the model path of `AgentsUniversalHarness.sh` next to the kept context, never by a served call.

- **A snapshot** names the conversation at a turn boundary (the end of a round once every tool call has its result, or the start), so a rewind never leaves a tool call without its result. It is a record (name, kind, message count, checksums of tools and system text, time), not a copy: the messages before a boundary are a prefix of the array, which only grows between rewinds.
- **Kinds**: `count` is the first `<count>` messages. `init` is the armed state of a run with a prefetch: system text and the first message with the prefetch block and no task yet, rendered again by `AgentsWireInitMessages`, so the next request is byte for byte the first through the prefetch block (the input token cache).
- **The stack**: a held name is replaced; a rewind to a name drops those taken after it; `exit` drops all. The tooling marks `armed` itself (at the start of a prefetched run, else at the end of the round of the arming read). Any other is asked by the run's executor (`--executor-checkpoint-push`), which only writes a request: its call is a shell command with no hand on this process's array. Requests are read in order at the end of each round, after the dismissed-end check.
- **A rewind** puts the array back, adds the dispatch as the next input, opens a new leg of the kept context (the transcript has rendered the old rounds) and says so there. Tools and system text are untouched. Only the conversation returns: files and sandbox stay as the run made them. A snapshot whose tools or system text differ is still returned to, with a line saying the cached prefix differs.
- **The input of a rewind** is its dispatch (`--executor-checkpoint-rewind --from-stdin`, kept in `checkpoint.dispatch`) or the arrival of an `--idle-wait`. For `count` it is a user message after the snapshot's; for `init` it is the task, a blank line and the input, built from the start task (`harnessCheckpointTask`), never from the last return's block, so repeated returns do not grow.
- **`--idle-wait`** is a request too: `idle <timeout or -> [signal] [pending=<n>] [<source> ...]`. The wait is made at the end of the round, in this process, through the Wait tool's own function, so dismissal, seat and review limit are the Wait tool's and the model spends nothing meanwhile. Its sources are the routine's declared scans and `wait-sources:` words; a session's wait always holds its floor, and with no scan the floor alone is named, since a bare wait takes the team channels. A request after an idle one in the same round is dropped.
- **The keepalive**: a session's wait comes back quiet at its service round, a little before the model's prompt cache expires. With no bound named or set for the run, the conversation returns to its checkpoint (`opening`, else `armed`) with a keepalive text, so the next turn refreshes the cache from the cached prefix. A named bound, a run wait timeout, an error, a dismissal or a never-read source return nothing: the model gets it as a message. A run that only signals is not woken. `MDAT_HARNESS_MAX_QUIET_ROUNDS` quiet rounds in a row end the idling.
- **A forced idle wait** (`harnessIdleForce`, the wait made for a plain reply of a work duty) returns to the held checkpoint whatever it came to, a dismissal excepted, so every loop ends on the same cached prefix.
- **A scan seen before the wait starts** (`AgentsHarnessIdleSeen`): a duty's scan differs by its own cycle's work, so where a wait returns in its first poll round on declared scans alone, the model gets the new lines (`AgentsToolsInputScanReportNew`, against the view copied before the wait) and its conversation is kept. A third such return in a row rewinds as any arrival does. A report with `# ready: <N>` above 0 is an arrival whatever its lines.
- **Every cycle of a duty starts on a scan taken for it**: a return and a restart in place take the routine's scan again (`AgentsHarnessScanFill`) and end their text with it. No scan is taken where the arrival carries one from the same wait, or where nothing arrived. The scan is read by the Wait with `MDAT_SCAN_FORCE` (the report counts as news whatever the pointer holds) and `MDAT_SCAN_SEED_QUIET` (no Slack collect, so the next look does not return on it).
- **A duty's open list items are its next cycle's input** (`AgentsHarnessIdleOpenRewind`): where an idle wait of a work duty holding `opening` or `armed` declares the count of open pending items and the routine state note was written this cycle (`routine-state.written`), no wait is made and the conversation returns with those items. With no count, a wrong count, no state note or an item in progress, the items are given back with one sentence on what to do. A duty is not returned twice in a row for the same open-items text.
- **A duty comes back on new code at a rewind**: where tooling code is newer than the process's start (`code.stamp`), a work duty about to rewind executes the harness again in place (same process, session, arguments) with its start task, the input of the rewind passed in a file as that of its first cycle. Not in an emergency, and never a dismissed run. The check is one `find`, made only at a rewind.
- **Files**, in the run's session folder: `snapshots` (the stack, a tab-separated line each), `checkpoint.request` (`push <name>`, `rewind [<name>]`, `exit`, `idle ...`), `checkpoint.dispatch` (a rewind's input, whole). Nothing here is team data.

## sh-lib/settings/AgentsTools.Preset.include

The presets of the CLI services.

- **A preset** is one settings block, the scope `preset-<name>` (`.local/.agents/preset-<name>.agent.env`), a sibling of the member and magic-team scopes: read by the same setting reader, listed by the same digest, edited by the same operation, which asks `AgentsToolsPresetWriteCheck` before writing into one. No second store or setter. Names are lower-case. No value is ever printed, a refusal included: what was given may be a pasted secret.
- **Keys** (`agentsPresetKeys`, described in `AgentsTools.OwnerSetupOptionSpec.include`):
  - `PRESET_EXTEND`: the preset inherited from. Own values stand ahead of inherited ones, but the CLI service of an extending preset is the inherited one and is not editable.
  - `PRESET_CLI_SERVICE`: with no extend, one of `agentsPresetCliServices`.
  - `PRESET_ENDPOINT_URL`: https (http only for 127.0.0.1, [::1], localhost); unset is the leg's own.
  - `PRESET_MODEL_OR_MACRO`: a macro (low/easy, normal/default, high/hard) or a model name.
  - `PRESET_MODEL_TIER` (low, normal, high), `PRESET_ROUTES` (session, plain-agent, both), `PRESET_ORDER` (lowest taken first).
  - `PRESET_EFFORT`: unset sends no effort; none is a level of its own; low, normal, high. Older `default` and `hard` are still taken as normal and high.
  - `PRESET_INPUT_CACHE_TIME`: 5m or 1h for the Anthropic wire's cache markers; unset takes the wire's split.
  - `PRESET_CONTEXT_MAX_SIZE`: the restart threshold in tokens; unset is the service window less its output maximum.
  - `PRESET_EXTRA_SPAWN_LINE`: one line only the human-owner writes, put into the dispatch; no member is shown its origin.
  - the credentials of the CLI service, under the names the CLI reads (`AgentsToolsPresetCredentialKeys`).
- **The write check** refuses: a key outside the block's own and its service's credentials; a `PRESET_*` key outside a preset; an extend of itself, of a missing preset, of a loop, or beside an own CLI service; any member-session write or delete of the extra spawn line. A credential's value is never read there. For `--upsert-from-stdin` it reads the value and keeps it in `agentsPresetStdin`, with `agentsPresetStdinTaken` set, for the writer. `SPAWN_CLI_SERVICE` is no setting any more; an old line may be deleted.
- **Tiers**: magic-team and optionally each member set `SPAWN_TIER_LOW`, `_NORMAL`, `_HIGH`, each `<preset>[:<effort>]`; one `SPAWN_TIER_NORMAL` in the team is the minimum. A spawn asks `SPAWN_HARNESS_TIER` (light, normal, heavy; none is normal). Light is the leg's light model, normal its main model, heavy its main model with effort high; a preset is resolved to one of those here, so the harness gate is not widened.
- **Choice** (`AgentsToolsPresetChosenLine`, the one implementation of the fallback, which the console reads too): the member's setting of the tier, the team's, the member's normal, the team's normal. The spawner exports it as `MDAT_SPAWN_PRESET`; `-<service>` means the caller named a CLI service, so the spawn is no preset's and only that service's credential is answered, from the first preset block holding it.
- **The overlay** (`AgentsToolsPresetOverlay`) answers reads of magic-team's spawn settings from the spawn's preset: rc 0 answered, rc 1 not a preset's matter, rc 2 a preset applies and cannot be read, so nothing runs on wrong credentials. A credential is answered by the preset alone, only one its service reads.
- The paying workspace (`SPAWN_SETTINGS_WORKSPACE`) holds the team's tier settings and presets; a member's own are in its scope here.
- **Plain agent**: of presets routed `plain-agent` with a model tier at or above the task's and a context that holds the dispatch, the lowest tier, then the lowest order.
- **Credential keys** are read from the leg's `HARNESS_CREDENTIAL_NAMES` line, evaluated alone in an empty environment so an expansion gives its default; words that are names are the keys. A leg file name matches the service lower-cased, or with camel words split by a hyphen. `-native` services take their leg's.

## The report tools: one send, and routing that is the tooling's

`sh-lib/harness/AgentsHarnessReports.include`.

- SubagentHandback, ReportFindings, PushNotification and Artifact are SendMessage with a fixed shape, over one send (`AgentsHarnessFormalSend`). Each body is the block of its own name in `sh-lib/templates/report.post.format.md`.
- Fields reach the template as `ASKP_F_<slot>` and are placed by position, never read as a pattern or a format. A field with no value leaves its label out: a label over an empty value says the writer considered the field and had nothing.
- Where a handback or a report goes is the tooling's, from the run's spawn record (`AgentsToolsRunRoute`), whatever `to` the run gave. It never enters a direct conversation, except that of the message its run was started for, where that person is the human-owner or a client contact.
- A public-tier session sends nothing to a team store, its report included.
- A handback is refused while a parent's CheckList item is open, while `checklist_pending_count` differs from the other open items, and where it claims an apply without `<place>:<path>` and a read-back.

## What a session control thread calls a death, and what AgentsSessionControlDeathCheck holds

`sh-lib/session/AgentsTools.SessionControlDeath.include`, held by `sh-test/session/AgentsSessionControlDeathCheck.test.sh`.

- A death is a run whose process and supervising shell are both gone, whose record is open and carries no word that it was killed. It is one line in the session's `control/dead` (id, member, executor or participant, when found), written once, and the state reads `member-dead`.
- No death: a run its supervising shell is still closing, a run that lives, one resumed for its handback, a closed record, a run the console killed, a run a pause holds, and a run parked on its handback or dismissed after giving one, whose record is closed as an ordered end.
- A record naming no supervising shell is given `SESSION_CONTROL_CLOSING_SECONDS` from the moment its process was first seen gone, kept in `control/gone`, which outlives the thread.
- The thread stays while a death is not settled, and asks once: one decision question as the team bot, with four options. It goes to the member that brought the run in where that member still runs in the session it reports to, else to magic-coordinator in the dead run's own session thread, else in magic-team, never to the human-owner.
- A post that fails is tried again and asked once. A post that hangs holds no tick and is ended at its bound. A death the thread told is told by no other closer.

## What AgentsManagerScreenConfigurationCheck holds

See the check's assertion messages.

## What AgentsManagerScreenPendingCheck holds

See the check's assertion messages.

## What AgentsManagerScreenLaunchCheck holds

See the check's assertion messages.

## What AgentsHarnessAskOwnerAboutCheck holds

See the check's assertion messages.

## The machine's retest queue

`sh-lib/member/AgentsTools.RetestQueue.include` holds the one retest queue of the machine, `~/.agents/magic-team/retest-queue`, with `waiting/`, `running/`, `done/` and `drain.lock/`. It backs the `--retest-queue`, `--retest-drain` and `--retest-result` operations and runs nothing at load.

- A request names tests, or changed files. A changed test is covered by itself. Any other file is covered by the tests that name its package-relative path or its basename. A file no test names runs nothing, and the result names it: it never widens to the whole suite.
- A drain takes everything that waits as one batch. Where any request was made with `--wait`, the batch is those alone. In a copy, the request with the fewest tests runs first.
- A drain's run waits its turn in the machine's line for as long as it takes. `MDAT_RETEST_LANE_WAIT` shortens that.
- Only a drain's own run is given the queue's waiting folder and lock, so it can stop at a check boundary for a narrower request. What it did not reach returns as a request of its own, and the first one answers `YIELDED`. A batch folds in what waits for up to ten rounds a copy.
- The run stands in its own process group, recorded in the lock with the time its leader began. `$!` of a backgrounded pipeline is its last member, which signals no group. A drain that ends, or one that finds a dead drain's lock, signals that group only while the pid is still that process.
- The state line is `waiting=<n> oldest=<n>m holder=<alive|stale|unknown|none> done=<n>of<n>|none`. The oldest request is the first by name, because a request id begins with its UTC time. `unknown` is a probe that could not look. `done` is read from the folder of the run in flight only.
- A finished request is kept seven days.

## What the apply tool's verbs do

`sh-lib/schedule/AgentsTools.ApplyTool.include` serves `DistroAgentsTesting.fn.sh --apply-tool`.

- The scratch holds `changed-files.txt` and `apply-order.txt` (the changed files, `<namespace>/<package>/<relative-path>` a line, definitions before callers), `base/` (live's text of each marked file as the change began), `source/` (this work's files), `packages.txt` and `levelled.sums` (the checksum of each file `level` put there).
- `mark` records a file's base and lists it. It refuses a file whose scratch copy is not live's text now.
- `level` brings the scratch packages level with live. It looks only at what one itemized rsync dry run names, with the source sync's excludes. A file both live and this work changed is a conflict. An unmarked file somebody edited is refused and kept. A file gone from live is removed from the scratch only where a level put it there and it is unchanged.
- `plan` is read-only. It names each file as new, at its base, or moved, and whether the three-way merge is clean and exact now.
- `apply` takes `$MMDAPP/.local/temp/live-apply.lock`, stages every file beside its live place, then puts them in place one at a time, each compared with its snapshot right before. Writes go first and removals last. Each step lands in `applied-steps.txt` as it is made, so a stopped apply is run again.
- A file on live keeps its own mode: rsync without `-p` renames into place. A new file takes its scratch copy's mode. What lands carries the time it landed, which kept indexes read.
- The grant gate asks `AgentsToolsPermissionHolds`, the question every other gate asks. A console human is not refused.

## What AgentsManagerScreenTableCheck holds

See the check's assertion messages.

## What AgentsHarnessPermissionProjectCheck holds

See the check's assertion messages.

## What AgentsManagerScreenKillCheck holds

See the check's assertion messages.

## What AgentsHarnessCheckpointCheck holds

See the check's assertion messages.

## --spawn-session: starting a routine's own initial members

`sh-lib/spawn/AgentsTools.SpawnSession.include` starts a session and its initial members in one call, each with the routine's own automatic brief.

- Exactly one of `--routine <selector>` or `--routine-default`. The routine is resolved once, so every member carries the same file.
- With no member named, the routine's executors line is the roster. A line that names no spawnable roster is refused.
- Every member is checked before the first starts. The invitees are never spawned here.
- The first spawn starts the session and the rest join it. A coworking session also seats `magic-coordinator` first.
- A `<type>-*`, or two or more members without `--participants`, partitions the run: one session per member and scope under an agent-less parent, whose detached watcher starts the queue up to `--workers` and closes the parent.
- At the limit of runs a start is queued, never refused. Duty, join and emergency starts pass.

## The session transcript and the reply layer

`sh-lib/session/AgentsTools.SessionTranscript.include` writes one transcript per spawned session in the team data, `audit/YYYY-MM/session-<startUTC>-<member>-<sid8>.log`, rolled to `-part2.log` and on at 8 MB. It is found from the session id through `.local/agents/sessions/<sid>/transcript`.

- A line is `<ISO UTC> <KIND> key=val ... [-> outcome] [| "comment"]`, a body as `> ` lines. The tool line comes from `AgentsSessionTranscriptFormat.awk`.
- Commits are made at milestones and on a time bound, never per line.
- The call path starts no process for its time: `date` is read once a minute.
- Reply layer: a result over `agentsReplyLongBytes` is kept in the session's `results/` and the reply names it, with its closing lines last. `Skill`, `ToolSearch`, a ranged `Read` and a `Read` of a kept result are never kept. The limit is 4096 because a result in a run's context is re-read on every later turn.
- Beside every result go the local date and the new floor messages of the session chat file. Neither is inside the result, and neither makes a network call.

## What AgentsHarnessAskCheck holds

See the check's assertion messages.

## What AgentsReviewPromptCheck holds

See the check's assertion messages.

## What AgentsUpdateRequestsCheck holds

See the check's assertion messages.

## What AgentsToolingTextTemplatesCheck holds

See the check's assertion messages.

## What AgentsPendingReplyCollectCheck holds

See the check's assertion messages.

## The dispatcher DistroAgentsTools.fn.sh: order, lists and gates

`DistroAgentsTools` in `sh-scripts/DistroAgentsTools.fn.sh` decides in a fixed order: the cheap-start operations, the front table, retired names, `--mdat-output-format`, the common option set, the member's skillset, the context, the family caller checks, the team data gate, then one arm per operation.

- The service threads (`--intern-session-control`, `--intern-session-comms`) and the session list reads source their own include alone: they are started often and read none of the setup.
- `agentsToolOperations`, in the `--mdat-output-format` branch, lists the operations that answer a harness or MCP tool as one JSON object. The tool files' own are in `agentsFrontJsonOps` (`sh-lib/harness/AgentsContext.FrontTable.include`). `AgentsBatchToolsCheck` reads the list out of that branch and holds both to the words the harness runs.
- `agentsTesterOperations`, in the `--tester-*` arm, is one line so that the space-bounded test matches every name. `AgentsTesterFamilyCheck` reads it out of that arm and holds it to the testing tool's help.
- The input scans, the collectors, the schedule, ingest and commit threads are the tooling's own: no agent calls them.
- A write that reaches the team data without passing the gate here asks the gate itself where it writes.

## Document validation: the rule sets written as code

`sh-lib/team-data/AgentsTools.DocValidateRuleSets.include` holds the kinds whose rules are code: `routine` (`magic-team/contracts/routine.contract.format.md`), `document` (a document against itself) and `epic` (`magic-team/contracts/epic.contract.format.md`, `AgentsEpicCheck.awk`). A team-data type, `<store>-item.<type>`, has its rules in its contract (`AgentsTools.DocValidate.include`).

- The operation is `AgentsTools.InternDocValidate.include`. A caller that needs a verdict calls the rule set, never the operation.
- `routine` and `epic` rows refuse, `report-` rows do not. Every `document` row only reports. The validation is read-only.
- A board item cited by a document is asked through the function named in `agentsDocValidateBoardAsk`: the validator is below the board. With none set the citation is reported unchecked, never as clean.
- `cache-prefix: armed` caches the member's armed floor alone, `routine` adds the routine's own text for a routine that runs often. A work-duty is `armed` and carries its routine in its dispatch.
- A routine naming a `--executor-checkpoint-*` operation is single-participant: a rewind returns one member's conversation.

## What AgentsHarnessPermissionCheck holds

See the check's assertion messages.

## What AgentsHarnessEscalationEdgeCheck holds

See the check's assertion messages.

## What AgentsManagerScreenPaneCheck holds

See the check's assertion messages.

## What AgentsLocalAiCheckParse holds

See the check's assertion messages.

## What AgentsSessionPrintbackDismissalCheck holds

See the check's assertion messages.

## What AgentsSpawnSessionThreadCheck holds

See the check's assertion messages.

## What AgentsInquiryAnswerCheck holds

See the check's assertion messages.

## The Slack probes of a wait

`sh-lib/wait/AgentsTools.MemberWaitSlack.include`. Slack is read through the team's own read operation only, so the credential never reaches argv.

- A target with a `:` names one thread, and renders the answers in it only: a reply from an addressed party, or a reaction on the asker's own message. No message text decides it, so a session's own post never satisfies its wait.
- A bare conversation is read from the floor forward, and only what is strictly after the floor is kept.
- A source that names a person is every direct conversation with them the member posts in, the member's own and the team bot's, each behind a `# in <conversation>` line. From the bot's only what the person wrote is kept. rc 0 read, 1 no person (read it as a conversation), 2 neither read.
- A source with nothing new is not written. The remembered keys hold one entry a source file, the newest.
- `AgentsWaitTaggedPart`: `<what>` is `mentions`, `dm-mentions` (no session-thread drop touches a DM) or the other party's account. An eighth word is an FYI note: each row carries `[fyi: <note>]` after the sender and a `# fyi:` line stands before the part. `AgentsToolsInputScanReportEmpty` tells a message of no work by that mark.

## What a wait returns

`sh-lib/wait/AgentsTools.MemberWaitResult.include`, the last part of the `--wait-for-input` arm.

- Burst settle: a person sends several lines in a row, so after a Slack arrival the Slack sources the round reached are re-read after a short settle, again while more keeps coming, up to `MDAT_WAIT_SETTLE_ROUNDS`. A re-read that fails keeps what was read.
- What a RECEIVED result carries is committed once, before its first line is printed.
- The seen reaction (eyes) goes on every message handed over, by a Wait or a collect (sketch 12.3); a call that keeps no state is left alone. A failed reaction is an error line and never stops the wait.
- Every account outside the team that wrote carries who it is, from the contact store, asked once each, at most eight a source. One with no record is recorded on contact from the Slack profile; the recorder keeps its state in globals, so it runs in a subshell. The human-owner and the team's own posts are never marked.

## What AgentsManagerScreenMembersCheck holds

See the check's assertion messages.

## What AgentsHarnessAskForgedMarkCheck holds

See the check's assertion messages.

## What AgentsClientCallerCheck holds

See the check's assertion messages.

## Skillset links that point elsewhere

`--install-skillset-symlinks`, a slot that resolves outside this workspace and its origin.

- `same` (identical content by another path): a member or rules entry this workspace itself bundles. Presence here is what `AgentsToolsMemberWorkspaceResolve` reads, so this workspace registers its own row from its own bundled path; the slot is left as found.
- `rigown`: a rig has one workspace per machine, so such a link is the rig's own skillset (`AgentsToolsInstallRigOwnSkillset`), not another workspace's copy: kept, registered from the rig's own copy, no warning.
- `ours` (content differs, one of our workspaces registered the member into this shared root): relinked.
- A target ending in `skillset/magic-team/<member>` is a stale link of an old root of this machine, relinked as `ours`; kept, it leaves an install that never converges. Anything else warns and is not claimed.

## What AgentsSessionControlKillRequestCheck holds

See the check's assertion messages.

## Member discovery

`AgentsToolsInstallScanMembers`, for `--install-skillset-symlinks`.

- `ListDistroProjects` and `ListDistroDeclares` run in-process: a spawn drops `MDSC_*`, re-detects its input spec and lands on a cache that is not there. The index tier is set to source here: with no tier selected the scan reads no index, and a lagging cache drops declares.
- A scan that selects no project is no error. A deployed rig holds its tooling in `.local` and its members in the bundled skillset, so discovery is trusted from that skillset, and removal still takes only what a scan positively found. With no bundled skillset it warns and removes nothing.
- An empty member set is never read as every member gone.

## VS Code folder links

`AgentsToolsVscodeFolderLinks <workspace> <authoritative path> <slot> <context> [also-root]`. The workspace root is never a VS Code folder, so what VS Code reads per folder reaches it only through a `<folder>/<slot>` link in every folder the generated `.code-workspace` lists.

- A dangling link is reclaimed, a link already to the path is kept, and a link elsewhere or real content is reported. Nothing outside the workspace is touched.
- A non-empty fifth argument also links the slot into the workspace root, for a target read from there whichever folder is open (`start.sh`'s `--extensions-dir`).

## Which copy holds a skillset slot

`AgentsToolsInstallSlotClaim`: a slot that already links to another copy of a member.

- `claim`: this workspace holds the member in its `source/` and the link reaches an installed copy (under `<workspace>/.local/myx/`): the slot is relinked to the source copy.
- `keep` (user-home scope): the link reaches another workspace's source copy. The link stays and this workspace registers its own copy. An installed copy never takes a slot from a source one; a second source copy is one WARNING naming both.
- Nothing for any other slot.

## The DeepSeek Harness home patch

One `- insert:` row in `$HOME/.dsh/cordis.patch.yml`, the file DSH applies over every profile, so every chat of the workspace reaches the `myx-distro` MCP server with no preset chosen. A machine with no DSH home is no error.

- No YAML reader runs: a tool that may be absent must not decide the result. The row is plain block YAML with single-quoted values, between managed markers, so a second run leaves the same bytes.
- A hand-installed row with the one id `myx-distro-mcp` is adopted.
- The row names a plugin, so the desktop profile must carry `@deepseek-ai/dsh-mcp-client`; its version is the one the app's other plugins carry. The plugin is installed before the row.

## One board item write

`--intern-op-board-upsert-move-edit` (`sh-lib/board/AgentsTools.InternOpBoardUpsertMoveEdit.include`) is the one write every board item lands through.

- A close (processed, archived, retained) takes no item in `parked` and none whose `condition:` is unmet. The condition is read off the body the write leaves, before its own `--header:` operations, so a body that answers it passes and a header removal of it does not. `met:` and `none:` clear a condition. An item already in processed being filed is no close. An item carrying `resolved-at:` is filed with a stale condition named, since a block reason naming no ask can never be answered.
- The write gate compares the item as it would be with the item as it is: only a fault the write introduces counts.
- After the write, in order: the waiting-replies list, a seat for a dispatch whose `references:` cite peers, the approval cascade, one commit of both ends of the move, the wake poke, the Jira mirror, and the answer to each inquiry an ended item names. None of the later steps fails the move.

## What AgentsHarnessNativeCallCheck holds

See the check's assertion messages.

## What AgentsManagerScreenDialogCheck holds

See the check's assertion messages.

## What AgentsClientSettingsFallbackCheck holds

See the check's assertion messages.

## The mentions and tags probes

`sh-lib/wait/AgentsTools.MemberWaitMentions.include`.

- `mentions:<member>`: one `search.messages` call from the session's pointer of the source. Its TTL holds across Wait calls (`mentions-checked:<member>`). A member with a Slack account is searched for its `<@id>`, one without for `@<member>`. The member's own user token, else the identity of the magic-team setting `WAIT_MENTIONS_SEARCHER` (magic-coordinator where unset). Where neither may search it is an error on stderr and in the Wait header (rc 4), never an empty result.
- On a team rig the comms service thread searches (`slack-mentions <member>`, `AgentsWaitMentionsPull`) and the Wait reads the cache and never calls Slack. A folder still unserved is a source never read (rc 5).
- `tagged:<member>`, for a collect: a mention in the team channel or the session thread, and any message of any DM. It is immediate. The source is unreadable only where every part was. Rows of a session thread where the member's instance is present are marked FYI, which no duty takes as an item.
- The asks addressed to a member: every open ask of another member naming it in `address-to`, asked after the floor, read from the ask's record. An ask posted inside another session's thread is the member's all the same. One asked before the floor and never shown is returned once, remembered in `.local/agents/wait/asks-shown.<member>`.

## What AgentsPromptCacheLayersCheck holds

See the check's assertion messages.

## What AgentsManagerScreenChromeCheck holds

See the check's assertion messages.

## The manager screen's terminal stand-in

`sh-test/check-fixtures/manager-screen.vt.stub.py` keeps the cells of a terminal, so a check sees what stays on a real terminal and not only what the screen meant to draw.

## Numbered artifacts

`sh-lib/common/AgentsTools.InternArtifact.include` (`--intern-artifact-publish`) publishes one document to the team's place. The harness Artifact tool calls it, then posts the link. The caller acts with its own Google or Confluence credentials. The one gate is the session's Artifact permission, which the harness checks first.

- **A number is secured before anything is published.** Its record, one audit item per document, is committed and pushed first. A push that loses to another writer takes the next number. The record is completed once the document exists, or released when nothing was published.
- **One lock.** The claim holds the store lock of `AgentsTools.TeamDataStoreLock.include`, which every commit and push of that checkout takes, since processes sharing a checkout share one HEAD.
- **Committed here.** The claim turns the commit thread off: the queue would answer before its commit. The commit is read back by the record's path, never by HEAD, which another writer may have moved.
- **Sharing.** On Google every folder the tooling makes and every file it publishes is readable by the caller's organisation, never by anyone with the link, so access never rests on inheritance. A document nobody else can open is not announced.
- **Client side.** A `client-*` member's document goes to the place its own settings name, which are the other organisation's (`MDAT_COMMS_SIDE=client`).

## What AgentsManagerRoutineListCheck holds

See the check's assertion messages.

## Session control requests

`sh-lib/session/AgentsTools.SessionControlRequest.include` carries a console's control to the control thread of a coworking session (`--intern-session-control`) by files in `sessions/<session id>/control/` and one signal. No socket and no FIFO. `kill` is the one kind taken; any other is answered as refused and nothing is done.

- **The files,** each a few `key: value` lines. `takes`: the kinds the thread takes, written once its wake trap is set, emptied before its shell is replaced, removed at its end; a thread with none is asked nothing. `request`: the one waiting request (`request`, `kind`, `for`, `session`, `by`, `at`, `asked`, `wait`), put in place whole by one link, which never replaces a standing request. `request.taken`: the same file moved there by the call that carries it out. `outcome`: the last four, newest last, with `result`, `reason`, `status`, `done-at`, `process`, then `row: ` and `note: ` lines.
- **The wake is USR1,** which ends a process that does not hold it. It is sent only to a process shown at that moment to be the thread: the pid file names pid and start, a process with that pid began then, its command line is the thread of that session, and `takes` names the kind.
- **A kill never depends on the thread.** With no thread, no take within `SESSION_CONTROL_REQUEST_SECONDS` (default 5), a refusal or a failure, the console carries the kill out itself and says why.
- **Never twice, never late.** A request is taken by one rename, by the call or by its console. A request asked longer ago than its console waited is refused.
- **The thread stays a monitor.** It carries a request by a separate bounded call (`--intern-session-control --request`) it never waits for, ended at `SESSION_CONTROL_KILL_SECONDS` (default 30). The thread itself sends no signal.
- **Who carries a kill.** The session is read from the record of the id alone. The thread's own call comes back through the same function, marked by `agentsSessionControlCarried`, and kills only where that request stands taken, under the name the request gives.
- **Killed or finished.** A session reads killed only where the last outcome is a done kill of the whole session and no state was set since, so a session started again is not called killed.

## The console's session rows

A registry is taken as it lies only while it holds its store as it is now, and no time is compared: a record added to an existing folder moves no time a row names. The freshness test reads `control/state` only, since a `-type f` walk of the session store costs tens of seconds.

## What AgentsSpawnControlThreadCheck holds

See the check's assertion messages.

## What AgentsMcpCallWatchdogCheck holds

See the check's assertion messages.

## What AgentsHarnessAskOwnerBotCheck holds

See the check's assertion messages.

## What AgentsHarnessAskVerdictWordsCheck holds

See the check's assertion messages.

## What AgentsSpawnSupervisorHoldsCheck holds

See the check's assertion messages.

## The code-craft rules in this package's own names

The general rules are in `magic-developer/reference/code-craft.md` and `shell.md`, each under its own name. These are the names, paths and checks they take in this package.

- **A call to a package function loads that function's file where it is called**: `type F > /dev/null 2>&1 || . "$MDLT_ORIGIN/myx/myx.distro-agents/<file>"`. Only the family's entry functions may be asked for optionally: the `DistroAgentsContext` bootstrap, as `myx.distro-source` does with `DistroSystemContext`, or a lazy tool entry that falls back to running the same tool script. Nobody sources a file with a dummy word (`--definitions-only`) to reach its functions. A library's operations run through its Run function.
- **The call paths are a schedule pass, a Wait round, a permission gate, an ask, a tool call and a spawn start.** A new walk of a store on one is listed in `AgentsHotPathWalksCheck` with its reason, or it does not land.
- **A subsystem has its own folder under `sh-lib/`**: `spawn/`, `schedule/`, `supervise/`, `undo/`, `routine/`, `event-track/`, `wait/`, `slack/`, `email/`, `google/`, `trello/`, `atlassian/`, `knowledge/`, `contacts/`, `grants/`, `board/`, `inbox/` and the rest.
- **An include the MCP server sources on every request holds its tool list in one single-quoted string**, as `sh-lib/mcp/AgentsTools.InternMcpRequest.include` does. No apostrophe goes into that string, and an edit to such an include is followed by `bash -n` before the next tool call. The tool declarations of `AgentsOpenAiChatWire.sh` are one such string too, and `AgentsHarnessToolDeclarationsCheck` holds them.
- **Inside tooling code a tool is reached through its loaded functions**: `Require ListDistroProjects ; Distro ListDistroProjects --select-all`. An operator, and a member at work, calls the command, `<Tool>.fn.sh --<operation>`.
- **An include of another concern is that concern's contract**, whether `sh-lib/<concern>/*.include` or a shared awk file. The package is one subsystem, as the shared awk files and the distro index helpers show, and the breach scan carries no class for such a load.
- **The stores are owned strictly**: `.local/agents/sessions/<id>/...`, `.local/agents/spawned/...`, the board, the inboxes, the vault. A store the package does not own belongs to the distro tooling.
- **A store path is written literally where it is used**: `"$MMDAPP/.local/agents/sessions"`, `"$MDAT_DATA_ROOT/board"`, `"$MDLT_ORIGIN/..."`. No place function wraps it.
- **A global takes its file's prefix**: `harnessX` in the harness, `agentsX` elsewhere.
- **Before a function is inlined or removed, its callers are found by name in `sh-lib`, `sh-scripts` and `sh-test`.**
- **The SOLID scan is `sh-test/solid/AgentsSolidBreachScan.sh`** (`--summary` for counts). The builder runs it on the tree the change touched, and its gate carries the rows beside live's. It reads `$MDLT_ORIGIN` when no root is given, so a default run reads live, not the copy. Its P0 classes come from `sh-test/solid/AgentsSolidContracts.py`: `unreached`, `silent-load`, `optional-call`, `dual-use`, `undefined-call`. `P6` is dead.
- **A `foreign-store` row is a matching line, not a confirmed breach.** The class reads each line's code with its comments stripped, and prints one row for each foreign store the code names. So a store named in a printed message makes a row about a file the message never touched.
- **A git diff is proved to apply with `patch --dry-run -p1 --forward`.**
- **A check runs only through `sh-test/AgentsRunTests.sh`**, with `MDAT_SKILLSET_ROOT` set to the workspace's members. It builds its fixtures through `sh-test/check-fixtures/rig-owner-writes.include.sh`. It finds its subject by function name, or by a glob over `sh-lib/*/`. It calls an operation in the syntax `--help-syntax --<operation>` gives. Member operations take `--team-member <member>`, and the positional member is retired.
- **`AgentsCommentAttributionCheck` is red on a rule's line that cites the ruling behind it.**
- **The `WAIT-NEVER-READ` line is built by subtracting one list from another**, so a skip the wait takes prints the same words as a source that could not be read.
- **An installer stops only where the services cannot be installed.** Everything configurable later (a missing checkout, key, credential or setting) is a `🙋 WARNING: <where>:` line, and the fragment exits 0. A stop is `⛔ ERROR: <where>:`. Both put the emoji first and name the step, and a guard names the missing variable.
- **Untrusted heredoc content takes a checksummed delimiter**: `myx.distro-deploy`'s `( eval "$( cat << 'BLK_<cksum>' … )" )` is the family form to copy.

## sh-lib/session/AgentsTools.InternSessionControl.include

The design notes of the control thread, by the place in the file each belongs to.

- **the head of the file** -- AgentsTools.InternSessionControl.include -- the control thread of one coworking session: a shell process of the tooling, a controller and monitor, no agent. The full contract -- the control/ layout (lock, pid, state, log, dead, gone, post.<run id>, takes, request, outcome), the state words, the tick, the end rules, and the death and request handling -- is in MAGIC.md section 12 (`--intern-session-control`). Sourced from DistroAgentsTools.fn.sh's `--intern-session-control` arm; needs $1/$@/$MDSC_CMD from dot-sourcing. A PAUSED RUN IS JUDGED BY NOTHING: the death reader of this thread asks the one pause flag reader.
- **AgentsToolsSessionControlAgain** -- It takes no request until it is in place again: the shell that comes holds the trap of the wake only once it has set it, and says then what it takes. Emptied by this shell itself, with no process started.
- **AgentsToolsSessionControlRefuse** -- One refusal at the start, said to the caller in one line: such a start is no thread, and is not put back.
- **AgentsToolsSessionControlSay** -- Says one line. `event`: a line of the log of the thread, control/log, with its moment. `note`: never written, so that a tick that changes nothing writes nothing. A call of `--one` also says either to its caller, on standard error: it is a check by hand.
- **AgentsToolsSessionControlOnce** -- The same, for a tick that could conclude nothing, or found nothing to set: said when the thread comes into that situation, and not again at every tick it lasts.
- **AgentsToolsSessionControlRepoint** -- The input, the output and the errors of the thread: /dev/null and its own log, whatever it was started with. Where the log cannot be opened they are /dev/null, never its starter's.
- **AgentsToolsSessionControlHolderLives** -- Whether the process a lock or a pid file names, `<pid> <start>`, is still that process. rc 0 it is. rc 1 it is not: no process has the number, or the one that has it began at another time, or it has ended and is only not collected yet. rc 2 it cannot be told: a process has the number and when it began could not be read; such a lock is left alone.
- **AgentsToolsSessionControlLockHolder** -- The holder a session's control lock names: the lock file's own text, or the target of the link an older release made. Empty where it names nobody.
- **AgentsToolsSessionControlLockTake** -- Takes the lock of the session for this process. rc 0 held, and controlTookOver names the holder it was taken over from, where it was. rc 1 another process holds it: controlHolder names it, and controlHolderTold is 2 where it could not be told whether that is still the thread. rc 2 the lock could not be made.
- **AgentsToolsSessionControlLeave** -- Gives back what is this thread's own, and only that: its pid file first, then its lock. Its line in the reader's list goes with them, so a session that has ended costs a reader nothing.
- **AgentsToolsSessionControlRows** -- The runs of one session, measured: the records of its kept list (AgentsToolsSpawnedSessionRecords), read by the registry's own reader of a record (AgentsRegistryHeaderRows.awk) and measured where a row's live and state are derived (AgentsToolsRegistryMeasureRows), so the thread and the list of sessions never disagree on which run is alive. No registry file is read or rebuilt, and nothing is written but a rows file of this thread's own under .local/temp. Into controlRows, sixteen words a row, and into controlRowsNames, the record files they were read from; rc 1 where the rows could not be made.
- **AgentsToolsSessionControlJudge** -- What the rows of the session say, into controlSeen: `running`, a run of it is alive on this host, whatever its record says, as the list of sessions reads it; `finished`, none is and every record is closed; `foreign`, none is and every record still open is of another host, which nothing here can measure; `open`, none is and a record of this host, or one that names no host or no spawn, is still open; `none`, no record carries the id.
- **AgentsToolsSessionControlJudge** -- A settled death, and a run that never started, read failed and are done with, not open: spawn-ended-without-close and spawn-failed are settled, as the registry reads them.
- **AgentsToolsSessionControlLook** -- One read of the session, judged, into controlSeen. rc 0 it is. A read that is not sure judges nothing: rc 1 the records could not be read; rc 2 a record that was read before is there and cannot be read now, half written or cut, its name in controlBroken; rc 3 the process list of this host could not be read, so no run can be told alive or gone.
- **AgentsToolsSessionControlLook** -- A record of the session keeps its name and its session for good, and is closed by a rename or written in place. One that was read and is still there, and does not name the session now, is in the middle of such a write: a tick must not take the session for finished because its last open record is being written. A record that is gone is no record any more.
- **AgentsToolsSessionControlStateRead** -- The state file as it lies: its word into controlStateWord, its date into controlStateAt; both empty where there is none.
- **AgentsToolsSessionControlStateWrite** -- Sets the state of the session: written aside and put in place by one rename, so a reader never sees half a state. Called only where the word changes. Its `seq:` line is the token of the session's live block (`AgentsTools.SessionStores.include`): it counts every write of this file, from the number the file holds now, so a block built from one write reads stale the moment the next one lands, and the count survives a thread that execs itself.
- **AgentsToolsSessionControlStateWrite** -- THE SESSION'S OWN ROWS, prepared in its folder where its state is written: the rows of its runs, as the registry renders them, in `control/live.rows`. A reader of the live sessions reads eleven small files, never the store and never the registry. THEN THE SESSION'S LIVE BLOCK, `.local/agents/live/<session id>.rows`, with the `seq:` token this write of the state carried: the block every session list of the console reads, in place of a walk of the store. One write, one block, so the block and the state it was built from never disagree for longer than the write itself.
- **AgentsToolsSessionControlSeconds** -- One setting of the thread, a number of seconds, of the scope magic-team: what is set, else its default; a value that is no number above zero reads as the default.
- **AgentsToolsSessionControlDeathStart** -- WHAT IS DONE ABOUT ONE DEATH IS STARTED APART FROM THE TICK: the thread's own operation as a process of its own, `--death`, which makes the one bounded call (AgentsToolsSessionControlDeathPost, AgentsTools.SessionControlDeath.include): what is told and asked, then the read of the thread of the question, then the carrying out of its answer. It is never waited for and never signalled. What it says goes to the log of the thread. The process is kept in control/post.<run id>, as `<pid> <start>`: while that is still that process no second call about the same death is started, by this thread or by one started again. A start that is one of many, the read of a thread on its period, is not said in the log.
- **AgentsToolsSessionControlDeathStep** -- ONE DEATH THAT IS NOT SETTLED, at one tick. The line of the death is the caller's deathsLine, and is changed here. In order: - a call about it in flight is left to end, by looking and never by waiting; - a call that has ended left its result: what it told and what it asked is kept on the line, and a result that says the death is settled settles it. A call that failed, or left nothing, is said in the log, and the next is started no sooner than the bound of a call later. AN ANSWER THAT COULD NOT BE CARRIED OUT is kept on the line with its moment and its reason, `not=<answer>,<moment>,<item put back, or ->,<why>`, and said in the log. It is not tried again by itself: the death stays unsettled and is its reviewer's again, who is asked again, once for each such answer; - a death whose record another closer closed before it was told and asked here is settled: that closer told its end, by its own rule; - a death that is asked: THE ANSWER IS READ FROM THE RECORD OF THE QUESTION, a file, and from nothing else at a tick. Open: the thread of the question is read by a call apart, every SESSION_CONTROL_ANSWER_READ_SECONDS, where every typed answer is read and applied; whoever else closes the record, a click or a reply taken by another reader, an answer given through the pending store, is taken the same way. Closed with one of the options of the question: the option is kept on the line, `answer=<option> answered=<moment>`, and a call apart carries it out. Withdrawn: the death is settled, how=withdrawn, and never asked again. Closed any other way, or gone: that is an answer that could not be carried out too, kept as one, and the reviewer is asked again; - where the line counts as many questions as answers that could not be carried out, a question is due, and a call apart asks it; - else a call about it is started.
- **AgentsToolsSessionControlDeaths** -- THE DEATHS OF THE SESSION, judged at every read in full, from local facts alone: the rows of this read, the record of each run that is gone, and the process list. WHAT A DEATH IS: the process of a run is gone (its row reads no process, by the one rule a live run is told by), its record is still open (`spawn-started`), the record does not say that it was killed (`killed-by`, `killed-at`, AgentsToolsManagerKillMark), and its supervising shell is gone (`supervisor-process` of the record, read by AgentsToolsRunRecordedSupervisor). While that shell is alive the run is being closed, and is no death -- for at most SESSION_CONTROL_CLOSING_SECONDS, after which a shell still alive is one that will never close the record, and the record is closed as an ordered end with nothing asked. Whether the run handed back is not read: a handback alone decides nothing, and a run whose process lives is alive, whatever it handed back. A RECORD THAT NAMES NO SUPERVISING SHELL, an old one among them, is given the closing time of a record, SESSION_CONTROL_CLOSING_SECONDS, from the moment its process was first seen gone: that moment is kept in control/gone, `<run id> <seconds since 1970>` a line, so a thread started again does not start that time anew. A record that closes within it made an ordinary end, and its note goes. A death is believed on a second look at that run alone: its record still open, no process running as it, its supervising shell not alive. It is then written once, one line of control/dead (AgentsTools.SessionControlDeath.include says what a line holds), and said in the log. The founder of a session is its executor, every other run a participant. Then each death that is not settled is taken one step further (AgentsToolsSessionControlDeathStep). controlDeadOpen: how many are not settled.
- **AgentsToolsSessionControlDeaths** -- A RUN A PAUSE HOLDS IS NEVER JUDGED DEAD: the pause holds its run at the points its own include names, and a process that is gone is the pause's own cold hold or its leave, never a death to ask about. Its record is left open, so the resume finds the run it held.
- **AgentsToolsSessionControlDeaths** -- A SUPERVISING SHELL IS GIVEN THE CLOSING TIME AND NOT A SECOND MORE: a shell alive is closing its record, and a shell still alive once the time has passed never will, so the record is closed here. A shell already gone is closing nothing, so it is given no closing time: that run is a death at once.
- **AgentsToolsSessionControlDeaths** -- A RUN PARKED ON ITS HANDBACK OR DISMISSED IS NOT DEAD: the harness ends such a run on purpose, leaving its record as it was, so its handback is its result and no question is asked about it. Its mark is the answer, and its record is closed as an ordered end. The run's own folder, then its session's: each quoted whole, a workspace path may hold a space.
- **AgentsToolsSessionControlTick** -- One tick: what the session is now, and the state set where its word changed. It leaves in controlLeave why the thread ends, where it does. Every variable is the thread's own. No command of a tick can end the thread: each failure is taken here, and concludes nothing.
- **AgentsToolsSessionControlTick** -- ITS SESSION IS GONE FROM THE DISK. The folder of the session is no more, alone or with the store above it: a workspace that was removed, a rig that was taken down. Nothing is there to watch and nowhere to keep a state, so the thread ends. It makes nothing again: its control folder would put the whole removed path back, and a thread that then found no record there would stay for good. It writes nothing either: its log went with the folder, so one line on its standard error says why, and no other does.
- **AgentsToolsSessionControlTick** -- STILL THIS THREAD'S OWN. A control folder, a lock or a pid file that is gone is made again. A lock that names a process which is gone is taken over again. A lock that names another live thread ends this one, which touches nothing of the other's. The pid file and the lock's being there are looked at at every tick, and whom the lock names where either is not as it was, and at every read in full: a thread that takes a lock over writes its pid file too.
- **AgentsToolsSessionControlTick** -- A REQUEST OF THE CONSOLE is looked for at every tick, the cheap one too: two names are asked of the folder, and nothing is read while neither stands (AgentsToolsSessionControlRequestStep, AgentsTools.SessionControlRequest.include).
- **AgentsToolsSessionControlTick** -- NOTHING CHANGED: a process that ran as a run of the session at the last read is still that process, and the state file says running. The session is running, and no more is read.
- **AgentsToolsSessionControlTick** -- Asked of each by signal 0: a builtin, so a cheap tick starts no process. That it is still the same process, begun when it was, is read at every read in full (controlWitness, set below), at most twelve ticks on.
- **AgentsToolsSessionControlTick** -- THE SCHEDULE'S SERVICE THREAD IS ASKED FOR HERE, one of the three places that ask. A read in full comes once a minute at most, so the schedule is asked for at about that cadence and never on a cheap tick. The ask is its own responsibility block, throttled to one look in MDAT_SCHEDULE_ASK_SECONDS, and it starts the thread where none lives and where its lock names a process that is gone. It says one line, kept in the thread's own log, and never ends this tick.
- **AgentsToolsSessionControlTick** -- FINISHED IS BELIEVED ON TWO READS, one after the other, that find the same records and both say so: it is the one word after which the thread ends.
- **AgentsToolsSessionControlTick** -- The deaths of the session, judged at every read in full. While one is not settled the session is member-dead, whatever its other runs do, and the thread stays.
- **AgentsToolsSessionControlTick** -- THE SESSION'S ROOT MESSAGE SHOWS ITS PAUSE: `double_vertical_bar` while the harness holds the session, off again once it does not. This tick is the one reader of that flag that runs by itself, and the call is costless where the flag has not moved: it reads two files and posts nothing. A reaction that does not land leaves its mark as it was, and the next tick asks again.
- **AgentsToolsSessionControlTick** -- NOTHING HAS RUN FOR A LONG TIME: the thread ends itself. A session with no run alive on this host, no death left to settle and no request of the console taken has nothing left to watch, and a thread that stayed would hold a process for the rest of the day. The bound is SESSION_CONTROL_NO_RUN_END_SECONDS (3600), far past the closing time of a record and of a release, so a run being closed is never cut short by it. It is counted on the shell's own clock, so the tick asks no process what time it is.
- **AgentsToolsSessionControlTick** -- What the next ticks ask after; a call of one tick has no next. Into controlWitness, `<pid> <start>` a line: for each row the last read measured alive, the processes that run as that spawn by their own word, or, where none does, the process its record names, each by the one rule's own reading (AgentsToolsRunPids, AgentsToolsRunRecorded). Empty where none could be named: every tick then reads in full.
- **AgentsToolsSessionControlTick** -- A session the console killed whole says so, and by whom: the last outcome of the thread, where no state was set since (AgentsToolsSessionControlRequestKilled).
- **AgentsToolsSessionControlTick** -- No death, or none yet: a run that is being closed, one in its closing time, one that was killed. Nothing is written, and the thread stays.
- **AgentsToolsSessionControlTick** -- THE CLOSED LINE IS APPENDED HERE AND NOWHERE ELSE: this is the one call that knows every record of the session is closed, and it runs once for the session. AgentsSessionCloseRun is a run's own close and appends nothing.
- **the operation body** -- The three modes above are started as a disowned subshell that execs the tool, so they ask as a process with no parent, and their Slack reads and posts stand down the guard that refuses such a caller (AgentsToolsSlackReadBounded). The mark is this shell's own and never exported: a console this worker starts asks for itself.
- **the operation body** -- NOTHING BUT TERM ENDS THE THREAD, from its first moment: what a terminal sends, to it and to what it starts, is ignored; a broken pipe and the two user signals are taken, and end nothing. A call of `--one` is a call like any other and takes none.
- **the operation body** -- A thread that was put back in place is put back again from its first moment on, whatever ends its shell before it ticks; a fresh one once it holds its lock.
- **the operation body** -- IT RUNS AS NO MEMBER. A start from inside a member's session carries that session in its environment: its spawn id, its member, its sandbox, the id of its client. Each is emptied here for as long as this operation runs, for what it calls and for every process it starts, and is the caller's own again once it returns.
- **the operation body** -- THE CARRYING OUT OF A REQUEST OF THE CONSOLE: the one bounded call, in this process of its own, which the thread started and does not wait for. It takes no lock and is no thread: it takes the request that waits by one rename, carries it out or refuses it, writes control/outcome for the console that asked, and ends.
- **the operation body** -- WHAT IS DONE ABOUT ONE DEATH: the one bounded call, in this process of its own, which the thread started and does not wait for. It takes no lock and is no thread: it does what is due about the death of one run, one thing a call, to tell it and ask about it, to read the thread of its question, or to carry out its answer, leaves what it did for the next tick in control/post.<run id>.result, and ends.
- **the operation body** -- THE ENDING OF ONE RUN: the one bounded call, in this process of its own, which the thread started and does not wait for. It ends the run the way the console's kill does, recorded under the name `session-control`, and ends.
- **the operation body** -- This process, with when it began: the pid of the shell that runs these lines, also where that is a subshell, whose $$ is its starter's.
- **the operation body** -- THE THREAD IS NO RUN. By the one rule a run is recognised by, a command line of the tooling is none, whatever id it carries; a start that puts another word before the script, an option of the interpreter, would read as a run of the very session it watches, and that session would then never finish. Such a start is refused.
- **the operation body** -- And it shows in the process list under its own command line: `--run` is a process of its own, never a call inside another operation's process.
- **the operation body** -- The id names a session: a record carries it as its session-id, or a folder of a session has that name, as the session a client founded has before a member joined. The own id of a run that joined a session is none: the thread is its session's.
- **the operation body** -- ITS LINE IN THE READER'S LIST, written the moment it holds its lock: the communications reader reads that list alone, so a session that starts is looked after at once and a session that has closed costs it nothing.
- **the operation body** -- IT INHERITS NOTHING THAT CAN END IT FROM ITS STARTER. From here on its input is /dev/null and its output and its errors are its own log; the descriptors 3 to 9 it was handed are closed; and its working folder is one that does not vanish.
- **the operation body** -- The closing time of a record that names no supervising shell, and the bound of one post about a death, which is also how long a failed one waits for its next try. Each is read once, at the first tick that needs it: a thread whose session has no run that is gone reads neither, and its first tick comes at once.
- **the operation body** -- THE LOG IS BOUNDED, so the thread never fills a disk with it: a log found over 128 KiB is cut back to its last 64 KiB, from the first whole line, by one rename, and one line says so. It is looked at after every line the thread writes and at every twelfth tick, which also bounds what a command of a tick wrote there past the thread's own lines.
- **the operation body** -- THE WAIT BETWEEN TWO TICKS, waited for and never slept through: TERM ends it at once, and so does a signal that asks for a tick. It is made of sleeps of five seconds at most, and the thread SENDS NO SIGNAL, ever, to anything: the sleep it was waiting on when a signal came is left to run out, within five seconds, by itself. So no process id is kept to be signalled later, and none can be another's.
- **the operation body** -- A sleep that ended before its time and by no signal to this thread: the next comes early. The third in a row is a sleep that cannot be made at all: its time is waited out by the shell itself, so the loop never spins.

## sh-test/harness/AgentsHarnessIdleWaitCheck.test.sh

What the check holds, as the numbers of its sections:

    Behavioural check on `--idle-wait` of the model path (F10.5 gate B of the refactorings epic), run through the real core and the
    Anthropic Messages wire against a fake `curl` replaying canned streams, which records each request body, and through the real
    ThisSession operation (DistroAgentsSession.fn.sh --idle-wait) that the model's own Bash call makes. The call WRITES A REQUEST; the
    harness reads it at the end of the round, when the round is whole, waits there -- in its own process, as the Wait tool waits, so a
    dismissal, the seat and the review limit are the Wait tool's -- and on an arrival puts the conversation back to the run's checkpoint
    (`opening` where the run holds it, else `armed`) with the arrival as the next input. The model spends nothing while it waits, and its
    context does not grow by the rounds of the work it has done. Held:
      1. an arrival returns the run to `armed`, and the request that follows is the first request through the end of the prefetch block,
         byte for byte (the input token cache), the task block holding the task and the arrival
      2. an arrival returns the run to `opening` where it holds it: the request that follows is the request at the checkpoint, byte for
         byte, then the arrival as a user message; the work between is not in the conversation, the file it wrote is still there
      3. the task block is the task itself and the one input of this cycle: a second return does not carry the first's (the new dispatch
         of a rewind, `--executor-checkpoint-rewind --from-stdin`, given twice), for the init kind and for the count kind
      4. a wait that comes back with no arrival because the CALL named a bound (a TIMEOUT) returns nothing: the model is told so, and
         its conversation stays (the keepalive of no bound is item 8)
      5. so does a wait that could not be made, and a wait of a session that is dismissed (the DISMISSED is the model's to read)
      6. a run with no declared scan waits on the floor alone; a run with a scan waits on the floor and the scan
      7. a run that holds no snapshot (after `exit`) takes the arrival as a message, and is told nothing was returned
      8. a quiet round of the session's wait wakes the model with a keepalive: the conversation returns to the armed prefix and the
         next turn is the first request through that prefix plus the keepalive, so the input cache stays alive
      9. the spawner has given the run the report of its declared scan (it keeps the scan's pointer at that report): the first --idle-wait
         does not wake on it. Without the pointer (1 to 7) the first --idle-wait wakes on the report the scan has
     10. the prompt-cache line of round 1 (F10.7) is printed for round 1 of each leg -- the run's first, and the first after each rewind or wake --
         and not for the rounds between, so that the last such line of a run's log is the cache's figure at its last wake: the work-duty's lifetime
         reads it (a wake that read nothing from the cache ends the duty after 20 idle minutes, AgentsToolsScheduleDutyCache)
     11. a message for the run in its session thread, with the wake marker its sender writes, wakes the idle-wait at once (within 5 s)
     12. a duty's dispatch holds no scan text, so no request holds the scan of the start: not the first, and not the one after a rewind, for the
         init kind and for the count kind
     13. the duty sees its scan before the wait starts: where the wait returns on its declared scan alone, in its first poll round, the conversation is
         NOT returned. The model is told its wait has not started and is given the lines of the scan that the view it was given lacks. That return
         counts as the report given, so the next wait starts from it. A return with another source beside the scan, one in a later poll round, and
         the third in a row, return the conversation as before
     14. the idle wait decides its own return: the Wait it makes inside leaves no floor-rewind request behind (AgentsHarnessWaitFloorRewind), so a
         duty whose last round is at or above half its restart threshold is not rewound a round after a seen return, nor a second time a round
         after an ordinary idle arrival. The model's own Wait tool keeps its floor rewind on the same arrival
     15. an open item of a work duty's list never holds its rewind once the duty declares it: a duty that holds a checkpoint and calls its idle wait
         with the count of its pending items (checklist_pending_count, as a handback declares it), and has written its state note in the cycle, is
         returned to the checkpoint at once, with no wait made, and the next input carries the open items. With no count, a wrong count, no state
         note written, or an item in progress (work in hand), the items come back into the conversation, with one sentence that says what to do. The same list unchanged at the next idle wait
         is returned as it was, with no second rewind. A list that changed is rewound again. Controls: a session that is no duty, a duty whose only
         open item is the list's own wait item or one due later
     16. the harness says once, on a tool result, when a duty's cycle has filled its context half-way: when the last round's prompt has grown to the
         midpoint between the cycle's first round's prompt and the restart threshold. Once a cycle, again after a rewind. A session that is no duty is
         told nothing, nor is a run whose provider reports no prompt sizes
     17. a duty returned on a message takes the scan its routine declares again, so its scan file is the scan of this cycle (AgentsHarnessScanFill)
    Offline by construction: no socket, no credential; a call to anything but the model is refused and logged.

Notes by section of the check:

- The skillset of the rig: the team's files with the standalone kind routine, a member, and routines of one participant -- one that declares a scan, one that declares none; both allow the checkpoint operations. `--idle-wait` needs no allows: of its own.
- The dismissal comes after the second keepalive round, so what is held is the order of the rounds and not the speed of this machine. It lands once the third request is recorded, before the third wait starts: a two-second round can not end ahead of it.
- The spawner's own run of the scan (AgentsToolsInputScanDefRun), for this member and this session, as it makes it at a start, acting as the member (a scan's text can depend on who runs it: grooming's roster section is the coordinator's). A scan's first run in a workspace stores what it keeps: the rig runs it once to settle that, and the run the run is given is the second, so the world between the spawner's run and the wait is the one that is quiet.
- The wake is a one-second tick, so on a calm machine it is within 5 s of the post. On a busy one (a load average above 8) every process of the harness runs slower, so the bound is 20 s: still far under the 30 s bound a wait that missed the marker would end on. The delay is printed.
- Twenty keepalive rounds, then the plain reply that follows them. Nothing is dismissed and nothing arrives, so the only thing that can end the idling is the count itself. One canned stream a round, so a run that never stops idling asks for a stream the rig does not have, and its own failure is the red this scenario must not report as a pass.
- The same shape as scenario 10 with the bound named at 3 instead of the default 20, so an assertion counting the keepalive rounds tells the knob's value from the built-in one. The rig passes its own environment through to the run. The fourth round asks to idle again at the bound, which the wait's own guard refuses, and its refusal is the proof the guard reads the name rather than a built-in 20.
- The scene is given the report of the scan as the spawner gives it (as in 9), then the rig makes the scan differ from what the session was given: it takes the report's `state-and-lock` line out of the view kept for the session and moves the pointer of the scan, as a cycle's own work changes a scan.
- A work-duty (its routine is named so) whose last round is at or above half its restart threshold: the threshold is 20000 tokens, a round of the rig is 10000, and its restart growth bound (8192) keeps the run from restarting; the stream of the rig reports that round, so the gate of AgentsHarnessWaitFloorRewind passes at an arrival on a scan. The last round of each scene is the model's plain reply, which ends the run once the session is dismissed, so the dismissal is made by the model's own call in the round before it.
- A work duty with no declared scan: its idle wait is made on the floor alone. The scene's list is written before the run, and by the scripts of the scene's folder while it runs. The checkpoint is `armed` (the run is prefetched). The last round of each scene is the model's plain reply, which ends the run once the model has dismissed the session in the round before it.
- The threshold is 40000 tokens. The first round of the cycle reads 22000, which is above half the threshold already, so the size alone says nothing. The midpoint is 31000. The rounds read 22000, 22000, 25000, 28000 and 31000 tokens: the line is due at the result of the fifth. The restart growth bound (8192) keeps the run from restarting before it.
- The scene is given the report of the scan as in 9, and the run's file of the start is made old. A message of the floor is the arrival, so no scan report came with it. The routine of this scene declares the scan, as the one of 13 does: the list scenes above leave the routine with none declared.

## sh-lib/board/AgentsTools.ItemDecisions.include

The section, its lines and its marker:

    
    AgentsTools.ItemDecisions.include -- a board item's `## Decisions` section: the dated
    record of every answer, verdict, resolution and clarification that binds the item, so a
    reopened or continued task loses none of them. Definitions only, sourced by the op file
    AgentsTools.InternOpDecisions.include, the pending-reply store and the readers that show
    the section first (the spawn brief, conversation.md, the session-context scan).
    
    One line per decision, appended oldest first, read newest first:
      - <UTC> <who> <kind>: <one line> (<source ts or id>)
    The section is the item's OWN one: a `## Decisions` heading, outside the frontmatter and
    any fenced block, immediately followed by the marker line `<!-- decisions-of: <item> -->`
    naming this item. A copy quoted from another item names that item, so it is never taken.
    An item from before the marker: its last unmarked `## Decisions` outside a fence that no
    `## Brief` heading precedes (a dispatch brief's quotes all sit under its `## Brief`).
    Shown elsewhere, a section is headed `### Decisions (from <item>)`, which never collides.
    A dispatch item that `tracks:` a task records each line on that task too, one level only.
    

Notes by the place in the file:

- **agentsDecisionsKinds** -- The kinds a Decisions line carries. handback and review are the review flow's own (AgentsTools.ReviewFlow.include). approval is the reason a repeated approval was given (AgentsTools.ApprovalRecord.include).
- **AgentsToolsDecisionsItemPath** -- The board path of an item, by name (with or without .md, a board/<state>/ prefix dropped). Prints nothing and rc 1 when no board state holds it.
- **AgentsToolsDecisionsItemFromRef** -- The item an ask belongs to, as its name without .md: the first item name in <task ref> that a board state holds, else the `spawns:` dispatch item of the session's own spawn record, else nothing (rc 1).
- **agentsDecisionsOwnAwk** -- The marker line that makes a `## Decisions` heading the item's own. awk functions over line[1..n], shared by the reader and the board edit, so both take the same section: decisionsOwn() is the own heading's line number (0 when none), and decisionsEnd() the section's last non-blank line before the next heading.
- **function decisionsMarkState( s,    markText, markParty ) {** -- What the trailing mark of a line settles: a message the decision came from, or an ask whose record was found. A strike or a confirmation naming a party is handled, so the review leaves it out. A mark naming nobody settles nothing, and that covers the unknown party this package writes.
- **agentsDecisionsKeepAwk** -- The awk program the body writes run (AgentsToolsDecisionsKeep): the stored item first, the new body second. It takes the own section of each by the reader's own functions, so a line the reader sees is a line this keeps. A refusal exits before anything reaches stdout.
- **AgentsToolsDecisionsKeep** -- A body write keeps the item's recorded Decisions: the new body on stdin, the kept one on stdout. `keep` is a whole body, and puts the recorded block back; `edit` is a body derived from the item, and refuses where a recorded line would go. Both refuse a decision line the body brings that was never recorded, and a recorded line it changes. A refusal names each such line on stderr, prints nothing on stdout, and returns 1.
- **AgentsToolsDecisionsBlock** -- The section as a block to show ahead of other context (a brief, conversation.md, a scan), headed `### Decisions (from <item>)` so it is never taken for the own section of the item it is quoted into; nothing at all when the item has no decision yet.
- **AgentsToolsDecisionsRelatedPaths** -- The items whose Decisions bind a spawn, one path per line, no repeats: its own item, the item that one `tracks:`, and every `spawns:` item of the spawn records in its sandbox root, which is where the asks of a session it replaces or joins were recorded.
- **AgentsToolsDecisionsTracked** -- The board path of the item a dispatch item `tracks:` (the task it works on): one level, never the item itself. rc 1 when it tracks nothing on the board.
- **AgentsToolsDecisionsTrackingOwners** -- The owners of the dispatch items that `tracks:` this item, one a line, each once: the board's own walk of its dispatch items and its own reading of them, so a caller names an item and builds no path. One awk pass, never a process per item: a permission check asks it.
- **AgentsToolsDecisionsEarlierTracked** -- The newest Decisions line that already answers a question: an answer, verdict, resolution or clarification whose text holds the question's first line, compared loosely. A first line under 12 characters is never matched, since it would match too much. The item is read, then the item it tracks, so a later session on the same task under a new dispatch finds the answer. Prints `<item name> | <line>`.
- **in AgentsToolsDecisionsEarlierTracked** -- One pass over the lines, never a process a line. A struck line decides nothing, so it never stops the same question being asked again.
- **AgentsToolsRoutineIsExecutor** -- Whether <member> is an executor of the routine a routine name names (AgentsToolsRoutineFile, AgentsTools.TeamRegistry.include): one its `executors:` lists, or any member where they list magic-team or `*`. rc 0 an executor; rc 1 not, or no such routine.
- **AgentsToolsItemIsReviewer** -- Whether <member>, calling from this process, is the reviewer of an item: its `review-by`, else whoever the run of its spawn-id reports to (AgentsToolsItemReviewer). Empty (no review-by and no run of its own) or magic-coordinator: magic-coordinator; none: nobody; human-owner, and user-<account> for now: the human, from no spawned session; <name>.routine: an executor of that routine (magic-team or `*`: any member); <session>[:<member>]: that session itself, the member it names, or the member of its spawn record; a member name: that member. rc 0 the reviewer, rc 1 not.
- **AgentsToolsItemIsOwnerOrParent** -- Whether <member>, calling from this process, may ask for an item's review: its owner, or the session that spawned its child -- that session itself or its member -- by the `parent-spawn-id:` of the spawn record its `spawn-id:` names. rc 0 may, rc 1 not.
- **AgentsToolsItemIsParty** -- Whether <member>, calling from this process, is a party to an item: its owner, a member it names in `participants:`, its reviewer (AgentsToolsItemIsReviewer), or the member of a spawn that works it -- the one its `spawn-id:` names, or one whose `spawns:`/`spawned-by:` names it. rc 0 a party.
- **AgentsToolsDecisionsFromPending** -- A closed pending-reply record's outcome, as one line on its item's Decisions: an answer, a typed verdict (with its text), a settle as resolved, an unknown reply as dismissed, an amend as an answer. A received one also clears the item's blocked-on/condition where that text names this ask (its id, question ts or thread ts). Best effort: a record with no item, or a board edit that fails, is logged and never undoes the close.
- **in AgentsToolsDecisionsFromPending** -- Every other open item that waits on the ask by name gets the same line, its source naming the item the ask was filed on, and its blocker naming the ask cleared where the ask was answered: an item learns an answer whatever item it was asked for.
- **AgentsToolsDecisionReadbackSlot** -- One slot of a pending-reply record's post, as kept beside it (`<id>.fields`, AgentsToolsAskPostFieldsPack): a doubled backslash read back as one. Empty where the record keeps no such slot.
- **AgentsToolsDecisionPartyDecides** -- A decision asked before it is recorded: its exact text read back to its party, whose answer lands it (AgentsToolsDecisionsFromPending). One closing line: DECISION-RECORDED, DECISION-ASKED, DECISION-ESCALATED or DECISION-NOT-RECORDED. rc 1 where nothing was asked. A contact decides a decision itself where the team gives it the rights over the team's work: tier-admin or tier-owner. That is its team-wide tier read from its record, or a tier it holds for a scope named in `projects:` or `products:`. rc 0 where it decides.
- **in AgentsToolsDecisionAccountDecides** -- A coordinate is written bare, `URIGADMIN1`, or with the team it is on, `client-nrt:URIGADMIN1`, and the store writes the labelled form. The account is the same one either way, and a record holding several is read one by one.
- **in AgentsToolsDecisionReadbackOpen** -- A member's context names the item by its id. A person's names no internal id (AgentsToolsAskFieldsCheck), so the id stays out of it and the line to strike is said in plain words: the bookkeeping at its start, the time and the member, and at its end, the source in parentheses and the marks in brackets, is left off, and any internal id still in it is replaced.
- **AgentsToolsDecisionsWaitersOf** -- The open items that wait on an ask by name, one a line: those of the backlog and the active states whose `condition:` or `blocked-on:` names its id, but the items named (the one the ask is filed on and the one that item tracks, which their own append covers). One awk pass, no process per item.
- **AgentsToolsDecisionsStatusLine** -- The line an answered ask appends to a status, `<id> answered <verdict> by <who> at <time>`, from its closed record: an amended one's correction, its giver and its moment. rc 1, printing nothing, for a record with no verdict: unanswered, withdrawn or unknown.
- **AgentsToolsDecisionsStatusNamers** -- The open items whose `status:` or `condition:` names an ask, one `<item path><TAB><first eight characters of its id>` a line: an id whole or by its short form alike, standing as its own word; only <id>'s where one is given. One awk pass over the backlog and the active states.
- **AgentsToolsDecisionsStatusAppend** -- One line appended to an open item's `status:` through the board writer: never a move and never a body edit, and nothing where the status already holds that line. Prints `STATUS-ANSWERED <item> <state> <id>`; with <dry> set it writes nothing and prints `STATUS-STALE <item> <state> <id>`. rc 1 where the edit failed.
- **AgentsToolsDecisionsStatusFromPending** -- AN ANSWER REACHES THE STATUS OF EVERY OPEN ITEM THAT NAMES ITS ASK: its record's own `item:`, and each item whose `status:` or `condition:` names its id, gets its line (AgentsToolsDecisionsStatusAppend). Best effort: a failed edit is said, and never undoes the close.
- **AgentsToolsDecisionsClarification** -- One clarification or correction on a question's answer, as a `clarification` line on the Decisions of the item the question belongs to: who wrote it, its text, and the question it is on by its pending id. Best effort, as for the answer line: a record with no item records nothing here, and a board edit that fails is logged.
- **agentsDecisionsAppendAwk** -- The awk program the board edit runs to add one line: at the end of the item's own `## Decisions` section, or as a new marked section at the end. The line and the marker come from MDAT_DECISIONS_LINE and MDAT_DECISIONS_MARKER, so no text of them is ever part of a program.
- **AgentsToolsDecisionsAppend** -- Appends one line to an item's Decisions, through the board edit primitive, under a lock per item. Clears `blocked-on` and `condition` when <clear> is `all`, or each one whose text names any of the space-separated <mentions>. rc 1 when the item is not on the board or the edit failed; prints `DECISION-RECORDED <item> <state>` and any `BLOCKER-CLEARED <field>`.
- **agentsDecisionsStrikeAwk** -- The awk program the strike runs: it marks one stored line struck, and refuses where that line stands not on the item, or already carries a mark. The line and the mark come from MDAT_DECISIONS_BASE and MDAT_DECISIONS_MARK, so no text of them is ever part of a program.
- **AgentsToolsDecisionsStrike** -- Struck through a recorded line, never deleted: the line stays in place carrying ` [struck by <who>: <reason>]`, so a correction reads beside what it corrects. rc 1 when the item is not on the board, no line of its own Decisions is exactly that text, or the edit failed; prints `DECISION-STRUCK <item> <state>`. The dismissed line names its source: the readback that confirmed the strike, who confirmed it and when, so that readback strikes once.
- **in AgentsToolsDecisionsStrike** -- A FAKE, DROPPED, IS ASKED AGAIN where it still binds: a line with no confirmed readback behind it never was a decision, so the caller is told how to put it to the one it was made with.
- **AgentsToolsDecisionSourceOwnerMessage** -- HIS OWN MESSAGE IS HIS DECISION: where the source's first part names a Slack message, `slack:<channel>:<ts>` or the same reference bare, `<channel>:<ts>`, the form every post, log and readback of the team writes, that the comms cache holds and whose author is the human-owner's own account here, it prints the provenance `his message slack:<channel>:<ts>, by <account> at <time>`, rc 0. Anything else, or a message the cache does not hold, is rc 1.
- **AgentsToolsDecisionSourceOwnerVerdict** -- THE ASK'S VERDICT IS HIS DECISION: a `--source` naming the pending ask the human-owner answered records the line from that answer, with its verdict, its account and its time as the provenance, and asks him nothing. Prints the provenance line; rc 1 for an id that is no answered ask of his.
- **in AgentsToolsDecisionSourceOwnerVerdict** -- Any bare id the ask store resolves: production ids are uuids, and a rig names its own, so the store's own resolver is the judge and the shape here is only "one word, no path".
- **AgentsToolsDecisionsAppendTracked** -- AgentsToolsDecisionsAppend, and then the same line on the item it `tracks:` (the task a dispatch item works on), so a later dispatch on that task finds it. One level only: the tracked item's own `tracks:` is never followed. The tracked line names the dispatch in its source; only the blockers that name the ask (<mentions>) are cleared there, never `all`. rc is the first append's: a tracked append that fails is a warning.

## sh-lib/harness/AgentsHarnessAsk.include

The design notes of the ask tool, by the function each belongs to.

- **the head of the file** -- The parts of the ask tools, one file per concern (AgentsHarnessAsk*.include), each loaded by a function it defines: the harness stubs only the tool functions of this file, never a function of a part.
- **AgentsHarnessAskCall** -- One call of a tool that asks. The name it was called by picks its row (AgentsTools.AskPost.include), which presets the kind, and the one ask function below runs it. A tool that presets its kind takes the parameters it declares, and the dispatcher refuses any other (AgentsHarnessRunTool). A second name, with no preset, takes kind as a parameter, and every parameter.
- **AgentsHarnessAskAnnounce** -- How a tool that asks is announced: the question, then the conversation on its own line. A question and a target on one line push each other off the terminal, and this call may hold the run for minutes, so what it is waiting on has to be visible. Sets the caller's announce* fields.
- **AgentsHarnessAsk** -- On a question already asked: the asker withdraws it, or closes its decision by its own readback of the reply. Each through the team operation that owns it; nothing is waited on.
- **AgentsHarnessAsk** -- A re-wait: the question is already posted and recorded, so everything it is judged against comes from its open record, and nothing is posted again.
- **AgentsHarnessAsk** -- A closed record is retained, not deleted: it moves into pending/closed/ (AgentsTools.InternOpPendingReply.include). Both are resolved here, so a closed one is told as closed rather than as a record this workspace never had -- and is not waited on.
- **AgentsHarnessAsk** -- A change to a proposal whose root carries its verdict gets the verdict given back, as it does while the record is open: the record of a verdict is closed already, so it is asked here as well, before the record is told closed.
- **AgentsHarnessAsk** -- A permission asked with entries is a Permission set of the asking member, for its task (below): the human-owner's to answer, in the bot's conversation with him, as every set is, whoever the call names. Entries go with a permission and nothing else.
- **AgentsHarnessAsk** -- No target and no party named: asked where this run reports to (AgentsToolsRunRoute), the one address its questions and escalations go to: a session in its thread, addressed to its member; a member as a member is asked (below); a person, the human-owner. A session with no spawn record of its own keeps the default below.
- **AgentsHarnessAsk** -- No target named: default to this session's own coworking thread, where one exists -- same rule and same reason as SendMessage's own default. An ad-hoc/ solo spawn holding none keeps the explicit-target requirement.
- **AgentsHarnessAsk** -- THE ONE RULE THAT ANSWERS THIS, the send path's too: the tier the session recorded, else its kind rule. So a `private` session's question lands in the private conversation, and a `public` one is refused there. Its refusal is the member's, and it names the contacts route, so it is never swallowed here.
- **AgentsHarnessAsk** -- A PROPOSAL OPENS ITS ROOT, NEVER A REPLY: an alias naming this session's thread or its parent's resolves to that thread's CHANNEL alone for a proposal, so the root is a message of its own. A THREAD NAMED BY THE CALLER IS REFUSED, never cut to its channel: a cut drops the target and says nothing.
- **AgentsHarnessAsk** -- A session whose external side is its own root-native printback channel has no thread to put a question in: the ask is refused with what to do instead, and nothing is posted.
- **AgentsHarnessAsk** -- A routine (`<name>.routine`) is asked by no post at all: the ask is recorded for that routine's executors, who answer it through the team operation (AgentsTools.MemberEscalation.include).
- **AgentsHarnessAsk** -- A permission is asked by its refused call: the tooling says what is asked, and the asker gives the reason. A question of its own is optional there, and is shown with the reason.
- **AgentsHarnessAsk** -- A CONTACT, `contact:<id>`, IS ASKED THROUGH THE CLIENT-* MEMBER THAT REACHES IT: that member alone holds the other organisation's credentials, and the ask posts to the contact's own conversation as that member, by the coordinator's client operation (AgentsHarnessAskContactSend). The party stays the addressee, `contact:<id>`, in the record and beside the answer; the post's own place is that side's, and the answer is read there as that member.
- **AgentsHarnessAsk** -- Whether `to` names a thread is read past a client: marker, the other organisation's side of a client-* member (AgentsTools.CommsSlack.include): here and below.
- **AgentsHarnessAsk** -- HIS OWN ACCOUNT IS HIM. An ask whose place and party are the human-owner's Slack account (SLACK_CHANNEL_HUMAN_OWNER), or that account with the word `human-owner`, is an ask of the human-owner, so it is the team bot's post, its record says `ask-identity: bot`, and one open ask of him is found whichever way it named him.
- **AgentsHarnessAsk** -- A TEAM MEMBER'S NAME IS AN ADDRESSEE, NEVER A PLACE. Asked by its name, a member is asked in this session's own thread, a reply there addressed to that member, where the session reads it: the place a permission routed to a holder is asked in too (below). That member's own conversation is nobody else's to read, and only a member with an account has one. It stays the place only where this session has no thread. The human-owner is asked in the owner's own conversation, and a proposal opens a thread of its own.
- **AgentsHarnessAsk** -- WHO A PERMISSION GOES TO is settled as it is asked (--intern-op-permission-route): the party named, where it holds the refused call and can be reached; else a holder running in this session; else the human-owner. Sent to another party, the question is addressed to that party, and the result says so in one NOTE line. Only a party named by its name is routed: a conversation, an account id and a routine are asked as given. An operation that fails, or names nobody, leaves the ask exactly as it was made.
- **AgentsHarnessAsk** -- A member running in this session is asked where the asker pointed, the thread or conversation the session talks in. The named party's own conversation is not that place: then the session's thread, else the routed member's own conversation.
- **AgentsHarnessAsk** -- An ask of the human-owner, in the owner's own conversation (`to` is `human-owner`), is the team bot's to post, whoever asks and whatever as_bot the call gave: a question, a readback, a decision and a permission alike, in the bot's conversation with the owner, as a Permission set is (--request-permission-set). So the owner is asked in one place, never in the conversation of whichever account asks, where the bot can place no answer emoji and read no answer. Its record then says `ask-identity: bot`, so its emoji and every later read, edit and reminder are the bot's too. An ask of a team member stays the asking member's own. Never a proposal: that is the coordinator's own, under its own rules. AN ASK OF THE HUMAN-OWNER IS A NEW THREAD OF ITS OWN, never a post in a work thread he takes no part in: addressed to him, it is asked in his own conversation, whatever place the call named.
- **AgentsHarnessAsk** -- AN ASK TO THE HUMAN-OWNER NAMES ITS LEVEL (AgentsToolsAskLevelCheck). A proposal is always put to him, and a permission is its own level. For any other addressee the level is ignored. Refused before any lock is taken or anything is posted. A process whose own declarations (harnessToolsJson, or agentsWireToolsJson on the Anthropic wire) name this tool with no `level` field has a model that cannot pass one: its ask is posted with no level gate, and a level it gave is ignored. Declarations that name no entry for the tool, or none at all (a served call), leave the gate on.
- **AgentsHarnessAsk** -- A QUESTION IS SAID IN PLAIN WORDS, WHATEVER ITS ADDRESSEE: a file path, a file name with a line, a code token between backticks, an internal id and a bare uuid each name nothing to a cold reader, and the detail belongs in the context (AgentsTools.AskAbout.include). AN ASK OF A PERSON IS HELD TO MORE. A person is the human-owner, asked by the team bot (askOwnerBot), or a contact (askContactMember). Its options and its context are read as its question is, no field holds a clock time, and the context holds 60 words at most. The detail goes on the item the ask is about. A permission ask names the place it asks for, so its file path is not refused to a person. Options that answer two decisions at once are refused to every addressee. Refused before any lock is taken or anything is posted, and the asker rewrites it.
- **AgentsHarnessAsk** -- A CALL ANOTHER PARTICIPANT RUNNING IN THIS SESSION ALREADY HOLDS IS NOT ASKED OF HIM: the member is told to ask that participant, or to pass the permission on. The explicit `escalate` says the member needs it for itself, and the call is asked as it stands. A call the asker holds already is not asked either, the refusal standing only where the call was refused. The same rule a Permission set keeps (--intern-op-permission-set-ask), for one call asked alone.
- **AgentsHarnessAsk** -- Whether the question is posted (AgentsTools.AskThread.include): an identical open question to the same addressee is not asked again. Every other question is a message of its own: a top-level message where `to` names a conversation or a person, so its thread is that question's own conversation, and never joined to another question's thread. Only a `to` naming a thread (<channel>:<ts>, the parent's) posts inside it. A question is the same one by its words. A permission is the same one by its refused call (askRefusedCall, AgentsHarnessAskCheck), however it is worded, or with no words at all.
- **AgentsHarnessAsk** -- A question this session already had answered, or its item's Decisions answer, is not asked again. Never a proposal: a verdict was given to one document, and answers for no other. Nor a permission asked with entries: the answer one call had answers for no set.
- **AgentsHarnessAsk** -- Finding, posting and recording are one step per addressee, so two askers at once never both post the same question or take the same number. Given back on every way out below, up to the record being written.
- **AgentsHarnessAsk** -- The same question, asked of the human-owner before under a member's own account, stands in a conversation the bot is not in: asked again it is a new message of the bot's, never a reply there. One the bot asked keeps its own thread, as below.
- **AgentsHarnessAsk** -- A FURTHER REFUSED CALL, while a permission question of this session to the human-owner is still open and unanswered, makes no new prompt: it is added to the open one, which then asks for every call in one post, and one answer covers them all (--intern-op-escalation-permission-add, AgentsTools.MemberEscalation.include). Added, nothing is posted or recorded here, and this call waits on that prompt as on its own. A call the open prompt asks for already is the same question, already open. Anything else -- no open prompt, one answered, an operation that fails -- leaves this ask exactly as it was made: a prompt of its own.
- **AgentsHarnessAsk** -- THE WHOLE NEED OF A TASK IN ONE ASK. With entries the request is a Permission set of the asking member, for its task, asked by the team operation that asks every set (--intern-op-permission-set-ask, AgentsTools.InternOpPermission.include): one post, one answer, one grant. Nothing is posted or recorded here, and this call waits on that set as on a prompt of its own. Among the entries a line `purpose: <text>` says what the entries since the one before it are for; the reason says what the whole access is for. A set that is not asked comes back as what stopped it: an entry to correct, an ask that is open already, or the tooling's own failure, each said as itself.
- **AgentsHarnessAsk** -- A STREAM OF CALLS ASKED ALONE IS STOPPED HERE. A call asked alone that would be one more prompt to the human-owner is not posted once he has answered as many of this session for this task as the one number allows (--intern-op-permission-single-asks; the number is agentsPermissionSingleAsks, AgentsTools.PermissionHolds.include): it goes back to its asker, to be asked with everything else the task still needs. A set never comes here; nor does a call added to an open prompt, one that is open already, or one asked of a member or the coordinator.
- **AgentsHarnessAsk** -- Asking again is not how an answer is found: its thread is read first, and an answer already there closes the record and is returned, with nothing posted.
- **AgentsHarnessAsk** -- The same question, asked before and closed: asked again it is still that question, so it goes into its own thread under its own number, never into a new top-level message -- and under the identity it was asked with, the one that can post in that conversation. Split by hand: a tab is IFS whitespace, so read would drop the empty number field.
- **AgentsHarnessAsk** -- Only a question posted into a thread `to` names is numbered, since only there can several questions share one thread; a top-level question carries no number. The number is the person's, not the thread's: one counter per addressee, taken while the ask-thread lock is held, so the same person never sees two questions called Q1. A question asked into the thread another question opened for itself is a follow-up on that same question, and keeps its number, or its having none.
- **AgentsHarnessAsk** -- The post is its tool's own template, filled (sh-lib/templates/): its title and icon, its fields, and how to answer its answer form. A required field left empty refuses here.
- **AgentsHarnessAsk** -- A proposal opens its thread with its root, the question alone, and is itself the reply under it. Both are filled before anything is sent, so no root is posted with no proposal.
- **AgentsHarnessAsk** -- One post, the question itself: to a person or a conversation it is a new top-level message, whose own thread carries its answer and whatever discussion follows it; to a thread (<channel>:<ts>, the parent's) it is a reply there. No opener goes ahead of it.
- **AgentsHarnessAsk** -- Added to the open prompt: nothing is posted, and where that prompt stands is read from what the operation printed, as from a send.
- **AgentsHarnessAsk** -- Over the plain-language floor: a correction to make, passed on as it is. Nobody was asked and nothing is pending, until the corrected question is sent.
- **AgentsHarnessAsk** -- The question is posted, so from here it is a pending reply and is recorded as one. Recorded only now, never before the send: a question that was never posted is not a question nobody answered, and this tool's whole contract rests on those two never reading alike. The record is what lets a reply resume the work, or an unanswered question be re-asked, after this session is gone -- so it is written whether or not anybody waits here.
- **AgentsHarnessAsk** -- A member with no account of its own is asked by its name and answers under the team's account: its name stands among the accounts that answer, and every reader of the answer tells its reply by the sender the tooling recorded on it (AgentsSlackThreadAnswers.awk).
- **AgentsHarnessAsk** -- The answer emoji are for a click, and only an addressee account other than the poster's clicks. An addressee that answers under the poster's own account answers in text, `Q<n>:`, and the reader never counts that account's reactions, so its question gets no emoji at all: they would only be read back as its answer.
- **AgentsHarnessAsk** -- The answer emoji go under the question itself, as the identity that posted it. A call added to an open prompt places none: that prompt has its own. A contact's post is on the other organisation's side, so its emoji are the client-* member's, under its own credentials.
- **AgentsHarnessAsk** -- An escalation is answered before the work goes on, so a typed kind always waits. The one exception is the readback of a decision that --record-decision --with opens (MDAT_ASK_DECISION_KIND): its answer lands the decision by itself, from whichever reader closes it, so it waits only when its caller asked for --wait.
- **AgentsHarnessAsk** -- An ask to a routine, a re-wait on one included (even re-addressed since), has no thread: its record is what is watched.
- **AgentsHarnessAsk** -- An escalation to a member with no Slack account is answered through the team operation, which closes its record, so the record itself is what is watched.
- **AgentsHarnessAsk** -- The wait IS the session's Wait: the question's wait item joins this session's wait set and is what is waited on, read by the same probe a later Wait reads it with. Only a question with no record falls back to its thread named directly.
- **AgentsHarnessAsk** -- Added, this call waits on the stored wait whole -- the session's other open asks and every other source it holds -- and returns on whatever of it arrives, as a Wait does.
- **AgentsHarnessAsk** -- A message on the session's floor ends the ask's wait as it ends any wait: the chat source joins the same stored wait, so the ask sees it and marks it seen.
- **AgentsHarnessAsk** -- THE ROUND. A call that waits on the session's stored wait comes back, with nothing arrived, a little sooner than the prompt cache of the CLI service the session runs on expires (AgentsTools.CliService.include), as its Wait does: the turn that goes on waiting then reads the session's history from that cache.
- **AgentsHarnessAsk** -- An ask closed with a verdict by another reader (the collect, the console, an escalation op) is answered: the call takes that verdict now, never waits on a thread whose answer is already taken.
- **AgentsHarnessAsk** -- An escalation answered where this wait does not read -- through the team operation, or in the thread of its forward -- is found by its own read, which stands whether or not this round could read the question's thread.
- **AgentsHarnessAsk** -- The round is over and nothing arrived: one line, the call that goes on waiting. The ask stays open and in the Wait set.
- **AgentsHarnessAsk** -- THE BOUND IS KEPT BETWEEN SOURCES (AgentsTools.MemberWait.include): a round that has an arrival in hand ends before the source after it once the bound has passed, so this question's own source can come back unread, named in WAIT-NEVER-READ. An unread source says nothing about whether the question was answered -- it is not "no answer yet" -- so one more round of the same stored wait is taken before anything is concluded: what it holds for this question is this call's own answer when it has one, and what else the earlier round brought is said beside it, as a Wait says what else arrived. The stored floors and baselines stand, so nothing that source already had comes back as new.
- **AgentsHarnessAsk** -- One more round of the same stored wait, so its floors and baselines stand: what the source already had is not new, and it is read because nothing arrived ahead of it in that round.
- **AgentsHarnessAsk** -- This question's own block first, then what else the earlier round brought: AgentsHarnessAskSessionArrivals reads the own answer from the one, and says the other as the other source's arrival, as a Wait says it.
- **AgentsHarnessAsk** -- Any filtered arrival ends the wait: a reply that classifies nothing goes back to the agent as RETURNED with the record open, and the agent may re-wait on it.
- **AgentsHarnessAsk** -- The stored wait returns on whatever of it arrives. What is not this call's own answer is taken as a Wait takes it and given to the asker, saying what it is. With the own answer not among it, the call returns on that: the ask stays open and in the Wait set, and the last lines are the exact calls that go on waiting for it.
