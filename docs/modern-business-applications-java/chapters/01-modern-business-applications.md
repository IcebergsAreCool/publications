# 01 — What makes a business application modern

!!! abstract "In short"
    - A business application often runs for ten years or more. Its rules
      change more often than its technology, and its technology changes
      more often than anyone plans for.
    - *Modern* means designed for that change: business rules kept apart
      from technology, many kinds of clients served by the same rules, and
      an application that is secure, observable, and easy to operate.
    - In a large enterprise, the application also has to fit into services
      that other departments provide.
    - Modern does not mean microservices, the newest framework, or AI in
      every screen.

## The problem: an application that outlives its technology

Imagine the helpdesk from this book goes live in 2026. Support agents use
it in the browser, customers report problems through it, and the Service
levels module watches every deadline. For a while, all is well.

Then the company changes around it. In the second year, sales introduce a
*premium* contract with support around the clock, so deadlines no longer
stop at night or on weekends. A large customer wants its own monitoring
system to open tickets automatically, through an API. Support agents start
to use AI assistants, which want to read and update tickets on their
behalf. Meanwhile, the framework releases a new major version, Java moves
to its next long-term support release, and the database team upgrades
PostgreSQL. And one day, an auditor asks who changed the priority of a
particular ticket, when, and why.

None of these changes is unusual. Together, they decide whether the
application is still a good place to work in five years, or a system that
everyone is afraid to touch. This book calls a business application
*modern* when it is built to absorb this kind of change at a reasonable
cost.

## Six demands on a business application

Each of the changes above comes from one of six demands. The rest of the
book returns to them again and again.

| Demand | In the helpdesk | What it requires from the design | Explained in |
| --- | --- | --- | --- |
| Long life | Runs for ten years or more, through several framework versions | Business rules that do not depend on the framework | [Chapter 04](04-architecture.md) |
| Changing rules | New contract types, new escalation rules | Rules in one place, in the language of the business | [Chapter 03](03-domain-modelling.md) |
| Many clients | Browser, partner systems, AI agents, other modules | One set of use cases behind several thin entry points | [Chapter 06](06-integration.md) |
| Compliance and audit | Personal data in tickets, questions about who did what | Access control, audit trail, data protection by design | [Chapter 07](07-security-and-identity.md) |
| Enterprise environment | Database, Kafka, and login run by other departments | Clear interfaces to shared services, configuration as code | [Chapter 09](09-running-in-the-cloud.md) |
| Reliable operation | Deadlines run day and night | Observability, automated tests, safe deployments | [Chapters 08](08-testing-strategy.md) and [09](09-running-in-the-cloud.md) |

### Long life

Most business applications live much longer than the technology they were
first built with. A framework has a new major version every few years;
Java has a new long-term support release every two years. If the business
rules are woven into framework classes, every upgrade becomes a rewrite of
the business logic as well.

The answer is to keep the rules in plain Java, in a part of the code that
does not know which framework, database, or protocol is in use. This book
calls that part the **core**. Everything else connects to it.

### Changing rules

The rules of a business change all the time: contract types, deadlines,
escalation paths, who may close a ticket. If each rule lives in one clear
place, written in the language the business uses, a change is quick and
safe. If the same rule is spread over a controller, a database trigger, and
a frontend check, every change becomes a search with an uncertain outcome.

### Many clients

The same function, such as "create a ticket", is wanted in many places: in
the web app, through the partner API, by an AI agent, and as a reaction to
an event from another system. If each entry point implements the rule
itself, the copies drift apart. A modern application has one implementation
of each use case, and several thin entry points in front of it.

### Compliance and audit

Business applications hold personal data and make decisions that matter.
Sooner or later, someone will ask who saw a ticket, who changed its
priority, and whether the customer's data can be deleted. These questions
are much easier to answer if access control and audit are part of the
design from the start.

### The enterprise environment

In a large enterprise, an application team does not run everything itself.
The database, Kafka, the identity provider, the API gateway, and often the
Kubernetes cluster are provided by other departments. A modern application
fits into that environment. It uses shared services through clear
interfaces, and it supplies everything those departments need from it as
code. The [start page](../index.md#infrastructure-around-the-application)
lists who typically provides what.

### Reliable operation

A helpdesk that misses deadlines because nobody noticed a stuck consumer is
worse than no helpdesk. A modern application reports what it is doing
through logs, metrics, and traces. It is covered by tests that run on every
change, and it can be deployed many times a day without drama.

## Quality goals in order

Every design decision trades one quality against another, so it helps to
know in advance which ones matter most. For a business application, this
book ranks them as follows:

1. **Correctness of the business rules.** A wrong deadline, or a ticket that
   a customer of another organization can read, is a serious failure.
2. **Changeability.** The rules will change; the cost of each change must
   stay low.
3. **Security.** Access to data is limited to those who may see it.
4. **Operability.** Problems are noticed and fixed quickly.
5. **Performance.** Good enough for the expected load, with room to grow.

Performance comes last not because it does not matter, but because a
business application rarely fails for lack of raw speed. It fails because
its rules became too hard to change, or because nobody trusted its data any
more.

## What modern does not mean

The word *modern* is often used for things that are fashionable rather than
useful, so it is worth saying what this book does not mean by it.

It does not mean **microservices from the start**. Splitting an application
into many services adds network calls, distributed failures, and operating
cost. This book starts with one well-structured application, a *modular
monolith*, and shows how to split it when there is a real reason to
([Chapter 04](04-architecture.md)).

Nor does it mean **the newest framework**. Frameworks are useful, and this
book uses Quarkus. But the framework stays at the edge of the application,
where it can be upgraded or replaced without touching the rules.

It does not mean **AI everywhere** either. The helpdesk uses AI where it
helps people, to suggest a team for a new ticket and to find similar
tickets. The rules stay in ordinary code, and a model only proposes.

Finally, modern does not mean **no rules about structure**. Modern teams
move fast because their structure is clear and checked automatically, not
because there is none.

## The shape of the answer

The rest of Part I builds up one answer to the six demands. In its
simplest form, it looks like this:

```mermaid
flowchart LR
    D[Business rules<br/>in plain Java] --> P[Ports the<br/>core defines]
    P --> A[Adapters for REST, MCP,<br/>Kafka, database, AI]
    A --> S[Shared services<br/>of other departments]
```

The business is first modelled in its own language and split into modules
with clear borders ([Chapter 03](03-domain-modelling.md)). Each module gets
a core of plain Java, written with the features of modern Java
([Chapter 02](02-modern-java.md)), and adapters around it that connect it to
the outside world ([Chapter 04](04-architecture.md)). The modules keep their
own data and inform each other through events
([Chapters 05](05-data-and-consistency.md) and [06](06-integration.md)).
Security, testing, operations, and change are designed in from the start,
not added later ([Chapters 07](07-security-and-identity.md) to
[10](10-change-over-time.md)).

## Where this is applied

Part II builds the helpdesk with these goals in mind. [Chapter 11](11-project-setup.md) sets up
the project so that the structure described here is enforced by the build
from the first commit.
