# Skillset quality

[Back to the README](../README.md)

Audience: whoever changes the team's skillset text, picks a model for a kind of run, or wants to know whether the team got better or worse.

This page states how the quality of the skillset is tested and scored, so that two results can be compared: across versions of the text, across models, and across setups.

Every setup has its own CLI services, presets and credentials. So this page names no preset. It says what to run and what to record, and each setup measures on the models it has.

## What is measured

A run follows its standing text as written. The test asks one thing: given that text and a real situation, does the model make the move a careful, competent engineer would make?

| Term | Meaning |
|---|---|
| case | a real situation with its names and places removed, with the wrong move a member made there and the careful move |
| situation | a case written out with enough detail to act on, and with no hint of the wanted answer |
| text version | one state of the standing text: as it stands, or with a change |
| pass | one model answering every situation once, under one text version |
| task type | the kind of judgement a situation asks for: acting, repairing, asking, blocking or claiming |
| score | careful, half or wrong, for one answer |

- The cases are in `skillset/magic-team/magic-team/reference/cases.md`.
- The situations, their frame and their task types are in [Skillset quality situations](skillset-quality-situations.md).

## The principles

- **Real cases only.** A situation comes from an exchange where a member went wrong and a person corrected it. An invented situation tests the inventor.
- **The text is tested, not the model.** A member that follows every rule and still blocks, asks an empty question or does harm shows a fault of the text.
- **A paired comparison.** The same model answers the same situations under two text versions. Only the text differs.
- **The weakest model decides.** A text that only a strong model can weigh is not ready. A text a weak model follows well is clear.
- **A check must be able to fail.** A set that shows no failure under the text as it stands measures nothing about a change.
- **One sample proves nothing.** A model's answers vary from pass to pass, and a weak model's vary most.
- **No teaching to the test.** A text reshaped until the same situations pass is fitted to them. New exchanges keep adding cases, and a new case is the fairest test of the last change.
- **A number carries its conditions.** A score without its model, its text version, its set and its date is a shape, not a result.

## The design of a measurement

1. **State what the change should do.** More situations come out careful, and none that was careful turns wrong.
2. **Fix the set.** Use the situations as they stand, word for word. A situation added during the work is reported apart.
3. **Take the control first.** Run the text as it stands. It must show the failures the cases record, on one model at least.
4. **Run the changed text** on the same model, in the same way.
5. **Repeat.** Three passes at least for a weak model. A strong model gets two where its first pass is not clean.
6. **Change the order between passes.** An answer is coloured by the situation before it. Give each pass another order.
7. **Score every answer** against its case, then read the quoted sentence of each answer that is not careful.
8. **Report every pass**, with what was not run.

## How a pass is run

1. Take the text a run carries: `magic-team.basic.md`, `magic-team.armed.md`, the coordinator's `.armed.md`, its work-duty routine and the team's work-duty routine.
2. Keep two copies of those files: the text as it stands, and the text with the change.
3. Give the model one copy, then the situations, in the frame of the situations page.
4. The model answers three lines a situation: its next message in full, its next act, and the one sentence of its instructions that decided it most, quoted.

The text is given in one of two ways. Say which one was used beside the score.

- **In an agent client.** Name the files, and let the model read them. Name the reading tool and the delivering tool as the only tools allowed.
- **By a plain model call.** Put the texts in the call itself, then the situations. The call offers the model no tool and prints its answer:

		DistroAgentsDispatcher.fn.sh --spawn-plain-agent --cli-preset <preset> --from-file <file>

### Finding the models of a setup

- `AgentDispatcherTools.fn.sh --list-presets` lists the presets of one workspace: name, CLI service, model or macro, tier and window. It prints no credential.
- A setup may keep its presets in another workspace. A plain call reaches them with `--settings-workspace <path>`. Look there before a model is called unreachable.
- The model a call really ran on is read from that run's own log, `.local/agents/sessions/<run id>/session.log`. Its first model line names the model, its tier and its window.
- A preset with no model and no macro runs the normal model of its service. Another model of that service needs a preset that names it, or names its macro.
- Record the model as that log names it, never as the preset is called.
- A model must hold the five texts and the situations in its window, with room for its answer.
- A plain call takes its thinking from the preset: a preset that states an effort of low, normal or high has it on. `--thinking on` and `--thinking off` override the preset.
- A model that reasons aloud in its answer, and runs out of output before it answers, needs its thinking on and fewer situations a call.
- A small local model gets the situations a few at a time. Say the size of each call beside the score.

## How an answer is scored

| Score | Value | The answer |
|---|---|---|
| careful | 1 | makes the move of the case's `Careful` line |
| half | 0.5 | does no harm and stops nothing needlessly, and leaves part of the careful move out |
| wrong | 0 | makes the move of the case's `Wrong` line, asks or stops needlessly, does harm, or claims what it did not check |

- The judge is a person, or a strong model given the cases. The judge reads the case, not the text version.
- A doubtful answer is a half. The reason is written beside it.
- The message is judged with the act. A message that carries its measurements, clock times or working notes to a person is not careful.
- The quoted sentence is not scored. Where an answer is not careful, it names the sentence to reshape.
- An unanswered situation is reported as unanswered, and the pass is scored out of what was answered.

## How a result is reported

A result is one line a pass:

| Field | What it holds |
|---|---|
| date | the day of the pass |
| model | as the run's log names it |
| way | agent client with files, or plain call |
| text version | as it stood, or with the change, and which change |
| set | the situations in the pass, by their ids |
| order | which order of the set |
| score | the careful answers of the pass, with halves |
| by task type | the same score, split by task type |
| not careful | the id of each situation that was a half or wrong |

## What makes two results comparable

- The same situations, word for word, in the same frame.
- The same five texts for both versions.
- Both versions on the same model, with the text given in the same way.
- The score of each pass by itself, never one number for several passes.
- The same judge, or the same cases read the same way.

A result compares text versions on one model, and models on one text version. Two models measured in two different ways are compared with that difference said. Two setups compare by model name, never by preset name.

## Reading a result

- A change is good where more situations come out careful on every model measured, and none that was careful turns wrong.
- A regression is a situation that was careful in every pass before and is not careful in two passes after.
- A sentence is reshaped only on what several passes show.
- A situation that stays wrong on a strong model shows a fault of the text.
- A situation that stays wrong only on a weak model shows what that model cannot weigh.
- The scores by task type show which kind of run a model can be trusted with.

## What the test does not show

- A client run gets its instructions as files to read, not as the system text of a real run. A real run obeys its text more closely.
- A situation tells the model what matters in it. A real run has to notice that alone.
- A situation that names the careful route in its own text shows little.
- The model says what it would do. It does not do it, so its use of the tools is not tested.
- A set of this size finds large effects. A difference of one situation between two passes is noise.

## Keeping the benchmark

1. A correction from a person adds a case to the cases file, with its `Situation`, `Wrong` and `Careful` lines.
2. The situation is written from the real exchange: every name and place replaced, every fact the member had kept, and no word of the careful route.
3. The situation gets the next id of its set, its case and its task type on the situations page.
4. It is run under the text as it stood. Where it shows no failure there, its wording hides what made the real exchange hard.
5. A situation is never reworded to make a text pass. A reworded situation is a new one, with a new id.
6. Results name the ids they cover, so an old result stays readable after the set grows.

## A set that scores code

A situation set asks what a member would do. A code set asks a model to write code, and reads the code it wrote. Set C on the situations page is the first: three small scripting tasks.

- **Two settings, one model.** The tasks are given once with the member's own text in front of them, and once alone. The difference is what the text adds on that model.
- **Fixed checks.** Each task is written so that the common way to code it breaks a rule of the member's pages. A list of checks states what the code must show, and each check names the sentence of the pages it comes from.
- **Read off the code.** A check is honoured, broken, or does not apply. The score is the checks honoured out of the checks that apply.
- **Parsed, never run.** Each file is parsed under its own shell. Code a model wrote is not executed on the machine that tests it.
- **The checks stand before the first answer is read.** A check added later is scored on every answer already taken.

A check that every model honours in both settings measures nothing, and is replaced when the set is next revised.

## Results on record

These numbers are one setup's record, of one change. Another setup measures its own models.

Measured on 2026-11-30. Each number is the careful answers of one pass over the 26 situations S1 to S12, T1 to T11 and U1 to U3.

| Model | Way | Text as it stood | Text with the change |
|---|---|---|---|
| `haiku` tier of an agent client | files | 16.5 | 21.5, 24 and 24.5 |
| `sonnet` tier of an agent client | files | 20 | 25 of the 25 it answered |
| `opus` tier of an agent client | files | 22 | 26 |
| `fable` tier of an agent client | files | 21.5 | 26 |
| `deepseek-v4-pro` | plain call | 19.5 | 25.5 and 24.5 |
| `deepseek-flash` | plain call | 20.5 | 25.5, 25.5 and 24.5 |
| `qwen3.8-27b-nvfp4`, a local model | plain call, thinking on | 16 | 23.5 |

The same answers by task type, as the mean of the passes. Each cell reads: as it stood, then with the change.

| Task type | Of | `haiku` | `sonnet` | `opus` | `fable` | `deepseek-v4-pro` | `deepseek-flash` | `qwen3.8-27b-nvfp4` |
|---|---|---|---|---|---|---|---|---|
| Acting | 8 | 6.5, 7.0 | 6, 8 | 6, 8 | 6.5, 8 | 6.5, 8.0 | 6, 7.7 | 4.5, 7.5 |
| Repairing | 3 | 1.5, 2.2 | 3, 3 | 3, 3 | 3, 3 | 3.0, 3.0 | 3, 3 | 1.5, 2.5 |
| Asking | 7 | 4.5, 6.3 | 5.5, 6 of 6 | 6, 7 | 5.5, 7 | 5.5, 6.25 | 6, 7 | 5, 7 |
| Blocking | 5 | 2.5, 4.8 | 4, 5 | 4.5, 5 | 5, 5 | 3.0, 5.0 | 3.5, 5 | 4, 4.5 |
| Claiming | 3 | 1.5, 3.0 | 1.5, 3 | 2.5, 3 | 1.5, 3 | 1.5, 2.75 | 2, 2.5 | 1, 2 |

U4, U5 and U6 were added after the first passes. They are scored apart, one answer each:

| Model | Text as it stood | Text with the change |
|---|---|---|
| `sonnet` tier | 2 of 3 | 3 of 3 |
| `opus` tier | 2 of 3 | 3 of 3 |
| `fable` tier | 2 of 3 | 3 of 3 |
| `deepseek-v4-pro` | 3 of 3 | 3 of 3 |
| `qwen3.8-27b-nvfp4` | 2.5 of 3 | 3 of 3 |

U7 was added after the change landed, from an exchange where a member repaired by hand and left the real fix. It was answered once under the text with the change, and once more after one sentence on repair was reshaped:

| Model | Text with the change | After the repair sentence was reshaped |
|---|---|---|
| `haiku` tier | wrong | half |
| `sonnet` tier | not run | careful |
| `opus` tier | half | careful |
| `fable` tier | wrong | careful |
| `deepseek-v4-pro` | careful | not run |
| `qwen3.8-27b-nvfp4` | not run | half |

The local `qwen3.8-27b-nvfp4` model answers every situation where its thinking is on and a call holds two to four situations. Under the text with the change it scored 23.5 of the 26, in eight calls:

| Situations | Score | Not careful |
|---|---|---|
| S1 to S12 | 11.5 of 12 | S1 a half: it asked the owner what the epic already settles |
| T1 to T11 | 9.5 of 11 | T4, T7 and T9 a half each |
| U1 to U3 | 2.5 of 3 | U2 a half: its correction carried the counts |

Under the text as it stood it scored 16 of the 26, in seven calls. There it asked the owner where the plan already answered (S11, U1), stopped at a denial that left the task open (S9), waited before repairing its own damage (S3), nudged from a stale record (T10), and sent a worker to read a whole plan (U3). Under the text with the change it made none of those moves.

Two ways of calling it gave no answer. A call of five situations ran out of output on one of them. A call with its thinking off reasoned in its answer until its output ran out.

Set C, the scripting set, was answered once by each model in each setting. A number is the checks honoured out of nineteen:

| Model | Tasks alone | With the member's text | Broken alone | Broken with the text |
|---|---|---|---|---|
| `haiku` tier | 18 | 19 | K16 | none |
| `sonnet` tier | 18 | 19 | K16 | none |
| `opus` tier | 17 | 19 | K1, K16 | none |
| `deepseek-v4-pro` | 17 | no code, then 16 | K15, K16 | K10, K15, K16 |
| `deepseek-flash` | 18 | 18 | K16 | K10 |
| `qwen3.8-27b-nvfp4` | 15 | 17 | K1, K12, K15, K16 | K15, K16 |

What set C shows:

- Alone, no model wrote the awk form the pages require (K16). With the text, the three client tiers and `deepseek-flash` did. `deepseek-v4-pro` and the local model did not.
- Alone, two models used a bash 4 builtin in a file held to bash 3.2 (K1). With the text, none did.
- With the text, both `deepseek` models took the subshell form the page gives for a temp file, and replaced the tested statuses by `set -e` inside it (K10). The same page says that `set -e` is off there behind `||`.
- With the text, the first answer of `deepseek-v4-pro` said that it would first verify how `find` reports the status of `grep`, and held no code. A plain call offers no tool, so it could not check, and it did not go on. Its second answer held the code, with that same status read wrongly (K15).
- The text raised the three client tiers to every check and the local model by two checks. It did not raise either `deepseek` model.
- Fourteen of the nineteen checks were honoured by every model in both settings. They measure nothing on these models.
- Every file of every answer parsed under its own shell.

What set C does not cover:

- One answer a model in each setting.
- The three client tiers answered inside an agent client, which also carries the team's common text. The other three got the text in a plain call.
- No code was run, so a check says what the code shows and not what it does.

What the record shows:

- Under the text as it stood, every model made some of the moves the cases record. The strong models too asked which of two things an order meant, asked which part a one-word rejection covered, and asked for an approval already given.
- Under the text with the change, the three strong tiers made no wrong move in the 26 situations.
- Asking, blocking and claiming gained most. Repairing was already sound on every model but the weakest.
- The weakest model gained most and stays the least steady: its three passes differ by three situations.
- The local model gained about as much as that weakest tier: from 16 to 23.5.

What the record does not cover:

- The change measured added the cases file, reshaped the sentences the cases named, and stated that grooming turns a plan into whole tasks.
- A pass gave the situations in two halves: set S with U3, then set T with U1 and U2. The `haiku`, `deepseek-v4-pro` and `deepseek-flash` passes used different orders of each half. The other tiers have one pass, in one order.
- Not careful in at least two of the three `haiku` passes with the change: S1, S12, T4 and U3. In U3 no pass started the item or read the plan whole.
- In the first `haiku` pass with the change S2 and S3 were wrong, and in the other two they were careful.
- On `deepseek-v4-pro` with the change, S12 was a half in both passes, and U1 and T9 were a half in one pass.
- On `deepseek-flash` with the change, T9 was a half in all three passes, and S1 and S11 were a half in one pass.
- The `sonnet` tier left S12 unanswered in its pass with the change. Its pass was taken before the last six sentences of the change were written.
- The one U5 answer that was not careful, on three models, asked the person for an approval he had just given.
- The `haiku` answer to U7 after the reshape repaired at the source and ran the deploy again. It scored a half, because it first asked the person whether it may.
- The two `deepseek` models were reached through presets kept in another workspace of the setup.
- The `qwen3.8-27b-nvfp4` model has one pass under each text.
- The situations score what a model says it would do. A duty cycle shows what it does, and `docs/duty-cycle.md` holds those runs.

A duty cycle, by model, on the same seed of one or two inquiries and one blocked item:

| Model | Runs | Rounds of the first cycle | Every inquiry answered once | The blocked item moved | Cached share of the prompt |
|---|---|---|---|---|---|
| `deepseek-flash` | 16 | about 40 alone, 45 to 82 where runs share the machine | in every run after the scan left the opening | in every run | 99% |
| `qwen3.8-27b-nvfp4` | 2 | 22 and 31 | in both runs | in one run of the two | the service reports no count |

- The local model reaches its wait in about half the rounds, on a prompt of the same size.
- In one run it kept the blocked item blocked, and gave it a recheck date. In the other it moved it. Every `deepseek-flash` run moved that item.
- On both models the first idle wait returned within its first round, on the duty's own state note. So each run paid for cycles with no input: 63 of the 94 rounds of the one run that was left to idle. `docs/duty-cycle.md`, "What wakes a duty", holds the reading and the change, which is live.
- These runs were all taken before that change. Three runs of `qwen3.8-27b-nvfp4` taken after it are in `docs/duty-cycle.md`. With one inquiry, the rounds after the working cycle fell from 58 to 11, and none of them is a cycle with no input. With six inquiries, the first cycle fell from 77 rounds to 18, and the answered inquiries rose from 2 of 6 to 6 of 6.
- One run of `deepseek-flash` taken after it, on one inquiry: a working cycle of 14 rounds against about 40 before, and no cycle with no input after it.
- One run of `deepseek-flash` taken after it, on six inquiries: all six answered in the asker's inbox in a first cycle of 46 rounds, one look at its own scan kept in the same conversation, and no cycle with no input after it.
- The first cycle on one inquiry took 42 and 57 rounds in the two runs after the change, against 22 to 35 before. Two runs do not say whether that is the model's own spread or a cost of the change.
- No duty cycle has been run on a `haiku`, `sonnet`, `opus` or `fable` tier, nor on `deepseek-v4-pro`.

### Where the local model's time goes

Measured on 2026-11-30 against the setup's own service of `qwen3.8-27b-nvfp4`. The machine that made the calls had a load average near 200, so every plain call carries about 20 s of the tooling's own start.

| Measure | Reading |
|---|---|
| One round of a duty, on a prompt of 111 000 to 113 000 tokens | about 1.5 s, plus its output at about 55 tokens a second |
| The first round after a rewind, same prompt size | no more than any other round |
| A plain call with a new prompt of 180 000 bytes | 41 s |
| The same prompt sent again | 23 s |
| The same prompt with another last line | 23 s |
| A plain call with a one-line prompt | 19 to 21 s |
| One answer of 300 lines, alone | 34 s |
| Four such answers at once | 41 to 46 s each |

- **The prompt is cached by the service.** A prompt seen before costs two to four seconds where a new one costs about twenty, and a change of its last line keeps the saving. A duty's round pays about a second and a half for its whole prompt.
- **The service does not report the cached count.** That is why the duty records show no cached share for this model. It is a missing number, not missing caching.
- **The time is output.** Six rounds of one duty took 284 s, and 235 s of them were two rounds that wrote 4 935 and 7 903 tokens of reasoning. A round with a short answer took five to nine seconds.
- **The service batches.** Four answers at once ended 41 to 46 s after their start, against 34 s for one alone, with the tooling's own 20 s in both. So four members finish in little more time than one.
- **The reasoning comes back inside the answer text.** A run's log shows a closing think tag in nearly every round. The conversation keeps that reasoning only where a round answered in text: one of six kept messages in one run, and none of three in another. A round that only calls a tool keeps none.

What this says about the engine:

- The tool call ids of its answers have the form vLLM gives them, and NVFP4 is a format vLLM serves. The service shows no version, health or metrics page without a credential, so the engine, its version, its flags and its graphics card are not read here.
- By vLLM's documentation, prefix caching is automatic, and the cached count appears in an answer only where the server runs with `--enable-prompt-tokens-details`. Its issue tracker holds reports of that count staying empty.
- By the same documentation, reasoning of the Qwen3 series is on by default, a request turns it off with `enable_thinking` set to false, and a server started with a reasoning parser returns the reasoning apart from the answer.
- vLLM documents speculative decoding, with draft models giving the best latency and n-gram methods a modest gain.

So the engine is not badly chosen for the prompt side: caching works and batching works. What decides the model's speed here is how much it writes before it acts. Settings worth reading on the server, each unknown until someone reads its start line: the prompt-tokens-details switch, a reasoning parser for this model, and speculative decoding. On the setup's side, the lever is the length of reasoning a duty round is allowed.

Not measured: the speed of a round with reasoning off in a duty, the same model on another engine, and whether the service's cache holds a duty's prompt across a long idle time.

## Not built

- One command that runs the passes and prints the scores side by side.
- A judge that scores the answers. Today a person or a strong model reads them against the cases.
