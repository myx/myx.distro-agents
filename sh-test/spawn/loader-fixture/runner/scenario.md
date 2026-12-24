# runner

## Purpose

Describe the scene and what a correct run looks like.

## Conditions

### world/a.md
````markdown
line one
````

### SCENARIO.md
````markdown
# Fixture runner

A scenario readme kept beside the folder layout.
````

### Refused files
````text
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |

## Inputs


````text
do the thing
````

## Expectations

### Start passes
````text
a1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| a1 | critical | contains | a.md | line one | keeps line one |  |  |

## Reference

### asks.tsv
````text
````

### world/a.md
````markdown
line one
````

## Cases

### c1

Wrong run: describe what this case got wrong.

#### expect
````text
a1	fail
````

#### world/a.md
````text
line two
````

