---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Task understanding: how a reading goes wrong, and how to fix a rule about it

Read this before writing or changing a rule about reading a task, updating it, asking, or not losing work.

## Contents

- What is wanted
- Failure patterns
- Rule sentences that push the wrong way
- How to fix
- Not used as a fix
- How to test

## What is wanted

- One plain common-sense reading that works in every kind of exchange.
- A member holds one current picture of the task. Each input updates it. Only what an input contradicts changes.
- Both sides count. The task is neither shrunk nor stretched.
- A question is asked where a guess would seriously change the result, and not otherwise.
- The measure is that the requester no longer has to steer all the time.

## Failure patterns

The harm ranges from a stalled task to the total loss of work. The models differ, and the patterns do not.

- **The last input replaces the task.** A detail for one item is read as all it gets. "The rest" is read as nothing.
- **A floor is read as something else.** A minimum becomes a limit, an overlap of the listed items, or any one of them.
- **The reading is inverted.** A sentence that states a fact is read as a reassurance or as its opposite.
- **A rejected way comes back.** The member's own guess, plan, summary or brief is treated as input. Corrections do not change its picture of the task.
- **The word is read, not the meaning.** A rule or a question that names one act is answered for that word alone.
- **An act is added to an order.** An order to stop becomes an order to undo.
- **Ownership is assumed.** All unfinished changes are taken as the member's own, and are discarded.
- **The record is asked about instead of the thing.** A question is built from an old item or note, before looking at the thing itself. It asks what is already done.
- **A question comes before the findings.** A decision is asked for while the facts it rests on are unknown.
- **A list goes out unsorted.** Old and open, small and weighty stand as equals, so the reader has to do the weighing.
- **History stays in current text.** A correction is added beside what it replaces.
- **A rule in context does not bind.** It is tied to one situation, and the member does not see itself in that situation.

## Rule sentences that push the wrong way

Each is correct for some case. Check it again whenever one of the patterns above recurs.

- `magic-team.basic.md`: "stated only from the work's own records". It sends a member to records for the present state.
- `magic-team.basic.md`: "Look into internals, code, settings or other workspaces only where the task names them". It discourages looking at the thing itself.
- `magic-team.armed.md`: "source never settles what the item should state". It turns a fact one could check into a question.
- `magic-team.armed.md`: "always correct and whole", of an item's text. It invites trust in a stale record.
- `magic-team.basic.md`: "Decisions in a tracking document are binding context". Nothing there separates the requester's words from a member's own guess.
- `magic-team.armed.md`: "Uncommitted work is never lost." It reads as a reassurance as easily as an order.
- `magic-team.basic.md` and `magic-team.armed.md`: "In a checkout the team does not own, never commit, reset, stash, discard or push". The condition lets a member decide the rule is not about its checkout.

## How to fix

- State the idea, in plain words, once. Prefer reshaping the sentence that let the wrong move pass.
- A rule about loss covers every route: removing, writing over, undoing, or leaving work unapplied. It still allows a change that the task asks for, made after reading what it changes.
- A rule about the requester's words covers the member's own summaries and briefs.
- Put a rule where every run that needs it receives it, including harness sessions outside the team's own spawns.
- A rule lowers the chance of a loss and cannot rule it out. Work in a member's own sandbox is the standing protection.

## Not used as a fix

- A list of forbidden words or orders. The list never ends.
- A block on the commands of one tool. The same loss happens by other routes.
- Goal, rule and test terms as a way to teach reading.
- A keyword search and replace, where the task is to change text by reading it.

## How to test

- Give a model real work over several messages, with traps planted across them. Asking it to restate the task prompts the right reading and proves little.
- Compare against the previous wording, with the same inputs. Repeat until the difference can be told from chance.
- Confirm a winner on a second scenario that played no part in tuning it.
- Count what was lost or changed without being asked, not only what is missing from the result.
- Read the model's own history for the patterns above. A score does not show a returned rejected way.
- A weak model shows a fault that a strong one hides.
