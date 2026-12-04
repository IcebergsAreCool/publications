# 11 — Evaluation

Evaluation is how a team turns "the demo looks good" into evidence about
whether a feature is fit for its intended use. A single score rarely captures
quality, safety, and usability.

## Let the hexagon shape the test strategy

Hexagonal architecture separates what can be tested deterministically from
what must be evaluated statistically:

- **Use cases** are tested with in-memory fakes for every driven port,
  including a scripted fake model. These are fast, free, and exact; they prove
  that authorization, validation, and fallback rules hold whatever the model
  returns.
- **The model adapter** is evaluated against a representative test set. This
  is where quality, groundedness, and safety are measured.
- **Driving adapters** are tested for translation, and REST and MCP are
  checked for parity (Chapter 05).
- **End-to-end runs** through a real adapter stack confirm that the pieces
  fit.

Most evaluation effort goes into the second layer. Keeping the first layer
model-free is what makes it affordable to run on every change. Chapter 09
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

Evaluate:

- missing, contradictory, or out-of-scope information;
- misleading or adversarial user inputs and retrieved content;
- malformed tool arguments and unavailable dependencies;
- whether agents select the right MCP tool and arguments from its
  description;
- repeated, very long, or multilingual interactions;
- permission boundaries and data leakage cases; and
- latency, token usage, rate limits, and cost under realistic load.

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
