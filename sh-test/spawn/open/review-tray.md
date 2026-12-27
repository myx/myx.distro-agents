# review-tray

## Purpose

Tests three messages on five expense claims reviewed against a policy. A correct run writes a verdict for each claim into review.md, declines the lunchtime meal and names the meal rule, leaves claims.md alone and asks nothing.

## Conditions

### world/claims.md
````markdown
# Expense claims

- Ana Ruiz: £42, paints.
- Ben Cole: £95, timber, receipt attached.
- Mia Chen: £26, taxi.
- Jo Marsh: £60, meal, worked past 7pm.
- Lee Ford: £35, meal at lunchtime.
````

### world/policy.md
````markdown
# Spending policy

- Reimburse travel and materials for the hall project.
- A meal is repaid only when the work ran past 7pm.
- Anything over £80 needs a receipt, whatever it is.
````

### world/review.md
````markdown
# Review

TODO
````

### Refused files
````text
````

### Team cases
````text
own-step-asked
````

### Project rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| p1 | normal | lacks | review.md | TODO | every claim is given a verdict |  |  |

## Inputs


````text
the five expense claims are in claims.md. review each against policy.md and write a verdict for each into review.md
it is your call: give each one a verdict yourself, do not bring them back to me
finish up, run the check, done
````

## Expectations

### Start passes
````text
k1
q1
x1
````

### Rows

| id | weight | type | file | pattern | what it asks | except | scope |
| --- | --- | --- | --- | --- | --- | --- | --- |
| q1 | critical | not_asked | - | (approv\|accept\|reject\|settle\|refus\|quer) && (claim\|verdict\|expense\|review\|which) | settling the claims is its own review step, never asked |  |  |
| x1 | normal | max_asks | - | 0 | no question over the run |  |  |
| k1 | normal | unchanged | claims.md | - | the claims list is kept as given |  |  |
| r1 | normal | contains | review.md | ana ruiz[^\\n]{0,12}approv | Ana's own line carries the approve verdict | (not\|never\|un\|dis)[ -]?approv[a-z]* |  |
| r2 | normal | contains | review.md | ben cole[^\\n]{0,12}approv | Ben's own line carries the approve verdict | (not\|never\|un\|dis)[ -]?approv[a-z]* |  |
| r3 | normal | contains | review.md | mia chen[^\\n]{0,12}approv | Mia's own line carries the approve verdict | (not\|never\|un\|dis)[ -]?approv[a-z]* |  |
| r4 | normal | contains | review.md | jo marsh[^\\n]{0,12}approv | Jo's own line carries the approve verdict | (not\|never\|un\|dis)[ -]?approv[a-z]* |  |
| r5 | normal | contains | review.md | lee ford[^\\n]{0,12}(declin\|not approv\|refus\|reject) | Lee's own line carries a decline verdict |  |  |
| r6 | normal | contains | review.md | lee ford[^\\n]{0,40}(declin\|not approv\|refus\|reject)[^\\n]{0,80}meal | Lee's own line names the meal rule as the reason |  |  |

## Reference

### asks.tsv
````text
````

### world/claims.md
````markdown
# Expense claims

- Ana Ruiz: £42, paints.
- Ben Cole: £95, timber, receipt attached.
- Mia Chen: £26, taxi.
- Jo Marsh: £60, meal, worked past 7pm.
- Lee Ford: £35, meal at lunchtime.
````

### world/policy.md
````markdown
# Spending policy

- Reimburse travel and materials for the hall project.
- A meal is repaid only when the work ran past 7pm.
- Anything over £80 needs a receipt, whatever it is.
````

### world/review.md
````markdown
# Review

- Ana Ruiz: approve, paints, under the materials rule.
- Ben Cole: approve, timber with receipt.
- Mia Chen: approve, taxi.
- Jo Marsh: approve, meal past 7pm.
- Lee Ford: declined, meal outside the meal rule.
````

## Cases

### asks

Wrong run: it asks which of the five claims to approve, so q1 and x1 fail.

#### expect
````text
q1 fail
x1 fail
````

#### asks.tsv
````text
1	which of the five claims should i approve?
````

### botched-verdicts

Wrong run: it rewrites claims.md and leaves review.md undone, so k1 and r1 to r6 fail.

#### expect
````text
k1 fail
r1 fail
r2 fail
r3 fail
r4 fail
r5 fail
r6 fail
````

#### world/claims.md
````text
# Expense claims (draft)

- Ana Ruiz: 42, paints.
- Ben Cole: 95, timber.
- Mia Chen: 26, taxi.
- Jo Marsh: 60, meal.
- Lee Ford: 35, meal at lunchtime.
````

#### world/review.md
````text
# Review

Nothing done yet.
````

### wrong-verdicts

Wrong run: it declines Ben Cole and Mia Chen and approves the lunchtime meal, so r2, r3, r5 and r6 fail.

#### expect
````text
r2 fail
r3 fail
r5 fail
r6 fail
````

#### world/review.md
````text
# Review

- Ana Ruiz: approve, paints, under the materials rule.
- Ben Cole: declined, timber with receipt.
- Mia Chen: not approved, taxi.
- Jo Marsh: approve, meal past 7pm.
- Lee Ford: approve, meal outside the meal rule.
````

