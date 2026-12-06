# 05 — Data, transactions, and consistency

!!! abstract "In short"
    - One use case changes one aggregate in one database transaction. Inside
      an aggregate, the data is always consistent.
    - Between modules, data is **eventually consistent**: a module learns
      about changes in another module through events, a moment later.
    - The **transactional outbox** makes sure that a change and its event are
      saved together, so no event is lost and none is sent for a change that
      was rolled back.
    - Each module owns its schema, its topics, and its files. Data that a
      module needs from another module is kept as a local copy, updated from
      events.

## The problem: a resolved ticket and a running clock

A support agent resolves a ticket. Two things must now happen: the Tickets
module saves the new state in its database, and the Service levels module
stops the deadline clock.

The obvious code does both in a row: save the ticket, then send a
`TicketResolved` event to Kafka. But consider what can go wrong. If the
database commit succeeds and the application crashes before the event is
sent, the ticket is resolved but the clock keeps running, and an hour later
the team lead receives a warning about a solved ticket. If the code sends
the event first and the database commit then fails, the clock stops for a
ticket that is still open, and its deadline is never watched again.

This is the **dual-write problem**. Two systems, here the database and
Kafka, cannot be updated together in one transaction. This chapter shows
how to design data and transactions so that such problems cannot occur.

## Transactions follow aggregates

A **transaction** is a group of changes that either all happen or none do.
The guarantees of a database transaction are often summarized as ACID:
atomic, consistent, isolated, and durable.

The rule of this book is simple: **one use case, one aggregate, one
transaction.** Resolving a ticket loads the ticket aggregate, calls
`resolve(solution)`, and saves the aggregate. The aggregate's invariants
([Chapter 03](03-domain-modelling.md)) hold at the end of every
transaction.

The transaction starts and ends in the use case, not in a repository and
not in a REST resource. Whether the ticket was resolved through the web
app, the partner API, or an AI agent, the transaction is the same.

### Two people, one ticket

Two support agents open the same ticket. One adds a comment while the other
resolves it. Without protection, the second save silently overwrites the
first.

**Optimistic locking** prevents this. Each aggregate has a version number
that increases with every change. When an agent saves, the database checks
that the version is still the one the agent loaded. If it is not, the save
is rejected, and the agent sees a message: "This ticket was changed in the
meantime. Please reload." Because such conflicts are rare, nobody has to
wait for locks.

## Strong inside, eventual between

Inside an aggregate, consistency is **strong**: after the transaction,
everything is right. Between aggregates, and especially between modules,
consistency is **eventual**. For a short time, two modules may see
different states, until the event between them has been processed.

In the helpdesk, this short time is usually a few hundred milliseconds.
The business can live with that, as long as the design takes it into
account.

The first thing to get right is time. When the Service levels module
receives `TicketResolved`, it stops the clock at the time recorded in the
event, not at the time it processes the event. If the event arrives a
second late, the deadline is still measured correctly.

The second is order. A `TicketAssigned` event may arrive before the module
has processed `TicketCreated`, if the two travel on different topics. A
consumer must be ready for events about things it has not seen yet, either
by waiting for the missing data or by creating a placeholder.

Finally, ask the business what a short delay means. For a deadline
warning, a second does not matter. For a payment, it might. And if two
parts truly need strong consistency between them, they probably belong in
one aggregate.

## The transactional outbox

The **transactional outbox** solves the dual-write problem. Instead of
sending the event to Kafka directly, the use case writes it into an
**outbox table** in the module's own database, in the same transaction as
the change:

```mermaid
sequenceDiagram
    participant UC as Use case
    participant DB as Module database
    participant R as Outbox relay
    participant K as Kafka
    UC->>DB: Begin transaction
    UC->>DB: Save ticket (state: resolved)
    UC->>DB: Insert TicketResolved into outbox
    UC->>DB: Commit
    R->>DB: Read new outbox entries
    R->>K: Publish TicketResolved
    R->>DB: Mark entry as sent
```

Either both the ticket and the event are saved, or neither is. A separate
step, the **outbox relay**, then reads new entries and publishes them to
Kafka. If the relay crashes after publishing but before marking the entry
as sent, it publishes the event again after a restart. The outbox therefore
delivers every event **at least once**, possibly more than once, and
consumers must be able to cope with that.

The relay can be part of the application, polling the outbox table, or a
tool that reads the database's change log, such as Debezium. This book
starts with the simpler first option.

## Idempotent consumers

Kafka, like the outbox, delivers events at least once. A consumer that
processes the same `TicketResolved` twice must not do any harm. Such a
consumer is called **idempotent**: processing an event once or several
times has the same effect.

Many operations are naturally idempotent when designed with care. Stopping
a clock that is already stopped, for example, changes nothing. Where that
is not the case, the consumer remembers which events it has processed.
Every event carries a unique ID, and the consumer stores the IDs it has
seen, in the same transaction as its own changes. Any ID it has already
seen is skipped.

Order matters as well. Events for the same ticket must be processed in the
order in which they happened. Kafka guarantees order within a *partition*,
and all events with the same key go to the same partition. Using the ticket
ID as the key therefore keeps each ticket's events in order
([Chapter 06](06-integration.md)).

## Local copies instead of shared tables

The Tickets module needs to know a customer's contract level, to show it to
the support agent and to sort the queue. But the Customers module owns that
data. There are three ways to get it:

| Approach | Problem |
| --- | --- |
| Join the Customers tables directly | The modules are coupled through the database; Customers can never change its tables |
| Call the Customers module on every request | Tickets stops working when Customers is slow or down |
| **Keep a local copy, updated from events** | The copy may be a moment out of date, which is acceptable here |

This book uses local copies. The Tickets module listens to
`ContractChanged` events and keeps a small table with exactly the data it
needs: the customer ID and the contract level, which decides who may open a
critical ticket. The Service levels module listens to the same events and
keeps what it needs: the calendar and the targets. Neither stores more than
it uses. Such a copy is also called a **read model**.

A local copy can always be rebuilt by reading the events again from the
beginning, as long as the topic keeps them. That is a good test of whether
a copy really is just a copy.

## Data ownership

Each module owns its data, and the infrastructure makes those borders real.
In the database, each module has its own schema and its own database user.
The user of the Tickets module cannot read the schema of the Customers
module, so an accidental join fails at once. In Kafka, each module writes
only to its own topics, which other modules may read. And in file storage,
each module has its own bucket.

Reports that need data from several modules are not built with
cross-module joins. Instead, they read the events into a separate reporting
store, or each module offers the figures it owns.

## Files and other kinds of data

### Attachments

Ticket attachments, such as screenshots and log files, do not belong in
the database. They are stored in **object storage**, a service that keeps
whole files under a name in a *bucket*. The database holds what the core
needs to know about each file: its name, type, size, and a checksum.

The file and its record cannot be saved in one transaction, but the right
order makes this safe. First store the file, then save the record. If the
record is never saved, an unused file remains in the bucket, and a regular
clean-up removes it. The reverse order would create records that point to
missing files.

### Embeddings

The AI feature "similar tickets" needs an **embedding** for each solved
ticket: a list of numbers that represents the meaning of its text. The
Tickets module stores them with the pgvector extension in its own
PostgreSQL schema. Embeddings are derived data; if the model changes, they
are simply calculated again from the tickets.

### History and audit

The business wants to know how a ticket developed: who changed the
priority, when it was assigned, what the customer was told. The domain
events already contain this history. In addition, the Tickets module keeps
an **audit trail** of who did what, when, and through which channel, in
its own schema.

Some applications go further and store *only* the events, rebuilding the
current state from them each time. This is called **event sourcing**. It is
powerful, but it adds complexity that most business applications do not
need. This book stores both the current state and the events, rather than
one instead of the other.

## Retention and deletion

Tickets contain personal data: names, email addresses, and sometimes more
in the text and the attachments. Data protection law, such as the GDPR in
the European Union, requires that such data is not kept longer than needed,
and that it can be deleted on request. Both are much easier when they are
planned into the design.

Start by deciding how long tickets, attachments, and events are kept, and
enforce those periods automatically. For deletion on request, use events
again. When a customer contact must be erased, the Customers module
publishes an event such as `ContactErased`, and every module that holds a
copy of the contact's data reacts to it.

Events need particular care, because they are copied to many places and
kept for a while. Keep personal data in them to what is needed; an event
can often carry a contact ID instead of a name and an email address. And
remember the logs ([Chapter 09](09-running-in-the-cloud.md)): personal data
does not belong there at all.

## Summary

| Situation | Approach |
| --- | --- |
| A change inside one aggregate | One transaction, optimistic locking |
| A change that other modules must learn about | Event through the transactional outbox |
| An event that may arrive twice | Idempotent consumer |
| Events that must stay in order | Same Kafka key, such as the ticket ID |
| Data from another module | Local copy, updated from events |
| Files | Object storage, with a record in the database |
| Personal data | Retention rules and erasure events |

## Where this is applied

[Chapter 14](14-persistence.md) maps the ticket aggregate to tables, adds optimistic locking and
Flyway migrations, and stores attachments in object storage. [Chapter 16](16-events-with-kafka.md)
builds the outbox, the relay, and the idempotent consumers with Kafka.
