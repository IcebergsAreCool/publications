# 02 — Use case and value

!!! abstract "In short"
    - "Add an assistant" is not a requirement. Name a specific job, for a
      specific user, with a result you can check.
    - Measure how the work is done today, so you can tell later whether the
      AI feature helped.
    - Count all the costs, not only the model: integration, data work,
      evaluation, human review, monitoring, and incidents.
    - Agree in advance when you would stop.

An AI feature needs a specific job to do and a way to tell whether it does
that job well. Broad goals such as "add an assistant" or "use AI in support"
do not tell anyone what to build or how to judge it.

## Frame the job

Describe the user, the task, how the task is done today, and the outcome you
want. Say what the feature receives as input and what it should produce. Add
the constraints that matter, such as response time, languages, and
accessibility. Above all, state whether the output is *advisory*, meaning a
person decides what to do with it, or whether it *takes action* by itself.

A useful problem statement answers five questions:

1. Who has the problem?
2. What are they trying to accomplish?
3. Why is the current approach not good enough?
4. What evidence would show that the new approach helps?
5. What could go wrong, and who would be affected?

For the running example, the answers might be: support staff (1) need to sort
incoming tickets by category and urgency (2). Today a team lead does it by
hand, and urgent tickets wait for hours (3). Success means urgent tickets are
picked up faster without more of them being misfiled (4). A wrongly
classified urgent ticket could leave a customer without help (5).

## From product use case to code

Chapter 04 introduces the hexagonal structure, in which every use case
becomes a named operation in code. It has a typed input, a typed result, and
a fixed list of ways it can fail. Write the problem statement so that this
step is direct. "Triage a ticket into a category and priority, flagging
uncertain cases for review" becomes one operation. "Add AI to support" does
not become anything.

The same use case will often be reached in several ways: from the web UI,
through a REST API, or by an AI agent over MCP (Chapter 05). Note which of
these are in scope, and who the user is in each. Permissions and value can
differ between them.

## Establish a baseline

Measure the current workflow before you build anything. Depending on the use
case, useful measures include:

- how long the task takes,
- how often it has to be corrected or redone,
- how often it succeeds,
- how many support requests it causes, and
- how satisfied users are.

Write down how you collect each measure and what its weaknesses are.

Then set targets for both sides: the benefit you need, and the failure rate
you can accept. For example, a feature might need to speed up task completion
without increasing harmful or misleading results beyond an agreed limit.

## Count the real cost

The model is only one part of the cost. Include the integration work, data
preparation, evaluation, human review, monitoring, and incident response.
Estimate costs at realistic usage, including unusually long inputs, retries,
busy periods, and the chance that the provider raises its prices.

Compare the AI approach with simpler alternatives. With the structure from
Chapter 04, a simple rule-based version can sit behind the same interface as
the model. Comparing the two is then a configuration change, not a separate
project.

A pilot is useful when it tests a specific open question. A successful pilot
on its own does not show that the feature is ready for production.

## Define a stop condition

Agree in advance when you would pause or abandon the effort. Typical reasons
are:

- the error rate is too high for a task with serious consequences,
- you do not have the right to use the data you need,
- you cannot detect harmful output, or
- the cost is higher than the benefit.

Write down your assumptions, and check them again once real usage data is
available.
