# 11 — Evaluation

Evaluation is how a team turns "the demo looks good" into evidence about
whether a feature is fit for its intended use. A single score rarely captures
quality, safety, and usability.

## Let the hexagon shape the test strategy

Hexagonal architecture separates what can be tested deterministically from
what must be evaluated statistically. The **use cases** are tested with
in-memory fakes for every driven port, including a scripted fake model. These
tests are fast, free, and exact, and they prove that authorization,
validation, and fallback rules hold whatever the model returns. **The model
adapter**, by contrast, is evaluated against a representative test set; this
is where quality, groundedness, and safety are measured. The **driving
adapters** are tested for translation, with REST and MCP checked for parity
(Chapter 05), and a few **end-to-end runs** through a real adapter stack
confirm that the pieces fit together.

Most evaluation effort goes into the model adapter. Keeping the use case
tests free of any real model is what makes them affordable to run on every
change. Chapter 09
describes the full test strategy for the deterministic layers and for the
REST and MCP servers; this chapter focuses on the statistical part.

## Create a representative test set

Build examples from real task patterns, using data that can be used for
testing. Include common cases, ambiguous inputs, edge cases, languages and
formats in scope, and examples where the right behavior is to refuse or ask
for clarification.

Keep evaluation data separate from prompt tuning where practical. Record its
source, limitations, and version, and protect it as carefully as production
data.

## Define measurable criteria

Choose criteria that match the user outcome: factual correctness, task
completion, groundedness, relevance, format validity, harmful output, and
appropriate refusal may all matter. Define the measurement method and
acceptance threshold before reviewing results.

Automated checks are repeatable and useful for regressions, but can miss
context and nuance. Human review is valuable for ambiguous or high-impact
judgments, but needs clear rubrics and reviewer calibration. Use both where
appropriate.

## Test beyond the happy path

A feature that works on clean examples can still fail on the inputs real
users send. Evaluate how it handles information that is missing,
contradictory, or out of scope, and how it responds to misleading or
adversarial input, whether that comes from the user or from retrieved
content. Include malformed tool arguments and unavailable dependencies, as
well as repeated, very long, and multilingual interactions.

For agent access, evaluate whether agents select the right MCP tool, with the
right arguments, from its description. Probe permission boundaries and cases
where data could leak. And measure latency, token usage, rate limits, and
cost under realistic load, not just on a single request.

Test the complete application path, not only raw model responses. Retrieval,
preprocessing, prompts, validation, UI, and fallback behavior all affect the
result.

## Release using evidence

Compare versions against a stable baseline. A rule-based adapter for the
same model port makes a useful, always-available baseline. Investigate
regressions by category, not just aggregate averages. Use a staged rollout where possible,
with a way to disable or roll back the feature.

Document known limitations and the evidence supporting release. Evaluation
reduces uncertainty; it does not prove that every future output will be safe
or correct.
