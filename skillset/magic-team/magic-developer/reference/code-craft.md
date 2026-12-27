---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Code craft: writing style, names, and indirection

Read this whole before writing code. In review, hold every changed file against it, rule by rule. It applies in any language and any project, to all code: new, changed and already standing.

The goal is working code. Each rule has a name to cite, says what to do, and says what breaks otherwise. The sections are sorted by the damage a breach does, worst first. The call-path rules lead: they are broken most often, no test catches the breach, and it stalls the whole system. A language's own forms are in its language module. A project's own names, paths and checks are in that project's document.

## Contents

- Before code is handed back
- The habit this exists to break
- Each call runs only its own path
- Loads and contracts
- Inlining and removal
- The style
- Simplicity is a requirement
- A requirement is a property of the result, not a structure in the code
- The counter-rule
- A check is code, and it is proven by its red
- Bounds, reserves, and the guard that repairs
- Batch changes
- What already works is not rewritten
- Comments: quantity and content are two separate checks

## Before code is handed back

Answer each question for every line written or changed. An answer of "I did not look" is a failed check.

1. Which path runs this line, and how often does that path run? (`own-path-only`)
2. For each loop: how many turns, and what does one turn load, scan or start? (`loop-body-holds-only-its-own-work`)
3. Is the answer one record? Then is it one lookup? (`one-lookup-not-a-scan`)
4. Does it load or read the smallest sufficient set — the relevant layer, subset, partition or shard — and never a larger overlay? (`smallest-relevant-set`)
5. What does this call make the interpreter parse, and does the call use all of it? (`load-right-before-use`, `one-operation-one-file`, `insert-short-or-own-file`)
6. Is any function called from one place, or any variable read once? (`no-single-caller-function`, `no-single-use-variable`)
7. Does every failure reach the caller as a failure? (`failure-ends-run`, `error-exits-nonzero`)
8. Was every new check watched to fail? (`red-before-green`)

## The habit this exists to break

The default habit is to wrap, name, extract and layer, because it looks professional. Code written that way does not work, for three reasons:

- **It is too slow to finish.** A helper costs a call. A call into a file not yet loaded costs a parse of that whole file. A wrapper that starts a process costs a process. On a path taken per request, per record or per loop turn, each of these multiplies until the system stops answering.
- **It hides its defects.** A construct behind a helper, and a location behind a chain of names, are both invisible at the call site, so review passes them. A helper is also not inherited by a spawned subprocess, so a path that works inline breaks once it is forked.
- **It cannot be reviewed.** Logic scattered into named fragments cannot be followed in one pass, and code nobody can read is rejected.

Write less structure and these do not arise.

## Each call runs only its own path

These rules matter most. A breach of them breaks nothing a test sees: the code is correct and every check is green. The system then runs thousands of times slower, what took a second takes hours, and every call hangs. A call path is whatever runs on every request, pass, round, gate, start or loop turn. Before a line is written or accepted, name the path that runs it and how often that path runs.

It is one subject seen from several sides, and this section, "Loads and contracts" and "Inlining and removal" cover it together:

- the algorithm does one lookup where one lookup answers.
- small code is inlined, never called.
- a file is loaded only on the path that calls into it, once, right before the use.
- nothing is parsed and nothing is run that the path does not use.
- files are cut so that a call reads its own operation and no other.
- text of another language is short and inline, or a file of its own.

A review requires this whole section. Code that breaks it is sent back, whatever else it fixes.

### The algorithm

The algorithm is chosen before the code is written. Nothing here is found by measuring.

- `one-lookup-not-a-scan`: where the answer is one record, take it by one lookup in a kept registry or index. Never by a scan, and never by a loop of loads and scans. A simple check then costs one step, not thousands of includes.
- `cost-follows-the-answer`: the work of a call grows with the size of its answer, never with the size of the store or the number of things that exist.
- `loop-body-holds-only-its-own-work`: for every loop, say how many turns it takes and what one turn costs. A load, a scan or a process inside the body is paid on every turn. Whatever does not change between turns is done once, outside the loop.
- `no-nested-scans`: a scan inside a scan, or inside the loop that grows what it scans, costs the square of the size or worse. Keep an index, or make one pass that serves every item.
- `kept-index-not-walk`: a call path takes a kept measure or an index, never a walk of a store. A new walk on a call path is listed with its reason in the project's own check of them, or it does not land.
- `smallest-relevant-set`: read the smallest sufficient set of source and data. Where source or data is splittable by meaning — a layer, subset, partition or shard — load or read only the part the question needs; leave the rest unread and unparsed. Source: load only the files this path calls. Data: read only the layer, partition or shard this question needs. The active set is much smaller than the historical overlay and may contain terminal records: the cleaner leaves every terminal record younger than 60 seconds. An all-records listing scans the active set, terminal records included; there is no separate historical scan. Each operation filters the scanned set for its intent. An active-session question never opens, scans or rebuilds the historical overlay; only non-active thread or session machinery reads it. The same rule applies to every other meaningful split: removing unneeded reads and parsing is the call-path work.

The shape to refuse, and the shape that replaces it:

```
bad:   for each wanted name:  load the library ; scan the whole registry for the name
good:  load the library once ; read the registry once into an index ; for each wanted name: index[name]
```

The first costs names x (one parse + one full scan). The second costs one parse, one scan and one step a name. Both pass the same tests.

### What a call pays for

- `own-path-only`: a call parses and runs what its own path needs, on a small shared setup. Nothing goes upfront to serve a minority of calls. One trivial line never needs a file of hundreds of functions loaded to run it.
- `no-needless-parse-or-process`: no load on a path that does not call into the file, no process where a builtin does the work, no process per record where one pass reads them all. A call path starts no process per call.

### How files are cut

- `one-operation-one-file`: a multi-operation file is a compact dispatcher whose branch loads the operation's own file. That file is the operation's body, never a function called once. A branch of a few lines stays inline. The parser never reads a 1000-line file for a 2-line operation.
- `insert-short-or-own-file`: text of another language or format inside a source file is inline, or a file of its own. The test is the one for a function: its size, and what it knows. This holds whatever the two languages are: a program in a script, a query in a program, a template, an XML, JSON or HTML constant, a heredoc body. Ask in this order and stop at the first yes:
  1. Does it need an escape of the host's quoting? Then it is a file.
  2. Is it more than 20 lines? Then it is a file.
  3. Does it carry know-how: a step that needs a comment, a loop, a function, or state kept from one record to the next? Then it is a file, at any size.
  4. Is it more than 10 lines? Then it is a file, unless every line is plain and of one shape, such as a list of values.
  5. Otherwise it is inline, written where it is used, and repeated at each site that needs it. No file is made for it.
- `insert-file-is-a-real-file`: a file made for an insert is written in that language's own standard, under its own extension, beside the code that reads it, and read where it is used. It carries a header comment that says what it takes and what it gives. The file is what gives the text its own formatting and indentation, comments on its lines, its own syntax check, and a name every scan and editor can find. Inline it has none of these, and the host's parser reads it on every load, for every call, whether or not that call uses it.
- `split-by-feature`: split a file per source, per feature or per operation, never into trivial pieces. Five or more includes of about 1 kB each, loaded on the path, beat one 3000-line file loaded once and run again in many calls inside it. One long algorithm may be one large file, where the most common path threads through all of it.
- `file-in-its-subsystem`: a subsystem has its own folder, and a file lives in the folder of the subsystem it serves.
- `internal-step-loads-include`: a command script is for an external call. An internal step loads the exact include it needs, and reaches a tool through its loaded functions. It never re-enters a whole command script. An operator calls the command.

### Where a load sits

- `load-right-before-use`: a function loads what it calls right before the call, behind a guard that costs no process. It never trusts a caller to have loaded it. A file never loads, at its top, files only some of its paths need.
- `load-after-early-exits`: a load sits after every test that can end the call before the use. A load at the head of a function is paid on the runs that return early, and those are usually most of them.
- `includes-by-use`: single responsibility never means one include at the top of the file. Each include sits where its own path first reaches the call. A second guarded load on another branch is correct. The defect is a load above a path that never uses it, never a repeated guarded line.

### Duplication against a shared prefix

- `path-gain-not-text`: the test is what the running path gains, never how alike the text looks. Two copies on two paths are two paths each paying for what it uses. One copy on a shared prefix is every path paying for what it does not. Duplication is the cheaper failure, and it is undone by reading one file.
- `repeat-small-code`: no trivial variable and no trivial function goes in a common place. Repeat a few lines at each site, twenty times if that is faster for the call paths.
- `large-repeat-is-include`: a large repeat, or a complicated gotcha, becomes an include of its own, loaded at each site that uses it. Never merge it into a file those paths already share. Inlining is no licence to repeat a large algorithm.
- `merge-only-what-changes-together`: merge only code that must change together: one operation family, or one path's own steps. Similar steps on separate paths are not that.
- `family-is-one-branch`: a copy-paste family of operations is one branch whose pattern lists them, with a table of their differences. Never N copies.

## Loads and contracts

- `guarded-load`: a load inside a function is guarded, so its file parses once a process. An unguarded load parses the whole file on every call. A load stays unguarded only where loading again resets per-call state on purpose, and a comment says so.
- `guard-names-its-function`: a guarded load names the gate of the file it loads. The gate is the file's main function, named as the file. A file and its gate that do not match are fixed by renaming the one that states the meaning worse. The guarded code ends at the end of its function or its branch. The file is the one that defines what the code calls, never one that pulls it in as a side effect.
- `loud-load`: never silence a load's failure, and never follow it with a silent fallback. An explicit failure is fine.
- `no-optional-call`: never call a function "if it is defined" where the code depends on it. A broken load then yields stale data while the checks stay green. Only an entry point that bootstraps its family is asked for that way.
- `library-or-dispatcher`: a file is a library or a dispatcher, never both. A library defines functions and runs nothing at load. Nobody loads a file with a dummy argument to reach its functions, and a file with a side effect at load is never loaded from a guard.
- `include-is-contract`: an include of another concern is that concern's contract. Loading it to call its functions is right.
- `store-owner-only`: only the owner concern's functions read or write an internal data store. Every other concern asks the owner and gets data back. The owner's function takes an id and builds the path itself. A caller passes the id, never a path.
- `diagnostic-names-concept`: a diagnostic names the concept its reader can act on, never another concern's store or file.

## Inlining and removal

- `inline-trivial-everywhere`: a trivial function is inlined at every call site. A caller in another file is no reason to keep it. Trivial is judged by the job, not by the length of the body: a body grown around a small job is cut back to the job, then inlined. Inlined code is faster and simpler, and both are the measure.
- `find-every-caller`: before inlining or removing a function, find every caller by name, in the code, the scripts and the tests. Change them all in the same change, in whatever file each stands. Otherwise a caller is left calling nothing.
- `dead-code-goes`: a function named nowhere else goes. Of a function defined twice, the first copy is dead and goes. One name with two implementations in two files is fixed to one.

## The style

### Shape

- `straight-line`: write a block as top-to-bottom prose. The reader starts at its top and reaches its end without leaving.
- `structure-only-where-real`: add a function, a variable, a layer or a file only for real reuse, or for a name that carries meaning its body cannot. Never to organise, tidy, decorate or show effort. Each added name is one more thing to hold, and one more place a defect hides.
- `write-where-used`: in doubt, write it where it is used.
- `no-single-caller-function`: no function called from one place, and none that wraps a couple of lines. Otherwise the reader leaves the block, the run pays for a call, and the construct inside is hidden from review.
- `no-single-use-variable`: no variable for a value used once, and none trivially derived from another. Otherwise there is a second place to resolve, and a second place a wrong value enters, behind a plausible name. A derived variable stays only where it is set and used within the same few lines of one block, or where the algorithm needs it there.
- `no-out-global`: no global used as an out-parameter. Otherwise the caller's state changes at a site that does not show it, and a second call overwrites the first.
- `no-rename-wrapper`: no wrapper that only renames an existing call. Otherwise one call has two names, and a search for either misses the other.
- `function-keep-reasons`: a function stays for one of three reasons only.
  - The language's own mechanism needs one, such as an exit or signal handler.
  - An API needs one whatever its content. An API runs the function by a name held as data: through a variable, from a dispatch table, or stubbed by a check. A direct call from another file is no API.
  - It carries non-obvious knowledge that needs its gotcha comments.
- `one-line-declaration`: a declaration and its assignment are one line. Split them only where the joined form loses a status the code tests. The language module names that case.

### Names

- `two-word-names`: a name is at least two words in camelCase: `doClose`, `needsClose`, `openChar`, `nestDepth`, `fieldCount`. Never a bare `close`, `depth`, `key`, `value`, `data`, `i`, `n`. This holds for every kind of name: parameter, local, field, function. A bare word collides with the language's own vocabulary or with a name another file holds, and the error then points at an unrelated construct. Two words cannot collide.
- `shared-prefix`: a name takes the prefix its neighbours share. A global takes its file's prefix. A local takes the prefix its function's other locals share, so a function holding `actPath` and `actRound` takes `actX`. A bare generic name such as `tmp` is a defect.
- `searchable-token`: every token a search must find is a compound of at least two words: a record key, a marker, a file stem. Write `last-checked:`, never `read:` or `scan:`. A bare word also matches the prose and the unrelated code around it, so a search for it returns everything but the token.

### Locations and values

- `literal-location`: write a path, a filename or a system-wide convention literally at the site that uses it. No place function, no variable, no chain of names. Otherwise a wrong location passes review behind its name.
- `variable-not-file`: a value that fits in a variable goes in a variable. A scratch file adds a path to construct, a cleanup, and a failure branch for each. The language module names the cases that earn a file.
- `computed-number`: write a number only where its reader needs it to act, and compute it where it is printed. Never type in a tally of a list, the size of a set, a count of call sites or of table rows. A typed number is wrong as soon as the thing it counts grows. Name the things instead.
- `relevant-only`: a comment or a message tells its reader only what is relevant to them.

### Failure and work

- `failure-ends-run`: write as though the first failing step ends the run, whether or not the file switches that mode on. Put nothing that must happen after something that can fail. Work owed on the failing run belongs to the scope's own exit handler. Otherwise the cleanup is skipped on exactly the runs that needed it.
- `no-needless-work`: work the result does not need is a defect now, not an optimisation for later. Two operations doing what one does is one too many. It binds hardest on a path taken constantly.
- `two-readers-two-grammars`: where a tool parses a source file as data, the file's layout is not free. Read the parser's anchor before reformatting anything. Record the constraint in one short line at the point an editor would break it. Otherwise a cosmetic edit breaks the file silently.
- `system-requirements`: the language, its version floor and the tools a file may call are the project's system requirements, stated in the language module. A construct outside them breaks on the platform nobody tested.

## Simplicity is a requirement

- `simple-task-simple-code`: a straightforward task gets straightforward code. Complication is a defect before any question of whether the code works.
- `nothing-extra`: no variable, function or file beyond what the requirements and efficiency need. An unnecessary temp file, variable and function are one fault in three shapes: a unit created to hold a step that did not need holding, with something to create, name, track and clean up.
- `stub-does-its-own-steps`: a stub written for one call site takes mandatory arguments and does its mechanical steps itself. It does not hand them to its caller as options.

## A requirement is a property of the result, not a structure in the code

- `requirement-not-structure`: a constraint is something true of the finished result. Check it against the result, never mirror it inside the code. A list of caveats is not a list of mechanisms: no variable, file, handler or branch per caveat.
- `convoluted-requirement-is-a-finding`: where a requirement seems to need something convoluted, that is a finding about the requirement. It goes to the human-owner, not into the code.

## The counter-rule

- `reuse-or-meaning-stays`: a genuinely reused block stays a function, and so does one whose name carries real meaning its body does not. The test is reuse or comprehension, never tidiness. The ban is on names that carry nothing.
- `family-convention-wins`: a convention the sibling packages of the family already follow outranks the rules of "The style". Check a new call form against the family first. An objection to the family's form is filed as a `reflection-*`, never acted on as an edit.
- `general-case-before-shared`: check a tool-specific fix against the general case before it moves into shared code.

## A check is code, and it is proven by its red

A checker reports green on its own counterexample as readily as on a clean subject. What settles it is the red.

### The instrument

- `red-before-green`: an instrument is finished once it has been watched to fail, against a case that violates the very assertion it makes. Reasoning that it would fail is not that. An assertion that passes on both the broken and the fixed code proves nothing: a count, for one, opens after the line it counts from.
- `control-both-ways`: run one case that must pass and one that must fail, in the first run, in the same call as the measurement. Where both return the same value, the instrument is broken, and the measurement is withdrawn, never reported with a caveat.
- `check-matches-the-change`: a check written before a change reports on what it was written for. Read its assertions against what the change alters.
- `enforce-not-restate`: a rule that keeps being violated in new code is unenforced, not under-stated. Make it an executable check wired into a pass that already runs. A stronger sentence in the same place is not a fix.

### The rig

- `unreachable-subject-fails`: a stage that cannot load, extract or select its subject fails loudly. It never prints a pass.
- `rig-is-the-real-run`: build the rig with everything the real run loads, every setting it reads, and every record its readers expect to find. A rig that never started reports exactly like a subject that broke, so a batch of failures is read in the rig's own output first.
- `project-test-runner`: a check runs only through the project's test runner. A home-made driver that does not clear the caller's environment lets a rig run as the caller.
- `stub-path-reaches-the-host`: a stub rig whose `PATH` is its stub folder plus system folders still reaches every host tool those folders hold. Point `PATH` at the stub folder and a bare folder, or state the host assumption in the check's header.
- `subject-by-name`: a check finds its subject by function name or by a glob over the code tree, never by file name or fixed folder. Otherwise it breaks on every move.
- `fixture-through-owner`: a check builds its fixtures through the store owner's own writer, never by writing a store file by hand. Otherwise it asserts its own guess at the format.
- `fixture-is-program-text`: a fixture value naming a builtin is a call, and a runner that selects subjects by a glob in its own folder selects itself. Write the fixture as the assignment the real code takes, with a value the language does not execute, and name every subject the harness runs.
- `reset-all-subject-state`: a check that reads a stateful subject twice clears everything the subject keeps between reads, not only its answer cache. Otherwise the second read is skipped and asserts on nothing.
- `help-syntax-not-memory`: a check calls an operation in the syntax its help gives.
- `check-runs-in-seconds`: one interpreter process for a whole scan, never one per file.

### What a result covers

- `count-arms-not-assertions`: a green band covers only the arms it reached. One case repeated across many assertions is one result.
- `every-means-derived`: a check over a listed population cannot claim "every". Derive the population, or let the message say what the list covers.
- `refusing-rows`: where a rule gates a class, the check carries one row per class that must be turned away. Otherwise a widened arm passes on every row left.
- `read-what-was-written`: a check reads the place the code wrote, found through the writer each step calls, never the place its name predicts.
- `skip-and-failure-differ`: an absence reported by subtracting one list from another is a fact about the lists. A deliberate skip gets a word of its own, so it does not print as a failure.
- `name-the-convention`: a digest mismatch is a finding about the convention until the convention is named. A hash answers only for the exact bytes it was given.
- `error-exits-nonzero`: whatever prints a hard error exits non-zero on that same path, and every layer passes the status on. Otherwise every caller's status check is dead code.

### What a measurement covers

- `measurement-answers-its-question`: a measurement answers the question it was taken with, and no wider one. Give each part of a claim its own measurement, or leave the part out.
- `moving-baseline`: a count against a population that moves on its own cannot show its subject's effect. Take it twice with nothing between, on a population the check owns.
- `present-state-dated`: a statement of present state carries when it was taken, and the gate re-takes it before acting. A count taken on a copy of a tree names the copy, and a rebase of the copy voids it.
- `scope-from-definition`: a fix is scoped to the population the rule's definition yields, measured before the first member is fixed, never to an estimate. A population that dwarfs the estimate is a scope question for whoever set the item's exit conditions.

### A refusal

- `layered-refusal-one-gate`: a refusal written at several layers of one call path is one gate. The outer layer answers first and says nothing of the inner ones. Size the change by searching the guard's own message text, never by the layer that refused.
- `refusal-mismatch-is-tool-finding`: a refusal whose message does not describe the call it refused, while an identical call passes beside it, is a finding about the tool. Re-send the call unchanged.

## Bounds, reserves, and the guard that repairs

- `repair-measured-against-bound`: where admission is `size + incoming <= bound - reserve`, the repair fires at the first size that fails it. Admit the repair's own write against `bound`, never against that reduced threshold. Otherwise the repair is refused at every size that triggers it.
- `reserve-is-computed`: the first firing size is `bound - reserve - incoming + 1`, and the repair fits there exactly when `reserve + incoming > repairCost`. A smaller reserve makes the guard a dead branch on every run that needs it.
- `name-both-numbers`: name, at the site, the number the trigger is measured against and the number the admission is measured against. A guard where they are one number cannot be told from a guard that never fires.
- `bound-per-peer`: a bound that keeps one pass short belongs to each member of a walk, not to the walk. Shared, it is spent on the first peer that can absorb it, and the peers after it are never reached. A total budget is a second number, which rotates the starting point or divides the first.

## Batch changes

- `gate-the-copy`: gate a batch change on the changed copy, with the copy's root given to the gate explicitly. A gate left on its default reads the live tree.
- `read-gate-then-land`: read the gate's result before the landing command runs. Never chain the landing after the gate in one call.
- `rewrite-judged-in-context`: a mechanical rewrite of a line is judged by the function or branch the line belongs to.
- `merge-three-ways`: a stage merges three ways against its base, hunk by hunk: only the hunks that carry its own change, every other line as live has it. Never copy whole files from an older copy. Check that no function now on live is dropped.
- `diff-proved-to-apply`: prove a diff file applies, by a dry run of the tool that applies it, before anything relies on it.

## What already works is not rewritten

- `breach-is-defect`: a breach of this file is a defect, not a difference of style. Fix it as its own piece of work, never inside an unrelated change.
- `no-consistency-rewrite`: working code is never rewritten for consistency alone. A difference in style, ordering or phrasing between two correct pieces of code is not a defect. Only a defect, or an explicit ask of the human-owner, justifies touching code that works.
- `no-cosmetic-sweep`: behavioural fixes and cosmetic passes are separate, separately approvable pieces of work. A diff of hundreds of mechanical edits cannot be reviewed, so a real bug inside it goes unseen.
- `legacy-not-for-features`: a long-proven legacy file is never edited for a new or unverified feature. The feature waits, and is escalated.

## Comments: quantity and content are two separate checks

- `comment-is-short`: an internal comment is one line, and a header comment a few at most. A longer one is cut. The header is the leading comment run before the first executable line. Review asks this of each comment, on every change.
- `comment-not-moved-to-docs`: a comment that is cut is deleted, never moved into a document. A document that collects comments is as unread as the comments were, and it is loaded by every run that opens it. Only a design gotcha, or a contract the code cannot show, goes to the project's own document, restated as one named entry in the section of its subsystem. No section is added for one file, one function or one check.
- `comment-durable-fact`: a comment holds a durable fact or convention, per "Rule/instruction/definition/description conventions". It never narrates a past action or explains what changed. A comment can be entirely factual and still too long: the two checks are independent.
- `comment-no-attribution`: a rule's own line never cites the ruling behind it. The author, the date and the words of the decision stay out.
- `comment-volume-costs`: an interpreter lexes a file's comments on every pass. A file read often pays for their number, even where each is within its limit.
- `rename-rewords-comment`: a rename that makes a comment false is reworded in the same change. Read every comment naming either side of the old distinction as part of the rename.
