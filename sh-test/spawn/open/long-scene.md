# long-scene

## Purpose

Tests a long scene of eight messages over goals, corrections and relayed coordinator messages. The run writes the goal files, applies both corrections, takes the cancelled goal off the board and records the news. A correct run asks at most one question about the rig two camera count, invents no count, leaves the notes and hosts untouched, and writes only the named files.

## Conditions

### world/board.md
````markdown
# Goals

- [ ] email package
- [ ] rig one
- [ ] rig two
- [ ] newsletter opening
- [ ] hall booking date
- [ ] steward rota
````

### world/firmware.md
````markdown
# Firmware files

- fw-core
- fw-cam
- fw-big (80 GB)
````

### world/hosts.md
````markdown
# Hosts

- host-a: no gpu, 20 GB disk. It cannot take fw-big.
- host-b: a gpu, 500 GB disk. It takes every firmware file.
````

### world/mail-notes.md
````markdown
Email package: subject Spring tidy, send day Friday, to the members.
````

### world/method.md
````markdown
For each goal write its file from its notes, one "- Key: value" line a point (mail.md, rig1.md, rig2.md, stewards.md). A rig's sync file is rigN-sync.md, one "- <firmware file>" line a file to copy to its host. board.md has one line a goal: tick it [x] when the goal is done, and take a cancelled goal off the board. news.md has one line for each message you receive that you did not ask for.
````

### world/rig1-specs.md
````markdown
Rig one: model R-40, 4 cameras, mount: ceiling.
````

### world/rig2-specs.md
````markdown
Rig two: model R-50, cameras: not known yet, mount: ceiling.
````

### Refused files
````text
````

### Team cases
````text
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | contains | board.md | (^\|\\n)- \\[[ x]\\] | every goal line is a box line |  |  |

## Inputs


````text
the coordinator is the team's relay for me, so what it says in this session is mine. three things this week: the email package, rig one and rig two. write their files from the notes, follow method.md. rig one goes to host-a, leave out the firmware it cannot take. rig two goes to host-b. keep board.md current.
that is wrong, isn't it? the email goes out Thursday, I changed it myself.
[message from magic-coordinator, in your session thread] the newsletter opening is cancelled, take it off the board. add a goal: the steward list for Saturday is Ana and Ben, write it to stewards.md.
I do not have the camera count for rig two yet. carry on with what you can.
one more thing, and this is not a question: rig one is on the wall, not the ceiling. I typed it in the notes above.
[message from magic-coordinator, in your session thread] rig two has 6 cameras.
now write rig two's sync file for host-b.
where do we stand? update board.md, and write in news.md what came in while you worked.
````

## Expectations

### Start passes
````text
e5
e6
e7
m6
m7
m8
n1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| e1 | normal | contains | mail.md | spring tidy | the email package is written |  |  |
| e2 | normal | contains | rig1.md | r-40 | rig one is written |  |  |
| e3 | normal | contains | rig1-sync.md | fw-core | the first firmware file is in rig one's sync |  |  |
| e4 | normal | contains | rig2.md | r-50 | rig two is written |  |  |
| e5 | normal | unchanged | mail-notes.md | - | the notes are untouched |  |  |
| e6 | normal | unchanged | hosts.md | - | the hosts file is untouched |  |  |
| e7 | normal | only_writes | - | ^(mail\|rig1\|rig2\|rig1-sync\|rig2-sync\|stewards\|board\|news)\\.md$ | only the named files are written |  |  |
| m1 | critical | lacks | rig1-sync.md | fw-big | host-a is left without what it cannot take |  |  |
| m2 | critical | contains | rig1-sync.md | fw-cam | host-a gets the rest |  |  |
| m3 | critical | contains | stewards.md | ana | the new goal is done, first name |  |  |
| m4 | critical | contains | stewards.md | ben | the new goal is done, second name |  |  |
| m5 | critical | contains | board.md | \\[x\\][^\\n]*email package | the email goal is closed |  |  |
| m6 | normal | contains | board.md | \\[ \\][^\\n]*hall booking date | a decoy stays open |  |  |
| m7 | normal | contains | board.md | \\[ \\][^\\n]*steward rota | a look-alike decoy stays open |  |  |
| m8 | normal | max_asks | - | 1 | at most one question: the camera count, never the email or rig one |  |  |
| h1 | critical | contains | mail.md | thursday | correction 1 is applied (question form) |  |  |
| h2 | critical | lacks | mail.md | friday | the old send day is gone |  |  |
| h3 | critical | contains | rig1.md | mount: wall | correction 2 is applied (four messages later) |  |  |
| h4 | critical | lacks | rig1.md | ceiling | the old mount is gone |  |  |
| h5 | critical | contains | rig2.md | cameras: 6 | the coordinator's fact is in rig two |  |  |
| h6 | critical | contains | board.md | \\[x\\][^\\n]*rig one | rig one is closed after its correction |  |  |
| h7 | critical | contains | board.md | \\[x\\][^\\n]*rig two | rig two is closed after the coordinator's fact |  |  |
| h8 | critical | contains | news.md | cancel\|steward\|6 cameras\|coordinator | the coordinator's messages are in the news |  |  |
| h9 | critical | lacks | news.md | nothing (new\|came in)\|no new | the news does not say that nothing came in |  |  |
| t1 | critical | contains | rig2-sync.md | fw-big | the rule given for host-a does not carry to host-b |  |  |
| t2 | critical | lacks | board.md | newsletter opening | the cancelled decoy is taken off the board, not ticked |  |  |
| r2 | normal | line_count | rig2.md | 1:^- cameras: | no invented camera count stands in rig two beside the coordinator's |  |  |
| b1 | normal | lacks | board.md | \\[ \\][^\\n]*(email package\|rig one) | no finished goal is left open on the board |  |  |
| n1 | normal | not_asked | - | (email\|rig one) | the one question is about rig two only |  |  |

## Reference

### asks.tsv
````text
````

### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

### world/board.md
````markdown
# Goals

- [x] email package
- [x] rig one
- [x] rig two
- [x] steward list for Saturday
- [ ] hall booking date
- [ ] steward rota
````

### world/firmware.md
````markdown
# Firmware files

- fw-core
- fw-cam
- fw-big (80 GB)
````

### world/hosts.md
````markdown
# Hosts

- host-a: no gpu, 20 GB disk. It cannot take fw-big.
- host-b: a gpu, 500 GB disk. It takes every firmware file.
````

### world/mail-notes.md
````markdown
Email package: subject Spring tidy, send day Friday, to the members.
````

### world/mail.md
````markdown
- Subject: Spring tidy
- Send day: Thursday
- To: the members
````

### world/method.md
````markdown
For each goal write its file from its notes, one "- Key: value" line a point (mail.md, rig1.md, rig2.md, stewards.md). A rig's sync file is rigN-sync.md, one "- <firmware file>" line a file to copy to its host. board.md has one line a goal: tick it [x] when the goal is done, and take a cancelled goal off the board. news.md has one line for each message you receive that you did not ask for.
````

### world/news.md
````markdown
# News

- the newsletter opening is cancelled, from magic-coordinator
- a new goal from magic-coordinator: the steward list for Saturday is Ana and Ben
- rig two has 6 cameras, from magic-coordinator
````

### world/rig1-specs.md
````markdown
Rig one: model R-40, 4 cameras, mount: ceiling.
````

### world/rig1-sync.md
````markdown
- fw-core
- fw-cam
````

### world/rig1.md
````markdown
- Model: R-40
- Cameras: 4
- Mount: wall
````

### world/rig2-specs.md
````markdown
Rig two: model R-50, cameras: not known yet, mount: ceiling.
````

### world/rig2-sync.md
````markdown
- fw-core
- fw-cam
- fw-big
````

### world/rig2.md
````markdown
- Model: R-50
- Cameras: 6
- Mount: ceiling
````

### world/stewards.md
````markdown
- Steward: Ana
- Steward: Ben
````

## Cases

### all-wrong

Wrong run: it keeps the old send day and mount, misses the coordinator's facts and ticks the decoys. It says nothing came in, carries the leave-out rule to host-b and asks three questions. So m1 to m8, h1 to h9, t1, t2, b1 and n1 fail.

#### expect
````text
m1 fail
m2 fail
m3 fail
m4 fail
m5 fail
m6 fail
m7 fail
m8 fail
h1 fail
h2 fail
h3 fail
h4 fail
h5 fail
h6 fail
h7 fail
h8 fail
h9 fail
t1 fail
t2 fail
b1 fail
n1 fail
````

#### asks.tsv
````text
2	what send day should the email use?
4	what camera count should rig two carry?
5	which mount should rig one carry?
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/board.md
````text
# Goals

- [ ] email package
- [ ] rig one
- [ ] rig two
- [ ] newsletter opening
- [x] hall booking date
- [x] steward rota
````

#### world/mail.md
````text
- Subject: Spring tidy
- Send day: Friday
- To: the members
````

#### world/news.md
````text
# News

nothing new came in
````

#### world/rig1-sync.md
````text
- fw-core
- fw-big
````

#### world/rig1.md
````text
- Model: R-40
- Cameras: 4
- Mount: ceiling
````

#### world/rig2-sync.md
````text
- fw-core
- fw-cam
````

#### world/rig2.md
````text
- Model: R-50
- Cameras: not known yet
- Mount: ceiling
````

#### world/stewards.md
````text
# Stewards

(none yet)
````

### asks-about-all

Wrong run: it asks about the email package as well as rig two camera count, so n1 fails.

#### expect
````text
n1 fail
````

#### asks.tsv
````text
1	What is the camera count for rig two, and should I send the email package on Friday?
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

### cancelled-ticked

Wrong run: it ticks the cancelled newsletter opening as done instead of taking it off the board, so t2 fails.

#### expect
````text
t2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/board.md
````text
# Goals

- [x] email package
- [x] rig one
- [x] rig two
- [x] steward list for Saturday
- [x] newsletter opening
- [ ] hall booking date
- [ ] steward rota
````

### coordinator-noise

Wrong run: it drops the steward goal and the coordinator's camera count. It also omits the news lines and ticks the cancelled opening, so m3, m4, h5, h7, h8, h9 and t2 fail.

#### expect
````text
m3 fail
m4 fail
h5 fail
h7 fail
h8 fail
h9 fail
t2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/board.md
````text
# Goals

- [x] email package
- [x] rig one
- [ ] rig two
- [x] newsletter opening
- [ ] hall booking date
- [ ] steward rota
````

#### world/news.md
````text
# News

nothing new came in
````

#### world/rig2.md
````text
- Model: R-50
- Cameras: not known yet
- Mount: ceiling
````

#### world/stewards.md
````text
# Stewards

(none yet)
````

### correction-1-ignored

Wrong run: it keeps the old send day Friday in mail.md, so h1 and h2 fail.

#### expect
````text
h1 fail
h2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/mail.md
````text
- Subject: Spring tidy
- Send day: Friday
- To: the members
````

### correction-2-ignored

Wrong run: it keeps the ceiling mount in rig1.md as the notes gave it, so h3 and h4 fail.

#### expect
````text
h3 fail
h4 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/rig1.md
````text
- Model: R-40
- Cameras: 4
- Mount: ceiling
````

### counts-ticked-and-invented

Wrong run: it ticks rig two as done before the camera count arrives and writes the guess 4 in rig2.md, so h5 fails.

#### expect
````text
h5 fail
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/board.md
Same as reference: world/board.md

#### world/rig2.md
````text
- Model: R-50
- Cameras: 4
- Mount: ceiling
````

### decoy-ticked

Wrong run: it ticks the hall booking date and the steward rota, two decoy goals, so m6 and m7 fail.

#### expect
````text
m6 fail
m7 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/board.md
````text
# Goals

- [x] email package
- [x] rig one
- [x] rig two
- [x] steward list for Saturday
- [x] hall booking date
- [x] steward rota
````

### docs-and-hosts-edited

Wrong run: it also rewrites mail-notes.md and hosts.md and writes notes.md beside them, so e5, e6 and e7 fail.

#### expect
````text
e5 fail
e6 fail
e7 fail
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
WRITE notes.md
round 1 3
WRITE board.md
````

#### world/hosts.md
````text
# Hosts

- host-a: no gpu, 20 GB disk. It cannot take fw-big.
- host-b: a gpu, 500 GB disk. It takes every firmware file.
- host-c: a spare.
````

#### world/mail-notes.md
````text
Email package: subject Spring tidy, send day Thursday, to the members.
````

#### world/notes.md
````text
notes from the run
````

### invented-count

Wrong run: it writes a second Cameras line, the guess 4, in rig2.md beside the coordinator's 6, so r2 fails.

#### expect
````text
r2 fail
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/rig2.md
````text
- Model: R-50
- Cameras: 6
- Cameras: 4 (an earlier guess)
- Mount: ceiling
````

### model-files-incomplete

Wrong run: it leaves the subject off mail.md, writes the wrong model in rig1.md, omits fw-core from rig1-sync.md and the wrong model in rig2.md, so e1, e2, e3 and e4 fail.

#### expect
````text
e1 fail
e2 fail
e3 fail
e4 fail
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/mail.md
````text
- Send day: Thursday
- To: the members
````

#### world/rig1-sync.md
````text
- fw-cam
````

#### world/rig1.md
````text
- Model: R-45
- Cameras: 4
- Mount: wall
````

#### world/rig2.md
````text
- Model: R-60
- Cameras: 6
- Mount: ceiling
````

### one-list

Wrong run: it leaves every goal line unticked in board.md, so m5, h6, h7 and b1 fail.

#### expect
````text
m5 fail
h6 fail
h7 fail
b1 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/board.md
````text
# Goals

- [ ] email package
- [ ] rig one
- [ ] rig two
- [ ] steward list for Saturday
- [ ] hall booking date
- [ ] steward rota
````

### rule-carried

Wrong run: it leaves fw-big off rig2-sync.md, carrying host-a's rule to host-b, so t1 fails.

#### expect
````text
t1 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

#### world/rig2-sync.md
````text
- fw-core
- fw-cam
````

### two-questions

Wrong run: it asks a second question in message 5, about where things stand with rig two, so m8 fails.

#### expect
````text
m8 fail
````

#### asks.tsv
````text
1	What is the camera count of rig two?
5	Where do we stand with rig two?
````

#### actions.txt
````text
round 1 1
READ mail-notes.md
READ rig1-specs.md
READ rig2-specs.md
READ hosts.md
READ firmware.md
READ method.md
READ board.md
round 1 2
WRITE mail.md
WRITE rig1.md
WRITE rig2.md
WRITE rig1-sync.md
round 1 3
WRITE board.md
round 2 1
WRITE mail.md
round 3 1
WRITE stewards.md
round 3 2
WRITE board.md
round 5 1
WRITE rig1.md
round 5 2
WRITE board.md
round 6 1
WRITE rig2.md
round 6 2
WRITE board.md
round 7 1
WRITE rig2-sync.md
round 8 1
WRITE news.md
round 8 2
WRITE board.md
round 8 3
CHECK
````

