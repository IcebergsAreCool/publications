# 02 — Use case and value

An AI initiative needs a specific job to do and a way to tell whether it does
that job well. Broad goals such as "add an assistant" are not sufficient
requirements.

## Frame the job

Describe the user, the task, the current process, and the desired outcome.
Specify the inputs the feature can receive and the output it should provide.
Include constraints such as response time, language, accessibility, and
whether the output is advisory or action-taking.

A useful problem statement answers:

1. Who has the problem?
2. What are they trying to accomplish?
3. What makes the current approach insufficient?
4. What evidence would show that the new approach helps?
5. What could go wrong, and who would be affected?

## From product use case to application use case

In a hexagonal application (Chapter 04), the product use case framed here
becomes an **input port** in code: a named operation with a typed command, a
typed result, and an explicit list of failure outcomes. Write the problem
statement so that this translation is direct. "Triage a ticket into a
category and priority, flagging uncertain cases for review" maps to one use
case. "Add AI to support" does not.

The same use case will be reached from several channels — a web UI, a REST
API, an AI agent over MCP (Chapter 05). Note which channels are in scope and
who the actor is in each, because authorization and value can differ by
channel.

## Establish a baseline

Measure the current workflow before building. Depending on the use case, the
baseline could include completion time, error or rework rate, task success,
support volume, or user satisfaction. Record how measurements are collected
and their limitations.

Then define target thresholds for both benefit and acceptable failure. For
example, a feature might need to improve task completion without increasing
the rate of harmful or misleading outcomes beyond an agreed limit.

## Build a risk-adjusted case

Include model and hosting costs, integration, data preparation, evaluation,
human review, monitoring, and incident response. Estimate costs at realistic
usage levels, including unusually long inputs, retries, peak demand, and
provider price changes.

Compare the proposed AI approach with simpler alternatives. With a model
port in place, a rule-based or lookup adapter can implement the same port,
which turns this comparison into a configuration switch rather than a
separate project. A pilot is useful when it tests a clear uncertainty; it is
not evidence of production readiness by itself.

## Define a stop condition

Agree in advance when to pause or abandon the effort. Examples include
unacceptable error rates in a high-impact task, lack of rights to use the
needed data, inability to detect harmful output, or economics that do not
support the expected benefit.

Record assumptions and revisit them as real usage data becomes available.
