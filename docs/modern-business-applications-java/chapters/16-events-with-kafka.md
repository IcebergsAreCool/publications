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
| `backend/tickets/adapters/.../adapters/messaging/` | The outbox writer, the event mapper, and the consumers of the Tickets module |
| `backend/tickets/adapters/src/main/resources/events/` | The JSON schemas of the module's events |
| `backend/platform/.../platform/messaging/` | The outbox relay and the table of processed events, shared by all modules |
| `backend/*/adapters/src/main/resources/db/*/` | Migrations for each module's outbox and processed events |
| `deploy/terraform/kafka/` | Topics and access rights in the central Kafka |

## Topics

Each module writes to exactly one topic, and only that module may write to
it:

| Topic | Written by | Key | Events | Read by |
| --- | --- | --- | --- | --- |
| `helpdesk.customers` | Customers | Customer ID | `ContractChanged`, `ContactErased` | Tickets, Service levels |
| `helpdesk.tickets` | Tickets | Ticket ID | `TicketCreated`, `FirstResponseGiven`, `TicketWaitingForCustomer`, `CustomerReplied`, `TicketResolved`, `TicketReopened`, `TicketClosed` | Teams, Service levels, Tickets |
| `helpdesk.teams` | Teams | Ticket ID or team ID | `TicketAssigned`, `TeamMembershipChanged` | Tickets |
| `helpdesk.service-levels` | Service levels | Ticket ID | `DeadlineAtRisk`, `DeadlineMissed` | Teams, Tickets |

The key decides the order ([Chapter 06](06-integration.md)). All events for
one ticket carry the ticket's ID as their key, land in the same partition,
and are read in the order they were written. The Service levels module
therefore never sees `TicketResolved` before `TicketCreated` for the same
ticket.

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
previous one ([Chapter 22](22-build-and-ship.md)). In the build, a test
serializes one example of every event and validates it against its schema,
so the code and the schema cannot drift apart.

## From domain event to message

The domain events of [Chapter 12](12-domain-core.md) are Java records in
the core. The messaging adapter turns each one into a message with a
`switch` over the sealed interface:

```java
OutboxEntry toEntry(TicketEvent event) {
    return switch (event) {
        case TicketCreated e -> entry(e.ticketId(), "TicketCreated", 1, e.createdAt(),
                new TicketCreatedV1(e.ticketId(), e.number(), e.customerId(), e.category(), e.priority()));
        case TicketResolved e -> entry(e.ticketId(), "TicketResolved", 1, e.resolvedAt(),
                new TicketResolvedV1(e.ticketId(), e.customerId(), e.teamId(), e.resolvedBy()));
        case TicketReopened e -> entry(e.ticketId(), "TicketReopened", 1, e.reopenedAt(),
                new TicketReopenedV1(e.ticketId(), e.reason()));
        // one line for each of the other events
    };
}
```

The records with the suffix `V1` are the message formats. They live in the
adapter, not in the core, because they are the contract with other modules,
and they must not change when the domain changes. When the domain's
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
trace context, so that the event can later be linked to the request that
caused it.

## The relay

The relay is a scheduled job in the platform module that every module uses
for its own outbox. It reads unpublished entries in order, sends them to
Kafka, and marks them as published:

```java
@Scheduled(every = "${helpdesk.outbox.interval:1s}",
           concurrentExecution = Scheduled.ConcurrentExecution.SKIP)
void relay() {
    QuarkusTransaction.requiringNew().run(() -> {
        if (!outbox.tryLock()) {
            return;   // another instance is relaying right now
        }
        for (var entry : outbox.unpublished(100)) {
            try (var _ = traceContexts.restore(entry.traceparent())) {
                emitter.sendMessageAndAwait(toMessage(entry));
            }
            entry.markPublished(clock.instant());
        }
    });
}

private Message<String> toMessage(OutboxEntry entry) {
    return Message.of(entry.payload()).addMetadata(OutgoingKafkaRecordMetadata.<String>builder()
            .withTopic(entry.topic())
            .withKey(entry.messageKey())
            .build());
}
```

The details matter here, because this small loop is where "no event is
lost" is either true or not.

**One relay at a time.** The helpdesk runs at least two instances. If both
relayed at the same moment, one might send a ticket's second event before
the other sends its first. `tryLock` takes a PostgreSQL advisory lock for
the duration of the transaction, and an instance that does not get it skips
this round. The order of the outbox is therefore the order on Kafka.

**Wait for Kafka.** `sendMessageAndAwait` returns only when Kafka has
confirmed the write. Kafka's producer waits for all replicas and avoids
duplicates from its own retries by default, so a confirmed event is safely
stored. If Kafka cannot be reached, the call fails, the transaction is
rolled back, and the next run tries the same entries again.

**At least once.** If the relay crashes after Kafka confirmed some entries
but before the commit, those entries are sent again after the restart.
Consumers must cope with that, which is the next section's topic.

**Keep the trace.** While it sends an entry, the relay makes the trace
context that was stored with the entry the current one. The Kafka
connector writes it into the record's `traceparent` header, and the work
of every consumer appears in the same trace as the request that caused the
event, even if it happens minutes later.

The emitter is configured with the module's channel, and the module's own
Kafka credentials ([Chapter 23](23-running-on-kubernetes.md)):

```properties
mp.messaging.outgoing.tickets-out.connector=smallrye-kafka
mp.messaging.outgoing.tickets-out.topic=helpdesk.tickets
```

A second scheduled job deletes published entries after seven days. Until
then, the outbox is also a useful record of what the module has published.

## Consuming events

A consumer is a driving adapter: it receives an event and calls a use case.
The Service levels module consumes the ticket events like this:

```java
@ApplicationScoped
public class TicketEventsConsumer {

    private static final String CONSUMER = "service-levels";

    // fields and constructor: reader, processed events, use cases, actors

    @Incoming("service-levels-ticket-events")
    @Blocking
    @Retry(maxRetries = 3, delay = 1, delayUnit = ChronoUnit.SECONDS)
    public void on(String payload) {
        var event = reader.read(payload);
        QuarkusTransaction.requiringNew().run(() -> {
            if (!processed.firstTime(CONSUMER, event.eventId())) {
                return;
            }
            var actor = Actor.forEvent("tickets");
            switch (event) {
                case TicketCreated e -> startClock.start(new StartClockCommand(e.ticketId(), e.customerId(), e.occurredAt()), actor);
                case TicketWaitingForCustomer e -> pauseClock.pause(e.ticketId(), e.occurredAt(), actor);
                case CustomerReplied e -> resumeClock.resume(e.ticketId(), e.occurredAt(), actor);
                case TicketResolved e -> stopClock.stop(e.ticketId(), e.occurredAt(), actor);
                case TicketReopened e -> resumeClock.resume(e.ticketId(), e.occurredAt(), actor);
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
ticket events, records with only the fields it needs. The `reader` turns
the JSON into one of them, based on `type` and `version`. Everything it
does not know, such as `FirstResponseGiven` or a future version 2 of an
event, becomes `Ignored`. Reading only what it needs, and ignoring the
rest, is called being a **tolerant reader**. It is why a producer can add
fields and events without breaking anyone.

The channel's configuration names the topic, the consumer group, and what
happens to failures:

```properties
mp.messaging.incoming.service-levels-ticket-events.connector=smallrye-kafka
mp.messaging.incoming.service-levels-ticket-events.topic=helpdesk.tickets
mp.messaging.incoming.service-levels-ticket-events.group.id=helpdesk-service-levels
mp.messaging.incoming.service-levels-ticket-events.auto.offset.reset=earliest
mp.messaging.incoming.service-levels-ticket-events.failure-strategy=dead-letter-queue
mp.messaging.incoming.service-levels-ticket-events.dead-letter-queue.topic=helpdesk.service-levels.dead-letters
```

Channel names start with the module's name, because all modules share one
application, and two modules that read the same topic need two channels
with two consumer groups. Each group receives every event once; the
instances of the application share the partitions within each group.

### Retries and dead letters

Some failures are temporary: the database is briefly unreachable, or a
lock times out. `@Retry` from SmallRye Fault Tolerance tries such an event
three more times, a second apart. Other failures are permanent: a payload
that cannot be read, or an event about a contract that violates a rule. No
number of retries helps, and a consumer that keeps trying blocks every
event behind it in the partition.

When the retries are used up, the dead-letter strategy sends the event to
the topic `helpdesk.service-levels.dead-letters`, with the error in its
headers, and the consumer continues with the next event. A metric counts
dead letters, and an alert calls the application team when one arrives
([Chapter 21](21-observability.md)). The runbook explains how to look at
the event, fix the cause, and send it back to the original topic with a
small script. Since the consumer is idempotent, sending an event again is
always safe.

## Local copies from events

The Tickets module keeps its copy of contracts up to date with a consumer
of `helpdesk.customers`. Its use case writes the contract level and
calendar into the table `customer_contracts` from
[Chapter 14](14-persistence.md), but only if the event is newer than the
row. The Service levels module does the same with the response and
resolution targets.

A copy can be rebuilt at any time by resetting the consumer group to the
beginning of the topic, because Kafka keeps the events. For that to work,
the topic `helpdesk.customers` is configured with *log compaction*: Kafka
keeps at least the latest event for each customer, forever, instead of
deleting events after a fixed time.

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

Each module connects to Kafka as its own user, such as
`helpdesk-tickets`, and the access rights give each user write access to
its own topic, read access to the topics it consumes, and access to its
own consumer groups. A bug that made the Teams module publish to
`helpdesk.tickets` would fail with an authorization error, not corrupt
another module's stream. The schema files from above are registered by the
same pipeline ([Chapter 22](22-build-and-ship.md)).

## Running it locally

In development and tests, Dev Services start a Kafka-compatible broker in a
container. Topics are created automatically when the application first
uses them; the number of partitions can be set to match production with
`quarkus.kafka.devservices.topic-partitions.helpdesk.tickets=12`. The Dev UI
shows the topics, and the messages in them, which is the quickest way to
see what a module has published.

## The theory behind this chapter

The outbox, idempotent consumers, local copies, and the dual-write problem
come from [Chapter 05](05-data-and-consistency.md). Topics, keys,
partitions, consumer groups, dead-letter topics, and event schemas come
from [Chapter 06](06-integration.md), and keeping topics and access rights
as code from [Chapter 09](09-running-in-the-cloud.md).
