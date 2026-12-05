# 13 — Use cases and ports

!!! abstract "In short"
    - A use case is one business task, such as "create a ticket". It is a
      driving port (an interface), a command, an outcome, and a class that
      implements it in plain Java.
    - The use case coordinates: it checks values and permissions, loads an
      aggregate through a driven port, calls the domain, saves the result,
      and publishes the events, all in one transaction.
    - Expected results, including refusals, are returned as a sealed
      **outcome** type. Adapters translate outcomes into HTTP responses, MCP
      results, or log entries.
    - Transactions are a port too, `UnitOfWork`, so the core controls them
      without depending on a framework.

## The problem: someone has to coordinate

The domain of [Chapter 12](12-domain-core.md) knows the rules, but it does
not load anything, save anything, or know who is calling. Something has to
take a request from the REST API, an MCP tool, or a Kafka event, and turn
it into calls on the domain. It must check that the user may do this, find
the right ticket, call `resolve`, save the ticket, publish the events, and
do all of it in one transaction.

If every adapter does this on its own, the REST resource, the MCP tool, and
the partner API each get their own copy of the permission check, and the
copies drift apart. The coordination belongs in one place, inside the core,
where every adapter calls it in the same way. That place is the **use
case**.

## What this chapter builds

| Path under `code/backend/` | What it holds |
| --- | --- |
| `shared-kernel/.../kernel/` | `Actor`, `Permission`, `Channel`, `UnitOfWork`, and the `Values` helper |
| `tickets/core/.../tickets/application/` | The use cases of the Tickets module, their commands and outcomes, and the driven ports |
| `tickets/adapters/.../tickets/adapters/config/` | The composition root that creates the use cases |
| `platform/.../platform/` | `QuarkusUnitOfWork`, the implementation of `UnitOfWork` |
| `tickets/core/src/test/java/` | Fakes of the driven ports and the tests of the use cases |

## The parts of a use case

Every use case in the helpdesk consists of the same four parts:

| Part | Example | What it is |
| --- | --- | --- |
| Driving port | `CreateTicket` | An interface with one method, named after the task |
| Command | `CreateTicketCommand` | A record with the input, as the caller sent it |
| Outcome | `CreateTicketOutcome` | A sealed interface with one record for each possible result |
| Implementation | `CreateTicketService` | A plain Java class that does the work |

The driving port takes the command and the `Actor` of
[Chapter 07](07-security-and-identity.md), and returns the outcome:

```java
public interface CreateTicket {
    CreateTicketOutcome create(CreateTicketCommand command, Actor actor);
}

public record CreateTicketCommand(String title, String description,
                                  String category, String priority) {}
```

The command carries plain strings, exactly as the caller sent them. Turning
them into values, and reporting what is wrong with them, is the use case's
job, because it is the same job for every caller.

## Creating a ticket

The outcome type comes from [Chapter 03](03-domain-modelling.md): either the
ticket was created, or the request was rejected with a list of violations.
The implementation produces one or the other:

```java
public final class CreateTicketService implements CreateTicket {

    private final Tickets tickets;
    private final TicketEvents events;
    private final CustomerContracts contracts;
    private final CriticalPriorityPolicy criticalPriority;
    private final AuditTrail audit;
    private final UnitOfWork unitOfWork;
    private final Clock clock;

    // constructor with all fields

    @Override
    public CreateTicketOutcome create(CreateTicketCommand command, Actor actor) {
        var violations = new ArrayList<Violation>();
        var title = Values.parse("title", () -> new TicketTitle(command.title()), violations);
        var description = Values.parse("description", () -> new Description(command.description()), violations);
        var category = Values.parse("category", () -> Category.parse(command.category()), violations);
        var priority = Values.parse("priority", () -> Priority.parse(command.priority()), violations);
        var customer = actor.organization();
        if (customer.isEmpty()) {
            violations.add(new Violation("customer", "customer.missing",
                    "A ticket is always opened for a customer organization."));
        }

        return unitOfWork.inTransaction(() -> {
            if (customer.isPresent() && category.isPresent() && priority.isPresent()) {
                var level = contracts.levelOf(customer.get());
                criticalPriority.check(priority.get(), category.get(), level)
                        .ifPresent(violations::add);
            }
            if (!violations.isEmpty()) {
                return new Rejected(List.copyOf(violations));
            }
            var ticket = Ticket.open(tickets.nextId(), tickets.nextNumber(),
                    new NewTicket(customer.orElseThrow(), actor.user(), title.orElseThrow(),
                            description.orElseThrow(), category.orElseThrow(), priority.orElseThrow()),
                    clock.instant());
            tickets.add(ticket);
            events.publish(ticket.pullEvents());
            audit.record(actor, "ticket.created", ticket.number());
            return new Created(ticket.number());
        });
    }
}
```

The first half collects every problem with the input. `Values.parse`, a
small helper in the shared kernel, creates a value; if the value throws
`InvalidValue`, it adds a `Violation` for the named field and returns an
empty `Optional`. The use case does not stop at the first problem, because
the user wants to see all of them at once.

The second half runs in a transaction. It reads the customer's contract
level from the module's local copy, runs the policy, and only then creates
the ticket. The policy needs a valid category and priority, so it runs only
when both could be read. After that, the order of the last lines is the
same in every use case of the helpdesk: change the aggregate, save it,
publish its events, record the audit entry, and return the outcome.

## Resolving a ticket

Resolving shows the other half of a use case's work: finding the
aggregate, checking the permission rules that depend on data, and handling
everything the domain can refuse. The outcome has more cases:

```java
public sealed interface ResolveTicketOutcome {
    record Done(TicketNumber number, long version) implements ResolveTicketOutcome {}
    record NotFound(TicketNumber number) implements ResolveTicketOutcome {}
    record NotAllowed(String reason) implements ResolveTicketOutcome {}
    record NotOpen(TicketNumber number, TicketState state) implements ResolveTicketOutcome {}
    record Conflict(TicketNumber number) implements ResolveTicketOutcome {}
    record Rejected(List<Violation> violations) implements ResolveTicketOutcome {}
}
```

Each case is a result that a caller can expect and handle. None of them is
an error in the technical sense, so none of them is an exception. The
implementation:

```java
@Override
public ResolveTicketOutcome resolve(ResolveTicketCommand command, Actor actor) {
    try {
        return unitOfWork.inTransaction(() -> {
            var found = tickets.byNumber(command.number())
                    .filter(ticket -> access.maySee(actor, ticket));
            if (found.isEmpty()) {
                return new NotFound(command.number());
            }
            var ticket = found.get();
            if (!access.mayWorkOn(actor, ticket)) {
                return new NotAllowed("Only an agent of the assigned team may resolve this ticket.");
            }
            if (ticket.version() != command.expectedVersion()) {
                return new Conflict(ticket.number());
            }
            try {
                ticket.resolve(command.solution(), actor.asAgent(), clock.instant());
            } catch (TicketRuleBroken broken) {
                return switch (broken) {
                    case TicketNotOpen notOpen -> new NotOpen(notOpen.number(), notOpen.state());
                    case SolutionRequired _ -> new Rejected(List.of(new Violation("solution",
                            "solution.required", "A ticket can only be resolved with a solution.")));
                    case TicketNotAssigned _, TicketNotResolved _, ReopenPeriodExpired _ ->
                            throw new IllegalStateException("Cannot happen when resolving", broken);
                };
            }
            var version = tickets.update(ticket);
            events.publish(ticket.pullEvents());
            audit.record(actor, "ticket.resolved", ticket.number());
            return new Done(ticket.number(), version);
        });
    } catch (ConcurrentChange change) {
        return new Conflict(command.number());
    }
}
```

Three details deserve a closer look.

**Not found or not allowed.** A customer contact who asks for a ticket of
another organization gets `NotFound`, not `NotAllowed`. The ticket is
filtered out as soon as it is loaded, as if it did not exist. Answering
"not allowed" would confirm that ticket HD-004711 exists, and an attacker
who changes numbers in a request would learn which ones do. An agent of the
wrong team, on the other hand, may see the ticket and gets `NotAllowed`,
because they already know it exists.

**The version.** The command carries the version of the ticket that the
user saw when they wrote the solution. If someone else changed the ticket
in the meantime, the use case refuses with `Conflict`, and the user can
reload and decide again ([Chapter 05](05-data-and-consistency.md)). Two
requests that arrive at the same moment are caught one level lower: the
database detects the second save, and the persistence adapter throws
`ConcurrentChange` ([Chapter 14](14-persistence.md)). That exception leaves
the transaction, which is rolled back, and the use case turns it into the
same outcome.

**The domain's refusals.** The `switch` over the sealed exception type must
handle every rule the ticket can report. Some of them cannot occur when
resolving; for those, the use case says so explicitly, instead of hiding
them behind a `default` branch.

## Permission checks in the core

Keycloak and Quarkus have already checked that the user may resolve tickets
at all, before the use case runs ([Chapter 17](17-security-with-keycloak.md)).
What remains are the rules that depend on the ticket. They live in one
class, `TicketAccess`, which every use case of the module uses:

```java
public final class TicketAccess {

    public boolean maySee(Actor actor, Ticket ticket) {
        if (!actor.may(Permission.READ_TICKETS)) {
            return false;
        }
        return switch (Visibility.of(actor)) {
            case OneOrganization(CustomerId customer) -> ticket.customer().equals(customer);
            case AllOrganizations _ -> true;
        };
    }

    public boolean mayWorkOn(Actor actor, Ticket ticket) {
        return actor.may(Permission.RESOLVE_TICKETS)
                && ticket.team().filter(actor.teams()::contains).isPresent();
    }
}
```

`Visibility` is a sealed interface with two cases. A customer contact or a
partner system has an organization in its token, and sees only that
organization's tickets. Staff of the helpdesk have none, and may see the
tickets of all organizations; when an agent reads a ticket outside their own
teams, the `GetTicket` use case records it in the audit trail, as
[Chapter 07](07-security-and-identity.md) requires.

Because `Actor` is a plain record, every one of these rules has its own unit
test, without Keycloak and without a token.

## The driven ports

The use cases of the Tickets module need the following from the outside
world. Each port is an interface in the `application` package, named after
what the module needs:

| Port | What the core needs | Adapter |
| --- | --- | --- |
| `Tickets` | Load and save tickets, and get new numbers | Hibernate ORM ([Chapter 14](14-persistence.md)) |
| `TicketQueries` | Lists of tickets with filters, always limited by a `Visibility` | SQL queries ([Chapter 14](14-persistence.md)) |
| `TicketEvents` | Publish domain events | Outbox and Kafka ([Chapter 16](16-events-with-kafka.md)) |
| `CustomerContracts` | The contract level of a customer | Local copy of contracts ([Chapter 16](16-events-with-kafka.md)) |
| `Attachments` | Store and fetch the files of a ticket | Object storage ([Chapter 14](14-persistence.md)) |
| `AuditTrail` | Record who did what | A table in the module's schema ([Chapter 14](14-persistence.md)) |
| `TriageAdvisor` | Propose category, priority, and team | LangChain4j ([Chapter 19](19-ai-features.md)) |
| `SimilarTickets` | Find solved tickets with a similar problem | pgvector ([Chapter 19](19-ai-features.md)) |
| `UnitOfWork` | Run work in one transaction | Quarkus transactions (below) |

The two most important ones look like this:

```java
public interface Tickets {
    TicketId nextId();
    TicketNumber nextNumber();
    Optional<Ticket> byNumber(TicketNumber number);
    void add(Ticket ticket);
    long update(Ticket ticket);   // returns the new version; may throw ConcurrentChange
}

public interface TicketQueries {
    Page<TicketSummary> find(TicketFilter filter, Visibility visibility, PageRequest page);
}
```

`Tickets` deals in whole aggregates, because a use case that changes a
ticket needs all of it. `TicketQueries` returns `TicketSummary` records,
which contain only what a list shows. Lists do not change anything, so
they do not need aggregates, and loading hundreds of tickets with all their
comments only to show their titles would be wasteful.

There is no method that returns tickets without a `Visibility`. A
developer who writes a new list for customer contacts cannot forget the
organization filter, because the port does not offer a way around it
([Chapter 07](07-security-and-identity.md)).

## Transactions as a port

The rule from [Chapter 05](05-data-and-consistency.md) is "one use case,
one aggregate, one transaction", and the transaction starts in the use
case. But the usual way to start a transaction in Quarkus is the
annotation `@Transactional`, and the core may not use it: it belongs to
Jakarta, and it only works on beans that the framework creates.

The core therefore defines its own port in the shared kernel:

```java
public interface UnitOfWork {
    <T> T inTransaction(Supplier<T> work);
}
```

The platform module implements it with Quarkus's programmatic transaction
API:

```java
@ApplicationScoped
public class QuarkusUnitOfWork implements UnitOfWork {

    @Override
    public <T> T inTransaction(Supplier<T> work) {
        return QuarkusTransaction.joiningExisting().call(work::get);
    }
}
```

`joiningExisting` starts a new transaction, or joins one that is already
running. The second case matters for two adapters. The Kafka consumers of
[Chapter 16](16-events-with-kafka.md) record the ID of each processed event
in the same transaction as the use case's changes, and the partner API of
[Chapter 15](15-rest-and-mcp.md) stores each idempotency key together with
the ticket it created. In both cases, the adapter starts the transaction,
and the use case joins it.

A side effect is welcome: the transaction is visible in the use case's
code. Anyone who reads `CreateTicketService` sees which part runs in the
transaction, and which does not.

## Use cases that react to events

Not every use case is started by a person. When the Teams module assigns a
ticket, the Tickets module receives `TicketAssigned` and calls its use case
`RecordAssignment`. When the Tickets module publishes `TicketCreated`, the
Service levels module calls `StartClock`.

These use cases have the same shape as the others. Their actor is created
by the Kafka consumer, with the channel `EVENT` and the name of the module
that sent the event, so that the audit trail shows "assigned by the Teams
module" rather than an empty field. They check no user permissions,
because no user is involved; the Kafka access rights of
[Chapter 16](16-events-with-kafka.md) decide who may publish such events in
the first place. And they must be idempotent, because Kafka may deliver an
event twice.

## The composition root

The use cases are plain Java classes, so Quarkus does not create them on
its own. The composition root of each module, in the package
`adapters.config`, creates them with producer methods:

```java
@ApplicationScoped
class TicketsConfiguration {

    @Produces
    @Singleton
    CreateTicket createTicket(Tickets tickets, TicketEvents events, CustomerContracts contracts,
                              AuditTrail audit, UnitOfWork unitOfWork, Clock clock) {
        return new CreateTicketService(tickets, events, contracts,
                new CriticalPriorityPolicy(), audit, unitOfWork, clock);
    }

    @Produces
    @Singleton
    ResolveTicket resolveTicket(Tickets tickets, TicketEvents events, AuditTrail audit,
                                UnitOfWork unitOfWork, Clock clock) {
        return new ResolveTicketService(tickets, events, new TicketAccess(),
                audit, unitOfWork, clock);
    }
}
```

Quarkus fills in the parameters with the adapters that implement each port,
and every REST resource, MCP tool, and Kafka consumer that needs
`CreateTicket` receives the same instance. Policies such as
`CriticalPriorityPolicy` and `TicketAccess` have no dependencies, so the
producer simply creates them with `new`.

The producers are boring on purpose. Reading this class tells a developer
exactly which adapter each use case talks to, and a test can create the
same use case with fakes in one line.

## Testing use cases

Use cases are plain Java, so they are tested like the domain: with JUnit,
without a framework. Their driven ports are replaced by **fakes**, small
working implementations that keep everything in memory. `InMemoryTickets`
stores tickets in a map and counts versions like the database.
`RecordingTicketEvents` keeps the published events in a list.
`DirectUnitOfWork` simply runs the work. Together with the builders of
[Chapter 12](12-domain-core.md), a test of a permission rule takes a few
lines:

```java
class ResolveTicketTest {

    private final MutableClock clock = MutableClock.at("2026-11-02T09:00:00Z");
    private final InMemoryTickets tickets = new InMemoryTickets();
    private final RecordingTicketEvents events = new RecordingTicketEvents();
    private final ResolveTicket resolveTicket = new ResolveTicketService(
            tickets, events, new TicketAccess(), new NoAuditTrail(), new DirectUnitOfWork(), clock);

    @Test
    void an_agent_of_another_team_may_not_resolve_the_ticket() {
        var ticket = tickets.store(aTicket().assignedTo("network", "agent-0815").build());

        var outcome = resolveTicket.resolve(
                new ResolveTicketCommand(ticket.number(), "Corrected the DNS entry.", ticket.version()),
                anAgent("agent-4711").inTeam("database").build());

        assertThat(outcome).isInstanceOf(NotAllowed.class);
        assertThat(events.published()).isEmpty();
    }
}
```

The fakes live in the test sources of the core module, next to the tests.
[Chapter 20](20-testing.md) shows how the same tests run against the real
adapters as well, which proves that the fakes behave like the real thing.

## The theory behind this chapter

Driving and driven ports, use cases, and the composition root come from
[Chapter 04](04-architecture.md). Transactions that follow aggregates and
optimistic locking come from [Chapter 05](05-data-and-consistency.md), the
permission checks that stay in the core from
[Chapter 07](07-security-and-identity.md), and the collected violations
from [Chapter 03](03-domain-modelling.md).
