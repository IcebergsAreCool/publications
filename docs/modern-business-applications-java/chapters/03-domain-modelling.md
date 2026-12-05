# 03 — Modelling the business domain

!!! abstract "In short"
    - Software for a business should be built from the business's own
      language and rules, not from database tables. This approach is called
      *domain-driven design*.
    - Split the business into **bounded contexts**: parts in which every term
      has one clear meaning. In the helpdesk, these are Customers, Tickets,
      Teams, and Service levels, and each becomes one module.
    - Inside a context, model with **entities**, **value objects**,
      **aggregates**, and **domain events**. An aggregate keeps its rules
      true in every single change.
    - Model the important parts carefully, and keep the simple parts simple.

## The problem: one word, four meanings

Ask four people in the support company what a "customer" is.

- Sales says: an organization with a contract, a contract level, and a
  renewal date.
- A support agent says: the person who wrote the ticket and is waiting for
  an answer.
- The team lead says: an organization whose tickets go to a particular
  team.
- The service-level manager says: a set of deadlines per priority.

All four are right. A single `Customer` class that tries to serve all of
them grows into a class with forty fields, half of which are empty in any
given use, and every change for one group risks breaking another. The
database table behind it becomes the place where every part of the
application meets, and nobody can change it any more.

**Domain-driven design** (DDD) is an approach that avoids this. It starts
from the business: its language, its rules, and the borders between its
parts. The code follows the business, not the other way round.

## Find the language

The first step is to agree on words. A **ubiquitous language** is the set
of terms that business experts and developers both use, in conversations,
in documents, and in the code. If support agents say "reopen", the method
is `reopen()`, not `setStatus(3)`.

A short glossary of the helpdesk shows what such a language looks like:

| Term | Meaning in the helpdesk |
| --- | --- |
| Ticket | One support request from a customer, from creation to closure |
| Customer contact | A person at a customer organization who may open tickets |
| Support agent | A person in a support team who works on tickets |
| Response time | Time until the first reply of a support agent |
| Resolution time | Time until the ticket is resolved |
| Waiting for customer | The ticket needs an answer from the customer; the deadline clock stops |
| Escalation | Raising attention when a deadline is at risk |
| Reopen | A customer says a resolved problem is not solved |

The language is worth writing down; this book's
[glossary](../glossary.md) is an example. When a term turns out to mean two
things, that is a sign of two contexts, which is the next step.

## Discover the domain with events

A good way to learn a domain is to ask what *happens* in it. In an **event
storming** workshop, business experts and developers write every relevant
event on a sticky note, in the past tense, and put them on a long wall in
time order:

```text
Ticket created → Ticket assigned → First response sent → Waiting for customer
→ Customer replied → Deadline at risk → Ticket escalated → Ticket resolved
→ Ticket reopened → Ticket closed
```

Then they add who or what causes each event (a command such as "assign
ticket"), which rules apply ("only an agent of the assigned team may
resolve"), and where the vocabulary changes. Within a few hours, a team
understands the domain far better than from a requirements document, and
the borders between contexts become visible on the wall.

## Bounded contexts

A **bounded context** is a part of the business in which every term has
one meaning. Inside it, a model is consistent; between contexts, the same
word may mean different things, and that is fine.

The helpdesk has four bounded contexts, and each becomes one business
module of the application:

| Context | Responsible for | What "customer" means here |
| --- | --- | --- |
| Customers | Organizations, contacts, support contracts | The organization with its contract |
| Tickets | Tickets from creation to closure | The organization a ticket belongs to, and the contact who opened it |
| Teams | Teams, agents, skills, routing | Which team serves which organization |
| Service levels | Deadlines, warnings, escalations | The deadlines that follow from the contract |

A **context map** shows how the contexts depend on each other. In the
helpdesk, every arrow is a stream of domain events:

```mermaid
flowchart LR
    C[Customers] -- "ContractChanged" --> S[Service levels]
    C -- "ContractChanged" --> K[Tickets]
    K -- "TicketCreated,<br/>TicketResolved, ..." --> M[Teams]
    K -- "TicketCreated,<br/>TicketResolved, ..." --> S
    M -- "TicketAssigned" --> K
    S -- "DeadlineAtRisk" --> M
```

Each context publishes what happened in it, and other contexts react.
None of them reads another's data directly. [Chapter 04](04-architecture.md)
turns this into the module structure, and
[Chapter 05](05-data-and-consistency.md) explains how each module keeps the
data it needs from the others.

When a context talks to a system outside the company's control, such as
the email system that turns emails into tickets, it protects its own model
with an **anti-corruption layer**: an adapter that translates the foreign
model into the context's own language, so that foreign terms never leak
into the core.

## The building blocks inside a context

Inside a bounded context, DDD uses a small set of building blocks.

### Entities

An **entity** has an identity that stays the same while its data changes.
A ticket is an entity: its priority, state, and comments change, but it is
still ticket HD-004711. Two tickets with the same text are still two
tickets.

### Value objects

A **value object** is defined only by its values and has no identity of
its own. Priority, ticket number, email address, and a duration of four
business hours are value objects. Two value objects with the same values
are equal and interchangeable.

Value objects are small, immutable, and check themselves when they are
created ([Chapter 02](02-modern-java.md) shows records for this). They take
rules out of the entities: the rule that a ticket number has the form
`HD-` plus six digits lives in `TicketNumber`, nowhere else. A good model
has many value objects and few entities.

### Aggregates

An **aggregate** is a group of objects that is always changed together and
kept consistent in one transaction. One entity is the *root*; other code
may only reach the aggregate through it.

In the helpdesk, a ticket with its comments and attachment references is
one aggregate. Its rules, called **invariants**, hold after every change:

- A ticket can only be resolved with a solution text.
- Only an open ticket can receive comments from a support agent.
- A resolved ticket can be reopened within 14 days; after that, the
  customer opens a new ticket.
- A comment marked as internal is never shown to the customer.

Four rules guide the design of aggregates:

1. **Keep them small.** An aggregate holds only what its invariants need.
   A ticket does not contain its customer or its team.
2. **Change one aggregate per transaction.** If a use case seems to need
   two, one of them reacts to an event later.
3. **Refer to other aggregates by ID.** A ticket stores a `CustomerId`, not
   a `Customer` object.
4. **Let the aggregate enforce its own rules.** Methods such as
   `resolve(solution)` and `reopen(now)` check the invariants; there are no
   setters that bypass them.

### Domain events

A **domain event** records something that happened in the business, named
in the past tense: `TicketCreated`, `TicketAssigned`, `DeadlineMissed`.
Aggregates produce events when they change. Other parts of the same module,
and other modules, react to them.

Events are facts. They are never changed after they happen, and they carry
the data that a reader needs to understand them without asking back.

### Domain services and policies

Some rules do not belong to a single entity. Choosing a team for a new
ticket compares the ticket's category with the skills and workload of
several teams. Such logic lives in a **domain service** or a **policy**: a
class in the core that takes the needed data and returns a decision.

## The service-level clock: a worked example

The Service levels context shows why modelling pays off. A naive design
adds two date fields, `responseDue` and `resolutionDue`, to the ticket
table. Then the rules arrive:

- Deadlines count in business hours, according to the customer's
  contract and calendar.
- The clock stops while the ticket waits for the customer and starts
  again when the customer replies.
- A premium contract counts around the clock.
- When 80 percent of the time has passed, the team lead is warned.

In a model, the Service levels context has its own aggregate, a
`ServiceLevelClock` for each ticket. It reacts to the ticket's events: it
starts on `TicketCreated`, pauses on "waiting for customer", resumes on a
customer reply, and stops on `TicketResolved`. It knows the contract's
calendar, and it emits `DeadlineAtRisk` and `DeadlineMissed`. The Tickets
context knows nothing about business hours, and the Service levels context
knows nothing about comments. Each can change without the other.

## Keep simple things simple

Not every part of the domain deserves the same care. DDD distinguishes the
**core domain**, which makes the business special, from **supporting** and
**generic** parts.

| Part of the helpdesk | Kind | Approach |
| --- | --- | --- |
| Tickets, Service levels | Core domain | Rich model with aggregates, invariants, and events |
| Teams | Supporting | Simple model; routing rules as a policy |
| Customers | Supporting | Mostly data maintenance; a simple model is enough |
| Login, file storage, email | Generic | Use existing services; do not model them |

A common mistake is the **anemic domain model**: classes with only getters
and setters, and all rules in "service" classes around them. It looks like
DDD but has none of its benefits, because nothing protects the invariants.
The opposite mistake is to model a list of team names with the same
ceremony as the ticket lifecycle.

## Where this is applied

Chapter 12 builds the ticket and the service-level clock as aggregates in
plain Java, with value objects as records and ticket states as a sealed
type. Chapter 16 turns the domain events into Kafka events between the
modules.
