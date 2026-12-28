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
