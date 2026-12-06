# 16 — Domain events with Kafka

!!! abstract "In short"
    - Each module publishes its events to its own Kafka topic, keyed by the
      ID of the thing they are about, so that events for one ticket stay in
      order.
    - Events are written to an outbox table in the same transaction as the
      change. A relay publishes them to Kafka. No event is lost, and none is
      published for a change that was rolled back.
    - Consumers are idempotent: they record each event's ID in the same
      transaction as their own change, and skip events they have already
      processed. Events that keep failing go to a dead-letter topic.
    - Topics, access rights, and event schemas are kept as code in the
      repository, and applied to the central Kafka by its owners' pipeline.

## The problem: four modules, one truth

When an agent resolves a ticket, three other places must learn about it.
The Service levels module must stop the clock. The Teams module must lower
the agent's workload. And the Tickets module itself must store an embedding
of the solved ticket for the search for similar tickets. If any of these
misses the event, the helpdesk is wrong in a way that nobody notices for a
while: a warning about a solved ticket, an agent who never gets new work,
a solution that is never suggested again.

[Chapter 05](05-data-and-consistency.md) showed the dual-write problem and
its solution, the transactional outbox, and
[Chapter 06](06-integration.md) showed how Kafka keeps events in order and
delivers them at least once. This chapter builds both, and the consumers
that cope with what "at least once" means.

## What this chapter builds

| Path | What it holds |
| --- | --- |
| `backend/*/adapters/.../adapters/messaging/` | Each module's outbox writer, event mapper, message records, and consumers |
| `backend/*/adapters/src/main/resources/events/` | The JSON schemas of each module's events |
| `backend/*/adapters/.../adapters/config/` | Each module's outbox, relay, and table of processed events, bound to its schema and channel |
| `backend/platform/.../platform/messaging/` | The outbox, the relay and its schedule, the table of processed events, and the reading and writing of the envelope, shared by all modules |
| `backend/*/adapters/src/main/resources/db/*/` | Migrations for each module's outbox and processed events |
| `backend/app/src/test/.../messaging/` | The tests that validate every event against its schema |
| `deploy/terraform/kafka/` | Topics and access rights in the central Kafka |
| `deploy/schemas/register-schemas.sh` | The registration of the schemas in the company's schema registry |

## Topics

Each module writes to exactly one topic, and only that module may write to
it:

| Topic | Written by | Key | Events | Read by |
| --- | --- | --- | --- | --- |
| `helpdesk.customers` | Customers | Customer ID, or contact ID for an erasure | `ContractChanged`, `ContactErased` | Tickets, Service levels |
| `helpdesk.tickets` | Tickets | Ticket ID | `TicketCreated`, `FirstResponseGiven`, `TicketWaitingForCustomer`, `CustomerReplied`, `TicketReclassified`, `TicketResolved`, `TicketReopened`, `TicketClosed` | Teams, Service levels, Tickets |
| `helpdesk.teams` | Teams | Ticket ID or team ID | `TicketAssigned`, `TeamMembershipChanged` | Tickets |
| `helpdesk.service-levels` | Service levels | Ticket ID | `DeadlineAtRisk`, `DeadlineMissed` | Teams, Tickets |

The key decides the order ([Chapter 06](06-integration.md)). All events for
one ticket carry the ticket's ID as their key, land in the same partition,
and are read in the order they were written. The Service levels module
therefore never sees `TicketResolved` before `TicketCreated` for the same
ticket. The Teams module keys `TicketAssigned` by the ticket, too, so the
assignment stays in order with the ticket's other events, and
`TeamMembershipChanged` by the team. That event carries the team's complete
lists of members and customers, not what changed, so a reader only ever
needs the latest one.

The Tickets module reads its own topic, too. Suggesting a triage and
storing embeddings ([Chapter 19](19-ai-features.md)) happen after a ticket
was created or resolved, not during the request, so a slow model never
delays the user.

## The format of an event

Every event is a JSON document that starts with the same envelope,
followed by the data that its readers need:

```json
{
  "eventId": "7f3c1e9a-4b8d-4c55-9e0f-2a6b1d3c8e71",
  "type": "TicketResolved",
  "version": 1,
  "occurredAt": "2026-11-23T14:05:12Z",
  "ticketId": "1c9f7a52-6a1e-4f0e-b7a3-5d2c8e9b4f10",
  "customerId": "acme",
  "teamId": "network",
  "resolvedBy": "agent-0815"
}
```

The envelope of [Chapter 06](06-integration.md) gains one field here:
`version`, the version of this event type's schema. Readers check it, and
skip versions they do not know. That is what makes it possible to publish a
second version of an event next to the first one later
([Chapter 24](24-evolving.md)). The trace context does not go into the JSON.
It travels as a Kafka record header, `traceparent`, where OpenTelemetry
looks for it ([Chapter 21](21-observability.md)).

### Schemas

Each event type and version has a JSON Schema in the producing module, for
example `events/ticket-resolved-v1.schema.json`:

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://helpdesk.example.com/events/ticket-resolved-v1",
  "title": "TicketResolved, version 1",
  "type": "object",
  "required": ["eventId", "type", "version", "occurredAt", "ticketId", "customerId", "teamId", "resolvedBy"],
  "properties": {
    "eventId":    { "type": "string", "format": "uuid" },
    "type":       { "const": "TicketResolved" },
    "version":    { "const": 1 },
    "occurredAt": { "type": "string", "format": "date-time" },
    "ticketId":   { "type": "string", "format": "uuid" },
    "customerId": { "type": "string" },
    "teamId":     { "type": "string" },
    "resolvedBy": { "type": "string" }
  }
}
```

The schema does not forbid additional properties. A new optional field is
therefore a compatible change, and readers that do not know it simply
ignore it. The pipeline registers each schema in the company's schema
registry, which rejects a new version that is not compatible with the
previous one. The release job does that with a small script,
`deploy/schemas/register-schemas.sh`, which registers every schema file as
a subject of its own, such as `helpdesk.ticket-resolved-v1`, and fails the
release if the registry refuses one ([Chapter 22](22-build-and-ship.md)).

In the build, a test for each module serializes one example of every event
and validates it against its schema, with the help of a small class in the
tests, `EventSchemas`, which finds the schema from the event's name. The
code and the schema cannot drift apart.

## From domain event to message

The domain events of [Chapter 12](12-domain-core.md) are Java records in
the core. The messaging adapter turns each one into a message with a
`switch` over the sealed interface:

```java
public OutboxEntry toEntry(TicketEvent event) {
    return switch (event) {
        case TicketCreated e -> entry(e.ticketId(), "TicketCreated", 1, e.createdAt(),
                new TicketCreatedV1(e.ticketId().value(), e.number().value(), e.customerId().value(),
                        e.category().name(), e.priority().name()));
        case TicketResolved e -> entry(e.ticketId(), "TicketResolved", 1, e.resolvedAt(),
                new TicketResolvedV1(e.ticketId().value(), e.customerId().value(), e.teamId().value(),
                        e.resolvedBy().value()));
        case TicketReopened e -> entry(e.ticketId(), "TicketReopened", 1, e.reopenedAt(),
                new TicketReopenedV1(e.ticketId().value(), e.reason()));
        // one case for each of the other events
    };
}

private OutboxEntry entry(TicketId ticket, String type, int version, Instant occurredAt, Object data) {
    // the ticket's ID as key: all events of one ticket stay in order
    return events.entry(TOPIC, ticket.value().toString(), type, version, occurredAt, data);
}
```

The records with the suffix `V1` are the message formats, and they hold
only plain values: strings, UUIDs, and lists. They live in the adapter, not
in the core, because they are the contract with other modules, and they
must not change when the domain changes. `OutgoingEvents` from the platform
module writes the envelope first and then the record's fields, so every
module's events start the same way. When the domain's
`TicketCreated` gains a field, the message only gains it if the module
decides to publish it.

There is no `default` branch. A new domain event that nobody maps does not
compile.

## Writing to the outbox

The `TicketEvents` port has one method, `publish(List<TicketEvent>)`. Its
adapter does not talk to Kafka at all. It writes each event into the outbox
table of the module's schema, with the same entity manager as the use
case's other changes:

```sql
create table outbox (
    position     bigint      generated always as identity primary key,
    event_id     uuid        not null,
    topic        text        not null,
    message_key  text        not null,
    payload      jsonb       not null,
    traceparent  text,
    created_at   timestamptz not null,
    published_at timestamptz
);

create index outbox_unpublished on outbox (position) where published_at is null;
```

Because the use case runs in one transaction
([Chapter 13](13-use-cases-and-ports.md)), the ticket and its events are
committed together, or not at all. The adapter also stores the current
trace context as a `traceparent`, so that the event can later be linked to
the request that caused it.

## The relay

The relay is a class in the platform module, `OutboxRelay`. Each module
creates one for its own outbox and its own channel, and a scheduled job,
`OutboxSchedule`, runs all of them every second; a failure in one module
does not stop the others. A relay reads unpublished entries in order,
sends them to Kafka, and marks them as published:

```java
public void relay() {
    QuarkusTransaction.requiringNew().run(() -> {
        if (!outbox.tryLock()) {
            return;   // another instance is relaying right now
        }
        for (var entry : outbox.unpublished(BATCH)) {
            emitter.sendMessageAndAwait(toMessage(entry));
            outbox.markPublished(entry, clock.instant());
        }
        pending.set(outbox.pending());
    });
}

private static Message<String> toMessage(Outbox.PendingEntry entry) {
    return Message.of(entry.payload())
            .addMetadata(OutgoingKafkaRecordMetadata.<String>builder()
                    .withTopic(entry.topic())
                    .withKey(entry.messageKey())
                    .build())
            .addMetadata(TracingMetadata.withCurrent(TraceContexts.fromTraceparent(entry.traceparent())));
}
```

The details matter here, because this small loop is where "no event is
lost" is either true or not.

**One relay at a time.** The helpdesk runs at least two instances. If both
relayed at the same moment, one might send a ticket's second event before
the other sends its first. `tryLock` takes a PostgreSQL advisory lock, named
after the module, for the duration of the transaction, and an instance that
does not get it skips this round. The order of the outbox is therefore the
order on Kafka.

**Wait for Kafka.** `sendMessageAndAwait` returns only when Kafka has
confirmed the write. Kafka's producer waits for all replicas and avoids
duplicates from its own retries by default, so a confirmed event is safely
stored. If Kafka cannot be reached, the call fails, the relay logs the
error code `HD-KAFKA-001`, the transaction is rolled back, and the next run
tries the same entries again. The gauge `helpdesk.outbox.pending` shows how
many entries are waiting ([Chapter 21](21-observability.md)).

**At least once.** If the relay crashes after Kafka confirmed some entries
but before the commit, those entries are sent again after the restart.
Consumers must cope with that, which is the next section's topic.

**Keep the trace.** The relay attaches the trace context that was stored
with the entry to the message, as `TracingMetadata`. The Kafka connector's
span becomes part of the request's trace, and the connector writes the
context into the record's `traceparent` header. The work of every consumer
therefore appears in the same trace as the request that caused the event,
even if it happens minutes later.

The emitter is configured with the module's channel, and the module's own
Kafka credentials ([Chapter 23](23-running-on-kubernetes.md)):

```properties
mp.messaging.outgoing.tickets-out.connector=smallrye-kafka
mp.messaging.outgoing.tickets-out.topic=helpdesk.tickets
%prod.mp.messaging.outgoing.tickets-out.sasl.jaas.config=${tickets.kafka.jaas}
```

Each module's configuration class receives the emitter as a field, with
`@Channel("tickets-out")`, and produces the module's `OutboxRelay` with it.
The schedule waits five seconds after the start before its first run,
because the channels connect during the start. A second scheduled job
deletes published entries after seven days, at night. Until then, the
outbox is also a useful record of what the module has published.

## Consuming events

A consumer is a driving adapter: it receives an event and calls a use case.
The Service levels module consumes the ticket events like this:

```java
@ApplicationScoped
@InModule("service-levels")
public class TicketEventsConsumer {

    private static final String CONSUMER = "service-levels-ticket-events";

    // fields and constructor: the JSON mapper, the processed events, and two use cases

    @Incoming("service-levels-ticket-events")
    @Blocking
    @Retry(maxRetries = 3, delay = 1, delayUnit = ChronoUnit.SECONDS, abortOn = UnreadableEvent.class)
    public void on(String payload) {
        var event = read(payload);
        QuarkusTransaction.requiringNew().run(() -> {
            if (!processed.firstTime(CONSUMER, event.eventId())) {
                return;
            }
            var actor = Actor.forEvent("tickets");
            switch (event) {
                case TicketCreated e -> startClock.start(
                        new StartClockCommand(e.ticket(), e.customer(), e.priority(), e.at()), actor);
                case FirstResponseGiven e -> clocks.respond(e.ticket(), e.at(), actor);
                case TicketWaitingForCustomer e -> clocks.pause(e.ticket(), e.at(), actor);
                case CustomerReplied e -> clocks.resume(e.ticket(), e.at(), actor);
                case TicketReclassified e -> clocks.reprioritize(e.ticket(), e.priority(), actor);
                case TicketResolved e -> clocks.stop(e.ticket(), e.at(), actor);
                case TicketReopened e -> clocks.resume(e.ticket(), e.at(), actor);
                case Ignored _ -> { }
            }
        });
    }
}
```

The consumer starts the transaction itself, so that two things happen in
it: `firstTime` inserts the event's ID into the table `processed_events` of
the module's schema, and the use case, which joins the transaction, makes
its change. If the ID is already in the table, the event was processed
before, and the consumer does nothing. Either both the change and the ID
are committed, or neither is. That is what makes the consumer idempotent
([Chapter 05](05-data-and-consistency.md)).

The classes in the `switch` are the Service levels module's own view of the
ticket events, a sealed interface with records that have only the fields it
needs. The method `read` turns the JSON into one of them, based on `type`
and `version`, with the help of `IncomingEvent` from the platform module,
which reads the envelope. Everything it does not know, such as
`TicketClosed` or a future version 2 of an event, becomes `Ignored`.
Reading only what it needs, and ignoring the rest, is called being a
**tolerant reader**. It is why a producer can add fields and events without
breaking anyone.

The Tickets module's consumer of its own events needs no table of processed
events. It calls the model, which may take seconds, outside of any
transaction, and its use cases check for themselves whether the work was
done already: a ticket that has a suggestion gets no second one
([Chapter 19](19-ai-features.md)).

The channel's configuration names the topic, the consumer group, and what
happens to failures:

```properties
mp.messaging.incoming.service-levels-ticket-events.connector=smallrye-kafka
mp.messaging.incoming.service-levels-ticket-events.topic=helpdesk.tickets
mp.messaging.incoming.service-levels-ticket-events.group.id=helpdesk-service-levels-ticket-events
mp.messaging.incoming.service-levels-ticket-events.auto.offset.reset=earliest
mp.messaging.incoming.service-levels-ticket-events.failure-strategy=dead-letter-queue
mp.messaging.incoming.service-levels-ticket-events.dead-letter-queue.topic=helpdesk.service-levels.dead-letters
```

Channel names start with the module's name, because all modules share one
application, and two modules that read the same topic need two channels
with two consumer groups. Each group receives every event once; the
instances of the application share the partitions within each group. The
group's name is the channel's name with the prefix `helpdesk-`, so it
starts with the module's name, too, which the access rights below rely on.

### Retries and dead letters

Some failures are temporary: the database is briefly unreachable, or a
lock times out. `@Retry` from SmallRye Fault Tolerance tries such an event
three more times, a second apart. Other failures are permanent: a payload
that cannot be read, or an event about a contract that violates a rule. No
number of retries helps, and a consumer that keeps trying blocks every
event behind it in the partition. `read` therefore throws
`UnreadableEvent` for a payload it cannot read, and `abortOn` skips the
retries for it.

When the retries are used up, the dead-letter strategy sends the event to
the module's dead-letter topic, here `helpdesk.service-levels.dead-letters`,
with the error in its headers, and the consumer continues with the next
event. A metric counts dead letters, and an alert calls the application
team when one arrives ([Chapter 21](21-observability.md)). The runbook
explains how to look at the event, fix the cause, and copy it back to the
original topic with the messaging team's replay tool. Since the consumer is
idempotent, sending an event again is always safe.

## Local copies from events

The Tickets module keeps its copy of contracts up to date with a consumer
of `helpdesk.customers`. Its use case writes the contract level into the
table `customer_contracts` from [Chapter 14](14-persistence.md), but only
if the event is newer than the row. The Service levels module does the same
with the support hours and the response and resolution targets.

A copy can be rebuilt at any time by resetting the consumer group to the
beginning of the topic, because Kafka keeps the events. For that to work,
the topic `helpdesk.customers` is configured with *log compaction*: Kafka
keeps at least the latest event for each key, forever, instead of deleting
events after a fixed time. That is why `ContactErased` is keyed by the
contact and not by the customer: with the customer's key, a contact's
erasure would replace the customer's latest contract.

Order between topics is not guaranteed. A new customer's first ticket may
reach the Service levels module before the customer's `ContractChanged`.
The clock is then created without targets, in a waiting state, and starts
counting from the ticket's creation time as soon as the contract arrives.
Because the clock uses the times in the events rather than the time of
processing, the deadline is still right.

## Topics and access rights as code

The topics, their settings, and who may read and write them belong to the
application, but they live in the central Kafka of the messaging team. They
are described in Terraform in `deploy/terraform/kafka/`, using a module
that the messaging team provides with the company's standard settings:

```hcl
module "topic_tickets" {
  source     = "git::https://git.example.com/messaging/terraform-modules.git//topic?ref=v4.2.0"
  name       = "helpdesk.tickets"
  partitions = 12
  retention  = "14d"
}

resource "kafka_acl" "tickets_write" {
  resource_name       = "helpdesk.tickets"
  resource_type       = "Topic"
  acl_principal       = "User:helpdesk-tickets"
  acl_host            = "*"
  acl_operation       = "Write"
  acl_permission_type = "Allow"
}
```

The four topics of the modules have twelve partitions for the tickets and
three for the rest, and keep their events for fourteen days; the customers'
topic is compacted instead. Each module that consumes events has a
dead-letter topic with one partition, which keeps its events for thirty
days, long enough to look at them after a holiday.

Each module connects to Kafka as its own user, such as
`helpdesk-tickets`, and the access rights give each user write access to
its own topic and its dead-letter topic, read access to the topics it
consumes, and access to the consumer groups whose names start with
`helpdesk-` and the module's name. A bug that made the Teams module publish to
`helpdesk.tickets` would fail with an authorization error, not corrupt
another module's stream.

## Running it locally

In development and tests, Dev Services start a Kafka-compatible broker in a
container. Dev Services create the four topics with the numbers of
partitions they have in production; the topic's name is quoted, because it
contains dots:

```properties
quarkus.kafka.devservices.topic-partitions."helpdesk.tickets"=12
quarkus.kafka.devservices.topic-partitions."helpdesk.customers"=3
```

Other topics, such as the dead-letter topics, are created automatically
when the application first uses them. The Dev UI shows the topics, and the
messages in them, which is the quickest way to see what a module has
published.

## The theory behind this chapter

The outbox, idempotent consumers, local copies, and the dual-write problem
come from [Chapter 05](05-data-and-consistency.md). Topics, keys,
partitions, consumer groups, dead-letter topics, and event schemas come
from [Chapter 06](06-integration.md), and keeping topics and access rights
as code from [Chapter 09](09-running-in-the-cloud.md).
