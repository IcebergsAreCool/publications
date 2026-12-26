# 03 — The running example: a lending library

!!! abstract "In short"
    - Every architecture chapter builds the same application: the lending
      system of Brookmere Library, a fictional public library. Members
      borrow, renew, and return books. Seven rules decide what is allowed.
    - The rules live in a small *domain model* in plain Java. It has
      *entities* (`Member`, `Book`, `Loan`), *value objects* (`Money`,
      `MemberId`), and a *domain service* (`LendingPolicy`). The
      architectures differ in where they put this model and what
      surrounds it, not in the rules.
    - A first version without any architecture fits the use case
      *borrow a book* into one method. It works, and it shows every
      problem that the later chapters solve.
    - Five change requests — a new rule, a second entry point, a different
      notification channel, a new feature, and a fast read screen — test
      each architecture in the same way.

To compare architectures, you need one problem that is small enough to
show in full and real enough to have rules worth protecting. This
chapter introduces that problem. It describes what the library needs,
writes the business rules as plain Java classes, and then builds a first
version of the application with no architecture at all.

## Brookmere Library

Brookmere Library is the public library of a small town. It has about
40,000 books and 6,000 members. Two kinds of people use the lending
system:

- **Members** borrow books, renew loans, and see what they have on loan.
  Today they do this on the library's website; soon also at a
  self-service machine in the entrance hall.
- **Librarians** do the same things on behalf of members at the desk,
  and look after the catalogue of books.

The system talks to three things outside itself:

- a **database**, where members, books, and loans are stored;
- an **email service**, which sends confirmations and reminders;
- the **clock**, because almost every rule depends on today's date.

```mermaid
flowchart LR
    M((Member)) --> SYS
    L((Librarian)) --> SYS
    T((Timer)) --> SYS
    subgraph SYS["Brookmere lending system"]
        UC1([Borrow a book])
        UC2([Return a book])
        UC3([Renew a loan])
        UC4([Show a member's loans])
        UC5([Send overdue reminders])
    end
    SYS --> DB[(Database)]
    SYS --> MAIL[Email service]
```

## Use cases

A *use case* describes one goal that a user reaches with the system,
step by step. Ivar Jacobson introduced the idea in the late 1980s, and
several architectures in this book are built around it. The lending
system has five use cases:

| Use case | Who starts it | What happens |
| --- | --- | --- |
| Borrow a book | Member or librarian | The system checks the rules, records a loan, marks the book as lent, and confirms by email |
| Return a book | Librarian, or the return slot | The system ends the loan, charges a late fee if needed, and marks the book as available |
| Renew a loan | Member or librarian | The system checks the renewal rules and moves the due date |
| Show a member's loans | Member or librarian | The system lists the member's current loans with due dates |
| Send overdue reminders | A timer, every morning | The system emails every member with an overdue loan |

Each architecture chapter builds *borrow a book* in full, because it
touches every part of the system: input from a user, rules, three kinds
of stored data, an email, and the clock. Written out as a use case, it
reads like this:

!!! example "Use case: Borrow a book"
    **Actor:** a member (or a librarian on the member's behalf).

    **Main success scenario:**

    1. The actor identifies the member and the book.
    2. The system finds the member and the book.
    3. The system checks the lending rules L1 to L4.
    4. The system records a new loan, due 21 days from today.
    5. The system marks the book as on loan.
    6. The system sends the member a confirmation by email.
    7. The system shows the title and the due date.

    **Extensions:**

    - 2a. The member or the book does not exist: the system says so, and
      nothing changes.
    - 3a. A rule forbids the loan: the system names the reason, and
      nothing changes.
    - 6a. The email cannot be sent: the loan stands. The member can see
      it on the website.

The steps say what happens, not how. Nothing in them mentions HTTP,
SQL, or a framework. That is deliberate, and every architecture in this
book tries to keep the code of the use case just as free of them.

## The rules

The library's lending policy has seven rules. The numbers are used
throughout the book.

| Rule | Text |
| --- | --- |
| L1 | A book that is on loan cannot be borrowed. |
| L2 | A member may have at most five books on loan. |
| L3 | A member with an overdue loan may not borrow another book. |
| L4 | A member whose unpaid fees are more than €5.00 may not borrow. |
| L5 | A loan lasts 21 days. |
| L6 | A loan may be renewed at most twice, and never once it is overdue. A renewal makes the loan due 21 days from the day of the renewal. |
| L7 | A late return costs €0.50 for each day late, at most €10.00 per loan. The fee is added to the member's unpaid fees. |

These are small rules, but they have the typical properties of business
rules. They combine data from several places (L2 and L3 need all of a
member's loans). They depend on the date. They will change: the library
council has changed the loan period twice in ten years.

## The domain model in plain Java

The *domain model* is the part of the code that represents the subject
of the application — members, books, loans — together with the rules
about them. In this book it is plain Java: no framework, no database, no
annotations. The architectures put it in different packages, and
sometimes split or reshape it, but the rules stay the same.

The model uses three kinds of building blocks. They come from
*domain-driven design*, a way of modelling software described by Eric
Evans in 2003, and they appear in most of the architectures that follow.

| Building block | What it is | In the library |
| --- | --- | --- |
| **Value object** | A small object defined only by its values. Two value objects with the same values are equal. Usually immutable: it never changes once created | `Money`, `MemberId`, `BookId`, `LoanId` |
| **Entity** | An object with an identity that stays the same while its data changes over time | `Member`, `Book`, `Loan` |
| **Domain service** | A rule that does not belong to any single entity, because it needs several of them | `LendingPolicy` |

### Value objects

An identifier could be a plain `String`. Wrapping it in a record costs
three lines and buys two things: the compiler stops you from passing a
book's id where a member's id is expected, and the record can refuse
values that are never valid.

```java
package com.example.library.domain;

public record MemberId(String value) {
    public MemberId {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException("A member id must not be empty");
        }
    }
}
```

The block `public MemberId { … }` is a *compact constructor*: it runs
before the record's fields are set, so it can check the values. `BookId`
looks the same. `LoanId` creates new random identifiers:

```java
package com.example.library.domain;

public record BookId(String value) {
    public BookId {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException("A book id must not be empty");
        }
    }
}
```

```java
package com.example.library.domain;

import java.util.UUID;

public record LoanId(String value) {
    public static LoanId newId() {
        return new LoanId(UUID.randomUUID().toString());
    }
}
```

Money is stored in cents, as a whole number, because decimal fractions
such as 0.10 cannot be stored exactly in a `double`. The methods use the
words of the rules: a fee is *at most* €10.00, fees *more than* €5.00
block borrowing.

```java
package com.example.library.domain;

public record Money(long cents) {
    public static final Money ZERO = new Money(0);

    public Money {
        if (cents < 0) {
            throw new IllegalArgumentException("Money must not be negative");
        }
    }

    public static Money euros(long euros) {
        return new Money(euros * 100);
    }

    public static Money cents(long cents) {
        return new Money(cents);
    }

    public Money plus(Money other) {
        return new Money(cents + other.cents);
    }

    public Money times(long factor) {
        return new Money(cents * factor);
    }

    public Money atMost(Money limit) {
        return cents <= limit.cents ? this : limit;
    }

    public boolean isMoreThan(Money other) {
        return cents > other.cents;
    }

    @Override
    public String toString() {
        return String.format("€%d.%02d", cents / 100, cents % 100);
    }
}
```

### Entities

A `Book` knows whether it is on loan. It refuses to be lent twice — rule
L1, enforced by the object itself:

```java
package com.example.library.domain;

public final class Book {
    private final BookId id;
    private final String title;
    private boolean onLoan;

    public Book(BookId id, String title, boolean onLoan) {
        this.id = id;
        this.title = title;
        this.onLoan = onLoan;
    }

    public void lend() {
        if (onLoan) {
            throw new IllegalStateException("Book " + id.value() + " is already on loan");
        }
        onLoan = true;
    }

    public void giveBack() {
        onLoan = false;
    }

    public BookId id() { return id; }
    public String title() { return title; }
    public boolean isOnLoan() { return onLoan; }
}
```

A `Member` has a name, an email address, and unpaid fees. Charging a fee
adds to them:

```java
package com.example.library.domain;

public final class Member {
    private final MemberId id;
    private final String name;
    private final String email;
    private Money unpaidFees;

    public Member(MemberId id, String name, String email, Money unpaidFees) {
        this.id = id;
        this.name = name;
        this.email = email;
        this.unpaidFees = unpaidFees;
    }

    public void charge(Money fee) {
        unpaidFees = unpaidFees.plus(fee);
    }

    public MemberId id() { return id; }
    public String name() { return name; }
    public String email() { return email; }
    public Money unpaidFees() { return unpaidFees; }
}
```

The `Loan` holds most of the rules: the loan period (L5), renewals (L6),
and the late fee (L7). Note that every method that depends on the date
receives `today` as a parameter. The domain model never reads the clock
itself, so it gives the same answer on every day a test runs.

```java
package com.example.library.domain;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Optional;

public final class Loan {
    static final int LOAN_DAYS = 21;
    static final int MAX_RENEWALS = 2;
    static final Money FEE_PER_DAY = Money.cents(50);
    static final Money MAX_FEE = Money.euros(10);

    private final LoanId id;
    private final BookId bookId;
    private final MemberId memberId;
    private final LocalDate borrowedOn;
    private LocalDate dueOn;
    private int renewals;
    private LocalDate returnedOn;               // null while the book is out

    public Loan(LoanId id, BookId bookId, MemberId memberId, LocalDate borrowedOn,
                LocalDate dueOn, int renewals, LocalDate returnedOn) {
        this.id = id;
        this.bookId = bookId;
        this.memberId = memberId;
        this.borrowedOn = borrowedOn;
        this.dueOn = dueOn;
        this.renewals = renewals;
        this.returnedOn = returnedOn;
    }

    public static Loan start(BookId bookId, MemberId memberId, LocalDate today) {
        return new Loan(LoanId.newId(), bookId, memberId, today,
                today.plusDays(LOAN_DAYS), 0, null);
    }

    public boolean isActive() {
        return returnedOn == null;
    }

    public boolean isOverdue(LocalDate today) {
        return isActive() && today.isAfter(dueOn);
    }

    public void renew(LocalDate today) {
        if (isOverdue(today)) {
            throw new LendingRefused(LendingRefused.Reason.LOAN_OVERDUE);
        }
        if (renewals >= MAX_RENEWALS) {
            throw new LendingRefused(LendingRefused.Reason.RENEWAL_LIMIT_REACHED);
        }
        renewals++;
        dueOn = today.plusDays(LOAN_DAYS);
    }

    /** Ends the loan and returns the late fee, which is zero when on time. */
    public Money end(LocalDate today) {
        if (!isActive()) {
            throw new IllegalStateException("Loan " + id.value() + " has already ended");
        }
        returnedOn = today;
        long daysLate = Math.max(0, ChronoUnit.DAYS.between(dueOn, today));
        return FEE_PER_DAY.times(daysLate).atMost(MAX_FEE);
    }

    public LoanId id() { return id; }
    public BookId bookId() { return bookId; }
    public MemberId memberId() { return memberId; }
    public LocalDate borrowedOn() { return borrowedOn; }
    public LocalDate dueOn() { return dueOn; }
    public int renewals() { return renewals; }
    public Optional<LocalDate> returnedOn() { return Optional.ofNullable(returnedOn); }
}
```

The class has two kinds of constructors on purpose. `Loan.start(…)` is
the way to create a *new* loan, and it applies rule L5. The public
constructor rebuilds a loan that already exists, for example from a
database row, with all its fields as they were stored.

### A domain service and a domain exception

Rules L2, L3, and L4 cannot be decided by one object. They need the
member, the book, and all of the member's active loans together. A rule
like that goes into a *domain service*: a class with no state of its own
that applies a rule to several domain objects.

```java
package com.example.library.domain;

import java.time.LocalDate;
import java.util.List;

import static com.example.library.domain.LendingRefused.Reason.*;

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

When a rule says no, the model throws a `LendingRefused` exception with
a reason. The reason is an `enum`, so the code that shows the refusal to
a user — a web page, a kiosk screen — can choose its own wording for
each case:

```java
package com.example.library.domain;

public final class LendingRefused extends RuntimeException {
    public enum Reason {
        BOOK_NOT_AVAILABLE,
        TOO_MANY_LOANS,
        HAS_OVERDUE_LOANS,
        UNPAID_FEES,
        LOAN_OVERDUE,
        RENEWAL_LIMIT_REACHED
    }

    private final Reason reason;

    public LendingRefused(Reason reason) {
        super("Lending refused: " + reason);
        this.reason = reason;
    }

    public Reason reason() { return reason; }
}
```

Look at the imports of all these classes: `java.time`, `java.util`, and
nothing else. The domain model can be compiled, run, and tested with
nothing but the JDK. Keeping it that way is the goal of most
architectures in this book. Some of them — the layered architecture in
Chapter 04 and Entity-Control-Boundary in Chapter 05, as usually built —
let it depend on the database, and the chapters show what that costs.

!!! note "Not the only possible model"
    This is one reasonable model, not the only one. You could make
    `Member` hold its loans and check rules L2 to L4 itself, or keep
    availability on the loan rather than the book. Later chapters
    reshape the model where an architecture suggests it — Chapter 10, for
    example, rebuilds `Loan` from events. The rules stay the same.

## Version zero: no architecture

Before looking at any architecture, here is the use case *borrow a book*
written the quickest way: one Spring web controller that does
everything. Many real applications start like this, and some stay like
this for years.

```java
package com.example.library;

import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import java.sql.Date;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
public class LoanController {
    private final JdbcClient db;
    private final JavaMailSender mail;

    public LoanController(JdbcClient db, JavaMailSender mail) {
        this.db = db;
        this.mail = mail;
    }

    record BorrowRequest(String memberId, String bookId) {}

    @PostMapping("/loans")
    @Transactional
    public ResponseEntity<?> borrow(@RequestBody BorrowRequest request) {
        List<Map<String, Object>> members = db
                .sql("select email, unpaid_fees_cents from members where id = ?")
                .param(request.memberId()).query().listOfRows();
        if (members.isEmpty()) {
            return ResponseEntity.status(404).body("No such member");
        }
        List<Map<String, Object>> books = db
                .sql("select title, on_loan from books where id = ?")
                .param(request.bookId()).query().listOfRows();
        if (books.isEmpty()) {
            return ResponseEntity.status(404).body("No such book");
        }
        if ((Boolean) books.get(0).get("on_loan")) {
            return ResponseEntity.status(409).body("The book is on loan");
        }
        List<Map<String, Object>> loans = db
                .sql("select due_on from loans where member_id = ? and returned_on is null")
                .param(request.memberId()).query().listOfRows();
        if (loans.size() >= 5) {
            return ResponseEntity.status(409).body("Too many loans");
        }
        for (Map<String, Object> loan : loans) {
            if (LocalDate.now().isAfter(((Date) loan.get("due_on")).toLocalDate())) {
                return ResponseEntity.status(409).body("Overdue loans");
            }
        }
        if (((Number) members.get(0).get("unpaid_fees_cents")).longValue() > 500) {
            return ResponseEntity.status(409).body("Unpaid fees");
        }

        String loanId = UUID.randomUUID().toString();
        LocalDate dueOn = LocalDate.now().plusDays(21);
        db.sql("insert into loans (id, member_id, book_id, borrowed_on, due_on, renewals) "
                        + "values (?, ?, ?, ?, ?, 0)")
                .params(loanId, request.memberId(), request.bookId(), LocalDate.now(), dueOn)
                .update();
        db.sql("update books set on_loan = true where id = ?").param(request.bookId()).update();

        var message = new SimpleMailMessage();
        message.setTo((String) members.get(0).get("email"));
        message.setSubject("You borrowed " + books.get(0).get("title"));
        message.setText("Please return it by " + dueOn + ".");
        mail.send(message);

        return ResponseEntity.status(201).body(Map.of("loanId", loanId, "dueOn", dueOn.toString()));
    }
}
```

A few Spring terms appear here, and in many later chapters:

| Code | Meaning |
| --- | --- |
| `@RestController` | This class answers HTTP requests, and the objects it returns are turned into JSON |
| `@PostMapping("/loans")` | This method handles `POST` requests to `/loans` |
| `@RequestBody` | Build this parameter from the JSON in the request |
| `@Transactional` | Run the method in one database transaction: all its changes are saved together, or none are |
| `ResponseEntity` | An HTTP response with a status code and a body |
| `JdbcClient` | Spring's simple way of running SQL statements |

This code is not stupid. It is short, everything is in one place, and a
developer can read it from top to bottom. For a program that will never
change, it would be fine. But look at what is mixed together in this
one method:

| Concern | Where it shows up |
| --- | --- |
| HTTP | `@PostMapping`, `ResponseEntity`, status codes 404, 409, 201 |
| Business rules | The checks for L1 to L4, the 21 days of L5 |
| SQL and the database schema | Four statements, column names, `java.sql.Date` |
| Email | `SimpleMailMessage`, subject and text |
| Time | `LocalDate.now()`, three times |
| Transactions | `@Transactional` |

The domain model from the previous section is not used at all. The
rules are written again, in SQL and in `if` statements, mixed with
everything else. Now consider what it takes to:

- **test rule L3**: start a database, insert a member and an overdue
  loan, and either have a mail server or replace the `JavaMailSender`.
  And the test depends on today's date, because of `LocalDate.now()`;
- **add the self-service machine**: it needs the same rules, but they are
  inside an HTTP method that returns `ResponseEntity`;
- **send confirmations by text message**: edit the method that also holds
  the lending rules;
- **find all rules about lending**: read every controller, every SQL
  statement, and every report.

This is how a big ball of mud begins (Chapter 01). Each of the following
chapters takes this method apart in a different way.

## What an architecture should give us

To compare the architectures fairly, each chapter looks at the same
properties. Chapter 13 collects the answers.

| Property | The question for each architecture |
| --- | --- |
| Location of the rules | Is there one obvious place for a business rule? |
| Testability | Can rules L1 to L7 be tested without a database, a web server, or a mail server? |
| Change impact | How many files does a typical change touch? |
| Entry points | Can a second user interface use the same use cases without copying them? |
| Replaceable technology | Can the database or email service be replaced without touching the rules? |
| Navigation | Can a newcomer guess where a piece of code is? |
| Ceremony | How many classes, interfaces, and mappings does one use case need? |
| Enforcement | Can the build check the architecture's rules? |

## The five change requests

Every architecture chapter ends by answering the same five change
requests. They are typical of what happens to real applications in
their first years.

| Request | What the library asks for | What it tests |
| --- | --- | --- |
| **CR1: a new rule** | Students may have up to ten books on loan instead of five. | Is there one place for a business rule? |
| **CR2: a second entry point** | The self-service machine in the entrance hall should let members borrow books. It runs a small command-line program, not a web browser. | Can the use case be reused without its web code? |
| **CR3: a different channel** | Members who prefer it should get a text message instead of an email. | Can a technical detail change without touching the rules? |
| **CR4: a new feature** | Members can reserve a book that is on loan. A reserved book cannot be renewed, and when it comes back, the member who reserved it is told. | How does a feature that touches several parts fit in? |
| **CR5: a fast read screen** | The "my loans" page shows each loan's title, author, due date, days left, and fee so far, and must load quickly even for members with long histories. | Must reading go through the same model as writing? |

## Summary

- The running example is Brookmere Library's lending system: five use
  cases, seven rules (L1–L7), and three external things — a database,
  an email service, and the clock.
- The rules live in a domain model in plain Java: value objects
  (`Money`, ids), entities (`Member`, `Book`, `Loan`), a domain service
  (`LendingPolicy`), and a domain exception (`LendingRefused`). It
  depends on nothing but the JDK, and never reads the clock itself.
- Version zero puts the whole use case into one web controller. It mixes
  HTTP, rules, SQL, email, time, and transactions, and it ignores the
  domain model.
- Eight properties and five change requests (CR1–CR5) are used to judge
  every architecture that follows.
