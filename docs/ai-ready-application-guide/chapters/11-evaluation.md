# 11 — Evaluation

!!! abstract "In short"
    - Evaluation turns "the demo looks good" into evidence. Build a test set
      from real task patterns, including hard and hostile cases.
    - Decide how you will measure success, and what score is good enough,
      before you look at results.
    - Test business rules with ordinary tests. Measure only the model adapter
      statistically.
    - Release in steps, compare against a stable baseline, and keep a way
      back.

Evaluation is how a team turns "the demo looks good" into evidence that a
feature is fit for its purpose. A single score rarely captures quality,
safety, and usability at once.

## Let the hexagon shape the test strategy

The hexagon separates what can be tested exactly from what must be measured
statistically:

| Part | How it is checked | What it shows |
| --- | --- | --- |
| Use cases in the core | Ordinary tests with in-memory fakes, including a fake model with prepared answers | Authorization, validation, and fallback rules hold, whatever the model returns. These tests are fast, free, and exact. |
| The model adapter | Evaluation against a representative test set | Quality, faithfulness to sources, and safety |
| Driving adapters | Translation tests, with REST and MCP checked against each other (Chapter 05) | Both doors behave the same |
| The whole stack | A few end-to-end runs | The pieces fit together |

Most evaluation effort goes into the model adapter. Keeping real models out of
the use case tests is what makes those tests cheap enough to run on every
change. Chapter 09 describes the full test strategy for the exact parts; this
chapter is about the statistical part.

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
to their sources, relevance, valid format, harmful output, and refusing when
refusal is right. Decide how each criterion is measured, and what score is
good enough, *before* you look at any results.

Automated checks are repeatable and catch regressions, but they can miss
context and nuance. People are better at ambiguous or high-impact judgments,
but they need clear scoring guides, and their scores need to be compared
with each other to stay consistent. Use both where they fit.

## Test beyond the happy path

A feature that works on clean examples can still fail on what real users
send. Evaluate how it handles:

- information that is missing, contradictory, or out of scope,
- misleading or hostile input, from the user or hidden in retrieved content,
- malformed tool arguments and services that are down, and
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
hide a serious drop in one area. Release in stages where possible, with a way
to switch the feature off or roll it back.

Write down the known limitations and the evidence behind the release
decision. Evaluation reduces uncertainty. It does not prove that every future
answer will be safe or correct.
