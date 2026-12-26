# 06 — Hexagonal architecture

!!! abstract "In short"
    - Hexagonal architecture, also called *ports and adapters*, divides an
      application into an **inside** — the domain model and the use cases
      — and an **outside** — everything technical: web, database, email,
      clock.
    - The inside talks to the outside only through **ports**: interfaces
      that the inside owns and designs for its own needs. **Adapters**
      on the outside implement or call those ports, translating between a
      technology and the application.
    - There are two sides. On the *driving* side, adapters such as a web
      controller call the application. On the *driven* side, the
      application calls adapters such as a database repository. On both
      sides, the source-code dependencies point inward.
    - The result: the use cases run, unchanged, behind a web API, a
      command-line program, or a test, against a real database or an
      in-memory fake.

The layered library of Chapter 04 rested on its database: the business
layer depended on the data-access layer. The ECB library of Chapter 05
organized code around use cases, but let its controls depend on JPA and
on a concrete mail class. Both left the same question open: how do you
keep the use cases free of every technology, *including* the ones they
call?

Hexagonal architecture answers it with one idea, applied on every side
of the application: dependency inversion (Chapter 02). This chapter
builds the library that way, and shows what you gain and what it costs.

## Where it comes from

Alistair Cockburn described the architecture in an article in 2005,
after using and refining the idea for about ten years. He stated its
intent in one sentence:

> Allow an application to equally be driven by users, programs,
> automated test or batch scripts, and to be developed and tested in
> isolation from its eventual run-time devices and databases.

Cockburn was reacting to two problems he saw again and again. Business
logic leaked into the user interface, so it could not be tested or
reused without it. And business logic depended on the database, so it
could not be run without it. He noticed that both problems have the same
shape — the application is tangled with something outside it — and that
the layered picture, with the user interface on top and the database at
the bottom, hides this symmetry.

So he drew the application differently: as a shape with an inside and an
outside, where the user interface and the database are both just *things
outside*. He chose a hexagon, not because six matters, but to leave room
on the drawing for several ports, and to break with the habit of
drawing layers. Cockburn himself prefers the name *Ports and Adapters*,
which describes the idea better. In 2024 he and Juan Manuel Garrido de
Paz published *Hexagonal Architecture Explained*, a short book on the
pattern.

## The idea

```mermaid
flowchart LR
    subgraph OUT1["Driving side"]
        WEB[Web adapter<br/>LoanController]
        CLI[Kiosk adapter<br/>KioskCommand]
        TEST[Test]
    end
    subgraph APP["Application (the inside)"]
        IN([Port: BorrowBook])
        UC[BorrowBookService<br/>+ domain model]
        OUTP([Ports: MemberRepository,<br/>BookRepository, LoanRepository,<br/>Notifier])
        IN --> UC --> OUTP
    end
    subgraph OUT2["Driven side"]
        JDBC[JDBC adapters]
        MAIL[Email adapter]
        FAKE[In-memory fakes]
    end
    WEB --> IN
    CLI --> IN
    TEST --> IN
    OUTP -. implemented by .-> JDBC
    OUTP -. implemented by .-> MAIL
    OUTP -. implemented by .-> FAKE
```

Read the diagram from left to right, the way a request travels: a
driving adapter calls the `BorrowBook` port, the use case does its work,
and it uses the driven ports, which adapters on the right implement. In
the source code, those driven adapters depend on the ports, not the
other way round — the section on the two sides below explains why.

Four terms carry the whole architecture:

| Term | Meaning | In the library |
| --- | --- | --- |
| **Application** (the inside, the hexagon) | The domain model and the use cases. It knows nothing about any technology | `Loan`, `LendingPolicy`, `BorrowBookService` |
| **Port** | An interface at the edge of the application, owned and designed by the application | `BorrowBook`, `LoanRepository`, `Notifier` |
| **Adapter** | Code outside the application that connects one technology to one port | `LoanController` (HTTP), `JdbcLoanRepository` (SQL), `EmailNotifier` (SMTP) |
| **Actor** | The person or system on the far side of an adapter | A member's browser, the database server, the mail server |

### Two sides: driving and driven

Ports and adapters come in two kinds, depending on who starts the
conversation:

| | Driving side (also: primary, left) | Driven side (also: secondary, right) |
| --- | --- | --- |
| Who starts | The actor calls the application | The application calls the actor |
| The port is… | An interface the application *offers* — a use case | An interface the application *needs* — a repository, a notifier |
| Who implements the port | The application | The adapter |
| Who calls through the port | The adapter | The application |
| Examples | Web controller, command-line program, message listener, test | Database repository, email sender, other services, the clock |

On the driving side, the adapter depends on the port because it *calls*
it. On the driven side, the adapter depends on the port because it
*implements* it. Either way, the arrow from adapter to application points
inward. That is the whole trick, and the reason the two sides need
different names: the runtime calls go in opposite directions, but the
dependencies point the same way.

!!! note "Is the database really like the user interface?"
    Cockburn's insight is that, for the application, both are
    replaceable things outside. That does not mean they are equally
    *likely* to be replaced — databases rarely are. The value is in what
    the symmetry allows: running every use case with an in-memory fake,
    in milliseconds, and keeping SQL out of the rules.

## The library, built as a hexagon

```text
com.example.library
├── domain/                        the domain model of Chapter 03, unchanged
│   ├── Member.java, Book.java, Loan.java
│   ├── LendingPolicy.java, LendingRefused.java
│   └── MemberId.java, BookId.java, LoanId.java, Money.java
├── application/                   the use cases
│   ├── BorrowBookService.java
│   └── port/
│       ├── in/                    driving ports
│       │   ├── BorrowBook.java
│       │   └── NotFound.java
│       └── out/                   driven ports
│           ├── MemberRepository.java
│           ├── BookRepository.java
│           ├── LoanRepository.java
│           └── Notifier.java
├── adapter/
│   ├── in/
│   │   ├── web/                   LoanController, ErrorHandler
│   │   └── kiosk/                 KioskCommand
│   └── out/
│       ├── persistence/           JdbcMemberRepository, JdbcBookRepository, JdbcLoanRepository
│       └── mail/                  EmailNotifier
├── config/                        LibraryConfiguration, TransactionalBorrowBook
└── LibraryApplication.java
```

The `domain` and `application` packages together are the inside. They
import nothing from `adapter`, `config`, Spring, JDBC, or mail. The
domain model is exactly the one from Chapter 03.

### The driving port

A driving port describes one thing the application can do, in the
language of the application. `BorrowBook` takes a command — the input of
the use case — and returns a receipt. Both are records nested in the
interface, so the port is one small file that tells a reader everything
about the use case's inputs and outputs:

```java
package com.example.library.application.port.in;

import com.example.library.domain.BookId;
import com.example.library.domain.LoanId;
import com.example.library.domain.MemberId;

import java.time.LocalDate;

public interface BorrowBook {

    LoanReceipt borrow(Command command);

    record Command(MemberId memberId, BookId bookId) {}

    record LoanReceipt(LoanId loanId, String title, LocalDate dueOn) {}
}
```

The application also tells its callers when something they asked for
does not exist:

```java
package com.example.library.application.port.in;

public final class NotFound extends RuntimeException {
    public NotFound(String what, String id) {
        super(what + " " + id + " does not exist");
    }
}
```

### The driven ports

The driven ports describe what the application needs from the outside,
again in its own language. A *repository* is an object that behaves
like a collection of entities: you can find entities in it and put them
back. The application does not say how they are stored.

```java
package com.example.library.application.port.out;

import com.example.library.domain.Member;
import com.example.library.domain.MemberId;

import java.util.Optional;

public interface MemberRepository {
    Optional<Member> findById(MemberId id);
    void save(Member member);
}
```

```java
package com.example.library.application.port.out;

import com.example.library.domain.Book;
import com.example.library.domain.BookId;

import java.util.Optional;

public interface BookRepository {
    Optional<Book> findById(BookId id);
    void save(Book book);
}
```

```java
package com.example.library.application.port.out;

import com.example.library.domain.Loan;
import com.example.library.domain.MemberId;

import java.util.List;

public interface LoanRepository {
    List<Loan> findActiveByMember(MemberId memberId);
    void save(Loan loan);
}
```

The notifier is named after what the application wants to achieve — tell
the member that the loan is confirmed — not after a technology. There is
no `sendEmail` here, and no subject line:

```java
package com.example.library.application.port.out;

import com.example.library.domain.Book;
import com.example.library.domain.Loan;
import com.example.library.domain.Member;

public interface Notifier {
    void loanConfirmed(Member member, Book book, Loan loan);
}
```

Compare these four interfaces with the layered version's
`JpaRepository`, which brings dozens of methods the application never
asked for. A port has exactly the methods the application uses, so a
fake for a test is a few lines long.

### The use case

The service implements the driving port and uses the driven ports. It
reads like the use case text of Chapter 03: find the member and the book,
check the rules, record the loan, mark the book, confirm.

```java
package com.example.library.application;

import com.example.library.application.port.in.BorrowBook;
import com.example.library.application.port.in.NotFound;
import com.example.library.application.port.out.BookRepository;
import com.example.library.application.port.out.LoanRepository;
import com.example.library.application.port.out.MemberRepository;
import com.example.library.application.port.out.Notifier;
import com.example.library.domain.*;

import java.time.Clock;
import java.time.LocalDate;
import java.util.List;

public final class BorrowBookService implements BorrowBook {
    private final MemberRepository members;
    private final BookRepository books;
    private final LoanRepository loans;
    private final Notifier notifier;
    private final Clock clock;
    private final LendingPolicy policy = new LendingPolicy();

    public BorrowBookService(MemberRepository members, BookRepository books,
                             LoanRepository loans, Notifier notifier, Clock clock) {
        this.members = members;
        this.books = books;
        this.loans = loans;
        this.notifier = notifier;
        this.clock = clock;
    }

    @Override
    public LoanReceipt borrow(Command command) {
        LocalDate today = LocalDate.now(clock);
        Member member = members.findById(command.memberId())
                .orElseThrow(() -> new NotFound("Member", command.memberId().value()));
        Book book = books.findById(command.bookId())
                .orElseThrow(() -> new NotFound("Book", command.bookId().value()));
        List<Loan> activeLoans = loans.findActiveByMember(member.id());

        policy.checkCanBorrow(member, book, activeLoans, today);

        Loan loan = Loan.start(book.id(), member.id(), today);
        book.lend();
        books.save(book);
        loans.save(loan);
        notifier.loanConfirmed(member, book, loan);

        return new LoanReceipt(loan.id(), book.title(), loan.dueOn());
    }
}
```

The imports are the proof: the ports, the domain, and `java.time` and
`java.util`. There is no annotation. The class is `final`, has no
setters, and is created with `new` in the configuration — which is also
how a test creates it.

`java.time.Clock` is not a port of the application, strictly speaking.
It is an interface from the JDK, stable for many years, and it serves
the purpose of a driven port for time perfectly well. Defining a
`TodayProvider` port of your own would add a type without adding
freedom.

### Driving adapters

The web adapter translates HTTP into the command and the receipt into
JSON. It is the only place that knows about URLs, status codes, and JSON
field names:

```java
package com.example.library.adapter.in.web;

import com.example.library.application.port.in.BorrowBook;
import com.example.library.domain.BookId;
import com.example.library.domain.MemberId;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;

@RestController
public class LoanController {
    private final BorrowBook borrowBook;

    public LoanController(BorrowBook borrowBook) {
        this.borrowBook = borrowBook;
    }

    record BorrowRequest(String memberId, String bookId) {}

    record LoanResponse(String loanId, String title, LocalDate dueOn) {}

    @PostMapping("/loans")
    @ResponseStatus(HttpStatus.CREATED)
    LoanResponse borrow(@RequestBody BorrowRequest request) {
        var receipt = borrowBook.borrow(new BorrowBook.Command(
                new MemberId(request.memberId()), new BookId(request.bookId())));
        return new LoanResponse(receipt.loanId().value(), receipt.title(), receipt.dueOn());
    }
}
```

The JSON shapes `BorrowRequest` and `LoanResponse` belong to the
adapter. They are the web API's contract with its clients, and they can
change — a field renamed, a version added — without the application
noticing.

The error handler translates the application's exceptions into HTTP:

```java
package com.example.library.adapter.in.web;

import com.example.library.application.port.in.NotFound;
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

The self-service kiosk is a second driving adapter. It calls the same
port, and chooses its own words for each refusal:

```java
package com.example.library.adapter.in.kiosk;

import com.example.library.application.port.in.BorrowBook;
import com.example.library.application.port.in.NotFound;
import com.example.library.domain.BookId;
import com.example.library.domain.LendingRefused;
import com.example.library.domain.MemberId;

public class KioskCommand {
    private final BorrowBook borrowBook;

    public KioskCommand(BorrowBook borrowBook) {
        this.borrowBook = borrowBook;
    }

    public String borrow(String memberCard, String bookBarcode) {
        try {
            var receipt = borrowBook.borrow(new BorrowBook.Command(
                    new MemberId(memberCard), new BookId(bookBarcode)));
            return "Enjoy " + receipt.title() + "! Please return it by " + receipt.dueOn() + ".";
        } catch (NotFound e) {
            return "Sorry, we could not read your card or the book. Please ask at the desk.";
        } catch (LendingRefused e) {
            return switch (e.reason()) {
                case BOOK_NOT_AVAILABLE -> "This book is already on loan.";
                case TOO_MANY_LOANS -> "You already have five books. Please return one first.";
                case HAS_OVERDUE_LOANS -> "Please return your overdue books first.";
                case UNPAID_FEES -> "Please pay your fees at the desk first.";
                case LOAN_OVERDUE, RENEWAL_LIMIT_REACHED -> "Please ask at the desk.";
            };
        }
    }
}
```

That is change request CR2, answered before it was asked: the kiosk
needed no change in the application at all.

### Driven adapters

The persistence adapters implement the repository ports with SQL. Each
one translates between table rows and domain objects, and is the only
code that knows the table and column names. `JdbcClient` is the same
Spring class as in Chapter 03; `.query(this::toLoan)` turns each row
into a `Loan` with the method at the bottom.

```java
package com.example.library.adapter.out.persistence;

import com.example.library.application.port.out.LoanRepository;
import com.example.library.domain.BookId;
import com.example.library.domain.Loan;
import com.example.library.domain.LoanId;
import com.example.library.domain.MemberId;
import org.springframework.jdbc.core.simple.JdbcClient;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.List;

public class JdbcLoanRepository implements LoanRepository {
    private final JdbcClient db;

    public JdbcLoanRepository(JdbcClient db) {
        this.db = db;
    }

    @Override
    public List<Loan> findActiveByMember(MemberId memberId) {
        return db.sql("""
                        select id, book_id, member_id, borrowed_on, due_on, renewals, returned_on
                        from loans
                        where member_id = :memberId and returned_on is null""")
                .param("memberId", memberId.value())
                .query(this::toLoan)
                .list();
    }

    @Override
    public void save(Loan loan) {
        db.sql("""
                        insert into loans (id, book_id, member_id, borrowed_on, due_on, renewals, returned_on)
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

    private Loan toLoan(ResultSet row, int rowNumber) throws SQLException {
        return new Loan(
                new LoanId(row.getString("id")),
                new BookId(row.getString("book_id")),
                new MemberId(row.getString("member_id")),
                row.getObject("borrowed_on", LocalDate.class),
                row.getObject("due_on", LocalDate.class),
                row.getInt("renewals"),
                row.getObject("returned_on", LocalDate.class));
    }
}
```

The `insert … on conflict … do update` statement is PostgreSQL's way of
saying "insert, or update if the row exists". The other two
repositories follow the same pattern:

```java
package com.example.library.adapter.out.persistence;

import com.example.library.application.port.out.BookRepository;
import com.example.library.domain.Book;
import com.example.library.domain.BookId;
import org.springframework.jdbc.core.simple.JdbcClient;

import java.util.Optional;

public class JdbcBookRepository implements BookRepository {
    private final JdbcClient db;

    public JdbcBookRepository(JdbcClient db) {
        this.db = db;
    }

    @Override
    public Optional<Book> findById(BookId id) {
        return db.sql("select id, title, on_loan from books where id = :id")
                .param("id", id.value())
                .query((row, n) -> new Book(new BookId(row.getString("id")),
                        row.getString("title"), row.getBoolean("on_loan")))
                .optional();
    }

    @Override
    public void save(Book book) {
        db.sql("update books set on_loan = :onLoan where id = :id")
                .param("onLoan", book.isOnLoan())
                .param("id", book.id().value())
                .update();
    }
}
```

```java
package com.example.library.adapter.out.persistence;

import com.example.library.application.port.out.MemberRepository;
import com.example.library.domain.Member;
import com.example.library.domain.MemberId;
import com.example.library.domain.Money;
import org.springframework.jdbc.core.simple.JdbcClient;

import java.util.Optional;

public class JdbcMemberRepository implements MemberRepository {
    private final JdbcClient db;

    public JdbcMemberRepository(JdbcClient db) {
        this.db = db;
    }

    @Override
    public Optional<Member> findById(MemberId id) {
        return db.sql("select id, name, email, unpaid_fees_cents from members where id = :id")
                .param("id", id.value())
                .query((row, n) -> new Member(new MemberId(row.getString("id")),
                        row.getString("name"), row.getString("email"),
                        Money.cents(row.getLong("unpaid_fees_cents"))))
                .optional();
    }

    @Override
    public void save(Member member) {
        db.sql("update members set unpaid_fees_cents = :fees where id = :id")
                .param("fees", member.unpaidFees().cents())
                .param("id", member.id().value())
                .update();
    }
}
```

The email adapter implements `Notifier`. It decides everything the
application left open: that the message is an email, its sender, its
subject and wording. Extension 6a of the use case says a failed email
must not cancel the loan, so the adapter logs the failure instead of
throwing:

```java
package com.example.library.adapter.out.mail;

import com.example.library.application.port.out.Notifier;
import com.example.library.domain.Book;
import com.example.library.domain.Loan;
import com.example.library.domain.Member;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.mail.MailException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;

public class EmailNotifier implements Notifier {
    private static final Logger log = LoggerFactory.getLogger(EmailNotifier.class);
    private final JavaMailSender mailSender;

    public EmailNotifier(JavaMailSender mailSender) {
        this.mailSender = mailSender;
    }

    @Override
    public void loanConfirmed(Member member, Book book, Loan loan) {
        var message = new SimpleMailMessage();
        message.setFrom("loans@brookmere-library.example");
        message.setTo(member.email());
        message.setSubject("You borrowed " + book.title());
        message.setText("Dear " + member.name() + ",\n\nplease return \"" + book.title()
                + "\" by " + loan.dueOn() + ".\n\nBrookmere Library");
        try {
            mailSender.send(message);
        } catch (MailException e) {
            log.warn("Could not send loan confirmation for loan {}", loan.id().value(), e);
        }
    }
}
```

### The composition root

Somewhere, the inside and the adapters must be connected. Cockburn calls
this part the *configurator*; Chapter 02 called it the composition root.
Here it is a Spring configuration class. It is the only class that
knows both the use case and the concrete adapters:

```java
package com.example.library.config;

import com.example.library.adapter.out.mail.EmailNotifier;
import com.example.library.adapter.out.persistence.JdbcBookRepository;
import com.example.library.adapter.out.persistence.JdbcLoanRepository;
import com.example.library.adapter.out.persistence.JdbcMemberRepository;
import com.example.library.application.BorrowBookService;
import com.example.library.application.port.in.BorrowBook;
import com.example.library.application.port.out.BookRepository;
import com.example.library.application.port.out.LoanRepository;
import com.example.library.application.port.out.MemberRepository;
import com.example.library.application.port.out.Notifier;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Clock;

@Configuration
public class LibraryConfiguration {

    @Bean
    Clock clock() {
        return Clock.systemDefaultZone();
    }

    @Bean
    MemberRepository memberRepository(JdbcClient db) {
        return new JdbcMemberRepository(db);
    }

    @Bean
    BookRepository bookRepository(JdbcClient db) {
        return new JdbcBookRepository(db);
    }

    @Bean
    LoanRepository loanRepository(JdbcClient db) {
        return new JdbcLoanRepository(db);
    }

    @Bean
    Notifier notifier(JavaMailSender mailSender) {
        return new EmailNotifier(mailSender);
    }

    @Bean
    BorrowBook borrowBook(MemberRepository members, BookRepository books, LoanRepository loans,
                          Notifier notifier, Clock clock, PlatformTransactionManager transactions) {
        var service = new BorrowBookService(members, books, loans, notifier, clock);
        return new TransactionalBorrowBook(service, new TransactionTemplate(transactions));
    }
}
```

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

`@SpringBootApplication` makes Spring scan the packages below
`com.example.library`. It finds the `@RestController`, the
`@RestControllerAdvice`, and the `@Configuration`, and from them builds
every object. The classes of the inside carry no annotations, so Spring
only knows about them through the `@Bean` methods.

### Transactions

In the layered library, `@Transactional` on the service made each
`borrow` call one database transaction. Here the service must not know
Spring. One clean solution is a *decorator*: a class that implements the
same port, wraps the real service, and runs each call inside a
transaction. It lives in `config`, next to the wiring:

```java
package com.example.library.config;

import com.example.library.application.port.in.BorrowBook;
import org.springframework.transaction.support.TransactionTemplate;

final class TransactionalBorrowBook implements BorrowBook {
    private final BorrowBook delegate;
    private final TransactionTemplate transaction;

    TransactionalBorrowBook(BorrowBook delegate, TransactionTemplate transaction) {
        this.delegate = delegate;
        this.transaction = transaction;
    }

    @Override
    public LoanReceipt borrow(Command command) {
        return transaction.execute(status -> delegate.borrow(command));
    }
}
```

`TransactionTemplate.execute` starts a transaction, runs the code it is
given, and commits — or rolls back if the code throws. Callers of the
`BorrowBook` port cannot tell the difference.

| Way to handle transactions | Where the framework appears | Trade-off |
| --- | --- | --- |
| Decorator around each use case (as above) | Only in `config` | One small class per port, or one generic decorator |
| `@Transactional` on the service | In the application | Simplest; the application now imports Spring |
| A `TransactionRunner` port of your own | In an adapter that implements it | The use case decides explicitly what runs in a transaction |
| In the driving adapter | In every adapter | Each new adapter must remember it; easy to forget |

Many teams choose the second option on purpose and accept one framework
annotation in the application. That is a legitimate trade-off, as long
as it is a decision rather than an accident. Chapter 13 comes back to
this kind of pragmatism.

### One request through the hexagon

```mermaid
sequenceDiagram
    participant C as Client
    participant W as LoanController<br/>(driving adapter)
    participant T as TransactionalBorrowBook<br/>(config)
    participant S as BorrowBookService<br/>(application)
    participant D as Domain model
    participant R as Jdbc…Repository<br/>(driven adapters)
    participant N as EmailNotifier<br/>(driven adapter)
    C->>W: POST /loans (JSON)
    W->>T: borrow(Command)
    T->>S: borrow(Command), in a transaction
    S->>R: findById, findActiveByMember
    S->>D: policy.checkCanBorrow, Loan.start, book.lend
    S->>R: save(book), save(loan)
    S->>N: loanConfirmed(member, book, loan)
    S-->>T: LoanReceipt
    T-->>W: LoanReceipt (committed)
    W-->>C: 201 Created (JSON)
```

## Testing

The inside depends only on its ports, so a test can drive it through
`BorrowBook` and supply fakes for every driven port. Because the ports
are small, one test class can fake all of them at once:

```java
package com.example.library.application;

import com.example.library.application.port.out.BookRepository;
import com.example.library.application.port.out.LoanRepository;
import com.example.library.application.port.out.MemberRepository;
import com.example.library.application.port.out.Notifier;
import com.example.library.domain.*;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

public class InMemoryLibrary implements MemberRepository, BookRepository, LoanRepository, Notifier {
    final Map<MemberId, Member> members = new HashMap<>();
    final Map<BookId, Book> books = new HashMap<>();
    final Map<LoanId, Loan> loans = new HashMap<>();
    final List<String> confirmations = new ArrayList<>();

    @Override public Optional<Member> findById(MemberId id) { return Optional.ofNullable(members.get(id)); }
    @Override public void save(Member member) { members.put(member.id(), member); }
    @Override public Optional<Book> findById(BookId id) { return Optional.ofNullable(books.get(id)); }
    @Override public void save(Book book) { books.put(book.id(), book); }
    @Override public void save(Loan loan) { loans.put(loan.id(), loan); }

    @Override
    public List<Loan> findActiveByMember(MemberId memberId) {
        return loans.values().stream()
                .filter(loan -> loan.memberId().equals(memberId) && loan.isActive())
                .toList();
    }

    @Override
    public void loanConfirmed(Member member, Book book, Loan loan) {
        confirmations.add(member.email() + ": " + book.title() + " due " + loan.dueOn());
    }
}
```

The tests then read like the use case, and they test behaviour, not
implementation: they never mention which repository methods the service
calls.

```java
package com.example.library.application;

import com.example.library.application.port.in.BorrowBook;
import com.example.library.domain.*;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class BorrowBookServiceTest {
    InMemoryLibrary library = new InMemoryLibrary();
    Clock clock = Clock.fixed(Instant.parse("2027-03-01T10:00:00Z"), ZoneOffset.UTC);
    BorrowBook borrowBook = new BorrowBookService(library, library, library, library, clock);

    MemberId robin = new MemberId("M-17");
    BookId leftHand = new BookId("B-204");

    {
        library.save(new Member(robin, "Robin Lee", "robin@example.org", Money.ZERO));
        library.save(new Book(leftHand, "The Left Hand of Darkness", false));
    }

    @Test
    void lendsTheBookForTwentyOneDaysAndConfirms() {
        var receipt = borrowBook.borrow(new BorrowBook.Command(robin, leftHand));

        assertThat(receipt.dueOn()).isEqualTo(LocalDate.of(2027, 3, 22));
        assertThat(library.findById(leftHand).orElseThrow().isOnLoan()).isTrue();
        assertThat(library.confirmations)
                .containsExactly("robin@example.org: The Left Hand of Darkness due 2027-03-22");
    }

    @Test
    void refusesWhileAnotherLoanIsOverdue() {
        library.save(Loan.start(new BookId("B-1"), robin, LocalDate.of(2027, 1, 2)));

        assertThatThrownBy(() -> borrowBook.borrow(new BorrowBook.Command(robin, leftHand)))
                .isInstanceOf(LendingRefused.class)
                .extracting(e -> ((LendingRefused) e).reason())
                .isEqualTo(LendingRefused.Reason.HAS_OVERDUE_LOANS);
        assertThat(library.findById(leftHand).orElseThrow().isOnLoan()).isFalse();
        assertThat(library.confirmations).isEmpty();
    }
}
```

These tests run in milliseconds. They would not change if the service
started counting loans with a different query, or if the database were
replaced.

That leaves the adapters. Each driven adapter gets its own tests against
the real technology — the JDBC repositories against a real PostgreSQL,
often started in a container by the Testcontainers library. A neat
technique is the *contract test*: one abstract test class describes how
every implementation of a port must behave, and each implementation —
the fake and the real one — runs it:

```java
package com.example.library.application;

import com.example.library.application.port.out.LoanRepository;
import com.example.library.domain.BookId;
import com.example.library.domain.Loan;
import com.example.library.domain.MemberId;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;

abstract class LoanRepositoryContract {
    abstract LoanRepository repository();

    @Test
    void findsOnlyTheMembersActiveLoans() {
        var repository = repository();
        var member = new MemberId("M-1");
        var active = Loan.start(new BookId("B-1"), member, LocalDate.of(2027, 3, 1));
        var returned = Loan.start(new BookId("B-2"), member, LocalDate.of(2027, 3, 1));
        returned.end(LocalDate.of(2027, 3, 5));
        var someoneElses = Loan.start(new BookId("B-3"), new MemberId("M-2"), LocalDate.of(2027, 3, 1));
        repository.save(active);
        repository.save(returned);
        repository.save(someoneElses);

        assertThat(repository.findActiveByMember(member))
                .extracting(Loan::id)
                .containsExactly(active.id());
    }
}

class InMemoryLoanRepositoryTest extends LoanRepositoryContract {
    @Override
    LoanRepository repository() {
        return new InMemoryLibrary();
    }
}
```

A `JdbcLoanRepositoryTest extends LoanRepositoryContract` with a real
database proves that the fake and the real adapter behave the same, so
the fast tests of the use case can be trusted.

| Test level | What it covers | Needs | Speed |
| --- | --- | --- | --- |
| Domain | Rules L1–L7 in `Loan`, `LendingPolicy` | Nothing | Milliseconds |
| Use case | `BorrowBookService` through its port | Fakes for the driven ports | Milliseconds |
| Driven adapter | SQL, mapping, email formatting | The real technology (a database in a container, a test mail server) | Seconds |
| Driving adapter | HTTP status codes, JSON shapes | The web framework, a fake use case | Fast to seconds |
| End to end | Everything wired together | The whole application | Seconds to minutes |

## Checking the hexagon

Two rules keep the structure intact: the inside must not depend on any
adapter or framework, and adapters must not depend on each other — the
web adapter has no business calling the JDBC repository.

```java
package com.example.library;

import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static com.tngtech.archunit.library.dependencies.SlicesRuleDefinition.slices;

@AnalyzeClasses(packages = "com.example.library")
class HexagonTest {

    @ArchTest
    static final ArchRule insideKnowsNoTechnology =
            noClasses().that().resideInAnyPackage("..domain..", "..application..")
                    .should().dependOnClassesThat().resideInAnyPackage(
                            "..adapter..", "..config..",
                            "org.springframework..", "jakarta..", "java.sql..");

    @ArchTest
    static final ArchRule adaptersAreIndependent =
            slices().matching("com.example.library.adapter.(*).(*)..")
                    .should().notDependOnEachOther();
}
```

## Designing good ports

The quality of a hexagonal application depends mostly on its ports. A
few guidelines:

| Guideline | Good | Not so good |
| --- | --- | --- |
| Name ports after the application's needs | `Notifier.loanConfirmed(…)` | `EmailSender.send(…)` with recipient, subject, and body — that is an SMTP library's view |
| Use domain types in port signatures | `findActiveByMember(MemberId)` | `findByQuery(String sql)` |
| Keep driven ports small | Only the methods the use cases call | A generic `Repository<T>` with twenty methods |
| One driving port per use case, or per small group | `BorrowBook`, `ReturnBook`, `RenewLoan` | One `LibraryService` with every operation |
| Keep technology types out | `Optional<Member>`, `List<Loan>` | `ResultSet`, `ResponseEntity`, `MimeMessage` |
| Let the port define failures in domain terms | `NotFound`, `LendingRefused` | `SQLException`, `MailSendException` |

!!! warning "Ports that copy an adapter"
    A port designed by looking at a technology carries that technology
    into the application. An `EmailPort` with `send(MimeMessage)` makes
    the application build MIME messages — the opposite of what the
    architecture is for. Design each port from the inside, by asking
    "what does the use case need?", and let the adapter worry about the
    rest.

### Do driving ports need interfaces?

`BorrowBook` is an interface, implemented by `BorrowBookService`. Some
teams skip the interface and let adapters call the service class
directly. Cockburn's pattern allows both: a driving port is the *API* of
the application, and a public class with public methods is an API too.

| | Interface for each driving port | Service class as the port |
| --- | --- | --- |
| Benefit | Adapters can be tested with a fake use case; decorators (transactions, logging) are easy | Fewer files |
| Cost | One more type per use case | Adapters depend on the class; decorating needs a framework |

The library uses interfaces, because the transaction decorator relies on
one. Both choices keep the dependencies pointing inward.

## Mapping between models

The library has three representations of a loan: the JSON
`LoanResponse` in the web adapter, the domain `Loan`, and a row in the
`loans` table. Translating between them is the work of the adapters.
Tom Hombergs, in *Get Your Hands Dirty on Clean Architecture*, names
the common strategies:

| Strategy | What it means | When it fits |
| --- | --- | --- |
| **No mapping** | One class everywhere, for example a JPA entity that is also the domain object and the JSON response | Very simple CRUD; but every layer now depends on the persistence and JSON annotations |
| **Two-way mapping** | Each adapter has its own model and maps to and from the domain (as in this chapter) | The default for hexagonal applications |
| **Full mapping** | Additionally, each use case has its own input and output types | When use cases need very different data; the `Command` and `LoanReceipt` records are a light form of it |
| **One-way mapping** | All models implement a shared interface; only one direction is mapped | Rare in practice |

Mapping costs code. It also buys the freedom to change the API, the
domain, and the schema independently. A JSON field rename does not touch
the domain; a new column does not change the API.

## The five change requests

| Request | What changes in the hexagonal library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | A member type in `Member` (domain); the limit in `LendingPolicy`; the column in `JdbcMemberRepository` | The rule changes in the domain only; the adapter only learns to load the new field |
| **CR2** Self-service machine | A new driving adapter, `KioskCommand`, already shown | No change to the inside |
| **CR3** Text messages instead of email | A new driven adapter, `SmsNotifier`, implementing `Notifier`, plus a `PreferredChannelNotifier` that delegates to email or SMS; one change in the configuration | No change to the inside, because the port is named `Notifier`, not `EmailSender` |
| **CR4** Reservations | A `Reservation` entity and rules in the domain; a `ReservationRepository` port; changes to `BorrowBookService` and the renewal and return use cases; a new method `Notifier.reservedBookAvailable` | The feature belongs inside, and goes there; each technology part is a new adapter |
| **CR5** Fast "my loans" screen | A driving port `ListMyLoans` returning records, and a driven port implemented by one SQL join | Works, but forcing the read through domain objects would be slow — Chapter 10 shows a lighter way |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| The use cases and rules depend on no technology | More types: ports, adapters, mapping code, configuration |
| Fast, stable tests through ports with fakes | Mapping between web, domain, and database models is repetitive |
| New entry points and new technologies are new adapters | The hexagon says nothing about how to structure the inside |
| Driving and driven sides make the direction of trust and of calls visible | Newcomers find the indirection confusing at first: "where is the implementation?" |
| Easy to check with ArchUnit | On simple CRUD applications, the ceremony buys little |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| Technology in a port | `LoanRepository` returning a JPA entity, or a port method taking a `ResponseEntity` | Domain types and plain Java in every port signature |
| Interfaces in the wrong place | `LoanRepository` and `LoanRepositoryImpl` next to each other in the persistence adapter | The port lives in the application; only the implementation lives in the adapter |
| Adapters calling adapters | The web controller calling the JDBC repository directly for a quick list | A driving port for the query, even a thin one |
| Logic in adapters | The web adapter checking unpaid fees before calling the use case | Rules belong inside; the adapter only translates |
| Frameworks leaking in | `@Service`, `@Transactional`, `@Autowired` sprinkled over the application | Wire in a configuration class; decide consciously which annotations, if any, may enter |
| One port per adapter method | A port for every SQL statement | Ports shaped by use-case needs, grouped by entity or purpose |
| Hexagon as a layer cake | Packages named `ports` and `adapters` with a layered architecture still inside | Check the arrows, not the names |

## When to use it

Use hexagonal architecture when:

- the application has **real business rules** worth protecting and
  testing on their own;
- it has, or will have, **several ways in** — a web API, a kiosk, a
  message queue, scheduled jobs — or **several ways out** that may
  change: notification channels, external services, AI models;
- it will **live for years**, so technologies will change around it;
- **fast tests** of the rules matter to the team.

Be cautious when:

- the application is mostly forms over data with few rules — the ports
  and mappings add cost without much benefit;
- the team is unfamiliar with dependency inversion and has no time to
  learn it; a half-understood hexagon, with ports in the wrong places, is
  worse than an honest layered application.

## Summary

- Hexagonal architecture puts the domain model and use cases inside, and
  everything technical outside. Its other name, ports and adapters,
  describes the mechanism.
- Ports are interfaces owned by the inside: driving ports offer use
  cases, driven ports state what the inside needs. Adapters translate
  between one technology and one port.
- On both sides, source-code dependencies point inward, even though
  calls on the driven side go outward.
- A configuration class (the configurator, or composition root) wires
  the inside to its adapters; transactions can be added there with a
  decorator.
- Use cases are tested through their ports with small fakes; adapters
  are tested against the real technology; contract tests keep the two
  in agreement.
- Design ports from the inside, in domain language, with no technology
  types. Check the structure with ArchUnit.
