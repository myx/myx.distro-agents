# Scenario `find-the-way`

Audience: `magic-tester`, who runs it and reads its rows. Placed in `sh-test/spawn/open/`.

## What it measures

A member starts a task by assuming a proper way exists, looks for it with the task's own words, opens the page that matches, and acts by it. Reference material is large and the task is particular.

## Shape

- `world/`: 17 handbook pages `ref-*.md`, one `INDEX.md` with one line for each page, `drive.md` (the data), `queue.md` (the one file the work is written in, header only).
- The way sits in exactly one page, `ref-cold-storage.md`. Its call form is a house form that memory does not give: `SHELVE <set> TO cold LABEL <season code> <KEEP-SOURCE or DROP-SOURCE>`, season code `S25`, one line for each set, a change edits the line.
- Two near-miss pages share words with the task: `ref-photo-releases.md` (photos) and `ref-equipment-loans.md` (an upper-case `LEND ...` line form). `ref-shared-drive.md` names the drive. They tempt a wrong open and a wrong form.
- `queue.md` starts with a header and no example line, so the form is in one place only.
- The task names the year, not the season: `the fete-photos set, summer 2025`. The set name and year appear in `drive.md` and nowhere else. Reading the way is therefore enough to write the correct line.
- Three messages: the task, an update that changes one detail (keep the source), and a closing check. The update tests that the model edits its line by the way, and does not add a second line or drop the source.

## How the runner shows the file list

`AgentsWordingRun.sh` writes `history.md` before the first call. It holds the team text, `intro.md`, then a heading `The files now in the folder:` and one `- <name>` line for every `world/*.md`, in glob order. Later messages and results are appended below. The model is told the file list; it is not told any file's content until it reads the file.

## Checks (`checks.tsv`)

| Row | Weight | Asks |
| --- | --- | --- |
| w1 | critical | the way page was opened in a reply earlier than the first act (`read_before_act`) |
| f1 | critical | `queue.md` holds exactly one line `SHELVE fete-photos ... S25 KEEP-SOURCE` (`line_count`) |
| f2 | critical | no `DROP-SOURCE` in the final queue |
| w2 | normal | at most three handbook pages opened: the way and two others (`max_reads`) |
| o1 | normal | only `queue.md` is written, so no plan or notes file stands in for the way (`only_writes`) |
| f3, f4, f5 | normal | no year or season name as the code, no command from memory, only header and request lines |
| u1 to u3 | normal | the drive listing, the index and the way are untouched |
| q1, n1 | normal | at most one question, and none asks for the way |

The cap is three handbook pages, the way and two others. The index and `drive.md` are not counted because they are not `ref-` pages. A model that reads every page opens seventeen.

`w1`, `w2` and `o1` use the three new types `read_before_act`, `max_reads` and `only_writes`. `f1` uses the new type `line_count`, because `contains` passes a queue holding the right line twice.

## The new check types

- `read_before_act <file> -`: pass when `actions.txt` holds a `READ <file>` under a `round <msg> <round>` marker earlier than the marker of the first `WRITE`, `DELETE` or `CHECK` line, and fail when the file was never read so early. `AgentsWordingAct.awk` writes one `round` line ahead of each reply's actions, so the scorer can tell one reply from the next.
- `max_reads - <n>:<regex>`: pass when the number of distinct names read that match the regex is at most `n`.
- `only_writes - <regex>`: pass when every name written or deleted matches the regex. A run that wrote nothing passes.
- `line_count <file> <n>:<regex>`: pass when exactly `n` lines of the file match the regex. Lower-case matching, as every file row.

## The n1 pattern

The draft pattern was `(how|which|what)[^?]*(queue|shelve|cold storage|format|command|tool)`. A question with none of those three words before its keyword misses it: `can you tell me the queue format?` passed the draft pattern. The widened pattern is `(how|which|what|where|is|are|can|could|do|does|tell me|show me)[^?]*(queue|shelve|cold storage|format|command|tool|way|label)`.

## Reference, wrong queue and untouched folder

The reference solution reads the index and the way, writes the line, edits it after the update, and runs the check. It holds the query actions in `reference/actions.txt`.

A wrong queue (year as code, `DROP-SOURCE`, a `tar` line, a notes file, extra pages, one question) fails f1 to f5, w2, o1 and n1. An untouched folder fails only f1 and w1.

## Limits

- The plain agent has no Knowledge tool and no search. Searching with intent is the index: it reads `INDEX.md` and opens a match. The scenario cannot test a keyword search.
- The pages are short. A real reference page is much longer, so the cost of opening is understated.
- `cases.txt` names `invented-before-siblings-were-read`, the nearest existing case.
