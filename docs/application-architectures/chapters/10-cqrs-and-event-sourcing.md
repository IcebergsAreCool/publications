# 10 — CQRS and event sourcing

!!! abstract "In short"
    - *Command Query Responsibility Segregation* (CQRS) uses one model to
      **change** data and a separate model to **read** it. The write side
      enforces the rules; the read side is shaped for the screens that
      show the data.
    - CQRS comes in degrees: separate command and query classes over one
      database, separate read tables kept up to date by *projections*, or
      separate databases that catch up after a short delay (*eventual
      consistency*).
    - *Event sourcing* stores every change as an **event** — "book
      borrowed", "loan renewed" — instead of storing the current state.
      The state is rebuilt by replaying the events. It gives a complete
      history, and makes new read models cheap to add.
    - Both are tools for *parts* of an application with special needs —
      heavy or varied reading, audit, history — not a default for the
      whole thing.

Change request CR5 has been the odd one out in every chapter so far. The
"my loans" page shows each loan's title, author, due date, days left,
and fee so far. Members open it constantly, and some have borrowed
hundreds of books. In the hexagon, the page had to pass through ports
built for *changing* loans; in the vertical slices, it became a single
query that ignored the domain model altogether — and nearly copied a
business rule.

Both results point at the same insight. Reading and writing are
different jobs. Writing must check rules and keep data consistent.
Reading must be fast and give each screen exactly the shape it needs.
One model rarely does both well. This chapter separates them, and then
goes one step further: it stores the changes themselves.

## Where it comes from

In 1988, Bertrand Meyer described *command–query separation* (CQS) in
his book *Object-Oriented Software Construction*: every method should
either change the state of an object (a command) or return information
(a query), never both. `loan.renew(today)` is a command; `loan.dueOn()`
is a query.

Around 2010, Greg Young applied the same idea at the level of a whole
model and named it *Command Query Responsibility Segregation*. Not just
methods, but entire models, are split: one for commands, one for
queries. Udi Dahan's article *Clarified CQRS* (2009) and Young's talks and
writing made the pattern widely known, often together with event
sourcing, which Martin Fowler had described in 2005.

Young was also among the first to warn against overusing it. CQRS, he
said, is not a top-level architecture for a whole system. It is a
pattern to apply where it helps, in the parts of a system that need it.

## CQRS: the idea

```mermaid
flowchart LR
    U((User))
    subgraph W["Write side"]
        CMD[Command handlers] --> DOM[Domain model<br/>rules L1–L7]
        DOM --> WDB[(Write tables)]
    end
    subgraph R["Read side"]
        Q[Query handlers] --> RDB[(Read model<br/>shaped for screens)]
    end
    U -- "borrow, renew, return" --> CMD
    U -- "show my loans" --> Q
    DOM -. "events" .-> PROJ[Projection] --> RDB
```

| | Write side (commands) | Read side (queries) |
| --- | --- | --- |
| Purpose | Change data, keep it consistent | Show data, fast |
| Model | The domain model: entities, rules | Plain records shaped like the screens |
| Typical operations | Borrow, renew, return | Show my loans, list overdue loans, statistics |
| Data shape | Normalized tables, one per entity | Denormalized: one row per screen line, already joined |
| Rules | All of them | None |
| Optimized for | Correctness | Speed and convenience |

### The degrees of CQRS

CQRS is not all-or-nothing. It comes in three degrees, and each adds
benefit and cost:

| Degree | What is separate | How the read side stays current | Cost |
| --- | --- | --- | --- |
| **1. Separate classes** | Command handlers and query handlers; one database, the same tables | Nothing to do: queries read the write tables | Very low. The query slice of Chapter 09 is degree 1 |
| **2. Separate read tables** | Additionally, read tables shaped for screens, in the same database | A projection updates them, in the same transaction or right after it | Medium: projection code, and a way to rebuild the tables |
| **3. Separate stores** | Additionally, a different database for reading — a search index, a cache, a replica | Events are sent to the read store, which catches up after a delay | High: messaging, eventual consistency, operating two stores |

Most applications that benefit from CQRS need only the first or second
degree. The third is for read loads or read requirements — full-text
search, very high traffic — that the write database cannot serve.

## CQRS in the library

The library uses the second degree for the "my loans" page. The write
side is the hexagon of Chapter 06. The read side is a table,
`member_loans_view`, with one row per active loan and every column the
page shows, already joined:

```text
member_loans_view
 loan_id | member_id | title                      | author          | due_on
---------+-----------+----------------------------+-----------------+------------
 4f1c…   | M-17      | The Left Hand of Darkness  | Ursula K. Le Guin | 2027-03-22
```

### Events connect the two sides

When the write side changes a loan, it says so by publishing an
*event*: a record of something that has happened, named in the past
tense. Events belong to the domain — "a book was borrowed" is a fact a
librarian would recognize:

```java
package com.example.library.lending.events;

import com.example.library.domain.BookId;
import com.example.library.domain.LoanId;
import com.example.library.domain.MemberId;
import com.example.library.domain.Money;

import java.time.LocalDate;

public sealed interface LendingEvent {

    record BookBorrowed(LoanId loanId, MemberId memberId, BookId bookId,
                        String title, String author, LocalDate dueOn) implements LendingEvent {}

    record LoanRenewed(LoanId loanId, LocalDate newDueOn) implements LendingEvent {}

    record BookReturned(LoanId loanId, LocalDate returnedOn, Money fee) implements LendingEvent {}
}
```

`sealed interface` means that only the types listed inside — here, the
three nested records — may implement it. The compiler knows every kind
of lending event, and warns if a `switch` over them forgets one.

The write side publishes through a port, so it stays free of any
messaging technology:

```java
package com.example.library.lending.events;

public interface LendingEventPublisher {
    void publish(LendingEvent event);
}
```

`BorrowBookService` from Chapter 06 gets one more collaborator and one
more line at the end:

```java
events.publish(new LendingEvent.BookBorrowed(loan.id(), member.id(), book.id(),
        book.title(), book.author(), loan.dueOn()));
```

The event carries the title and author, which the read side needs, so
the projection does not have to look them up. (The `Book` of Chapter 03
has no author; for CR5 it gains one.)

### The projection

A *projection* listens to events and updates a read model. It is the
only code that writes to `member_loans_view`. A `switch` over the sealed
interface handles each kind of event:

```java
package com.example.library.lending.projection;

import com.example.library.lending.events.LendingEvent;
import com.example.library.lending.events.LendingEvent.BookBorrowed;
import com.example.library.lending.events.LendingEvent.BookReturned;
import com.example.library.lending.events.LendingEvent.LoanRenewed;
import org.springframework.jdbc.core.simple.JdbcClient;

public class MemberLoansProjection {
    private final JdbcClient db;

    public MemberLoansProjection(JdbcClient db) {
        this.db = db;
    }

    public void on(LendingEvent event) {
        switch (event) {
            case BookBorrowed e -> db.sql("""
                            insert into member_loans_view (loan_id, member_id, title, author, due_on)
                            values (:loanId, :memberId, :title, :author, :dueOn)""")
                    .param("loanId", e.loanId().value())
                    .param("memberId", e.memberId().value())
                    .param("title", e.title())
                    .param("author", e.author())
                    .param("dueOn", e.dueOn())
                    .update();
            case LoanRenewed e -> db.sql("update member_loans_view set due_on = :dueOn where loan_id = :loanId")
                    .param("dueOn", e.newDueOn())
                    .param("loanId", e.loanId().value())
                    .update();
            case BookReturned e -> db.sql("delete from member_loans_view where loan_id = :loanId")
                    .param("loanId", e.loanId().value())
                    .update();
        }
    }
}
```

Because the `switch` covers every permitted type, it needs no `default`
branch. When CR4 adds a `BookReserved` event, this `switch` stops
compiling until the projection decides what to do with it.

The adapter that implements `LendingEventPublisher` decides *when* the
projection runs. In the simplest version, it calls the projection
directly, inside the write transaction: the read table is never out of
date, and a failure in the projection rolls back the loan. In a more
decoupled version, it hands the event to Spring's event mechanism, or to
a message broker, and the projection runs after the transaction has
committed.

| When the projection runs | Read model is current… | If the projection fails… |
| --- | --- | --- |
| In the same transaction | Always | The command fails too |
| After commit, in the same process | Milliseconds later | The command succeeded; the read model must be repaired, or the event retried |
| Through a message broker | Usually within a second; longer under load | The broker redelivers; the projection must handle duplicates |

### The query side

The query is now trivial. It reads one table, with no join, and computes
only what depends on today's date:

```java
package com.example.library.lending.query;

import com.example.library.domain.LateFee;
import org.springframework.jdbc.core.simple.JdbcClient;

import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;

public class MyLoansQuery {
    public record LoanLine(String title, String author, LocalDate dueOn, long daysLeft, String feeSoFar) {}

    private final JdbcClient db;
    private final Clock clock;

    public MyLoansQuery(JdbcClient db, Clock clock) {
        this.db = db;
        this.clock = clock;
    }

    public List<LoanLine> forMember(String memberId) {
        LocalDate today = LocalDate.now(clock);
        return db.sql("""
                        select title, author, due_on from member_loans_view
                        where member_id = :memberId order by due_on""")
                .param("memberId", memberId)
                .query((row, n) -> {
                    LocalDate dueOn = row.getObject("due_on", LocalDate.class);
                    long daysLeft = ChronoUnit.DAYS.between(today, dueOn);
                    return new LoanLine(row.getString("title"), row.getString("author"),
                            dueOn, daysLeft, LateFee.forDaysLate(-daysLeft).toString());
                })
                .list();
    }
}
```

`LateFee` is the rule L7 that Chapter 09 extracted into the domain. The
read side uses the rule, but owns none.

### Eventual consistency

With the projection running after commit, there is a moment — usually a
few milliseconds — when a member has borrowed a book, but the "my
loans" page does not show it yet. The two sides are *eventually
consistent*: they agree, but not at every instant.

For beginners this sounds alarming. In practice it is common and
manageable, and the real world works this way too: the library's
printed list of overdue books is out of date the moment a book comes
back. What matters is that the application handles the gap honestly:

| Technique | How it helps |
| --- | --- |
| Return the result of the command | The borrow screen shows the new loan from the command's response, not from the read model |
| Read your own writes | After a command, read that user's data from the write side for a short while |
| Show freshness | "Updated a moment ago" on screens where it matters |
| Keep the delay short and measured | Monitor the time from event to projection |

If none of this is acceptable for a screen, run its projection in the
same transaction. CQRS does not require eventual consistency; it only
allows it.

## Event sourcing: the idea

The write side above still stores the *current state* of each loan: one
row, overwritten at every renewal. The events were published and then
forgotten. *Event sourcing* turns this around: the events are the
stored data, and the current state is computed from them.

```text
Stored for loan 4f1c…                        Current state, computed
1. LoanStarted   borrowed 2027-03-01, due 2027-03-22
2. LoanRenewed   on 2027-03-20, due 2027-04-10      → due 2027-04-29, renewed twice,
3. LoanRenewed   on 2027-04-08, due 2027-04-29         still on loan
```

A bank account is the classic example. The bank does not just store
your balance; it stores every transaction, and the balance is their
sum. Nobody would accept a bank that could tell you your balance but not
how it got there.

| | Storing state | Event sourcing |
| --- | --- | --- |
| What is stored | The current values | Every change, in order |
| History | Lost, unless you add audit tables | Complete, by construction |
| Answering "what was the due date on 15 March?" | Usually impossible | Replay the events up to that day |
| New read models later | Only from current data | Replay all events into the new projection |
| Changing data | Update in place | Append a new event; old events never change |
| Complexity | Low | Higher: replay, versioning of events, projections are required |

### An event-sourced loan

Here the `Loan` of Chapter 03 is rebuilt on events. This class
*replaces* it in an event-sourced version of the lending code; it is not
a second copy of the rules. Each command method checks the rules against
the current state and, if they allow it, records a new event. Applying
an event is the only way the state changes — both for new events and
during replay:

```java
package com.example.library.lending.eventsourced;

import com.example.library.domain.BookId;
import com.example.library.domain.LendingRefused;
import com.example.library.domain.LoanId;
import com.example.library.domain.MemberId;
import com.example.library.domain.Money;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;

public final class EventSourcedLoan {
    static final int LOAN_DAYS = 21;
    static final int MAX_RENEWALS = 2;
    static final Money FEE_PER_DAY = Money.cents(50);
    static final Money MAX_FEE = Money.euros(10);

    private LoanId id;
    private LocalDate dueOn;
    private int renewals;
    private boolean ended;
    private long version;                        // number of events applied so far
    private final List<LoanEvent> newEvents = new ArrayList<>();

    private EventSourcedLoan() {
    }

    public static EventSourcedLoan start(BookId bookId, MemberId memberId, LocalDate today) {
        var loan = new EventSourcedLoan();
        loan.record(new LoanEvent.LoanStarted(LoanId.newId(), bookId, memberId,
                today, today.plusDays(LOAN_DAYS)));
        return loan;
    }

    public static EventSourcedLoan replay(List<LoanEvent> history) {
        var loan = new EventSourcedLoan();
        history.forEach(loan::apply);
        return loan;
    }

    public void renew(LocalDate today) {
        if (ended) {
            throw new IllegalStateException("Loan " + id.value() + " has already ended");
        }
        if (today.isAfter(dueOn)) {
            throw new LendingRefused(LendingRefused.Reason.LOAN_OVERDUE);
        }
        if (renewals >= MAX_RENEWALS) {
            throw new LendingRefused(LendingRefused.Reason.RENEWAL_LIMIT_REACHED);
        }
        record(new LoanEvent.LoanRenewed(id, today, today.plusDays(LOAN_DAYS)));
    }

    public Money end(LocalDate today) {
        if (ended) {
            throw new IllegalStateException("Loan " + id.value() + " has already ended");
        }
        long daysLate = Math.max(0, ChronoUnit.DAYS.between(dueOn, today));
        Money fee = FEE_PER_DAY.times(daysLate).atMost(MAX_FEE);
        record(new LoanEvent.LoanEnded(id, today, fee));
        return fee;
    }

    private void record(LoanEvent event) {
        apply(event);
        newEvents.add(event);
    }

    private void apply(LoanEvent event) {
        switch (event) {
            case LoanEvent.LoanStarted e -> {
                id = e.loanId();
                dueOn = e.dueOn();
            }
            case LoanEvent.LoanRenewed e -> {
                dueOn = e.newDueOn();
                renewals++;
            }
            case LoanEvent.LoanEnded e -> ended = true;
        }
        version++;
    }

    public List<LoanEvent> newEvents() { return List.copyOf(newEvents); }
    public long versionBeforeNewEvents() { return version - newEvents.size(); }
    public LoanId id() { return id; }
    public LocalDate dueOn() { return dueOn; }
    public int renewals() { return renewals; }
    public boolean isEnded() { return ended; }
}
```

The class keeps only the state its rules need: the due date, the number
of renewals, whether it has ended. It does not even store the book or
the member — those are in the `LoanStarted` event, for any projection
that wants them. This is a typical, and freeing, effect of event
sourcing: the write model holds only what decisions need.

```java
package com.example.library.lending.eventsourced;

import com.example.library.domain.BookId;
import com.example.library.domain.LoanId;
import com.example.library.domain.MemberId;
import com.example.library.domain.Money;

import java.time.LocalDate;

public sealed interface LoanEvent {
    LoanId loanId();

    record LoanStarted(LoanId loanId, BookId bookId, MemberId memberId,
                       LocalDate borrowedOn, LocalDate dueOn) implements LoanEvent {}

    record LoanRenewed(LoanId loanId, LocalDate renewedOn, LocalDate newDueOn) implements LoanEvent {}

    record LoanEnded(LoanId loanId, LocalDate returnedOn, Money fee) implements LoanEvent {}
}
```

### The event store

An *event store* saves events in order, per entity — each entity's list
of events is called a *stream* — and loads them again. Its port is
small:

```java
package com.example.library.lending.eventsourced;

import com.example.library.domain.LoanId;

import java.util.List;

public interface LoanEventStore {
    List<LoanEvent> load(LoanId loanId);

    /** Appends events, if the stream still has the expected number of events. */
    void append(LoanId loanId, long expectedVersion, List<LoanEvent> events);

    final class ConcurrencyConflict extends RuntimeException {
        public ConcurrencyConflict(LoanId loanId) {
            super("Loan " + loanId.value() + " was changed by someone else");
        }
    }
}
```

The `expectedVersion` parameter protects against two people changing the
same loan at once. A librarian and a member both load the loan after
event 2, and both renew it. The first append succeeds, making the stream
three events long. The second says "I expect 2 events", finds 3, and is
refused. This is called *optimistic concurrency*: assume conflicts are
rare, and detect them instead of locking.

An in-memory implementation shows the whole mechanism:

```java
package com.example.library.lending.eventsourced;

import com.example.library.domain.LoanId;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class InMemoryLoanEventStore implements LoanEventStore {
    private final Map<LoanId, List<LoanEvent>> streams = new HashMap<>();

    @Override
    public synchronized List<LoanEvent> load(LoanId loanId) {
        return List.copyOf(streams.getOrDefault(loanId, List.of()));
    }

    @Override
    public synchronized void append(LoanId loanId, long expectedVersion, List<LoanEvent> events) {
        List<LoanEvent> stream = streams.computeIfAbsent(loanId, id -> new ArrayList<>());
        if (stream.size() != expectedVersion) {
            throw new ConcurrencyConflict(loanId);
        }
        stream.addAll(events);
    }
}
```

In production the store is usually a database table with one row per
event, a stream id, a position, the event type, and the event as JSON —
with a unique constraint on stream id and position, which gives the
same concurrency check. Dedicated event-store databases, such as
KurrentDB (formerly EventStoreDB) or Axon Server, add subscriptions and
other features.

A use case on top of the store follows a fixed rhythm — load, replay,
decide, append:

```java
package com.example.library.lending.eventsourced;

import com.example.library.domain.LoanId;

import java.time.Clock;
import java.time.LocalDate;

public class RenewLoanService {
    private final LoanEventStore store;
    private final Clock clock;

    public RenewLoanService(LoanEventStore store, Clock clock) {
        this.store = store;
        this.clock = clock;
    }

    public LocalDate renew(LoanId loanId) {
        EventSourcedLoan loan = EventSourcedLoan.replay(store.load(loanId));
        loan.renew(LocalDate.now(clock));
        store.append(loanId, loan.versionBeforeNewEvents(), loan.newEvents());
        return loan.dueOn();
    }
}
```

### Testing an event-sourced model

Tests of event-sourced code read like stories: given these past events,
when this command runs, then these new events result — or this refusal.

```java
package com.example.library.lending.eventsourced;

import com.example.library.domain.BookId;
import com.example.library.domain.LendingRefused;
import com.example.library.domain.MemberId;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class EventSourcedLoanTest {
    BookId book = new BookId("B-204");
    MemberId robin = new MemberId("M-17");

    @Test
    void replayGivesTheSameStateAsTheOriginal() {
        var loan = EventSourcedLoan.start(book, robin, LocalDate.of(2027, 3, 1));
        loan.renew(LocalDate.of(2027, 3, 20));

        var replayed = EventSourcedLoan.replay(loan.newEvents());

        assertThat(replayed.dueOn()).isEqualTo(LocalDate.of(2027, 4, 10));
        assertThat(replayed.renewals()).isEqualTo(1);
    }

    @Test
    void refusesAThirdRenewal() {
        var loan = EventSourcedLoan.start(book, robin, LocalDate.of(2027, 3, 1));
        loan.renew(LocalDate.of(2027, 3, 20));
        loan.renew(LocalDate.of(2027, 4, 8));

        assertThatThrownBy(() -> loan.renew(LocalDate.of(2027, 4, 25)))
                .isInstanceOf(LendingRefused.class)
                .hasMessageContaining("RENEWAL_LIMIT_REACHED");
        assertThat(loan.newEvents()).hasSize(3);
    }

    @Test
    void detectsTwoRenewalsAtTheSameTime() {
        var store = new InMemoryLoanEventStore();
        var started = EventSourcedLoan.start(book, robin, LocalDate.of(2027, 3, 1));
        store.append(started.id(), 0, started.newEvents());

        var atTheDesk = EventSourcedLoan.replay(store.load(started.id()));
        var online = EventSourcedLoan.replay(store.load(started.id()));
        atTheDesk.renew(LocalDate.of(2027, 3, 20));
        online.renew(LocalDate.of(2027, 3, 20));

        store.append(started.id(), atTheDesk.versionBeforeNewEvents(), atTheDesk.newEvents());
        assertThatThrownBy(() -> store.append(started.id(),
                online.versionBeforeNewEvents(), online.newEvents()))
                .isInstanceOf(LoanEventStore.ConcurrencyConflict.class);
    }

    @Test
    void renewalServiceStoresTheNewEvent() {
        var store = new InMemoryLoanEventStore();
        var started = EventSourcedLoan.start(book, robin, LocalDate.of(2027, 3, 1));
        store.append(started.id(), 0, started.newEvents());
        var clock = Clock.fixed(Instant.parse("2027-03-20T10:00:00Z"), ZoneOffset.UTC);

        var newDueOn = new RenewLoanService(store, clock).renew(started.id());

        assertThat(newDueOn).isEqualTo(LocalDate.of(2027, 4, 10));
        assertThat(store.load(started.id())).hasSize(2);
    }
}
```

### Projections from history

With every event stored, a new read model is a new projection run over
all past events. Suppose the library council asks, years after launch,
"how many loans are renewed at least once, by month?" With stored state,
the history is gone. With event sourcing, a projection that counts
`LoanRenewed` events by month answers the question for every year since
the system started.

| Event-sourcing term | Meaning |
| --- | --- |
| **Stream** | All events of one entity, in order |
| **Replay** | Applying a stream's events to rebuild the current state |
| **Projection** | Code that turns events into a read model |
| **Snapshot** | A saved state after many events, so replay can start there instead of at event 1 |
| **Upcasting** | Converting old versions of an event to the current version when it is loaded |
| **Optimistic concurrency** | Appending only if the stream has the expected length |

### The hard parts of event sourcing

Event sourcing is powerful, and it has costs that only show up later.
Know them before choosing it:

| Hard part | Why it is hard | Usual answer |
| --- | --- | --- |
| Events are forever | Stored events never change, so a badly designed event stays in the history | Design events carefully, in domain language; version them |
| Changing event formats | Code must read every version ever written | Upcasters; or new event types alongside old ones |
| Personal data | Regulations such as the GDPR demand that personal data can be deleted, but events are never changed | Keep personal data out of events, referenced by id; or encrypt it per person and delete the key (*crypto-shredding*) |
| Long streams | Replaying thousands of events is slow | Snapshots, or shorter-lived entities |
| Queries over current state | "All loans due tomorrow" cannot be answered from streams | A projection for each such query — event sourcing needs CQRS |
| Learning curve | Replay, projections, versioning, and eventual consistency are all new | Start with one small, well-suited part of the application |

!!! warning "Event sourcing everywhere"
    The most common mistake with event sourcing is using it for the
    whole application. The catalogue of books, member addresses, and
    opening hours gain nothing from a full history and pay all the costs.
    Use it where history is the point — loans and fees, perhaps — and
    store state everywhere else.

## The five change requests

These answers assume the CQRS version — the hexagon of Chapter 06 plus
the read model — with event sourcing for loans where it matters.

| Request | What changes | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | The rule in the write model, as in Chapter 06 | No change on the read side |
| **CR2** Self-service machine | A new driving adapter; commands and queries are both usable | Same as the hexagon |
| **CR3** Text messages instead of email | A new notifier, or a new event listener that sends texts on `BookBorrowed` | Events make new reactions cheap: add a listener, change nothing else |
| **CR4** Reservations | A `BookReserved` event; reservation rules on the write side; every projection's `switch` is checked by the compiler; a listener notifies the member on `BookReturned` | Events make the feature's reactions explicit; projections must be extended |
| **CR5** Fast "my loans" screen | A read table kept by a projection, and a one-table query, shown above | The problem CQRS was made for |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| Each side is simple: rules on one, fast reads on the other | More moving parts: events, projections, read tables |
| Read models fit screens exactly, and can be added at any time | Eventual consistency, if chosen, must be handled in the user interface |
| Reads and writes can be scaled and stored separately | Projections must be rebuilt when they are wrong or new |
| With event sourcing: complete history, audit, and time travel for free | With event sourcing: event versioning, personal data, and replay cost |
| Events make reactions — notifications, statistics — easy to add | Easy to over-apply; on simple data it is pure overhead |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| CQRS for the whole system | Commands, queries, and projections for the opening hours page | Apply it to the parts with real read or history needs |
| Rules on the read side | The read model decides whether a renewal is allowed | Reads only show; decisions go through commands |
| Events that describe database changes | `LoanRowUpdated` with every column | Events in domain language: `LoanRenewed` |
| Ignoring the delay | The user borrows a book, and the next page says they have none | Return the command's result; read your own writes |
| No way to rebuild | Read tables that can only be fixed by hand | Every projection can be rebuilt from events or from the write side |
| Personal data in events | Names and addresses in `BookBorrowed`, stored forever | Ids in events; personal data in a deletable store |

## When to use it

Use CQRS when:

- reading and writing have **very different needs** — many screens with
  joined data, high read traffic, search;
- the write side has **real rules**, and you do not want reads to bend
  the domain model out of shape;
- you already have **events**, or want them for notifications and
  integration.

Add event sourcing when:

- **history is a requirement** — audit, legal traceability, "what did we
  know when" — as in finance, insurance, and lending;
- you expect to need **read models nobody has thought of yet**;
- the team is ready to learn replay, projections, and event versioning,
  and applies it to a well-chosen part of the application.

Do not use either for simple data management, or as the starting
architecture of a new team.

## Summary

- CQRS separates the model that changes data from the model that reads
  it. Commands enforce rules; queries serve screens.
- It comes in degrees: separate classes, separate read tables kept by
  projections, separate stores with eventual consistency. Most
  applications need only the first two.
- Events, named in the past tense and in domain language, connect the
  write side to projections and other reactions.
- Event sourcing stores the events themselves and rebuilds state by
  replay. It gives complete history and cheap new read models, at the
  cost of event versioning, personal-data handling, and a steeper
  learning curve.
- Both are patterns for parts of an application, not architectures for
  all of it. They fit inside a hexagon, an onion, a clean architecture,
  or a module of a modular monolith.
