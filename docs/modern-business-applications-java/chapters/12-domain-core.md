# 12 — The domain core in plain Java

!!! abstract "In short"
    - The domain model of each module is plain Java: records for values and
      events, a sealed type for the ticket's states, and a few classes for
      the aggregates.
    - Each aggregate protects its own invariants. There are no setters; there
      are methods named after what the business does, such as `resolve` and
      `reopen`.
    - Aggregates collect the domain events they produce. The use case takes
      them out and publishes them ([Chapter 13](13-use-cases-and-ports.md)).
    - Time comes in from outside, as an `Instant`. Tests control it with a
      clock they can move.

## The problem: where do the rules go?

The helpdesk's rules are known from [Chapter 03](03-domain-modelling.md). A
ticket can only be resolved with a solution text. A resolved ticket can be
reopened within 14 days. A comment marked as internal is never shown to the
customer. Deadlines count in business hours, and the clock stops while the
ticket waits for the customer.

Each of these rules must live in exactly one place, and that place must be
impossible to bypass. If the rule "resolve needs a solution" sits in a REST
resource, the MCP tool and the Kafka consumer will not check it. If it sits
in a service class next to a `setState` method, someone will call
`setState` directly. This chapter puts every rule inside the domain model
of its module, in code that knows nothing about HTTP, databases, or Kafka.

## What this chapter builds

| Path under `code/backend/` | What it holds |
| --- | --- |
| `shared-kernel/src/main/java/.../kernel/` | Identifiers, `InvalidValue`, `Violation` |
| `tickets/core/src/main/java/.../tickets/domain/` | The ticket aggregate, its values, states, events, and rule violations |
| `service-levels/core/src/main/java/.../servicelevels/domain/` | The service-level clock and the business calendar |
| `teams/core/src/main/java/.../teams/domain/` | Teams, skills, and the routing policy |
| `customers/core/src/main/java/.../customers/domain/` | Customers, contacts, and contracts |
| `*/core/src/test/java/` | The tests of each domain, with builders and a movable clock |

## Values

Most of the model consists of small values, written as records
([Chapter 02](02-modern-java.md)). Each one checks itself when it is
created, so that an invalid value cannot exist. `TicketNumber` from
Chapter 02 and `TicketTitle` from Chapter 03 are two of them. The others in
the Tickets module follow the same pattern:

| Value | Rule it carries |
| --- | --- |
| `TicketNumber` | `HD-` followed by six digits |
| `TicketTitle` | Between 5 and 200 characters, without surrounding spaces |
| `Description` | Not empty, at most 20,000 characters |
| `Category` | One of a fixed list: network, hardware, software, account, outage, other |
| `Priority` | Low, normal, high, or critical, in that order |
| `Comment` | Author, text, time, and whether it is internal; a customer's comment is never internal |

Identifiers that other modules use too, such as `TicketId`, `CustomerId`,
and `TeamId`, are records in the shared kernel. Each wraps a single value,
and that is enough to make it impossible to pass a customer ID where a team
ID is expected.

Enumerations parse their own input. A category that arrives as text from a
form, an API, or a model is turned into a `Category` by one method, which
reports an unknown value in the same way as a title that is too short:

```java
public enum Category {
    NETWORK, HARDWARE, SOFTWARE, ACCOUNT, OUTAGE, OTHER;

    public static Category parse(String text) {
        return Arrays.stream(values())
                .filter(category -> category.name().equalsIgnoreCase(text.strip()))
                .findFirst()
                .orElseThrow(() -> new InvalidValue("category.unknown",
                        "The category must be one of " + Arrays.toString(values()) + "."));
    }
}
```

`InvalidValue` lives in the shared kernel. It carries a stable code and a
message in the language of the business, and the use case turns it into a
`Violation` for the field it was checking
([Chapter 13](13-use-cases-and-ports.md)).

## The ticket aggregate

The ticket is the heart of the Tickets module. It is a class rather than a
record, because it changes over time, and it keeps its fields private:

```java
public final class Ticket {

    public static final int MAX_ATTACHMENTS = 10;
    public static final Duration REOPEN_PERIOD = Duration.ofDays(14);

    private final TicketId id;
    private final TicketNumber number;
    private final CustomerId customer;
    private final UserId reporter;
    private final Instant createdAt;
    private final TicketTitle title;
    private final Description description;
    private Category category;
    private Priority priority;
    private TicketState state;
    private Assigned responsible;            // null until the first assignment
    private final List<Comment> comments;
    private final List<Attachment> attachments;
    private final long version;
    private final List<TicketEvent> newEvents = new ArrayList<>();

    // constructor, factory methods, and behavior below
}
```

The state uses the sealed type from [Chapter 02](02-modern-java.md):
`New`, `Assigned`, `WaitingForCustomer`, `Resolved`, and `Closed`. One field
needs an explanation. While a ticket waits for the customer, or after it has
been resolved, its state no longer says who works on it. But the team stays
responsible: when the customer replies, or reopens the ticket, it must
return to the same agent. The ticket therefore remembers its last `Assigned`
state in the field `responsible`. An `Attachment` holds what the ticket
knows about a stored file: its name, type, size, checksum, and the key
under which the storage keeps it ([Chapter 14](14-persistence.md)).

The field `version` is the version for optimistic locking
([Chapter 05](05-data-and-consistency.md)). The domain does not use it; it
only carries it from loading to saving, so that the persistence adapter can
detect a conflicting change ([Chapter 14](14-persistence.md)).

### Opening a ticket

A ticket comes into existence through a factory method that states what
happens in business terms, and records the event:

```java
public static Ticket open(TicketId id, TicketNumber number, NewTicket data, Instant now) {
    var ticket = new Ticket(id, number, data.customer(), data.reporter(), now,
            data.title(), data.description(), data.category(), data.priority(),
            new New(), null, List.of(), List.of(), 0);
    ticket.record(new TicketCreated(id, number, data.customer(),
            data.category(), data.priority(), now));
    return ticket;
}
```

`NewTicket` is a record of already valid values. By the time `open` is
called, the title has been checked by `TicketTitle`, the priority by the
`CriticalPriorityPolicy` of Chapter 03, and so on. The aggregate does not
repeat those checks. It is responsible for what only it can know: its
states and how they change.

`TicketCreated` here has two more fields than the version in Chapter 02:
the ticket number and the category. The Teams module needs the category to
choose a team, and an event should carry what its readers need.

### Changing a ticket

Every change is a method named after the business action. Each one checks
the invariants, changes the state, and records an event. Resolving a ticket
shows the pattern:

```java
public void resolve(String solution, AgentId by, Instant now) {
    var assignment = switch (state) {
        case Assigned assigned        -> assigned;
        case WaitingForCustomer _     -> responsible;
        case New _                    -> throw new TicketNotAssigned(number);
        case Resolved _, Closed _     -> throw new TicketNotOpen(number, state);
    };
    if (solution == null || solution.isBlank()) {
        throw new SolutionRequired(number);
    }
    state = new Resolved(now, solution.strip());
    record(new TicketResolved(id, customer, assignment.team(), by, now));
}
```

The `switch` has no `default` branch, so it must name every state. If a
new state is added to `TicketState` one day, this method no longer
compiles until someone decides what resolving means in that state. That is
exactly the kind of decision that gets forgotten otherwise.

Reopening carries the 14-day rule:

```java
public void reopen(Instant now, String reason) {
    if (!(state instanceof Resolved(Instant resolvedAt, String _))) {
        throw new TicketNotResolved(number, state);
    }
    if (now.isAfter(resolvedAt.plus(REOPEN_PERIOD))) {
        throw new ReopenPeriodExpired(number, resolvedAt.plus(REOPEN_PERIOD));
    }
    state = responsible;
    record(new TicketReopened(id, reason, now));
}
```

The period is a public constant, because the job that closes resolved
tickets for good needs the same 14 days.

The other methods follow the same shape. `assign` records the team and
agent that the Teams module chose. `addComment` refuses an agent's comment
on a ticket that is not open; it records `FirstResponseGiven` for the first
comment an agent writes for the customer, and `CustomerReplied` when the
customer answers a ticket that waits for them. `attach` accepts at most ten
files per ticket, and only while the ticket is open; a separate
`checkAttachmentAllowed` lets the use case ask before it stores a file.
`reclassify` changes the category and the priority, and can ask for the
ticket to move to another team, which the Teams module then decides; it
records `TicketReclassified`. `waitForCustomer` and `close` complete the
lifecycle. A closed ticket keeps its solution in its state, `Closed(at,
solution)`, because the customer and the search for similar tickets still
need it. There is no method that sets the state directly, and no method
that changes the customer or the number at all.

### Broken rules

When a method refuses, it throws an exception that names the broken rule.
The exceptions form a sealed hierarchy, so that the use case can handle
every one of them, and the compiler checks that it does:

```java
public abstract sealed class TicketRuleBroken extends RuntimeException
        permits TicketNotOpen, TicketNotAssigned, TicketNotResolved,
                SolutionRequired, ReopenPeriodExpired, AttachmentLimitReached {

    private final TicketNumber number;

    protected TicketRuleBroken(TicketNumber number, String message) {
        super(message);
        this.number = number;
    }

    public TicketNumber number() { return number; }
}
```

Exceptions are right here, because an aggregate should stop at the first
broken rule ([Chapter 03](03-domain-modelling.md)). The use case catches
them and turns them into an outcome that its caller can handle, as
[Chapter 13](13-use-cases-and-ports.md) shows.

### Events that wait for the use case

The aggregate does not publish its events; it cannot, because it knows
nothing about Kafka. It collects them in a list, and the use case takes
them out after saving:

```java
private void record(TicketEvent event) {
    newEvents.add(event);
}

public List<TicketEvent> pullEvents() {
    var events = List.copyOf(newEvents);
    newEvents.clear();
    return events;
}
```

`TicketEvent` is a sealed interface over the events of the module:
`TicketCreated`, `FirstResponseGiven`, `TicketWaitingForCustomer`,
`CustomerReplied`, `TicketReclassified`, `TicketResolved`,
`TicketReopened`, and `TicketClosed`.
Each one is a record. [Chapter 16](16-events-with-kafka.md) turns them into
Kafka events with a `switch` over the sealed interface, so a new event
cannot be forgotten there either.

### Loading and saving

The ticket must also be stored and loaded again, without opening a back
door around its rules. Two methods do this. `snapshot()` returns a record
with all of the ticket's data, its comments and attachments included, and
`Ticket.restore(TicketSnapshot)` creates
a ticket from such a record without recording any events. Only the
persistence adapter calls them ([Chapter 14](14-persistence.md)). Everything
else uses the business methods above.

## The service-level clock

The Service levels module has its own aggregate, the `ServiceLevelClock`
from [Chapter 03](03-domain-modelling.md). There is one clock per ticket. It
starts when the ticket is created, pauses while the ticket waits for the
customer, resumes when the customer replies, and stops when the ticket is
resolved. It knows nothing about comments or states; it only reacts to
what the Tickets module tells it.

### Business hours

The clock measures time in business hours, so it needs a calendar. The
calendar is a sealed interface with, for now, one implementation:

```java
public sealed interface BusinessCalendar permits BusinessHours {
    Duration businessTimeBetween(Instant from, Instant to);
}
```

`BusinessHours` holds a time zone, opening and closing times, the working
days, and the public holidays. Counting the business time between two
instants is a loop over the days in between. As
[Chapter 02](02-modern-java.md) argued, a loop is clearer here than a
stream:

```java
public record BusinessHours(ZoneId zone, LocalTime opens, LocalTime closes,
                            Set<DayOfWeek> workingDays, Set<LocalDate> holidays)
        implements BusinessCalendar {

    @Override
    public Duration businessTimeBetween(Instant from, Instant to) {
        var total = Duration.ZERO;
        var lastDay = to.atZone(zone).toLocalDate();
        for (var day = from.atZone(zone).toLocalDate(); !day.isAfter(lastDay); day = day.plusDays(1)) {
            if (!workingDays.contains(day.getDayOfWeek()) || holidays.contains(day)) {
                continue;
            }
            var open = day.atTime(opens).atZone(zone).toInstant();
            var close = day.atTime(closes).atZone(zone).toInstant();
            var start = from.isAfter(open) ? from : open;
            var end = to.isBefore(close) ? to : close;
            if (start.isBefore(end)) {
                total = total.plus(Duration.between(start, end));
            }
        }
        return total;
    }
}
```

Each day's opening and closing times are converted to instants in the
calendar's time zone. That is why the calculation stays right on the days
when the clocks change for summer time: a business day of eight hours stays
eight hours, whatever the offset.

[Chapter 24](24-evolving.md) adds a second kind of calendar for contracts
with support around the clock. Because the interface is sealed, the
compiler then shows every place that must handle it.

### Deadlines

The clock compares the business time used so far with the targets of the
customer's contract. When 80 percent of the time has passed, it records
`DeadlineAtRisk`; when all of it has passed, `DeadlineMissed`. Each event is
recorded only once per deadline, which the set of reported warnings
remembers:

```java
public void check(Instant now, ContractTerms terms) {
    if (stoppedAt != null) {
        return;
    }
    var targets = terms.targetsFor(priority);
    if (respondedAt == null) {
        check(Deadline.RESPONSE, elapsed(now, terms.calendar()), targets.response(),
                Warning.RESPONSE_AT_RISK, Warning.RESPONSE_MISSED, now);
    }
    check(Deadline.RESOLUTION, elapsed(now, terms.calendar()), targets.resolution(),
            Warning.RESOLUTION_AT_RISK, Warning.RESOLUTION_MISSED, now);
}

private void check(Deadline deadline, Duration used, Duration target, Warning atRisk, Warning missed, Instant now) {
    if (!reported.contains(atRisk) && used.compareTo(target.multipliedBy(8).dividedBy(10)) >= 0) {
        reported.add(atRisk);
        record(new DeadlineAtRisk(ticket, deadline, now));
    }
    if (!reported.contains(missed) && used.compareTo(target) >= 0) {
        reported.add(missed);
        record(new DeadlineMissed(ticket, deadline, now));
    }
}

public Duration elapsed(Instant now, BusinessCalendar calendar) {
    var end = stoppedAt != null ? stoppedAt : now;
    var paused = pauses.stream()
            .map(pause -> calendar.businessTimeBetween(pause.from(), pause.until().orElse(end)))
            .reduce(Duration.ZERO, Duration::plus);
    return calendar.businessTimeBetween(startedAt, end).minus(paused);
}
```

The clock does not keep the contract. `ContractTerms` holds the calendar
and the targets for each priority, and the use case passes the terms from
the module's copy of the customer's contract at every check. A contract
that changes therefore counts from the next check on, and a ticket whose
priority changes, through `reprioritize`, is measured against the targets
of its new priority. The response deadline stops at the first answer to the
customer, which `respond(at)` records. Every method receives the time as a
parameter: `pause(at)`, `resume(at)`, `respond(at)`, and `stop(at)` use the
time recorded in the event, not the time when the event is processed. A
clock that hears about a resolution a second late still stops at the right
moment ([Chapter 05](05-data-and-consistency.md)).

## The simpler modules

Not every module deserves the same depth
([Chapter 03](03-domain-modelling.md)).
The **Teams** module has teams with skills and members, and a routing
policy. The policy is the list of `RoutingRule` lambdas from
[Chapter 02](02-modern-java.md): the first rule that returns a team wins.
Within the chosen team, the agent with the fewest open tickets gets the
ticket, which a comparator decides in one line. The result is a
`TicketAssigned` event with the team and the agent.

The **Customers** module is mostly data maintenance. A customer has
contacts and a contract, and a contract has a level, a calendar, and the
response and resolution targets. The module's one important event is
`ContractChanged`, which carries everything that the other modules keep in
their local copies.

For both modules, a simple model is the right model. Records for the data,
one or two policies where there are real decisions, and events where other
modules need to know.

## Testing the domain

The domain is plain Java, so its tests are plain JUnit tests. They start
nothing and run in milliseconds. Two helpers make them short and readable.

The first is a **test data builder**. Most tests need a ticket in a certain
state and do not care about its title or category. The builder creates a
valid ticket with sensible defaults, and each test states only what matters
to it:

```java
public final class TicketBuilder {

    private CustomerId customer = new CustomerId("acme");
    private Category category = Category.NETWORK;
    private Priority priority = Priority.NORMAL;
    private TicketState state = new New();
    private Assigned responsible = null;
    private final List<Comment> comments = new ArrayList<>();
    private final List<Attachment> attachments = new ArrayList<>();

    public static TicketBuilder aTicket() {
        return new TicketBuilder();
    }

    public TicketBuilder assignedTo(String team, String agent) {
        responsible = new Assigned(new TeamId(team), new AgentId(agent));
        state = responsible;
        return this;
    }

    public TicketBuilder resolvedAt(Instant at) {
        if (responsible == null) {
            assignedTo("network", "agent-0815");
        }
        state = new Resolved(at, "Restarted the router.");
        return this;
    }

    // of(customer), about(category), withPriority, waitingForCustomerSince,
    // closedAt, withComment, and withAttachments follow the same pattern

    public Ticket build() {
        return Ticket.restore(new TicketSnapshot(new TicketId(UUID.randomUUID()),
                TestNumbers.next(), customer, new UserId("contact-1"),
                Instant.parse("2026-11-02T08:00:00Z"), new TicketTitle("VPN is down"),
                new Description("Since this morning, nobody can connect."),
                category, priority, state, Optional.ofNullable(responsible),
                comments, attachments, 0));
    }
}
```

`TestNumbers.next()` hands out a fresh ticket number for each ticket, so that
tests which store tickets in a real database do not collide.

The second helper is a clock that tests can move. `MutableClock` extends
`java.time.Clock`, starts at a fixed instant, and has a method `advance`.
It lives in the tests of the shared kernel, which every core module uses
as a test dependency. With both helpers, the test from
[Chapter 08](08-testing-strategy.md) reads like the rule it checks:

```java
@Test
void a_resolved_ticket_cannot_be_reopened_after_14_days() {
    var clock = MutableClock.at("2026-11-02T09:00:00Z");
    var ticket = aTicket().resolvedAt(clock.instant()).build();

    clock.advance(Duration.ofDays(15));

    assertThatThrownBy(() -> ticket.reopen(clock.instant(), "Still broken"))
            .isInstanceOf(ReopenPeriodExpired.class);
}
```

The business calendar deserves the most careful tests, because its errors
are expensive and hard to see. A parameterized test lists cases that a
person can check by hand. With business hours from 9:00 to 17:00, a ticket
created on Friday at 16:00 has used two business hours by Monday at 10:00,
a public holiday counts as zero, and a day with a change to summer time
still has eight business hours. Each case
is one line, and the business can review the list.

## What the domain does not contain

It is worth checking the finished domain for what is missing. There are no
annotations: no `@Entity`, no `@JsonProperty`, no `@ApplicationScoped`. There
are no getters for the sake of a mapping framework, and no setters at all.
There is no `Instant.now()`; the time always comes in from outside. And
there is no knowledge of who is calling. Whether a user may resolve a ticket
is decided by the use case in [Chapter 13](13-use-cases-and-ports.md),
before it calls `resolve`.

## The theory behind this chapter

Aggregates, value objects, invariants, and domain events come from
[Chapter 03](03-domain-modelling.md). Records, sealed types, pattern
matching, lambdas, and the handling of time come from
[Chapter 02](02-modern-java.md). The rule that the domain depends on
nothing is part of the hexagon in [Chapter 04](04-architecture.md).
