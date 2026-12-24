---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# `project.inf` — the declaration idioms the shipped manuals do not carry

**The `project.inf` file itself has one home, and it is not this module.** That home is the
`myx.distro-.local` package's own `project.inf` file-format manual, reached through that package's help
pair. The pair covers the property list, escaping, continuation, encoding, duplicate keys, the
`Requires`↔`Provides` matching rule with its colon-modifier fallback, and the `--` token opt-out. Read
it first, before authoring or editing any `project.inf`. The directive families are likewise documented
by the two packages that consume them: `image-prepare:*` by `myx.distro-source`, `image-install:*` by
`myx.distro-deploy`.

This module is the companion to that manual, not a second copy of it. It covers the install fragments and
the declared directive tokens. The manual covers the file. Where the two subjects meet, the statement
lives in the manual and this module points at it — a rule stated twice drifts.

What follows is established from the working project population, not from a manual, and is what a
session otherwise re-derives or invents.

## Contents

- A project is reachable by more names than it declares
- The key set, and which keys do anything
- Grouping inside a value
- Ordering is declaration order, and the `after` list is reversed
- SSH target resolution is assembled, not read off one project
- Synced data travels as a declared pair
- Account and permission declaration lines
- Fragment file conventions
- Reading list

## A project is reachable by more names than it declares

- **A project resolves under its `Name` value and every trailing path-segment form of its location.** A
  project at `<ns>/infra/common-<ns>/setup.example-machine` resolves under that whole path, under
  `infra/common-<ns>/setup.example-machine`, and under the bare `setup.example-machine`, none of which
  appear in its own `Provides:`.
- **What `Provides:` adds on top is the abstract capability name** — the namespace-neutral alias a
  dependant actually writes in its `Requires:`, such as `cloud.all/setup.example-machine`. That
  alias is an arbitrary string matched byte-for-byte. It carries no relationship to where either project
  sits on disk.
- **So moving a project changes its implicit path names and nothing else.** Dependants keep resolving
  through the declared alias. Only the moved project's own path-bearing values — an `--ssh-home`, an
  `image-execute:` target, a hardcoded path inside its own scripts — need updating.
- **A name that resolves does not prove the argument was the right kind.** Some tools take a project name,
  and some take a provide-name. A string that is both resolves under either. That hides the mistake until
  a later call uses a name of only one kind.

## The key set, and which keys do anything

- **The parsed key set — `Name`, `Requires`, `Provides`, `Declares`, `Keywords` — is the manual's own
  statement.** Read it there. It is not restated here.
- **`Info:` and `Title:` are both valid, and the estate is split on which to write.** Both spellings occur
  in every workspace checked. The infra and deploy projects lean towards `Info:`. The `myx.distro-*`
  packages lean towards `Title:`, which is the one `myx.distro-source`'s own README property list names.
  Neither reaches the stripped internal form. **Whether anything else reads either is not established** —
  a key the parser skips is not thereby a key nothing reads. Follow the surrounding tree rather than
  converting one spelling to the other.
- **`Augments:`, `Suggests:`, `Includes:`, `Installs:` and `Builders:` were not found to gate
  anything.** `myx.distro-source`'s README documents `Augments:` and `Suggests:` as non-gating, and its
  shell parser `ParseSourceProjectInfToCached.fn.include` drops both. Its `MAGIC.md` records `Includes:`
  and `Builders:` as occurring in no `project.inf` in that tree. Whether anything reads any of the five
  is not established. A project that needs to vary a base is forked or sequenced. No non-forking
  specialisation mechanism was found behind any of them. A builder is discovered by its path under
  `builders/<stage>/`, never by a key.
- **Key order in the live population is `Name`, `Requires`, `Provides`, then `Keywords` where the
  project carries any.** Empty placeholder keys carried for symmetry are a minority form and are not
  the convention.

## Grouping inside a value

The continuation rule itself is stated in the manual and in `myx.distro-source`'s own README. Every entry
carries its trailing backslash, the last one included, and the list closes with a blank line. What
follows is only the grouping convention layered on top of it.

- **A line carrying only a backslash is a blank separator inside the value, and is how a long
  `Provides:` is grouped.** The parser collapses it away. It exists for the reader.
- **A blank line with no backslash ends the value, silently.** Every entry after it, up to the next key, is dropped with no error. Inside a value, the separator is always a backslash-only line.
- **The established group order inside a `Provides:` is this: the abstract capability alias, the
  `exec-update-*` fragments, the `context-variable` declarations, then the paired
  `sync-source-files`/`deploy-sync-files` lines.** One blank-separated group covers each synced
  directory.

The `--` token prefix that opts a project out of whatever would otherwise select it is the manual's own
"Stage Selectors and Opting Out" section. Read it there.

## Ordering is declaration order, and the `after` list is reversed

The single most-guessed-at property, and the one an installer's correctness rests on.

- **Fragments are emitted in build-sequence order across projects** — a dependency's fragments before
  its dependants' — and in **declaration order within one project**. Nothing is sorted at any stage.
- **The `exec-update-after` list is emitted reversed.** The `before` fragments run in sequence order and
  the `after` fragments unwind it, so the deepest dependency's `after` fragment runs last.
- **The `0.`/`1.`/`2.` digits in a fragment filename are a readability convention aligned with
  declaration order, never a sort key.** Renumbering a file changes nothing about when it runs.
  reordering its line in `project.inf` is what does. Two files sharing a digit run in the order their
  lines appear.
- **A dependant's fragment can therefore rely on an abstraction's fragment having already run.** That is
  what makes a thin per-host script's `test -x` guard on an abstraction-installed binary sound. Verify
  the position rather than assuming it when the guard matters.

## SSH target resolution is assembled, not read off one project

- **The host project's own `deploy-ssh-target:<name>:<port>` is filtered as an *own* provide.** It
  selects which projects are deploy targets at all. A project inheriting one through `Requires:` is not
  thereby a target.
- **`deploy-ssh-client-settings:` is collected as a *merged* provide.** The connection settings therefore
  arrive from the whole `Requires:` chain. Typically `--ssh-user` comes from a service or client
  project, `--ssh-host` from a location project, and `--ssh-home` from the namespace's own deploy-client
  project, namespace-wide.
- **One token may carry several flag/value pairs**, as `deploy-ssh-client-settings:--ssh-user:<user>:--ssh-home:<path>`.
- **`--ssh-home` is a workspace-relative path**, not an absolute one and not relative to the declaring
  project.
- **A `deploy-ssh-target:` value is a name and a port, not a reachable address.** Where the merged
  `--ssh-host` differs from it, the published port is commonly a NAT forward on the location host. A
  claim about how a host is reached, made from the host project alone, names the wrong host and no user.
- **Selector uniqueness is checked against `deploy-ssh-target:` lines, never against host names in a
  namespace structure file.** A name present in the topology is not thereby a selectable target.

## Synced data travels as a declared pair

- **A directory under the project's own `data/` reaches a host through two lines, not one.** One is an
  `image-prepare:sync-source-files:<sourceName>:data/<name>:<name>` that stages it. The other is an
  `image-install:deploy-sync-files:<name>:<targetPath>` that places it. Writing one without the other
  produces no error and no file on the host.
- **The `<sourceName>` selector decides whose `data/` is harvested.** The `.` value is the declaring
  project's own. The `*` value walks the sequence, taking only projects whose own sequence contains the
  declaring project. The `**` value takes every project in the sequence that holds the path.
- **A `**` harvest is why severing a project takes two conditions**, not one: the `Requires:` line
  removed *and* the project out of the build sequence. While it remains in the sequence its `data/`
  files still arrive.
- **A project declaring a `**` harvest for a directory it does not itself contain is declaring an
  extension point**, to be filled by a dependant. Landing such a project alone yields something that
  installs and cannot serve.

## Account and permission declaration lines

Both families are plain `Provides:`/`Declares:` tokens with no key of their own.

- **An account project declares its whole identity through tokens rather than files.** The tokens are
  `install-user-username:`, `install-user-fullname:` (spaces written as `+`),
  `install-user-password-hash:`, and `install-user-ssh-key:<path within the project>`. In the wider
  population they also include `install-user-email:`, `install-user-google-oauth:` and
  `install-user-blocked:true`. One `install-user-ssh-key:` token per key file. An undeclared key file in
  the tree is inert.
- **Group membership is a `Requires:` token carrying a colon-modifier**, as `accounts/<user>:<role>`. The
  modifier is not part of the identity matched. The fallback strips it after an exact match fails, so the
  user project needs no knowledge of the group.
- **A user project may provide an alias alongside its own name.** That is how an identity owned by another
  namespace is admitted to a group without a second project.
- **A `project.inf` carrying `install-user-password-hash:` is credential-bearing.** The hash sits inline
  in cleartext for a real account on a live host.
- **The inline hash is the estate's declaration shape, not a leak.** Every namespace's accounts tree
  declares it this way, and the account's own install fragment carries the same value to the call that
  sets it. It is never reported as an exposure, moved to a secret store, or raised as a question.
- **The handling rule binds the values, not the file.** A real account's hash, key and oauth-id values are
  not reproduced outside the project declaring them. That covers every other file, document, message,
  report and commit message. Editing such a project in place is ordinary work. An example uses an
  obvious placeholder.
- **Skillset registration is three `Declares:` token families**:
  `magic-team:team-member:<path to the member's folder>:<selector>` contributes a member from that
  project. `magic-team:directory:<name>:<ceiling-read|ceiling-write>:<path>:<host-glob>` and
  `magic-team:workspace:<name>:<path>:<host-glob>` register a place, granting nothing. And
  `magic-team:permissions:<namespace|workspace|directory|project>:<selector>:<allow-read|allow-write|allow-tool>:<member>[:<glob>]`
  grants. Their selectors and defaults are in `--help`, under `--owner-workspace-upsert` and
  `--make-harness-indices`. Any of them with `--` glued in front is an inert reference line.
- **A product is declared as `Declares: magic-team:product:<id>`.** The `<id>` is the product id, lowercase
  letters, digits and hyphens. It ties the declaring project's product to the team's product map. The
  line belongs in a `project.inf`, a source edit for the owner. `--product-card-declares` reads each cached
  card once and proposes one such line per source project that a card lists by repository and that does not
  declare that card's product, as `PROPOSAL-DECLARE: <project> <product id> <repository>`. It writes nothing.

## Fragment file conventions

- **An abstraction's fragments live in `host/install/`.** They are named
  `<project basename without its `setup.` prefix>.<digit>.<topic>.txt`. The digit is `0` for prepare, `1`
  for one subsystem each, and `2` for the main body. A `.after.txt` counterpart exists where an
  `exec-update-after` is declared. `host/scripts/` holds patch scripts, not install fragments.
- **A thin per-host script sits at the project root as `install-<host>.sh.txt`**, not under `host/install/`.
- **A fragment's own shebang does not select its interpreter.** The deploy transport pipes the generated
  aggregate to `bash`, and each fragment body is embedded as data inside it. A bash-only construct
  therefore runs whatever the header says. A portability argument about these fragments is usually about
  the wrong thing. A file installed as a real executable under `data/**` is the opposite case. It does run
  under its own shebang. Read how a file is executed before deciding which standard it is held to.
- **The aggregate carries no `set -e`.** A failing command inside a fragment does not stop the run unless
  that fragment opens with its own. A host then comes up looking installed while under-configured.
- **A fragment runs non-interactively with stdin already consumed.** A `read` of any kind hits EOF
  immediately. Under a fragment's own `set -e` that aborts the fragment while the outer script continues.
  A guard fails closed, it does not prompt.

## Reading list

- The `myx.distro-.local` package's own help pair for the `project.inf` file format covers the grammar,
  escaping, encoding and the property list. It also covers the `Requires`↔`Provides` matching rule and the
  `--` opt-out. **The home for the file itself. Read it first.**
- `myx.distro-source`'s own README and `MAGIC.md` — the pipeline stages, the project and workspace
  folder layout, and the `image-prepare:*` directives.
- `myx.distro-deploy`'s own README and `MAGIC.md` — the `image-install:*` directives, the target
  selectors, and what a generated installer's exit status does and does not mean.
- `magic-developer/reference/shell.md` — the shell standard the fragment bodies are actually held to.
- `reference/mcp.md`, `reference/messaging.md` — sibling format modules, same axis.
