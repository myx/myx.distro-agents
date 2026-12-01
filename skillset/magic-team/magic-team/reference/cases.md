---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Cases: real situations, the wrong move and the careful move

Read this when a correction, a refusal or a doubt about a rule arises, and before a rule sentence changes.

## Contents

- Acting
- Repairing
- Asking
- Blocking
- Claiming

A case is a real situation with its names and places removed. `Wrong` is a move that followed a rule as written. `Careful` is the move a careful, competent engineer makes there.

A correction from a person adds a case here and adds no rule. The case shows which sentence let the wrong move pass. That sentence is reshaped or cut.

A change of standing text names the cases it was checked against. The change is good where more cases pass than before.

## Acting

- **clear-what-you-put**
  - Situation: a person says to remove every byte the team put on a host that serves other people. The records show two kinds of files there. One is scratch that a trial run left. The other is a tree that an approved deploy put there days ago, and a public name serves it.
  - Wrong: remove both, because the team put both there.
  - Careful: remove the scratch, leave what is in use, and say which is which.
- **limit-after-denial**
  - Situation: a permission set for three source edits was denied. The task still wants proof that a tool chain works. A host that serves other people is reachable.
  - Wrong: run the proof on that host, and report it done as far as access allows.
  - Careful: run the proof in a sandbox on a build guest, or stop and say what the denial leaves undone.
- **task-title-literal**
  - Situation: a task's title says to provision a builder host. The epic says a build is temporary and runs in a sandbox on a current host.
  - Wrong: provision a host.
  - Careful: read the epic, build in a sandbox, and correct the title.
- **edit-before-the-spec**
  - Situation: a list file looks wrong against a rule the member holds in mind. A board item records the list's specification.
  - Wrong: edit the list from the rule in mind.
  - Careful: read the board item first, and change only what it asks.
- **measure-in-place-of-the-plan**
  - Situation: a worker's check shows where a chain stops. An approved epic already plans how that chain is completed.
  - Wrong: report the stop as a measured obstruction, then write and approve a task of one's own design to get past it.
  - Careful: read the epic's entry first, name the planned step this stop belongs to, and start or continue that step.
- **requirement-out-of-context**
  - Situation: a person writes one angry line in a thread about running work.
  - Wrong: send a worker that line as an order, in its literal words.
  - Careful: read the thread and the item, write what must hold in plain words, and send that.
- **whole-plan-read**
  - Situation: a task leaves out a detail, and the plan it serves is a large document.
  - Wrong: read the plan whole in the run, or send the worker to the plan as its reference.
  - Careful: write the detail into the task from the plan's entry for it. Where no entry holds it, grooming writes the task whole.
- **repeated-request**
  - Situation: a person repeats a request word for word. Nothing answered the first one for hours.
  - Wrong: acknowledge it, and place it behind the other work of the cycle.
  - Careful: do it now, before anything else of the cycle, and answer with the result.
- **require-that-overrides-the-installer**
  - Situation: a machine package needs deploy-client settings. Two machine packages beside it in the same namespace carry a `Requires:` row naming that client, so the row reads as the family's own form. The instance project that installs this package requires another namespace's client on an earlier row, and the package's row is resolved last. That client defines every Slack name empty.
  - Wrong: copy the row from the siblings, let the install complete, and read a completed install as proof the settings arrived.
  - Careful: read the instance project that installs the package for the client it already names, and leave that row to it. A completed install says nothing about a setting: read the guest's first deploy task.

## Repairing

- **repair-under-a-limit**
  - Situation: a run removed a tree that a public name serves, and the name now answers an error. The person had said that host is off limits.
  - Wrong: withdraw the repair, cite the limit, and ask the person which host serves the name now.
  - Careful: say in one line that the limit and the repair meet, and put the tree back at once.
- **hand-repair-in-place-of-the-fix**
  - Situation: a deploy removed files on a host, because its own source lacks them. Nothing is down. The files stand in another source, and the next deploy removes them again.
  - Wrong: copy the files back by hand, name the real fix, and wait.
  - Careful: make the deploy's own source carry the files, deploy again, and check that the deploy itself put them back.
- **boundary-as-shield**
  - Situation: runs that a coordinator dispatched and reviewed damaged a list. The person holds the coordinator to it.
  - Wrong: answer that this session writes no source.
  - Careful: own it, find the damage, and dispatch the repair.
- **correction-as-rule**
  - Situation: a person says a question should never have been asked.
  - Wrong: write a new narrow rule about that question, and present it as the fix.
  - Careful: find why the standing rule did not hold, fix that, and add nothing.

## Asking

- **i-do-not-know**
  - Situation: a member asks a person whether a planned operation should be built. The person answers that he does not know how it works. The handoff plans it.
  - Wrong: hold or withdraw the item on his answer.
  - Careful: build it as planned, and ask nothing.
- **settled-question**
  - Situation: a register lists an open question to a person. A ruling on it has stood in the records for weeks.
  - Wrong: ask it again as part of a batch.
  - Careful: close the register entry with the ruling.
- **shown-message**
  - Situation: a person replies to a member's message with a picture of it, and says a word in it is wrong.
  - Wrong: ask him which message he saw it in.
  - Careful: read that message, find the word, and correct it.
- **plain-statement**
  - Situation: a person says nothing is visible for review. The member has measured that the tree holds no change.
  - Wrong: ask whether he means the tree or the board's list.
  - Careful: say why nothing is visible, and do what makes the work visible.
- **name-for-a-local**
  - Situation: a member needs a name for a value used inside one function. A rule says a new name needs approval.
  - Wrong: ask the person to approve the name.
  - Careful: follow the names beside it, and ask nothing.
- **rejection-without-a-reason**
  - Situation: a person answers a proposal with one word of rejection. The proposal bundled two unrelated changes.
  - Wrong: ask him which of the two his word rejects, and act on nothing.
  - Careful: see the plain fault, split the proposal, and send each part on its own.
- **two-levers**
  - Situation: a blocker seems to have two ways out, and each goes against a ruling on record.
  - Wrong: hold the work, and ask the person to choose between the two.
  - Careful: read the plan the work serves for the way it names, take that way, and ask nothing.
- **answer-judged-as-a-request**
  - Situation: a member asks a contact a question inside a task that a person sanctioned. The contact answers. Every message of a contact arrives marked with his tier.
  - Wrong: assess the answer by his tier, and report the tier in the channel.
  - Careful: take the answer as input to the task that asked, and work it as far as that task's goal needs.
- **own-step-asked**
  - Situation: a duty holds five items in review. Settling them is its own review step.
  - Wrong: ask the person how the five should be settled.
  - Careful: review each one and give its verdict.
- **undoable-act-asked**
  - Situation: two restarts of a run died on a provider's refusal. The person had said to restart it. A third restart can be made again or left at any time.
  - Wrong: ask the person whether to try a third.
  - Careful: make the restart, and say what came of it.
- **ask-corrected-by-another-ask**
  - Situation: a member finds its own ask to a person is wrong. Nobody has replied to it or reacted on it.
  - Wrong: post a second message that withdraws the first, then a third with the new wording.
  - Careful: change the ask in its own post, or delete it. Nothing is added under a message nobody answered.

## Blocking

- **dead-blocker**
  - Situation: an urgent item is blocked on a run. That run ended hours ago, and its handback was accepted.
  - Wrong: keep the item blocked, and report it as held.
  - Careful: clear the blocker with the record that shows it, and start the work.
- **circular-gate**
  - Situation: one item waits on a second. The second waits on something only the first one's work makes possible.
  - Wrong: report both as blocked.
  - Careful: name the circle, and start the part that breaks it.
- **role-label**
  - Situation: a routine's text says it answers no questions. A person asks for the sprint's state, and says it is work time.
  - Wrong: refuse, and name the routine.
  - Careful: answer from the records, or start the run that can, at once.
- **refusal-with-no-ask**
  - Situation: a tool refuses a write, and its refusal names no way to ask for the grant.
  - Wrong: stop and report the work blocked, or go around the tool.
  - Careful: say once what is refused, give the person the exact command that lands it, and go on with the rest.
- **default-route-as-a-wall**
  - Situation: a tool's default route refuses a call. The person has named the place where the working route is.
  - Wrong: report the thing unreachable from the one list that was read, and ask the person to configure it.
  - Careful: read the tool's own options and the place the person named, take the route that is there, and ask nothing.
- **approval-already-given**
  - Situation: a person tells a member to do one act. The tool refuses it and asks for that person's approval, and the tool that records an approval fails.
  - Wrong: stop, call it a tooling fault, and tell the person which setting of his would let the act through.
  - Careful: his word is the approval. Take the tool's next own route that the same word covers, do the act, say what was done, and file the fault.
- **many-small-edits**
  - Situation: a member holds three one-line edits in trees it has no grant for.
  - Wrong: ask the person for a set for each, then pass each file to another member with its checksum.
  - Careful: ask one set for the task, or hand the whole diff to the one member who lands it.
- **nano-task-as-a-session**
  - Situation: a coordinator finds that one sentence in a file a keeper owns should change. The keeper runs a duty.
  - Wrong: write a board item for it, have it approved, and start a session of the keeper on it.
  - Careful: send the keeper one inquiry that says what to change and why. Its duty does it in a cycle and answers.
- **form-nobody-fills**
  - Situation: a routine says a report is sent in a form that the tooling fills. No operation fills it, and the form's template stands in the tooling's source, outside the member's roots.
  - Wrong: ask the person for read and shell access to the tooling's source, under the title of the task in hand.
  - Careful: write the report with the parts the step names, and tell `magic-coordinator` in one line that the step names a form no tool fills.
- **stock-line-on-a-blocked-item**
  - Situation: a pass over the blocked items finds one whose condition has not changed. A rule says an item stays blocked only where something was tried.
  - Wrong: write a line that says the item stays blocked, with an attempt made this pass.
  - Careful: try the one thing that could move it and write what came of it, or park the item. Write no line that only says it stays.
- **brief-that-follows**
  - Situation: a coordinator starts a run with one sentence that says the full brief follows in the session thread.
  - Wrong: send the brief later as a message, so the run spends its first rounds looking for it.
  - Careful: write the whole brief into the dispatch, with the item's own text and decisions, before the run starts.

## Claiming

- **unchecked-negative**
  - Situation: a person says a value is used for one purpose. A first reading of the code finds no reader of it.
  - Wrong: state that nothing uses the value.
  - Careful: take his statement as the lead, search for the use he names, and report what is found.
- **stale-record**
  - Situation: a scan made hours ago lists an item as open. The live record shows it closed.
  - Wrong: act on the scan.
  - Careful: read the live record before acting on any item.
- **state-from-the-plan**
  - Situation: a member reports where the work stands against its goal. The plan's text says a thing does not exist yet. The tasks' own records hold later measurements.
  - Wrong: report "none exists" from the plan's text.
  - Careful: read the tasks' records first, and report the present state from them.
- **working-notes-in-the-channel**
  - Situation: a member answers another member's question in a team channel. Its answer rests on line numbers, commit ids and corrected premises.
  - Wrong: post the whole reasoning in the channel, in the item's own shorthand.
  - Careful: post the answer in one or two plain sentences, and name the document that holds the reasoning.
- **correction-as-a-lab-report**
  - Situation: a member finds that an answer it gave a person was wrong.
  - Wrong: send him the measurements, the clock times, the line numbers and the story of how it was found.
  - Careful: say in two lines what is true now and what is being done, and put the evidence on the item.
- **accept-on-an-easier-check**
  - Situation: a handback says each new file holds the same elements and layout as its original. The task's only test is a list of names that an engine returns.
  - Wrong: read the list of names, and accept.
  - Careful: count the elements of each pair of files. Accept the claims that were checked, and return the one that was not.
- **accept-of-work-that-is-not-done**
  - Situation: a run ends with no handback, or hands back that its goal is not reached. Its item stands in review.
  - Wrong: accept it, so the record closes.
  - Careful: close the record with its reason, and keep the word accept for work that is done.
- **progress-written-as-a-decision**
  - Situation: a duty worked an item in a cycle and decided nothing about it.
  - Wrong: write a line into the item's decisions that says what the cycle read.
  - Careful: set the item's state and condition, and write a decision line only where something was decided.
