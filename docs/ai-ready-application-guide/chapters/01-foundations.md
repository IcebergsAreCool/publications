# 01 — Foundations

!!! abstract "In short"
    - Model output is uncertain. It can differ from one call to the next and
      change with a new model version. The application must check every
      answer and know what to do when one is wrong.
    - Use AI only where a simpler tool will not do, and where a wrong result
      can be noticed, corrected, or safely ignored.
    - AI agents call an application far faster and more often than people
      do. Plan limits and safeguards for machine speed.
    - Keep the AI apart from the code that must be exact. The rest of the
      guide shows how.

An application is *AI-ready* when everything around an AI feature can support
it for as long as the feature runs: the product decisions, the engineering,
the data, and the day-to-day operations. Being AI-ready does not mean that
every problem should be solved with AI.

## What changes with AI

Ordinary software follows explicit rules. The same input always gives the same
output, and a wrong output means there is a bug you can find. AI works
differently. A model produces its answer from patterns it has learned, so the
same question can get different answers, and an answer can sound right and
still be wrong.

That one difference changes what the application around the model has to do.

**The application receives uncertain answers.** Any model call can return
something incomplete, inconsistent, or simply wrong, and the next call with
the same input may return something else. So the application treats every
answer as a proposal to check, not as a fact. And it decides in advance what
happens when a check fails: reject the answer, fall back to a simpler method,
or hand the case to a person.

**The dependency changes under the application.** A provider can release a
new model version, change its prices, or retire a model, sometimes without
notice. Answers that passed every check last month may look different today.
The application must keep its promises anyway. It pins the model version it
uses, depends only on its own interface to the model, and can switch to
another model or a fallback through configuration.

**The application controls the input.** A model can only work with the
information it receives at the moment it answers. Choosing that information is
the application's job: it decides which data the model sees, checks that the
user may see it, and keeps it current. Missing, outdated, or unauthorized
data in a prompt is an application bug, not a model problem.

**There are new ways to fail.** A model can produce harmful or irrelevant
output. Attackers can hide instructions in text the model reads; this is
called *prompt injection* (Chapter 12). Sensitive data can leak through
prompts and answers, and costs or response times can jump without warning.
The application has to contain each of these: it validates output, limits
what a model's answer can cause, and caps time and cost.

**Checks move into the running application.** With ordinary code, a test
that passes keeps passing until someone changes the code. With a model, a
passing test says little about the next call, or about the next model
version. So the application checks every answer while it runs. It validates
structure and values in code. It treats refused, malformed, and implausible
answers as normal outcomes, each with a defined path. And it records how often
each path is taken, because a sudden change in those numbers is the first sign
that the model's behavior has changed (Chapter 14). Evaluating the feature
before launch is still necessary (Chapter 11), but it does not replace these
checks.

### Agents work at machine speed

One more change deserves its own section, because it shapes much of this
guide. More and more often, the "user" of an application is an AI agent
acting for a person. An agent makes far more calls, far faster, than a person
clicking through a screen. A single request such as "clear the backlog" can
turn into hundreds of reads and writes within seconds. The agent retries
without hesitation, and if it misunderstood the request, its mistakes spread
just as fast.

So size capacity, rate limits, quotas, and cost controls for agents, not for
people. And protect consequential actions with checks that work even when
nobody happens to be watching. Chapter 08 shows where each of these controls
belongs.

## Decide whether AI belongs

Before choosing a model, ask whether you need one at all. A lookup table, a
search, a fixed rule, a changed workflow, or a better form often solves the
problem more cheaply and more reliably.

AI is a good candidate when both of these are true:

- the input varies a lot or has no fixed structure, such as free text,
  images, or messy documents, and
- a useful result can be recognized as useful even when it is not perfect.

Do not let a model make a decision that must be exact, repeatable, or legally
binding unless something checks the result or a person reviews it.

## Set boundaries

Before you build, write down three things:

1. what the feature is meant to do,
2. what it must never do, and
3. which decisions stay with ordinary, deterministic code.

Also note who is affected, which kinds of data are involved, and how much harm
a wrong result could cause. These notes become your acceptance criteria. They
guide the architecture, the evaluation, the points where a person must
decide, and the decision to launch.

## The architectural stance

Uncertain output, changing dependencies, and new ways to fail all point to the
same design decision: **keep the AI apart from the parts of the application
that must be exact.**

This guide argues that *hexagonal architecture*, also called *ports and
adapters*, is the best way to do that. The business logic sits in a core that
knows nothing about models, network protocols, or databases. The model plugs
into the core from the outside, like any other external service. The ways in,
such as a web app, a REST API, or an AI agent using MCP, plug in from the
other side. Chapter 04 explains the idea in full, and Chapter 05 applies it
to REST and MCP.

Adopting this structure at the start costs little. Adding it later, after a
model SDK, a web framework, and an agent loop have grown into the business
logic, costs a lot.

## The running example

Most chapters use the same example: **AI-assisted ticket triage** in a
customer support application. When a ticket arrives, a model suggests a
category, a priority, and a short summary. Support staff use the feature in
the web app, partners reach it through a REST API, and AI assistants reach it
through MCP. Uncertain or high-priority suggestions wait for a person to check
them. Chapter 04 builds the example in code.

## Readiness questions

Before committing to an AI feature, try to answer these questions:

- Is there a clear user problem, and someone accountable for solving it?
- Can the application notice a wrong result, and correct it or safely
  ignore it?
- Do you know which data you need, and whether you may use it?
- What does the application do when the model is down, unsure, or answers
  differently than last time?
- Can you measure quality, cost, response time, and the effect on users after
  launch?
- Could you switch to another model, or add a new way in, without rewriting
  the business rules?

If several answers are unknown, that is not necessarily a reason to stop. But
it is work to do before you build. Do not assume the technology will answer
these questions for you.
