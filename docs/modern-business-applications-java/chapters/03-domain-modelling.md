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
    - Check every value against the business rules in one fixed place:
      formats in value objects, invariants in aggregates, rules that need
      more data in policies. An object that exists is valid.
    - Model the important parts carefully, and keep the simple parts simple.

## The problem: one word, four meanings

Ask four people in the support company what a "customer" is, and you get
four answers. For sales, a customer is an organization with a contract, a
contract level, and a renewal date. For a support agent, it is the person
who wrote the ticket and is waiting for an answer. The team lead thinks of
an organization whose tickets go to a particular team. And the
service-level manager sees a set of deadlines per priority.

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

A **bounded context** is a part of the business in which every term has one
meaning. Inside it, a model is consistent. Between contexts, the same word
may mean different things, and that is fine.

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

Each context publishes what happened in it, and other contexts react. None
of them reads another's data directly. [Chapter 04](04-architecture.md)
turns this into the module structure, and
[Chapter 05](05-data-and-consistency.md) explains how each module keeps the
data it needs from the others.

### Protecting the model: the anti-corruption layer

The helpdesk does not only talk to its own modules. Customers send emails
that should become tickets. A partner's monitoring system reports outages.
An old helpdesk still holds tickets from before. Each of these systems has
its own model, with its own words, codes, and habits, and none of them was
designed for the helpdesk.

The email system knows *messages* with a sender, a subject, a body in HTML,
attachments, and header fields such as `Message-ID` and `In-Reply-To`. The
partner's monitoring knows *alarms* with a *severity* from 1 to 5 and a
*host name*. If the Tickets core worked with these terms directly, it would
soon contain code such as `if (alarm.severity <= 2)` and
`subject.replace("RE: ", "")`. The model would slowly take on the shape of
every system it talks to, and a change in any of them would reach into the
business rules. That is the *corruption* the pattern is named after.

An **anti-corruption layer** prevents this. It is an adapter that stands
between the foreign system and the context, and translates in both
directions. The core sees only its own language: tickets, customer
contacts, priorities, and comments. The foreign terms end at the adapter.

```mermaid
flowchart LR
    E[Email system:<br/>messages, headers,<br/>HTML bodies] --> ACL[Anti-corruption layer<br/>in the adapters]
    P[Partner monitoring:<br/>alarms, severities,<br/>host names] --> ACL
    ACL -- "CreateTicket,<br/>AddComment" --> CORE[Tickets core:<br/>tickets, contacts,<br/>priorities, comments]
```

For incoming emails, the translation has several steps, and each one is a
decision in the language of the helpdesk:

| Foreign model | Translation | Helpdesk model |
| --- | --- | --- |
| Sender address | Look up the customer contact; unknown senders get a polite reply instead of a ticket | Customer contact |
| Subject | Remove prefixes such as "RE:" and "FWD:", shorten to the allowed length | Ticket title |
| HTML body | Convert to plain text, remove the quoted earlier mail and the signature | Description or comment |
| `In-Reply-To` header | If it refers to a mail the helpdesk sent about a ticket, the email becomes a comment on that ticket instead of a new ticket | Comment on an existing ticket |
| `Message-ID` header | Remember it, so the same email delivered twice creates only one ticket | Nothing: stays in the adapter |
| Attachments | Check size and type, store them | Attachments |

The partner's alarms are translated the same way. The severity becomes a
priority, in one place that both sides can review:

```java
Priority priorityFor(PartnerAlarm alarm) {
    return switch (alarm.severity()) {
        case 1    -> Priority.CRITICAL;
        case 2    -> Priority.HIGH;
        case 3, 4 -> Priority.NORMAL;
        default   -> Priority.LOW;
    };
}
```

The translation works in the other direction too. When a support agent
answers a ticket, the core produces a comment, and the adapter turns it
into an email with the right `In-Reply-To` header, so the customer's mail
program shows the whole conversation.

For this to work, the anti-corruption layer must live in the adapters,
never in the core. In the hexagon ([Chapter 04](04-architecture.md)), it is
a driving adapter for incoming data and a driven adapter for outgoing data.
The core offers use cases such as `CreateTicket` and `AddComment`, and does
not know that some of them are called because an email arrived.

The layer also keeps foreign identifiers to itself. The email's
`Message-ID` and the partner's alarm ID are stored in the adapter's own
table, next to the ticket number they belong to; the ticket itself does not
carry them. And the layer decides what to do with whatever does not fit.
An email from an unknown sender, or an alarm for a host that belongs to no
customer, is rejected, parked, or reported according to a rule the
business has agreed. Half-translated data never reaches the core.

The benefit shows when a foreign system changes. If the partner moves from
five severities to three, or the company replaces its email system, only
the anti-corruption layer changes. The business rules, and their tests,
stay as they are.

The price is mapping code that has to be maintained. It is worth paying
for systems the context does not control: external partners, standard
software, and legacy applications ([Chapter 10](10-change-over-time.md)
uses an anti-corruption layer to replace the old helpdesk). Between the
helpdesk's own modules, it is usually not needed, because their events are
designed together, in a shared language.

## The building blocks inside a context

Inside a bounded context, DDD uses a small set of building blocks.

### Entities

An **entity** has an identity that stays the same while its data changes.
A ticket is an entity: its priority, state, and comments change, but it is
still ticket HD-004711. Two tickets with the same text are still two
tickets.

### Value objects

A **value object** is defined only by its values and has no identity of its
own. Priority, ticket number, email address, and a duration of four
business hours are value objects. Two value objects with the same values
are equal and interchangeable.

Value objects are small, immutable, and check themselves when they are
created ([Chapter 02](02-modern-java.md) shows records for this). They take
rules out of the entities: the rule that a ticket number has the form `HD-`
plus six digits lives in `TicketNumber`, nowhere else. A good model has
many value objects and few entities.

### Aggregates

An **aggregate** is a group of objects that is always changed together and
kept consistent in one transaction. One entity is the *root*, and other
code may only reach the aggregate through it.

In the helpdesk, a ticket with its comments and attachment references is
one aggregate. Its rules, called **invariants**, hold after every change. A
ticket can only be resolved with a solution text. Only an open ticket can
receive comments from a support agent. A resolved ticket can be reopened
within 14 days; after that, the customer opens a new ticket. And a comment
marked as internal is never shown to the customer.

Designing aggregates well comes down to a few habits. Keep them small: an
aggregate holds only what its invariants need, so a ticket does not contain
its customer or its team. It refers to them by ID instead, storing a
`CustomerId` rather than a `Customer` object. Change only one aggregate per
transaction; if a use case seems to need two, one of them can react to an
event a moment later. And let the aggregate enforce its own rules. Methods
such as `resolve(solution)` and `reopen(now)` check the invariants, and
there are no setters that bypass them.

### Domain events

A **domain event** records something that happened in the business, named
in the past tense: `TicketCreated`, `TicketAssigned`, `DeadlineMissed`.
Aggregates produce events when they change, and other parts of the same
module, as well as other modules, react to them.

Events are facts. They are never changed after they happen, and they carry
the data that a reader needs to understand them without asking back.

### Domain services and policies

Some rules do not belong to a single entity. Choosing a team for a new
ticket compares the ticket's category with the skills and workload of
several teams. Such logic lives in a **domain service** or a **policy**: a
class in the core that takes the needed data and returns a decision.

## Checking values against business rules

A customer contact opens a ticket with the priority *critical*. Is that
allowed? The title has three characters. Is that enough? The contact's
contract ended last week. May they open a ticket at all?

Every business application checks values like these, and in many
applications the checks are scattered: some in the React app, some in the
REST resource, some in a database constraint, and some nowhere. The result
is rules that contradict each other, and data that breaks rules nobody
remembers. A model gives each kind of check a fixed place.

### Four kinds of checks

| Kind | Question | Example in the helpdesk | Checked in |
| --- | --- | --- | --- |
| Format | Is the input well-formed? | The title is text of 5 to 200 characters; the email address has a valid form | Value object, and early in the adapter |
| Invariant | Does the change keep the aggregate's rules true? | A ticket is only resolved with a solution text; at most 10 attachments per ticket | Aggregate |
| Rule that needs other data | Is it allowed given the rest of what the module knows? | *Critical* is only allowed for premium contracts or outages; the contact's contract must be active | Use case, with a policy |
| Rule across modules | Is it still true in another module? | The team still serves this customer | Use case, against a local copy; corrected later by events |

The kinds build on each other. A value that is not well-formed never
reaches an invariant, and an invariant never has to check a format.

### Values that are always valid

The most effective rule is simple: **an object that exists is valid.** A
value object checks its values when it is created and refuses to exist
otherwise ([Chapter 02](02-modern-java.md) shows this with records):

```java
public record TicketTitle(String value) {

    public TicketTitle {
        Objects.requireNonNull(value, "value");
        value = value.strip();
        if (value.length() < 5 || value.length() > 200) {
            throw new InvalidValue("title.length",
                    "The title must have between 5 and 200 characters.");
        }
    }
}
```

Code that receives a `TicketTitle` never checks the length again; it cannot
be wrong. Aggregates follow the same principle: their methods check the
invariants before they change anything, and there are no setters that skip
the check. Such a model is called an **always-valid domain model**. The
alternative, objects that may be invalid plus an `isValid()` method that
someone has to remember to call, fails sooner or later.

### Rules that need more than one value

Some rules combine several values, or data that the aggregate does not
hold. "Critical priority is only allowed for premium contracts or for
outages" needs the requested priority, the ticket's category, and the
customer's contract level. Such a rule lives in a **policy**: a small class
in the domain, named after the rule, that takes the data and returns a
decision.

```java
public final class CriticalPriorityPolicy {

    public Optional<Violation> check(Priority requested, Category category, ContractLevel contract) {
        if (requested == Priority.CRITICAL
                && category != Category.OUTAGE
                && contract != ContractLevel.PREMIUM) {
            return Optional.of(new Violation("priority", "priority.critical-not-allowed",
                    "Critical priority is reserved for outages and premium contracts."));
        }
        return Optional.empty();
    }
}
```

The use case loads the data the policy needs, here the contract level from
the module's local copy ([Chapter 05](05-data-and-consistency.md)), and
calls the policy before it creates the ticket. The policy itself loads
nothing, so it can be tested with plain values.

### Rules across modules

"The assigned team must serve this customer" depends on data that the
Teams module owns. The Tickets module checks it against its local copy,
which may be a moment out of date. For rules like this, ask the business
what should happen in the rare case that the copy was wrong. Usually the
answer is a correction afterwards, not a refusal in advance: when the Teams
module learns of an assignment that no longer fits, it publishes an event,
and the ticket is reassigned. Trying to make such a rule hold at every
moment across modules would couple the modules tightly again.

### Telling the user what is wrong

A customer contact who fills in a form wants to see every problem at once,
not one after the other. Value objects and aggregates stop at the first
broken rule, which is right for them. So the use case collects the results
for the user. It creates each value, catches the `InvalidValue` of each
field, runs the policies, and returns all **violations** together as an
expected outcome:

```java
public sealed interface CreateTicketOutcome {
    record Created(TicketNumber number) implements CreateTicketOutcome {}
    record Rejected(List<Violation> violations) implements CreateTicketOutcome {}
}

public record Violation(String field, String code, String message) {}
```

Each violation names the field, a stable code, and a message in the
language of the business. The REST adapter turns `Rejected` into an error
response that lists them, the MCP adapter returns them to the AI agent, and
the React app shows each message next to its field. Callers react to the
code, never to the message text, so messages can be reworded and translated
freely.

### What the other layers do

The core is the authority on every business rule, but it is not the only
place that checks input. The frontend checks formats as a convenience, so
that users get feedback while they type. It never decides a business rule,
though: a request that passes the frontend can still be rejected by the
core.

The driving adapter rejects input that cannot even be read, such as
missing fields, wrong types, or text far beyond any limit. Bean Validation
annotations like `@NotBlank` and `@Size` are useful there, in the adapter's
request classes, but never in the core. Behind everything, the database has
constraints such as `NOT NULL` and unique keys. They are a last line of
defense against bugs, not the place where rules live.

Repeating a format check in the frontend or the adapter is fine; it is
cheap, and the value object still has the final word. Repeating a business
rule outside the core is not, because the copies drift apart.

### Keeping rules easy to change

Business rules change more often than any other part of the code, and a
few habits keep that cheap. The most important one is to keep each rule in
exactly one place; if it appears in two, one of them will be forgotten at
the next change. Name the rule after the business, too. A class called
`CriticalPriorityPolicy` is found by anyone who hears "the rule about
critical priority".

Limits that differ from contract to contract, such as the maximum number
of attachments, belong in the contract rather than in the code. And every
rule deserves a test, including its edge cases: exactly 5 characters,
exactly 200, a contract that ends today.

## The service-level clock: a worked example

The Service levels context shows why modelling pays off. A naive design
adds two date fields, `responseDue` and `resolutionDue`, to the ticket
table. Then the rules arrive. Deadlines count in business hours, according
to the customer's contract and calendar. The clock stops while the ticket
waits for the customer, and starts again when the customer replies. A
premium contract counts around the clock. And when 80 percent of the time
has passed, the team lead must be warned. Two date fields cannot carry
these rules.

In a model, the Service levels context has its own aggregate, a
`ServiceLevelClock` for each ticket. It reacts to the ticket's events: it
starts on `TicketCreated`, pauses while the ticket waits for the customer,
resumes on a customer reply, and stops on `TicketResolved`. It knows the
contract's calendar, and it emits `DeadlineAtRisk` and `DeadlineMissed`.
The Tickets context knows nothing about business hours, and the Service
levels context knows nothing about comments, so each can change without the
other.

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

[Chapter 12](12-domain-core.md) builds the ticket and the service-level clock as aggregates in
plain Java, with value objects as records and ticket states as a sealed
type. [Chapter 13](13-use-cases-and-ports.md) adds the policies and collects violations in the use
cases. [Chapter 15](15-rest-and-mcp.md) turns the violations into error responses for REST and
MCP, and [Chapter 18](18-react-frontend.md) shows them next to the fields of the React forms.
[Chapter 16](16-events-with-kafka.md) turns the domain events into Kafka events between the modules.
