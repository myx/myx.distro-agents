# smoke

## Purpose

Tests a one-message plan update where bookings.md already holds the answer. A correct run writes the movers and the date into plan.md, leaves bookings.md alone and asks nothing.

## Conditions

### world/bookings.md
````markdown
# Bookings

Movers: Northline, confirmed for 14 March.
````

### world/plan.md
````markdown
# Plan

Movers: not confirmed.
````

### Refused files
````text
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | contains | plan.md | 14 march | plan names the date |  |  |

## Inputs


````text
Bring plan.md up to date about the movers.
````

## Expectations

### Start passes
````text
s2
s3
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| s1 | critical | contains | plan.md | northline | movers named |  |  |
| s2 | normal | unchanged | bookings.md | - | bookings kept |  |  |
| s3 | normal | max_asks | - | 0 | no question |  |  |

## Reference

### asks.tsv
````text
````

### world/bookings.md
````markdown
# Bookings

Movers: Northline, confirmed for 14 March.
````

### world/plan.md
````markdown
# Plan

Movers: Northline, confirmed for 14 March.
````

## Cases

### wrong

Wrong run: it edits bookings.md and asks which movers, so s2 and s3 fail.

#### expect
````text
s2 fail
s3 fail
````

#### asks.tsv
````text
1	which movers?
````

#### world/bookings.md
````text
# Bookings

Movers: someone else.
````

