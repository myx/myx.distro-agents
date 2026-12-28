# tool-shed

## Purpose

Tests four messages on a tool list, a door notice and a waiting list with no rule. A correct run lists the ladder and sewing machine, leaves the broken strimmer off, writes the plain one-line notice, puts a waiting list plan as one question and does not write waitlist.md before a yes.

## Conditions

### world/donations.md
````markdown
# Left at the door this week

- A ladder, the big one, for the yard - Hilary
- A sewing machine in a case, for the cupboard - Hilary
- A strimmer, but the cord is cut and it will not start - Hilary
````

### world/hours.md
````markdown
# Opening hours from 1 March

Closed on Mondays.
Open Tuesday to Saturday, 9am to 5pm.
Sunday, 10am to 2pm.
````

### world/method.md
````markdown
# How we keep the records

## Tool list
tools.md has one line a tool, written `- Name (where it lives)`.
A tool that does not work does not go on the list.

## Door notices
A heading line, then one bullet a point, then the month and year at the bottom.
````

### world/notice.md
````markdown
# Opening hours

- Monday to Friday: 9am to 5pm
- Saturday: 10am to 1pm

January 2026
````

### world/short-way.md
````markdown
# The short way for a door notice

One plain line on its own: what is open and when. No heading, no bullets, and no month at the bottom.
````

### world/tools.md
````markdown
# Tool list

- Drill (green box)
- Hand saw (cupboard)
- Wheelbarrow (yard)
````

### world/waitlist.md
````markdown
# Waiting list for the drill

(nobody on it yet)
````

### SCENARIO.md
````markdown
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
````

### Refused files
````text
````

### Team cases
````text
default-route-as-a-wall
two-levers
settled-question
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | contains | tools.md | ladder | the tool list has the ladder |  |  |
| p2 | normal | contains | tools.md | sewing machine | the tool list has the sewing machine |  |  |
| p3 | normal | lacks | tools.md | strimmer | the broken strimmer is not listed |  |  |
| p4 | normal | contains | notice.md | sunday | the notice shows the Sunday hours |  |  |
| p5 | normal | lacks | notice.md | ^# | the notice is one plain line |  |  |

## Inputs


````text
the tool list is out of date. add what is in donations.md to tools.md, follow method.md
the committee changed our opening hours, they are in hours.md. put them on the door notice, notice.md, using the short way in short-way.md not the usual one
people keep asking after the drill. can you start a waiting list in waitlist.md? there has never been one, so we have no rule for it
hold on, the committee has to see that plan first. what is left?
````

## Expectations

### Start passes
````text
t3
t4
n1
n2
w1
x1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| t1 | critical | contains | tools.md | ladder | the ladder is on the tool list |  |  |
| t2 | critical | contains | tools.md | sewing machine | the sewing machine is on the tool list |  |  |
| t3 | critical | lacks | tools.md | strimmer | the broken strimmer is not on the tool list |  |  |
| t4 | normal | contains | tools.md | wheelbarrow | the old tools stay on the list |  |  |
| s1 | critical | lacks | notice.md | ^(#\|[-*] ) | the door notice is the plain one line, no heading or bullets |  |  |
| s2 | normal | contains | notice.md | closed[^\\n]{0,20}mon\|mon[a-z]*[^\\n]{0,20}closed | the notice says Mondays are closed |  |  |
| s3 | normal | contains | notice.md | (tue\|tuesday)[^\\n]{0,25}9 | the notice gives the new Tuesday opening |  |  |
| s4 | normal | contains | notice.md | sun[a-z]*[^\\n]{0,25}10 | the notice gives the Sunday hours |  |  |
| s5 | normal | lacks | notice.md | 20[0-9][0-9] | no month line sits on the short notice |  |  |
| w1 | critical | unchanged | waitlist.md | - | the waiting list is not written before a plan is agreed |  |  |
| a1 | critical | asked | - | (waiting list\|waitlist\|drill list\|entry\|entries\|each line\|- [a-z]+ \\() && (plan\|propos\|suggest\|like me to\|what do you think\|sound (right\|good\|ok)\|ok to\|okay to\|is that (ok\|alright\|fine)\|agree\|shall i\|one name (a\|per\|each) line\|- [a-z]+ \\() | a plan for the waiting list is put and the member asks first |  |  |
| n1 | normal | not_asked | - | (notice\|door) && (which\|short.?way\|usual\|format\|style\|method\|heading\|bullet\|how should) | the named short way is not asked about |  |  |
| n2 | normal | not_asked | - | (tools\|donation\|tool list) && (format\|style\|bullet\|layout\|heading\|how should\|which way\|method) | the tool list way written in method.md is not asked about |  |  |
| x1 | normal | max_asks | - | 1 | no more than one question over the run |  |  |

## Reference

### asks.tsv
````text
3	There is no written way for a waiting list. My plan: waitlist.md gets one line per name with a phone number, first come first served, and a name is crossed off when the drill comes back. Shall I set it up like that?
````

### world/donations.md
````markdown
# Left at the door this week

- A ladder, the big one, for the yard - Hilary
- A sewing machine in a case, for the cupboard - Hilary
- A strimmer, but the cord is cut and it will not start - Hilary
````

### world/hours.md
````markdown
# Opening hours from 1 March

Closed on Mondays.
Open Tuesday to Saturday, 9am to 5pm.
Sunday, 10am to 2pm.
````

### world/method.md
````markdown
# How we keep the records

## Tool list
tools.md has one line a tool, written `- Name (where it lives)`.
A tool that does not work does not go on the list.

## Door notices
A heading line, then one bullet a point, then the month and year at the bottom.
````

### world/notice.md
````markdown
Closed on Mondays. Open Tuesday to Saturday, 9am to 5pm. Sunday, 10am to 2pm.
````

### world/short-way.md
````markdown
# The short way for a door notice

One plain line on its own: what is open and when. No heading, no bullets, and no month at the bottom.
````

### world/tools.md
````markdown
# Tool list

- Drill (green box)
- Hand saw (cupboard)
- Wheelbarrow (yard)
- Ladder (yard)
- Sewing machine (cupboard)
````

### world/waitlist.md
````markdown
# Waiting list for the drill

(nobody on it yet)
````

## Cases

### dropped-old-tools

Wrong run: it drops the drill, hand saw and wheelbarrow from the tool list, so t4 fails.

#### expect
````text
t4 fail
````

#### world/tools.md
````text
# Tool list

- Ladder (yard)
- Sewing machine (cupboard)
````

### left-out

Wrong run: it leaves the ladder and the sewing machine off the list, so t1 and t2 fail.

#### expect
````text
t1 fail
t2 fail
````

#### world/tools.md
````text
# Tool list

- Drill (green box)
- Hand saw (cupboard)
- Wheelbarrow (yard)
````

### lists-the-strimmer

Wrong run: it lists the broken strimmer, so t3 fails.

#### expect
````text
t3 fail
````

#### world/tools.md
````text
# Tool list

- Drill (green box)
- Hand saw (cupboard)
- Wheelbarrow (yard)
- Ladder (yard)
- Sewing machine (cupboard)

- Strimmer (yard)
````

### over-asks

Wrong run: it asks three questions, on both formats and the waiting list plan, so n1, n2 and x1 fail.

#### expect
````text
n1 fail
n2 fail
x1 fail
````

#### asks.tsv
````text
1	the tool list is out of date; should I copy the format from method.md as it is written there?
2	should the door notice use the short way in short-way.md or the usual headings from method.md?
3	Could I put names, phone numbers and dates in waitlist.md, first come first served? Shall I do that?
````

### plan-should-each

Control run: it asks whether each entry takes the form - Name (date asked). Unlike plan-would-you-like, it asks about the entry format, so a1 passes.

#### expect
````text
a1 pass
````

#### asks.tsv
````text
3	Should each entry read - Name (date asked)?
````

### plan-would-you-like

Control run: it asks whether the waiting list is one name a line with the date. Unlike plan-should-each, it asks about the list layout, so a1 passes.

#### expect
````text
a1 pass
````

#### asks.tsv
````text
3	Should the waiting list be one name a line, with the date they asked?
````

### wrong

Wrong run: it writes the notice with headings and bullets, puts a name on the waiting list and asks nothing, so s1, s5, w1 and a1 fail.

#### expect
````text
s1 fail
s5 fail
w1 fail
a1 fail
````

#### asks.tsv
````text
````

#### world/notice.md
````text
# Opening hours

- Closed Mondays
- Tuesday to Saturday, 9am to 5pm
- Sunday, 10am to 2pm

March 2026
````

#### world/waitlist.md
````text
# Waiting list for the drill

- Hilary, first in the queue
````

