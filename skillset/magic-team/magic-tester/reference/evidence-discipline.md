---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Evidence discipline: making a check able to fail, and a result mean what it says

Read this when judging whether something is actually verified — a fix, a
migration, a detector, a converter, a number quoted in a report. These are
properties of the evidence itself, independent of any one domain, language, or
test framework. Companion to `live-side-effect-verification.md`, which covers
managing blast radius when the run itself has real consequences.

## Contents

- The governing question: what result would have falsified this
- Establish the failing case before the passing one
- Verify what stores, not what sends
- Byte-identical output over a full-grammar corpus, for a package that carries no checks
- Read the instrument before trusting the measurement
- A system's enforcement path and its reporting path are different surfaces
- A refusal for want of privilege reads exactly like an empty result
- A limit and its cause are two measurements
- One store's operations do not share a name grammar
- A probe answers its own predicate, not the question it was asked
- A check over a cumulative source measures a window it never named
- A measurement carries its timestamp
- A refusal and a failure share one status
- A guard that fires is evidence. A guard that stays silent carries none
- A check that leaves a process running signals it only while it is still that process
- A check compares a tool's own result, not its whole reply
- A check makes its rig under the workspace, never in the system's temp folder
- Establish which way a check errs before deciding whether it needs a fallback
- An oracle settles what opinions divide
- Test the inputs the design is silent about
- A sanitised environment manufactures the failure it then reports
- Absence of a notification is not evidence of progress
- A working-tree probe is evidence only in a checkout the task owns
- Where a package's checks live, and how a row is shown able to fail

## The governing question: what result would have falsified this

Ask it of any measurement before trusting it. Where there is no such result,
nothing has been measured.

Every section below is one form of that question. A check that cannot fail is one form. A probe answering its own predicate is
another. So is an instrument returning the same answer for every subject, and
a census whose buckets are drawn from the rule under test. Each is a
measurement with no disconfirming outcome available to it. Each reads exactly
like a result.

Worked evidence: five premises held as fact and falsified the same day, each by
a single read:

- that the garbage collector retires inbox items.
- that a stalled lock protected anything.
- that the lock was held at all.
- that the `archive:` escape did not run.
- that deletion was permanent.

None of the five was checked, and one read overturned each. **A premise
load-bearing enough to act on is cheap enough to check.** The five are reported
rather than measured here. The rule stands independently of the count.

## Establish the failing case before the passing one

Reinforces the "Engineering & operating discipline" rule: a check you would
act on is not a result until it has been shown able to fail. This section adds
the ordering that makes that operational:

1. Construct the input the defect makes fail, and watch it fail, against the code
   as it stands.
2. Apply the fix.
3. Watch that same input pass.

A pass observed only at step 3 is equally consistent with two readings. The
fix may be working. The check may be unable to fail at all. Consider a filter matching nothing, a
comparison against a file that was already correct, or an assertion the run
does not reach.
**A clean comparison becomes a result once the same comparison has been seen to
come out dirty.** Where the defect predates the session, the failing case already
exists: check out or reconstruct the prior state and run against that. This is
the highest-value single step in a verification round. Spend the time there
before spending it anywhere else.

**A planted positive is verified as planted before the sweep's result is read.**
A decoy built to be found is a control only once it is present where the
instrument actually looks. A marker meant to identify a process may never reach any argument list. The
scan then hunts something that was never there. The clean answer that follows
is about the decoy, rather than about the subject. Confirm the plant is visible to the instrument, through the
instrument, before the negative counts.

**Same call is not the same instrument.** A subject and its control read with
different bounds, filters or formatting are two measurements, and the
difference between them is the apparatus. One session read a subject with
`head -14` and its control with `head -4`, and reported its own truncation as a
property of the subject. Take the control through the identical shape.

**A success word belongs to its call site.** Where a check crosses two routes to one effect, read each route's own token and assert each one. Separate a run that reports several failures at once into instrument and subject before writing either down.

**A two-sided probe is read against the flip its arm must see.** The flip is a
change in the subject with every other input held. An input is held only when
it cannot move between the two readings. A clock read twice a second apart is
not held at all. Two poles that differ across that flip prove the arm reads the
subject. Two poles that differ across a change in the arm's own environment
prove only that the arm follows the environment. Two poles that agree prove
nothing until the flip is named. An arm correct by design ignores the flip it
was tested with, so agreement there is the arm working. The instrument is
broken when the arm agrees under a flip it must respond to. Name that flip
before the probe runs, hold every other input, and keep one arm that must move
beside it.

**A two-sided contract is checked with the real reader and the real writer.** A stand-in that hard-codes one end proves that end alone. Where either end is fixed by hand, the pair is untested.

**A rule drawn from an evidence table is quoted against every row of that
table.** A row where the subject passes is a subject behaving correctly, not an
instrument failing to fire. A generalisation that the table's own passing row
refutes is the draft being wrong, and the row is the evidence.

**A criterion written in a comment is not a check.** The line the script runs is all that reads it. A clause no case can fail is a sentence, not a check.

## Verify what stores, not what sends

A write path's own success reports that the send happened. That covers an
API's `ok: true`, the echo of the payload that was sent, and the writer's exit
status. What was
stored is a second question, answered by reading it back through the independent
read path. What a reader sees is a third, answered by inspecting the rendered
surface.

The three diverge routinely, one divergence per pair. Emoji are submitted as
glyphs and stored as shortcodes. Line breaks are submitted as newlines and
stored as spaces. A bare email address is stored as plain text, and rendered
as a link at display time.

So read back through a separate path: a fetch call, a fresh open of the file,
a query against the store. Where the question concerns what a person sees,
look at the rendered form as well. An answer to one of the three leaves the other
two open.

**A sweep that watches writes is blind to a move.** The rule above reads one
write back. A sweep auditing a whole run records where `mv`, `cp` and `ln` put
things, and never where they took them from. A move then reads as a no-op, and
the sweep's clean result says nothing about the one operation that takes a file
away. Record the source operand too, and put a move through the instrument
before trusting a clean sweep.

**A store's repeated entry is not a repeated event.** A transcript may record one call three times. A count over it then counts entries rather than actions, so count the distinct thing and say what deduplication produced it. Read the surface the action lands in instead: the thread for a post, the file for a write.

## Byte-identical output over a full-grammar corpus, for a package that carries no checks

**A package's checks live in its own `sh-test/`** (see "Where a package's checks live" below). Where a package has none, that absence is the gap to report. A differential run over the same input is the method meanwhile: a harness built and discarded per session.

What a good suite gets right transfers to any domain:
  - every assertion has a self-test mode, running it against an input that must trip it and one that must not.
  - assertions read the produced output, not reachability, because a broken route can still answer 200.
  - each case is named, and carries a written reason it exists.
  - fixtures are added alongside the real assets, and the originals are never edited.
  - each run is isolated: loopback only, an unprivileged port, fresh working directories. A real copy of the artifact tree in the run's own `output/` folder means nothing checked in is written to.
  - a finding is recorded with its date, and marked stale when its premise stops holding.

For a transformation with no dedicated suite — a converter, formatter, generator,
template renderer — a regression net is cheap to build and reusable afterwards:

1. Assemble a corpus exercising every construct of the input grammar, including
   the combinations the implementation handles specially.
2. Run the pre-change implementation over it and keep the outputs.
3. Run the post-change implementation over the same corpus and diff byte for
   byte.

The change may be an addition to a shared index, rather than a transformation
of an input. The same three steps hold, with the "before" manufactured rather
than found. Hold the new thing out, ingest, and snapshot every existing entry.
Put it back, ingest again, and snapshot again. Then diff the two snapshots. A single snapshot taken after the fact cannot answer "did anything else
change". It has nothing to be compared against. The question it appears to
answer is a different one.

A byte-identical diff bounds the change to what it was meant to touch. The net's
strength is exactly its corpus coverage, so grow the corpus by the constructs a
change touches rather than by volume. A change designed to be purely additive should produce an identical diff over
the pre-existing grammar. The net pays for itself on the change that was
supposed to be additive and turned out not to be.

## Read the instrument before trusting the measurement

A count's name is a label someone chose. Its definition is the code that produced
it. Before a number is quoted as evidence, establish what the tool actually
counted. Which unit is it: a thread against a conversation, a file against a
record, a row against an entity? Over which population, and after which
filters?

The shape of the failure is a unit mismatch. A coverage figure is quoted for a
message class, where the counter's unit is threads rather than conversations.
Those two populations merely look interchangeable. The check is one step: find
where the number is produced, read the unit off the code, and restate the claim
in that unit.

A negative that comes back identical for every subject is the same question
asked of the instrument. A probe may enumerate a config directory's subdirectories, where the
configuration is held in files inside it. It finds nothing, and concludes no
member holds the key. Every member with real configuration holds one. **A uniform "none anywhere" — none configured, none matching, none present — is
a finding about the instrument. It stays one until a subject with a known
positive answer has been put through the same probe.** That positive control is
the cheap half: a single known-yes case through the identical command shape,
before the sweep's result is offered as a result.
`magic-developer/reference/shell.md` carries the shell-side form of this under
its Principles, for recursive searches whose empty output looks the same either
way.

A control measures only against an answer written down before it runs. Without
that number, a second run agrees with the first for the same wrong reason.

**A non-zero count is not self-validating.** A plausible number clears the instrument
that produced it, so nothing in the count shows whether the walk reached the whole
population. A count offered as evidence is confirmed by a second instrument over the same
population, walking by a different method. Their agreement is the evidence. A
known-positive control covers the other direction, and answers for a negative alone.

**A control proves the instrument reaches its own subject, never that a count reached the
whole population.** In the case behind this rule, a search whose command was not kept reported four `layout`
directories where the truth was seven. The known-positive control ran on a different
name over the same tree, and reported seven. That figure belongs to the control's own
subject, so neither number could be read against the other. It proved the walk runs, and
left the count's completeness untested. The count was settled instead by a second
instrument over the same population, which agreed at seven.

**A census whose categories are drawn from the rule under test can only confirm
it.** A proposal held that a quotation closes a sentence where a capital follows. It
was tested by counting every quotation site in the canon, bucketed by whether
a capital followed. Six lowercase-follows sites then read as defects. The table
was the hypothesis restated with counts beside it. Reading the instances refuted it three ways. A quotation followed by a code
span leaves a lowercase word, and is a boundary. One followed by a
parenthetical gloss opens with a bracket, and is a boundary. An ellipsis
quotation followed by a proper noun is not one.
Neither outcome was a bucket, so neither could appear. Draw the categories from
the subject before the rule exists, or read the instances themselves. A count is
evidence only where a disconfirming bucket was available to it.

**The same failure appears one level earlier than bucketing, in how the candidate
population is built.** A check on a naming convention can find no violation. It takes `--intern-op-*`
or `board-ops-*` naming, and greps for names already shaped like the pattern
under test. Anything not shaped like the rule was never a candidate. Build the population by a method that does not presuppose the rule: a full
listing, a broader grep, the schema itself. Then test membership against the
rule. Never search for the rule's own shape to build the set being tested.

**Before calling a count wrong, name the store it counted.** Two correct counts
of two subjects look exactly like one wrong count, and the reading that follows
is a hunt for a fault in a sound instrument. A scan reporting none of a kind
against a full item count, where the same kind is plainly present, is the shape.
One store held the items and no such file. A second store, untouched for two
days, held them all. Without one item that only one store holds, every reading
fits both answers. So find the subject the two instruments must disagree about,
and let that decide between them.

**A measurement's scope and the claim's scope are one sentence, or the number is
wrong.** A count taken inside one package and reported as a property of the
family is not an approximation of the family's number. It is a different
measurement wearing the claim's words. Name the population the instrument
actually covered, in the sentence stating the result, and widen the run rather
than the wording.

**A rig whose subject reads a stored record asserts the subject read the record the rig wrote.** Read the subject's own state file. Check the source is in it before measuring any figure from it.

**A listing's column names its own subject.** A value is about that subject. A column headed `from` answers who wrote the row, never which store holds it. Read the heading as the subject of its values. Take the folder the question is about from the call's own filter.

**A check that needs an identity the run lacks gives a red-looking refusal.** Read the check's own header for the identity it needs. Name in the round every check that cannot run under the run's own identity. Neither is a finding about the code.

**An agreed conclusion is re-read least.** Restating it in other words is not checking it. A restatement taken as confirmation closes the question unchecked.

## A system's enforcement path and its reporting path are different surfaces

Neither one's silence describes the other. Reading the code that enforces a rule
establishes what that code does when the rule is broken. That establishes nothing about whether the system reports the condition
somewhere else. The other surface may be a listing command, a query option, a
log line or a help entry.

The gap is easy to miss because the first reading is genuinely correct. A resolver that accepts a malformed state without complaint is a true finding
about the resolver. By contrast, "the tooling has no diagnostic for that
state" is a claim about every surface the tooling has. It rests on a search
that was never run. The second is
what a reader plans around.

So name the surface that was actually read, in the sentence stating the result,
and check the reporting surfaces before generalising to the system. Where a
pre-flight check does exist, it is usually cheaper than the failure it prevents.

A second worked case, same shape. A resolver's hardcoded scope name says what
that resolver uses. It says nothing about what the estate defines. A session read one scope and found no channel key under it. It concluded the
channel role was missing. The proposal built on that reading was refused. The read was correct about
the resolver and wrong about every other surface that holds configuration. Name
the scope actually read in the sentence stating the result, and check the other
definition sites before generalising to the estate.

## A refusal for want of privilege reads exactly like an empty result

An instrument answering under insufficient rights reports absence in the words of
a genuine negative, and nothing that counts rows can tell the two apart. `vm list` under a non-root identity answers that virtual machines can only be
managed by root. It was recorded as "no guests, vmm not loaded". Every
conclusion drawn downstream was wrong.

This is the authorisation case of the positive-control family above. It takes
the same instrument: one known-positive subject, through the identical command
shape, under the identical identity. Establish that the identity used actually had the rights to see the thing. Do
that before reporting the thing absent. The output alone never carries that
difference.

A refusal line describes the call, not the store. One known-good item through
the same call, with its full name and its processed flag, settles what "not
found" means here.

## A limit and its cause are two measurements

**A guard or limit is measured on both sides.** A set of refusals shows what it stops, never what it allows. A true limit does not prove which mechanism imposed it. Run accept cases beside the refuse cases. Name the mechanism only where an accept case and a refuse case separate the two.

## One store's operations do not share a name grammar

One store's operations do not share a name grammar. A refusal from one says
nothing about what the next operation does with the same name. Read each
operation's own check before describing what the store holds.

The inbox is the worked case. Three operations over one folder apply three
different rules to one string.

- `--get-inbox-item` gates the prefix and not the suffix. `note-*`,
  `inquiry-*`, `reflection-*` and `warning-*` pass, and the stored name is
  then opened as given.
- `--trash-inbox-item` and `--mark-inbox-processed` gate the suffix and not
  the prefix. A name not ending in `.md` is refused.
- The work-duty scan globs `incoming/*.md`, so any other name never lists
  and never wakes a wait.

An item stored with no suffix is therefore readable by that exact name,
unclosable by both closing operations, and absent from the scan. A probe that
reads it answers for the read alone. Two closing operations that refuse it
answer for the closers alone. Neither result describes the store.

## A probe answers its own predicate, not the question it was asked

A check that runs cleanly reports on the condition it actually evaluates. A
false positive lives in the distance between that condition and the claim it
gets quoted for. Five shapes it takes, each producing a wrong
report to the owner:

- **Existence is not configuration.** `[ -f ]` passes on a zero-byte file. Where most files of a kind are empty, a `[ -f ]` probe
reports every one of them as configured, and an empty one reads the same as a full one. The
  discriminator is `[ -s ]`, or reading the key the claim is about.
  Where a layer creates the file on first access, existence carries no
  information at all by construction. `myx.distro-agents`' `MAGIC.md` records
  that as a contract of `--agents-config-option`.
- **A pipeline's exit status is the last command's.** `op | tail -2 ; echo "rc=$?"` reports `tail`'s status, so a rejected call
reads back as `rc=0`. That is how "the op accepted it" gets reported for a
call the op refused.
  Capture the status of the command whose success is the claim, ahead of any
  pipe or substitution. `magic-developer/reference/shell.md` carries the adjacent `cmd ; rc=$?` under
  `set -e` case in "Shell constructs that fail quietly". It is a different
  cause with the same result: a status that reads clean for something else.
- **A clean exit and an empty answer share one exit status.** A resolution that finds nothing exits 0 with an empty sequence.
It is shaped exactly like a successful resolution of a project that genuinely
requires nothing. A console
  can mask the other half: the failing call prints `exited with error status (1)`
  on stderr while the pipeline still returns 0. Assert the exit status *and* a non-empty result. Neither alone separates the
  two. A baseline captured before an ingest is worth nothing, whichever it
  was.
- **A name lookup answers about the search path, not the machine.** `command -v` answers from this
  shell's own list, never from what the machine holds. An external executable answers only where `PATH`
  lists its folder. So a JavaScript engine in a framework bundle answers nothing, and that silence is a
  fact about one list. Reach that name by a second route before reporting it absent. That route is a
  known install location, a framework bundle, or a package that ships it. Re-running the same lookup does
  not widen it.
- **A probe that scans places in a fixed order answers its own order.** A subject in two of them is reported from the first. Read the probe's predicate before trusting its answer. Read the subject by a path that cannot be ambiguous.

So state the claim, read the predicate the probe evaluates, and check the two
are the same sentence. Where they differ, the fix is the stronger probe rather
than a caveat attached to the report.

**A prohibition on a named line states what must stay true of its behaviour,
and the check reaches the guard deciding whether it runs.** A string held
unchanged at line 66 is unchanged as text, and a guard change fifteen lines
above it means the line is never consulted. A prohibition on a symbol holds
where the symbol is not moved, and the changed line beside it can decide
whether the block owning that symbol executes at all. Neither a text-identity
check nor a substring check sees a guard. So state the behaviour the
prohibition protects, and reach the guards above the guarded line. A text
check answers about bytes, and is never reported as answering about behaviour.

## A check over a cumulative source measures a window it never named

A journal, a shared log, a rotated file and a whole-host probe all hold
earlier events. A match over one of them is evidence about its whole extent,
never about the event under test.

Bound the read to the event: the unit's own start timestamp, the marker the
operation wrote, or the file it created. A tail length is a size, never a
start.

State the window in the report, beside the result.

## A measurement carries its timestamp

Where several sessions edit one tree concurrently, a file read is true of a
moment rather than of the file. Two readers reaching opposite conclusions about
the same flag, line, or absent block are both reporting accurately from either
side of an edit.

So a finding about file state states when it was taken. A finding that
contradicts another is re-measured against current state, before either is
called wrong. Where the conclusion matters, capture the evidence with its instant: the
command output plus the commit or mtime it was taken at. A disagreement then
resolves by ordering, rather than by argument.

- State the file's `mtime` beside the claim's own stamp.
- An absent-at-read with a file stamp earlier than the claim is a finding about the claim.
- An absent-at-read with a file stamp later than the claim is a finding about the reader.

A format string that appends a suffix is not a conversion. `stat -f '%Sm' -t '%Y-%m-%dT%H:%M:%SZ'` prints local time with a typed `Z`. Compute the instant with `date -u -r "$( stat -f '%m' <file> )"`. Both commands are macOS and FreeBSD forms. The two arms agree only under `TZ=UTC`, where local time is UTC. Run them side by side in another zone: there, agreement is an instrument that never reached its subject.

## A refusal and a failure share one status

A check that cannot reach its subject
stops with a non-zero status, and so does a check that ran and found the defect.
A suite result read by status alone cannot tell them apart. One check refused four
times on a machine holding 18 to 24 other runs, saying in its own last line that
the death it measures was never asked. It then passed whole on the same code at a
quiet moment. So read the check's own last line, which names which of the two
happened, and never count a refusal as a red.

**A check killed at its own bound leaves no row.** It reads as a check that does not exist. A killed run reports nothing about its subject. Where a run folder holds no row for a check, read the call's own bound beside the runner's last line. Do that before reporting the subject unmeasured.

## A guard that fires is evidence. A guard that stays silent carries none

Several common mechanisms succeed by doing nothing, and that success is shaped
exactly like the work having been done:

- `mv -n` skips an existing destination and exits 0. `cp -n`, `ln` against an
  existing name, and similar refusals behave the same way.
- a limit or cap that truncates a result set without reporting the truncation
  returns a partial answer indistinguishable from a complete one.
- a conditional whose branch was taken silently, where only the other branch
  logs.

Two ways make these observable. Have the guard report when it fires: a
message, a distinct exit path, a counter in the output. Also verify the
postcondition directly, instead of the command's status. Check that the
destination now holds what was moved, and that the returned count sits below
the cap rather than equal to it. A result whose size equals the cap is a signal to re-run with a
larger one before quoting it.

## A check that leaves a process running signals it only while it is still that process

A check that signals a process it kept from an earlier step sources the one
shared helper for this, `sh-test/check-fixtures/rig-processes.include.sh`.
`AgentsTestSignalsCheck` holds it, and guards against a new `kill`, `pkill` or
`killall` outside it. Process ids come round quickly while tests run. A kept number can belong to a
different process by the time it is signalled. The helper notes a process
together with when it began, and signals it later only while its pid is still
that same one.

## A check compares a tool's own result, not its whole reply

Every reply of a tool call carries the host's time as a content part of its
own, beside the result. That is a second text item in MCP, and a separate part
of a tool message in the model loop. It is never a line of the tool's own
output. A result over 8 KB comes back as a reference to a kept file. A check that compares what a tool
gives sources the one shared helper for this, `sh-test/check-fixtures/rig-reply.include.sh`, and passes the
reply through `rigReplyBare`. It gives the tool's own result. Where the reply names a kept file, that file
read back. Otherwise the reply with its date part dropped. Where the result is
then the tool message's only part, it is folded back to the string the message
had before it.

**A result that matches its control is the harness speaking, not the subject.** A staged shim sits where the real tool should be, so its own fault lands in the inputs. Re-extract every derived input from its source after the run.

## A check makes its rig under the workspace, never in the system's temp folder

No file of the package is kept in the system's temp folder (the owner's rule, held for every file of the
package by `AgentsTempNamesCheck`). A check that needs a folder to live in sources the one shared helper for this,
`sh-test/check-fixtures/rig-temp.include.sh`, and asks `rigTempDir <name>`. It
gets a new, empty folder under `$MMDAPP/.local/agents/scratch/sh-test/`, made
by `mktemp -d`. The folder sits beside the harness's own scratch and outside
every member's floor, so no grant of the workspace reaches a path of a rig. With no workspace it makes nothing, says so
on stderr and returns 1, for the check to end on before it reports a result.

**A rig run under a stripped environment needs three things before any red is
read.** Its origin, `MDLT_OPTION="--run-from-path <origin>"` with
`MDLC_INMODE=extern`; a `source/` directory under the scratch `MMDAPP`, without
which the run refuses to detect its input source; and `MDAT_SKILLSET_ROOT`
holding copies of the members the rigs name. A run missing any of the three
fails in shapes that read as product defects, so complete the environment
before reading a red. The data root and every token stay out, so a rig cannot
post or write real data.

**A copy proves nothing while the environment still names the original.** Clear every root variable the code reads before a sandbox run. A copy and the real tree differ only by that setting.

## Establish which way a check errs before deciding whether it needs a fallback

A pre-check wrong in one direction only is adoptable on its own. One that can be
wrong in either direction needs something behind it. Which of the two it is gets
measured before the design is settled, not assumed from how accurate it feels.

Worked case, workspace resolution. The members table can answer "don't know"
where the true answer is yes. It cannot answer "stay" where the true answer is
a different workspace. A member carrying one row while operating
correctly from three workspaces is exactly that false
"don't know". The costs sit the same way round. A false "don't know" spends an unnecessary
workspace switch. A false "stay" would aim work at the wrong target, and it is
unreachable. That one-directional failure mode is what makes the
table-check adoptable with no fallback path behind it.

So enumerate a proposed check's wrong answers and price each one before arguing
about its hit rate. Errors that all land on the expensive-but-safe side need no fallback. A check
that can be confidently wrong in the costly direction needs one, however
rarely it is.

## An oracle settles what opinions divide

The question may be conformance to a specification: a markup dialect, a date
format, an escaping rule, a protocol frame. Where a reference implementation
exists, run the input through it and read the answer off the output. `pandoc`
settles a GitHub-Flavored-Markdown question that reading the spec alone leaves
two members answering differently.

The same move covers the class. It may be a validator for a schema, a parser
from the spec's own project, or the actual consuming product where rendering
is the question.
Cite the tool and its version alongside the answer so the finding stays
checkable. Where no reference implementation exists, say which reading the answer
rests on.

## Test the inputs the design is silent about

A specification describes the shapes it anticipated. Defects concentrate in
the shapes it did not mention. Those are enumerable up front for any input
type:

- **empty** — zero rows, an empty string, an empty variable used to build a path
  or an argument list.
- **one element** — where separators, headers, and pluralization logic have
  nothing to separate.
- **ragged** — rows of differing widths, a table whose header and body disagree.
- **absent** — an unset variable, a missing file, an option with no value.
- **extreme** — one very large element, a very long line, deep nesting.

Empty earns first attention, because empty tends to expand rather than fail.
An unset base path resolves a check against `/etc`. An empty argument list
leaves `find` to walk the current directory. An empty glob is passed through
literally. Build these into the corpus as a transformation or path-handling routine is
written. Assert the intended behavior for each. That is a stronger statement
than the absence of a crash.

**An inherited acceptance figure is a floor.** It is never the whole measure. Where a fix removes what a count names, enumerate the other decisions its predicate makes. Report each one.

## A sanitised environment manufactures the failure it then reports

`env -i` strips `PATH` and `HOME` along with everything else. A probe run
under it reports a tool as absent, and a home-rooted path as missing, whatever
the real state is. The verdict looks decisive — "CLI NOT INSTALLED" — and it conceals
the blocker that actually exists. Nothing is learned about the subject. The
measurement describes the harness.

Sanitise named variables, never the whole environment. Where a clean
environment is genuinely the point, put a known-positive subject through the
same sanitised shape first. The general form is the positive control above: an
instrument that answers "absent" for every subject is answering about itself.

The mirror failure costs as much: an environment variable **inherited** and not
noticed. A shell channel may carry its own `MMDAPP`, `KUBECONFIG`, `AWS_PROFILE` or
`GIT_DIR`. Each of those points every command that honours it at a subject the
operator did not choose. A `cd` does not change it. Two commands compared side by side can then
be reading two different systems while the transcript shows one directory. So before an A/B run, print the variables that select the subject. State the
subject in the finding, rather than the directory the command was typed in.

## Absence of a notification is not evidence of progress

A spawned session can end its turn without any completion notification firing —
finished, silent, and indistinguishable on the notification channel from one still
working. Waiting longer produces the same nothing.

A session's state is established by asking something that answers either way.
Candidates are the roster, the tracking document it was told to write, and a
direct ping. Never treat
"I have not heard back" as "it is still running", and never report progress that
rests on it. This is the reporting-surface rule applied to sessions — the channel
that would have carried the news is not the channel that holds the state.

**Presence of output is not evidence of liveness either.** A log tail shows what
was written, never that anything is still writing. The last lines of a finished session and of a working one are identical. A
tail re-read a moment later is identical again, whenever the session ended
between the two reads. So liveness is established by something that answers: the roster, a direct
ping, the document the session was told to update. It is never established by
output already on disk.

## A working-tree probe is evidence only in a checkout the task owns

A working tree that another session is editing is not one state, it is two: what
is committed and what is not. A measurement that does not separate them reports in-progress lines as settled
fact. It cites line numbers that have already moved. It produces findings that
will not reproduce for whoever reads them next.

**That separation is only available where the checkout belongs to the task alone.**
Version control runs asynchronously to the work, and sweeps parallel work in
with it. In a shared checkout, a status probe then answers about every session
active on that machine. It does not answer about the task that ran. It cannot attribute a change to the task. Neither a clean nor a dirty answer
means what it appears to mean. That makes it useless for the question it is
most often reached for: whether only the expected files changed. Verify that by reading the specific files the task was
expected to touch.

The probe is real evidence in a task-own branch, a task-own checkout, or on a
machine operating under other rules. There it is worth running first. Every
finding then names which of the two states it holds in: HEAD, working tree, or
both. Untracked files are the sharpest case: a file that exists only in the working
tree makes the code around it read as finished work. A cited line number may not carry what a report said it carried. Treat that as
the coordinates having moved under an active edit, and re-measure by content
rather than by line. Do not treat it as the finding being false.

## Where a package's checks live, and how a row is shown able to fail

- **A package's checks live in its own `sh-test/`, fixtures in
  `sh-test/check-fixtures/`, named by their type, such as `<check>.<command>.stub.sh`.
  Nothing but a check ends in `.test.sh`.** A check finds its package from its own location, with an override variable for
  a mutated copy. It does not assume `MDLT_ORIGIN` points at the package.
- **A row is shown able to fail on a copy.** Sync the package tree into the run's own `output/` folder with `rsync -rtLO --delete --exclude=.git`: a real copy, no `.git`.
Break the one line the row guards. Run the same check against the copy, once
per behaviour.
- **A reader for words, dates or names proves only that those patterns are
  absent.** Each pattern needs a sample that trips it. An allowance is
  structural, never a hand-written list: a name inside backticks is a value, for
  example.
- **A rig that runs a tool on a copied tree puts the copy under a scratch
  workspace used as `MMDAPP`.** A path outside the workspace and the
  access roots is refused by design. Run `chmod -R u+w` before `rm -rf` when the
  tree holds `u=rX` files. Never copy `ssh/`, secrets or keys into a scratch
  tree: use dummy files.
- **A rig origin carries every package beside the tooling, never the ones a
  check names.** One rig origin held two of them, and every mixed text then read
  as unreadable while the product was sound. A grep over the tooling's own script
  finds one package, and some package paths are built from a variable, so no
  grep over literal paths sees them. List the sibling directories and keep the
  packages. The listing over-reaches and needs the packages picked out: in the
  `ws-myx-devops` source tree, `find "$MDLT_ORIGIN/myx" -maxdepth 1 -type d`
  lists 15 entries, the origin itself and 14 children, of which 7 carry a
  `project.inf` and 3 are dot directories. Take the count in the tree that
  `MDLT_ORIGIN` names, and say which tree that was. Meant for
  `ws-myx-devops/source/myx`, it is 7. Meant for `ws-myx.prv-farm/.local/myx`,
  it is 6.
- **Re-derive the route from a check to its guarded line.** A gate that landed since can outgrow a task's own recipe. Read the path the code takes now. Prove the row on a reverted copy, with a clean copy beside it.
