# 02 — Modern Java for business code

!!! abstract "In short"
    - Java has changed more since 2017 than in the ten years before. Records,
      sealed types, and pattern matching let business code say what it means
      in far fewer lines.
    - Records suit values and events. Sealed types suit states and outcomes.
      Pattern matching lets the compiler check that every case is handled.
    - Lambdas and streams express small rules and questions about
      collections in a few lines, as long as they stay free of side effects.
    - Virtual threads make simple, blocking code scale, so business code does
      not need complex asynchronous programming.
    - This book uses Java 25, the long-term support release from September
      2025, and only features that are final in it.

## The problem: business code buried in boilerplate

A ticket priority in older Java code often looks like this: a class with a
private field, a constructor, a getter, `equals`, `hashCode`, and
`toString`, about forty lines for one value. A ticket's state is a string
or an enum, and the code that handles it is a chain of `if` statements that
nobody dares to extend. When sales add a new state, the compiler does not
point out the places that need to change; a customer finds them.

Modern Java removes most of this. The business rule becomes visible again,
and the compiler checks more of it.

## How Java releases work today

Java has a new release every six months, in March and September. Every two
years, one of them is a **long-term support (LTS)** release that vendors
maintain for many years. Java 21 (2023) and Java 25 (2025) are LTS
releases; the next one is planned for 2027.

New language features usually arrive as *preview* features first. They can
still change, and they must be switched on explicitly. A business
application that should run for years is better off with LTS releases and
final features only. This book follows that rule: everything in it is
final in Java 25.

## Records for values and events

A **record** is a class that only carries data. Java generates the
constructor, the accessors, `equals`, `hashCode`, and `toString`. Records
are immutable: once created, their values do not change.

That makes records a natural fit for **value objects**, the small domain
objects that are defined only by their values, such as a ticket number, a
priority, or a time span ([Chapter 03](03-domain-modelling.md) explains the
term). A *compact constructor* checks the values, so an invalid value
object can never exist:

```java
public record TicketNumber(String value) {

    private static final Pattern FORMAT = Pattern.compile("HD-\\d{6}");

    public TicketNumber {
        Objects.requireNonNull(value, "value");
        if (!FORMAT.matcher(value).matches()) {
            throw new IllegalArgumentException("Not a ticket number: " + value);
        }
    }
}
```

Any code that receives a `TicketNumber` can rely on it being valid. No other
part of the application has to check the format again.

Records are just as good for **domain events**, and for the commands and
results of use cases:

```java
public record TicketCreated(
        TicketId ticketId,
        CustomerId customerId,
        Priority priority,
        Instant createdAt) {
}
```

They are not a good fit for objects whose state changes over time and that
have an identity of their own, such as a ticket. Those remain ordinary
classes, as [Chapter 12](12-domain-core.md) shows.

## Sealed types for states and outcomes

A **sealed** interface lists all of its subtypes, and nobody outside the
list can add another one. That makes it the right tool for a value that is
always *one of a fixed set of cases*, such as the state of a ticket:

```java
public sealed interface TicketState
        permits New, Assigned, WaitingForCustomer, Resolved, Closed {
}

public record New() implements TicketState {}
public record Assigned(TeamId team, AgentId agent) implements TicketState {}
public record WaitingForCustomer(Instant since) implements TicketState {}
public record Resolved(Instant at, String solution) implements TicketState {}
public record Closed(Instant at) implements TicketState {}
```

Each state carries exactly the data that belongs to it. A resolved ticket
has a solution; a new ticket does not. With a plain enum and a set of
nullable fields, that rule would live only in comments.

Sealed types also suit the **outcome of a use case** when there are several
expected results. Assigning a ticket can succeed, or it can find that no
team has the required skill. Both are normal business outcomes, not errors:

```java
public sealed interface AssignmentOutcome {
    record AssignedTo(TeamId team) implements AssignmentOutcome {}
    record NoTeamAvailable(Skill missingSkill) implements AssignmentOutcome {}
}
```

Exceptions remain the right tool for real errors: a broken invariant, a
database that does not answer, a bug.

## Pattern matching

**Pattern matching** tests the type and shape of a value and takes it apart
in one step. Used in a `switch` over a sealed type, it lets the compiler
check that every case is handled:

```java
boolean deadlineClockRuns = switch (ticket.state()) {
    case New _, Assigned _        -> true;
    case WaitingForCustomer _     -> false;
    case Resolved _, Closed _     -> false;
};
```

The underscore `_` means "this value is not used". There is no `default`
branch, and that is on purpose. When someone adds a new state to
`TicketState`, this `switch` no longer compiles, and the compiler lists
every place where the new state needs a decision. That is the opposite of
the old `if` chain, which silently ignored the new case.

**Record patterns** go one step further and take a record apart:

```java
String headline = switch (ticket.state()) {
    case Assigned(TeamId team, AgentId agent) -> "Assigned to " + agent + " in " + team;
    case Resolved(Instant at, String solution) -> "Resolved on " + at;
    case WaitingForCustomer(Instant since)    -> "Waiting since " + since;
    case New _                                 -> "New";
    case Closed _                              -> "Closed";
};
```

A `when` clause adds a condition, for example
`case Assigned(TeamId team, var agent) when team.equals(myTeam) -> ...`.

## Immutability and collections

Business objects that do not change are easier to reason about, to share
between threads, and to test. So make values immutable by default. Records
take care of values, events, commands, and results. Where a domain object
receives a collection, it copies it with `List.copyOf` or `Set.copyOf`,
which also rejects `null` elements. And where it hands a collection out, it
returns an unmodifiable one, never its internal list.

**Sequenced collections** give lists and ordered sets a common way to reach
their ends: `comments.getFirst()` and `comments.getLast()` replace
`comments.get(comments.size() - 1)`.

`Optional` is the right return type when a result may be absent, such as
`findTicket(id)`. It is not meant for fields or parameters; there, a clearer
design or a separate method works better.

## Lambdas and streams

A **lambda expression** is a short, unnamed function that can be passed
around like a value: `ticket -> ticket.isOpen()` takes a ticket and returns
whether it is open. A **method reference** such as `Ticket::isOpen` says the
same thing even more briefly. Lambdas arrived in Java 8 and are now part of
almost every Java program. This section shows where they help business
code, and where they hurt it.

### Functional interfaces

A lambda always implements a **functional interface**: an interface with a
single abstract method. Java provides general ones, such as `Predicate`
(a test), `Function` (a conversion), `Supplier` (something that delivers a
value), and `Comparator` (an order).

In the core, interfaces named in the language of the business are better
than the general ones. A `Function<NewTicket, Optional<TeamId>>` says
little; a `RoutingRule` says what it is for:

```java
@FunctionalInterface
public interface RoutingRule {
    Optional<TeamId> teamFor(NewTicket ticket);
}
```

Small rules can then be written as lambdas and kept in a list, where the
first rule that has an answer wins:

```java
List<RoutingRule> rules = List.of(
        ticket -> ticket.customer().isPremium() ? Optional.of(PREMIUM_TEAM) : Optional.empty(),
        ticket -> ticket.category() == Category.NETWORK ? Optional.of(NETWORK_TEAM) : Optional.empty(),
        ticket -> Optional.of(FIRST_LEVEL_TEAM));

Optional<TeamId> team = rules.stream()
        .map(rule -> rule.teamFor(ticket))
        .flatMap(Optional::stream)
        .findFirst();
```

When a rule grows beyond one line, it deserves a name: a class that
implements `RoutingRule`, with its own tests.

### Comparators

The queue of a support agent is sorted: highest priority first, and among
equal priorities, the oldest ticket first. `Comparator` builds such an
order from method references, and the code reads like the rule itself:

```java
Comparator<Ticket> queueOrder =
        Comparator.comparing(Ticket::priority, Comparator.reverseOrder())
                  .thenComparing(Ticket::createdAt);
```

### Streams

A **stream** processes the elements of a collection step by step: it
filters some, converts them, and collects a result, with a lambda for each
step. Streams suit the questions that business code asks about
collections:

```java
// Tickets that have waited more than seven days for the customer: send a reminder
List<TicketNumber> remindCustomer = tickets.stream()
        .filter(ticket -> ticket.waitingForCustomerLongerThan(Duration.ofDays(7), now))
        .map(Ticket::number)
        .toList();

// Open tickets per priority, for the team lead's overview
Map<Priority, Long> openByPriority = tickets.stream()
        .filter(Ticket::isOpen)
        .collect(Collectors.groupingBy(Ticket::priority, Collectors.counting()));
```

`toList()` returns an unmodifiable list, which fits the advice on
immutability above.

### When a loop is better

Lambdas and streams make code shorter, but not always clearer.

The most important rule is to keep **side effects** out of streams. A
stream that changes tickets, saves them, or sends emails from inside `map`
or `forEach` hides what the code does. Use a stream to compute a result,
and a plain `for` loop to act on it.

Long chains need names. When a stream has more than a few steps, or a
lambda runs over more than one line, move the parts into methods named
after the business. `tickets.stream().filter(this::needsEscalation)`
explains itself; a five-line lambda does not.

Two technical limits are worth knowing. The standard functional interfaces
cannot throw checked exceptions, so code inside a lambda that must handle
one is usually clearer as a loop. And `parallelStream()` uses a pool of
threads shared by the whole application; in a server that already handles
many requests at once, it rarely makes anything faster, so leave it out of
request handling.

Above all, loops are fine. A simple loop that anyone can read is better
than a clever stream that only its author understands.

Since Java 24, *stream gatherers* let you add your own steps to a stream,
such as sliding windows over a series of values. Business code rarely
needs them.

## Time: deadlines need care

Deadlines are the heart of the helpdesk, and time is easy to get wrong. The
`java.time` package gives each concept its own type:

| Type | Use it for |
| --- | --- |
| `Instant` | A point in time, such as when a ticket was created. Store and exchange time this way. |
| `ZonedDateTime` | A point in time in a time zone, such as business hours in Berlin. Use it to apply calendars. |
| `Duration` | A length of time, such as "respond within 4 hours". |
| `LocalDate` | A calendar date without a time, such as a public holiday. |

Never call `Instant.now()` inside the core. Pass a `java.time.Clock` in
instead. In production, it is the system clock; in a test, it is a fixed
clock that can be moved forward. That way, a test can check what happens
when a deadline passes over a weekend, without waiting for one.

## Virtual threads

A typical business request spends most of its time waiting: for the
database, for Kafka, for a model. In classic Java, each waiting request
holds an operating system thread, and threads are expensive. Frameworks
answered with reactive programming, which scales well but makes business
code hard to read, debug, and test.

**Virtual threads** solve the problem in the runtime instead. They are
lightweight threads managed by the JVM, and an application can run
hundreds of thousands of them. When a virtual thread waits for I/O, it
releases its operating system thread for other work. Simple, blocking
code, read from top to bottom, now scales as well as reactive code for this
kind of load.

```java
try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
    executor.submit(() -> notifyCustomer(ticket));
    executor.submit(() -> updateSearchIndex(ticket));
}   // waits until both tasks are done
```

Virtual threads help when code *waits*; they do not make calculations
faster. Many older articles warn that `synchronized` blocks tie a virtual
thread to its operating system thread. That was true in Java 21, but has no
longer been the case since Java 24. What remains true is that scarce
resources, such as database connections, still need limits. Set them with
pools or semaphores, not by limiting the number of threads.

In this book, the core does not start threads at all. The framework runs
requests and Kafka consumers on virtual threads, and the core stays plain,
synchronous Java.

**Scoped values**, final in Java 25, are the modern replacement for
`ThreadLocal`: a value that is visible to everything a piece of code calls,
for a limited time. Adapters can use them for technical context, such as a
request ID. The core receives what it needs, such as the user who is
acting, as an explicit parameter instead.

## What this book does not use

Some familiar tools are missing from this book on purpose. Records cover
most of what **Lombok** was used for, and the rest is better written out.
**Framework annotations** stay out of the core, which remains plain Java
([Chapter 04](04-architecture.md)). **Checked exceptions** are not used for
business outcomes: expected outcomes are sealed types, and real errors are
unchecked exceptions. And **preview features** are left out, because they
may still change before they become final.

## Summary

| Feature | Use it in the helpdesk for |
| --- | --- |
| Records | Value objects, domain events, commands, results |
| Compact constructors | Validating values when they are created |
| Sealed types | Ticket states, use case outcomes |
| Pattern matching with `switch` | Handling every state, checked by the compiler |
| Lambdas and functional interfaces | Small rules such as routing rules, named in the business language |
| Comparators and streams | Sorting the queue, filtering and grouping tickets |
| `java.time` and `Clock` | Deadlines, business hours, testable time |
| Virtual threads | Simple blocking code in adapters that scales |
| Scoped values | Technical context in adapters |

## Where this is applied

Every chapter in Part II uses these features. [Chapter 11](11-project-setup.md) sets up Java 25 in
the build, and [Chapter 12](12-domain-core.md) models tickets and service levels with records
and sealed types.
