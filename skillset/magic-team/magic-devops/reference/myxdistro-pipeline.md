---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# myx.distro-* pipeline and console family

Read this when operating the `myx.distro-*` tool family (source/deploy/system/remote/.local packages), a workspace's console entry points, or fleet-execution tooling (`ExecuteParallel`/`ExecuteSequence`/`ShellTo`).

## Contents

- After a source change
- Syncing a workspace, and pruning what no list covers
- Running a deploy: what the prepare modes refresh
- A failed fragment stops the deploy
- A routing apply carries the whole structure file
- A Requires token is its Provides value
- How a machine gets its name, and the two-name pattern
- A different, larger system — don't conflate with myx.common
- `builders/` is an overloaded directory name — establish the convention before reasoning
- The full stage vocabulary — what is callable, and what was only ever planned
  - `stage:submode` is the mechanism already in production
  - The data flow the sketch encodes
  - `export/` and `distro/` are two different trees
  - Three open design questions
- Learn syntax from --help/README, not from reading source — default, not fallback
- The console entry points — one tool family, every non-Eclipse workspace
  - Console `PATH` is hand-authored — the templating layer stops one layer short of it
- Index/provides mechanics: the live lookup path and the cached-snapshot path are different files
- Building blocks vs. actions — two different layers, don't conflate them
- Baseline ownership of lib/myx/acm namespace roots, wherever they appear
- A bare `<Tool>.fn.sh` run answers from a built snapshot, not from the working tree
- The workspace-root consoles are generated, so a correct template proves nothing about a workspace
- `BuildSingleIndex.awk` accumulates every provider of a required name, silently
- Reaching one target, and checking a generated installer
- Example command syntax on record
- Reaching a tool is a fact to establish, not an assumption
- Piping one host's console into another hides the source-side failure

## After a source change

- Run the workspace task `🛫 Ingest Source Changes...`, which is `DistroSourcePrepare.fn.sh --ingest-distro-index-from-source`. It is the one step that picks up a source edit.
- After a value change, run that ingest alone. Run no later build stage, except where a builder generates something from the value.
- A change that affects what an image-prepare builder generates, such as a list, needs `BuildDistroFromSource.fn.sh` after the ingest. It runs the whole repository set, having no project scoping (`recipe-driven-deploy.md`).
- A value that still reads old afterwards goes to the workspace task `📥 Re-Build Source Index Snapshot (cached from source)...`, which is `BuildCachedFromSource.fn.sh`.
- Never open, measure, edit or rebuild an index or cache file by any other route. The tools own them.
- **A deletion never enters the change delta, so a deleted project's rows stay in the aggregate.** No rebuild from that delta removes them.
- **`CleanAllOutputs.fn.sh`, then `BuildCachedFromSource.fn.sh`, drops those rows.** The ingest alone does not.

## Syncing a workspace, and pruning what no list covers

- **The sync is the workspace task `⬇️ Pull/Sync All Known Sources...`.** It runs `DistroImageSync.fn.sh --all-tasks --execute-source-prepare-pull` through that workspace's `DistroSourceConsole.sh`. Run it as the account that owns the workspace.
- **A sync is not an index rebuild.** The sync brings the sources. The ingest is the most basic rebuild of the index, and `BuildCachedFromSource.fn.sh` rebuilds it fully.
- **Another host gets a change only once it is pushed and synced there.** Sync every workspace that reads it. Name at handback what is not pushed.
- **An unreadable repository fails its own row only.** The fix is the account's access.
- **A checkout with no commit cannot be updated.** Move it aside and sync again: the sync clones it fresh.
- **A folder whose repository changed is replaced by the pull of its own list row.** Pipe that row of the repository list into `DistroImageSync.fn.sh --execute-from-stdin-repo-list`. The help prints `--execute-from-stdin-repositories-list`, and the tool refuses that spelling.
- **`git/clonePull` removes a target folder that is not a repository when its clone fails.** The first run clears the folder and fails, and the second clones. Before that pull, compare the folder with the forge copy. Look also for uncommitted and unpushed work in every checkout nested in it.
- **`DistroImageSync.fn.sh --list-orphaned-projects` names the projects no repository list covers.** `--script-prune-orphaned-projects` prints their removal lines, with absolute paths. It skips a tree that is dirty or is no git checkout.
- **The prune script does not look for unpushed commits.** Look for them before running its lines.
- **A source named only by an installer's own source list shows as orphaned.** The next install clones it again. Keep it, or take it off that list first.
- **After a prune, rebuild the whole index** ("After a source change").

## Running a deploy: what the prepare modes refresh

A deploy ships two generated things: a `sync/` folder of files to upload, and an `exec` script that runs on the target. Both are written into `output/deploy/<project>/`. Runs build them before they deploy.

- `--prepare-full` is the default for a normal deploy. It regenerates `sync/` and `exec` from the current tree, then deploys. Use it whenever anything the deploy ships may have changed: an install fragment, a file under `data/`, a context variable, or the project's sequence.
- `--prepare-exec` regenerates `exec` only. Use it when only the install script changed, and the uploaded file set is unchanged. It is the narrow choice for a fragment edit.
- `--prepare-sync` regenerates `sync/` only. Use it when only files under `data/` changed, and the fragment set is unchanged.
- `--prepare-none` reuses whatever is already on disk and deploys it. It is for running the exact artifact a previous prepare produced, such as a repeat attempt after a transport failure. It is never a way to skip a stale artifact: a run with `--prepare-none` sends the previous files unchanged, and its result says nothing about the current source tree.
- **A stage handed over as a patch is a whole tree, and a sync deletes every file it omits.** `--prepare-sync` builds `sync/` with `rsync --delete`, and the upload runs `rsync --delete` into each target folder. One devops stage measured 2026-11-25 held 1000 files against live's 1442, `.git` excluded. Count both sides before laying a stage down.

No prepare mode refreshes a resolved context variable. A source edit that changes one needs the ingest task above first, then a prepare.

## A failed fragment stops the deploy

- **A deploy stops at its first failed fragment.** Fragments run in order, so every later install step, including a later `vm/create`, never runs. Read the first `⛔ ERROR: deploy fragment failed: <fragment>` and repair its source; a missing guest or setting may be a consequence, not the cause. A hand-made result is not the repair.
- **The deploy client's configured SSH identity is the identity.** Do not add an SSH-user override to a project as a workaround. A path the installer writes must be writable by that identity; a permission failure is fixed at its source.

## A routing apply carries the whole structure file

- **`DeployRouting.fn.sh --select-merged-keywords l6route` applies to every router.** `--project <router-project> <structure-file>` applies to one. Both take the file from the working tree.
- **An entry the file lacks is removed from the live router.** Read the `-` lines of the apply's `Diff:`, router by router.
- **An entry is never removed to get an apply through.** Read the error and fix its cause, or ask the owner.
- **Each router fetches the `git-static` repositories itself.** A forge that filters by source address refuses a new router, and that router's apply stops. The fix is the forge's access list.
- **`Configuration done` is the tool's own report.** Check on the router or its name server what the apply should have changed.
- **Running the router's config generator by hand writes to the live router, even with an output folder given.** It is no preview.

## A Requires token is its Provides value

- **Use the provider's declared alias, not its folder name.** A project's `Provides:` line is the token its consumers name; the folder may be named differently. Read both declarations before adding or changing a requirement.
- **Do not invent a provider name to make a requirement resolve.** Find the provider that declares the alias, or report the missing provider. Re-ingest the source after changing a declaration.

## How a machine gets its name, and the two-name pattern

The structure file carries both, and they answer different questions.

- **`servers`** is keyed by a host's own name and carries `wan.ip` and `wan.ipv6`. A server entry alone publishes that name at that host's own addresses, with no `targets` entry and no routing mode.
- **`targets`** is keyed by a site or service name. A target's `target` field names the server it leads to, and its `dns` mode decides what is published.
- **A host the file declares takes no hand-written DNS record.** Its name comes from its `servers` and `targets` entries. A domain's own records are for what the file does not declare, such as an external resource.

`dns: use-wan` publishes the target's server's own WAN address. `dns: use-router` publishes the router's address. `dns: no-address` publishes nothing. A target that names itself and carries `location` plus `dns: use-wan` is the shape for a standalone machine at its own WAN, and `magic.meloscope.nz` is the working precedent.

The team's pattern has two names for a served machine:

- a **service name** leads to the l6route and is covered by the router's wildcard ACME certificate;
- a **machine name** leads to the machine and carries its own HTTP ACME certificate.

A wildcarded zone makes a name resolving prove nothing. Check the zone's own `dns` map for the specific row, and run a negative control beside it. A specific row and a wildcard row look identical on the wire.

Two traps that cost a host its deploy channel in this pass:

- `tcp dport <port> accept` is not enough on its own. The listening process must also be on that port, and a firewall that closes the old port while the process still listens on it strands every client. Prove the new listener before the old rule goes.
- Ubuntu's `sshd_config` reads `Include /etc/ssh/sshd_config.d/*.conf` before its own body, and sshd takes the first `Port` it finds. Append `Port` to the main file and a drop-in still beats it. Write the drop-in instead, through the instance project's install source, and check with `sshd -T`.

## A different, larger system — don't conflate with myx.common

`myx.distro-*` (`myx.distro-source`, `myx.distro-deploy`, `myx.distro-system`, `myx.distro-remote`, `myx.distro-.local`) is a project build/deploy pipeline, not a simple CLI dispatcher — treat as genuinely separate terrain from myx.common. Its source-level vocabulary (pipeline stages, `project.inf`, context env vars, declarative directives) is the owning `keeper-*`'s territory now — see that skill for the details. This file covers *operating* the pipeline: consoles, fleet execution, and build/deploy runs against real infra.

## `builders/` is an overloaded directory name — establish the convention before reasoning

Three unrelated conventions share the directory name `builders`. Anything reasoning about "builders" establishes which one it is looking at before drawing a conclusion. A stage-name filter applied to an infra tree matches nothing, and an instance-name directory is not a stage.

- **Per-stage — the distro packages, and any project declaring its own.** `builders/<stage>/<NNNN>-*.sh`. This is the pipeline sense, and the only one the stage vocabulary below describes.
- **Per-instance — infra trees.** `infra/instances-*/builders/<instance-name>`, one directory per provisioned host, each carrying its own `project.inf`. No stage-named directory exists at that level at all.
- **Dynamic provisioning — under a service tree.** A `builders/` directory holding VM launch and destroy scripts, paired per target rather than numbered per stage.

## The full stage vocabulary — what is callable, and what was only ever planned

The keeper owns each stage's source-level semantics. Recorded here is the operator-facing half — which stage names are callable and which are not. The designed stage list is longer than the pipeline that exists. It survives only as a design sketch in `myx.distro-source/readme.txt`, between the `----------------` markers, and most of its entries have no code behind them. Mistaking that sketch for an interface means invoking stages that do not exist, so every name below carries a status established by searching the tree.

**Six stages are callable.** They are exactly the set `AllBuilders.fn.sh`'s stage filter accepts (`myx.distro-system/sh-scripts/AllBuilders.fn.sh`) — the same six `myx.distro-source/sh-lib/help/HelpSelectStage.include` documents and `myx.distro-source/README.md` tabulates. The stage set is what the filter enumerates. The builders inside a stage are open-ended. Any project, in any workspace, may declare its own `builders/<stage>/<NNNN>-*.sh`, and it is discovered and run. The directories currently in this tree are what this tree happens to carry, not the definition of anything.

Counts below are **builders on disk**, not mentions of the name. A mention count runs an order of magnitude higher, and says nothing about whether a stage does anything. `source-publish` is named in 7 files and has no builders at all.

- `source-prepare` — builders `1???-*`. 6 builders. Runner `BuildCachedFromSource.fn.sh`.
- `source-process` — builders `2???-*`. 14 builders. Runner `BuildOutputFromCached.fn.sh`.
- `source-publish` — builders `3???-*`. **0 builders and no runner.** No `builders/source-publish/` directory exists anywhere in the tree, and no `AllBuilders --executables source-publish` call exists either. So nothing would execute the stage even if builders were added to it. It shares the `3???` range with `image-prepare` deliberately, for the reason given under "`export/` and `distro/` are two different trees" below. Two consequences follow, and only one of them is real at execution time:
  - **ordering is unaffected.** A stage selection compiles to `grep '/builders/<stage>/'`, so a runner sees only its own stage's builders, in their own order.
  - **discovery collides on basename.** `ScanSourceBuilders.include` keys its result map on the builder basename alone, across every project and every stage. Two builders sharing a basename collapse to one, and the loser is never listed.
- `image-prepare` — builders `3???-*`. 5 builders. Runner `BuildDistroFromSource.fn.sh`.
- `image-process` — builders `4???-*`. 2 builders, **both echo-only markers** — `4011-deploy-init.sh` and `4911-deploy-apply.sh`, a started/finished pair that prints and does nothing else. No runner.
- `image-install` — builders `5???-*`. 2 builders, **both echo-only markers** — `5011-deploy-init.sh`, `5911-deploy-apply.sh`. No runner.

**A stage is a runner, not a filter token plus a directory.** The runners are `myx.distro-source/sh-scripts/Build*.fn.sh`, and all three share one shape. They ingest the previous tier, export the env-path contract, and run that one stage's builders in sorted order. `BuildDistroFromSource.fn.sh` shows it. It runs `DistroImagePrepare --ingest-distro-image-from-output`. Then it exports `MDSC_SOURCE`/`MDSC_CACHED`/`MDSC_OUTPUT`/`OUTPUT_PATH`/`DISTRO_PATH`/`EXPORT_PATH`. Then it loops over `Distro AllBuilders --executables image-prepare`. Those variables are rebound per stage, and are the contract builders read. `image-prepare/3000-env-from-output.sh` hard-asserts each one against its expected path. It `return 1`s the whole stage on a mismatch, an unset `EXPORT_PATH` included. Three of the six stages have a runner. Three do not, which is what makes a stage selectable but inert rather than merely empty.

**What "publish" currently means, concretely.** `image-prepare/3899-distro-ready.sh`, that stage's last builder, logs `distro-ready: publishing distro and export.` and `rsync -ai --delete`s the built distro tree to `$MMDAPP/distro` and the built export tree to `$MMDAPP/export`, the two in parallel. Both targets are local paths in the same workspace. Nothing in the pipeline carries either tree off the machine.

**Nine names are planned only — never call these.** Zero files mention any of them as a stage: `image-publish`, `image-receive`, `image-upgrade`, `deploy-prepare`, `deploy-settings`, `deploy-reinstall`, `deploy-actions`, `execute-remote`, `monitor-checks`. (`deploy-settings`'s only textual hits are local, unpublished sketch notes naming an unrelated mdci hook script. A `DeploySettings.fn.sh` tool does exist, and a tool is not a pipeline stage.)

**The Java tree holds none of the model.** `myx.distro-system/java/ru/myx/distro/` speaks an older, different vocabulary — `--build-distro-from-sources`, `--import-from-cached`, `--clean-cached`, `--make-packages-from-folders`. `builders/AbstractBuilder.java` declares `enum BuildStage { DONE_CLEAN_TEMP, // }`: one value and an empty comment. The intent to enumerate stages is visible. The content never existed. Do not go looking there for it.

### `stage:submode` is the mechanism already in production

Stages are not the only unit of the vocabulary, and are not the busiest one. A stage name followed by a colon and a submode is a tag a project declares in its own `project.inf` `Provides:`/`Declares:`. A builder of that stage then selects on it via `ListDistroProvides --select-changed --filter-and-cut "<tag>"`. Declared-tag counts in real `project.inf` files:
  - `image-install:context-variable` 12.
  - `image-prepare:context-variable` 8.
  - `image-prepare:sync-source-files` 6.
  - `image-install:exec-update-before:host` 6, with two levels of nesting.
  - `deploy-export:sh-scripts` 6.
  - plus `image-prepare:clone-source-file`, `image-*:target-patch-script`, `image-install:deploy-sync-files` and roughly fifteen more.

Two sketch entries are submodes rather than stages:

- `deploy-export` — implemented, and the one planned-looking name whose status differs from its neighbours. It is mentioned in 12 files, and in production as `deploy-export:<path>` tags across all four `os-myx.common*` packages. The builders `source-process/2801-copy-exports.sh` and `image-prepare/3895-sync-export.sh` consume it, and both sit in stages that have a runner. What those two builders each produce, and why they differ, is "`export/` and `distro/` are two different trees" below.
- `source-prepare:increment` — a submode of `source-prepare` with a working builder and no declarer. `builders/source-prepare/1201-increment.sh` selects on the tag and writes `source/<project>/build.number`, but no project declares the tag yet, so nothing selects.

### The data flow the sketch encodes

Three artifact tiers, and the stage owning each transition:

- `source` — the checked-out project sources. `source-prepare` collects and caches them, producing no further tier.
- `source` → `cached` — `source-process`.
- `source` + `cached` → `distro` — `image-prepare`.
- `distro` — the deploy-ready output. `image-process` shares repositories from it. `image-install` runs the deploy tasks off it.

`image-receive` is the planned counterpart to that entire left-hand side: pull a `distro` without holding any source. It has no implementation, so building from source is the only way to obtain a `distro`.

The implemented pipeline names one tier more than the sketch does. `README.md`'s stage table reads `source` → `cached` → `output` → `distro`. `source-prepare` writes `cached`, `source-process` writes `output`, and `image-prepare` writes `distro`. The two vocabularies are not interchangeable. The README is what the code does.

### `export/` and `distro/` are two different trees

One `deploy-export:<local-path>:<public-url-path>` declaration lands in two shapes, at two tiers:

- `builders/source-process/2801-copy-exports.sh` places the content at `$MDSC_OUTPUT/distro/<project>/<src>` — one location, organised per project.
- `builders/image-prepare/3895-sync-export.sh` places it at
  `export/<external-url-path>`. That placement follows the
  external address itself, so the export tree mirrors the layout of the public
  URLs the declarations name.

What each tree is:

- `distro/` is a single location holding prepared files. It is not external repos or places.
- `export/` holds prepared export locations, each of which should have its own actual publish command. Git is one such command, not the only one.

**This is why publish and prepare share the `3???` range.** A deploy-only machine pulls those targets into its own `export/` during `image-prepare`. A source machine publishes out. One position in the lifecycle, opposite directions depending on the machine's role.

**Git is the one publish command there is.** A project that declares `deploy-export-git:<export path>:<repository>:<branch>` has that export folder pushed by `builders/image-prepare/3897-publish-git-exports.sh`. The repository folder is what follows `/<branch>/` in the export path, and it mirrors the export. A target with no such row is carried nowhere, and no mechanism selects a command by target type. On a machine carrying both source and deploy, the `export/` folder source produces is already exactly what a pure deploy machine would pull. So deploy uses it directly. That is why publish has never been finished: the combined case never needs it.

**A published output tree under git is still build output.** Where a publish target is a git checkout, its history, remote and README make it read as hand-maintained. It is not. Every file in it is emitted by `image-prepare`. A file restored there by hand is overwritten or re-deleted by the next build touching that target. A missing or wrong file in a published tree is fixed in the source project. That is its own `project.inf` `deploy-export:` declaration, or the builder that emits it. It is never fixed in the published tree.

**Its history is a read source, though.** A published tree records what was exported, not what was deployed. It can hold content the source repo never tracked: an artifact assembled from the cached tier, or an export whose declaration has since been removed. Recovering such content from that history is legitimate. The recovered content goes back into the source project, and the published tree is left to the next build.

### Three open design questions

The sketch marks three stages with a `?` against a submode alternative. All three are open questions, recorded here as questions:

- `source-publish` as its own stage, versus a `publish` submode of `source-process` (`--source-process:publish:`).
- `image-publish` as its own stage, versus a `publish` submode of `image-process` (`--image-process:publish:`).
- `execute-remote` as its own stage, versus an `execute-command` submode of `deploy-settings` (`--deploy-settings:execute-command:`).

Neither `source-process:publish` nor `image-process:publish` exists — their only occurrences anywhere are the `?` annotation lines in the sketch itself. Neither does `image-publish` or `execute-remote`. Nothing in the tree answers any of the three questions.

`source-publish` is the one of the three that has been given a stage name. It is in the `AllBuilders` filter, in `HelpSelectStage.include`, and in `README.md`'s stage table. It also has no builders and no runner, per the stage list above. Both halves are present fact. Neither is a decision, and the question stands open exactly as the other two do.

Mention counts above are files under `ws-myx-devops/source/`, excluding `.git`, compiled `bin/`, and `readme.txt` itself. Builder counts are the files in the builder directories themselves.

## Learn syntax from --help/README, not from reading source — default, not fallback

Before invoking any `sh-scripts/*.fn.sh` command you haven't run this session, get its documented interface first:
  - `Help` inside the relevant console, for the roster.
  - `<Verb> <Name> --help`, for one command's short syntax.
  - its `Help.<Name>.help.md` full manual, in the same `sh-lib/help/` pair convention as myx.common. Check the owning package's `README.md` too when one exists. When help and README do not answer, ask `magic-coordinator`, naming the step. The owning `keeper-*` closes the gap. A task that itself names studying or changing the tool reads its source, for that task only. `ShellTo.fn.sh` takes any `--ssh-*` options first, then a positional `<project-keyword>`, not `--select-projects` (that is `ExecuteParallel`'s shape). After the keyword it takes one of `--execute-command <command>`, `--execute-script <path under source/>` or `--execute-stdin`. With none of them, the words after the keyword run as the remote command. Guessing its shape from a source skim instead of checking `--help` risks a live SSH-target lookup error against a real host.

## The console entry points — one tool family, every non-Eclipse workspace

Every non-Eclipse multi-root workspace is itself built and operated by this same `myx.distro-*` tooling — see the owning `partner-*` for any namespace-map side. A workspace root can carry a set of thin launcher scripts, each dropping into an interactive `Distro <verb>` shell or accepting a piped command via `--non-interactive`:

- `DistroSourceConsole.sh` — source sync/prepare/ingest (`Distro DistroImageSync --all-tasks --execute-source-prepare-pull`, `Distro DistroSourcePrepare --ingest-distro-index-from-source`, `BuildCachedFromSource.fn.sh`)
- `DistroLocalConsole.sh` — local tool management (`DistroLocalTools.fn.sh --upgrade-installed-tools`)
- `DistroDeployConsole.sh` — deploy-side operations (`BuildDistroFromSource.fn.sh`, etc.)
- `DistroRemoteConsole.sh` — remote operations

Which subset exists tracks the workspace's purpose. A personal/refactor-only workspace may carry Source and Local alone. `ws-myx-devops` is the fullest reference instance and carries them all, with `actions/distro/{source,source-tools,local-tools,deploy,deploy-tools,remote-tools,system-tools}/` alongside it. Read there before assuming a console's full command vocabulary, since no single workspace's subset shows the whole picture.

**VS Code integration is a fixed pattern**: each workspace's `.code-workspace` file wires `⌘⇧B` entries straight to these consoles, non-interactively, e.g. `bash -c 'echo "Distro DistroImageSync --all-tasks --execute-source-prepare-pull" | .../DistroSourceConsole.sh --non-interactive'`. Recognize this shape on sight.

**What actually (re)generates `<workspace-name>.code-workspace`**: `DistroSourceTools.fn.sh --make-code-workspace [--quiet]`, run through `DistroSourceConsole.sh` — not a per-workspace `install-<workspace>-workspace.sh` bootstrap script. Those bootstrap scripts exist only for one-time setup on an unprepared machine. They fetch and run `myx.distro-.local`'s generic `workspace-install.sh`, declare namespace roots, pull the initial git repos, and may set one-time settings like `MDLT_CONSOLE_ORIGIN`. They contain no `.code-workspace`-writing logic themselves. `--make-code-workspace` is a pure regenerate-from-current-state operation. It re-derives the folder list live from `--list-namespace-roots`, `cat >` overwrites the file wholesale, and `ln -sfn` makes the generated `.local/.vscode/{browse,status}` symlink trees. It is safe to re-run any number of times: Tier 1 by this member's test, the regeneration of a generated artifact. It does **not** touch `MDLT_CONSOLE_ORIGIN`/`MDLT.settings.env` at all. That stays a separate, one-time `DistroLocalTools --system-config-option` concern. `DistroSourceTools.fn.sh` self-triggers `--make-code-workspace --quiet` after any operation that changes namespace roots. There's also `--make-rebuild-namespace-roots`/`--make-rebuild-repository-roots` (syncs `.local/roots/*.distro-namespace` and `source/*/repository.inf` against what's actually on disk — the input `--list-namespace-roots` reads) and `--make-workspace-integrations` (runs all `--make-*` commands together). **Reorg/migration takeaway**: after moving, adding, or removing a namespace root or project directory, re-sync. Run `DistroSourceTools --make-rebuild-namespace-roots`, then `DistroSourceTools --make-workspace-integrations`, or just `--make-code-workspace` for the workspace file alone. Don't hand-edit `.code-workspace`, and don't expect the one-time bootstrap installer to regenerate it.

**How a console's dispatcher actually works (`console-source-bashrc.rc`, `console-.local-bashrc.rc`), not to be re-derived each time:**
- `DistroSourceConsole.sh`/`DistroDeployConsole.sh` each run `bash -i --rcfile <package>/sh-lib/console-<name>-bashrc.rc`. That rcfile defines wrapper functions (`Source(){...}`, `Deploy(){...}`) that:
  - strip a trailing `.fn.sh` off arg 1.
  - `type`-check whether that name is already a shell function.
  - if not, `source` (`.`) the matching `sh-scripts/<Name>.fn.sh` file. Each `.fn.sh` file's own convention is to define a same-named shell function as a side effect of being sourced.
  - then call that function with the remaining args. `Help()` is also defined. It prints the console-wide overview of the verb wrappers that console defines, `Action`/`Require`/`Source`/`Deploy`/`Distro` listed together. It is a wrapper roster, not a statement about which families that console's `PATH` carries.
- `DistroLocalConsole.sh` runs `bash -i --rcfile myx.distro-.local/sh-lib/console-.local-bashrc.rc`, which is the base/hub layer. It puts every installed package's `sh-scripts/` on `PATH`, but defines **no `Local()` wrapper**. `.local`'s own `.fn.sh` files, such as `DistroLocalTools.fn.sh`, are invoked as bare executables directly, not through a verb function. Instead it defines `SourceConsole()`/`DeployConsole()`/`RemoteConsole()`. Each spawns a *nested* `bash -i` under that other console's own rcfile, for when the fuller interactive environment is actually needed.
- **Practical upshot**: each console's rc hardcodes its own list of package `sh-scripts/` directories, one per installed family. Each is of the shape `$MDLT_ORIGIN/myx/myx.distro-<family>/sh-scripts`. `$MDLT_ORIGIN` resolves to the source tree when the console runs from source, and to the installed tree otherwise. The Source and Deploy consoles then append the project-declared command directories, through `Distro --shell-path-append`, at start and again on every prompt. A family on that console's list is reachable there as a bare `<Name>.fn.sh`, regardless of wrapper functions. So the `Source`/`Deploy` wrapper is same-shell convenience, which avoids a subprocess spawn, not a required indirection. But the lists differ console to console, so console choice genuinely can put a family out of reach. Which families the open console carries is read from its own `PATH`. The check itself, and what a missing name means, are this member's own Domain-knowledge rules.
- **The verb wrappers differ only in reach.** `Distro` resolves a name across the whole console `PATH`. `Source`/`Deploy`/`Agents` are the same wrapper shape, pinned to their own package's `sh-scripts/`. Each sources the resolved `.fn.sh` into the session only when a function of that name is not already defined, then calls that function. That is why a name stays bound to the session's first-loaded copy until the console is replaced.
- **The actual "Update Local Tools" invocation**: `DistroLocalTools.fn.sh --upgrade-installed-tools`, run bare inside `DistroLocalConsole.sh`, or any other console carrying that family, per the PATH point above. Its help pair is `Help.DistroLocalTools.help.md`/`.include` under `myx.distro-.local/sh-lib/help/`. The upgrade replaces the installed files with the published version. A fix copied into an install by hand is lost unless it is pushed first.
- **A rig's tools are updated with `mdci-update`**: level the local workspace, then `ShellTo.fn.sh <rig project> --execute-command mdci-update` in that workspace's deploy console. A change that reaches a rig only by deploy still needs its deploy.

### Console `PATH` is hand-authored — the templating layer stops one layer short of it

**`console-*-bashrc.rc` files are hand-authored, not generated.** No `console-<name>-bashrc.rc` carries a "generated by"/"DO NOT EDIT" marker anywhere in it. Each instead carries an editor-hint header, `# ^^^ for syntax checking in the editor only`. The family `PATH` lists inside them are asymmetric and hand-varied per file, not the output of one shared template. Each console's rc lists its own family first, then differs in what it appends after.

**The real templating layer stops one layer short of that content.** `--make-console-command`/`--make-console-script` (`SourceTools.Make.include` and its per-family siblings) regenerate only the thin launcher wrapper — `DistroSourceConsole.sh` etc., a `cat <<-'DISTROCONSOLE'` heredoc whose entire body is `bash --rcfile <the-hand-authored-rc> -i`. Nothing in that op touches the rc file's own `PATH`-building content. The wrapper is regenerated, the rc it invokes stays hand-authored.

**Project-declared commands reach console `PATH` through the source-prepare stage, not a `--make-*` op.** `source-prepare/1901-make-commands-no-delete.sh` handles the projects' `custom-commands-path` declares. `Distro --shell-path-append` appends each scripts directory not yet on `PATH`. The Source and Deploy console rcs call it at start and in `PROMPT_COMMAND`.

**`--install-workspace-integrations` (`DistroAgentsTools.fn.sh`, `myx.distro-agents`) is not that op** — don't confuse the two. It's agents-domain-specific: VS Code settings plus skillset-symlink installation, keyed off the `magic-team:team-member:*` tag. Unrelated capability that happens to share the word "integrations" with the `--make-*` family above.

**The `<stage>:<submode>` tag convention (`image-prepare:...`, `image-install:...`, etc. — see "`stage:submode` is the mechanism already in production" above) does not fit a console-`PATH` tag.** `image-prepare`'s 5 builders are `BuildDistroFromSource.fn.sh`'s own chain, described above under "A stage is a runner". They exist purely to turn `source`+`cached` into a deployable `distro`/`export` tree for CI/batch publish. They have no relationship to an interactive developer console session. A bare, non-stage-scoped tag is the right shape for a console-`PATH` tag instead.

**Real precedent for a bare, non-stage-scoped `project.inf` tag:**
  - `magic-team:team-member:skillset/keeper-myx:*`, in `util.workspace-myx.devops/project.inf`. `AgentsTools.Install.decl.include`'s `--install-skillset-symlinks` arm consumes it directly.
  - `build-tool:pack.jar`, in `mdci-packages-myx/build.feature-java.compile/project.inf`. A `make/pack.jar.inf` recipe file backs it, consumed by the generic packaging machinery. Both bare, both consumed by a named tooling op rather than a pipeline-stage builder — the same shape a console-`PATH` tag would need.

**`custom-commands-path:sh-scripts`, implemented.** The tag a user-added custom project would declare via `Declares:` to contribute its own `sh-scripts/` to console `PATH`. `Declares:` is self-only and non-inherited, per `Man.Project.Inf.file.help.md`'s own schema. It is additive only, never touching the existing hardcoded embedded-family `PATH` lists.

**A declared command is dropped when its file carries no executable bit, and nothing reports it.** `builders/source-prepare/1901-make-commands-no-delete.sh` reads `[ -x "$commandFile" ] || continue` inside its loop over a declaring project's `sh-scripts/`. So only the executable files are emitted. The command is then absent from console `PATH` and from `Distro --shell-path-append --completion`, and a caller sees `not found` for a command its project declares. Measured 2026-11-10: four declared command files across five workspaces, three emitted and one skipped, and the skip printed nothing. On a copy, `chmod 755` made the same file emit and `644` made it skip again. So when a declared command is unreachable, the first question is its file mode, then whether any project declares its folder at all.

**Per-workspace `.local/` is the installed tool release** — `myx/` holds the installed `myx.common`/`myx.distro-*` packages themselves, alongside `roots/`, `assets/`, `home/`, `lib/`, `agents/`, plus `MDLT.settings.env`/`MDSC.source.settings.env`. Written by the console commands above through their own install/upgrade path. Never hand-edited. Not a generated tree, not a cache, not regenerable by us — see this member's own `$MMDAPP/.local/` rules for why. Exceptions, genuinely generated and still Tier 1: the regenerable subtrees under it — `temp/` and `.cleanup/` (`--owner-cleanup-purge`'s own target). The release-version rule above is about `.local/` as a whole, not about those.

**Three owners meet here:**
  - `magic-devops` knows how to operate the tool: consoles, sync and build machinery, task wiring.
  - the owning `keeper-*` owns the `myx.distro-*` source and package internals.
  - the owning `partner-*` owns a namespace's domain content. `myx.distro-*` is deliberately extensible — any project can declare its own `.fn.sh` functions, custom builders, and `ExecuteParallel.fn.sh`/`ExecuteSequence.fn.sh` targets selected via `--select-merged-keywords`/`--select-projects`. Once a project extends the tool this way, the extension is simultaneously "tool mechanics" and "domain content" — use both lenses. The one thing unambiguously the `partner-*`'s alone: the actual namespace inventory data (`infra/accounts-<ns>`, `clusters-<ns>`, `instances-<ns>`, etc.).

**`ExecuteParallel.fn.sh` gotchas**: invoke through the console's `--non-interactive` mode — `echo "ExecuteParallel.fn.sh ..." | ./DistroSourceConsole.sh --non-interactive` — never as a bare `bash sh-scripts/Foo.fn.sh`. Outside the console's `PATH` setup, its project-selection dispatch fails with `unknown command: ListDistroProjects`. **Argument order is load-bearing.** `--ssh-user`/`--ssh-host`/`--ssh-port`/`--ssh-home`/`--ssh-args`/`--no-sleep`/`--non-interactive`/`--execute-post-process` must all come *before* `--execute-command`/`--execute-script`/`--execute-stdin`/`--display-targets`. The ssh-option parser is a `while`/`case` loop that stops at the first token it doesn't recognize. Flags placed after the execute-type flag silently leak onto the remote command line instead of being parsed. **`--execute-command` runs its argument through the *local* shell, not the remote one.** The value is spliced unquoted into the ssh target line, which is then `eval`ed locally. So every metacharacter in it expands and executes on the calling machine before ssh is reached: `|`, `;`, `&`, redirections, globs, backticks, `$( )`. Quoting at the call site does not save it, because the caller's quotes are consumed before the splice. The failure reads as success: output is still prefixed with the remote hostname while part of the pipeline ran locally. So a probe can report a local answer as a fleet-wide one. Put `hostname` in any payload whose target has to be certain. Use `--execute-stdin` (body piped in after the command line) or `--execute-script <local-path>` for anything multi-line or carrying a metacharacter. Both ship the body over the wire as stdin, correctly quoted. `--execute-command` is for one simple command with no shell metacharacters.

**Invoke through the console's `--non-interactive` mode**: `echo "<Command>.fn.sh ..." | ./DistroSourceConsole.sh --non-interactive` (or `./DistroDeployConsole.sh --non-interactive`). The console's bashrc puts all `sh-scripts/` dirs on `PATH`, so the `.fn.sh` resolves bare. Not `bash sh-scripts/Foo.fn.sh` directly from outside the console — that lacks the `PATH` setup.

**`ShellTo` for remote diagnosis — batch into one call per host.** Run ONE `bash`/`sh -c` invocation per host that does everything needed, never a separate console call per command. Each separate invocation opens a brand-new SSH connection and re-runs the whole console bootstrap. That costs several seconds of noisy MISSING-provider warnings every time. Don't use `ExecuteParallel` for investigation/ad-hoc work: use `ShellTo` targeted at the single project. `ExecuteParallel`'s default ssh identity may not be the one that works. `--ssh-user root --ssh-home ~/.ssh` is a common working override.

**`mcp__myx_distro__execute` stays pinned to its own workspace — a `cd` inside the command string does not move it.** The tool exports its own `MMDAPP`. So a console of another workspace run through it resolves projects against the wrong tree, and reports "No matching projects found". Pass the other workspace in the call's `workspace` argument instead ("Execution mechanisms").

**`ScreenTo.fn.sh` needs a real TTY.** It resolves the project and builds a valid SSH connect command, and SSH auth itself can succeed. It then fails with "Must be connected to a terminal" when the caller has no pty, such as a non-interactive agent sandbox. Use `ShellTo` for a single command when no real terminal is available. Reserve `ScreenTo` for genuine interactive sessions.

**Parallel-sweep unit of work, live-fleet multi-node inspection: capture AND parse entirely server-side.** One ssh session per node runs the capture/parse pipeline (e.g. `tcpdump | awk`, Python only where awk won't do, never Perl) on the remote box. Only the final reduced result is pulled back. Never stream raw capture output over SSH for many parallel probes: it is slow and wastes bandwidth/tokens. The correct unit of parallelism is one file per node/server: every interface a node needs captured, merged server-side into that one file. It is not one file per (node, interface) pair, and not one file per (node, account). Per-account fan-out causes an N-times-SSH-connections blowup.

**`myx.common lib/parallel` vs. plain shell background jobs.** `lib/parallel` works well for fanning a command across stdin-provided arguments with a worker cap. For a full-fleet sweep across only a handful of nodes (~6), plain shell background jobs (`cmd & ... wait`) are simpler and sufficient. `lib/parallel` earns its keep at large item counts (dozens+), not a handful of servers.

**Hand-rolled action scripts (`DeployRouting.fn.sh` and similar project-local `.fn.sh` wrappers, as distinct from the core `sh-scripts/*.fn.sh` building blocks) typically have no built-in dry-run/`--display-targets` flag.** Their argument parsing is usually a small hand-written `case` statement. Any flag it doesn't explicitly recognize falls through toward the script's real, mutating body, not into a safe no-op. No generic convention guarantees a preview mode exists. Don't guess a flag name and invoke the script itself to "just see what it would do". Instead, take the selector from the script's help, its README or the project's own `MAGIC.md`, and run it as a separate, pure read-only call. Typically that is a `ListDistroProvides`/`ListDistroProjects` invocation with the `--select-merged-keywords`/`--filter-*-provides-column`/`--filter-*-column` arguments the documentation names. It shows what the mutating run would target, without ever reaching the SSH/apply step. A script whose documentation names no selector goes to `magic-coordinator` as one question naming the script.

**When a task has this member author a new action/wrapper script by copying a sibling's structure, no selector flag carries over unchecked.** An example is a settings-apply wrapper copied from a working routing-apply wrapper. Verify independently the right value of `--select-merged-keywords <value>` or similar for the new script's own target set. Structurally identical wrappers can front genuinely different deploy mechanisms with different real targets: an SSH config-apply script and an rsync-style file-sync script, for instance. A keyword that correctly scopes one can silently under-select for the other. There is no error, just a quietly incomplete target list. A host present in the real intended set simply never appears, with nothing to indicate it was dropped. Always verify a new wrapper's selector independently, against the actual `Keywords:` field of the specific `project.inf`(s) it's meant to target. Use the same read-only `ListDistroProjects`/`ListDistroProvides` resolution check described above. Never assume it matches a sibling wrapper's value.

**When scanning full output from a live multi-host deploy for problems, grep broadly across the entire output rather than sampling or trusting a summary line.** Search for `error|fail|denied|refused|timeout|no route|exit code|connection refused|permission denied` (case-insensitive) across the whole log, not just the tail. Pre-existing, unrelated warnings routinely coexist with an otherwise fully clean run, such as `MISSING:` provider gaps for projects unrelated to the deploy. Don't mistake them for new problems. Don't assume a run is clean without actually running the broad scan either.

## Project listings after a move

A project move that landed on disk shows in a listing only after the workspace task `🛫 Ingest Source Changes...` has run. Run it, then list again. Never read an index or cache file to find out.

## Building blocks vs. actions — two different layers, don't conflate them

**The building blocks are the dispatchable `sh-scripts/*.fn.sh` commands themselves** — `ExecuteParallel.fn.sh`, `ExecuteSequence.fn.sh`, `BuildDistroFromSource.fn.sh`, `DistroImageSync.fn.sh`, `DeployRouting.fn.sh`, `BuildCachedFromSource.fn.sh`, and the rest of each package's `sh-scripts/` tree. Each one is documented exactly like a myx.common command, by a pair under the owning package's `sh-lib/help/`. The pair is a `Help.<Name>.include` (short syntax) and a `Help.<Name>.help.md` (full manual, rendered the same `myx.common lib/catMarkdown` way). It is invoked as `<Verb> <Name> [args]` through a console (`Source`/`Deploy`/`Local`/`Remote`). **Run `Help` (or `<Verb> --help`) inside the relevant console to see the current
roster.** That is the same "check the documented interface before reading
source" discipline as myx.common itself. These are what you compose when building something new.

**`actions/**` is the opposite layer: complete, proven, predefined pipelines, not raw material.** `myx.distro-deploy`'s own README folder-mask table states it: `actions/** - usable actions (predefined parameters for other scripts)` — a per-project, hand-authored fixed parameter set already bound to one of the building-block commands above. The workspace-root `/actions` tree, of the shape `actions/<category>/<script>.sh`, is explicitly documented as **"workspace actions - executable, non-editable (generated)"**. It is a flattened, aggregated view of every project's own `actions/**`, not something to decompose or chain further.

**Which layer to reach for is decided by the caller, not by which is better.** An action exists so a person, or a task-menu binding, can fire a prepared parameter set without assembling one. When that is the caller, running the existing action directly beats re-deriving the equivalent `sh-scripts` invocation. A member doing the work calls the building block instead. The work requires knowing which tool ran and with which parameters, and an action hides both. Composing the real building blocks is also the fallback when no action covers the job. The chaining idiom is a build command followed by a fleet-execution command, or `ExecuteSequence.fn.sh ... \; sleep 30` for a rolling restart between hosts.

## Baseline ownership of lib/myx/acm namespace roots, wherever they appear

`lib`, `myx`, and `acm` are namespace roots this member has at least minimal maintenance responsibility for regardless of which workspace they're checked out in. They are registered as namespace roots inside other namespace-family workspaces too, as `repository.inf` placeholders that are not populated. So a `lib`/`myx`/`acm` question doesn't become the owning `partner-*`'s just because it's asked from inside one of those workspaces.

- `myx` — operating the myx.common/myx.distro-* tooling is this member's core territory everywhere. Its source is the owning `keeper-*`'s.
- `lib` (vendored third-party dependencies) — general dependency/build/packaging operations are this member's baseline.
- `acm` (AxiomCMS) — narrower: the `.tpl`/skin templating content belongs to the owning `keeper-*`, while repo-level build/package/CI plumbing falls to this member at baseline. Defer to that `keeper-*` the moment the question touches `.tpl` files, `skin.settings.xml`, or the `<% %>` template language.

## A bare `<Tool>.fn.sh` run answers from a built snapshot, not from the working tree

Run by full path outside a console, a `sh-scripts/*.fn.sh` command resolves
its own input spec and lands on a built artefact. That artefact is
`--distro-from-cached` or `--distro-from-output` depending on what that
workspace has built. The same command through `DistroSourceConsole.sh
--non-interactive` resolves `spec: --distro-from-source`. The bare run reports no staleness: it answers correctly for the
snapshot it read, and says nothing about source.

**A console honours an ambient `MMDAPP` exactly as a bare run does.** It derives one from its own
location only when `MMDAPP` is unset or names no directory — the same guard in every `Distro*Console.sh`. So a session scoped to one workspace can run a second workspace's console. The
second workspace's tooling then points at the first one's source tree:
`ScanSourceProjects.include: no source folder!`, then "No matching projects
found" for projects that plainly exist. A set-but-wrong `MMDAPP` naming a real directory that is not a workspace fails loud
instead, on the missing `.local`. To cross a workspace boundary, clear the inherited environment rather
than relying on the `cd`:

```sh
cd <other-workspace>
env -u MMDAPP -u MDSC_CACHED -u MDSC_SOURCE -u MDSC_OUTPUT -u MDSC_OPTION -u MDSC_INMODE \
  sh -c './DistroDeployConsole.sh --non-interactive'
```

This is also what the `mcp__myx_distro__execute` pinning entry above describes. Its `workspace`
argument is the fix there.

Echo `$MMDAPP` before a bare-script measurement, and name the workspace in the finding.

So a check on source content goes through a console, or names its spec explicitly. A finding
measured by a bare run describes the last build. This is separate from the cached-snapshot pipeline
above — that is about a file going stale, this is about which file was read at all.

## The workspace-root consoles are generated, so a correct template proves nothing about a workspace

`DistroSourceConsole.sh`, `DistroLocalConsole.sh`, `DistroDeployConsole.sh` and
`DistroAgentsConsole.sh` at a workspace root are generated artefacts, not hand-source. The caller runs the generated copy. So a fix that has landed in the generating
template has not landed for anyone until each workspace is regenerated. Reading the template establishes what a *fresh* console would do
and nothing about the one on disk.

**And regenerating does not settle it either, because the generator can itself be stale.** A console regenerated from a generator that did not yet carry a change is
byte-for-byte indistinguishable from one never regenerated. A spawn path
guarding on a flag in the generated file then breaks.

So: **compare a generated artefact's mtime against its generator's, never against the clock.** "It was
regenerated recently" is not the question. "was the generator current when it ran" is. And state which
workspace a console-behaviour claim was measured in — one workspace's console says nothing about
another's. Generated-copy drift is real, but not a universal explanation to reach for whenever a console
behaves unexpectedly: check it.

## `BuildSingleIndex.awk` accumulates every provider of a required name, silently

A project's `Requires:` value resolves to every registered provider of that
name, silently. Only the zero-provider case reports, as `⛔ MISSING:` on stderr. Two
projects providing one name is therefore invisible in the sequence, and shows up downstream as work
done twice or in an order nobody chose.

A duplicate is not automatically a defect — several are deliberate. `os.any` on `ws-myx-devops` is
provided by all three of `os-myx.common-{freebsd,macosx,ubuntu}` and required by nothing: an any-OS
selector pattern, not a collision. Read duplicates off plain `ListDistroProvides.fn.sh
--all-provides`, grouping by the provided name in column 2. That option accepts no further options: a
`--all-provides --no-cache --no-index` form is refused outright, which is easy to misread as the query
finding nothing. The duplicate set differs per workspace, so a result names the workspace it
was taken in. A name that is deliberate in one tree may be absent from
another.

## Reaching one target, and checking a generated installer

- **A single target is reached with `ListSshTargets` or `ExecuteSequence --select-projects <instance>`**, using the FreeBSD instance names from the inventory. The inventory keyword is the only OS marker for an instance.
- **A parse check is `cat file | sh -n`, plus a deliberately broken control file.** `sh -c 'sh -n; echo $?'` reported a false rc 0.
- **macOS bash 3.2 rejects the generated installer's `eval "$( cat << BLK` wrapper**, which FreeBSD `sh` and bash 5 accept.
- **A long run on a remote host starts detached there.** The connection is a monitor, never the run's parent. A reset ends a foreground script and leaves what it started with nothing to stop it.
- **A run's stop is read back in its own call, by asking the host what is running.** The run's own success line says nothing about what it left up.
- **A run that dies part-way is recorded, not retried quietly.** Its calls reached the host, so what it started is real.

## Example command syntax on record

Real, non-`DistroAgentsTools` `myx.distro-*` shell-script command syntax this skill is responsible for knowing generally — not an exhaustive list, just the concrete example already on record. All live in `myx.distro-deploy/sh-scripts/`:

- `ListSshTargets.fn.sh --select-merged-keywords <kw>`
- `ExecuteParallel.fn.sh --select-merged-keywords <kw> --execute...`
- `InstallPrepareScript.fn.sh --project <proj> --print-script`
- `ExecuteSequence.fn.sh`
- `ShellTo.fn.sh <host>`
- `ScreenTo.fn.sh <host>`

## Reaching a tool is a fact to establish, not an assumption

- **`PATH` separates *not installed* from *not exposed*.** The family's directory present on `PATH`, with the command still not found, means that package is not installed. The directory absent from `PATH` means this console does not expose that family, and another console may. The two take different fixes, and the error text alone distinguishes neither.
- **A tab-completed name is not proof the command is reachable.** The rc registers completions for every family it knows of, including ones this console's own `PATH` does not carry. Completion is an offer. `PATH` is the authority.
- **`Distro <Name>` and `<Name>.fn.sh` are not the same call.** `Distro` sources `<Name>.fn.sh` into the session once, only when a function of that name is not already defined, then calls that function. So repeat calls are cheaper, and the bound definition outlives a later edit to the file. `<Name>.fn.sh` executes the file itself every time. After editing a tool's source, use the direct form or a fresh console.
- **Bare-name reach ends at the packages.** A command is bare-name reachable exactly when it lives in an installed package's own `sh-scripts/`. A project's own script, a workspace-root console, or an `actions/` entry is called by full path, whichever console is open. `DeployRouting.fn.sh` does a job nothing else does. `DeploySettings.fn.sh` works alongside `DeployProjectSsh.fn.sh` rather than being replaced by it.
- **The remote family is for a remote workspace, not for remote targets.** Reaching a deploy target's host is the deploy family's own work — the single-target and fan-out execution tools all reach remote hosts.
- **An action is a caller distinction, not a quality one.** `actions/` entries exist so a person, or a task-menu binding, can fire a prepared parameter set. This member calls the tool, because doing the work means knowing which tool ran and with which parameters. An action hides both.

## Piping one host's console into another hides the source-side failure

- `cmd | ssh A ... | ssh B ...` feeds A's stdout into B, and leaves A's errors on stderr. So a source that produced **nothing** looks identical to one whose output B silently ignored. Re-running the pipe cannot tell those apart.
- Capture the producing side to a file first, count and inspect it, then feed that file to the consumer. The extra step turns "it does nothing" into a specific, attributable error.
- Judge the result by classifying the consumer's replies (`created`/`upsert`/`skipped, exact`/`unknown`), not by reading the tail of the stream.
