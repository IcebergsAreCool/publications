# 11 — Evaluation

!!! abstract "In short"
    - Evaluate the feature as the application delivers it: the model together
      with the application's validation, fallbacks, and review rules.
    - Record not only how good the answers are, but also what the application
      did with each one: accepted it, rejected it, replaced it, or sent it to
      a person.
    - Run each example several times, and again for every new model version.
      The same input can lead to different answers.
    - Decide what counts as good enough before you look at results. Release in
      steps, and keep a way back.

Evaluation is how a team turns "the demo looks good" into evidence that a
feature is fit for its purpose. The question to answer is not "how good is
the model?" but "does the application deliver good results with this model,
and does it handle the bad ones safely?" A single score rarely answers that.

## Let the hexagon shape the test strategy

The hexagon separates what can be tested exactly from what must be measured
statistically:

| Part | How it is checked | What it shows |
| --- | --- | --- |
| Use cases in the core | Ordinary tests with in-memory fakes, including a fake model with prepared answers | Authorization, validation, and fallback rules hold, whatever the model returns. These tests are fast, free, and exact. |
| The use case with the real model adapter | Evaluation against a representative test set | How good the accepted results are, and how the application handles the rest |
| Driving adapters | Translation tests, with REST and MCP checked against each other (Chapter 05) | Both doors behave the same |
| The whole stack | A few end-to-end runs | The pieces fit together |

Run evaluations through the use case, with the real model adapter and fakes
for every other driven port. Each example then passes through the same
validation, fallback, and review rules as in production, so the result
measures the feature, not the raw model. Keeping real models out of the
ordinary use case tests is what makes those tests cheap enough to run on
every change. Chapter 09 describes the full test strategy for the exact
parts; this chapter is about the statistical part.

## Create a representative test set

Build examples from the patterns of real tasks, using data you are allowed to
use for testing. Include:

- common cases,
- ambiguous inputs and edge cases,
- every language and format in scope, and
- examples where the right behavior is to refuse, or to ask for
  clarification.

Where you can, keep evaluation data separate from the examples you use to
tune prompts. Otherwise you are grading the model on questions it has already
seen. Record where the data came from, its limitations, and its version, and
protect it as carefully as production data.

## Define measurable criteria

Choose criteria that match the outcome the user needs. Depending on the task,
they may include factual correctness, task completion, whether answers stick
to their sources, relevance, harmful output, and refusing when refusal is
right. Decide how each criterion is measured, and what score is good enough,
*before* you look at any results.

Automated checks are repeatable and catch regressions, but they can miss
context and nuance. People are better at ambiguous or high-impact judgments,
but they need clear scoring guides, and their scores need to be compared
with each other to stay consistent. Use both where they fit.

## Measure what the application does with each answer

Score the answers, but also record what the application did with each one:

- accepted it as it was,
- rejected it during validation, and for which reason,
- used the fallback instead, or
- sent it to a person, and how that person decided.

These rates are the application's view of the model, and they matter as much
as the quality score. A high rejection rate means users get fewer results,
even if every accepted result is correct. If reviewers often correct results
that the review policy let through, the policy is too loose. And the same
rates, collected in production, are how the application notices that a
model's behavior has changed (Chapter 14).

## Measure consistency

Because the same input can lead to different answers, run each example
several times, not once. Count how often the outcome changes: a different
category, or a different decision about whether a person must review it.
Decide how much variation is acceptable for the task. Where it is not
acceptable, the application must store accepted answers and reuse them
instead of asking again (Chapter 10).

Repeat the whole evaluation for every new model version, prompt, or setting,
even when the provider describes the change as minor. A new version can pass
the old checks and still change which cases are rejected or sent to review.

## Test beyond the happy path

A feature that works on clean examples can still fail on what real users
send. Evaluate how it handles:

- information that is missing, contradictory, or out of scope,
- misleading or hostile input, from the user or hidden in retrieved content,
- malformed tool arguments, and services, including the model, that are slow
  or down, and
- repeated, very long, and multilingual conversations.

For agent access, evaluate whether agents pick the right MCP tool, with the
right arguments, from its description. Probe the edges of permissions, and
look for ways data could leak. Measure response time, token usage, rate
limits, and cost under realistic load, not just for a single request.

Test the whole path through the application, not just the model's raw
answers. Retrieval, preparation of the input, prompts, validation, the user
interface, and fallbacks all affect the result.

## Release using evidence

Compare each new version against a stable baseline. A rule-based adapter for
the same model port is a useful baseline that is always available. Look at
regressions category by category, not just at the overall average, which can
hide a serious drop in one area. Compare how the application handled the
answers, too, not only their quality. Release in stages where possible, with
a way to switch the feature off or roll it back.

Write down the known limitations and the evidence behind the release
decision. Evaluation reduces uncertainty. It does not prove that every future
answer will be safe or correct.
