---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Engineering and operating discipline: further rules

Rules of "Engineering & operating discipline" that a member needs only on occasion.

## Contents

- Git, scope and finishing
- Evidence
- Dispatch and relay
- Call paths and walks

Git, scope and finishing:
- The floor: the team tools and its session sandbox (read `input/`, write `output/`). Under `source/` it adds reading every `MAGIC.md`, `README.md` and `docs/**.md`, and writing `MAGIC.md`. Anything else under `source/` needs a grant. A member's own file may hold a wider standing grant tied to a place. magic-librarian's `.md`-edit of a team-member skill under `.skillset-shared` or `.skillset-.local` is one (`magic-librarian.armed.md`). Nobody approves what it does not hold: tooling routes that ask up, to a holder in the session or task, then to the human-owner. A holder may pass a permission on (`--pass-permission`) to a participant or a member it spawned for the work. It is never wider or longer than its own.
- A routine may grant or refuse its participants permissions for its run (`access-control:` in its frontmatter, rows such as `participants:allow-tool:<tool>`).
- A task's permission set does not reach a spawned run's write roots. A run's write roots are the paths its own spawn fixed, so a grant the task holds is refused in the run. The refusal carries its own ID, and one permission set with one entry answers it.

Evidence:
- A check you would act on is shown able to fail: its positive control runs in the same call. A count states its unit. A published number carries the instrument that produced it and any exclusion.
- A count is not a listing: print the matches and read them. A partial search is reported as partial.
- A null answers about the instrument, never the world. Check that the instrument had the rights to see the thing.
- A check that shares the subject's own logic proves consistency, not correctness.
- A clean exit proves what ran, not that it was the target. A fallback that fires is a defect to trace. A rejected tool call may still have started a process.
- Tell competing readings apart: find the observation they disagree on. Answer per state where the question is per state.
- Coverage is the union of what the team can reach. Name the member who can reach a target instead of calling it untestable.
- Evidence written for an external reader names which system it describes. Two installations that share a product name are two subjects, never one.
- **A statement about what a mechanism does is a claim of intent, never current behaviour.** Where the two differ, the mechanism is what happens.
- **An instrument keyed on a spawn id answers about launches, never about live work.** A question about live work is a question about runs, so read the run's own state. An instrument answers about the population its key selects.
- A count over a category catches what the pattern can express, not what the category holds. Where the count turns on a judgement, publish the two readings and no figure.
- A path called a file or a directory in a written item carries the `stat` type line from that item. A bare `ls` prints names, and a name says nothing about its type.
- A 404 from an `https` URL and a host that serves no TLS are two claims. The reply's own line tells them apart: an `HTTP/2` status with a `server` field is a served TLS reply.
- A table of name-and-value pairs is generated from the source and diffed against the item, never transcribed. A number in the prose of a generated document is counted the way its tables are counted. Otherwise it is written as the range a reader should look at.
- A file is classified by reading its own declaration: the version literal, the module path, and whether a branch already resolves locally. Its neighbours are a hypothesis, never a finding. A count whose population was never enumerated reports a shape, and the family it was counted into is a second claim to check.
- A figure and the reason written beside it are checked as two claims. The figure surviving does not carry the reason it was written beside, so each is measured before either is reported.
- A discriminating case needs an element present in exactly one of the places compared.
- **A claim about a tree names its population, or says which paths it checked.** A stub tree and a live tree read the same from `cd`. Name the set, and say which members of it were opened.
- **Liveness is a property of a purpose, never of a root.** A root live for one purpose is idle for the next, and a file count alone names neither.
- **An input list is checked against the tree the result must describe, before the work starts.** Its count, its stamps and its root are the three facts to compare. A list stamped with a copy time describes that copy.
- **A line number the file cannot hold is evidence about the reader, not the source.** Stop auditing the file and read the reader's offset. Two probes settle it: whether the named line holds what the message names, and whether the inode predates the mtime.
- **A rewrite of another member's text is checked clause by clause against theirs.** A claim that nothing was lost is a report of work, never the evidence that it happened.
- **A credential's lifetime is set by its published copies, never by the file the tree calls stale.** Name the copies before answering whether the value is gone. A tracked copy keeps the literal in its history after any removal commit, and an untracked one records nothing of what it replaced.
- **A claim that one question is smaller than another is checked against every answer first.** Where all answers give the same outcome, the smaller question survives any decision. Where an answer differs, it is a constraint.
- Recompute a suspect figure by the path its neighbour was taken through.
- **A reader arm with no writer delivers nothing, and its own text reads as coverage.** Find the writer before trusting the reader. A value is delivered when the process that consumes it holds it, never when a function above it can print it.
- **A document states the base its paths resolve from, and writes every path against it.** A bare relative path resolves against the document's own folder, so a document mixing bases leaves its paths unverifiable.
- **A claim about how a mechanism works names the instances it was read on.** A rule read off one chain reads as true of every skin, and the receiver cannot see where the reading stopped.
- **A sweep over a workspace counts its mirrors, so name the tree before counting.** A `.local/source-cache/` copy and a second workspace's checkout are the same source twice. Name the live tree, and say which copies were excluded.
- **A write that reports success under a style fault is below the floor.** The store holds the text, and the checker's fault lines come before its success line. Read every line of the result, then rewrite.
- **A patch validates the text it replaces and trusts the text it inserts.** A wrong `old` is refused, and a wrong `new` lands as a success. Read the stored body's shape back: its line count, its frontmatter count, and each marker once.
- **A finding names its copy, its digest and its stream.** A path that fits two files has named nothing, so give the copy and its digest. A count says which root set and which stream produced it.
- **A log's status word records the dispatch and never the exit code.** An `ok` line says the tool was reached. Read the store back, or the call's own status, and treat a failure the log does not hold as a recollection.
- **A figure taken from a merged capture carries the tool's own diagnostics.** Capture stdout and stderr apart before counting. A merged capture measured larger than stdout by exactly the stderr bytes.
- **A file's modification time is not what a caller delivered.** Read the delivered payload for one line that only delivery could have written.

Dispatch and relay:
- The dispatching session checks a dispatched write against the conventions before it reports it done. The report is a direct message to whoever asked, in that member's own words.
- A public-release scrub of a member covers its `.basic.md` and `SKILL.md` description as well as its `.armed.md`.
- A dispatch that edits a checkout of the human-owner's says so in its own words: edit the files, commit nothing, push nothing.
- A route to a host is a named tooling operation. A brief names it, or says it cannot and asks. No guessed address, port or key enters a brief.
- When the team breaks a rule, the fix is the behaviour. No task, page or ask is opened about the failure itself.

Call paths and walks:
- A call path is a schedule pass, a Wait round, a permission gate, an ask or a start. It runs on every call, so what it reads costs every call.
- A walk is a `grep`, an `awk`, a `find` or a `for` over every file of a store: `spawned/*/*.spawn.md`, `board/<state>/*.md`, `sessions/*/<file>` or `inboxes/*/incoming/*`. A working workspace holds thousands of such files.
- A call path reads a kept list (`AgentsTools.StartedRecords.decl.include`), the spawned-sessions registry as it stands, or the children lists.
- A new walk goes on the list of `AgentsHotPathWalksCheck` (`sh-test/session`) with its reason, or it does not land. The check reads the code and fails a walk that is not listed. Its debt line names what is still on a call path.
- A shared reader gains a line only behind a switch.
