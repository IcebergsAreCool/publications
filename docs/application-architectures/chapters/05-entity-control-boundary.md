# 05 — Entity-Control-Boundary

!!! abstract "In short"
    - Entity-Control-Boundary (ECB) sorts the objects that carry out a
      use case into three kinds: *boundaries* talk to the world outside,
      *controls* run the steps of the use case, and *entities* hold the
      long-lived information.
    - It comes from Ivar Jacobson's use-case-driven method (1992), and
      started as a way to analyse use cases. *Robustness analysis* adds
      rules for which kind may talk to which.
    - In Java it lives on as *Boundary-Control-Entity* (BCE): packages
      by business component, each with `boundary`, `control`, and
      `entity` sub-packages.
    - ECB names responsibilities well, but does not say which way the
      dependencies point, uses one word for both incoming and outgoing
      boundaries, and usually lets entities depend on the database.

The layered library of Chapter 04 grouped code by technical role. Every
feature was spread across every layer, and each layer package held
classes for loans, books, and members side by side. Long before layered
Java applications became common, a different tradition organized code
around something else: the *use case*, the goal a user wants to reach.

Entity-Control-Boundary is the architecture of that tradition. This
chapter explains where it came from, how robustness analysis turns use
cases into objects, how it looks in modern Java, and what it leaves open.

## Where it comes from

In 1992, Ivar Jacobson published *Object-Oriented Software Engineering:
A Use Case Driven Approach*, describing the method he had developed at
Ericsson and in his company Objectory. Its central idea is that use
cases — written descriptions of what users do with the system — drive
everything: requirements, design, and tests.

To get from use cases to code, Jacobson sorted the objects of a system
into three kinds. He called them *interface objects*, *control objects*,
and *entity objects*. When the Unified Modeling Language (UML) took over
the idea, "interface" became *boundary*, to avoid confusion with
programming-language interfaces:

| Kind | Responsibility | In the library |
| --- | --- | --- |
| **Boundary** | Everything that touches an *actor* — a person or another system. It turns outside input into requests to the system, and results into output | The loans web API, the self-service screen, the connection to the mail server |
| **Control** | The logic of one use case: the order of its steps, and rules that do not belong to any single entity | "Borrow a book": check the rules, record the loan, send the confirmation |
| **Entity** | Information that lives longer than one use case, and the behaviour tied to it | `Member`, `Book`, `Loan` |

The reasoning behind the split is about change. Jacobson observed that
different kinds of changes hit different kinds of objects. A new screen
layout changes boundaries. A new step in a process changes controls. A
new piece of information changes entities. Separating the three keeps
each kind of change local.

### The symbols

UML gives each kind a small icon, so diagrams can be read at a glance:

| Kind | UML symbol | Read it as |
| --- | --- | --- |
| Boundary | A circle with a short vertical line attached to its left | A wall the outside world touches |
| Control | A circle with an arrowhead on top | Something that runs, a flow |
| Entity | A circle resting on a horizontal line | Something stored, lasting |

This book draws them as labelled boxes instead, but you will meet the
icons in older books and in UML tools.

## Robustness analysis

Jacobson used ECB mainly to *analyse* use cases. Doug Rosenberg and Kendall
Scott made the technique popular in *Use Case Driven Object Modeling with
UML* (1999), as part of the ICONIX process, under the name *robustness
analysis*. You take the text of a use case and draw, for each sentence,
the boundaries, controls, and entities it needs. Doing so exposes gaps:
a step with no control, a noun that is stored but has no entity, an actor
with no boundary.

Robustness analysis adds rules about which objects may communicate:

| From \ To | Actor | Boundary | Control | Entity |
| --- | --- | --- | --- | --- |
| **Actor** | — | yes | no | no |
| **Boundary** | yes | no | yes | no |
| **Control** | no | yes | yes | yes |
| **Entity** | no | no | yes | no |

In words: actors talk only to boundaries; boundaries talk to actors and
controls; controls talk to boundaries, entities, and other controls;
entities talk only to controls. Every path from an actor to stored
information passes through a control.

Here is the robustness diagram for *borrow a book* (Chapter 03):

```mermaid
flowchart LR
    M((Member)) --- LA[Boundary<br/>Loans API]
    LA --> BB[Control<br/>Borrow a book]
    BB --> LR[Control<br/>Lending rules]
    BB --> E1[Entity<br/>Member]
    BB --> E2[Entity<br/>Book]
    BB --> E3[Entity<br/>Loan]
    LR --> E1
    LR --> E3
    BB --> MS[Boundary<br/>Mail server]
    MS --- MAIL((Email service))
```

Walking through the use case text against the diagram:

| Step of the use case | Objects involved |
| --- | --- |
| 1. The actor identifies the member and the book | Member → *Loans API* |
| 2. The system finds the member and the book | *Borrow a book* → *Member*, *Book* |
| 3. The system checks rules L1 to L4 | *Borrow a book* → *Lending rules* → *Member*, *Loan* |
| 4–5. Record the loan, mark the book | *Borrow a book* → *Loan*, *Book* |
| 6. Send a confirmation | *Borrow a book* → *Mail server* → email service |
| 7. Show title and due date | *Borrow a book* → *Loans API* → Member |

If a step has no objects, the analysis is not finished. If an object
appears in no step, it is not needed. That cross-check is what makes the
technique useful, and why it is still taught.

## From analysis to code: Boundary-Control-Entity in Java

The diagrams describe objects, not packages. In the Java enterprise
world, Adam Bien and others turned ECB into a concrete code structure in
the 2000s and 2010s, under the reordered name **Boundary-Control-Entity
(BCE)**:

1. Divide the application first into **business components**, one per
   business area: `lending`, `catalog`, `membership`.
2. Inside each component, create three packages: `boundary`, `control`,
   and `entity`.
3. The **boundary** is the component's front door. In Jakarta EE it is
   usually a JAX-RS resource that also defines the transaction. Other
   components and the outside world call only the boundary.
4. **Controls** hold logic that is too big for the boundary or shared
   between boundaries. Many small components have none.
5. **Entities** are JPA entities, ideally with behaviour.

That first step is an important difference from the layered
architecture: the top-level packages name business areas, not technical
roles. A newcomer looking for lending code finds a package called
`lending`.

## The library, built with BCE

This chapter uses Jakarta EE, the standard Java enterprise platform,
because that is where BCE grew up. The ideas would look the same with
Spring.

```text
com.example.library
├── lending/
│   ├── boundary/
│   │   ├── LoansResource.java       JAX-RS endpoint, transaction boundary
│   │   ├── BorrowRequest.java
│   │   ├── LoanResponse.java
│   │   ├── LendingRefusedMapper.java
│   │   └── ConfirmationMailer.java  boundary to the mail server
│   ├── control/
│   │   ├── Lending.java             the "borrow a book" control
│   │   ├── LendingRules.java        rules L1–L4
│   │   ├── LendingRefused.java
│   │   └── ClockProducer.java
│   └── entity/
│       └── Loan.java
├── catalog/
│   └── entity/
│       └── Book.java
└── membership/
    └── entity/
        └── Member.java
```

A few Jakarta EE annotations appear in the code:

| Annotation | From | Meaning |
| --- | --- | --- |
| `@Path("loans")` | JAX-RS (`jakarta.ws.rs`) | This class answers HTTP requests to `/loans` |
| `@POST`, `@Consumes`, `@Produces` | JAX-RS | Handle `POST`; read and write JSON |
| `@Inject` | CDI (`jakarta.inject`) | The container sets this field to a suitable object |
| `@RequestScoped`, `@ApplicationScoped` | CDI | Create the object per request, or once for the application |
| `@Produces` (CDI) | CDI (`jakarta.enterprise.inject`) | This method creates objects for injection. Not the JAX-RS `@Produces` |
| `@Transactional` | Jakarta Transactions | Run the call in one transaction |
| `@PersistenceContext` | JPA | The container sets this field to an `EntityManager`, JPA's interface to the database |

### Entities

BCE entities are JPA entities, and in good BCE code they carry
behaviour. The `Loan` knows when it is due and whether it is overdue. A
*named query*, declared on the entity, finds a member's active loans:

```java
package com.example.library.lending.entity;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.NamedQuery;
import jakarta.persistence.Table;

import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "loans")
@NamedQuery(name = Loan.ACTIVE_BY_MEMBER,
        query = "SELECT l FROM Loan l WHERE l.memberId = :memberId AND l.returnedOn IS NULL")
public class Loan {
    public static final String ACTIVE_BY_MEMBER = "Loan.activeByMember";
    static final int LOAN_DAYS = 21;

    @Id
    private String id;
    private String memberId;
    private String bookId;
    private LocalDate borrowedOn;
    private LocalDate dueOn;
    private int renewals;
    private LocalDate returnedOn;

    protected Loan() {
        // for JPA
    }

    public Loan(String bookId, String memberId, LocalDate today) {
        this.id = UUID.randomUUID().toString();
        this.bookId = bookId;
        this.memberId = memberId;
        this.borrowedOn = today;
        this.dueOn = today.plusDays(LOAN_DAYS);
    }

    public boolean isOverdue(LocalDate today) {
        return returnedOn == null && today.isAfter(dueOn);
    }

    public String getId() { return id; }
    public String getMemberId() { return memberId; }
    public String getBookId() { return bookId; }
    public LocalDate getDueOn() { return dueOn; }
    public int getRenewals() { return renewals; }
}
```

JPA needs a constructor without parameters, but it may be `protected`,
so application code cannot create a half-empty loan. The public
constructor applies rule L5.

`Book` and `Member` belong to other components, each in its own `entity`
package:

```java
package com.example.library.catalog.entity;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "books")
public class Book {
    @Id
    private String id;
    private String title;
    private boolean onLoan;

    protected Book() {
    }

    public void lend() {
        if (onLoan) {
            throw new IllegalStateException("Book " + id + " is already on loan");
        }
        onLoan = true;
    }

    public String getId() { return id; }
    public String getTitle() { return title; }
    public boolean isOnLoan() { return onLoan; }
}
```

```java
package com.example.library.membership.entity;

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

    protected Member() {
    }

    public String getId() { return id; }
    public String getName() { return name; }
    public String getEmail() { return email; }
    public long getUnpaidFeesCents() { return unpaidFeesCents; }
}
```

### Controls

The rules L1 to L4 need the member, the book, and the active loans
together, so they go into a control. This one has no dependencies at
all, which will make it easy to test:

```java
package com.example.library.lending.control;

import com.example.library.catalog.entity.Book;
import com.example.library.lending.entity.Loan;
import com.example.library.membership.entity.Member;

import java.time.LocalDate;
import java.util.List;

public class LendingRules {
    static final int MAX_ACTIVE_LOANS = 5;
    static final long FEE_LIMIT_CENTS = 500;

    public void checkCanBorrow(Member member, Book book, List<Loan> activeLoans, LocalDate today) {
        if (book.isOnLoan()) {
            throw new LendingRefused("BOOK_NOT_AVAILABLE");
        }
        if (activeLoans.size() >= MAX_ACTIVE_LOANS) {
            throw new LendingRefused("TOO_MANY_LOANS");
        }
        if (activeLoans.stream().anyMatch(loan -> loan.isOverdue(today))) {
            throw new LendingRefused("HAS_OVERDUE_LOANS");
        }
        if (member.getUnpaidFeesCents() > FEE_LIMIT_CENTS) {
            throw new LendingRefused("UNPAID_FEES");
        }
    }
}
```

```java
package com.example.library.lending.control;

public class LendingRefused extends RuntimeException {
    private final String reason;

    public LendingRefused(String reason) {
        super("Lending refused: " + reason);
        this.reason = reason;
    }

    public String reason() { return reason; }
}
```

The control for the use case runs the steps. It uses JPA's
`EntityManager` directly to find and store entities — in BCE, a separate
repository class is optional, and often left out:

```java
package com.example.library.lending.control;

import com.example.library.catalog.entity.Book;
import com.example.library.lending.boundary.ConfirmationMailer;
import com.example.library.lending.entity.Loan;
import com.example.library.membership.entity.Member;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import jakarta.ws.rs.NotFoundException;

import java.time.Clock;
import java.time.LocalDate;
import java.util.List;

@ApplicationScoped
public class Lending {
    @PersistenceContext
    EntityManager em;
    @Inject
    LendingRules rules;
    @Inject
    ConfirmationMailer mailer;
    @Inject
    Clock clock;

    public Loan borrow(String memberId, String bookId) {
        LocalDate today = LocalDate.now(clock);
        Member member = em.find(Member.class, memberId);
        Book book = em.find(Book.class, bookId);
        if (member == null || book == null) {
            throw new NotFoundException("Unknown member or book");
        }
        List<Loan> active = em.createNamedQuery(Loan.ACTIVE_BY_MEMBER, Loan.class)
                .setParameter("memberId", memberId)
                .getResultList();

        rules.checkCanBorrow(member, book, active, today);

        Loan loan = new Loan(bookId, memberId, today);
        em.persist(loan);
        book.lend();
        mailer.loanConfirmed(member.getEmail(), book.getTitle(), loan.getDueOn());
        return loan;
    }
}
```

A small CDI producer supplies the clock, so tests can replace it:

```java
package com.example.library.lending.control;

import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.inject.Produces;

import java.time.Clock;

@ApplicationScoped
public class ClockProducer {
    @Produces
    Clock clock() {
        return Clock.systemDefaultZone();
    }
}
```

### Boundaries

The boundary toward the members is a JAX-RS resource. In BCE it is also
the *transaction boundary*: everything the control does in one call is
saved together, or not at all.

```java
package com.example.library.lending.boundary;

import com.example.library.lending.control.Lending;
import com.example.library.lending.entity.Loan;
import jakarta.enterprise.context.RequestScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;

@Path("loans")
@RequestScoped
@Transactional
@Consumes(MediaType.APPLICATION_JSON)
@Produces(MediaType.APPLICATION_JSON)
public class LoansResource {
    @Inject
    Lending lending;

    @POST
    public Response borrow(BorrowRequest request) {
        Loan loan = lending.borrow(request.memberId(), request.bookId());
        return Response.status(Response.Status.CREATED)
                .entity(new LoanResponse(loan.getId(), loan.getDueOn().toString()))
                .build();
    }
}
```

```java
package com.example.library.lending.boundary;

public record BorrowRequest(String memberId, String bookId) {}
```

```java
package com.example.library.lending.boundary;

public record LoanResponse(String loanId, String dueOn) {}
```

An *exception mapper* turns a refusal into the HTTP status 409
(Conflict). `@Provider` tells JAX-RS to use it for every resource:

```java
package com.example.library.lending.boundary;

import com.example.library.lending.control.LendingRefused;
import jakarta.ws.rs.core.Response;
import jakarta.ws.rs.ext.ExceptionMapper;
import jakarta.ws.rs.ext.Provider;

import java.util.Map;

@Provider
public class LendingRefusedMapper implements ExceptionMapper<LendingRefused> {
    @Override
    public Response toResponse(LendingRefused e) {
        return Response.status(Response.Status.CONFLICT)
                .entity(Map.of("reason", e.reason()))
                .build();
    }
}
```

The boundary toward the mail server follows Jacobson's definition: it
is the object that talks to an external system. It uses Jakarta Mail and
a mail session that the application server provides:

```java
package com.example.library.lending.boundary;

import jakarta.annotation.Resource;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.mail.Message;
import jakarta.mail.MessagingException;
import jakarta.mail.Session;
import jakarta.mail.Transport;
import jakarta.mail.internet.InternetAddress;
import jakarta.mail.internet.MimeMessage;

import java.time.LocalDate;

@ApplicationScoped
public class ConfirmationMailer {
    @Resource(lookup = "mail/brookmere")
    Session mailSession;

    public void loanConfirmed(String email, String title, LocalDate dueOn) {
        try {
            var message = new MimeMessage(mailSession);
            message.setFrom(new InternetAddress("loans@brookmere-library.example"));
            message.setRecipients(Message.RecipientType.TO, email);
            message.setSubject("You borrowed " + title);
            message.setText("Please return it by " + dueOn + ".");
            Transport.send(message);
        } catch (MessagingException e) {
            throw new IllegalStateException("Could not send confirmation", e);
        }
    }
}
```

### One request through the components

```mermaid
sequenceDiagram
    participant C as Client
    participant B as LoansResource<br/>(boundary)
    participant L as Lending<br/>(control)
    participant R as LendingRules<br/>(control)
    participant E as Entities via<br/>EntityManager
    participant M as ConfirmationMailer<br/>(boundary)
    C->>B: POST /loans
    Note over B: transaction begins
    B->>L: borrow(memberId, bookId)
    L->>E: find Member and Book, query active loans
    L->>R: checkCanBorrow(…)
    L->>E: persist(Loan), book.lend()
    L->>M: loanConfirmed(…)
    L-->>B: Loan
    Note over B: transaction commits
    B-->>C: 201 Created
```

## What ECB gets right

Compared with the layered library, several things are better:

- **The top-level structure speaks the business.** `lending`, `catalog`,
  and `membership` are the words librarians use.
- **The use case has a home.** `Lending.borrow` is the use case, step by
  step, in one method. The rules L1 to L4 sit in one class that depends
  on nothing but entities.
- **Each component has a front door.** Other code is supposed to come in
  through the boundary.
- **Entities carry behaviour.** `Loan` applies L5 itself and knows when
  it is overdue; `Book` refuses to be lent twice.
- **Analysis and code use the same words.** The robustness diagram, the
  use case text, and the packages all say *boundary*, *control*,
  *entity*.

## What ECB leaves open

ECB was designed as an analysis technique: a way to find the objects a
use case needs. As an architecture for code, it leaves several
important questions unanswered, and the code above shows each of them.

### Which way do the dependencies point?

ECB says which objects *communicate*. It does not say which way the
*source-code* dependencies point. In the code above, the control
`Lending` imports the boundary `ConfirmationMailer`, and the boundary
`LoansResource` imports the control `Lending`. So the packages depend on
each other in a cycle:

```mermaid
flowchart LR
    B[lending.boundary] --> C[lending.control]
    C --> B
    C --> E[lending.entity]
    C --> CE[catalog.entity]
    C --> ME[membership.entity]
    E --> JPA[jakarta.persistence]
    CE --> JPA
    ME --> JPA
    C --> JPA
    B --> MAIL[jakarta.mail]
```

The control depends on the mail technology, through a concrete boundary
class. Nothing in ECB forbids it; the robustness diagram even draws the
arrow from the control to the mail boundary. You could add an interface
for the mail boundary, owned by the control — but that is dependency
inversion (Chapter 02), and ECB does not ask for it.

### One word for two directions

*Boundary* covers both `LoansResource`, which the outside world calls,
and `ConfirmationMailer`, which calls the outside world. These are
opposites. The first must check who is calling and turn requests into
calls; the second must hide a technology, and deal with its failures.
ECB gives both the same label, so the difference has to be rediscovered
in every review.

### Entities that know the database

BCE entities are JPA entities. The business information is shaped by
the persistence technology: a protected no-argument constructor, string
ids, annotations, and lazy loading behaviour that can surprise the
business code. The control uses `EntityManager` directly, so its logic
cannot run without JPA.

### Where does wiring happen?

ECB says nothing about where objects are created and connected. In
Jakarta EE that is the CDI container, configured by annotations spread
over every class. That works, but there is no single place that shows
which implementations are in use.

### What may a component see of another?

`Lending` loads `Book` and `Member` entities from the other components
directly, and `book.lend()` changes a catalog entity from inside the
lending component. BCE's rule that components are entered through their
boundary is a convention; entities are public classes, and nothing stops
other components from using them. Chapter 11 shows how a modular
monolith enforces such rules.

## Testing

The class with the rules depends only on entities, so it can be tested
in plain JUnit. JPA entities have protected constructors here, so the
test builds them through a small helper, or with test constructors
added for the purpose — a typical friction of JPA entities in tests.
Here the test uses a `Loan`, which has a public constructor, and Mockito
for the other two:

```java
package com.example.library.lending.control;

import com.example.library.catalog.entity.Book;
import com.example.library.lending.entity.Loan;
import com.example.library.membership.entity.Member;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;

class LendingRulesTest {
    LendingRules rules = new LendingRules();

    @Test
    void refusesMembersWithAnOverdueLoan() {
        var member = mock(Member.class);
        var book = mock(Book.class);
        var overdue = new Loan("B-1", "M-17", LocalDate.of(2027, 1, 1));   // due 22 January

        assertThatThrownBy(() -> rules.checkCanBorrow(member, book, List.of(overdue),
                LocalDate.of(2027, 2, 1)))
                .isInstanceOf(LendingRefused.class)
                .hasMessageContaining("HAS_OVERDUE_LOANS");
    }
}
```

The use-case control `Lending` is a different matter. It needs an
`EntityManager`, a mail session, and a container to inject them. BCE
practitioners usually test it through the boundary with *system tests*:
the application runs in a container with a real database, and the test
sends HTTP requests. Those tests are valuable, but slow, and they test
rules L1 to L4 only indirectly.

## ECB is not MVC

Because both have three parts, ECB is often confused with
Model-View-Controller (Chapter 12). They are different ideas:

| | ECB | MVC |
| --- | --- | --- |
| Scope | The whole application, organized around use cases | The user interface |
| "Controller" or "control" | Runs a use case; independent of any user interface | Receives user input for one view and updates the model |
| Boundary versus view | Any connection to an actor, including other systems | Only what the user sees |
| Entity versus model | Long-lived business information | Whatever data the view shows; often a view model |

An application can use both: an MVC web interface is a boundary, and its
controller calls an ECB control.

## The five change requests

| Request | What changes in the BCE library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | A `type` field on `Member`; the limit check in `LendingRules` | One place, as long as the rules stay in `LendingRules` |
| **CR2** Self-service machine | A new boundary that calls `Lending.borrow`. The transaction annotation must be repeated there, because it lives on the JAX-RS boundary | Works; transaction handling and error mapping are duplicated |
| **CR3** Text messages instead of email | A new `ConfirmationTexter` boundary; `Lending` must choose between them | The control changes for a technical reason, because it depends on concrete boundaries |
| **CR4** Reservations | A `Reservation` entity and control in `lending`, or a new `reservations` component; `Lending` and the renewal control check reservations; the return control triggers a notification | Fits the component structure; cross-component access to entities grows |
| **CR5** Fast "my loans" screen | A query in a control, returning records instead of entities | Simple; BCE does not fight it |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| Use cases are explicit, from analysis to code | No rule for the direction of dependencies; cycles between boundary and control are normal |
| Packages by business component first, so features are easy to find | "Boundary" mixes incoming and outgoing connections |
| Robustness analysis checks use-case text for completeness | Entities are persistence objects; controls use JPA directly |
| Light: few concepts, little extra code, fits Jakarta EE naturally | Component boundaries are conventions; entities are shared freely |
| Rules can be kept in dependency-free controls | No composition root; wiring is spread over annotations |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| ECB read as MVC | "Control" classes that handle HTTP input | Keep HTTP in the boundary; controls know nothing about protocols |
| All logic in the boundary | A JAX-RS resource with fifty lines of rules | Move rules into controls or entities once they are more than trivial |
| Empty entities | JPA classes with getters and setters only, and every rule in controls | Give entities the behaviour that depends only on their own data |
| Controls that call each other in long chains | `Lending` → `Fees` → `Members` → `Lending` | One control per use case; shared rules in small, dependency-free classes |
| Reaching into other components | `em.find(Book.class, …)` from any component | Call the other component's boundary, or see Chapter 11 |

## When to use it

Use ECB when:

- you work from **use cases**, and want analysis and code to share one
  vocabulary — robustness analysis remains one of the quickest ways to
  test a use case for completeness;
- you build a **Jakarta EE** application of small to medium size, where
  BCE packaging is the established convention;
- the application has **one main way in** and few external systems, so
  the gaps in dependency direction matter little.

Consider moving on when:

- controls start to depend on several external technologies, and tests
  need them all;
- a second or third entry point appears, and transaction and error
  handling get copied between boundaries;
- components start to use each other's entities freely.

The next chapter shows hexagonal architecture, which grew from the same
use-case tradition and answers exactly the questions ECB leaves open.
Chapter 13 shows how an ECB analysis maps onto it.

## Summary

- ECB sorts the objects of each use case into boundaries (contact with
  actors), controls (use-case logic), and entities (lasting information).
- Robustness analysis uses ECB to check use cases: actors talk to
  boundaries, boundaries to controls, controls to entities and
  boundaries.
- In Java, BCE packages the code by business component first, with
  `boundary`, `control`, and `entity` inside each.
- ECB puts use cases at the center and groups code by business area,
  which the layered architecture does not.
- It does not fix the direction of dependencies, uses one word for
  incoming and outgoing boundaries, has no composition root, and lets
  entities depend on persistence. Those gaps are what the architectures
  in Part III close.
