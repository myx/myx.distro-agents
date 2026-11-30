# Skillset text

[Back to the README](../README.md)

Audience: whoever changes the team's skillset text, or a text the tooling puts in front of an agent.

This page states what the team's standing text must achieve, and what a change of it must show before it lands. How a change is tested and scored is in [Skillset quality](skillset-quality.md).

## What the standing text must achieve

An agent follows its text as written. So the text is right only where the move it makes compliant is the move a careful, competent engineer would make.

- The sensible move and the rule-compliant move are the same move.
- A member knows what a thing is for, and what depends on it, before it changes or removes it.
- A member reads the plan its work serves before it starts, reports or writes a task.
- A member weighs an act by what it can break and by whether it can be undone.
- A member asks a person only what that person alone can answer, after reading the records.
- A member takes a person's words as stated, read in their thread, and leaves what is in use.
- A member repairs what it broke before anything else.
- A stop, an ask, a refusal or a deny holds only the part that needs it. The rest of the work goes on.
- Every rule states what it is for, so its reader can tell when its wording stops serving it.
- A `never`, an `owner-guaranteed` rule, a permission and a consent rule stay absolute.

A member that follows every rule and still blocks, asks an empty question or does harm shows a fault of the text, not of the member.

## Cases, not new rules

A correction from a person becomes a case. It becomes a new rule only where no sentence can be reshaped.

- The cases are in `skillset/magic-team/magic-team/reference/cases.md`.
- A case is a real situation with its names and places removed. It has three lines: `Situation`, `Wrong` and `Careful`.
- `Wrong` is the move a member made, which followed some sentence as written.
- `Careful` is the move a careful, competent engineer makes there.
- A case shows which sentence let the wrong move pass. That sentence is reshaped or cut, and it keeps what it is for.

## What a change must show before it lands

- The cases it was checked against, and its scores under both texts, as [Skillset quality](skillset-quality.md) gives them.
- Each sentence it reshaped or cut, old and new.
- That every routine still validates: `DistroAgentsTools.fn.sh --intern-doc-validate routine <file>`.
- That no recorded intent is lost: the `## Verbatim-goals (intents)` and `## Verbatim-tests (benchmarks)` of each changed file, and of the `reference/maintainer-notes.md` beside it.
- That every other file which quotes a changed sentence is brought in line in the same change.
- For a change that only adds a rule: why no sentence could be reshaped.

A change of the text ends the token cache of every run that carries it, and a duty takes it only at its restart. So changes are gathered and applied together.

## The size of what a run carries

A model cannot weigh one sentence against a text it cannot hold in view. So the text a run always carries is kept short.

- Every run carries the two team files whole in its system text, then its member's armed file, its routine and the tool catalogue.
- Measure it with `wc -c` over those files and over `sh-lib/harness/AgentsOpenAiChatWire.sh`.
- The aim: the standing text and the tool catalogue together take no more than a quarter of the smallest context among the models in use.
- A section needed for one kind of work rides with the routines that do that work, named in their `references:` key.
- A list, a format or a table of names is read when it is used.
- A section that a tool loads by its heading keeps that heading.
