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
| `tickets/adapters/src/main/resources/db/dev/` | What the database team does in production, for Dev Services |
| `tickets/adapters/.../adapters/persistence/` | JPA entities, the mapper, and the adapters for `Tickets`, `TicketQueries`, the local copies, and `AuditTrail` |
| `tickets/adapters/.../adapters/storage/` | The adapter for `Attachments`, the check of file types, the malware scanner, and the clean-up of orphaned files |

## One datasource per module

Each module connects to PostgreSQL with its own user, and each user may
use only its own schema ([Chapter 05](05-data-and-consistency.md)). In
Quarkus, that means a named datasource per module, a Hibernate ORM
persistence unit on top of it, and Flyway for each datasource:

```properties
quarkus.datasource.tickets.db-kind=postgresql
%prod.quarkus.datasource.tickets.jdbc.url=${HELPDESK_DB_URL}
%prod.quarkus.datasource.tickets.username=${TICKETS_DB_USER}
%prod.quarkus.datasource.tickets.password=${TICKETS_DB_PASSWORD}
quarkus.datasource.tickets.devservices.image-name=pgvector/pgvector:pg17
quarkus.datasource.tickets.devservices.init-script-path=db/dev/tickets.sql

quarkus.hibernate-orm.tickets.datasource=tickets
quarkus.hibernate-orm.tickets.schema-management.strategy=none
quarkus.hibernate-orm.tickets.packages=com.example.helpdesk.tickets.adapters.persistence
quarkus.hibernate-orm.tickets.database.default-schema=tickets

quarkus.flyway.tickets.migrate-at-start=true
quarkus.flyway.tickets.schemas=tickets
quarkus.flyway.tickets.locations=db/tickets
```

The other three modules have the same block with their own names. The
`packages` setting tells Hibernate which entities belong to which
persistence unit, so a `TicketEntity` can only ever be stored through the
Tickets datasource. The address and the credentials carry the prefix
`%prod.`, the production profile: in development and tests, Dev Services
fill them in.

In production, the database team creates the four users and schemas, and
grants each user the rights to its own schema only. The application
receives the URL and the credentials as environment variables
([Chapter 23](23-running-on-kubernetes.md)). If code in the Tickets module
ever tried to read `customers.contracts`, the database would refuse with a
permission error, in the first test that ran it.

The database team also makes each module's schema the default of its
user, its `search_path`, and the Tickets user gets the pgvector extension
in the shared `public` schema ([Chapter 19](19-ai-features.md)). Hibernate
does not need the default, because its mapping names the schema, but the
few native SQL statements of the adapters do, such as the one that draws
the next ticket number.

In development and tests, Dev Services start PostgreSQL for these
datasources automatically, one small container each, with the pgvector
image. A short script, `db/dev/tickets.sql`, does once what the database
team does in production, and Flyway creates the tables on startup.

## Migrations

The schema of each module is created and changed only by Flyway
migrations, plain SQL files in `src/main/resources/db/tickets/` of the
adapters module. Hibernate never changes the schema, which the setting
`schema-management.strategy=none` makes explicit. The first migration of
the Tickets module, `V1__create_tickets.sql`, creates the ticket, its
comments, and its attachments:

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
        check (state not in ('RESOLVED', 'CLOSED') or solution is not null),
    constraint assigned_ticket_has_agent
        check (state = 'NEW' or (team_id is not null and agent_id is not null))
);

create index tickets_by_customer on tickets (customer_id, state, created_at);
create index tickets_by_team on tickets (team_id, state, created_at);
create index tickets_by_resolution on tickets (resolved_at) where state = 'RESOLVED';
create sequence ticket_numbers;

create table comments (
    id           uuid        primary key,
    ticket_id    uuid        not null references tickets (id),
    position     integer     not null,
    author_id    text        not null,
    author_kind  text        not null,
    text         text        not null,
    internal     boolean     not null,
    created_at   timestamptz not null,
    unique (ticket_id, position)
);

create table attachments (
    storage_key  text        primary key,
    ticket_id    uuid        not null references tickets (id),
    position     integer     not null,
    name         text        not null,
    content_type text        not null,
    size         bigint      not null,
    sha256       text        not null,
    added_by     text        not null,
    added_at     timestamptz not null,
    unique (ticket_id, position)
);
```

The column `position` keeps the order of comments and attachments as the
ticket has them. Two comments written in the same millisecond still have a
clear order, and the unique constraint catches a mapping that would number
two of them alike.

The check constraints repeat rules of the domain. That is not a second
home for the rule; it is the last line of defense from
[Chapter 03](03-domain-modelling.md), and it catches a bug in the mapping
before it corrupts data.

Later migrations add the tables the other chapters need: the local copies
and the audit trail in this chapter; the outbox and the table of processed
events in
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
    @OrderBy("position")
    public List<CommentEntity> comments = new ArrayList<>();

    @OneToMany(mappedBy = "ticket", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("position")
    public List<AttachmentEntity> attachments = new ArrayList<>();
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
        case Closed(Instant at, String solution) -> {
            entity.state = "CLOSED";
            entity.closedAt = at;
            entity.solution = solution;
        }
    }
}

static TicketState state(TicketEntity entity) {
    return switch (entity.state) {
        case "NEW" -> new New();
        case "ASSIGNED" -> new Assigned(new TeamId(entity.teamId), new AgentId(entity.agentId));
        case "WAITING_FOR_CUSTOMER" -> new WaitingForCustomer(entity.waitingSince);
        case "RESOLVED" -> new Resolved(entity.resolvedAt, entity.solution);
        case "CLOSED" -> new Closed(entity.closedAt, entity.solution);
        default -> throw new IllegalStateException("Unknown ticket state: " + entity.state);
    };
}
```

The columns `team_id` and `agent_id` hold the ticket's `responsible`
assignment from Chapter 12. They stay filled while the ticket waits for the
customer and after it is resolved, and the `Assigned` state is read from
them.

Comments and attachments are only ever added, never changed, so the
mapper adds an entity for each one that is not yet stored, with its
position in the list, and leaves the others alone.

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
            if (entity.version == snapshot.version()) {
                // Only comments or attachments were added. Hibernate does not count a change
                // to a mappedBy collection as a change of the ticket, but the ETag must change.
                TicketEntity.getEntityManager().lock(entity, LockModeType.PESSIMISTIC_FORCE_INCREMENT);
            }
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

One case needs help. A new comment is a new row in `comments`, and
Hibernate does not count a new element of a `mappedBy` collection as a
change of the ticket, so it leaves the version alone. But the version is
the ticket's ETag ([Chapter 15](15-rest-and-mcp.md)), and a browser that
still shows the ticket without the comment must learn that it is out of
date. When nothing else changed, the adapter therefore asks for the
version to be raised anyway.

The adapters of the other modules follow a rule that is easy to get wrong
with Hibernate. `persist()` takes the entity's state at the moment it is
called and inserts exactly that state when it flushes. An adapter that
persists a new entity first and fills in its fields afterwards inserts a
row of empty fields, which the database's `not null` constraints refuse.
So every adapter sets all fields first, and persists last:

```java
entity.name = team.name();
entity.members = memberRows(team);
// Only now: Hibernate inserts the state the entity has when it is persisted.
if (!entity.isPersistent()) {
    entity.persist();
}
```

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
    changed_at   timestamptz not null
);
```

The same migration creates the module's other copies: the teams with
their members and the customers each team serves, and the service-level
status of each ticket.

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
%prod.quarkus.s3.endpoint-override=${S3_ENDPOINT}
%prod.quarkus.s3.aws.region=${S3_REGION:eu-central-1}
%prod.quarkus.s3.aws.credentials.type=static
%prod.quarkus.s3.aws.credentials.static-provider.access-key-id=${TICKETS_S3_ACCESS_KEY}
%prod.quarkus.s3.aws.credentials.static-provider.secret-access-key=${TICKETS_S3_SECRET_KEY}
quarkus.s3.path-style-access=true
quarkus.s3.sync-client.type=url
quarkus.s3.devservices.buckets=helpdesk-tickets-attachments
helpdesk.tickets.attachments.bucket=helpdesk-tickets-attachments
```

Path-style access puts the bucket into the path of each address rather
than into the host name, which most S3-compatible storage expects. The
simple HTTP client of the JDK is enough for the few requests the helpdesk
makes.

### Uploading

An upload passes several checks before anything is stored, in this order.

1. **The adapter checks the format.** The REST adapter receives the file as
   a multipart upload, which Quarkus streams to a temporary file; a request
   larger than 25 MB is refused while it arrives, and a file larger than
   20 MB right after. The adapter determines the file type from the first
   bytes of the content, not from what the browser claims, and rejects
   types that are not on the allowed list: images, PDF, and text.
2. **The company's scanner checks for malware.** The storage team offers a
   scanning service; the adapter sends the file there and rejects it if the
   scan fails.
3. **The use case checks the business rules.** `AddAttachment` checks that
   the user may see the ticket, that the ticket is open, and that it has
   fewer than ten attachments.
4. **The file is stored, then its record.** The adapter puts the file into
   the bucket, and only then does the use case add a reference to the
   ticket and save it.

The order in the last step comes from
[Chapter 05](05-data-and-consistency.md). If the application crashes
between the two steps, a file without a record remains in the bucket, and
a nightly job, `OrphanedFiles`, removes such files once they are a day
old. The reverse order would leave records
that point to nothing.

Storing the file is a few lines with the S3 client:

```java
@Override
public StoredFile store(TicketId ticket, IncomingFile file) {
    var key = ticket.value() + "/" + UUID.randomUUID();
    try {
        s3.putObject(PutObjectRequest.builder()
                        .bucket(bucket)
                        .key(key)
                        .contentType(file.type())
                        .build(),
                RequestBody.fromFile(file.path()));
    } catch (SdkClientException e) {
        ErrorCodes.error(LOG, ErrorCodes.STORAGE_UNAVAILABLE, e, "Cannot store a file for ticket %s", ticket);
        throw e;
    }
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
                    .responseContentDisposition("attachment; filename=\"" + safeName(file.name()) + "\"")
                    .responseContentType(file.type()))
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
