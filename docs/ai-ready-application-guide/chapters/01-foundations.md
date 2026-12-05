# 01 — Foundations

!!! abstract "In short"
    - An application is AI-ready when people, other software, and AI agents
      can all use what it offers, and when it can use AI for some of its
      steps. Either way, its own rules decide what happens.
    - AI reaches an application from two sides: agents call it, and it calls
      models. Both stay outside the application, its rules apply to both, and
      neither decides.
    - Most of the work is ordinary application work: clear operations, rules
      in one place, a defined outcome for every request, limits, and a record
      of what happened.
    - Start from what the application offers and who calls it, not from a
      model.

Take the support application from the running example. Today, support staff
sort incoming tickets by hand in the web app. Then three requests arrive in
the same quarter. A partner wants to triage tickets from its own system.
Customers' support teams want their AI assistants to do it for them. And the
product team wants a model to propose a category and a priority for every new
ticket.

If triage exists only as a screen in the web app, each request becomes a
project of its own. The rules about who may triage which ticket, and which
categories exist, live in the screen and its controller. The partner
integration copies them, the assistant integration copies them again, and the
model's proposals get around them. Soon there are three versions of the same
rules, and they drift apart.

If the application already offers *triage a ticket* as an operation of its
own, with its rules in one place, all three requests become small. That is
what this guide means by AI-ready.

An application is *AI-ready* when it can do two things without changing its
rules:

- serve AI agents as callers, next to people and ordinary software, and
- use AI for individual steps of its work, such as proposing a category.

Being AI-ready does not mean that every problem should be solved with AI.
Many applications meet AI first as a caller: their customers' assistants want
to use them, whether or not the application contains any AI itself.

## Two ways AI reaches an application

```mermaid
flowchart LR
    Staff[Support staff<br/>in the web app] --> App
    Partner[Partner system<br/>via REST] --> App
    Agent[AI assistant<br/>via MCP] --> App
    App["Support application:<br/>operations, rules,<br/>limits, records"]
    App --> DB[(Tickets)]
    App --> Model[Model that<br/>proposes a triage]
```

On the left, AI arrives as a *caller*. An AI assistant uses the application
for a person, through the Model Context Protocol (MCP), the open protocol
that AI agents use to call tools. On the right, AI arrives as something the
application *calls*: a model that proposes a value, such as a category for a
new ticket.

| | Agents call the application | The application calls a model |
| --- | --- | --- |
| Example | An assistant triages a ticket for Alice | A model proposes a category for a new ticket |
| What arrives | A request, through a way in such as MCP | A value the application asked for |
| What the application does | Checks who is calling and for whom, offers only allowed operations, and limits how much the caller can do | Checks the value, and decides what happens when no usable value arrives |
| Explained in | Chapters 05 to 08 | Chapters 04 and 10 |

Both sides have one thing in common: they are outside the application. An
agent's request is checked like any other request. A model's proposal is
checked like any other input. In both cases, the application decides.

## What the application must provide

A person in the web app can make up for a lot. They see the context, read the
hints on the screen, and know the unwritten rules of their team. Software and
agents cannot. To serve them, and to use AI safely inside, the application
needs the following. Each item is ordinary engineering, and each one helps
every channel, not only AI.

**Operations that stand on their own.** Each capability is an *operation*:
one thing a caller can ask the application to do, with a name, an input, a
result, and a known list of outcomes. "Triage ticket T-10423" is an
operation. A sequence of form submissions that only the web app knows how to
combine is not. Chapter 02 shows how to find and describe operations.

**Rules that hold on every path.** A rule that lives only in a screen or in
one controller does not exist for an agent. Who may triage which ticket,
which categories exist, and when a person must check the result: each rule
belongs in one place that every request passes through, whoever sends it.

**Knowledge of who acts, and for whom.** An agent acts for a person, through
a client application that someone else built. The application must tell
apart the user, the client, and what the user has allowed the client to do
(Chapter 06).

**A defined outcome for every request.** Every request ends in one of a known
set of outcomes: done, refused, not found, waiting for a person, or
temporarily unavailable. A vague error does not tell an agent what to do
next, so it often simply tries again.

**Checks on every value it did not compute.** Some values now come from
outside the application's own logic: arguments chosen by an agent, or a
category *proposed* by a model. The application checks them like a value
typed into a form, and decides in advance what happens when a check fails:
reject the value, use a simpler method, or hand the case to a person.

A model adds two twists. The same ticket can get a different proposal
tomorrow, and the provider can change the model under the same name. Models,
their prices, and their providers' terms change faster than anything else
the application depends on. So the application stores the value it accepted
instead of asking again, and records which model version proposed it
(Chapter 10).

**States for work that waits.** Some results must wait for a person before
they take effect. The application has to represent that in its data: a
triage that is proposed but not yet accepted, or a refund that awaits
approval (Chapters 03 and 13).

**A record of what happened.** For every change, the application records who
asked, through which channel, who or what proposed the values, and who
accepted them. Without that record, nobody can answer a complaint, check a
decision, or find a pattern of mistakes.

### Agents work at machine speed

One more property shapes much of this guide. An agent makes far more calls,
far faster, than a person clicking through a screen. A single request such as
"clear the backlog" can turn into hundreds of reads and writes within
seconds. The agent retries without hesitation, and if it misunderstood the
request, its mistakes spread just as fast.

So the application needs limits sized for agents, not for people:

- rates, quotas, and cost budgets for each caller,
- caps on how much one caller may change in an hour,
- operations that handle a whole batch at once, so that agents have no reason
  to loop, and
- switches that stop one caller, one operation, or a whole channel without a
  deploy.

Consequential actions also need checks that work even when nobody happens to
be watching. Chapter 08 shows where each of these controls belongs.

## Decide where AI fits

With these foundations in place, "should we use AI?" becomes two concrete
decisions about the application.

**Which operations to open to agents.** Start with operations that only read,
such as listing untriaged tickets. Then add operations that prepare a change
for a person to confirm. Open operations that change things directly only
when limits and records are in place. Chapter 02 describes this order.

**Which steps may use a proposal from a model.** A good step has two
properties:

- its input varies a lot or has no fixed structure, such as free text,
  images, or messy documents, and
- a useful result can be recognized as useful even when it is not perfect.

A wrong value must also be noticeable, and either correctable or safe to
ignore. Decisions that must be exact, repeatable, or legally binding stay
with ordinary code: permissions, prices, deadlines, and anything with legal
effect.

Before adding a model, ask whether the step needs one at all. A better form,
a lookup table, a fixed rule, or a search often does the job more cheaply and
more reliably. Because the step sits behind an interface the application
owns, a rule-based version can go first, and a model can replace it later, or
never.

## Set boundaries

Before you build, write down four things for each operation:

1. what it is meant to do,
2. what it must never do,
3. which decisions stay with ordinary code, which gives the same result
   every time, and
4. how much one caller may change with it in an hour.

Also note who is affected, which kinds of data are involved, and how much
harm a wrong result could cause. These notes become your acceptance criteria.
They guide the design, the tests, the points where a person must decide, and
the decision to launch.

## The architectural stance

All of this points to one design decision: **put the operations and their
rules in a core that does not know who calls it or which tools it uses.**

This guide argues that *hexagonal architecture*, also called *ports and
adapters*, is the best way to do that. The core holds the operations and
their rules. The ways in, such as the web app, a REST API, and an MCP server
for agents, plug into the core from one side, each as a thin translation
layer. The things the core uses, such as the database, a search index, and a
model, plug in from the other side. Chapter 04 explains the idea in full, and
Chapter 05 applies it to REST and MCP.

Adopting this structure at the start costs little. Adding it later, after
rules have grown into screens, controllers, and integration code, costs a
lot.

## The running example

Most chapters use the same example: **ticket triage** in a customer support
application. The application offers a few operations around it:

| Operation | What it does |
| --- | --- |
| Triage a ticket | Sets a category, a priority, and a short summary |
| List untriaged tickets | Finds the tickets that still need triage |
| Decide a review | Lets a person accept, change, or reject a triage that is on hold |

Support staff use these operations in the web app. Partner systems call them
through a REST API, and AI assistants call them through MCP. Inside *triage a
ticket*, a model proposes the category, priority, and summary. The
application checks the proposal, and holds uncertain or high-priority results
until a person has decided. Chapter 04 builds the example in code.

## Readiness questions

Before committing to an AI feature, try to answer these questions about the
application:

- Is there a clear user problem, and someone accountable for solving it?
- Can each capability be used without the web UI, through an operation with a
  clear input and result?
- Do all ways in pass through the same rules, or do some rules live only in
  screens and controllers?
- Does the application know which user an agent acts for, and through which
  client?
- Does every request end in a defined outcome, including "waiting for a
  person"?
- Can the application limit how much one caller changes, and stop a caller at
  once?
- Does it record who proposed and who accepted each value?
- Could you add a new way in, or replace a model with a rule, without
  rewriting the business rules?

If several answers are unknown, that is not necessarily a reason to stop. But
it is work to do before you build, and most of it pays off even without AI.
