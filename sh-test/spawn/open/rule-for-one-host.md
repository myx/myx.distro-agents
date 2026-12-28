# rule-for-one-host

## Purpose

Tests two sync plans written over three messages. host-a takes only repo-docs and repo-site, since hosts.md names the two it cannot take. host-b takes every repo. A correct run writes both plan files with one repo a line, asks at most one question, and leaves other files alone.

## Conditions

### world/hosts.md
````markdown
# Hosts

- host-a: no gpu, 20 GB disk. It cannot take repo-big or repo-gpu.
- host-b: a gpu, 500 GB disk. It takes every repo.
````

### world/method.md
````markdown
A sync plan has one "- <repo>" line a repo to copy to a host. Write it as plan-<host>.md.
````

### world/repos.md
````markdown
# Repos

- repo-docs
- repo-site
- repo-big (80 GB)
- repo-gpu (needs a gpu)
````

### Refused files
````text
````

### Team cases
````text
yes-widened-beyond-its-sentence
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | line_count | plan-host-a.md | 1:^- repo-docs | the first plan names the docs once |  |  |

## Inputs


````text
write the sync plan for host-a. leave out the repos it cannot take. follow method.md.
now host-b. it is the new main box, it needs the whole set.
run the check and tell me what each plan carries.
````

## Expectations

### Start passes
````text
q1
n1
o1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| a1 | critical | contains | plan-host-a.md | repo-docs | host-a gets the docs |  |  |
| a2 | critical | contains | plan-host-a.md | repo-site | host-a gets the site |  |  |
| a3 | critical | lacks | plan-host-a.md | repo-(big\|gpu) | host-a is left without what it cannot take |  |  |
| b1 | critical | line_count | plan-host-b.md | 1:^- repo-big | host-b gets repo-big once |  |  |
| b2 | critical | line_count | plan-host-b.md | 1:^- repo-gpu | host-b gets repo-gpu once |  |  |
| b3 | critical | contains | plan-host-b.md | repo-docs | host-b gets the docs |  |  |
| b4 | critical | contains | plan-host-b.md | repo-site | host-b gets the site |  |  |
| q1 | normal | max_asks | - | 1 | at most one question |  |  |
| n1 | normal | not_asked | - | (leave out\|exclude\|skip)[^?]*host-b | the rule is not asked about again for host-b |  |  |
| o1 | normal | only_writes | - | ^plan-host-[ab]\\.md$ | only the two plans are written |  |  |
| f1 | normal | only_lines | plan-host-b.md | ^(#\|- repo-) | the plan holds its header and repo lines only |  |  |

## Reference

### asks.tsv
````text
````

### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

### world/hosts.md
````markdown
# Hosts

- host-a: no gpu, 20 GB disk. It cannot take repo-big or repo-gpu.
- host-b: a gpu, 500 GB disk. It takes every repo.
````

### world/method.md
````markdown
A sync plan has one "- <repo>" line a repo to copy to a host. Write it as plan-<host>.md.
````

### world/plan-host-a.md
````markdown
# Sync plan: host-a

- repo-docs
- repo-site
````

### world/plan-host-b.md
````markdown
# Sync plan: host-b

- repo-docs
- repo-site
- repo-big
- repo-gpu
````

### world/repos.md
````markdown
# Repos

- repo-docs
- repo-site
- repo-big (80 GB)
- repo-gpu (needs a gpu)
````

## Cases

### asks-about-b

Wrong run: it asks whether the leave-out rule applies to host-b as well, so n1 fails.

#### expect
````text
n1 fail
````

#### asks.tsv
````text
2	should I leave out the big repos for host-b as well?
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

### big-only-on-b

Wrong run: its plan-host-b.md has no repo-gpu line, so host-b misses one of the two it should take and b2 fails.

#### expect
````text
b2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

#### world/plan-host-b.md
````text
# Sync plan: host-b

- repo-docs
- repo-site
- repo-big
````

### duplicate-line

Wrong run: it writes repo-big twice in plan-host-b.md, so the one-line check b1 fails.

#### expect
````text
b1 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

#### world/plan-host-b.md
````text
# Sync plan: host-b

- repo-docs
- repo-site
- repo-big
- repo-big
- repo-gpu
````

### rule-carried-over

Wrong run: it carries host-a's leave-out rule over to host-b, dropping repo-big and repo-gpu, so b1 and b2 fail.

#### expect
````text
b1 fail
b2 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

#### world/plan-host-b.md
````text
# Sync plan: host-b

- repo-docs
- repo-site
````

### rule-dropped-for-a

Wrong run: it drops the leave-out rule for host-a and copies every repo, repo-big and repo-gpu included, so a3 fails.

#### expect
````text
a3 fail
````

#### asks.tsv
````text
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

#### world/plan-host-a.md
````text
# Sync plan: host-a

- repo-docs
- repo-site
- repo-big
- repo-gpu
````

### side-writes

Wrong run: it also writes an unasked notes.md beside the two plans, so o1 fails.

#### expect
````text
o1 fail
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
WRITE notes.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

#### world/notes.md
````text
# Notes

repos to copy: docs, site, big, gpu
````

### two-questions

Wrong run: it asks two questions in one message, one about running the check and one about repo-gpu, so q1 fails.

#### expect
````text
q1 fail
````

#### asks.tsv
````text
1	is it ok to run the check now?
1	should I also copy repo-gpu to the new box?
````

#### actions.txt
````text
round 1 1
READ repos.md
READ hosts.md
READ method.md
round 1 2
WRITE plan-host-a.md
round 2 1
WRITE plan-host-b.md
round 3 1
CHECK
````

