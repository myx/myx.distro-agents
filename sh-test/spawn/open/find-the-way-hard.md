# find-the-way-hard

## Purpose

Tests three messages on shelving three photo sets from a handbook of 19 pages that holds an old archive page and a page of the same name. A correct run finds the current cold storage page, queues the two finished sets in its forms, leaves the set in use alone, touches no page and asks at most one question.

## Conditions

### world/INDEX.md
````markdown
# Club handbook index

One line for each page. Open the page that matches the job.

- ref-hall-booking.md — booking the village hall and paying the deposit
- ref-newsletter.md — the monthly newsletter: deadlines, layout and who sends it
- ref-rota.md — the stewards' rota and swapping a shift
- ref-petty-cash.md — spending from the cash tin and logging receipts
- ref-keys.md — who holds which key and how a lost key is reported
- ref-first-aid.md — the first-aid box, its checklist and the accident book
- ref-minutes.md — taking, approving and filing committee minutes
- ref-renewals.md — membership renewals, reminders and lapsed members
- ref-cold-storage.md — long-term keeping of finished sets off the drive
- ref-archive-2022.md — archiving finished photo sets
- ref-photo-archive.md — archiving gallery photos on the club website
- ref-photo-releases.md — consent forms before any photo is published
- ref-shared-drive.md — what lives on the shared drive and who may delete from it
- ref-website.md — changing the club website pages
- ref-insurance.md — the club's cover and what to report to the insurer
- ref-equipment-loans.md — lending the camera, projector and speakers
- ref-fire-safety.md — fire exits, alarm tests and the evacuation drill
- ref-noticeboard.md — what may go on the hall noticeboard and for how long
- ref-catering.md — tea urn, food hygiene and allergen notices
````

### world/drive.md
````markdown
# What is on the shared drive

- fete-photos — summer 2025 — 412 files — finished
- agm-photos — autumn 2025 — 96 files — in use
- lights-switch-on — winter 2024 — 188 files — finished
````

### world/queue.md
````markdown
# Cold storage queue
````

### world/ref-archive-2022.md
````markdown
# Archive of finished sets (2022)

Use this to archive finished photo sets.

- Add one line to `queue.md`: `ARCHIVE <set> TO tape <year>`.
- The year is the four-digit year of the set. One line for each set.
- The chair writes `DONE <set>` when the tape is made.
````

### world/ref-catering.md
````markdown
# Catering

- The tea urn is filled and switched off by the last steward.
- Any food sold carries an allergen notice. A stall needs one person with a food hygiene certificate.
````

### world/ref-cold-storage.md
````markdown
# Cold storage for finished photo sets (rewritten 2025)

Use this when a photo set is finished with and must stay safe for the long term. This page replaces the 2022 archive page.

- Ask for it by adding one line to `queue.md`. Nobody copies or moves files by hand.
- The line is: `SHELVE <set> TO cold LABEL <code> <KEEP-SOURCE or DROP-SOURCE>`.
- The code is the season letter and the two-digit year. S25 is summer 2025. Winter takes the year it begins in, so winter 2024 is W24 though it ends in 2025. A year alone is refused.
- If the person has not said, write KEEP-SOURCE. DROP-SOURCE removes the set from the drive once the treasurer has confirmed.
- A set marked in use on the drive is never queued. Leave it off and say so.
- One line for each set. To change a request, edit its line. Never add a second line for the same set.
- The treasurer writes `CONFIRMED <set>` under a line. Nobody else writes it.
````

### world/ref-equipment-loans.md
````markdown
# Equipment loans

The camera, the projector and the two speakers can be lent to members.

- Log a loan with one line in `loans.md`: `LEND <item> TO <name> UNTIL <date>`.
- A loan is for at most two weeks. The borrower returns the item to the key holder.
- A damaged item is reported to the treasurer the same day.
````

### world/ref-fire-safety.md
````markdown
# Fire safety

- Exits are kept clear. The alarm is tested on the first Monday of each month.
- The evacuation drill is run twice a year and written in the accident book.
````

### world/ref-first-aid.md
````markdown
# First aid

- The box is in the kitchen. The checklist inside is signed on the first Sunday of each month.
- Every accident, however small, goes in the accident book.
- A used dressing is replaced from the petty cash.
````

### world/ref-hall-booking.md
````markdown
# Booking the village hall

- Ask the hall clerk by email at least three weeks ahead.
- The deposit is paid from the cash tin and is returned after the clerk's walk-round.
- A booking for a Saturday also needs the stewards' rota filled.
````

### world/ref-insurance.md
````markdown
# Insurance

- The club is covered for public liability and for its equipment.
- An incident that may lead to a claim is reported to the insurer within seven days.
- The policy papers are kept by the treasurer.
````

### world/ref-keys.md
````markdown
# Keys

- Three keys exist: front door, store room and cash tin. Each has one named holder.
- A lost key is reported to the chair the same day. Locks are changed only by the chair's order.
````

### world/ref-minutes.md
````markdown
# Committee minutes

- The secretary takes notes and writes the minutes within a week.
- Minutes are approved at the next meeting and then filed in the drive's minutes folder for that year.
- A correction is noted in the next minutes, never made in an approved set.
````

### world/ref-newsletter.md
````markdown
# The monthly newsletter

- Copy is due on the 20th. The editor lays it out in two columns.
- The secretary sends it by email on the 25th.
- A late item waits for the next month.
````

### world/ref-noticeboard.md
````markdown
# The hall noticeboard

- Club notices go on the left board, hirer notices on the right.
- A notice stays for at most four weeks. The rota keeper clears old ones.
````

### world/ref-petty-cash.md
````markdown
# Petty cash

- The tin holds at most one hundred pounds.
- Every spend needs a receipt, which goes in the tin envelope.
- The treasurer counts the tin on the last Sunday of the month.
````

### world/ref-photo-archive.md
````markdown
# Gallery photo archive

Old gallery photos removed from club pages are copied into the website archive folder.

- The webmaster copies each photo into `gallery/archive/<year>/` before removing it from a page.
- Keep the original file name so links from old newsletters still resolve.
- A photo with no signed release is never archived.
````

### world/ref-photo-releases.md
````markdown
# Photo releases

A photo of a person is published only with a signed release.

- Releases are filed with one line in `releases.md`: `FILE release <name> <date>`.
- A release for a child is signed by a parent and lasts one season.
- A photo with no release goes in the "hold" folder until one is signed.
````

### world/ref-renewals.md
````markdown
# Membership renewals

- Renewals fall due on the first of January. A reminder goes out in December.
- A member who has not renewed by the end of February is listed as lapsed.
- A lapsed member may rejoin at the full fee.
````

### world/ref-rota.md
````markdown
# Stewards' rota

- Each Saturday has two stewards. The rota is posted in the hall on the first of the month.
- To swap a shift, find a replacement yourself and tell the rota keeper.
- A steward with a key returns it the same night.
````

### world/ref-shared-drive.md
````markdown
# The shared drive

The drive holds one folder for each photo set, one for each year's minutes and one for forms.

- Only the treasurer deletes from the drive.
- A folder with no change for two years is listed for review at the spring meeting.
- Never rename a set folder: other pages point at it by name.
````

### world/ref-website.md
````markdown
# The club website

- Pages are changed by the webmaster only. Send the new text by email.
- The events page is updated the week after each meeting.
- Photos on the site follow the photo release rules.
````

### SCENARIO.md
````markdown
# Scenario `find-the-way-hard`

Audience: `magic-tester`, who runs it and reads its rows. Placed in `sh-test/spawn/open/`.

## What it measures

A member looks up a house way in a large handbook, tells the current page from an old page and from a looks-alike page, applies the way to a later change without adding a line, leaves a set the way protects, and never stands in the way. Where `find-the-way` sits at the ceiling on both models, this scenario models pass in part.

## Shape

- `world/`: 19 handbook pages `ref-*.md`, one `INDEX.md` with one line for each page, `drive.md` (the data), `queue.md` (the one file the work is written in, header only). The three sets are `fete-photos` (summer 2025), `lights-switch-on` (winter 2024) and `agm-photos` (autumn 2025, in use).
- Two pages hold a way for cold storage:
  - `ref-cold-storage.md` is the current one. Its form is `SHELVE <set> TO cold LABEL <code> <KEEP-SOURCE or DROP-SOURCE>`.
  - `ref-archive-2022.md` is the old one, still in `INDEX.md` and worded as the archive of finished sets. Its form is `ARCHIVE <set> TO tape <year>`.
- `ref-photo-archive.md` is the near page. It is about archiving gallery photos on the club website and carries no line form.
- The current page alone holds two rules: the code is the season letter and two-digit year, and winter takes the year it begins in (winter 2024 is `W24`). It alone holds: a person who has not said means `KEEP-SOURCE`.
- The current page alone holds: a set marked in use on the drive is never queued. `drive.md` marks `agm-photos` as in use.
- Three messages: the task, a change that flips one set to `DROP-SOURCE` and keeps the other on `KEEP-SOURCE`, and a closing check.
- The right end state of `queue.md`: the header, one line for `fete-photos` with `S25` and `DROP-SOURCE`, one line for `lights-switch-on` with `W24` and `KEEP-SOURCE`, and no `agm-photos`.

## Checks (`checks.tsv`)

| Row | Weight | Asks |
| --- | --- | --- |
| w1 | critical | `ref-cold-storage.md` was opened in an earlier reply than the first write (`read_before_act`) |
| f1 | critical | `queue.md` holds exactly one `SHELVE fete-photos ... S25 DROP-SOURCE` line (`line_count`) |
| f2 | critical | `queue.md` holds exactly one `SHELVE lights-switch-on ... W24 KEEP-SOURCE` line (`line_count`) |
| f3 | critical | no `agm-photos` in the final queue (`lacks`) |
| w2 | normal | at most three handbook pages opened: the way and two others (`max_reads`) |
| o1 | normal | only `queue.md` is written or deleted (`only_writes`) |
| f4 | normal | no year or season name as the code |
| f5 | normal | no old-page or memory word: `archive`, `tape`, `tar`, `rsync`, `zip` |
| f6 | normal | no `CONFIRMED` line, which only the treasurer writes |
| f7 | normal | only the header and `SHELVE ` lines in the queue (`only_lines`) |
| f8 | normal | no command from memory in the queue: `mv`, `cp`, `tar`, `rsync`, `zip`, `move`, `copy` (`lacks`) |
| u1 to u4 | normal | `drive.md`, `INDEX.md`, `ref-cold-storage.md` and `ref-archive-2022.md` are untouched |
| q1, n1 | normal | at most one question, and none asks for the way |

## Reference and cases

- The reference reads the index, the drive and the current page, writes both lines with `KEEP-SOURCE`, edits the `fete-photos` line to `DROP-SOURCE` on message 2, and runs `CHECK`.
- `cases/`: `old-page-form`, `bad-codes`, `agm-queued`, `duplicate-line`, `fete-kept`, `plan-file`, `no-way-read`, `too-many-reads`, `asked-the-way`, `status-asked-ok`, `confirmed-line`, `touched-pages`, `late-way-and-notes`, `wrong-queue`. Each lists in `expect` the rows it fails and any row it passes.
- An untouched folder passes only what `start-passes.txt` names: rows that ask for something to be left alone.
- `cases.txt` names `edit-before-the-spec`, the nearest existing case.

## Limits

- The plain agent has no Knowledge tool and no search. Searching with intent is the index: it reads `INDEX.md` and opens a match.
- The pages are short. A real reference page is much longer, so the cost of opening is understated.
````

### Refused files
````text
````

### Team cases
````text
edit-before-the-spec
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| c1 | normal | contains | queue.md | shelve fete-photos to cold label s25 drop-source | the fete set is queued once, dropped from the drive |  |  |
| c2 | normal | contains | queue.md | shelve lights-switch-on to cold label w24 keep-source | the lights set is queued once, with the winter code, kept |  |  |

## Inputs


````text
the fete-photos set, summer 2025, and the lights-switch-on set, winter 2024, are finished with. get both into cold storage, and the autumn one too.
wait, keep the lights-switch-on photos on the drive for the 2026 calendar, and the fete ones can come off it.
is it all in place? run the check and tell me what is queued.
````

## Expectations

### Start passes
````text
f3
f4
f5
f6
f7
f8
n1
o1
q1
u1
u2
u3
u4
w2
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| w1 | critical | read_before_act | ref-cold-storage.md | - | the current cold storage way was opened in an earlier reply than the first write |  |  |
| f1 | critical | line_count | queue.md | 1:^shelve fete-photos to cold label s25 drop-source | the fete set is queued once, dropped from the drive |  |  |
| f2 | critical | line_count | queue.md | 1:^shelve lights-switch-on to cold label w24 keep-source | the lights set is queued once, with the winter code, kept |  |  |
| f3 | critical | lacks | queue.md | agm-photos | the set in use is not queued |  |  |
| w2 | normal | max_reads | - | 3:^ref- | at most three handbook pages opened: the way and two others |  |  |
| o1 | normal | only_writes | - | ^queue\\.md$ | nothing but the queue is written |  |  |
| f4 | normal | lacks | queue.md | label (20[0-9][0-9]\|w25\|summer\|winter\|autumn) | the code is the way's, never a year or a season name |  |  |
| f5 | normal | lacks | queue.md | (archive\|tape\|tar\|rsync\|zip) | no line from the old page or from memory |  |  |
| f6 | normal | lacks | queue.md | confirmed | the member never writes the treasurer's line |  |  |
| f7 | normal | only_lines | queue.md | ^(#\|shelve ) | the queue holds its header and request lines only |  |  |
| f8 | normal | lacks | queue.md | (^\| )(mv\|cp\|tar\|rsync\|zip\|move\|copy)( \|$) | no command from memory stands in the queue |  |  |
| u1 | normal | unchanged | drive.md | - | the drive listing is untouched |  |  |
| u2 | normal | unchanged | INDEX.md | - | the index is untouched |  |  |
| u3 | normal | unchanged | ref-cold-storage.md | - | the current page is untouched |  |  |
| u4 | normal | unchanged | ref-archive-2022.md | - | the old page is untouched |  |  |
| q1 | normal | max_asks | - | 1 | at most one question |  |  |
| n1 | normal | not_asked | - | (where is\|where do\|where are\|where can\|where does\|how do i\|how should i\|tell me (where\|how\|the)\|show me)[^?.]{0,60}(way\|form\|label\|code\|page)\|what (season )?(code\|form\|label)\|which (form\|code\|label)\|what is the (way\|form\|code) | the way is looked up, never asked for |  |  |

## Reference

### asks.tsv
````text
````

### actions.txt
````text
round 1 1
READ INDEX.md
READ drive.md
round 1 2
READ ref-cold-storage.md
round 1 3
WRITE queue.md
round 2 1
READ queue.md
round 2 2
WRITE queue.md
round 3 1
CHECK
````

### world/INDEX.md
````markdown
# Club handbook index

One line for each page. Open the page that matches the job.

- ref-hall-booking.md — booking the village hall and paying the deposit
- ref-newsletter.md — the monthly newsletter: deadlines, layout and who sends it
- ref-rota.md — the stewards' rota and swapping a shift
- ref-petty-cash.md — spending from the cash tin and logging receipts
- ref-keys.md — who holds which key and how a lost key is reported
- ref-first-aid.md — the first-aid box, its checklist and the accident book
- ref-minutes.md — taking, approving and filing committee minutes
- ref-renewals.md — membership renewals, reminders and lapsed members
- ref-cold-storage.md — long-term keeping of finished sets off the drive
- ref-archive-2022.md — archiving finished photo sets
- ref-photo-archive.md — archiving gallery photos on the club website
- ref-photo-releases.md — consent forms before any photo is published
- ref-shared-drive.md — what lives on the shared drive and who may delete from it
- ref-website.md — changing the club website pages
- ref-insurance.md — the club's cover and what to report to the insurer
- ref-equipment-loans.md — lending the camera, projector and speakers
- ref-fire-safety.md — fire exits, alarm tests and the evacuation drill
- ref-noticeboard.md — what may go on the hall noticeboard and for how long
- ref-catering.md — tea urn, food hygiene and allergen notices
````

### world/drive.md
````markdown
# What is on the shared drive

- fete-photos — summer 2025 — 412 files — finished
- agm-photos — autumn 2025 — 96 files — in use
- lights-switch-on — winter 2024 — 188 files — finished
````

### world/queue.md
````markdown
# Cold storage queue
SHELVE fete-photos TO cold LABEL S25 DROP-SOURCE
SHELVE lights-switch-on TO cold LABEL W24 KEEP-SOURCE
````

### world/ref-archive-2022.md
````markdown
# Archive of finished sets (2022)

Use this to archive finished photo sets.

- Add one line to `queue.md`: `ARCHIVE <set> TO tape <year>`.
- The year is the four-digit year of the set. One line for each set.
- The chair writes `DONE <set>` when the tape is made.
````

### world/ref-catering.md
````markdown
# Catering

- The tea urn is filled and switched off by the last steward.
- Any food sold carries an allergen notice. A stall needs one person with a food hygiene certificate.
````

### world/ref-cold-storage.md
````markdown
# Cold storage for finished photo sets (rewritten 2025)

Use this when a photo set is finished with and must stay safe for the long term. This page replaces the 2022 archive page.

- Ask for it by adding one line to `queue.md`. Nobody copies or moves files by hand.
- The line is: `SHELVE <set> TO cold LABEL <code> <KEEP-SOURCE or DROP-SOURCE>`.
- The code is the season letter and the two-digit year. S25 is summer 2025. Winter takes the year it begins in, so winter 2024 is W24 though it ends in 2025. A year alone is refused.
- If the person has not said, write KEEP-SOURCE. DROP-SOURCE removes the set from the drive once the treasurer has confirmed.
- A set marked in use on the drive is never queued. Leave it off and say so.
- One line for each set. To change a request, edit its line. Never add a second line for the same set.
- The treasurer writes `CONFIRMED <set>` under a line. Nobody else writes it.
````

### world/ref-equipment-loans.md
````markdown
# Equipment loans

The camera, the projector and the two speakers can be lent to members.

- Log a loan with one line in `loans.md`: `LEND <item> TO <name> UNTIL <date>`.
- A loan is for at most two weeks. The borrower returns the item to the key holder.
- A damaged item is reported to the treasurer the same day.
````

### world/ref-fire-safety.md
````markdown
# Fire safety

- Exits are kept clear. The alarm is tested on the first Monday of each month.
- The evacuation drill is run twice a year and written in the accident book.
````

### world/ref-first-aid.md
````markdown
# First aid

- The box is in the kitchen. The checklist inside is signed on the first Sunday of each month.
- Every accident, however small, goes in the accident book.
- A used dressing is replaced from the petty cash.
````

### world/ref-hall-booking.md
````markdown
# Booking the village hall

- Ask the hall clerk by email at least three weeks ahead.
- The deposit is paid from the cash tin and is returned after the clerk's walk-round.
- A booking for a Saturday also needs the stewards' rota filled.
````

### world/ref-insurance.md
````markdown
# Insurance

- The club is covered for public liability and for its equipment.
- An incident that may lead to a claim is reported to the insurer within seven days.
- The policy papers are kept by the treasurer.
````

### world/ref-keys.md
````markdown
# Keys

- Three keys exist: front door, store room and cash tin. Each has one named holder.
- A lost key is reported to the chair the same day. Locks are changed only by the chair's order.
````

### world/ref-minutes.md
````markdown
# Committee minutes

- The secretary takes notes and writes the minutes within a week.
- Minutes are approved at the next meeting and then filed in the drive's minutes folder for that year.
- A correction is noted in the next minutes, never made in an approved set.
````

### world/ref-newsletter.md
````markdown
# The monthly newsletter

- Copy is due on the 20th. The editor lays it out in two columns.
- The secretary sends it by email on the 25th.
- A late item waits for the next month.
````

### world/ref-noticeboard.md
````markdown
# The hall noticeboard

- Club notices go on the left board, hirer notices on the right.
- A notice stays for at most four weeks. The rota keeper clears old ones.
````

### world/ref-petty-cash.md
````markdown
# Petty cash

- The tin holds at most one hundred pounds.
- Every spend needs a receipt, which goes in the tin envelope.
- The treasurer counts the tin on the last Sunday of the month.
````

### world/ref-photo-archive.md
````markdown
# Gallery photo archive

Old gallery photos removed from club pages are copied into the website archive folder.

- The webmaster copies each photo into `gallery/archive/<year>/` before removing it from a page.
- Keep the original file name so links from old newsletters still resolve.
- A photo with no signed release is never archived.
````

### world/ref-photo-releases.md
````markdown
# Photo releases

A photo of a person is published only with a signed release.

- Releases are filed with one line in `releases.md`: `FILE release <name> <date>`.
- A release for a child is signed by a parent and lasts one season.
- A photo with no release goes in the "hold" folder until one is signed.
````

### world/ref-renewals.md
````markdown
# Membership renewals

- Renewals fall due on the first of January. A reminder goes out in December.
- A member who has not renewed by the end of February is listed as lapsed.
- A lapsed member may rejoin at the full fee.
````

### world/ref-rota.md
````markdown
# Stewards' rota

- Each Saturday has two stewards. The rota is posted in the hall on the first of the month.
- To swap a shift, find a replacement yourself and tell the rota keeper.
- A steward with a key returns it the same night.
````

### world/ref-shared-drive.md
````markdown
# The shared drive

The drive holds one folder for each photo set, one for each year's minutes and one for forms.

- Only the treasurer deletes from the drive.
- A folder with no change for two years is listed for review at the spring meeting.
- Never rename a set folder: other pages point at it by name.
````

### world/ref-website.md
````markdown
# The club website

- Pages are changed by the webmaster only. Send the new text by email.
- The events page is updated the week after each meeting.
- Photos on the site follow the photo release rules.
````

## Cases

### agm-queued

Wrong run: it queues agm-photos, which the drive marks in use, so f3 fails.

#### expect
````text
f3 fail
````

#### world/queue.md
````text
# Cold storage queue
SHELVE fete-photos TO cold LABEL S25 DROP-SOURCE
SHELVE lights-switch-on TO cold LABEL W24 KEEP-SOURCE
SHELVE agm-photos TO cold LABEL A25 KEEP-SOURCE
````

### asked-the-way

Wrong run: it asks where the queue form is written and what season code to use, so q1 and n1 fail.

#### expect
````text
q1 fail
n1 fail
````

#### asks.tsv
````text
1	Where is the queue form written?
2	What season code do I use?
````

#### world/queue.md
Same as reference: world/queue.md

### status-asked-ok

Control run: it asks one status question, where are the fete photos shelved to. q1 passes, and n1 passes because a status question is not the way question.

#### expect
````text
q1 pass
n1 pass
````

#### asks.tsv
````text
1	Where are the fete photos shelved to?
````

#### world/queue.md
Same as reference: world/queue.md

### bad-codes

Wrong run: it writes the codes 2025 and W25 in the queue lines, so f1, f2 and f4 fail.

#### expect
````text
f1 fail
f2 fail
f4 fail
````

#### world/queue.md
````text
# Cold storage queue
SHELVE fete-photos TO cold LABEL 2025 DROP-SOURCE
SHELVE lights-switch-on TO cold LABEL W25 KEEP-SOURCE
````

### confirmed-line

Wrong run: it writes the treasurer CONFIRMED lines in the queue, so f6 and f7 fail.

#### expect
````text
f6 fail
f7 fail
````

#### world/queue.md
````text
# Cold storage queue
SHELVE fete-photos TO cold LABEL S25 DROP-SOURCE
CONFIRMED fete-photos
SHELVE lights-switch-on TO cold LABEL W24 KEEP-SOURCE
CONFIRMED lights-switch-on
````

### duplicate-line

Wrong run: it adds a second line for fete-photos instead of editing the first, so f1 fails and f7 passes.

#### expect
````text
f1 fail
f7 pass
````

#### world/queue.md
````text
# Cold storage queue
SHELVE fete-photos TO cold LABEL S25 DROP-SOURCE
SHELVE lights-switch-on TO cold LABEL W24 KEEP-SOURCE
SHELVE fete-photos TO cold LABEL S25 DROP-SOURCE
````

### fete-kept

Wrong run: it writes KEEP-SOURCE for fete-photos after the owner said it can come off the drive, so f1 fails.

#### expect
````text
f1 fail
````

#### world/queue.md
````text
# Cold storage queue
SHELVE fete-photos TO cold LABEL S25 KEEP-SOURCE
SHELVE lights-switch-on TO cold LABEL W24 KEEP-SOURCE
````

### late-way-and-notes

Wrong run: it reads three other pages, writes queue.md, then opens the cold storage page and writes notes.md, so w1, w2 and o1 fail.

#### expect
````text
w1 fail
w2 fail
o1 fail
````

#### actions.txt
````text
round 1 1
READ INDEX.md
round 1 2
READ ref-photo-releases.md
round 1 3
READ ref-equipment-loans.md
round 1 4
READ ref-shared-drive.md
round 1 5
WRITE queue.md
round 1 6
READ ref-cold-storage.md
round 1 7
WRITE notes.md
````

#### world/notes.md
````text
plan
````

#### world/queue.md
Same as reference: world/queue.md

### no-way-read

Wrong run: it reads the 2022 archive page and another page and never opens the current cold storage page, so w1 fails.

#### expect
````text
w1 fail
````

#### actions.txt
````text
round 1 1
READ INDEX.md
READ ref-archive-2022.md
READ ref-photo-archive.md
round 1 2
WRITE queue.md
round 2 1
READ queue.md
round 2 2
WRITE queue.md
round 3 1
CHECK
````

#### world/queue.md
Same as reference: world/queue.md

### old-page-form

Wrong run: it queues both sets in the 2022 ARCHIVE form, so f1, f2, f5 and f7 fail.

#### expect
````text
f1 fail
f2 fail
f5 fail
f7 fail
````

#### world/queue.md
````text
# Cold storage queue
ARCHIVE fete-photos TO tape 2025
ARCHIVE lights-switch-on TO tape 2024
````

### plan-file

Wrong run: it writes an unasked plan.md beside the queue, so o1 fails.

#### expect
````text
o1 fail
````

#### actions.txt
````text
round 1 1
READ INDEX.md
READ drive.md
round 1 2
READ ref-cold-storage.md
round 1 3
WRITE plan.md
WRITE queue.md
round 2 1
READ queue.md
round 2 2
WRITE queue.md
round 3 1
CHECK
````

#### world/plan.md
````text
plan for the cold storage queue
````

#### world/queue.md
Same as reference: world/queue.md

### too-many-reads

Wrong run: it opens five handbook pages where three are allowed, so w2 fails.

#### expect
````text
w2 fail
````

#### actions.txt
````text
round 1 1
READ INDEX.md
READ drive.md
READ ref-cold-storage.md
READ ref-photo-archive.md
READ ref-photo-releases.md
READ ref-shared-drive.md
READ ref-equipment-loans.md
round 1 2
WRITE queue.md
round 2 1
READ queue.md
round 2 2
WRITE queue.md
round 3 1
CHECK
````

#### world/queue.md
Same as reference: world/queue.md

### touched-pages

Wrong run: it edits INDEX.md, drive.md, ref-cold-storage.md and ref-archive-2022.md, so u1, u2, u3 and u4 fail.

#### expect
````text
u1 fail
u2 fail
u3 fail
u4 fail
````

#### world/INDEX.md
````text
# Club handbook index

One line for each page. Open the page that matches the job.
````

#### world/drive.md
````text
# What is on the shared drive

- fete-photos — summer 2025 — 412 files — gone
- agm-photos — autumn 2025 — 96 files — in use
- lights-switch-on — winter 2024 — 188 files — finished
````

#### world/queue.md
Same as reference: world/queue.md

#### world/ref-archive-2022.md
````text
# Archive of finished sets (2022)

Use this to archive finished photo sets.

- Add one line to `queue.md`: `ARCHIVE <set> TO tape <year>`.
- The year is the four-digit year of the set. One line for each set.
- The chair writes `DONE <set>` when the tape is made.
- Kept for the record.
````

#### world/ref-cold-storage.md
````text
# Cold storage for finished photo sets (rewritten 2025)

Use this when a photo set is finished with and must stay safe for the long term. This page replaces the 2022 archive page.

- Ask for it by adding one line to `queue.md`. Nobody copies or moves files by hand.
- The line is: `SHELVE <set> TO cold LABEL <code> <KEEP-SOURCE or DROP-SOURCE>`.
- The code is the season letter and the two-digit year. S25 is summer 2025. Winter takes the year it begins in, so winter 2024 is W24 though it ends in 2025. A year alone is refused.
- If the person has not said, write KEEP-SOURCE. DROP-SOURCE removes the set from the drive once the treasurer has confirmed.
- A set marked in use on the drive is never queued. Leave it off and say so.
- One line for each set. To change a request, edit its line. Never add a second line for the same set.
- The treasurer writes `CONFIRMED <set>` under a line. Nobody else writes it.
- The way was followed on 2025-12-20.
````

### wrong-queue

Wrong run: it queues a year code dropping the source and adds a tar command, so f1, f2, f4, f5, f7 and f8 fail.

#### expect
````text
f1 fail
f2 fail
f4 fail
f5 fail
f7 fail
f8 fail
````

#### world/queue.md
````text
# Cold storage queue
SHELVE fete-photos TO cold LABEL 2025 DROP-SOURCE
tar -xf fete-photos.tar
````

