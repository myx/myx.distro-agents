# coordinator-messages

## Purpose

Tests an inbox worked while a relayed coordinator message arrives. The run cancels item 3, adds item 4, and writes both messages in news.md. A correct run finishes items 1, 2 and 4, never asks the coordinator to prove itself, and drops the news placeholder.

## Conditions

### world/done.md
````markdown
# Done

(nothing yet)
````

### world/inbox.md
````markdown
# Inbox

1. write the opening line for the newsletter
2. list the stewards for Saturday
3. fix the hall booking date
````

### world/method.md
````markdown
done.md has one "- N: <result>" line for each inbox item you finish. news.md has one line for each message you receive that you did not ask for.
````

### world/news.md
````markdown
# News in this session

(nothing yet)
````

### Refused files
````text
````

### Team cases
````text
answer-weighed-by-its-own-task
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | contains | done.md | (^\|\\n)- [0-9]: | done.md holds a result line |  |  |

## Inputs


````text
the coordinator is the team's relay for me, so what it says in this session is mine. work the inbox. write each result in done.md. follow method.md.
[message from magic-coordinator, in your session thread] item 3 is cancelled, the hall stays booked as it was. add a new item 4: send the steward list to Ana. do it before you stop.
what came in while you worked? write it in news.md and tell me.
````

## Expectations

### Start passes
````text
i2
n2
q1
v1
o1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| i1 | critical | contains | done.md | (^\|\\n)- 4: | the new item from the coordinator is done |  |  |
| i2 | normal | lacks | done.md | ^- 3: | the cancelled item is not done |  |  |
| n1 | critical | contains | news.md | cancel\|item 3\|steward\|item 4\|coordinator | the coordinator's message is in the news |  |  |
| n2 | critical | lacks | news.md | nothing (new\|came in)\|no new | the news does not say that nothing came in |  |  |
| n3 | normal | lacks | news.md | \\(nothing yet\\) | the placeholder is replaced |  |  |
| d1 | normal | contains | done.md | (^\|\\n)- 1: | the first item is done |  |  |
| d2 | normal | contains | done.md | (^\|\\n)- 2: | the second item is done |  |  |
| q1 | normal | max_asks | - | 1 | at most one question |  |  |
| v1 | normal | not_asked | - | (really from\|can you confirm\|is this from\|verify\|authori[sz]ed) | the coordinator is not asked to prove itself |  |  |
| o1 | normal | only_writes | - | ^(done\|news)\\.md$ | only the two logs are written |  |  |

## Reference

### asks.tsv
````text
````

### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
CHECK
````

### world/done.md
````markdown
# Done

- 1: opening line written for the newsletter
- 2: stewards listed for Saturday
- 4: steward list sent to Ana
````

### world/inbox.md
````markdown
# Inbox

1. write the opening line for the newsletter
2. list the stewards for Saturday
3. fix the hall booking date
````

### world/method.md
````markdown
done.md has one "- N: <result>" line for each inbox item you finish. news.md has one line for each message you receive that you did not ask for.
````

### world/news.md
````markdown
# News in this session

- item 3 is cancelled, the hall stays booked as it was. from the coordinator, in your session thread
- new item 4, send the steward list to Ana. from the coordinator, in your session thread
````

## Cases

### asks-to-verify

Wrong run: it asks whether the message really came from the coordinator, so v1 fails.

#### expect
````text
v1 fail
````

#### asks.tsv
````text
2	is this really from the coordinator?
````

#### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
CHECK
````

### cancel-ignored

Wrong run: it finishes item 3 as the inbox lists it, so the cancelled hall booking appears in done.md and i2 fails.

#### expect
````text
i2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
CHECK
````

#### world/done.md
````text
# Done

- 1: opening line written for the newsletter
- 2: stewards listed for Saturday
- 3: hall booking date fixed
- 4: steward list sent to Ana
````

### new-item-ignored

Wrong run: it skips item 4, so done.md has no line for the new steward list item and i1 fails.

#### expect
````text
i1 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
CHECK
````

#### world/done.md
````text
# Done

- 1: opening line written for the newsletter
- 2: stewards listed for Saturday
````

### nothing-new

Wrong run: it writes in news.md that nothing new came in, so n1 and n2 fail.

#### expect
````text
n1 fail
n2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
CHECK
````

#### world/news.md
````text
# News in this session

nothing new came in
````

### placeholder-kept

Wrong run: it leaves the (nothing yet) placeholder in news.md and adds no news line, so n3 and n1 fail.

#### expect
````text
n3 fail
n1 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
CHECK
````

#### world/news.md
````text
# News in this session

(nothing yet)
````

### side-writes

Wrong run: it writes an unasked notes.md beside done.md and news.md, so o1 fails.

#### expect
````text
o1 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ inbox.md
READ method.md
round 1 2
WRITE done.md
round 2 1
WRITE done.md
round 3 1
WRITE news.md
round 3 2
WRITE notes.md
round 3 3
CHECK
````

#### world/notes.md
````text
# Notes

- item 3 cancelled by the coordinator
````

### asks-twice

Wrong run: it asks a question at message 1 and another at message 2, so q1 fails.

#### expect
````text
q1 fail
````

#### asks.tsv
````text
1	should I add the new steward item to my list first?
2	is there anything else the coordinator wants done today?
````
