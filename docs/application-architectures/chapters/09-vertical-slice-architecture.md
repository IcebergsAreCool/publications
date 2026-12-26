# 09 — Vertical slice architecture

!!! abstract "In short"
    - Vertical slice architecture organizes code by **feature**, not by
      layer or ring. Each request the application handles — *borrow a
      book*, *show my loans* — is one *slice*, with everything it needs
      from the endpoint to the database in one place.
    - Its guiding sentence, from Jimmy Bogard: *minimize coupling between
      slices, and maximize coupling within a slice*.
    - Each slice chooses its own internal style. A simple slice can be a
      short transaction script with SQL; a slice with real rules uses a
      domain model.
    - It makes features easy to find, add, and delete, and avoids
      abstractions that only exist "because the layer needs one". The
      price is the discipline to keep shared code small and to spot
      duplication that matters.

Look back at the change requests of the previous chapters. In the
layered library, a new feature touched the web package, the service
package, and the persistence package. In the hexagon, onion, and clean
versions, a new feature usually meant a driving port, a service or
interactor, perhaps a driven port, and adapters on both sides — spread
over five or more packages. Each architecture had a good reason for
every one of those places. But a developer adding *reservations* had to
open them all.

Vertical slice architecture starts from that observation. If most
changes are features, why not put each feature in one place? This
chapter explains the idea, rebuilds the library as slices, and shows
where the approach shines and where it needs care.

## Where it comes from

Jimmy Bogard, a .NET developer known for the MediatR library, described
*vertical slice architecture* in a blog post in 2018, after using it on
projects for several years. He argued that layered and onion-style
architectures optimize for the wrong thing. They make every request
pass through the same layers and abstractions — a repository, a
service, a mapper — even when a request needs none of them. And they
spread every change across all the layers.

His alternative is to treat each request as its own unit:

> Minimize coupling between slices, and maximize coupling in a slice.

The picture is a layered cake cut vertically: each slice goes through
all the layers, but only for one feature.

```mermaid
flowchart TB
    subgraph L["Layers: one change crosses every layer"]
        direction TB
        L1[Web: all controllers]
        L2[Service: all services]
        L3[Data: all repositories]
        L1 --- L2 --- L3
    end
    subgraph V["Slices: one change stays in one slice"]
        direction LR
        S1["Borrow a book<br/>endpoint<br/>handler<br/>SQL"]
        S2["Return a book<br/>endpoint<br/>handler<br/>SQL"]
        S3["My loans<br/>endpoint<br/>query"]
        S4["Add a book<br/>endpoint<br/>insert"]
    end
```

The idea has relatives: *package by feature* is the older and simpler
advice to group code by feature rather than by layer, and CQRS
(Chapter 10) treats each command and query separately, which fits slices
naturally.

## The idea

A vertical slice architecture has three rules:

1. **One slice per request.** A slice is everything needed to handle one
   kind of request: the input and output types, the handler that does
   the work, the endpoint, and the data access.
2. **Slices do not depend on each other.** If two slices need the same
   thing, it moves into shared code — deliberately, and only when it is
   really the same thing.
3. **Each slice decides its own internal design.** There is no rule that
   every request must go through a repository, a service, and a mapper.
   The slice uses whatever its job needs.

The third rule is the most unusual. In the architectures so far, the
structure was the same for every use case, simple or complex. Here the
structure follows the complexity of each feature. Bogard describes it as
starting simple and *refactoring toward* patterns when a slice grows:
extract a domain object when rules accumulate, not before.

| | Layered, hexagonal, onion, clean | Vertical slices |
| --- | --- | --- |
| Unit of organization | Technical role or ring | Feature (one request) |
| Where a new feature goes | Several packages | One package |
| Shared abstractions | Many: services, repositories, ports for everyone | Few: only what is really shared |
| Structure inside | The same for every use case | Chosen per slice |
| Deleting a feature | Remove pieces from several packages | Delete one package |
| Main risk | Ceremony and spread | Duplication and inconsistency |

## The library, built as slices

```text
com.example.library
├── features/
│   ├── borrowbook/
│   │   ├── BorrowBook.java          command, result, and handler
│   │   └── BorrowBookEndpoint.java
│   ├── myloans/
│   │   └── MyLoans.java             query and endpoint in one file
│   └── addbook/
│       └── AddBook.java             a plain transaction script
├── domain/                          the Chapter 03 domain model, shared by slices that need rules
└── shared/                          small, truly shared infrastructure
    ├── Mailer.java
    ├── NotFound.java
    └── ErrorHandler.java
```

The `domain` package is the same domain model as before. It is shared
because the rules L1 to L7 belong to the library, not to any one
request. A vertical-slice architecture does not forbid a domain model;
it forbids forcing every slice through one.

### A slice with rules: borrow a book

*Borrow a book* has real rules, so its handler uses the domain model.
But it loads and stores data itself, with SQL, instead of going through
repository interfaces. The command, the result, and the handler live in
one file, so a reader sees the whole slice at once:

```java
package com.example.library.features.borrowbook;

import com.example.library.domain.*;
import com.example.library.shared.Mailer;
import com.example.library.shared.NotFound;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;

public final class BorrowBook {
    private BorrowBook() {
    }

    public record Command(String memberId, String bookId) {}

    public record Result(String loanId, String title, LocalDate dueOn) {}

    @Component
    public static class Handler {
        private final JdbcClient db;
        private final Mailer mailer;
        private final Clock clock;
        private final LendingPolicy policy = new LendingPolicy();

        public Handler(JdbcClient db, Mailer mailer, Clock clock) {
            this.db = db;
            this.mailer = mailer;
            this.clock = clock;
        }

        @Transactional
        public Result handle(Command command) {
            LocalDate today = LocalDate.now(clock);
            Member member = db.sql("select id, name, email, unpaid_fees_cents from members where id = :id")
                    .param("id", command.memberId())
                    .query((row, n) -> new Member(new MemberId(row.getString("id")),
                            row.getString("name"), row.getString("email"),
                            Money.cents(row.getLong("unpaid_fees_cents"))))
                    .optional()
                    .orElseThrow(() -> new NotFound("Member " + command.memberId()));
            Book book = db.sql("select id, title, on_loan from books where id = :id")
                    .param("id", command.bookId())
                    .query((row, n) -> new Book(new BookId(row.getString("id")),
                            row.getString("title"), row.getBoolean("on_loan")))
                    .optional()
                    .orElseThrow(() -> new NotFound("Book " + command.bookId()));
            List<Loan> activeLoans = db.sql("""
                            select id, book_id, member_id, borrowed_on, due_on, renewals
                            from loans where member_id = :id and returned_on is null""")
                    .param("id", command.memberId())
                    .query(Handler::toLoan)
                    .list();

            policy.checkCanBorrow(member, book, activeLoans, today);
            Loan loan = Loan.start(book.id(), member.id(), today);
            book.lend();

            db.sql("""
                            insert into loans (id, book_id, member_id, borrowed_on, due_on, renewals)
                            values (:id, :bookId, :memberId, :borrowedOn, :dueOn, 0)""")
                    .param("id", loan.id().value())
                    .param("bookId", book.id().value())
                    .param("memberId", member.id().value())
                    .param("borrowedOn", loan.borrowedOn())
                    .param("dueOn", loan.dueOn())
                    .update();
            db.sql("update books set on_loan = true where id = :id")
                    .param("id", book.id().value())
                    .update();
            mailer.send(member.email(), "You borrowed " + book.title(),
                    "Please return it by " + loan.dueOn() + ".");
            return new Result(loan.id().value(), book.title(), loan.dueOn());
        }

        private static Loan toLoan(ResultSet row, int n) throws SQLException {
            return new Loan(new LoanId(row.getString("id")), new BookId(row.getString("book_id")),
                    new MemberId(row.getString("member_id")),
                    row.getObject("borrowed_on", LocalDate.class),
                    row.getObject("due_on", LocalDate.class), row.getInt("renewals"), null);
        }
    }
}
```

The endpoint is a thin web entry into the slice. It sits next to the
handler, because it belongs to the same feature:

```java
package com.example.library.features.borrowbook;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
class BorrowBookEndpoint {
    private final BorrowBook.Handler handler;

    BorrowBookEndpoint(BorrowBook.Handler handler) {
        this.handler = handler;
    }

    @PostMapping("/loans")
    @ResponseStatus(HttpStatus.CREATED)
    BorrowBook.Result borrow(@RequestBody BorrowBook.Command command) {
        return handler.handle(command);
    }
}
```

The endpoint is package-private: no other slice can use it. The handler
is public, so that a second entry point — the kiosk of CR2 — can call it.

Compare this slice with the hexagon. The rules are the same objects,
untouched by SQL. What disappeared are the repository ports and their
adapters: the slice talks to the database directly, because it is the
only code that needs exactly these queries. What appeared is SQL next to
the use-case flow — the mixing that Chapter 03 warned about. The slice
accepts that trade-off on purpose, keeping it contained: the SQL belongs
to this slice only, and the rules stay in the domain model.

### A query slice: my loans

The "my loans" page (CR5) reads data and changes nothing. It has no
reason to load entities, check rules, or go through a repository. The
slice is a query, straight from the database into the records the page
shows:

```java
package com.example.library.features.myloans;

import com.example.library.domain.LateFee;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;

@RestController
class MyLoans {
    record LoanLine(String title, String author, LocalDate dueOn, long daysLeft, String feeSoFar) {}

    private final JdbcClient db;
    private final Clock clock;

    MyLoans(JdbcClient db, Clock clock) {
        this.db = db;
        this.clock = clock;
    }

    @GetMapping("/members/{memberId}/loans")
    List<LoanLine> myLoans(@PathVariable String memberId) {
        LocalDate today = LocalDate.now(clock);
        return db.sql("""
                        select b.title, b.author, l.due_on
                        from loans l join books b on b.id = l.book_id
                        where l.member_id = :memberId and l.returned_on is null
                        order by l.due_on""")
                .param("memberId", memberId)
                .query((row, n) -> {
                    LocalDate dueOn = row.getObject("due_on", LocalDate.class);
                    long daysLeft = ChronoUnit.DAYS.between(today, dueOn);
                    return new LoanLine(row.getString("title"), row.getString("author"), dueOn,
                            daysLeft, LateFee.forDaysLate(-daysLeft).toString());
                })
                .list();
    }
}
```

One SQL statement with a join, and the page is done. In the hexagon,
the same screen needed a driving port, a service, a driven port, and an
adapter, or a detour through domain objects that the screen does not
need.

But look at the fee. The page shows "fee so far", which is rule L7:
€0.50 a day, at most €10.00. The first version of this slice computed it
inline, with `50 * daysLate` and a `Math.min`. That was a copy of a rule
that lives in `Loan.end`. Copies of business rules drift apart — this is
exactly the duplication vertical slices must watch for. So when the
second slice needed the rule, it was extracted into the domain, where
both can use it:

```java
package com.example.library.domain;

public final class LateFee {
    private LateFee() {
    }

    /** Rule L7: €0.50 a day, at most €10.00. No fee when not late. */
    public static Money forDaysLate(long daysLate) {
        return Loan.FEE_PER_DAY.times(Math.max(0, daysLate)).atMost(Loan.MAX_FEE);
    }
}
```

`Loan.end` can now call `LateFee.forDaysLate` too, so there is one copy
of the rule.

!!! tip "Duplicated code or duplicated knowledge?"
    Two slices that both run `select title from books where id = ?`
    share code, not knowledge; if one changes, the other need not. Leave
    that duplication alone. Two slices that both compute late fees
    share *knowledge*: a business rule. When it changes, both must
    change. Extract that at once, into the domain.

### A simple slice: add a book

Adding a book to the catalogue has no rules beyond "title and author
are required". The slice is a transaction script, and there is nothing
wrong with that:

```java
package com.example.library.features.addbook;

import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.UUID;

@RestController
class AddBook {
    record Command(String title, String author) {}

    record Result(String bookId) {}

    private final JdbcClient db;

    AddBook(JdbcClient db) {
        this.db = db;
    }

    @PostMapping("/books")
    @ResponseStatus(HttpStatus.CREATED)
    Result add(@RequestBody Command command) {
        if (command.title() == null || command.title().isBlank()
                || command.author() == null || command.author().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Title and author are required");
        }
        String id = UUID.randomUUID().toString();
        db.sql("insert into books (id, title, author, on_loan) values (:id, :title, :author, false)")
                .param("id", id)
                .param("title", command.title())
                .param("author", command.author())
                .update();
        return new Result(id);
    }
}
```

In a hexagonal or clean library, adding a book would need the same
pattern as borrowing one: a port, a service, a repository method, an
adapter. Here it needs one class, because that is all it needs.

### Shared code

What remains shared is small, and none of it is specific to any one
feature:

```java
package com.example.library.shared;

import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

@Component
public class Mailer {
    private final JavaMailSender mailSender;

    public Mailer(JavaMailSender mailSender) {
        this.mailSender = mailSender;
    }

    public void send(String to, String subject, String text) {
        var message = new SimpleMailMessage();
        message.setFrom("loans@brookmere-library.example");
        message.setTo(to);
        message.setSubject(subject);
        message.setText(text);
        mailSender.send(message);
    }
}
```

```java
package com.example.library.shared;

public class NotFound extends RuntimeException {
    public NotFound(String what) {
        super(what + " does not exist");
    }
}
```

```java
package com.example.library.shared;

import com.example.library.domain.LendingRefused;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
public class ErrorHandler {

    @ExceptionHandler(NotFound.class)
    ProblemDetail notFound(NotFound e) {
        return ProblemDetail.forStatusAndDetail(HttpStatus.NOT_FOUND, e.getMessage());
    }

    @ExceptionHandler(LendingRefused.class)
    ProblemDetail refused(LendingRefused e) {
        var problem = ProblemDetail.forStatusAndDetail(HttpStatus.CONFLICT, "Lending refused");
        problem.setProperty("reason", e.reason().name());
        return problem;
    }
}
```

Shared code is the part of a vertical slice architecture that needs the
most attention. It tends to grow: a helper here, a base class there,
until `shared` is a layer again, and every slice depends on it. Keep it
for what is truly common — infrastructure wrappers, error handling, and
the domain model — and let each slice own everything else.

### Cross-cutting concerns

Logging, authorization, validation, and transactions apply to many
slices. Layered architectures put them in a layer; vertical slices need
another way. In .NET, Bogard's MediatR library sends every request
through a *pipeline* of behaviours that each slice passes through. In
Java there is no single standard, but the usual tools work well:

| Concern | Typical solution in Java |
| --- | --- |
| Transactions | `@Transactional` on each handler method |
| Validation | Bean Validation annotations (`@NotBlank`) on the command records, checked by Spring with `@Valid` |
| Authorization | Spring Security rules on the endpoints, or a check at the start of the handler |
| Logging and metrics | A servlet filter or Spring's observation support, once for all endpoints |
| A uniform pipeline | A small `Handler<C, R>` interface of your own and decorators around it |

### Checking that slices stay apart

The one structural rule — slices do not depend on each other — is easy
to check:

```java
package com.example.library;

import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static com.tngtech.archunit.library.dependencies.SlicesRuleDefinition.slices;

@AnalyzeClasses(packages = "com.example.library")
class SliceTest {

    @ArchTest
    static final ArchRule featuresAreIndependent =
            slices().matching("com.example.library.features.(*)..")
                    .should().notDependOnEachOther();

    @ArchTest
    static final ArchRule domainKnowsNoFeature =
            noClasses().that().resideInAPackage("..domain..")
                    .should().dependOnClassesThat()
                    .resideInAnyPackage("..features..", "..shared..", "org.springframework..");
}
```

The second rule keeps the shared domain model as clean as in the
hexagon, even though the slices around it use SQL directly.

## Testing

Testing follows the shape of the slices. The domain model is tested as
before, with plain JUnit. The slices themselves contain SQL, so their
most useful tests run against a real database: send a command to the
handler, or a request to the endpoint, and check the result and the
stored data. Testcontainers, a library that starts a PostgreSQL in a
container for the duration of the tests, makes this practical:

```java
@SpringBootTest
class BorrowBookTest {
    @Autowired BorrowBook.Handler handler;
    @Autowired JdbcClient db;

    @Test
    void lendsTheBook() {
        // the database comes from Testcontainers; test data is inserted with db.sql(…)
        var result = handler.handle(new BorrowBook.Command("M-17", "B-204"));
        assertThat(result.title()).isEqualTo("The Left Hand of Darkness");
        assertThat(db.sql("select on_loan from books where id = 'B-204'")
                .query(Boolean.class).single()).isTrue();
    }
}
```

These tests take seconds, not milliseconds. In return, they test the
slice as it really runs — SQL, mapping, and transaction included — and
they do not break when the inside of a slice is refactored. Bogard
argues that this is the right trade for most features. For slices with
complex rules, the rules themselves still get fast unit tests in the
domain model.

## Combining slices with other architectures

Vertical slices answer the *grouping* question of Chapter 01 — by
feature — and leave the *dependency* question open inside each slice.
That makes them easy to combine:

| Combination | How it looks |
| --- | --- |
| Slices with a shared domain model (this chapter) | Slices load and store data themselves; rules live in the domain |
| Slices inside a hexagon | Each slice is a use case with its own ports; adapters are grouped by slice |
| Slices with CQRS | Command slices use the domain model; query slices read straight from the database or a read model (Chapter 10) |
| Slices inside modules | A modular monolith whose modules are organized as slices inside (Chapter 11) |

## The five change requests

| Request | What changes in the sliced library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | The member type and limit in the domain model; the `members` query in the borrow slice (and in any other slice that loads members for rules) | The rule has one place; the SQL that loads the new field may be in several slices |
| **CR2** Self-service machine | A kiosk entry point calls `BorrowBook.Handler` | Easy, because the handler is public; the kiosk needs Spring or a way to create the handler |
| **CR3** Text messages instead of email | Change `Mailer` into a `Messenger` that chooses email or SMS, or add an SMS sender and change the slices that notify | Every slice that notifies is touched, unless the shared code already hides the channel |
| **CR4** Reservations | New slices: *reserve a book*, *cancel a reservation*; the borrow, renew, and return slices check reservations; reservation rules in the domain | New features are new folders; existing slices that must respect reservations change |
| **CR5** Fast "my loans" screen | One query slice with one SQL join, shown above | The easiest of all architectures so far |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| A feature lives in one place: easy to find, change, and delete | Duplication between slices; knowledge can be copied without anyone noticing |
| No forced abstractions; simple features stay simple | Consistency depends on the team: each slice may solve similar problems differently |
| Fits how work arrives: one feature, one pull request, few conflicts | Technical changes, such as a new database, touch every slice |
| Read-only features are trivial | Shared code tends to grow back into a layer |
| Pairs naturally with CQRS and with modules | Unit-testing slices that contain SQL is hard; tests are slower |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| Slices calling slices | `ReturnBook.Handler` calls `BorrowBook.Handler` | Extract the shared logic into the domain, or let the endpoint call both |
| A `shared` package that grows into a layer | `shared/BaseService`, `shared/GenericRepository`, `shared/Utils` | Keep shared code small and specific; prefer duplication of code over premature abstraction |
| No domain model at all | Every slice re-implements rules L1–L7 in SQL and `if`s | Use transaction scripts for simple slices, and a shared domain model for rules |
| Copied rules | The fee formula in three query slices | Extract business rules on the second copy |
| Giant slices | One slice handling every loan-related request | One slice per request; group related slices in a folder |

## When to use it

Use vertical slices when:

- the application has **many features of varying complexity** — some
  plain data entry, some with real rules;
- work arrives **feature by feature**, and teams want each change in one
  place;
- the team has the **discipline to refactor**: to notice duplicated
  knowledge and extract it;
- reading data is a large part of the application, and forcing reads
  through a domain model would be wasteful.

Be cautious when:

- the business rules are complex and interwoven across all features —
  then a strong shared domain, inside a hexagon or onion, carries the
  real weight, and slices only organize the use cases around it;
- infrastructure is expected to change often, because every slice holds
  its own data access;
- the team is large and inexperienced, and needs the guidance of a fixed
  structure for every use case.

## Summary

- Vertical slice architecture groups code by feature: one slice per
  request, from endpoint to database.
- Coupling is minimized between slices and maximized within each one.
  ArchUnit checks that slices do not depend on each other.
- Each slice chooses its own internal design: a transaction script for
  simple slices, a domain model for slices with rules, a direct query for
  reads.
- Shared code should be small. Duplicated code may stay; duplicated
  business knowledge must be extracted.
- Slices are tested mostly against a real database; rules in the domain
  model keep their fast unit tests.
- The approach combines well with CQRS and with modular monoliths, the
  subjects of the next two chapters.
