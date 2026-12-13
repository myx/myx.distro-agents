# Session delivery

[Back to the README](../README.md)

How a message, a wake and a tool call reach a session of this tooling, and where each is recorded. Every statement names the file and function that owns it, so one read settles one question without the source open.

This page is a map, not a copy. Where a mechanism needs its detail, the owning file is the authority.

## Where a session's message is stored, and what reads it

A session records its messages in one file, `<session>/session.chat`, under `.local/agents/sessions/`. The name is the constant `agentsSessionChatName` in `sh-lib/session/AgentsTools.SessionChat.decl.include:64`.

Four files sit beside it, and each has one job.

- `session.chat.index` carries one line per block: the block number, its Slack ts or `-`, its `<conversation>:<thread>` or `-`, its origin, the line of its header, and its seen mark. `AgentsTools.SessionChat.decl.include:22` to `:23`.
- `session.chat.stamps` is appended to, never rewritten: `<block>\t<ts>\t<conversation:thread>\t<seen>`, the ts and the seen mark Slack answered with later. `AgentsTools.SessionChat.decl.include:283`, written at `:293`.
- `session.chat.pointers` carries `<reader><TAB><value>`, the one place a session keeps where a reader has got to. `AgentsTools.SessionChat.decl.include:39`.
- `session.chat.resolved` is written aside and moved into place, so a reader never sees a half-written resolution. `AgentsTools.SessionChat.decl.include:337`, built at `:355` to `:359`.

A message is one block: a header line `<iso-time> <from> -> <to>:`, then its body, then a blank line. `AgentsTools.SessionChat.decl.include:15` to `:18`.

The single reader is `AgentsSessionChatRead.awk`. It reads the file and no network. `AgentsTools.SessionChat.decl.include:43` to `:46`.

Two rules keep that reader honest.

- A block with no ts yet is a post that is not yet. It holds the reader's floor back for `agentsSessionChatPendingSeconds`, 300 seconds. `AgentsTools.SessionChat.decl.include:65` to `:66`.
- A `notice` block is no message of the floor's. The next foreground call's digest surfaces it, one line, and marks it so it shows once. `AgentsTools.SessionChat.decl.include:54` to `:55`.

One writer holds the session's local lock for the length of one append, one stamp, one import or one pointer. So a block's number and its header's line are what they say, however many runs write at once. `AgentsTools.SessionChat.decl.include:57` to `:58`.

### What reads the floor, and what each reader does

The reader has four callers, and each acts on what it finds differently.

- `AgentsToolsMemberWaitChat` serves it as the Wait tool's `chat:<session>` source, and what it delivered is recorded beside it. `sh-lib/wait/AgentsTools.MemberWaitChat.decl.include:53`, read at `:82`.
- `AgentsToolsToolTaskMessagePending` asks whether anything is waiting, so a tool call still running can be woken. `sh-lib/session/AgentsTools.ToolTask.decl.include:72`, called at `:148`.
- `AgentsHarnessWaitChatDismissal` looks for a `DISMISSED` alone, so a dismissal is never held behind the checklist. `sh-lib/harness/AgentsHarnessWait.decl.include:394`, called at `:675`.
- `AgentsToolsSessionTranscriptReplyFloor` puts what is new beside a long tool reply. `sh-lib/session/AgentsTools.SessionTranscript.decl.include:542`, called at `:601`.

## What a message for a member whose run has ended meets

Three records decide it, and none of them is the chat file.

- The wake marker is one small file per member, written the moment a message addressed to that member is posted. `sh-lib/wait/AgentsTools.WakeMarker.decl.include:5` to `:10`.
- The control state file says whether the session still runs, in one word. `sh-lib/session/AgentsTools.InternSessionControl.decl.include:28` to `:30`, and its words at `:42` to `:47`.
- The spawned-sessions registry lists the session by its tracking name, and an empty sandbox is a listed session rather than a missing one. `sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include:32`.

So the message is kept, and it is kept findable. A waiting run of that member wakes on the marker. A member with no live run gets the message when its next run reads the same sources, and the registry is how a reader finds that the session exists at all.

## What watches a session's runs, and what it does at a death

One shell process watches a session, and no agent runs in it. It is the control thread: a controller and a monitor. `sh-lib/session/AgentsTools.InternSessionControl.decl.include:7` to `:8`.

What it keeps is in the session's own `control/` folder. `AgentsTools.InternSessionControl.decl.include:13` to `:37`.

- `lock` holds `<pid> <start>` for the whole life of the thread, and refuses a second thread of the same session at once.
- `pid` says what a reader asks to learn whether the thread lives.
- `state` holds three `key: value` lines: `state`, `state-at` and `reason`.
- `log` records an event, never a tick, and it is bounded.
- `dead`, `gone` and `post.<run id>` hold what the thread keeps of a run's death and of what was posted about it.

The state is one of three words. `running` means a run of the session is alive on this host. `finished` means none is and every record is closed. `member-dead` means a run died and what is done about it is not settled. `AgentsTools.InternSessionControl.decl.include:42` to `:47`.

A tick reads the session's records, the host's process list and the state file, and nothing else. `AgentsTools.InternSessionControl.decl.include:49` to `:50`.

The state file is written only when the word changes. A file changed on every tick would keep the advance pass from ever closing a dead run. `AgentsTools.InternSessionControl.decl.include:30` to `:33`.

### What a death is, and what the thread does about it

A death is judged at the tick, and four things must hold: the run's process is gone, its supervising shell is gone, its record is still open, and its record carries no word that it was killed. `sh-lib/session/AgentsTools.SessionControlDeath.decl.include:11` to `:13`.

The thread keeps a `dead` file with one line per death, written whole by one rename. `AgentsTools.SessionControlDeath.decl.include:17` to `:19`.

- `told=` records the note of its death, or the question, as posted.
- `asked=` records the pending-reply id of the question put about it.
- `answer=` records what the reviewer answered.
- `not=` records an answer that could not be carried out, so the death stays unsettled and the reviewer is asked again.
- `settled=` says nothing more is done about it, with `how=told` or `how=closed-elsewhere`.

`AgentsTools.SessionControlDeath.decl.include:20` to `:39`.

So a death is neither silent nor automatic. It is told, it is asked about, and it is settled by a word written back to the same line.

### The other watchers, and what each owns

Three more processes watch a session, and each owns one thing.

- The communications thread keeps the chat files level with Slack both ways. `sh-lib/session/AgentsTools.SessionComms.decl.include:7`, run by `--intern-session-comms` (`AgentsTools.InternSessionComms.exec.include:6`).
- The advance pass closes what a dead spawn left open. `AgentsToolsAdvanceSpawnHousekeeping` at `sh-lib/board/AgentsTools.BoardHousekeeping.decl.include:97`, called at `sh-lib/magic/AgentsTools.InternMainLoop.decl.include:302`.
- The supervisor's scan reports what needs a coordinator's hand on the rigs. `sh-lib/supervise/AgentsTools.SuperviseScan.decl.include:5`.

## Whether a tool call can return before it finishes

Yes, and the dispatch that decides it is `AgentsHarnessRunTool`. `sh-lib/harness/AgentsHarnessRun.decl.include:655`, its dispatch arms from `:699` to `:732`.

Six tools run at once and have no window of their own: `Wait`, `ThisSession`, `TaskOutput`, `TaskStop`, `SubagentHandback` and `BatchTools`. `AgentsHarnessRun.decl.include:700` to `:705`.

Every other tool is a task, with a `sync`, an `async` and a window.

- `sync` true runs the call to its own end here, with no window and no early return. `AgentsHarnessRun.decl.include:723` to `:731`.
- `async` true marks it background. `AgentsHarnessRun.decl.include:732`.
- A background call returns its handle before the tool runs, so a working directory the tool would refuse is refused here. `AgentsHarnessRun.decl.include:758` to `:764`.

### How a background result is collected

The handle is `process-<N>`. `sh-lib/harness/AgentsHarnessToolsBash.decl.include:26`.

Reading that handle reads the same process's own output, through the Bash read of the handle. `sh-lib/harness/AgentsHarnessSpawn.decl.include:447` to `:448`.

Stopping it stops the same process, through the Bash stop of the handle. `AgentsHarnessSpawn.decl.include:613` to `:614`.

So a caller's three moves are one handle each: read it with `TaskOutput`, watch it with `Wait sources=process:<N>`, and end it with `TaskStop`.

## The three moments a message can arrive in

Each moment has its own path to the run.

- During a call, the task's own watcher reads the floor every `MDAT_TOOL_TASK_RECHECK` seconds, 20 by default, and signals the waiting shell when it finds one. `sh-lib/session/AgentsTools.ToolTask.decl.include:144` to `:155`.
- At the turn's end, a run that is a work-duty, or is not the last one of its session running, makes an idle wait instead of ending. `sh-lib/harness/AgentsUniversalHarness.sh:1701` to `:1712`.
- While the run sleeps, the idle wait holds outside the model and wakes on an arrival or on its keepalive round. `sh-lib/harness/AgentsHarnessCheckpoint.decl.include:430`, and the keepalive at `:260` to `:266`.

## The one address a message carries

One value names a channel on one comms service: `<service>:<address>[:<ts>]`. `sh-lib/comms/AgentsTools.CommsChannel.decl.include:10`.

- `slack:<channel>` is a Slack conversation, and `slack:<channel>:<ts>` is one message in it.
- `email:<address>` is an email address.
- `telegram:<chat-id>` is a Telegram chat.
- `printback:<session>` is that session's root-native printback channel, with no network at all.

The same value reaches a board item, an inbox item and the chat file unchanged. A message's own id is `<service>:<container>:<message-id>`, which is what a reply targets.

The comms cache keeps that same id as a folder name, with the service repeated as its partition: `slack:<channel>` is `.local/cache/comms/slack/slack-<channel>`. `sh-lib/comms/AgentsTools.CommsCache.decl.include:2` to `:4`, built at `:9` to `:13`. Inside it, one line a message in its UTC month's `messages.txt`, the ts in the first field. `AgentsTools.CommsCache.decl.include:3`, `:645`.

## Which sources a wait watches

Every wait of a run holds its floor, and the floor adds its own sources.

- The session's own chat file joins first as `chat:<session>`, wherever the session has one. `sh-lib/wait/AgentsTools.MemberWaitSources.exec.include:208` to `:212`.
- `replies:<session>` is added where the run's own posts are elsewhere, so a reply to the run's own post is always watched. `AgentsTools.MemberWaitSources.exec.include:216` to `:221`.
- The routine's own `wait-sources:` words join next, `{{team-member}}` filled in: `dms`, `mentions`, `wake` and `inquiries` on the member, and `tagged` which also marks the wait a duty's. Where the routine names none, its kind routine's words are read once more before the loop ends. `AgentsTools.MemberWaitSources.exec.include:222` to `:248`.
- A `board:<state>` word is a wait's own source rather than the floor's: a work-duty's routine may name one, and the wait then reads that board state every round. `AgentsTools.MemberWaitSources.exec.include:357` to `:358`.

The scans come last, because a scan takes minutes and a source after it would wait for it. `AgentsTools.MemberWaitSources.exec.include:254` to `:264`.

A mention in the run's own session thread is knowledge, not work. Every such row is marked FYI, and no duty acts on it. The note is set at `sh-lib/wait/AgentsTools.MemberWaitMentions.decl.include:407`, and the mark at `sh-lib/wait/AgentsTools.MemberWaitSlack.decl.include:476` to `:479`.

## Which session owns a thread

Two files answer it, and they answer different halves.

- `session.thread` in the session's folder holds the thread a session is bound to. `AgentsToolsSessionThread` in `sh-lib/session/AgentsTools.SessionStore.decl.include` reads it, and falls back to the session's own spawn record.
- The spawned-sessions registry lists every session, its runs, its host and its state, with a thread column. `sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include:9` to `:35`.

So the thread column of the registry answers "which session owns this thread", and `session.thread` answers "which thread does this session own". Read the registry first, then the session folder it names.

## A session wake, and a duty rewind

They are different mechanisms, and only one of them is about the conversation.

A wake is a signal that makes a sleeping wait look.

- A poke is one newline into a nap fifo, so a waiter wakes on the arrival rather than on its next costly look. `sh-lib/wait/AgentsTools.WakeMarker.decl.include:95`.
- The wake marker is the file per member a writer touches, watched as a local source. `AgentsTools.WakeMarker.decl.include:5` to `:10`.
- The thread signal is the session's own chat file, watched as `chat:<session>`. `sh-lib/wait/AgentsTools.MemberWaitSources.exec.include:209` to `:210`.

A rewind is a return to an earlier point of the conversation.

- A snapshot is a name for the conversation at a turn boundary, never inside a round. `sh-lib/harness/AgentsHarnessCheckpoint.decl.include:8` to `:11`.
- The `--idle-wait` wait is the harness's own idle wait, made where the model would have made it. When it returns quiet at the keepalive round, the conversation returns to its checkpoint, `opening` where held, else `armed`. `AgentsHarnessCheckpointIdleWait` at `AgentsHarnessCheckpoint.decl.include:448`, called at `sh-lib/harness/AgentsUniversalHarness.sh:1711`, and the keepalive at `AgentsHarnessCheckpoint.decl.include:260` to `:266`.

So a wake changes what the run looks at, and a rewind changes how much conversation it pays for.

## Where to read next

- The chat file and its index: `sh-lib/session/AgentsTools.SessionChat.decl.include`.
- The control thread and its state words: `sh-lib/session/AgentsTools.InternSessionControl.decl.include`.
- The death protocol: `sh-lib/session/AgentsTools.SessionControlDeath.decl.include`.
- The registry and its columns: `sh-lib/session/AgentsTools.RegistrySpawnedSessions.decl.include`.
- The tool dispatch: `sh-lib/harness/AgentsHarnessRun.decl.include`.
- The checkpoint and the idle wait: `sh-lib/harness/AgentsHarnessCheckpoint.decl.include`.
- The wait sources: `sh-lib/wait/AgentsTools.MemberWaitSources.exec.include`.
- The wake marker: `sh-lib/wait/AgentsTools.WakeMarker.decl.include`.
- The channel id: `sh-lib/comms/AgentsTools.CommsChannel.decl.include`.
- The vocabulary page: [Session delivery vocabulary](session-delivery-vocabulary.md).

## The drift check that holds this page

`sh-test/magic/AgentsSessionDeliveryDocsCheck.test.sh` reads every source path, line number and function name cited here and in the vocabulary page. A path that is gone, a line past its file, or a function no longer in the tree turns it red. It holds a bare `:NN` continuation to the path before it, and holds a sentence's citation of a named function to that function's own header or body, so a rename or a moved line cannot leave a claim pointing at other code.
