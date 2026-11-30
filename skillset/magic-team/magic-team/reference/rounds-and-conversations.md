---
maintainers: magic-coordinator, magic-librarian, magic-architect, human-owner
---
# Rounds and conversations: the round and the conversation

Read this when a routine holds rounds or a conversation.

## Contents

- The round
  - `run-a-round` — one iteration on one document
  - `stop-or-go` — after each round
  - Rules of the round
- Conversations
  - The modes
  - Chapters: switching modes
  - `run-the-conversation` — one conversation, round by round
  - `investigation-round` — one round in investigation mode

## The round

One round is one iteration on one running document toward its goal. A leg routine says what a round does in it. This section says how a round is run, checked and stopped. `magic-team.advance.routine` picks the routine that runs a document's next round.

### `run-a-round` — one iteration on one document

Steps:
1. **open-the-document**: read the document whole, and what arrived since its last round: messages, board changes, finished children. Steps:
   - it states in plain present tense its goal, why the work is done, scope, state, next step, decisions and open points. Write any missing part now. It is a produce: a reader with no context, perhaps a month later, continues from it alone.
   - it carries its goal and exit conditions, each able to pass or fail, and its bounds: the round limit or time box, and the walk-away point, where it ends open. Add any that is missing now.
   - a goal set or changed in this step is read back to the document's owner, and confirmed before the round goes on.
2. **take-the-step**: work the round. Steps:
   - pick the open part nearest to closing. Take one small step on it: a question, a check, a draft, a child document. First state what result would show it wrong.
   - regenerate the body in place from the last version and what the round collected. Never contradict a settled part.
   - check the round against the goal: what moved, closed and stays open. Add one line for the round to the log.
   - compact a part that meets its exit condition into one present-tense statement. It stays in place until handed on.
   - a part too big for one round becomes a child document, `spawned-by` this one. Record it in `blocked-by`, work the other parts meanwhile, and fold in the child's result when it ends.

### `stop-or-go` — after each round

Decide one:
- every exit condition holds: offer the document at its gate, with the result, its evidence and the next iterations it proposes. A rejection returns it to **run-a-round**, the reason added to its open parts.
- two rounds in a row move nothing toward the goal, or the bound is reached: escalate with the document as it stands. Never extend the bound on your own say.
- the walk-away point is reached: end the document open, and record why.
- the goal itself proves wrong: read back a new goal, confirmed before the next round.
- otherwise: the document stays open for its next round.

### Rules of the round

- **One round per pass.** The next round is the next pass's.
- **One writer.** The owner advances a document, under its per-item lock. `magic-coordinator` advances only a document with no live holder and no owning duty.
- **The document is the record.** Its body states the current state, next step and open points, so the next round needs nothing outside it. History lives only in its log. An approval is recorded only in the approver's own words, with who and when.
- **Open while anything is open**, even when other parts are settled and handed on.
- **A child gets a bounded piece**, with its own goal, never "keep working the parent".

## Conversations

One engine for every multi-round exchange with another party. Its modes are states of one conversation. Interview, discuss and brainstorm are the modes today. More may be added as table rows.

The routines `magic-team.interview.routine`, `magic-team.discuss.routine` and `magic-team.brainstorm.routine` are entry points. Each sets the main mode and carries its own frontmatter, access included. Its Steps say what one round does in the main mode, and it names any override of this section, such as next-question mode only.

The conversation's document is the `interview-*` item for an interview, else the item the conversation serves. Only that document records the current mode.

### The modes

| Mode | Authority | Goal | Exit |
|---|---|---|---|
| interview | the other party holds the answer. The team collects, never decides for it | the party's intent, in its own terms | nothing open: every settled piece approved, dispatched and compacted out |
| discuss | the group decides together. What binds climbs by "The ladder: one rung at a time" | one decision, by the end | converged and recorded, or the no-quorum document sent up |
| brainstorm | all participants equal. Nobody decides | ideas to investigate and rank | the topic is covered and promising ideas handed on. No winner is a valid end |
| investigation | the sources hold the facts, the party the intent. The team decides neither | a first draft from the sources, with its assumptions and gaps listed | every named source read, each gap marked a fact for the sources or a question for the party |

Every mode may use `WebSearch` and `WebFetch`, granted by each entry routine. Brainstorm uses them: prior art and examples widen the ideas.

Which task opens in `investigation` mode is stated in `magic-team.armed.md`'s "Conversations".

### Chapters: switching modes

A switch opens a chapter: a short conversation in another mode, inside the main one. It ends by handing back, and the main conversation resumes in its own mode. Only the main conversation works on its tracking document's goal and judges its own exit.

| From | When | To | Until | Hands back |
|---|---|---|---|---|
| discuss | a fact or intent the decision needs is unclear | interview | its readback is confirmed | the fact, recorded as settled |
| discuss | the options run out, or none is good | brainstorm | new options are listed and lightly assessed | the new options, added to those weighed |
| interview | the party asks the team to choose, or two of its wishes conflict | discuss | the choice is made or sent up | the decision, recorded as settled |
| interview | the party asks for ideas | brainstorm | ideas are listed and lightly assessed | the ideas, for the party to pick from |
| brainstorm | one idea steers toward a decision | discuss | the decision is made or sent up | the decision and the ideas set aside |
| brainstorm | an idea depends on what the party wants | interview | a readback of the intent is confirmed | the intent, as a constraint on the ideas |
| investigation | the draft is written, its gaps listed | interview | the party has answered every gap only it holds | the answered gaps, recorded as settled |
| interview | the party names a source, or asks for a draft before more questions | investigation | the draft is written, its gaps listed | the draft, and the gaps as the question queue |
| discuss | a needed fact is not in hand, and a source would settle it | investigation | the draft is written, its gaps listed | the fact, with its source |

- A switch the table does not name is proposed to the conversation and confirmed first.
- A chapter may open its own chapter. Each hands back to the one it came from.

### `run-the-conversation` — one conversation, round by round

Steps:
1. **open-the-document**: open the conversation's one document and one transcript, kept through every chapter. Keep the open topics as a queue on the document. Steps:
   - a topic is one unit of work, from one question to a long multi-round rework, with a priority.
   - a question is the one single-topic ask put to the party now: the topic, or one open piece of it. Options for one decision may go together. Distinct asks never do.
2. **take-a-round**: each round, in the current mode. Steps:
   - re-read the document and anything new in the thread.
   - re-sort the queue: quick-to-close and urgent topics first. Present a topic as a short, clear gist, never a bare label.
   - ask one question, in the routine's presentation mode. Next-question mode shows only the next question. Topics-to-choose mode shows the sorted queue for the party to pick by number.
   - in `investigation` mode the round is `investigation-round`. No question is put until its step 4 is written.
   - **gap-surfacing** holds in every round (`magic-team.armed.md`'s "Conversations").
   - **topic-surfacing**: never silently absorb or drop a topic outside the current scope. Ask the session's own parent whether to extend the scope or file it as its own item, per "The ladder: one rung at a time".
   - work on what was negotiated happens at the next step, in the current context.
3. **check-for-a-chapter**: after each round, check the current mode's rows in "Chapters: switching modes". Steps:
   - a row's condition holds: announce the chapter, its mode and what it will hand back. Log the round, the modes and the reason in the document, which now names the chapter's mode as current.
   - the chapter's mode governs authority from the next round on. Nothing is settled under an authority the mode does not hold.
   - when the hand-back is complete, record it as settled, announce the return to the main mode, and log it.
4. **close-a-topic**: a topic stays current across rounds until resolved. Applied output alone does not close it. Steps:
   - a partly settled topic records its settled parts, and is restated as the remaining gaps.
   - when a question closes, reassess its topic for gaps and state them or "none". Ask whether to keep it open, close it, or switch to another queued topic.
5. **check-restart**: after inactivity or interruption, resume in the mode the log last names, per **dormancy-nudge-once-then-escalate**, measured from the party's last activity. The conversation ends in exactly one state: `running`, `finished` or `blocked`.
6. **checkpoint**: where `magic-team.armed.md`'s "Interview-alike checkpoint mode" is required, every step is read back and approved before it runs, in every mode.

Rules:
- A chapter keeps the session's routine, and so its access. Ask for more with `RequestPermission`.
- One conversation, one document, one transcript, through every chapter.
- The main mode's exit ends the conversation. A chapter ends by handing back, never by ending the conversation.
- Keep every exchange as a `transcript-*` with `--append-transcript --transcript-name`. A note line goes to the session transcript with `SessionTranscriptAppend`.

### `investigation-round` — one round in investigation mode

Steps:
1. **name-the-sources**: list every source the task names, and what each implies: its name variants, linked repositories and served site. Steps:
   - a source the task leaves unnamed is found by its other names and the systems that touch it. Record it as found, with what it gave. It is never owed.
   - the task's own words are never the only search term. The source may use a different name from the team's.
2. **read-every-source**: read each named source, and record what it gave and what it did not. Steps:
   - a source that will not open is reported unreachable, with its reason, never empty.
   - repeat a search with no hits using the name variants. Read the site or repository itself before calling the result empty.
   - an outside fact follows `magic-team.research.routine`'s steps. A reading of the thing itself follows `magic-team.investigate.routine`'s.
3. **write-the-draft**: write the first draft from what the sources show. Each claim carries its source. An inference says it is one.
4. **list-the-gaps**: list every assumption the draft rests on and every gap it leaves. Mark each a fact a source could settle, or an intent only the party holds.
5. **close-the-round**: end with the draft and gaps written. A gap a source could settle returns to step 2 and is never asked. Where the mode runs as a chapter, the chapters table hands back to `interview`, whose queue is the party's gaps.

Rules:
- Never send an ask the task text already answers. Re-read the task and the draft before each question.
- The first round asks nothing until step 4 is written.
- The sources, draft and gaps go in their own document: the conversation's document where there is one, else a `note-*` in the running member's own inbox.
- Escalate a source that will not open for access. Never turn it into a question for the party.
- The round obeys the bounds of "The round": the round limit or time box, and the walk-away point. List a named source still unread at the walk-away point as unread, with what it would settle.
