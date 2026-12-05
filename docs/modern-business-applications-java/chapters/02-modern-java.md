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

Java has a new release every six months, in March and September. Every
two years, one release is a **long-term support (LTS)** release that
vendors maintain for many years. Java 21 (2023) and Java 25 (2025) are LTS
releases; the next one is planned for 2027.

New language features usually arrive as *preview* features first. They can
still change, and they must be switched on explicitly. A business
application that should run for years uses LTS releases and final
features only. This book follows that rule: everything in it is final in
Java 25.

## Records for values and events

A **record** is a class that only carries data. Java generates the
constructor, the accessors, `equals`, `hashCode`, and `toString`. Records
are immutable: once created, their values do not change.

Records are a natural fit for **value objects**: small domain objects that
are defined only by their values, such as a ticket number, a priority, or
a time span ([Chapter 03](03-domain-modelling.md) explains the term). A
*compact constructor* checks the values, so an invalid value object can
never exist:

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

Any code that receives a `TicketNumber` can rely on it being valid. No
other part of the application has to check the format again.

Records are just as good for **domain events** and for the commands and
results of use cases:

```java
public record TicketCreated(
        TicketId ticketId,
        CustomerId customerId,
        Priority priority,
        Instant createdAt) {
}
```

Records are not a good fit for objects whose state changes over time and
that have an identity of their own, such as a ticket. Those remain ordinary
classes, as Chapter 12 shows.

## Sealed types for states and outcomes

A **sealed** interface lists all of its subtypes. Nobody outside the list
can add another one. That makes it the right tool for a value that is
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
expected results. Assigning a ticket can succeed, or find that no team has
the required skill. Both are normal business outcomes, not errors:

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
in one step. With a `switch` over a sealed type, the compiler checks that
every case is handled:

```java
boolean deadlineClockRuns = switch (ticket.state()) {
    case New _, Assigned _        -> true;
    case WaitingForCustomer _     -> false;
    case Resolved _, Closed _     -> false;
};
```

The underscore `_` means "this value is not used". There is no `default`
branch, on purpose. When someone adds a new state to `TicketState`, this
`switch` no longer compiles, and the compiler lists every place where the
new state needs a decision. That is the opposite of the old `if` chain,
which silently ignored the new case.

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
between threads, and to test. Make values immutable by default:

- Use records for values, events, commands, and results.
- Copy incoming collections with `List.copyOf` or `Set.copyOf`, which also
  rejects `null` elements.
- Return unmodifiable collections from domain objects, never the internal
  list.

**Sequenced collections** give lists and ordered sets a common way to
reach their ends: `comments.getFirst()` and `comments.getLast()` replace
`comments.get(comments.size() - 1)`.

Use `Optional` as a return type when a result may be absent, such as
`findTicket(id)`. Do not use it for fields or parameters; there, a clear
design or a separate method is better.

## Lambdas and streams

A **lambda expression** is a short, unnamed function that can be passed
around like a value: `ticket -> ticket.isOpen()` takes a ticket and returns
whether it is open. A **method reference** such as `Ticket::isOpen` says the
same thing even more briefly. Lambdas arrived in Java 8 and are now part of
almost every Java program; this section shows where they help business
code and where they hurt it.

### Functional interfaces

A lambda always implements a **functional interface**: an interface with a
single abstract method. Java provides general ones, such as `Predicate`
(a test), `Function` (a conversion), `Supplier` (something that delivers a
value), and `Comparator` (an order).

In the core, prefer interfaces named in the language of the business over
the general ones. A `Function<NewTicket, Optional<TeamId>>` says little; a
`RoutingRule` says what it is for:

```java
@FunctionalInterface
public interface RoutingRule {
    Optional<TeamId> teamFor(NewTicket ticket);
}
```

Small rules can then be written as lambdas and kept in a list. The first
rule that has an answer wins:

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

When a rule grows beyond one line, give it a name: a class that implements
`RoutingRule`, with its own tests.

### Comparators

The queue of a support agent is sorted: highest priority first, and among
equal priorities, the oldest ticket first. `Comparator` builds such an
order from method references, and the code reads like the rule:

```java
Comparator<Ticket> queueOrder =
        Comparator.comparing(Ticket::priority, Comparator.reverseOrder())
                  .thenComparing(Ticket::createdAt);
```

### Streams

A **stream** processes the elements of a collection step by step: filter
some, convert them, then collect a result. Each step takes a lambda.
Streams suit questions that business code asks about collections:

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

Lambdas and streams make code shorter, but not always clearer. Some
guidelines:

- **No side effects in streams.** A stream that changes tickets, saves
  them, or sends emails from inside `map` or `forEach` hides what the code
  does. Use a stream to compute a result, and a plain `for` loop to act on
  it.
- **Name long chains.** When a stream has more than a few steps, or a
  lambda more than one line, move parts into methods with names from the
  business. `tickets.stream().filter(this::needsEscalation)` explains
  itself; a five-line lambda does not.
- **Mind checked exceptions.** The standard functional interfaces cannot
  throw them. If the code inside a lambda must handle a checked exception,
  a loop is usually clearer than wrapping it.
- **No parallel streams in requests.** `parallelStream()` uses a shared
  pool of threads for the whole application. In a server that already
  handles many requests at once, it rarely makes anything faster.
- **Loops are fine.** A simple loop that anyone can read is better than a
  clever stream that only its author understands.

Since Java 24, *stream gatherers* let you add your own steps to a stream,
such as sliding windows over a series of values. Business code rarely
needs them.

## Time: deadlines need care

Deadlines are the heart of the helpdesk, and time is easy to get wrong.
The `java.time` package gives each concept its own type:

| Type | Use it for |
| --- | --- |
| `Instant` | A point in time, such as when a ticket was created. Store and exchange time this way. |
| `ZonedDateTime` | A point in time in a time zone, such as business hours in Berlin. Use it to apply calendars. |
| `Duration` | A length of time, such as "respond within 4 hours". |
| `LocalDate` | A calendar date without a time, such as a public holiday. |

Never call `Instant.now()` inside the core. Pass a `java.time.Clock` in
instead. In production, it is the system clock; in a test, it is a fixed
clock that can be moved forward. That way, a test can check what happens
when a deadline passes over a weekend without waiting for one.

## Virtual threads

A typical business request spends most of its time waiting: for the
database, for Kafka, for a model. In classic Java, each waiting request
holds an operating system thread, and threads are expensive. Frameworks
answered with reactive programming, which scales well but makes business
code hard to read, debug, and test.

**Virtual threads** solve the problem in the runtime instead. They are
lightweight threads managed by the JVM; an application can run hundreds of
thousands of them. When a virtual thread waits for I/O, it releases its
operating system thread for other work. Simple, blocking code, read from
top to bottom, now scales as well as reactive code for this kind of load.

```java
try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
    executor.submit(() -> notifyCustomer(ticket));
    executor.submit(() -> updateSearchIndex(ticket));
}   // waits until both tasks are done
```

Three things to know:

- Virtual threads help when code *waits*. They do not make calculations
  faster.
- Since Java 24, `synchronized` blocks no longer tie a virtual thread to
  its operating system thread, a problem in Java 21 that many older
  articles still warn about.
- Limit access to scarce resources, such as database connections, with
  pools or semaphores, not by limiting threads.

In this book, the core does not start threads at all. The framework runs
requests and Kafka consumers on virtual threads, and the core stays plain,
synchronous Java.

**Scoped values**, final in Java 25, are the modern replacement for
`ThreadLocal`: a value that is visible to everything a piece of code calls,
for a limited time. Adapters can use them for technical context such as a
request ID. The core receives what it needs, such as the user who is
acting, as an explicit parameter instead.

## What this book does not use

- **Lombok.** Records cover most of what it was used for, and the rest is
  better written out.
- **Framework annotations in the core.** The core is plain Java; see
  [Chapter 04](04-architecture.md).
- **Checked exceptions for business outcomes.** Expected outcomes are
  sealed types; real errors are unchecked exceptions.
- **Preview features.** They may change before they become final.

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

Every chapter in Part II uses these features. Chapter 11 sets up Java 25 in
the build, and Chapter 12 models tickets and service levels with records
and sealed types.
