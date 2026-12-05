# 14 — Persistence with PostgreSQL and file storage

!!! abstract "In short"
    - Each module has its own datasource, with its own database user and
      schema, and its own Flyway migrations. No module can read another
      module's tables, even by accident.
    - The persistence adapter maps aggregates to JPA entities and back. The
      domain carries no annotations; the mapping code is the price, and it
      is worth paying.
    - A version column detects conflicting changes. The adapter turns the
      database's complaint into the core's own `ConcurrentChange`.
    - Attachments go to a bucket in S3-compatible object storage: first the
      file, then its record. Downloads use short-lived links.

## The problem: the aggregate is not a table

The ticket of [Chapter 12](12-domain-core.md) has a sealed type for its
state, a list of comments, an optional assignment, and a version. A
database has tables with columns. Somewhere, one must be turned into the
other.

The quickest way is to put `@Entity` on the domain class and let Hibernate
handle it. Then the domain needs a no-argument constructor, setters or
field access for Hibernate, and annotations from Jakarta, and the core is
no longer plain Java. A sealed interface with five record implementations
also maps poorly to the usual entity patterns. This chapter keeps the
domain clean and puts the mapping where it belongs: in the persistence
adapter.

The second problem is ownership. The four modules run in one application,
next to each other. Nothing would stop the Tickets module from joining the
Customers tables, except the database itself, and this chapter makes sure
it does.

## What this chapter builds

| Path under `code/backend/` | What it holds |
| --- | --- |
| `app/src/main/resources/application.properties` | A datasource, persistence unit, and Flyway configuration per module |
| `tickets/adapters/src/main/resources/db/tickets/` | The Flyway migrations of the Tickets module |
| `tickets/adapters/.../adapters/persistence/` | JPA entities, the mapper, and the adapters for `Tickets`, `TicketQueries`, `CustomerContracts`, and `AuditTrail` |
| `tickets/adapters/.../adapters/storage/` | The adapter for `Attachments`, using object storage |

## One datasource per module

Each module connects to PostgreSQL with its own user, and each user may
use only its own schema ([Chapter 05](05-data-and-consistency.md)). In
Quarkus, that means a named datasource per module, a Hibernate ORM
persistence unit on top of it, and Flyway for each datasource:

```properties
quarkus.datasource."tickets".db-kind=postgresql
quarkus.datasource."tickets".jdbc.url=${HELPDESK_DB_URL}
quarkus.datasource."tickets".username=${TICKETS_DB_USER}
quarkus.datasource."tickets".password=${TICKETS_DB_PASSWORD}

quarkus.hibernate-orm."tickets".datasource=tickets
quarkus.hibernate-orm."tickets".packages=com.example.helpdesk.tickets.adapters.persistence
quarkus.hibernate-orm."tickets".database.default-schema=tickets

quarkus.flyway."tickets".migrate-at-start=true
quarkus.flyway."tickets".schemas=tickets
quarkus.flyway."tickets".locations=db/tickets
```

The other three modules have the same block with their own names. The
`packages` setting tells Hibernate which entities belong to which
persistence unit, so a `TicketEntity` can only ever be stored through the
Tickets datasource.

In production, the database team creates the four users and schemas, and
grants each user the rights to its own schema only. The application
receives the URL and the credentials as environment variables
([Chapter 23](23-running-on-kubernetes.md)). If code in the Tickets module
ever tried to read `customers.contracts`, the database would refuse with a
permission error, in the first test that ran it.

In development and tests, Dev Services start PostgreSQL for these
datasources automatically, one small container each, and Flyway creates the
schemas on startup.

## Migrations

The schema of each module is created and changed only by Flyway
migrations, plain SQL files in `src/main/resources/db/tickets/` of the
adapters module. Hibernate never changes the schema. The first migration of
the Tickets module, `V1__create_tickets.sql`, creates the ticket and its
comments:

```sql
create table tickets (
    id             uuid        primary key,
    number         text        not null unique,
    customer_id    text        not null,
    reporter_id    text        not null,
    title          text        not null,
    description    text        not null,
    category       text        not null,
    priority       text        not null,
    state          text        not null,
    team_id        text,
    agent_id       text,
    waiting_since  timestamptz,
    resolved_at    timestamptz,
    solution       text,
    closed_at      timestamptz,
    created_at     timestamptz not null,
    version        bigint      not null,
    constraint resolved_ticket_has_solution
        check (state <> 'RESOLVED' or solution is not null)
);

create index tickets_by_customer on tickets (customer_id, state, created_at);
create sequence ticket_numbers;

create table comments (
    id           uuid        primary key,
    ticket_id    uuid        not null references tickets (id),
    author_id    text        not null,
    author_kind  text        not null,
    text         text        not null,
    internal     boolean     not null,
    created_at   timestamptz not null
);
```

The check constraint repeats a rule of the domain. That is not a second
home for the rule; it is the last line of defense from
[Chapter 03](03-domain-modelling.md), and it catches a bug in the mapping
before it corrupts data.

Later migrations add the tables the other chapters need: the local copy of
contracts, the audit trail, and the attachments in this chapter; the
outbox and the table of processed events in
[Chapter 16](16-events-with-kafka.md); the embeddings in
[Chapter 19](19-ai-features.md). Two rules keep migrations safe. A
migration that has run anywhere is never edited again; a correction is a
new migration. And a migration must work while the previous version of the
application is still running, because both run side by side during a
deployment ([Chapter 10](10-change-over-time.md)).

## Entities in the adapter

The persistence adapter has its own classes for the tables, JPA entities
written in the style of Hibernate ORM with Panache, with public fields:

```java
@Entity
@Table(name = "tickets")
public class TicketEntity extends PanacheEntityBase {

    @Id
    public UUID id;
    public String number;
    @Column(name = "customer_id") public String customerId;
    @Column(name = "reporter_id") public String reporterId;
    public String title;
    public String description;
    public String category;
    public String priority;
    public String state;
    @Column(name = "team_id") public String teamId;
    @Column(name = "agent_id") public String agentId;
    @Column(name = "waiting_since") public Instant waitingSince;
    @Column(name = "resolved_at") public Instant resolvedAt;
    public String solution;
    @Column(name = "closed_at") public Instant closedAt;
    @Column(name = "created_at") public Instant createdAt;

    @Version
    public long version;

    @OneToMany(mappedBy = "ticket", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("createdAt")
    public List<CommentEntity> comments = new ArrayList<>();
}
```

These classes are not a model. They have no behavior, they follow the
tables exactly, and nothing outside the package `adapters.persistence`
may use them. The architecture test from
[Chapter 11](11-project-setup.md) makes sure of that.

### The mapper

A small mapper class turns a ticket's snapshot into an entity and back.
Most of it is copying fields. The interesting part is the state, which the
sealed type and record patterns make safe in both directions:

```java
static void copyState(TicketState state, TicketEntity entity) {
    entity.waitingSince = null;
    entity.resolvedAt = null;
    entity.solution = null;
    entity.closedAt = null;
    switch (state) {
        case New _ -> entity.state = "NEW";
        case Assigned _ -> entity.state = "ASSIGNED";
        case WaitingForCustomer(Instant since) -> {
            entity.state = "WAITING_FOR_CUSTOMER";
            entity.waitingSince = since;
        }
        case Resolved(Instant at, String solution) -> {
            entity.state = "RESOLVED";
            entity.resolvedAt = at;
            entity.solution = solution;
        }
        case Closed(Instant at) -> {
            entity.state = "CLOSED";
            entity.closedAt = at;
        }
    }
}

static TicketState state(TicketEntity entity) {
    return switch (entity.state) {
        case "NEW" -> new New();
        case "ASSIGNED" -> new Assigned(new TeamId(entity.teamId), new AgentId(entity.agentId));
        case "WAITING_FOR_CUSTOMER" -> new WaitingForCustomer(entity.waitingSince);
        case "RESOLVED" -> new Resolved(entity.resolvedAt, entity.solution);
        case "CLOSED" -> new Closed(entity.closedAt);
        default -> throw new IllegalStateException("Unknown ticket state: " + entity.state);
    };
}
```

The columns `team_id` and `agent_id` hold the ticket's `responsible`
assignment from Chapter 12. They stay filled while the ticket waits for the
customer and after it is resolved, and the `Assigned` state is read from
them.

Comments are only ever added, never changed, so the mapper adds an entity
for each comment that is not yet stored, and leaves the others alone.

Is the mapping worth it? It is code that must be written and tested, and it
grows with the model. In return, the domain stays free of persistence
concerns, the tables can be designed for the database rather than for the
object model, and a change to one does not force a change to the other. For
a core domain such as tickets, that is a good trade. For a simple module
that is mostly data, such as Customers, the entities and the domain model
are close to each other, and the mapper stays short.

### The repository adapter

The adapter for the `Tickets` port uses the entities and the mapper:

```java
@ApplicationScoped
class JpaTickets implements Tickets {

    @Override
    public Optional<Ticket> byNumber(TicketNumber number) {
        return TicketEntity.<TicketEntity>find("number", number.value())
                .firstResultOptional()
                .map(TicketMapper::toDomain);
    }

    @Override
    public void add(Ticket ticket) {
        var entity = new TicketEntity();
        TicketMapper.copy(ticket.snapshot(), entity);
        entity.persist();
    }

    @Override
    public long update(Ticket ticket) {
        var snapshot = ticket.snapshot();
        TicketEntity entity = TicketEntity.findById(snapshot.id().value());
        if (entity.version != snapshot.version()) {
            throw new ConcurrentChange();
        }
        TicketMapper.copy(snapshot, entity);
        try {
            TicketEntity.flush();
        } catch (OptimisticLockException e) {
            throw new ConcurrentChange();
        }
        return entity.version;
    }

    @Override
    public TicketNumber nextNumber() {
        var next = (Long) TicketEntity.getEntityManager()
                .createNativeQuery("select nextval('ticket_numbers')", Long.class)
                .getSingleResult();
        return new TicketNumber("HD-%06d".formatted(next));
    }

    // nextId() returns a random UUID
}
```

`update` deals with conflicts at two levels. The first check compares the
version that the use case loaded with the one in the persistence context.
The second is the database's: Hibernate adds the version to the `WHERE`
clause of its `UPDATE`, and when another transaction changed the row in the
meantime, no row matches, and Hibernate throws `OptimisticLockException`.
The adapter flushes explicitly, so that this happens inside `update` rather
than somewhere in the commit, and translates it into `ConcurrentChange`, an
exception the core defines. The use case never sees a JPA class.

## Queries with visibility

Lists use the `TicketQueries` port, which always receives a `Visibility`
([Chapter 13](13-use-cases-and-ports.md)). The adapter turns it into a
condition, and the `switch` makes sure that every kind of visibility is
handled:

```java
var conditions = new ArrayList<String>();
var parameters = new Parameters();

switch (visibility) {
    case OneOrganization(CustomerId customer) -> {
        conditions.add("customerId = :customer");
        parameters.and("customer", customer.value());
    }
    case AllOrganizations _ -> { }
}
if (!filter.states().isEmpty()) {
    conditions.add("state in :states");
    parameters.and("states", filter.stateNames());
}
filter.team().ifPresent(team -> {
    conditions.add("teamId = :team");
    parameters.and("team", team.value());
});
```

The result is read as `TicketSummary` records, without comments, sorted by
creation time. For paging, the adapter does not use page numbers. It
returns a cursor that contains the creation time and ID of the last ticket
on the page, and the next query continues after it. This is called
**keyset pagination**. It stays fast on the thousandth page, and a ticket
created while the user pages through the list does not shift every page by
one.

## Local copies

The Tickets module keeps a copy of each customer's contract, as
[Chapter 05](05-data-and-consistency.md) describes, in a table with exactly
what it needs:

```sql
create table customer_contracts (
    customer_id  text        primary key,
    level        text        not null,
    calendar     jsonb       not null,
    changed_at   timestamptz not null
);
```

The adapter for the `CustomerContracts` port reads from this table. The
Kafka consumer of [Chapter 16](16-events-with-kafka.md) writes to it, and
only if the event is newer than what the table already holds, compared by
`changed_at`. An old event that arrives late therefore cannot overwrite a
newer contract. If the copy does not know a customer yet, the adapter
answers with the most restrictive contract level, so that a missing copy
never grants more than the contract does.

## The audit trail

The `AuditTrail` port writes one row per action into the table
`audit_entries` of the module's schema: when it happened, the user, the
organization, the channel, the acting client, the action, and the ticket.
The adapter writes the row with the same entity manager as the change it
records, so both are part of the same transaction, and there is never a
change without its audit entry, or the other way round.

## Attachments in object storage

Attachments go to S3-compatible object storage
([Chapter 05](05-data-and-consistency.md)), in a bucket that belongs to the
Tickets module. The adapter uses the Quarkus Amazon S3 extension, which
works with any storage that speaks the S3 protocol:

```properties
quarkus.s3.endpoint-override=${S3_ENDPOINT}
quarkus.s3.path-style-access=true
quarkus.s3.aws.region=${S3_REGION}
quarkus.s3.aws.credentials.type=static
quarkus.s3.aws.credentials.static-provider.access-key-id=${TICKETS_S3_ACCESS_KEY}
quarkus.s3.aws.credentials.static-provider.secret-access-key=${TICKETS_S3_SECRET_KEY}
helpdesk.tickets.attachments.bucket=helpdesk-tickets-attachments
```

### Uploading

An upload passes several checks before anything is stored, in this order.

1. **The adapter checks the format.** The REST adapter receives the file as
   a multipart upload and streams it to a temporary file, stopping as soon
   as it exceeds the size limit. It determines the file type from the
   content, not from what the browser claims, and rejects types that are
   not on the allowed list.
2. **The company's scanner checks for malware.** The storage team offers a
   scanning service; the adapter sends the file there and rejects it if the
   scan fails.
3. **The use case checks the business rules.** `AddAttachment` checks that
   the user may see the ticket, that the ticket is open, and that the
   customer's contract allows another attachment.
4. **The file is stored, then its record.** The adapter puts the file into
   the bucket, and only then does the use case add a reference to the
   ticket and save it.

The order in the last step comes from
[Chapter 05](05-data-and-consistency.md). If the application crashes
between the two steps, a file without a record remains in the bucket, and
a nightly job removes such files. The reverse order would leave records
that point to nothing.

Storing the file is a few lines with the S3 client:

```java
@Override
public StoredFile store(TicketId ticket, IncomingFile file) {
    var key = ticket.value() + "/" + UUID.randomUUID();
    s3.putObject(PutObjectRequest.builder()
                    .bucket(bucket)
                    .key(key)
                    .contentType(file.type())
                    .build(),
            RequestBody.fromFile(file.path()));
    return new StoredFile(key, file.name(), file.type(), file.size(), file.sha256());
}
```

The key contains a random part rather than the file name, so two files
called `screenshot.png` never collide, and nobody can guess the key of
another file. The original name, the type, the size, and the checksum go
into the database with the reference.

### Downloading

The application does not stream files through itself. When a user opens an
attachment, the use case first checks that the user may see the ticket.
Only then does the adapter create a **presigned link**: a URL to the file
in the bucket, signed with the module's credentials, that works for a few
minutes only. The browser downloads the file directly from the storage,
which the storage team makes reachable through the gateway.

```java
@Override
public URI downloadLink(StoredFile file, Duration validFor) {
    var request = GetObjectPresignRequest.builder()
            .signatureDuration(validFor)
            .getObjectRequest(get -> get.bucket(bucket).key(file.key())
                    .responseContentDisposition("attachment; filename=\"" + safeName(file.name()) + "\""))
            .build();
    return URI.create(presigner.presignGetObject(request).url().toString());
}
```

The `Content-Disposition` header makes the browser save the file instead of
showing it. A file that a customer uploaded is never displayed inside the
helpdesk's own pages, because it might contain a script.

In development and tests, the Dev Services of the S3 extension start a
local S3-compatible service, and create the bucket.

## Testing the adapters

The persistence adapters are tested against a real PostgreSQL, started by
Dev Services, because the questions they answer are about the database.
Does the mapping store and load every state? Does the check constraint
accept every valid ticket? Does an outdated save raise `ConcurrentChange`?
Does a customer's list really contain only that customer's tickets?
[Chapter 20](20-testing.md) shows these tests, and the shared test suite
that runs against both the adapter and the in-memory fake.

## The theory behind this chapter

Transactions, optimistic locking, local copies, data ownership, and the
handling of files come from [Chapter 05](05-data-and-consistency.md). The
rule that the domain carries no framework annotations is part of the
hexagon in [Chapter 04](04-architecture.md), and visibility as a parameter
of every query comes from [Chapter 07](07-security-and-identity.md).
