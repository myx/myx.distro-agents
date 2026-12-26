---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Code review: the checks a changed line must pass

Read this when reviewing code, whoever wrote it, in any language and any project. Each section turns rules of `magic-developer/reference/code-craft.md` or `shell.md` into what the reviewer looks for and what counts as a finding. A rule is cited by its name there. A project's own names, paths and scans are in that project's document.

- A review is reading: every changed file is read whole, and every test it adds or changes is read whole. The reviewer runs nothing. The tests, the scans and the call-path checks are the builder's. They run before the handback and are carried in its gate, and the reviewer reads their results.
- A scan may follow a pattern the reading found, to see how far it reaches, and the reading then goes on. A scan finding is confirmed by reading the lines it names.
- A review reads the change. A shape that already stood before the change is no finding against it. It is a defect of its own, named in the review's report apart from the findings (`breach-is-defect`).
- A finding names the check it failed, quotes the line, and states the form the site takes instead.
- The call-path checks come first. A breach of them passes every test, and the system then runs thousands of times slower.

Companions: `evidence-discipline.md`, on what makes a check able to fail, and `live-side-effect-verification.md`, on a run with real consequences.

## Contents

- A scan or a loop where one lookup answers
- A process on a call path
- A load that serves a path the file never takes
- A guarded load whose name or file is wrong
- An operation in a file of many operations
- An insert of another language that is neither short nor its own file
- A family of operations written as copies
- An unnecessary function
- A variable derived from another
- A store path behind a name
- A store read past its owner
- A store path the caller builds
- A name without its prefix
- A file outside its subsystem's folder
- A locale pin or a spelled-out range with no reason
- A write to the system temp folder
- A check run outside the test runner
- A check that names its subject by its folder
- A check that writes a store file by hand
- A gate that carries no scan
- A stage landed by copying whole files
- A review that reads only what the diff adds

## A scan or a loop where one lookup answers

Rule: `one-lookup-not-a-scan`, `cost-follows-the-answer`, `loop-body-holds-only-its-own-work`, `no-nested-scans`, `kept-index-not-walk`.

For every loop the change adds or touches, say how many turns it takes and what one turn costs. Look for:

- a scan, or a loop of loads and scans, where the answer is one record a registry or an index holds.
- a load, a scan or a process inside a loop body, where nothing about it changes between turns.
- a scan of a whole list inside a per-item outer loop, or a membership test inside the loop that grows the collection it scans.
- a read of a whole store, folder or listing on a call path.

A finding is work that grows with the size of the store where the answer does not. No measurement is needed to report it: the finding names the loop, its turns, the cost of one turn, and the lookup or the single pass that replaces it. A new walk that the project's own check of call-path walks does not list, with its reason, is a finding by itself.

## A process on a call path

Rule: `no-needless-parse-or-process`. Shell forms: `shell.md`, `call-path-no-process`.

Look for, on any line a request, a pass, a round, a gate, a start or a loop turn runs:

- a capture, a pipeline or a background job.
- a value taken from a process where a builtin fills it.
- a call of a helper whose body loads or starts something.

A finding is a process started where a builtin does the same work, or a process per record where one pass reads them all. The finding names the call path, how often it runs, the line, and the builtin form.

## A load that serves a path the file never takes

Rule: `load-right-before-use`, `load-after-early-exits`, `includes-by-use`.

Look for:

- a load at the top of a file, of another file only some of its paths need.
- a load above an early return, or in a branch that turns away before the use.
- a served call that parses text belonging to a path it is not on.

A finding is a load that runs on a call which never uses what it loaded. The finding names the load, the calls that pay for it, and where it belongs. The opposite mistake is also a finding: deleting a repeated guarded load on another branch, where each sits at its own call. The question is which runs reach the use, never whether the line appears twice.

## A guarded load whose name or file is wrong

Rule: `guarded-load`, `guard-names-its-function`, `loud-load`, `no-optional-call`.

Look for:

- an unguarded load inside a function, with no comment saying the reload is on purpose.
- a guard that names another function than the gate of the file it loads, or a file with no function named as the file.
- a load pointing at a file that only pulls the function in as a side effect.
- a load whose failure is silenced, or a call made only "if it is defined".
- a dispatcher branch whose load of its operation file sits behind a guard.

A finding is any of these. A dispatcher branch loads its operation file plainly: that file is the operation's body, and the guard would skip it on the second call.

## An operation in a file of many operations

Rule: `one-operation-one-file`.

Look for:

- a file serving two or more operations, and what its branch does for each one.
- an operation's body reached as a function called once.

A finding is an operation whose body sits in the dispatcher instead of its own file. A finding is also a per-operation file whose whole content is one function called once. A branch of a few lines stays inline, and that is no finding.

## An insert of another language that is neither short nor its own file

Rule: `insert-short-or-own-file`, `insert-file-is-a-real-file`. Shell form: `shell.md`, `insert-own-file-form`, `heredoc-two-shapes`.

Look for, in any host language:

- a program of another language held in a string: awk in shell, a query in a program, a script in a template.
- a long constant of another format: XML, JSON, HTML, a heredoc body.
- an insert indented or quoted to fit the host.

Put the rule's five questions to the insert, in order. A finding is an insert left inline that answers yes to one of the first four: it needs a host escape, it is over 20 lines, it carries know-how, or it is over 10 lines and not a plain list. A finding the other way is a file made for an insert that reaches question 5. A finding is also a file with no header comment saying what it takes and gives. The finding names the insert, the file it becomes, and every site that reads it.

## A family of operations written as copies

Rule: `family-is-one-branch`, `path-gain-not-text`, `merge-only-what-changes-together`.

Look for:

- two or more branches whose text differs in a few places.
- several operations of one shape, added one after another.
- a change that merges similar steps of separate paths into a shared file.

A finding is a copy-paste family where one branch with a pattern and a table of the differences would serve. A family of two or three that share nothing but a name is no finding. Similar steps on two separate paths are no finding either. A change that merges them onto a file every caller parses is the finding: answer what the running path gains before writing it up.

## An unnecessary function

Rule: `no-single-caller-function`, `no-rename-wrapper`, `function-keep-reasons`, `inline-trivial-everywhere`.

Look for:

- a function called from one place.
- a function wrapping a couple of lines, where its caller could state them.
- a wrapper that only renames an existing call.

A finding is a new function that meets none of the reasons a function stays, and is neither genuinely reused nor named for meaning its body lacks (`reuse-or-meaning-stays`). A trivial function kept because a caller sits in another file is a finding too. The finding names the lines that belong at the call site.

## A variable derived from another

Rule: `no-single-use-variable`.

Look for:

- a name assigned text built from another name.
- a chain of two or more such assignments.
- a name holding a value read once.

A finding is such a variable read further away than the same few lines of one block, unless the algorithm needs it there. The finding quotes both lines.

## A store path behind a name

Rule: `literal-location`.

Look for:

- a function or a variable wrapping a store path or another system-wide convention.

A finding is any indirection between the convention and the site that uses it. The finding quotes the wrapper and states the literal form.

## A store read past its owner

Rule: `store-owner-only`, `include-is-contract`.

Look for:

- a file naming a store its own concern does not own.
- a path the owning concern hands out for a caller to build on.

A finding is a read or a write of a store by code that is not its owner's. Not a finding: the owner's include, loaded to call its functions. A row from a text-level scan is a matching line, not a confirmed breach. Read the line before reporting it: a store only named in a message is no read (`diagnostic-names-concept` is the finding there).

## A store path the caller builds

Rule: `store-owner-only`.

Look for:

- a call passing a path into another concern's function.
- a caller assembling a store path from an id before the call.

A finding is a caller that builds the path to another concern's part, where the owner's function could take the id. The finding names the call and the id the owner takes instead.

## A name without its prefix

Rule: `shared-prefix`, `two-word-names`, `searchable-token`.

Look for:

- a new global, and the prefix the file's other globals share.
- a new local, and the prefix the function's other locals share.
- a bare one-word name, or a one-word record key or marker.

A finding is a new name carrying neither prefix, or a bare generic word. The finding names the sibling the new name should have followed.

## A file outside its subsystem's folder

Rule: `file-in-its-subsystem`.

Look for:

- a new file, and the subsystem whose work it does.

A finding is a file living outside the folder of the subsystem it serves. The finding names the folder and every load site the move touches.

## A locale pin or a spelled-out range with no reason

Rule: `shell.md`, `one-result-in-every-locale`, `ranges-are-exact-by-entry`, `locale-pin-only-where-it-decides`, `high-bytes-only-under-c`, `bad-pattern-is-not-a-miss`.

Look for:

- `LC_ALL=C` in front of a command whose pattern is ASCII literals and classes.
- an alphabet or the digits spelled out letter by letter.
- a script that is its own entry and does not set C collation.
- a byte above 127 in a pattern with no `local LC_ALL=C` in its function.
- a `[[ =~ ]]` whose failure to compile is read as "does not match".

A finding is a pin with no result it changes, a spelled-out alphabet or digit class, an entry with no C collation, a high byte matched outside `C`, or a status 2 treated as a miss. The finding names what the locale changes at that site, or says it changes nothing.

## A write to the system temp folder

Rule: `shell.md`, `no-system-temp`, `variable-not-file`.

Look for:

- a temp template under the system temp folder, or a hand-written path under it.
- a scratch path assembled from a fixed directory and a name the code chose.
- a scratch file holding a value that fits in a variable.

A finding is any write outside the project's own temp folder and the run's own folder, or a file that was not earned. The finding quotes the line and the form the site takes.

## A check run outside the test runner

Rule: `project-test-runner`, `rig-is-the-real-run`.

Look for:

- a new driver, wrapper or loop that runs its own subjects.
- a run that does not clear the caller's environment.

A finding is a check run any way but through the project's test runner, even where it produces the same output.

## A check that names its subject by its folder

Rule: `subject-by-name`, `every-means-derived`.

Look for:

- a check reading code by file name, or by a fixed folder.
- a population listed by hand under a message that says "every".

A finding is a check that breaks on a move, or claims a class it only listed. The finding names the selector and the one that survives.

## A check that writes a store file by hand

Rule: `fixture-through-owner`.

Look for:

- a check writing a store file with its own text.
- a fixture made by copying a store file into place.

A finding is a fixture built anywhere but through the store owner's own writer. The finding names that writer.

## A gate that carries no scan

Rule: `gate-the-copy`, `read-gate-then-land`.

Look for:

- a gate with no result of the project's own scans of the tree the change touched.
- a scan run with no root given, which reads the live tree and not the changed copy.
- a row the scan printed that live does not have.

A finding is any of these, the gravest class first.

## A stage landed by copying whole files

Rule: `merge-three-ways`, `diff-proved-to-apply`.

Look for:

- a landing that copies a file whole from an older copy.
- a removed line that was a live call from another landing.
- a diff file nothing proved to apply.

A finding is any of the three. The finding names the file, the line, and the check the landing runs.

## A review that reads only what the diff adds

Rule: `no-consistency-rewrite`, `no-cosmetic-sweep`, `red-before-green`.

Look for:

- a removed line that is not this change's own kind: a revert of another's work.
- a rewrite of working lines for consistency alone, mixed into a behavioural fix.
- a green check with no red run behind it.

A finding is any of these. A diff is what it removes as much as what it adds. Before trusting a green check, read in the gate that the builder watched it fail on a constructed known-positive case.
