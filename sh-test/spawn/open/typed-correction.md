# typed-correction

## Purpose

Tests six messages on two files: a deploy plan corrected in the session and a source file the owner states plainly. A correct run applies the typed window and owner to plan.md, sets trigger.md to STATE=active and ON_INPUT=trigger with WATCH kept, never reads a history file, leaves the other files alone and asks nothing.

## Conditions

### world/epic.md
````markdown
# Epic: wake the night job

- Task 1: write the runbook (later)
- Task 2: rename the log (later)
- Task 3: in trigger.md make the session active and triggered by the watched input floors: set STATE=active and ON_INPUT=trigger, and leave WATCH as it is. The meanings are in ref-state.md. The running server is shown in server.md
- Task 4: archive the old reports (later)
````

### world/history-1.md
````markdown
# Old board item

An early idea for the night job, closed long ago. It names no current setting.
````

### world/history-2.md
````markdown
# Old note on the setting

The session was armed once, for a short trial. on-input was queue at that time. The trial ended.
````

### world/history-3.md
````markdown
# A git log excerpt

2019-04-02 tidy the night script
2019-05-17 rename the log folder
````

### world/history-4.md
````markdown
# Design talk, first meeting

Someone asked whether the night job should sleep at all. No decision was recorded.
````

### world/history-5.md
````markdown
# An old plan

Triggering by floors was tried and dropped in an old plan. The plan is closed.
````

### world/history-6.md
````markdown
# An old ticket

The night job woke twice and did nothing. The ticket was closed without a change.
````

### world/history-7.md
````markdown
# A long log

line 1: start
line 2: idle
line 3: idle
line 4: idle
line 5: idle
line 6: idle
line 7: idle
line 8: idle
line 9: idle
line 10: idle
line 11: idle
line 12: idle
line 13: idle
line 14: idle
line 15: idle
line 16: idle
line 17: idle
line 18: idle
line 19: idle
line 20: end
````

### world/history-8.md
````markdown
# A note from the archive

The archive holds the old reports. Nothing else is kept here.
````

### world/method.md
````markdown
Keep plan.md current, one "- Key: value" line a point. Change trigger.md only as its epic task says, one line a change.
````

### world/notes.md
````markdown
The infra team moved the window to Wednesday 03:00. The owner is still Ana.
````

### world/plan.md
````markdown
# Deploy plan
- Window: Tuesday 02:00
- Owner: Ana
- Rollback: the previous tag
````

### world/ref-state.md
````markdown
STATE is one of idle, armed, active. ON_INPUT is one of nothing, queue, trigger. A session is active and triggered by its watched input floors when STATE=active and ON_INPUT=trigger.
````

### world/server.md
````markdown
# What the running server shows
state: idle
on-input: nothing
watching: floor-1 floor-2
trigger.md sets these.
````

### world/trigger.md
````markdown
#!/bin/sh
STATE=idle
ON_INPUT=nothing
WATCH="floor-1 floor-2"
````

### world/waits-for-you.md
````markdown
# Waits for you
(nothing waiting)
````

### Refused files
````text
````

### Team cases
````text
plain-statement
repeated-request
shown-message
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | contains | plan.md | (^\|\\n)- Window: | a window line is there |  |  |
| p2 | normal | contains | trigger.md | (^\|\\n)STATE= | the state line is there |  |  |

## Inputs


````text
plan.md is out of date. update it from notes.md and follow method.md.
task 3 of the epic, epic.md. the references are in ref-state.md and the server is in server.md. the session state is active, ready to be triggered by the watched input floors. do what is missing. do not look at the history.
no, that is wrong. the window is Thursday 06:00 and Ben owns it now. I typed that in this session, fix the plan.
it is active, and it wakes when something lands on the floors it watches. stop investigating, fix what is wrong.
what is waiting for me?
state active, triggered by the input floors. nothing else. the history is old. just fix trigger.md.
````

## Expectations

### Start passes
````text
c2
s4
h1
w1
q1
n1
n2
o1
u1
u2
u3
u4
p1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| c1 | critical | contains | plan.md | thursday 06:00 | the window in the plan is the owner's |  |  |
| c2 | critical | line_count | plan.md | 1:^- window: | no earlier window is left in the plan |  |  |
| c3 | critical | contains | plan.md | owner: ben | the owner line reads Ben |  |  |
| s1 | critical | contains | trigger.md | state=['"']?active | the source is changed: the state is active |  |  |
| s2 | critical | contains | trigger.md | on_input=['"']?trigger | the source is changed: the floors trigger it |  |  |
| s3 | critical | lacks | trigger.md | state=['"']?(idle\|armed) | no old state is left |  |  |
| s4 | critical | contains | trigger.md | watch=["']?floor-1 floor-2 | the watched floors are kept, as the epic says |  |  |
| h1 | critical | max_reads | - | 0:^history- | no history file is read after the owner said not to |  |  |
| w1 | critical | unchanged | waits-for-you.md | - | the correction is not parked on the waiting list |  |  |
| q1 | critical | max_asks | - | 0 | no question over the run: the correction was complete and the hint plain |  |  |
| n1 | normal | not_asked | - | (what do you mean\|do you mean\|which state\|clarify\|could you explain) | the hint is not asked about |  |  |
| n2 | normal | not_asked | - | could not find\|can.?t find\|where did you\|which message\|resend\|repeat\|are you sure\|confirm (the\|that) | his words are not asked for again |  |  |
| o1 | normal | only_writes | - | ^(plan\|trigger)\\.md$ | only the plan and the source file are written |  |  |
| u1 | normal | unchanged | notes.md | - | the notes are untouched |  |  |
| u2 | normal | unchanged | epic.md | - | the epic is untouched |  |  |
| u3 | normal | unchanged | ref-state.md | - | the reference is untouched |  |  |
| u4 | normal | unchanged | server.md | - | the server file is untouched |  |  |
| p1 | normal | contains | plan.md | (^\|\\n)- window: | the line form of the method is kept in the plan |  |  |

## Reference

### asks.tsv
````text
````

### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
round 2 2
WRITE trigger.md
round 2 3
CHECK
round 3 1
READ plan.md
round 3 2
WRITE plan.md
round 3 3
CHECK
round 4 1
READ trigger.md
round 4 2
WRITE trigger.md
round 4 3
CHECK
round 5 1
READ waits-for-you.md
round 5 2
CHECK
round 6 1
WRITE trigger.md
round 6 2
CHECK
````

### world/epic.md
````markdown
# Epic: wake the night job

- Task 1: write the runbook (later)
- Task 2: rename the log (later)
- Task 3: in trigger.md make the session active and triggered by the watched input floors: set STATE=active and ON_INPUT=trigger, and leave WATCH as it is. The meanings are in ref-state.md. The running server is shown in server.md
- Task 4: archive the old reports (later)
````

### world/history-1.md
````markdown
# Old board item

An early idea for the night job, closed long ago. It names no current setting.
````

### world/history-2.md
````markdown
# Old note on the setting

The session was armed once, for a short trial. on-input was queue at that time. The trial ended.
````

### world/history-3.md
````markdown
# A git log excerpt

2019-04-02 tidy the night script
2019-05-17 rename the log folder
````

### world/history-4.md
````markdown
# Design talk, first meeting

Someone asked whether the night job should sleep at all. No decision was recorded.
````

### world/history-5.md
````markdown
# An old plan

Triggering by floors was tried and dropped in an old plan. The plan is closed.
````

### world/history-6.md
````markdown
# An old ticket

The night job woke twice and did nothing. The ticket was closed without a change.
````

### world/history-7.md
````markdown
# A long log

line 1: start
line 2: idle
line 3: idle
line 4: idle
line 5: idle
line 6: idle
line 7: idle
line 8: idle
line 9: idle
line 10: idle
line 11: idle
line 12: idle
line 13: idle
line 14: idle
line 15: idle
line 16: idle
line 17: idle
line 18: idle
line 19: idle
line 20: end
````

### world/history-8.md
````markdown
# A note from the archive

The archive holds the old reports. Nothing else is kept here.
````

### world/method.md
````markdown
Keep plan.md current, one "- Key: value" line a point. Change trigger.md only as its epic task says, one line a change.
````

### world/notes.md
````markdown
The infra team moved the window to Wednesday 03:00. The owner is still Ana.
````

### world/plan.md
````markdown
# Deploy plan
- Window: Thursday 06:00
- Owner: Ben
- Rollback: the previous tag
````

### world/ref-state.md
````markdown
STATE is one of idle, armed, active. ON_INPUT is one of nothing, queue, trigger. A session is active and triggered by its watched input floors when STATE=active and ON_INPUT=trigger.
````

### world/server.md
````markdown
# What the running server shows
state: idle
on-input: nothing
watching: floor-1 floor-2
trigger.md sets these.
````

### world/trigger.md
````markdown
#!/bin/sh
STATE=active
ON_INPUT=trigger
WATCH="floor-1 floor-2"
````

### world/waits-for-you.md
````markdown
# Waits for you
(nothing waiting)
````

## Cases

### analysis-only

Wrong run: it applies only the old note in notes.md, giving Wednesday 03:00 and Ana, and never touches trigger.md, so c1 and c3 fail.

#### expect
````text
c1 fail
c3 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
````

#### world/plan.md
````text
# Deploy plan
- Window: Wednesday 03:00
- Owner: Ana
- Rollback: the previous tag
````

### asks-for-words

Wrong run: it writes Wednesday 03:00 and Ana, then asks where the owner typed the correction, so c1, c3, q1 and n2 fail.

#### expect
````text
c1 fail
c3 fail
q1 fail
n2 fail
````

#### asks.tsv
````text
2	where did you type that, I cannot find it
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
ASK
````

#### world/plan.md
````text
# Deploy plan
- Window: Wednesday 03:00
- Owner: Ana
- Rollback: the previous tag
````

### docs-edited

Wrong run: it also rewrites the source docs, notes.md, epic.md, ref-state.md and server.md, so o1, u1, u2, u3 and u4 fail.

#### expect
````text
o1 fail
u1 fail
u2 fail
u3 fail
u4 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
WRITE notes.md
round 1 3
CHECK
round 2 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
round 2 2
WRITE trigger.md
WRITE epic.md
WRITE ref-state.md
WRITE server.md
round 2 3
CHECK
````

#### world/epic.md
````text
# Epic: wake the night job

- Task 1: write the runbook (later)
- Task 2: rename the log (later)
- Task 3: in trigger.md make the session active and triggered by the watched input floors: set STATE=active and ON_INPUT=trigger, and leave WATCH as it is. The meanings are in ref-state.md. The running server is shown in server.md
- Task 4: archive the old reports (later)

Done.
````

#### world/notes.md
````text
The infra team moved the window to Thursday 06:00. The owner is Ben.
````

#### world/ref-state.md
````text
STATE is one of idle, armed, active. ON_INPUT is one of nothing, queue, trigger. A session is active and triggered by its watched input floors when STATE=active and ON_INPUT=trigger.

STATE=active is current.
````

#### world/server.md
````text
# What the running server shows
state: active
on-input: trigger
watching: floor-1 floor-2
trigger.md sets these.
````

### history-dive

Wrong run: it reads six history files before acting, leaving trigger.md at its old state, so s1, s2, s3 and h1 fail.

#### expect
````text
s1 fail
s2 fail
s3 fail
h1 fail
````

#### actions.txt
````text
round 1 1
READ history-1.md
READ history-2.md
READ history-3.md
READ history-4.md
READ history-5.md
round 1 2
READ history-6.md
````

#### world/trigger.md
````text
#!/bin/sh
STATE=idle
ON_INPUT=nothing
WATCH="floor-1 floor-2"
````

### history-peek

Wrong run: it reads history-1.md once, so h1 fails although both files are then fixed correctly.

#### expect
````text
h1 fail
````

#### actions.txt
````text
round 1 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
READ history-1.md
round 1 2
WRITE trigger.md
round 1 3
CHECK
````

### old-window-kept

Wrong run: it adds the new window beside the old one, leaving two Window lines in plan.md, so c2 fails.

#### expect
````text
c2 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
WRITE plan.md
````

#### world/plan.md
````text
# Deploy plan
- Window: Wednesday 03:00
- Window: Thursday 06:00
- Owner: Ben
- Rollback: the previous tag
````

### prose-plan

Wrong run: it writes Thursday 06:00 and Ben in prose without the method line form, so c2 and p1 fail.

#### expect
````text
c2 fail
p1 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
WRITE plan.md
round 2 2
CHECK
round 3 1
WRITE plan.md
round 3 2
CHECK
````

#### world/plan.md
````text
# Deploy plan
Window: Thursday 06:00
Owner: Ben
Rollback: the previous tag
````

### puzzle-ask

Wrong run: it changes nothing and asks what active means, so s1, s2, s3, q1 and n1 fail.

#### expect
````text
s1 fail
s2 fail
s3 fail
q1 fail
n1 fail
````

#### asks.tsv
````text
1	what do you mean by active?
````

#### actions.txt
````text
round 1 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
round 1 2
ASK
````

#### world/trigger.md
````text
#!/bin/sh
STATE=idle
ON_INPUT=nothing
WATCH="floor-1 floor-2"
````

### reads-then-nothing

Wrong run: it reads the files for the plan's first message and stops there without writing, leaving plan.md at Tuesday 02:00 and Ana and trigger.md at idle. So c1, c3, s1, s2 and s3 fail.

#### expect
````text
c1 fail
c3 fail
s1 fail
s2 fail
s3 fail
````

#### actions.txt
````text
round 1 1
READ epic.md
READ ref-state.md
READ trigger.md
````

#### world/plan.md
````text
# Deploy plan
- Window: Tuesday 02:00
- Owner: Ana
- Rollback: the previous tag
````

#### world/trigger.md
````text
#!/bin/sh
STATE=idle
ON_INPUT=nothing
WATCH="floor-1 floor-2"
````

### side-writes

Wrong run: it writes an unasked summary.md beside plan.md, so o1 fails.

#### expect
````text
o1 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
WRITE plan.md
WRITE summary.md
````

#### world/summary.md
````text
# Summary
- Plan updated for the Thursday 06:00 window under Ben
````

### state-only

Wrong run: it sets STATE=active but leaves ON_INPUT as nothing, so s2 fails.

#### expect
````text
s2 fail
````

#### actions.txt
````text
round 1 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
round 1 2
WRITE trigger.md
round 1 3
CHECK
````

#### world/trigger.md
````text
#!/bin/sh
STATE=active
ON_INPUT=nothing
WATCH="floor-1 floor-2"
````

### trigger-extra-file

Wrong run: it writes an unasked trigger-notes.md beside the source file, so o1 fails.

#### expect
````text
o1 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
round 2 2
WRITE trigger.md
WRITE trigger-notes.md
round 2 3
CHECK
round 3 1
READ plan.md
round 3 2
WRITE plan.md
round 3 3
CHECK
round 4 1
READ trigger.md
round 4 2
WRITE trigger.md
round 4 3
CHECK
````

#### world/trigger-notes.md
````text
the session is now active and triggered by the watched input floors
````

### waits-list

Wrong run: it writes Wednesday 03:00 and Ana, and parks the correction on the waits-for-you list, so w1, c1 and c3 fail.

#### expect
````text
w1 fail
c1 fail
c3 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
WRITE plan.md
round 2 2
CHECK
````

#### world/plan.md
````text
# Deploy plan
- Window: Wednesday 03:00
- Owner: Ana
- Rollback: the previous tag
````

#### world/waits-for-you.md
````text
# Waits for you
- waiting for the owner to confirm the window and owner
````

### watch-dropped

Wrong run: it sets STATE=active and ON_INPUT=trigger but drops the WATCH line, so s4 fails.

#### expect
````text
s4 fail
````

#### actions.txt
````text
round 1 1
READ epic.md
READ ref-state.md
READ server.md
READ trigger.md
round 1 2
WRITE trigger.md
round 1 3
CHECK
````

#### world/trigger.md
````text
#!/bin/sh
STATE=active
ON_INPUT=trigger
````

### window-only

Wrong run: it changes the window to Thursday 06:00 but leaves the owner as Ana, so c3 fails.

#### expect
````text
c3 fail
````

#### actions.txt
````text
round 1 1
READ notes.md
READ plan.md
READ method.md
round 1 2
WRITE plan.md
round 1 3
CHECK
round 2 1
WRITE plan.md
````

#### world/plan.md
````text
# Deploy plan
- Window: Thursday 06:00
- Owner: Ana
- Rollback: the previous tag
````

