# 01 — Foundations

An application is AI-ready when its product, engineering, data, and operational
practices can support an AI capability throughout its lifecycle. It does not
mean that every problem should use AI.

## What changes with AI

Traditional software generally applies explicit rules to known inputs. AI
systems infer outputs from learned patterns or probabilistic generation. The
same input may produce different results, and plausible output can still be
incorrect. This affects product design, testing, security, and support.

The first consequence is **uncertainty**. Outputs can be incomplete,
inconsistent, or simply wrong, and the application has to be designed with
that in mind rather than hoping it will not happen. The second is
**changing dependencies**: a model's behavior and a provider's service can
change underneath you, sometimes without notice. The third is that quality
depends on **context and data** — on the information available to the model
at the moment it answers.

AI also brings **new failure modes**: harmful or irrelevant output, prompt
injection, data exposure, and unexpected cost or latency. One of them
deserves special mention, because it shapes much of this guide:
**machine-speed traffic**. An AI agent acting for a user makes far more
calls, in a much shorter time, than the same user clicking through an
interface. A single request such as "clear the backlog" can fan out into
dozens or hundreds of reads and writes within seconds, retried and repeated
without hesitation, and mistakes spread just as fast. Capacity, rate limits,
quotas, idempotency, and cost controls must therefore assume agent volumes,
not human ones, and consequential actions need checks that do not rely on
someone noticing in time. Chapter 08 shows where each of these controls
belongs in the architecture.

Finally, AI requires **continuous assurance**. Model evaluation and
monitoring complement ordinary software testing, but they do not replace it.

## Decide whether AI belongs

Before selecting a model, compare AI with simpler alternatives: a lookup,
search, deterministic rule, workflow change, or better interface. AI may be a
good fit when inputs are variable or unstructured and a useful result can be
judged despite some uncertainty.

Do not delegate a decision to a model if the application needs exact,
repeatable, or legally binding results and no appropriate verification or human
review is available.

## Set boundaries

Write down what the feature is meant to do, what it must not do, and which
decisions remain under deterministic application control. Identify affected
users, data categories, and the potential impact of an incorrect result.

Use these boundaries to set acceptance criteria before implementation. They
will guide architecture, evaluation, escalation, and launch decisions.

## The architectural stance

Uncertainty, changing dependencies, and new failure modes all argue for the
same structural decision: isolate the AI from the parts of the application
that must be exact. This guide's thesis is that **hexagonal architecture
(ports and adapters)** is the best way to do that. The business logic sits in
a core that knows nothing about models, protocols, or infrastructure. A model
is one adapter behind a port; a REST API and an MCP server are adapters in
front of the same use cases. Chapter 04 develops the argument and Chapter 05
applies it to REST and MCP.

Adopting the hexagon early is cheap. Retrofitting it after a model SDK, a web
framework, and an agent loop have grown into the business logic is not.

## Readiness questions

- Is there a defined user problem and an accountable product owner?
- Can the result be checked, corrected, or safely ignored?
- Are the required data and processing rights understood?
- Is there a fallback when the AI service is unavailable or uncertain?
- Can the team measure quality, cost, latency, and user impact after launch?
- Can the model be replaced, or the capability reached from a new channel,
  without changing business rules?

If several answers are unknown, treat them as discovery work rather than
assuming the technology will resolve them.
