# 11 — Modular monolith

!!! abstract "In short"
    - A *modular monolith* is one application, deployed as one unit, that
      is divided inside into **business modules** — catalogue,
      membership, lending, notifications — each with a small public
      interface and hidden internals.
    - Modules talk to each other only through those interfaces, or by
      publishing and listening to **events**. Each module owns its data;
      no module reads another module's tables.
    - Inside, each module can use whichever architecture suits it: a
      hexagon for lending's rules, simple CRUD for the catalogue.
    - It offers much of the independence of microservices without a
      network between the parts. Spring Modulith, Java modules, Maven
      modules, or ArchUnit can enforce the boundaries.

Brookmere Library's system has grown. The city's other libraries want
to use it. A second team will build reservations (CR4) and an events
calendar; a third looks after membership, which the city now shares
with the swimming pools. In every architecture so far, all of this
lives in one code base where any class may, in principle, use any other
public class. The lending code reads the `members` table directly. A
change by the membership team breaks lending's tests.

The usual answer in the 2010s was to split the system into
*microservices*: separate applications, each with its own database,
talking over the network. Many teams found that this solved their
coupling problem by replacing it with a distribution problem. The
modular monolith takes the useful half of that idea — independent parts
with hard boundaries — and leaves out the network.

## Where it comes from

Dividing a program into modules is as old as Parnas's 1972 paper on
information hiding (Chapter 01). What is newer is the name, and the
deliberate choice of a *monolith* — a single deployable application —
as the target. Around 2018 several writers, among them Simon Brown and,
a little later, Kamil Grzybek, began to argue that most systems should
start as a well-structured monolith, and that many never need to become
anything else. Simon Brown summed up the problem with a famous line: if
you cannot build a well-structured monolith, what makes you think
microservices are the answer?

The modular monolith also draws heavily on *domain-driven design*. Eric
Evans's idea of a **bounded context** — a part of the system within
which a model and its words have one consistent meaning — is the best
guide for finding module boundaries.

## The idea

```mermaid
flowchart LR
    subgraph APP["One deployable application"]
        direction LR
        subgraph CAT["catalog"]
            CA([Catalog API])
            CI[internal]
        end
        subgraph MEM["membership"]
            MA([Membership API])
            MI[internal]
        end
        subgraph LEN["lending"]
            LA([Lending API<br/>+ events])
            LI[internal]
        end
        subgraph NOT["notifications"]
            NI[internal]
        end
        LI --> CA
        LI --> MA
        NI -. listens to .-> LA
        NI --> MA
    end
    APP --> DB[(One database,<br/>one schema per module)]
```

| Rule | Meaning |
| --- | --- |
| **Modules follow the business** | Each module is a business capability, such as lending or membership, not a technical layer |
| **Each module has a public API** | A few public types: interfaces, records, events. Everything else is hidden |
| **Modules use each other only through the API** | No access to another module's internal classes |
| **Each module owns its data** | Its own tables, ideally its own database schema. No other module reads or writes them |
| **Modules exchange ids and values, not objects** | Lending refers to a member by id, not by holding membership's `Member` entity |
| **No cycles** | If lending uses membership, membership must not use lending. Reverse needs go through events |
| **Inside, anything goes** | Each module chooses its own internal architecture |

### Monolith, modular monolith, microservices

| | Monolith (unstructured) | Modular monolith | Microservices |
| --- | --- | --- | --- |
| Deployed as | One unit | One unit | Many units |
| Boundaries between parts | Conventions, if any | Enforced in code and build | Enforced by the network |
| Calls between parts | Method calls, anywhere | Method calls through APIs; in-process events | Network calls; messages |
| Data | Shared tables | One database; tables owned per module | One database per service |
| Transactions across parts | Easy | Possible, but discouraged | Not available; needs sagas and compensation |
| Operations | One application to run | One application to run | Many: deployment, monitoring, tracing, versioning |
| Teams | Step on each other | Own modules; release together | Own services; release independently |
| Typical failure | Big ball of mud | Boundaries erode if unenforced | Distributed big ball of mud |

The last row is the important one. A modular monolith that lets its
boundaries erode becomes an ordinary ball of mud — but one that can still
be repaired with a refactoring. Microservices whose boundaries are wrong
become a *distributed* ball of mud, where every change needs several
services, deployed in the right order, and every bug crosses the
network.

## Finding module boundaries

The hardest part of a modular monolith is not the code; it is deciding
where the boundaries go. Good boundaries make most changes stay inside
one module. Bad ones make every change cross three.

Bounded contexts help. In each part of the library, the same word means
something slightly different:

| Word | In the catalogue | In membership | In lending |
| --- | --- | --- | --- |
| *Book* | Title, author, edition, subjects, shelf mark | — | Something that is either on loan or not |
| *Member* | — | Name, address, date of birth, card number, membership type | Someone who borrows: limits, unpaid fees, active loans |
| *Fee* | — | An amount owed, to be paid at the desk or online | The result of a late return, rule L7 |

When the meaning of a word changes, you are usually crossing a boundary.
Inside lending, a member is a *borrower*, and lending needs only the
borrower's id, email, and unpaid fees — not their address or date of
birth.

| Heuristic | Question to ask |
| --- | --- |
| Language | Does the same word mean something different here? |
| Data | Which data does this rule need, and who changes that data? |
| Change | Do these things change for the same reasons, at the same time? |
| People | Which librarian, or which team, is responsible for this? |
| Independence | Could this part work, in a reduced way, if the other were down? |

For the library, this leads to four modules:

| Module | Owns | Public API |
| --- | --- | --- |
| `catalog` | Books, authors, subjects | Look up a book's title and author |
| `membership` | Members, contact details, unpaid fees | Look up a borrower; charge a fee |
| `lending` | Loans, rules L1–L7, which books are on loan | Borrow and return; events `BookBorrowed`, `BookReturned` |
| `notifications` | Message templates, sent messages | None; it only listens to events |

Notice one decision in this table: whether a book is on loan is owned by
**lending**, not by the catalogue. In Chapter 03 the `Book` had an
`onLoan` flag. But the catalogue does not care whether a book is on
loan; only lending does. Moving the fact to the module that uses it
removes a reason for lending to write into the catalogue.

## The library as a modular monolith

This chapter uses **Spring Modulith**, a Spring project for modular
monoliths. Its conventions are simple. Each direct sub-package of the
application's main package is a module. Types directly in that package
are the module's public API. Types in sub-packages, such as `internal`,
are hidden from other modules.

```text
com.example.library
├── LibraryApplication.java
├── catalog/                         module
│   ├── Catalog.java                 API
│   ├── BookSummary.java             API
│   └── internal/JdbcCatalog.java
├── membership/                      module
│   ├── Membership.java              API
│   ├── Borrower.java                API
│   └── internal/JdbcMembership.java
├── lending/                         module
│   ├── Lending.java                 API
│   ├── LoanReceipt.java             API
│   ├── BookBorrowed.java            API: event
│   ├── BookReturned.java            API: event
│   └── internal/
│       ├── domain/                  Chapter 03's domain model
│       ├── LendingService.java
│       ├── LoanStore.java
│       └── LoanController.java
└── notifications/                   module
    └── LoanMailer.java
```

### The membership and catalogue modules

The membership module's API is an interface and a record. The record is
lending's view of a member — a *borrower* — not the full member with
address and date of birth:

```java
package com.example.library.membership;

import java.util.Optional;

public interface Membership {
    Optional<Borrower> borrower(String memberId);

    void chargeFee(String memberId, long cents);
}
```

```java
package com.example.library.membership;

public record Borrower(String memberId, String name, String email, long unpaidFeesCents) {}
```

The implementation is internal. `@Service` makes Spring create it; other
modules receive it only as a `Membership`:

```java
package com.example.library.membership.internal;

import com.example.library.membership.Borrower;
import com.example.library.membership.Membership;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;

import java.util.Optional;

@Service
class JdbcMembership implements Membership {
    private final JdbcClient db;

    JdbcMembership(JdbcClient db) {
        this.db = db;
    }

    @Override
    public Optional<Borrower> borrower(String memberId) {
        return db.sql("select id, name, email, unpaid_fees_cents from membership.members where id = :id")
                .param("id", memberId)
                .query((row, n) -> new Borrower(row.getString("id"), row.getString("name"),
                        row.getString("email"), row.getLong("unpaid_fees_cents")))
                .optional();
    }

    @Override
    public void chargeFee(String memberId, long cents) {
        db.sql("update membership.members set unpaid_fees_cents = unpaid_fees_cents + :cents where id = :id")
                .param("cents", cents)
                .param("id", memberId)
                .update();
    }
}
```

The table is `membership.members`: the module's tables live in its own
database schema, `membership`. Nothing outside the module touches them.

The catalogue module is built the same way:

```java
package com.example.library.catalog;

import java.util.Optional;

public interface Catalog {
    Optional<BookSummary> find(String bookId);
}
```

```java
package com.example.library.catalog;

public record BookSummary(String bookId, String title, String author) {}
```

```java
package com.example.library.catalog.internal;

import com.example.library.catalog.BookSummary;
import com.example.library.catalog.Catalog;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;

import java.util.Optional;

@Service
class JdbcCatalog implements Catalog {
    private final JdbcClient db;

    JdbcCatalog(JdbcClient db) {
        this.db = db;
    }

    @Override
    public Optional<BookSummary> find(String bookId) {
        return db.sql("select id, title, author from catalog.books where id = :id")
                .param("id", bookId)
                .query((row, n) -> new BookSummary(row.getString("id"),
                        row.getString("title"), row.getString("author")))
                .optional();
    }
}
```

Both modules are simple data management, so their insides are simple:
one class each, SQL included. No ports, no domain model. That is a
legitimate choice *inside* a module, because the module's API hides it.
If membership ever grows complex rules, it can become a hexagon without
any other module noticing.

### The lending module

Lending has the rules, so inside it keeps the domain model of Chapter 03
in `lending.internal.domain`. Its `Member` and `Book` are now *lending's*
view of members and books, built from the other modules' answers.

The public API of the module is an interface, a receipt, and two events:

```java
package com.example.library.lending;

public interface Lending {
    LoanReceipt borrow(String memberId, String bookId);

    void returnBook(String bookId);
}
```

```java
package com.example.library.lending;

import java.time.LocalDate;

public record LoanReceipt(String loanId, String title, LocalDate dueOn) {}
```

```java
package com.example.library.lending;

import java.time.LocalDate;

public record BookBorrowed(String loanId, String memberId, String bookId,
                           String title, LocalDate dueOn) {}
```

```java
package com.example.library.lending;

public record BookReturned(String bookId, String memberId, long feeCents) {}
```

The events carry plain values — ids, a title, a date — not domain
objects. Another module must be able to use them without knowing
lending's internals.

The service implements the API. It asks the membership and catalogue
modules for what it needs through their interfaces, applies the rules,
stores the loan in its own table, and publishes an event:

```java
package com.example.library.lending.internal;

import com.example.library.catalog.BookSummary;
import com.example.library.catalog.Catalog;
import com.example.library.lending.BookBorrowed;
import com.example.library.lending.BookReturned;
import com.example.library.lending.Lending;
import com.example.library.lending.LoanReceipt;
import com.example.library.lending.internal.domain.*;
import com.example.library.membership.Borrower;
import com.example.library.membership.Membership;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.util.NoSuchElementException;

@Service
class LendingService implements Lending {
    private final Membership membership;
    private final Catalog catalog;
    private final LoanStore loans;
    private final ApplicationEventPublisher events;
    private final Clock clock;
    private final LendingPolicy policy = new LendingPolicy();

    LendingService(Membership membership, Catalog catalog, LoanStore loans,
                   ApplicationEventPublisher events, Clock clock) {
        this.membership = membership;
        this.catalog = catalog;
        this.loans = loans;
        this.events = events;
        this.clock = clock;
    }

    @Override
    @Transactional
    public LoanReceipt borrow(String memberId, String bookId) {
        LocalDate today = LocalDate.now(clock);
        Borrower borrower = membership.borrower(memberId)
                .orElseThrow(() -> new NoSuchElementException("Member " + memberId));
        BookSummary summary = catalog.find(bookId)
                .orElseThrow(() -> new NoSuchElementException("Book " + bookId));

        var member = new Member(new MemberId(memberId), borrower.name(), borrower.email(),
                Money.cents(borrower.unpaidFeesCents()));
        var book = new Book(new BookId(bookId), summary.title(), loans.isOnLoan(bookId));
        policy.checkCanBorrow(member, book, loans.activeFor(member.id()), today);

        Loan loan = Loan.start(book.id(), member.id(), today);
        loans.save(loan);
        events.publishEvent(new BookBorrowed(loan.id().value(), memberId, bookId,
                summary.title(), loan.dueOn()));
        return new LoanReceipt(loan.id().value(), summary.title(), loan.dueOn());
    }

    @Override
    @Transactional
    public void returnBook(String bookId) {
        Loan loan = loans.activeForBook(bookId)
                .orElseThrow(() -> new NoSuchElementException("No active loan for " + bookId));
        Money fee = loan.end(LocalDate.now(clock));
        loans.save(loan);
        if (fee.isMoreThan(Money.ZERO)) {
            membership.chargeFee(loan.memberId().value(), fee.cents());
        }
        events.publishEvent(new BookReturned(bookId, loan.memberId().value(), fee.cents()));
    }
}
```

Two kinds of communication between modules appear here, and the choice
between them matters:

| | Calling another module's API | Publishing an event |
| --- | --- | --- |
| Example | `membership.chargeFee(…)` | `publishEvent(…)` with a `BookBorrowed` event |
| The caller knows the other module | Yes | No: it does not know who listens |
| Result | Immediate; part of the same transaction | Later, or in the same transaction, depending on configuration |
| Dependency direction | Lending → membership | Notifications → lending (the listener depends on the event type) |
| Use when | The caller needs an answer, or the action must succeed together with its own | Others should react, and the caller does not care how |

Charging the fee is a call, because it must happen with the return or
not at all. The confirmation email is an event, because lending should
not have to know that emails, text messages, or statistics exist.

`LoanStore` is lending's internal JDBC code, in its own schema. It
is the persistence code of Chapter 06, reshaped around lending's
questions — including "is this book on loan?", which lending now owns:

```java
package com.example.library.lending.internal;

import com.example.library.lending.internal.domain.BookId;
import com.example.library.lending.internal.domain.Loan;
import com.example.library.lending.internal.domain.LoanId;
import com.example.library.lending.internal.domain.MemberId;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
class LoanStore {
    private static final String COLUMNS =
            "id, book_id, member_id, borrowed_on, due_on, renewals, returned_on";
    private final JdbcClient db;

    LoanStore(JdbcClient db) {
        this.db = db;
    }

    List<Loan> activeFor(MemberId memberId) {
        return db.sql("select " + COLUMNS + " from lending.loans "
                        + "where member_id = :id and returned_on is null")
                .param("id", memberId.value()).query(LoanStore::toLoan).list();
    }

    Optional<Loan> activeForBook(String bookId) {
        return db.sql("select " + COLUMNS + " from lending.loans "
                        + "where book_id = :id and returned_on is null")
                .param("id", bookId).query(LoanStore::toLoan).optional();
    }

    boolean isOnLoan(String bookId) {
        return activeForBook(bookId).isPresent();
    }

    void save(Loan loan) {
        db.sql("""
                        insert into lending.loans (id, book_id, member_id, borrowed_on, due_on, renewals, returned_on)
                        values (:id, :bookId, :memberId, :borrowedOn, :dueOn, :renewals, :returnedOn)
                        on conflict (id) do update
                        set due_on = excluded.due_on, renewals = excluded.renewals,
                            returned_on = excluded.returned_on""")
                .param("id", loan.id().value())
                .param("bookId", loan.bookId().value())
                .param("memberId", loan.memberId().value())
                .param("borrowedOn", loan.borrowedOn())
                .param("dueOn", loan.dueOn())
                .param("renewals", loan.renewals())
                .param("returnedOn", loan.returnedOn().orElse(null))
                .update();
    }

    private static Loan toLoan(ResultSet row, int n) throws SQLException {
        return new Loan(new LoanId(row.getString("id")), new BookId(row.getString("book_id")),
                new MemberId(row.getString("member_id")),
                row.getObject("borrowed_on", LocalDate.class),
                row.getObject("due_on", LocalDate.class),
                row.getInt("renewals"), row.getObject("returned_on", LocalDate.class));
    }
}
```

The web controller is internal to lending too. No other module needs to
call it:

```java
package com.example.library.lending.internal;

import com.example.library.lending.Lending;
import com.example.library.lending.LoanReceipt;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
class LoanController {
    private final Lending lending;

    LoanController(Lending lending) {
        this.lending = lending;
    }

    record BorrowRequest(String memberId, String bookId) {}

    @PostMapping("/loans")
    @ResponseStatus(HttpStatus.CREATED)
    LoanReceipt borrow(@RequestBody BorrowRequest request) {
        return lending.borrow(request.memberId(), request.bookId());
    }
}
```

Almost every class in the module is package-private. From outside,
lending is four public types.

### The notifications module

Notifications has no API at all. It listens for lending's events, asks
membership for the email address, and sends the message:

```java
package com.example.library.notifications;

import com.example.library.lending.BookBorrowed;
import com.example.library.membership.Membership;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.modulith.events.ApplicationModuleListener;
import org.springframework.stereotype.Component;

@Component
class LoanMailer {
    private final Membership membership;
    private final JavaMailSender mailSender;

    LoanMailer(Membership membership, JavaMailSender mailSender) {
        this.membership = membership;
        this.mailSender = mailSender;
    }

    @ApplicationModuleListener
    void on(BookBorrowed event) {
        membership.borrower(event.memberId()).ifPresent(borrower -> {
            var message = new SimpleMailMessage();
            message.setFrom("loans@brookmere-library.example");
            message.setTo(borrower.email());
            message.setSubject("You borrowed " + event.title());
            message.setText("Please return it by " + event.dueOn() + ".");
            mailSender.send(message);
        });
    }
}
```

`@ApplicationModuleListener` is Spring Modulith's annotation for a
listener in another module. It comes in the `spring-modulith-events-api`
library, which the starter for the event publication registry,
`spring-modulith-starter-jdbc`, brings along. It runs the method *after* the lending
transaction has committed, in a separate thread and its own transaction.
A failing email therefore cannot undo a loan — extension 6a of the use
case, solved by the structure. With Spring Modulith's *event publication
registry* switched on, each event is also stored with the transaction
and redelivered if the listener fails, so no confirmation is silently
lost.

```java
package com.example.library;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class LibraryApplication {
    public static void main(String[] args) {
        SpringApplication.run(LibraryApplication.class, args);
    }
}
```

## Enforcing the boundaries

The conventions above are only worth something if they are checked.
Spring Modulith reads the package structure and verifies it in one line:

```java
package com.example.library;

import org.junit.jupiter.api.Test;
import org.springframework.modulith.core.ApplicationModules;

class ModularityTest {

    @Test
    void modulesRespectTheirBoundaries() {
        ApplicationModules.of(LibraryApplication.class).verify();
    }
}
```

`verify()` fails the build if any module uses another module's internal
types, or if the modules depend on each other in a cycle. If someone in
the notifications module writes `import com.example.library.lending.internal.LoanStore`,
the test names the module, the type, and the line.

There are other ways to enforce module boundaries in Java, from light to
strict:

| Technique | How it works | Strength |
| --- | --- | --- |
| Package-private classes | Internal classes without `public` | Prevents use from other packages; does not cover sub-packages |
| ArchUnit | Rules over packages, as in earlier chapters | Build fails on violation |
| Spring Modulith | Convention-based module detection, `verify()`, and module-level tests and documentation | Build fails; also checks cycles and events |
| Java modules (`module-info.java`) | Each module is a JAR that `exports` only its API package | Compiler refuses access to non-exported packages |
| Maven or Gradle modules | Each module is a build project, often split into `-api` and `-impl` | The compiler cannot see what is not a dependency |

Spring Modulith can do more than check. It can generate diagrams of the
modules and their dependencies from the code, so the documentation is
never out of date, and it supports tests that start only one module
with `@ApplicationModuleTest`, using fakes for its neighbours.

### Data ownership

The code above uses three database schemas — `catalog`, `membership`,
`lending` — in one database. That makes the ownership visible, and it
makes a later split possible. The rules are simple to state and easy to
break:

- A module reads and writes only its own schema.
- No foreign keys between schemas. `lending.loans.member_id` is just an
  id, not a reference the database enforces.
- No joins across schemas. If lending needs a member's name, it asks
  membership's API.

The last rule has a price, and CR5 shows it: the "my loans" page needs
titles and authors from the catalogue. Lending can ask the catalogue for
each book, or — better for a busy page — keep its own copy of the title
and author, filled from the events or at borrowing time, in a read model
as in Chapter 10. Modules trade some duplication of data for
independence.

## Inside each module: any architecture

Each module in this library uses a different internal style, and that
is intended:

| Module | Internal style | Why |
| --- | --- | --- |
| `catalog` | One class with SQL (transaction script) | Data management; no rules |
| `membership` | One class with SQL | Data management; few rules |
| `lending` | Domain model with a service; could become a full hexagon | The rules L1–L7 |
| `notifications` | Event listeners | Pure reactions |

A modular monolith answers the *grouping* question at the top level —
by business capability — and lets each module answer the *dependency*
question for itself. Layered, hexagonal, clean, sliced, or event-sourced:
each module chooses, and can change its mind later without affecting
the others.

## From modules to microservices

A module with a clear API, its own schema, and communication by events
is most of the way to being a service. If one module needs to scale
differently, be released independently, or be owned by an independent
team, it can be extracted:

1. Make sure the module talks to the others only through its API and
   events, and that `verify()` passes.
2. Make sure its data is only in its schema, with no foreign keys or
   joins across schemas.
3. Replace in-process API calls to it with network calls — an HTTP
   client that implements the same interface.
4. Replace in-process events with a message broker.
5. Move the module's schema into its own database, and deploy the
   module as its own application.

Each step can be done and tested on its own, and most modules never
need any of them. Martin Fowler, in an article called *MonolithFirst*,
and Sam Newman, in his books on microservices, both recommend starting
with a monolith for exactly this reason: boundaries are cheap to move
inside one application and expensive to move between services.

## The five change requests

| Request | What changes in the modular library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | Membership adds the type to `Borrower`; lending's `LendingPolicy` uses it | Two modules change, because the data belongs to one and the rule to the other; the API change is explicit |
| **CR2** Self-service machine | A kiosk adapter that calls the `Lending` API, inside lending or as its own small module | No change to lending's internals |
| **CR3** Text messages instead of email | Notifications chooses email or SMS per member; nothing else changes | The event-based design pays off fully: lending never knew about email |
| **CR4** Reservations | A new `reservations` module with its own API and schema. Lending asks it whether a book is reserved before renewing; reservations listens to `BookReturned` and notifies the next member | A new team can build it with little coordination; the dependencies between lending and reservations must be designed carefully to avoid a cycle |
| **CR5** Fast "my loans" screen | A read model inside lending, filled at borrowing time with title and author | Works; needs deliberate duplication instead of a join |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| Clear business modules; teams can own them | Finding good boundaries is hard, and wrong ones are costly |
| Boundaries enforced by tools, not only by discipline | No joins and no shared tables: some data is duplicated |
| One deployable: simple operations, local calls, easy debugging | All modules are released together; one module's bug can stop the whole application |
| Each module chooses its internal architecture | Cross-module events add asynchrony and its testing questions |
| A safe path to microservices, when and if needed | Modules share the process: a memory leak or overload in one affects all |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| Modules by layer | Modules named `web`, `service`, `persistence` | Modules by business capability |
| Shared tables | Lending reads `membership.members` directly "for speed" | Ask the API, or keep a local copy from events |
| Fat APIs | A module exposing its entities and repositories | A few interfaces and records; ids and values only |
| A shared kernel that grows | `common` with entities used by all modules | Keep shared code to value types and technical helpers |
| Cycles | Lending calls membership, and membership calls lending | Reverse one direction with an event |
| Modules too small | Twenty modules with two classes each | Modules big enough to own a capability; split later when needed |
| No enforcement | Boundaries in a wiki page | `verify()` or ArchUnit in the build from day one |

## When to use it

A modular monolith is a strong default for:

- **medium to large business applications**, with several distinct
  business areas;
- **several teams** working on one application;
- systems that **might** need microservices one day, but not yet — or
  where nobody knows;
- organizations that want independent parts without operating a
  distributed system.

It adds little for a small application with one business area and one
team; there, a single hexagon or a layered application is enough. And
when parts truly need independent deployment, scaling, or technology,
the right modules can be extracted into services.

## Summary

- A modular monolith is one deployable application divided into
  business modules with public APIs and hidden internals.
- Modules communicate through APIs (when an answer is needed) or events
  (when others should react). They exchange ids and values, not
  entities, and avoid cycles.
- Each module owns its data: its own schema, no foreign keys or joins
  across modules.
- Boundaries come from the business: language, data, reasons for change,
  and responsibility. Bounded contexts are the best guide.
- Spring Modulith, ArchUnit, Java modules, or build modules enforce the
  boundaries. Enforcement from the first day is what keeps the monolith
  modular.
- Inside, each module picks its own architecture. Modules can later be
  extracted into services, one at a time, if a real need appears.
