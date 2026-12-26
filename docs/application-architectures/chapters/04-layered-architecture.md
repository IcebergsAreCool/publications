# 04 — Layered architecture

!!! abstract "In short"
    - A layered architecture stacks the code in horizontal layers by
      technical role — typically presentation, business logic, and data
      access — and lets each layer use only the layers below it.
    - It is the most widely used architecture, easy to learn, and the
      default shape of most framework tutorials. It cleanly separates
      the web code from the rest.
    - Its weakness is the direction of its arrows: everything ultimately
      depends on the data-access layer, so the business rules are built
      on, and shaped by, the database.
    - Layered code tends toward *transaction scripts* — services full of
      `if` statements over data-only objects. That is fine for simple
      rules and painful for complex ones.

Version zero of the lending system (Chapter 03) did everything in one web
controller: HTTP, rules, SQL, and email. The most natural first step out
of that mess is to sort the code by what kind of work it does. Code that
talks HTTP goes in one place. Code that makes business decisions goes in
another. Code that reads and writes the database goes in a third. Each
group only talks to the group directly below it.

That is a layered architecture. It is so common that many developers
think of it not as an architecture but simply as "how applications are
built". This chapter builds the library in layers, shows what that
achieves, and shows where the arrows lead.

## Where it comes from

Layering is one of the oldest ideas in software. In 1968 Edsger Dijkstra
described an operating system, called THE, built as a stack of layers,
each one using only the services of the layer beneath. Network protocols
are layered the same way: your browser speaks HTTP, which runs on TCP,
which runs on IP, and none of them needs to know the details of the
others.

For business applications, the classic description is the *Layers*
pattern in *Pattern-Oriented Software Architecture* by Frank Buschmann
and others (1996), and Martin Fowler's three principal layers in
*Patterns of Enterprise Application Architecture* (2002):

| Fowler's layer | Responsibility | Typical code |
| --- | --- | --- |
| **Presentation** | Show information to the user and interpret their commands | Web controllers, HTML templates, JSON mapping |
| **Domain** (business logic) | The work the application exists to do: calculations, rules, decisions | Services, business objects |
| **Data source** | Communication with databases, messaging systems, other applications | Repositories, SQL, clients for other services |

In the Java world the names vary — *controller, service, repository*;
*web, business, persistence*; *UI, application, data* — but the shape is
the same.

!!! note "Layers and tiers"
    A *layer* is a logical grouping of code. A *tier* is a physical
    place where code runs: the browser, an application server, a database
    server. A "three-tier architecture" is about deployment; a "layered
    architecture" is about code. The two often coincide, which is why the
    words get mixed up, but an application with three layers can run as
    one process on one machine.

## The idea

A layered architecture has two rules:

1. **Every class belongs to exactly one layer**, chosen by its technical
   role.
2. **A layer may only depend on layers below it.** A layer never calls
   upward, and in the strict form, never skips a layer.

```mermaid
flowchart TB
    P["Presentation layer<br/>web controllers, request and response objects"]
    B["Business layer<br/>services: rules and use-case flow"]
    D["Data-access layer<br/>repositories, persistent entities"]
    I["Integration<br/>email, other systems"]
    DB[(Database)]
    MS[Mail server]
    P --> B
    B --> D
    B --> I
    D --> DB
    I --> MS
```

The benefits of the second rule are real. Each layer has a small, clear
job. The presentation layer can be replaced — a second user interface can
use the same business layer. A layer can be understood by reading only it
and the interface of the layer below. And changes in the presentation
layer cannot break the layers beneath it, because nothing below depends
on it.

### Strict and relaxed layering

In a **strict** (also called *closed*) layered architecture, each layer
may use only the layer directly below it. The web controllers may not
touch the repositories; they must go through a service.

In a **relaxed** (or *open*) layered architecture, a layer may use any
layer below it. The controller may call a repository directly when there
is no business logic involved, for example to show a list of books.

| | Strict layering | Relaxed layering |
| --- | --- | --- |
| Rule | Use only the next layer down | Use any layer below |
| Benefit | Each layer hides the one below completely | Less code: no "pass-through" services |
| Cost | Services that only forward calls, for example `bookService.findAll()` that calls `bookRepository.findAll()` | Business rules leak into controllers; lower layers become hard to change |

Most teams start strict and relax under pressure. A common compromise is
to mark individual layers as *open*: for example, a layer of shared
utilities that every layer may use.

## The library, built in layers

The package structure follows the layers. There is one package per
layer, and each contains the classes of all features — loans, books,
members — for that layer.

```text
com.example.library
├── web/                      presentation layer
│   ├── LoanController.java
│   ├── BorrowRequest.java
│   └── ErrorHandler.java
├── service/                  business layer
│   ├── LoanService.java
│   ├── LoanConfirmation.java
│   ├── LendingException.java
│   └── NotFoundException.java
├── persistence/              data-access layer
│   ├── Loan.java             JPA entities
│   ├── Book.java
│   ├── Member.java
│   ├── LoanRepository.java   Spring Data repositories
│   ├── BookRepository.java
│   └── MemberRepository.java
└── integration/              integration with other systems
    └── EmailGateway.java
```

### The data-access layer

At the bottom are the classes that map to database tables. In a typical
Spring application these are *JPA entities*: classes annotated so that
the Java Persistence API (JPA), usually through the Hibernate library,
can load and save them automatically.

```java
package com.example.library.persistence;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.LocalDate;

@Entity
@Table(name = "loans")
public class Loan {
    @Id
    private String id;
    private String memberId;
    private String bookId;
    private LocalDate borrowedOn;
    private LocalDate dueOn;
    private int renewals;
    private LocalDate returnedOn;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getMemberId() { return memberId; }
    public void setMemberId(String memberId) { this.memberId = memberId; }
    public String getBookId() { return bookId; }
    public void setBookId(String bookId) { this.bookId = bookId; }
    public LocalDate getBorrowedOn() { return borrowedOn; }
    public void setBorrowedOn(LocalDate borrowedOn) { this.borrowedOn = borrowedOn; }
    public LocalDate getDueOn() { return dueOn; }
    public void setDueOn(LocalDate dueOn) { this.dueOn = dueOn; }
    public int getRenewals() { return renewals; }
    public void setRenewals(int renewals) { this.renewals = renewals; }
    public LocalDate getReturnedOn() { return returnedOn; }
    public void setReturnedOn(LocalDate returnedOn) { this.returnedOn = returnedOn; }
}
```

| Annotation | Meaning |
| --- | --- |
| `@Entity` | JPA loads and saves objects of this class |
| `@Table(name = "loans")` | They are stored in the table `loans` |
| `@Id` | This field is the primary key |

`Book` and `Member` look the same: fields, getters, and setters, with
`Book` having an `onLoan` flag and `Member` an `unpaidFeesCents` field.

```java
package com.example.library.persistence;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "books")
public class Book {
    @Id
    private String id;
    private String title;
    private String author;
    private boolean onLoan;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getAuthor() { return author; }
    public void setAuthor(String author) { this.author = author; }
    public boolean isOnLoan() { return onLoan; }
    public void setOnLoan(boolean onLoan) { this.onLoan = onLoan; }
}
```

```java
package com.example.library.persistence;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "members")
public class Member {
    @Id
    private String id;
    private String name;
    private String email;
    private long unpaidFeesCents;

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }
    public String getName() { return name; }
    public void setName(String name) { this.name = name; }
    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }
    public long getUnpaidFeesCents() { return unpaidFeesCents; }
    public void setUnpaidFeesCents(long cents) { this.unpaidFeesCents = cents; }
}
```

The repositories are interfaces. Spring Data JPA writes their
implementation at startup: `JpaRepository` brings methods such as
`findById` and `save`, and a method named
`findByMemberIdAndReturnedOnIsNull` is turned into the matching query
from its name alone.

```java
package com.example.library.persistence;

import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface LoanRepository extends JpaRepository<Loan, String> {
    List<Loan> findByMemberIdAndReturnedOnIsNull(String memberId);
}
```

```java
package com.example.library.persistence;

import org.springframework.data.jpa.repository.JpaRepository;

public interface BookRepository extends JpaRepository<Book, String> {}
```

```java
package com.example.library.persistence;

import org.springframework.data.jpa.repository.JpaRepository;

public interface MemberRepository extends JpaRepository<Member, String> {}
```

The email code sits next to the data-access layer, at the bottom. It is a
small class that hides Spring's mail API from the services:

```java
package com.example.library.integration;

import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

@Component
public class EmailGateway {
    private final JavaMailSender mailSender;

    public EmailGateway(JavaMailSender mailSender) {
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

### The business layer

The service holds the use case. It loads entities through the
repositories, checks the rules, changes the entities, and sends the
email. `@Service` tells Spring to create one `LoanService` and pass it the
repositories, the gateway, and a `Clock`. `@Transactional` runs each call
in one database transaction.

```java
package com.example.library.service;

import com.example.library.integration.EmailGateway;
import com.example.library.persistence.Book;
import com.example.library.persistence.BookRepository;
import com.example.library.persistence.Loan;
import com.example.library.persistence.LoanRepository;
import com.example.library.persistence.Member;
import com.example.library.persistence.MemberRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Service
public class LoanService {
    static final int MAX_ACTIVE_LOANS = 5;
    static final int LOAN_DAYS = 21;
    static final long FEE_LIMIT_CENTS = 500;

    private final LoanRepository loans;
    private final BookRepository books;
    private final MemberRepository members;
    private final EmailGateway email;
    private final Clock clock;

    public LoanService(LoanRepository loans, BookRepository books, MemberRepository members,
                       EmailGateway email, Clock clock) {
        this.loans = loans;
        this.books = books;
        this.members = members;
        this.email = email;
        this.clock = clock;
    }

    @Transactional
    public LoanConfirmation borrow(String memberId, String bookId) {
        LocalDate today = LocalDate.now(clock);
        Member member = members.findById(memberId)
                .orElseThrow(() -> new NotFoundException("Member " + memberId));
        Book book = books.findById(bookId)
                .orElseThrow(() -> new NotFoundException("Book " + bookId));
        List<Loan> active = loans.findByMemberIdAndReturnedOnIsNull(memberId);

        if (book.isOnLoan()) {
            throw new LendingException("BOOK_NOT_AVAILABLE");
        }
        if (active.size() >= MAX_ACTIVE_LOANS) {
            throw new LendingException("TOO_MANY_LOANS");
        }
        if (active.stream().anyMatch(loan -> today.isAfter(loan.getDueOn()))) {
            throw new LendingException("HAS_OVERDUE_LOANS");
        }
        if (member.getUnpaidFeesCents() > FEE_LIMIT_CENTS) {
            throw new LendingException("UNPAID_FEES");
        }

        Loan loan = new Loan();
        loan.setId(UUID.randomUUID().toString());
        loan.setMemberId(memberId);
        loan.setBookId(bookId);
        loan.setBorrowedOn(today);
        loan.setDueOn(today.plusDays(LOAN_DAYS));
        loans.save(loan);
        book.setOnLoan(true);

        email.send(member.getEmail(), "You borrowed " + book.getTitle(),
                "Please return it by " + loan.getDueOn() + ".");
        return new LoanConfirmation(loan.getId(), book.getTitle(), loan.getDueOn());
    }
}
```

The service returns a `LoanConfirmation`, a record of the business layer,
rather than the JPA entity. That keeps the presentation layer from
depending on the data-access layer, as strict layering demands.

```java
package com.example.library.service;

import java.time.LocalDate;

public record LoanConfirmation(String loanId, String title, LocalDate dueOn) {}
```

```java
package com.example.library.service;

public class LendingException extends RuntimeException {
    public LendingException(String reason) {
        super(reason);
    }
}
```

```java
package com.example.library.service;

public class NotFoundException extends RuntimeException {
    public NotFoundException(String what) {
        super(what + " does not exist");
    }
}
```

Notice that `book.setOnLoan(true)` is never followed by
`books.save(book)`. It does not need to be: inside a transaction, JPA
watches the entities it loaded and writes their changes when the
transaction ends. That is convenient, and a first example of how the
persistence technology shapes the business code. Someone reading this
method without knowing JPA would think the change is lost.

### The presentation layer

The controller translates HTTP into a call of the service, and the
result back into HTTP. It contains no rules.

```java
package com.example.library.web;

import com.example.library.service.LoanConfirmation;
import com.example.library.service.LoanService;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class LoanController {
    private final LoanService loanService;

    public LoanController(LoanService loanService) {
        this.loanService = loanService;
    }

    @PostMapping("/loans")
    @ResponseStatus(HttpStatus.CREATED)
    public LoanConfirmation borrow(@RequestBody BorrowRequest request) {
        return loanService.borrow(request.memberId(), request.bookId());
    }
}
```

```java
package com.example.library.web;

public record BorrowRequest(String memberId, String bookId) {}
```

Exceptions from the business layer become HTTP status codes in one
place. `@RestControllerAdvice` marks a class whose methods handle
exceptions for all controllers:

```java
package com.example.library.web;

import com.example.library.service.LendingException;
import com.example.library.service.NotFoundException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

@RestControllerAdvice
public class ErrorHandler {

    @ExceptionHandler(NotFoundException.class)
    ProblemDetail notFound(NotFoundException e) {
        return ProblemDetail.forStatusAndDetail(HttpStatus.NOT_FOUND, e.getMessage());
    }

    @ExceptionHandler(LendingException.class)
    ProblemDetail refused(LendingException e) {
        return ProblemDetail.forStatusAndDetail(HttpStatus.CONFLICT, e.getMessage());
    }
}
```

`ProblemDetail` is Spring's version of the standard JSON format for HTTP
errors, with fields such as `status`, `title`, and `detail`.

### One request through the layers

```mermaid
sequenceDiagram
    participant C as Client
    participant W as LoanController<br/>(web)
    participant S as LoanService<br/>(service)
    participant R as Repositories<br/>(persistence)
    participant E as EmailGateway<br/>(integration)
    participant DB as Database
    C->>W: POST /loans {memberId, bookId}
    W->>S: borrow(memberId, bookId)
    S->>R: findById, findByMemberIdAndReturnedOnIsNull
    R->>DB: SELECT …
    S->>S: check rules L1–L4
    S->>R: save(loan)
    S->>E: send(…)
    S-->>W: LoanConfirmation
    W-->>C: 201 Created, JSON
    Note over S,DB: at the end of the transaction,<br/>JPA writes the changed book
```

Compared with version zero, a lot has improved. HTTP is in one layer,
email in another, SQL is generated from entities. A self-service machine
could call `LoanService` directly, without HTTP. And the controller is
short enough to read at a glance.

## Where the arrows lead

Now draw the package dependencies of this design:

```mermaid
flowchart TB
    web --> service
    service --> persistence
    service --> integration
    persistence --> JPA[jakarta.persistence,<br/>Spring Data]
    integration --> MAIL[Spring Mail]
    service --> SPRING[Spring annotations]
```

The business rules live in `service`, and `service` depends on
`persistence`, which depends on JPA. So the rules depend — directly and
transitively — on the persistence technology. That is not an accident of
this example; it is what layering means when the database is at the
bottom. Three consequences follow.

**The rules work on database objects.** `LoanService` checks the rules
against `persistence.Loan`, a class whose shape is dictated by the
`loans` table: string ids, a nullable `returnedOn`, setters for every
field. When a database column changes, the business layer changes with
it.

**The data model comes first.** Because everything rests on the bottom
layer, teams often design the database tables first and the rest of the
application on top. The language of the code becomes the language of the
schema — `unpaidFeesCents`, `returnedOn IS NULL` — rather than the
language of the library — "unpaid fees", "active loan".

**Testing the rules needs the persistence layer.** The service cannot be
created without three Spring Data repositories. Those are interfaces, but
`JpaRepository` brings dozens of methods, so nobody writes fakes for
them by hand. Tests either start a real database, or replace the
repositories with *mocks*.

## Testing

Here is a unit test of rule L2 with Mockito, a library that creates mock
objects. `mock(...)` creates an object that does nothing until told, and
`when(...).thenReturn(...)` tells it what to return:

```java
package com.example.library.service;

import com.example.library.integration.EmailGateway;
import com.example.library.persistence.Book;
import com.example.library.persistence.BookRepository;
import com.example.library.persistence.Loan;
import com.example.library.persistence.LoanRepository;
import com.example.library.persistence.Member;
import com.example.library.persistence.MemberRepository;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.Collections;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

class LoanServiceTest {
    LoanRepository loans = mock(LoanRepository.class);
    BookRepository books = mock(BookRepository.class);
    MemberRepository members = mock(MemberRepository.class);
    EmailGateway email = mock(EmailGateway.class);
    Clock clock = Clock.fixed(Instant.parse("2027-03-01T10:00:00Z"), ZoneOffset.UTC);
    LoanService service = new LoanService(loans, books, members, email, clock);

    @Test
    void refusesASixthLoan() {
        var member = new Member();
        member.setId("M-17");
        var book = new Book();
        book.setId("B-204");
        var loan = new Loan();
        loan.setDueOn(LocalDate.of(2027, 3, 15));
        when(members.findById("M-17")).thenReturn(Optional.of(member));
        when(books.findById("B-204")).thenReturn(Optional.of(book));
        when(loans.findByMemberIdAndReturnedOnIsNull("M-17"))
                .thenReturn(Collections.nCopies(5, loan));

        assertThatThrownBy(() -> service.borrow("M-17", "B-204"))
                .isInstanceOf(LendingException.class)
                .hasMessage("TOO_MANY_LOANS");
        verify(loans, never()).save(any());
        verifyNoInteractions(email);
    }
}
```

The test works and runs fast. But look at what it had to know: the names
of three repository methods, which of them the service calls, and that
`save` is how a loan is stored. If the service is changed to count loans
with a new repository method `countByMemberId…`, the rule has not
changed, yet the test breaks. Tests written this way describe the
implementation, not the rule. And the parts that depend on JPA
behaviour — such as the book change that is saved without a `save`
call — cannot be tested this way at all. They need a test against a
real database, which Spring supports with `@DataJpaTest`, at the cost of
seconds per test instead of milliseconds.

## Checking the layers

ArchUnit has built-in support for layered architectures. This test fails
if a class in a lower layer uses one above it, or if the presentation
layer skips the business layer:

```java
package com.example.library;

import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.library.Architectures.layeredArchitecture;

@AnalyzeClasses(packages = "com.example.library")
class LayerTest {

    @ArchTest
    static final ArchRule layers = layeredArchitecture().consideringAllDependencies()
            .layer("Web").definedBy("..web..")
            .layer("Service").definedBy("..service..")
            .layer("Persistence").definedBy("..persistence..")
            .layer("Integration").definedBy("..integration..")
            .whereLayer("Web").mayNotBeAccessedByAnyLayer()
            .whereLayer("Service").mayOnlyBeAccessedByLayers("Web")
            .whereLayer("Persistence").mayOnlyBeAccessedByLayers("Service")
            .whereLayer("Integration").mayOnlyBeAccessedByLayers("Service");
}
```

## Transaction scripts and domain models

Look again at `LoanService.borrow`. It is a procedure: load data, check
conditions, change data, save. The entities are bags of fields with
getters and setters, and every rule lives in the service. Martin Fowler
calls this style a **transaction script**: one procedure per user
action, working directly on data.

The alternative is a **domain model**: objects that hold both data and
the rules about it, like the `Loan` of Chapter 03 with its `renew` and
`end` methods. A service in that style only coordinates — load the
objects, ask them to do the work, save them.

| | Transaction script | Domain model |
| --- | --- | --- |
| Where rules live | In service methods | In the entities and domain services |
| Entities | Data with getters and setters | Data and behaviour together |
| Easy when… | Rules are few and simple | Rules are many and interact |
| Hard when… | The same rule is needed by several scripts, and gets copied | The rules are trivial, and the objects add nothing |
| Typical symptom | Long service methods with many `if`s; rules duplicated between `borrow` and `renew` | Short services; most tests test entities |

Fowler named a third case, which he considered an anti-pattern: the
**anemic domain model**. It has classes named like a domain model —
`Loan`, `Member` — but they contain no behaviour. All the logic is in
services anyway. You pay for the objects and mappings of a domain model
and get the code of a transaction script.

Layered architecture does not force transaction scripts. Eric Evans, in
*Domain-Driven Design* (2003), describes a layered architecture with a
rich domain layer:

```mermaid
flowchart TB
    UI[User interface] --> APP[Application<br/>use-case flow, transactions]
    APP --> DOM[Domain<br/>entities with behaviour, domain services]
    UI --> INF[Infrastructure<br/>persistence, messaging, email]
    APP --> INF
    DOM --> INF
```

Here the `Loan` entity would carry `renew` and `end` methods, and the
application layer would only coordinate. That is a real improvement for
complex rules. But note the arrow from *Domain* to *Infrastructure*:
the domain objects are still JPA entities, and the domain may still call
infrastructure. The architectures in Part III take the next step and
turn that last arrow around.

## The five change requests

| Request | What changes in the layered library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | Add a `type` column and field to `Member`; change the limit check in `LoanService.borrow`. If `renew` or a report also counts loans, find and change them too | One place if the team was disciplined; several if rules were copied into other services |
| **CR2** Self-service machine | A new presentation component — a command-line program — calls `LoanService.borrow` | Works well: this is what layers are good at |
| **CR3** Text messages instead of email | Add an `SmsGateway` in `integration`; change `LoanService` to choose between email and SMS | The business layer changes for a technical reason, because it calls the gateways directly |
| **CR4** Reservations | New `Reservation` entity and repository; changes in `borrow`, `renew`, and the return service; a new notification | Touches every layer; the services grow longer |
| **CR5** Fast "my loans" screen | A repository query with joins, returned through the service as a list of records | Works, but the strict rule forces a pass-through service method |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| Easy to understand and to teach; almost every developer knows it | The business rules depend on the persistence layer and its technology |
| Supported out of the box by every framework, tutorial, and generator | Encourages database-first design and transaction scripts |
| Separates presentation cleanly; a second user interface can reuse the services | Business-layer tests need mocks or a database |
| Good for applications that mostly move data between screens and tables | A change to one feature touches every layer; layers grow into large packages of unrelated classes |
| Easy to check with ArchUnit | "Service" classes tend to grow without limit |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| Fat controller | Rules, or calls to several services, in the controller | Put each use case in one service method; keep the controller to translation |
| Layer skipping | Controllers calling repositories "just this once" | Decide explicitly on strict or relaxed layering, and let ArchUnit check it |
| Entities as API | JPA entities returned as JSON | Return records from the service; map them in the controller |
| God service | One `LoanService` with forty methods for every loan-related action | Several smaller services, one per group of use cases |
| Upward calls | The data layer calling a service, for example from a JPA callback | Events, or move the logic up into the service |
| Package per layer, forever | Each layer package grows to hundreds of classes | Group by feature inside each layer, or move to slices or modules (Chapters 09 and 11) |

## When to use it

Use a layered architecture when:

- the application is mostly **forms over data**: show records, edit
  records, save records, with few business rules;
- the team is new, or changes often, and needs a structure everyone
  already knows;
- the application is small or short-lived, and the database will not be
  replaced;
- you are using a framework's conventions and want to stay close to its
  documentation.

Consider moving on when:

- business-rule tests need a database or a page of mock setup;
- the same rule appears in several services;
- the persistence technology starts dictating the shape of the business
  objects;
- the application gets a second or third way in, or a second way out,
  and the services fill with `if (channel == …)`;
- the layer packages become so large that nobody can find anything.

The next chapter looks at an approach from the same era that organizes
code around use cases instead of technical roles. Part III then turns the
arrows around.

## Summary

- A layered architecture sorts code by technical role into layers —
  presentation, business, data access — and lets each layer use only
  layers below it.
- Strict layering allows only the next layer down; relaxed layering
  allows any layer below. Decide which, and check it with ArchUnit.
- Layers separate the user interface well and are known to everyone.
- Because the data-access layer is at the bottom, the business rules
  depend on it, its technology, and its shape. Tests of the rules need
  mocks or a database.
- Layered code tends toward transaction scripts. That suits simple rules.
  Complex rules want a domain model, and a domain model wants its
  dependencies to point toward it — the subject of Part III.
