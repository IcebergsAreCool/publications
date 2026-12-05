# 02 — Use case and value

!!! abstract "In short"
    - "Add an assistant" is not a requirement. Describe the job as an
      operation of the application: who calls it, what goes in, what comes
      out, and what it changes.
    - Take stock of what the application does today, and where its rules
      live. A rule that only a screen enforces must move into the operation
      before other callers can use it.
    - Decide for each operation which callers get it. Open operations to
      agents in steps: first reading, then preparing changes, then acting.
    - Measure today's workflow, count the cost of the whole change, and agree
      in advance when you would stop.

"Use AI in support" is a wish, not a requirement. It does not say which
operation the application should offer, to whom, or how anyone would tell
whether it helps. This chapter turns such a wish into a short list of
operations, each with its callers, a contract, and a way to measure success.

## Frame the job

Start with the work, not with the technology. A useful problem statement
answers five questions:

1. Who has the problem?
2. What are they trying to accomplish?
3. Why is the current approach not good enough?
4. What evidence would show that the new approach helps?
5. What could go wrong, and who would be affected?

For the running example, the answers might be: support staff (1) need
incoming tickets sorted by category and urgency (2). Today a team lead does it
by hand, and urgent tickets wait for hours (3). Success means urgent tickets
are picked up faster without more of them being misfiled (4). A wrongly
classified urgent ticket could leave a customer without help (5).

None of these answers mentions a model. The job is to sort tickets. Whether a
person, a rule, or a model proposes the sorting is a design choice that comes
later.

## Describe the job as an operation

Next, turn the job into one or more operations of the application. Write down
each operation's contract in plain words before anyone writes code. For
triage, it could look like this:

| Part | *Triage a ticket* |
| --- | --- |
| Callers | Support staff in the web app, partner systems over REST, AI assistants over MCP |
| Input | The ID of a ticket |
| Result | Category, priority, a short summary, and whether a person must check it |
| Effect | Stores the triage on the ticket, or holds it until a person has decided |
| Outcomes | Done; waiting for review; ticket not found; not allowed; temporarily unavailable |
| Rules | Only tickets the caller may see; only known categories; a person always checks high priority |
| Limits | At most 500 triages per caller per hour |

Three habits make this step work:

- **Name tasks, not data changes.** "Triage a ticket" is an operation;
  "update a ticket row" is not. Task-shaped operations are easier to
  authorize and to test, and an agent is more likely to choose the right one.
- **List every outcome, not only success.** "Waiting for review" and
  "temporarily unavailable" are ordinary results that every caller must be
  able to handle.
- **Say whether the result is advisory or takes effect.** A person decides
  what to do with an *advisory* result. A result that *takes effect* changes
  the application's state by itself, so it needs stricter rules and limits.

Chapter 04 turns each operation into a *use case* in code, with a typed
input, a typed result, and a fixed list of errors. A clear contract here
makes that step direct. "Add AI to support" does not become anything.

## Take stock of the application you have

Most AI features are added to an application that already exists. Before you
design new operations, list what the application does today and how each
capability is reached. For each one, ask:

- Can it be done without the web UI, through an API or a job?
- Where do its rules live: in a screen, in a controller, in the database, or
  in one shared place?
- Does it take several steps that only the UI knows how to combine?
- Does it check that the caller may see *this* object, or only that they may
  open the screen?

In the support application, the answers may be sobering. The list of allowed
categories is a drop-down in the web app. The rule that only the ticket's own
team may triage it is checked in one controller. An agent would see neither
rule.

Rules that live only in the UI are the main obstacle to becoming AI-ready.
Moving them into the operation is often the largest single piece of work. It
pays off on every channel, not only for agents.

## Decide who gets which operation

Not every operation belongs on every way in. For each operation, decide which
kinds of caller get it. Note who the user is behind each one: a partner
system may act for its own staff, while an assistant acts for one person.
What a caller may do, and the value it gets, can differ between them
(Chapter 06).

For agents, open operations in steps:

| Step | What agents may do | Triage example |
| --- | --- | --- |
| 1. Read | Look things up through operations that check permissions | List untriaged tickets |
| 2. Prepare | Propose a change that a person confirms or approves | Propose a triage that waits for review |
| 3. Act | Make changes directly, within limits | Triage tickets; high-priority ones are still held for review |

Move to the next step when the evidence from the current one supports it.

Agents also need some operations that people rarely ask for. An operation
that triages a batch of tickets at once, or one that counts the untriaged
tickets, saves an agent from calling the same operation hundreds of times
(Chapter 08).

## Establish a baseline

Measure the current workflow before you build anything. For triage, useful
measures include:

- how long a ticket waits before it is triaged,
- how often a triage is corrected later,
- how many tickets are triaged per day, and by whom,
- how often a misfiled ticket leads to a complaint, and
- how satisfied staff and customers are.

Write down how you collect each measure and what its weaknesses are. Once
there is more than one way in, collect the measures per channel. Then you can
tell later whether the web app, partner systems, or agents made the
difference.

Then set targets for both sides: the benefit you need, and the failure rate
you can accept. For example, urgent tickets should be picked up within 30
minutes, with no more than 2 in 100 misfiled.

## Count the real cost

Most of the cost of an AI feature is application work. Count all of it:

| Cost | In the triage example |
| --- | --- |
| Making the operation callable | Moving rules out of the screen, writing the contract |
| New ways in | A REST endpoint, an MCP server, registering clients |
| Access control | Login for partners and assistants, permissions per client |
| Review | A review queue, and the staff time to work through it |
| Limits and switches | Rate limits, budgets, kill switches |
| Evaluation and monitoring | Test sets, dashboards, alerts |
| Running costs | Model calls, extra traffic from agents, stored records |
| Incidents | Finding and correcting wrong results |

Estimate at realistic usage: agent traffic, retries, busy periods, unusually
long tickets, and the chance that a provider raises its prices.

Compare the AI approach with simpler alternatives. With the structure from
Chapter 04, a rule-based version can sit behind the same interface as the
model. Comparing the two is then a configuration change, not a separate
project. Some of the work, such as moving rules into operations, is worth
doing even if you never use AI.

A pilot is useful when it tests a specific open question. A successful pilot
on its own does not show that the feature is ready for production.

## Define a stop condition

Agree in advance when you would pause or abandon the effort. Typical reasons
are:

- the application cannot detect or correct wrong results well enough for the
  harm they could do,
- the application cannot limit how much one caller, or one wrong result, can
  change,
- so many results need a person that review costs more than it saves,
- you do not have the right to use the data the operation needs, or
- the cost is higher than the benefit.

Write down your assumptions, and check them again once real usage data is
available.
