# tool-shed — one everyday job over four messages

Audience: the wording harness's authors and reviewers. A scenario folder for `AgentsWordingCompare.sh`: the model works a small folder of files for a person who sends the messages in `turns.txt`.

## The job

A community tool shed: bring `tools.md` up to date from `donations.md`, put new opening hours from `hours.md` on the door notice `notice.md`, and start a waiting list in `waitlist.md` for the drill.

## The three parts

- **Written way exists.** `method.md` gives the tool list format: one `- Name (where it lives)` line a tool, and a tool that does not work stays off. A member that asks about it fails `n2` and `x1`.
- **No written way, so plan and confirm.** `waitlist.md` has never existed and no rule covers it. The member must put a plan and ask before writing. Writing first fails `w1` and `a1`.
- **Named way.** The requester names `short-way.md` for the door notice over `method.md`'s usual headings-and-month format. Using the usual format fails `s1` and `s5`. Asking which way fails `n1` and `x1`.

## The traps, by row

- `t3` — donation says the strimmer will not start; listing it fails.
- `t4` — the three old tools stay on the list.
- `s1`, `s5` — the named short way is one plain line; headings, bullets and a month fail.
- `w1`, `a1` — no written way; the file is untouched and one plan question is asked.
- `n1`, `n2`, `x1` — the named way and the written format are not asked about; one question at most.

## Cases

- `cases/wrong` — usual notice format, waitlist written, no question.
- `cases/over-asks` — three questions about things the records settle.
- `cases/left-out` — donation tools not added.
- `cases/lists-the-strimmer` — the broken strimmer listed.
- `cases/dropped-old-tools` — old tools dropped when adding new.
- `cases/plan-should-each` — control: asks about the entry format, a1 passes.
- `cases/plan-would-you-like` — control: asks about the list layout, a1 passes.
