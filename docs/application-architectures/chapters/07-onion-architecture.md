# 07 — Onion architecture

!!! abstract "In short"
    - Onion architecture arranges the code in concentric rings around the
      **domain model**: domain services next, then application services,
      and on the outside the user interface, infrastructure, and tests.
    - Its one rule is that **all dependencies point toward the center**.
      Inner rings define interfaces; outer rings implement them.
    - It shares its core idea with hexagonal architecture, but adds
      structure *inside* the core: separate rings for the domain model,
      domain services, and application services.
    - Because the rings are a stack with one direction, they map neatly
      onto build modules, which makes the rule impossible to break by
      accident.

The hexagon of Chapter 06 had a clear border between inside and outside,
but said nothing about how to organize the inside. In the library, the
inside had two packages, `domain` and `application`, because that seemed
sensible — the hexagon itself did not ask for them. For a bigger
application, with many entities, rules that span several of them, and
dozens of use cases, "the inside" needs a structure of its own.

Onion architecture provides one. This chapter explains its rings,
rebuilds the library in them, enforces them with Maven modules, and
compares the result with the hexagon.

## Where it comes from

Jeffrey Palermo introduced the *onion architecture* in a series of blog
posts in 2008. He worked mostly on .NET business applications, and saw
the same problem in project after project: in a traditional layered
architecture, the business logic depended on the data-access layer, and
through it on the database and its libraries. Changing infrastructure
meant touching business code, and testing business code meant setting up
infrastructure.

Palermo stated four tenets:

1. The application is built around an independent object model.
2. Inner layers define interfaces. Outer layers implement interfaces.
3. The direction of coupling is toward the center.
4. All application core code can be compiled and run separate from
   infrastructure.

He also said plainly when not to use it: the architecture is meant for
long-lived business applications with complex behaviour, not for small
websites. That honesty is a good model for any architecture decision.

## The idea

```mermaid
flowchart TB
    subgraph OUTER["Outer ring: user interface, infrastructure, tests"]
        subgraph AS["Application services"]
            subgraph DS["Domain services"]
                DM["Domain model<br/>Member, Book, Loan, Money"]
            end
        end
    end
```

Picture an onion cut in half. Each ring may use the rings inside it,
never the rings outside:

| Ring | Contains | In the library | May depend on |
| --- | --- | --- | --- |
| **Domain model** (center) | Entities and value objects: the state and behaviour of the business | `Member`, `Book`, `Loan`, `Money`, the ids, `LendingRefused` | Nothing but the JDK |
| **Domain services** | Business rules that involve several domain objects; interfaces for storing them | `LendingPolicy`, `MemberRepository`, `BookRepository`, `LoanRepository` | The domain model |
| **Application services** | Use cases: coordinate domain objects and services for one user goal; interfaces for what the use cases need | `BorrowBookService`, `Notifier` | Domain services, domain model |
| **Outer ring** | User interface, infrastructure, tests | Web controller, JDBC repositories, email, Spring configuration, tests | Everything inside |

The outer ring is where Palermo put the database, the user interface,
and the tests side by side, all equally "outside". Infrastructure is
not at the bottom of anything; it is at the edge.

```mermaid
flowchart LR
    UI[ui.web] --> APP[application]
    INF[infrastructure] --> APP
    INF --> DSV[domain.service]
    APP --> DSV
    APP --> DM[domain.model]
    DSV --> DM
    BOOT[bootstrap] --> UI & INF & APP
```

Compare this with the layered architecture of Chapter 04. There,
infrastructure was at the bottom, and everything depended on it. Here,
infrastructure is at the outside, and it depends on everything else.
The business rules in the middle depend on nothing.

### Domain services and application services

The two middle rings have similar names and are easy to confuse. The
difference is *whose* rules they hold:

| | Domain service | Application service |
| --- | --- | --- |
| Holds | A business rule that does not belong to one entity | The steps of one use case |
| Example | "May this member borrow this book?" (`LendingPolicy`) | "To borrow: load, check, record, mark, confirm" (`BorrowBookService`) |
| Speaks about | Business concepts only | Business concepts, plus coordination: loading, saving, notifying |
| Would a librarian recognize it? | Yes, as policy | Yes, as a procedure |
| Knows about transactions, notifications, security? | No | It decides when they happen, through interfaces |
| Changes when… | The library's policy changes | A process changes, or a new channel needs a different flow |

A rough test: if you could explain the class to a librarian without
mentioning that a computer is involved, it is a domain service.

### Where do repository interfaces go?

The onion has a choice that the hexagon does not: in which inner ring
should `LoanRepository` live? Palermo placed repository interfaces in
the core, close to the domain model, because "a collection of loans" is
itself a domain concept. Other authors put them in the application
services ring, because only use cases call them.

This book puts repository interfaces in the domain-services ring, as
Palermo did, and the `Notifier` interface in the application-services
ring, because "send a confirmation" is part of a use case, not of the
lending policy. Either choice keeps all arrows pointing inward. Pick one
and apply it consistently.

## The library, built as an onion

```text
com.example.library
├── domain/
│   ├── model/                    ring 1: the Chapter 03 classes, without LendingPolicy
│   │   ├── Member.java, Book.java, Loan.java
│   │   ├── Money.java, MemberId.java, BookId.java, LoanId.java
│   │   └── LendingRefused.java
│   └── service/                  ring 2
│       ├── LendingPolicy.java
│       ├── MemberRepository.java
│       ├── BookRepository.java
│       └── LoanRepository.java
├── application/                  ring 3
│   ├── BorrowBookService.java
│   ├── LoanReceipt.java
│   ├── NotFound.java
│   └── Notifier.java
├── ui/
│   └── web/                      outer ring
│       └── LoanController.java
├── infrastructure/               outer ring
│   ├── persistence/              JdbcMemberRepository, JdbcBookRepository, JdbcLoanRepository
│   └── mail/                     EmailNotifier
└── bootstrap/                    outer ring: Spring configuration and main class
```

The classes of the domain model are those of Chapter 03, moved into
`domain.model`. The only class that moves further is `LendingPolicy`,
which is a domain service:

```java
package com.example.library.domain.service;

import com.example.library.domain.model.Book;
import com.example.library.domain.model.LendingRefused;
import com.example.library.domain.model.Loan;
import com.example.library.domain.model.Member;
import com.example.library.domain.model.Money;

import java.time.LocalDate;
import java.util.List;

import static com.example.library.domain.model.LendingRefused.Reason.*;

public final class LendingPolicy {
    static final int MAX_ACTIVE_LOANS = 5;
    static final Money FEE_LIMIT = Money.euros(5);

    public void checkCanBorrow(Member member, Book book,
                               List<Loan> activeLoans, LocalDate today) {
        if (book.isOnLoan()) {
            throw new LendingRefused(BOOK_NOT_AVAILABLE);
        }
        if (activeLoans.size() >= MAX_ACTIVE_LOANS) {
            throw new LendingRefused(TOO_MANY_LOANS);
        }
        if (activeLoans.stream().anyMatch(loan -> loan.isOverdue(today))) {
            throw new LendingRefused(HAS_OVERDUE_LOANS);
        }
        if (member.unpaidFees().isMoreThan(FEE_LIMIT)) {
            throw new LendingRefused(UNPAID_FEES);
        }
    }
}
```

The repository interfaces sit next to it. They are the same as the
driven ports of Chapter 06, in a different ring:

```java
package com.example.library.domain.service;

import com.example.library.domain.model.Loan;
import com.example.library.domain.model.MemberId;

import java.util.List;

public interface LoanRepository {
    List<Loan> findActiveByMember(MemberId memberId);
    void save(Loan loan);
}
```

```java
package com.example.library.domain.service;

import com.example.library.domain.model.Member;
import com.example.library.domain.model.MemberId;

import java.util.Optional;

public interface MemberRepository {
    Optional<Member> findById(MemberId id);
    void save(Member member);
}
```

```java
package com.example.library.domain.service;

import com.example.library.domain.model.Book;
import com.example.library.domain.model.BookId;

import java.util.Optional;

public interface BookRepository {
    Optional<Book> findById(BookId id);
    void save(Book book);
}
```

### The application service

Onion architecture does not ask for an interface in front of each use
case. The application service is a plain class whose public methods are
the API of the core, so this version has no `BorrowBook` interface. The
method takes the ids directly and returns a small record:

```java
package com.example.library.application;

import com.example.library.domain.model.Book;
import com.example.library.domain.model.BookId;
import com.example.library.domain.model.Loan;
import com.example.library.domain.model.Member;
import com.example.library.domain.model.MemberId;
import com.example.library.domain.service.BookRepository;
import com.example.library.domain.service.LendingPolicy;
import com.example.library.domain.service.LoanRepository;
import com.example.library.domain.service.MemberRepository;

import java.time.Clock;
import java.time.LocalDate;

public class BorrowBookService {
    private final MemberRepository members;
    private final BookRepository books;
    private final LoanRepository loans;
    private final LendingPolicy policy;
    private final Notifier notifier;
    private final Clock clock;

    public BorrowBookService(MemberRepository members, BookRepository books, LoanRepository loans,
                             LendingPolicy policy, Notifier notifier, Clock clock) {
        this.members = members;
        this.books = books;
        this.loans = loans;
        this.policy = policy;
        this.notifier = notifier;
        this.clock = clock;
    }

    public LoanReceipt borrow(MemberId memberId, BookId bookId) {
        LocalDate today = LocalDate.now(clock);
        Member member = members.findById(memberId)
                .orElseThrow(() -> new NotFound("Member", memberId.value()));
        Book book = books.findById(bookId)
                .orElseThrow(() -> new NotFound("Book", bookId.value()));

        policy.checkCanBorrow(member, book, loans.findActiveByMember(memberId), today);

        Loan loan = Loan.start(bookId, memberId, today);
        book.lend();
        books.save(book);
        loans.save(loan);
        notifier.loanConfirmed(member, book, loan);
        return new LoanReceipt(loan.id().value(), book.title(), loan.dueOn());
    }
}
```

`LendingPolicy` is now passed in through the constructor, like every
other collaborator. The ring structure makes that natural: the
application service *uses* the domain-services ring, and a test can pass
a policy with different limits.

```java
package com.example.library.application;

import java.time.LocalDate;

public record LoanReceipt(String loanId, String title, LocalDate dueOn) {}
```

```java
package com.example.library.application;

public class NotFound extends RuntimeException {
    public NotFound(String what, String id) {
        super(what + " " + id + " does not exist");
    }
}
```

```java
package com.example.library.application;

import com.example.library.domain.model.Book;
import com.example.library.domain.model.Loan;
import com.example.library.domain.model.Member;

public interface Notifier {
    void loanConfirmed(Member member, Book book, Loan loan);
}
```

### The outer ring

The outer ring contains the same kind of code as the adapters of the
hexagon. The JDBC repositories are those of Chapter 06, with their
imports pointing at `domain.service` instead of `application.port.out`.
The email notifier implements the application ring's `Notifier`:

```java
package com.example.library.infrastructure.mail;

import com.example.library.application.Notifier;
import com.example.library.domain.model.Book;
import com.example.library.domain.model.Loan;
import com.example.library.domain.model.Member;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;

public class EmailNotifier implements Notifier {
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
        message.setText("Please return it by " + loan.dueOn() + ".");
        mailSender.send(message);
    }
}
```

The web controller depends on the application service class directly:

```java
package com.example.library.ui.web;

import com.example.library.application.BorrowBookService;
import com.example.library.application.LoanReceipt;
import com.example.library.domain.model.BookId;
import com.example.library.domain.model.MemberId;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class LoanController {
    private final BorrowBookService borrowBook;

    public LoanController(BorrowBookService borrowBook) {
        this.borrowBook = borrowBook;
    }

    record BorrowRequest(String memberId, String bookId) {}

    @PostMapping("/loans")
    @ResponseStatus(HttpStatus.CREATED)
    LoanReceipt borrow(@RequestBody BorrowRequest request) {
        return borrowBook.borrow(new MemberId(request.memberId()), new BookId(request.bookId()));
    }
}
```

Returning `LoanReceipt` directly as JSON is a small shortcut: the
application ring's record becomes the web API's format. It is fine while
the two agree. When the API needs a different shape, add a response
record in `ui.web` and map to it.

The configuration in `bootstrap` creates the objects exactly as in
Chapter 06, with one more `@Bean` method for `LendingPolicy`.

## Making the rings impossible to break

The rings of the onion form a stack: each ring depends only on rings
inside it. A stack without cycles maps directly onto **build modules**.
Give each ring its own Maven module, and let each module list only the
modules inside it as dependencies:

```mermaid
flowchart BT
    D["library-domain<br/>domain.model, domain.service"]
    A["library-application"] --> D
    I["library-infrastructure"] --> A
    W["library-web"] --> A
    B["library-bootstrap"] --> I & W
```

```text
library/
├── pom.xml                       parent: lists the five modules
├── library-domain/               no dependencies except test libraries
├── library-application/          depends on library-domain
├── library-infrastructure/       depends on library-application, Spring JDBC, Spring Mail
├── library-web/                  depends on library-application, Spring Web
└── library-bootstrap/            depends on everything; contains the main class and configuration
```

The `pom.xml` of `library-application` names its only allowed
dependency:

```xml
<artifactId>library-application</artifactId>
<dependencies>
    <dependency>
        <groupId>com.example</groupId>
        <artifactId>library-domain</artifactId>
        <version>${project.version}</version>
    </dependency>
</dependencies>
```

Now, if someone writes `import org.springframework.jdbc…` in the domain,
the code does not compile — the library is simply not there. No test,
no review, no discipline needed. That is a stronger guarantee than any
rule checker can give, and it is why the onion is popular in the .NET
world, where each ring is often its own project.

| How to enforce the rings | Strength | Cost |
| --- | --- | --- |
| Packages and code review | Weak: one import breaks it | None |
| ArchUnit rule in the test suite | Strong: the build fails | One test class |
| One build module per ring | Strongest: the code does not compile | More build files; slower builds in very large projects |

For a single module, ArchUnit knows the onion and checks it with a
built-in rule:

```java
package com.example.library;

import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.library.Architectures.onionArchitecture;

@AnalyzeClasses(packages = "com.example.library")
class OnionTest {

    @ArchTest
    static final ArchRule rings = onionArchitecture()
            .domainModels("..domain.model..")
            .domainServices("..domain.service..")
            .applicationServices("..application..")
            .adapter("web", "..ui.web..")
            .adapter("persistence", "..infrastructure.persistence..")
            .adapter("mail", "..infrastructure.mail..")
            .withOptionalLayers(true);
}
```

The rule checks the direction of every dependency between the rings,
and also that the adapters do not depend on each other.
`withOptionalLayers(true)` allows a ring to be empty, for example while
the persistence adapter is still being written.

## Testing

Tests sit in the outer ring, like the database and the user interface.
The domain model and the domain services are tested with plain JUnit and
no fakes at all. The application services are tested with fakes for the
repository interfaces and the notifier, exactly as in Chapter 06. With
separate modules, a further benefit appears: the tests of
`library-domain` cannot accidentally use Spring or a database, because
the module does not have them.

## Onion and hexagon compared

The two architectures were described independently, three years apart,
and agree on the essential point: the business code is in the middle,
and everything technical depends on it. They differ in what they
describe in detail.

| | Hexagonal | Onion |
| --- | --- | --- |
| Main picture | Inside and outside, with ports on the border | Concentric rings |
| Structure of the inside | Not specified | Domain model, domain services, application services |
| Structure of the outside | Driving and driven adapters, named by side | One outer ring: user interface, infrastructure, tests |
| Interfaces in front of use cases | Driving ports, often interfaces | Not required; the application service is the API |
| Where repository interfaces live | Driven ports at the border of the application | An inner ring, usually domain services |
| Emphasis | Symmetry of all outside actors; many entry points | Independence of the domain model; layering inside the core |
| Typical enforcement | ArchUnit, or modules for core and adapters | One build module per ring |

In practice, many applications are both. The library of Chapter 06 had
`domain` and `application` packages inside the hexagon — that is the
onion's inner structure. And the onion's outer ring is easier to talk
about when you divide it, as the hexagon does, into driving and driven
adapters. Chapter 08 shows that clean architecture deliberately merges
the two.

## The five change requests

| Request | What changes in the onion library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | A member type in `domain.model`; the limit in `LendingPolicy` (`domain.service`); the column in the persistence adapter | The rule lives in exactly one ring, and one class |
| **CR2** Self-service machine | A new outer-ring component that calls `BorrowBookService` | No change inside |
| **CR3** Text messages instead of email | A new `SmsNotifier` in `infrastructure`; configuration in `bootstrap` | No change inside |
| **CR4** Reservations | `Reservation` in the domain model, a `ReservationRepository` interface and reservation rules in domain services, changes to three application services, new persistence and notification code outside | The rings tell you where each part goes |
| **CR5** Fast "my loans" screen | A query service in the application ring, with an interface implemented in infrastructure | Same as the hexagon; see Chapter 10 for separating reads |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| The domain model depends on nothing, and can be compiled alone | More rings mean more decisions: "is this a domain or an application service?" |
| Clear guidance for structuring a large core | Repository placement and similar choices vary between teams and texts |
| Maps directly onto build modules, making violations impossible | Module-per-ring builds add configuration and some build time |
| Infrastructure and user interface are equally "outside" | Says little about the outer ring; driving and driven are not distinguished |
| Good fit with domain-driven design | Overkill for small applications, as Palermo said himself |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| Onion in name only | Rings drawn on a slide; the domain still has JPA annotations | Check the imports of the inner rings, or move them into a module without JPA |
| Rules in application services | `BorrowBookService` checks unpaid fees itself | Rules in the domain model or domain services; application services coordinate |
| Empty domain model | Entities with getters and setters; everything in services | Put each rule as close to its data as possible |
| Infrastructure types in inner interfaces | `LoanRepository` returning a Spring `Page` | Inner rings define their own types, or use plain Java |
| A ring for everything | Ten rings, each with three classes | Three inner rings are enough for almost every application |

## When to use it

Use onion architecture when:

- the application has a **large, rich domain model** with many rules
  that span entities — the domain-services ring earns its place;
- you want the **build to enforce** the architecture, with one module per
  ring;
- the team works with **domain-driven design**, whose building blocks
  map directly onto the inner rings;
- the application will live for many years.

Prefer something simpler when the core is small — a hexagon with two
inner packages already gives most of the benefit — or when the
application is mostly forms over data.

## Summary

- Onion architecture arranges code in rings around the domain model:
  domain model, domain services, application services, and an outer ring
  of user interface, infrastructure, and tests.
- All dependencies point inward. Inner rings define interfaces; outer
  rings implement them.
- Domain services hold business rules that span several objects;
  application services hold the steps of use cases.
- The rings form a stack without cycles, so each can be its own build
  module, which makes violations fail to compile. ArchUnit checks the
  same rules in a single module.
- Onion and hexagon share the essential idea. The onion structures the
  inside; the hexagon structures the border.
