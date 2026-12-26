# 08 — Clean architecture

!!! abstract "In short"
    - Clean architecture, described by Robert C. Martin in 2012, combines
      hexagonal, onion, and ECB ideas into four rings: **entities**,
      **use cases**, **interface adapters**, and **frameworks and
      drivers**.
    - Its single rule is the **dependency rule**: source code may only
      depend on rings further in. Nothing in an inner ring may name
      anything in an outer ring.
    - It is more specific than its predecessors about how a use case
      talks to the outside: an *input boundary* receives a *request
      model*, an *interactor* runs the use case, and an *output
      boundary* hands a *response model* to a *presenter*.
    - The extra types buy strict separation, especially of presentation.
      Many teams adopt the dependency rule fully and the rest of the
      ceremony selectively.

By now the library has seen two architectures that put the domain in the
middle. The hexagon structured the border; the onion structured the
inside. Both left the presentation of results to the driving adapter:
the web controller received a receipt and turned it into JSON, and the
kiosk turned the same receipt into a sentence.

Clean architecture adds a rule for that too, and gives every part of the
journey from request to response a name. This chapter builds the library
the clean way, then weighs which of its parts are worth their cost.

## Where it comes from

Robert C. Martin — "Uncle Bob" — published a blog post called *The Clean
Architecture* in 2012, and a book, *Clean Architecture*, in 2017. He did
not claim to have invented something new. His post listed the
architectures it drew from: hexagonal architecture, onion architecture,
Entity-Control-Boundary, DCI (Chapter 12), and his own idea of
*screaming architecture*. He observed that they all had the same
objective — separation of concerns, by dividing software into layers
with business rules at the center — and tried to combine them into one
picture with one rule.

Martin had also formulated the dependency inversion principle in the
1990s (Chapter 02). Clean architecture applies it at the scale of the
whole application.

## The idea

```mermaid
flowchart TB
    subgraph FD["Frameworks and drivers: web framework, database, devices, external interfaces"]
        subgraph IA["Interface adapters: controllers, presenters, gateways"]
            subgraph UC["Use cases: application business rules"]
                E["Entities<br/>enterprise business rules"]
            end
        end
    end
```

| Ring | Martin's description | In the library |
| --- | --- | --- |
| **Entities** | Enterprise-wide business rules: objects and functions that would be valid even if this application did not exist | `Member`, `Book`, `Loan`, `Money`, `LendingPolicy` |
| **Use cases** | Application-specific business rules: the steps of each use case, and the interfaces they need | `BorrowBookInteractor`, its boundaries and models, the gateway interfaces |
| **Interface adapters** | Convert data between the form the use cases need and the form an outer agent needs | Web controller, presenter, view model, SQL gateways, email notifier |
| **Frameworks and drivers** | Tools: the web framework, the database, the mail server | Spring, PostgreSQL, the configuration and main class |

### The dependency rule

> Source code dependencies can only point inwards. Nothing in an inner
> circle can know anything at all about something in an outer circle.

That includes names. An entity must not mention a use case's class; a
use case must not mention a controller, a SQL table, or a framework
annotation. Data that crosses a ring boundary inward or outward must be
in a form the inner ring defines.

Martin uses *entities* in a broader sense than JPA does. An entity in
clean architecture is any object or function that captures a business
rule independent of this application. If the library had several
applications — lending, purchasing, events — the rule "a late return
costs €0.50 a day" would be shared by all of them. That is what makes it
an *enterprise* rule.

### Crossing a boundary

The part of clean architecture that goes furthest beyond its
predecessors is the detail of how a request crosses from the outside to
a use case and back:

```mermaid
flowchart LR
    C[Controller] --> IB([Input boundary<br/>interface])
    I[Interactor] -. implements .-> IB
    I --> OB([Output boundary<br/>interface])
    P[Presenter] -. implements .-> OB
    P --> VM[View model]
    V[View] --> VM
```

| Part | Ring | Role |
| --- | --- | --- |
| **Controller** | Interface adapters | Takes input from the outside, packs it into a request model, and calls the input boundary |
| **Request model** | Use cases | Plain data: the input of the use case, in simple types |
| **Input boundary** | Use cases | Interface the controller calls; the use case's API |
| **Interactor** | Use cases | Implements the input boundary; runs the use case using entities and gateways |
| **Gateway** | Use cases (interface), interface adapters (implementation) | Access to data and external systems — the driven ports of the hexagon |
| **Output boundary** | Use cases | Interface the interactor calls with the result |
| **Response model** | Use cases | Plain data: the output of the use case |
| **Presenter** | Interface adapters | Implements the output boundary; turns the response model into a view model |
| **View model** | Interface adapters | Data ready for display: formatted strings, flags, status codes |
| **View** | Frameworks and drivers | Shows the view model; as dumb as possible |

The interesting arrow is from the interactor to the output boundary. The
flow of control goes controller → interactor → presenter, from outside
in and back out. But the presenter is called through an interface that
the use-case ring owns, so the source-code dependency still points
inward. It is dependency inversion again, used this time for the
*return* path.

Why go to this trouble? Because presentation has rules of its own: how
a date is formatted, what message a refusal shows, which HTTP status to
send. Martin wants these out of the controller, which should only
translate input, and out of the view, which should only display. The
presenter is the one place for them. The pattern behind it is called
*Humble Object*: separate the hard-to-test part (the view, the
framework) from the easy-to-test part (the presenter), and make the
hard part so simple that it hardly needs testing.

## The library, built the clean way

Clean architecture suggests that the top level of the code should
*scream* what the application does — "lending library!" — rather than
which framework it uses. Martin calls this *screaming architecture*.
The use cases get a package each:

```text
com.example.library
├── entities/                         Chapter 03's classes, including LendingPolicy
├── usecases/
│   ├── borrowbook/
│   │   ├── BorrowBookInputBoundary.java
│   │   ├── BorrowBookRequest.java
│   │   ├── BorrowBookInteractor.java
│   │   ├── BorrowBookOutputBoundary.java
│   │   └── BorrowBookResponse.java
│   ├── returnbook/                   …
│   ├── renewloan/                    …
│   └── gateways/
│       ├── MemberGateway.java, BookGateway.java, LoanGateway.java
│       └── Notifier.java
├── adapters/
│   ├── web/                          BorrowBookController, BorrowBookPresenter, BorrowBookViewModel
│   ├── persistence/                  JdbcMemberGateway, JdbcBookGateway, JdbcLoanGateway
│   └── mail/                         EmailNotifier
└── main/                             LibraryConfiguration, LibraryApplication
```

### Entities

The `entities` package holds the domain model of Chapter 03 unchanged,
including `LendingPolicy`. In clean architecture there is no separate
ring for domain services; a rule that spans several entities is still
an enterprise business rule.

### The use case

The request model and response model are plain records of simple types.
The request model carries strings, not `MemberId` objects, because it is
built by a controller that should not need to know the entities:

```java
package com.example.library.usecases.borrowbook;

public record BorrowBookRequest(String memberId, String bookId) {}
```

```java
package com.example.library.usecases.borrowbook;

import java.time.LocalDate;

public record BorrowBookResponse(String loanId, String title, LocalDate dueOn) {}
```

The input boundary is the use case's API. It receives the request model
and the output boundary to which the result should go:

```java
package com.example.library.usecases.borrowbook;

public interface BorrowBookInputBoundary {
    void borrow(BorrowBookRequest request, BorrowBookOutputBoundary output);
}
```

The output boundary lists every possible outcome as a method. The return
type is `void`: the interactor does not *return* its result, it *hands
it on*.

```java
package com.example.library.usecases.borrowbook;

import com.example.library.entities.LendingRefused;

public interface BorrowBookOutputBoundary {
    void loanCreated(BorrowBookResponse response);

    void refused(LendingRefused.Reason reason);

    void notFound(String what);
}
```

`refused` passes the `Reason` enum from the entities ring. A strict
reading of clean architecture would map it to an enum of the use case,
so that no entity type crosses the boundary. An enum is a plain value,
not an entity with behaviour, so most teams allow it. This is the kind of
decision clean architecture forces you to make explicitly.

The gateways are the use cases' view of storage and notification — the
driven ports of Chapter 06 under another name:

```java
package com.example.library.usecases.gateways;

import com.example.library.entities.Member;
import com.example.library.entities.MemberId;

import java.util.Optional;

public interface MemberGateway {
    Optional<Member> findById(MemberId id);
}
```

```java
package com.example.library.usecases.gateways;

import com.example.library.entities.Book;
import com.example.library.entities.BookId;

import java.util.Optional;

public interface BookGateway {
    Optional<Book> findById(BookId id);
    void save(Book book);
}
```

```java
package com.example.library.usecases.gateways;

import com.example.library.entities.Loan;
import com.example.library.entities.MemberId;

import java.util.List;

public interface LoanGateway {
    List<Loan> findActiveByMember(MemberId memberId);
    void save(Loan loan);
}
```

```java
package com.example.library.usecases.gateways;

import com.example.library.entities.Book;
import com.example.library.entities.Loan;
import com.example.library.entities.Member;

public interface Notifier {
    void loanConfirmed(Member member, Book book, Loan loan);
}
```

The interactor runs the use case. Compare it with `BorrowBookService` in
Chapter 06: the steps are the same, but every outcome — success, refusal,
not found — goes to the output boundary instead of being returned or
thrown:

```java
package com.example.library.usecases.borrowbook;

import com.example.library.entities.*;
import com.example.library.usecases.gateways.BookGateway;
import com.example.library.usecases.gateways.LoanGateway;
import com.example.library.usecases.gateways.MemberGateway;
import com.example.library.usecases.gateways.Notifier;

import java.time.Clock;
import java.time.LocalDate;
import java.util.Optional;

public final class BorrowBookInteractor implements BorrowBookInputBoundary {
    private final MemberGateway members;
    private final BookGateway books;
    private final LoanGateway loans;
    private final Notifier notifier;
    private final Clock clock;
    private final LendingPolicy policy = new LendingPolicy();

    public BorrowBookInteractor(MemberGateway members, BookGateway books, LoanGateway loans,
                                Notifier notifier, Clock clock) {
        this.members = members;
        this.books = books;
        this.loans = loans;
        this.notifier = notifier;
        this.clock = clock;
    }

    @Override
    public void borrow(BorrowBookRequest request, BorrowBookOutputBoundary output) {
        LocalDate today = LocalDate.now(clock);
        Optional<Member> member = members.findById(new MemberId(request.memberId()));
        if (member.isEmpty()) {
            output.notFound("member");
            return;
        }
        Optional<Book> book = books.findById(new BookId(request.bookId()));
        if (book.isEmpty()) {
            output.notFound("book");
            return;
        }
        try {
            policy.checkCanBorrow(member.get(), book.get(),
                    loans.findActiveByMember(member.get().id()), today);
        } catch (LendingRefused refusal) {
            output.refused(refusal.reason());
            return;
        }

        Loan loan = Loan.start(book.get().id(), member.get().id(), today);
        book.get().lend();
        books.save(book.get());
        loans.save(loan);
        notifier.loanConfirmed(member.get(), book.get(), loan);

        output.loanCreated(new BorrowBookResponse(loan.id().value(), book.get().title(), loan.dueOn()));
    }
}
```

### The presenter and the view model

The presenter implements the output boundary for the web. It decides
everything about how the result is shown: the HTTP status, the wording
of each refusal, and how the due date is written. It produces a view
model — data so ready for display that the "view" only has to send it:

```java
package com.example.library.adapters.web;

public record BorrowBookViewModel(int status, String message, String loanId, String dueOn) {}
```

```java
package com.example.library.adapters.web;

import com.example.library.entities.LendingRefused;
import com.example.library.usecases.borrowbook.BorrowBookOutputBoundary;
import com.example.library.usecases.borrowbook.BorrowBookResponse;

import java.time.format.DateTimeFormatter;
import java.util.Locale;

public class BorrowBookPresenter implements BorrowBookOutputBoundary {
    private static final DateTimeFormatter DATE =
            DateTimeFormatter.ofPattern("d MMMM uuuu", Locale.ENGLISH);
    private BorrowBookViewModel viewModel;

    @Override
    public void loanCreated(BorrowBookResponse response) {
        String due = DATE.format(response.dueOn());
        viewModel = new BorrowBookViewModel(201,
                "Enjoy " + response.title() + "! Please return it by " + due + ".",
                response.loanId(), due);
    }

    @Override
    public void refused(LendingRefused.Reason reason) {
        String message = switch (reason) {
            case BOOK_NOT_AVAILABLE -> "This book is already on loan.";
            case TOO_MANY_LOANS -> "You already have five books on loan.";
            case HAS_OVERDUE_LOANS -> "Please return your overdue books first.";
            case UNPAID_FEES -> "Please pay your outstanding fees first.";
            case LOAN_OVERDUE, RENEWAL_LIMIT_REACHED -> "This loan cannot be changed.";
        };
        viewModel = new BorrowBookViewModel(409, message, null, null);
    }

    @Override
    public void notFound(String what) {
        viewModel = new BorrowBookViewModel(404, "Unknown " + what + ".", null, null);
    }

    public BorrowBookViewModel viewModel() {
        return viewModel;
    }
}
```

### The controller

The controller does only what its name says: it translates the HTTP
request into a request model, creates a presenter for this request, and
calls the input boundary. Afterwards it sends whatever the presenter
prepared:

```java
package com.example.library.adapters.web;

import com.example.library.usecases.borrowbook.BorrowBookInputBoundary;
import com.example.library.usecases.borrowbook.BorrowBookRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class BorrowBookController {
    private final BorrowBookInputBoundary borrowBook;

    public BorrowBookController(BorrowBookInputBoundary borrowBook) {
        this.borrowBook = borrowBook;
    }

    record BorrowForm(String memberId, String bookId) {}

    @PostMapping("/loans")
    ResponseEntity<BorrowBookViewModel> borrow(@RequestBody BorrowForm form) {
        var presenter = new BorrowBookPresenter();
        borrowBook.borrow(new BorrowBookRequest(form.memberId(), form.bookId()), presenter);
        var viewModel = presenter.viewModel();
        return ResponseEntity.status(viewModel.status()).body(viewModel);
    }
}
```

A new presenter is created for every request, so two requests running at
the same time never share a view model. In Martin's original drawing the
interactor receives its presenter once, through its constructor. For a
web application, where each request needs its own, passing the output
boundary as a parameter is the common adaptation.

Here the "view" is Spring's JSON conversion, which turns the view model
into the response body without any logic. For an HTML page, a template
would play that role.

The persistence and mail adapters are those of Chapter 06, implementing
gateways instead of ports. The configuration in `main` creates the
interactor and the adapters with `@Bean` methods. Martin calls the main
component the dirtiest of all: it depends on everything, so that nothing
else has to.

### One request, clean

```mermaid
sequenceDiagram
    participant C as Client
    participant CT as BorrowBookController
    participant I as BorrowBookInteractor
    participant G as Gateways
    participant P as BorrowBookPresenter
    C->>CT: POST /loans
    CT->>CT: new BorrowBookPresenter()
    CT->>I: borrow(BorrowBookRequest, presenter)
    I->>G: findById, findActiveByMember
    I->>I: LendingPolicy, Loan.start, book.lend
    I->>G: save(book), save(loan)
    I->>P: loanCreated(BorrowBookResponse)
    P->>P: format date and message
    CT->>P: viewModel()
    CT-->>C: 201, view model as JSON
```

## Testing

The interactor is tested with fake gateways, as in Chapter 06, and with
a presenter that only records what it was told. There are no exceptions
to catch and nothing is returned; the test checks what reached the
output boundary:

```java
package com.example.library.usecases.borrowbook;

import com.example.library.entities.*;
import com.example.library.usecases.gateways.BookGateway;
import com.example.library.usecases.gateways.LoanGateway;
import com.example.library.usecases.gateways.MemberGateway;
import com.example.library.usecases.gateways.Notifier;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.*;

import static org.assertj.core.api.Assertions.assertThat;

class BorrowBookInteractorTest {

    static class Library implements MemberGateway, BookGateway, LoanGateway, Notifier {
        final Map<MemberId, Member> members = new HashMap<>();
        final Map<BookId, Book> books = new HashMap<>();
        final List<Loan> loans = new ArrayList<>();

        public Optional<Member> findById(MemberId id) { return Optional.ofNullable(members.get(id)); }
        public Optional<Book> findById(BookId id) { return Optional.ofNullable(books.get(id)); }
        public void save(Book book) { books.put(book.id(), book); }
        public void save(Loan loan) { loans.add(loan); }
        public List<Loan> findActiveByMember(MemberId id) {
            return loans.stream().filter(l -> l.memberId().equals(id) && l.isActive()).toList();
        }
        public void loanConfirmed(Member member, Book book, Loan loan) {}
    }

    static class RecordingOutput implements BorrowBookOutputBoundary {
        final List<String> events = new ArrayList<>();
        public void loanCreated(BorrowBookResponse response) { events.add("created, due " + response.dueOn()); }
        public void refused(LendingRefused.Reason reason) { events.add("refused: " + reason); }
        public void notFound(String what) { events.add("not found: " + what); }
    }

    Library library = new Library();
    RecordingOutput output = new RecordingOutput();
    BorrowBookInteractor interactor = new BorrowBookInteractor(library, library, library, library,
            Clock.fixed(Instant.parse("2027-03-01T10:00:00Z"), ZoneOffset.UTC));

    {
        var robin = new Member(new MemberId("M-17"), "Robin Lee", "robin@example.org", Money.ZERO);
        library.members.put(robin.id(), robin);
        var book = new Book(new BookId("B-204"), "The Left Hand of Darkness", false);
        library.books.put(book.id(), book);
    }

    @Test
    void presentsTheNewLoan() {
        interactor.borrow(new BorrowBookRequest("M-17", "B-204"), output);
        assertThat(output.events).containsExactly("created, due 2027-03-22");
    }

    @Test
    void presentsARefusalForMembersWithHighFees() {
        library.members.get(new MemberId("M-17")).charge(Money.cents(550));
        interactor.borrow(new BorrowBookRequest("M-17", "B-204"), output);
        assertThat(output.events).containsExactly("refused: UNPAID_FEES");
    }

    @Test
    void presentsUnknownBooks() {
        interactor.borrow(new BorrowBookRequest("M-17", "B-999"), output);
        assertThat(output.events).containsExactly("not found: book");
    }
}
```

The presenter has its own tests, and they need no use case, no Spring,
and no HTTP: give it a response model, and check the view model. That
is where "22 March 2027" and the wording of every refusal are tested.

## Checking the dependency rule

The four rings are a stack, so ArchUnit's layered-architecture rule can
express the dependency rule directly: each ring may only be used by the
rings outside it.

```java
package com.example.library;

import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;
import static com.tngtech.archunit.library.Architectures.layeredArchitecture;

@AnalyzeClasses(packages = "com.example.library")
class DependencyRuleTest {

    @ArchTest
    static final ArchRule ringsPointInward = layeredArchitecture().consideringOnlyDependenciesInLayers()
            .layer("Entities").definedBy("..entities..")
            .layer("UseCases").definedBy("..usecases..")
            .layer("Adapters").definedBy("..adapters..")
            .layer("Main").definedBy("..main..")
            .whereLayer("Main").mayNotBeAccessedByAnyLayer()
            .whereLayer("Adapters").mayOnlyBeAccessedByLayers("Main")
            .whereLayer("UseCases").mayOnlyBeAccessedByLayers("Adapters", "Main")
            .whereLayer("Entities").mayOnlyBeAccessedByLayers("UseCases", "Adapters", "Main")
            .withOptionalLayers(true);

    @ArchTest
    static final ArchRule innerRingsUseNoFramework =
            noClasses().that().resideInAnyPackage("..entities..", "..usecases..")
                    .should().dependOnClassesThat().resideInAnyPackage("org.springframework..", "jakarta..");
}
```

Read the layered rule from the inside out, and it says exactly what the
dependency rule says. As in Chapter 07, `withOptionalLayers(true)` lets a
ring be empty while the application is still being built. Notice that it is written with the same ArchUnit
feature as the layered architecture of Chapter 04. The tool is the same;
what differs is which ring is at the bottom.

## How much ceremony is worth it?

Count the types that *borrow a book* needs in this chapter: a request
model, a response model, an input boundary, an interactor, an output
boundary, a presenter, a view model, a controller with its form record,
three gateway interfaces and their implementations, and a notifier. The
hexagon managed with fewer, the layered version with fewer still. Clean
architecture is the most criticized of the architectures in this book
for exactly this reason.

The criticism is fair for small applications. Martin himself calls the
circles schematic — an application may need more than four — and the
same freedom applies to the types around them. In practice, teams adopt
clean architecture in degrees:

| Element | Keep it when… | Teams often simplify by… |
| --- | --- | --- |
| The dependency rule | Always — it is the point | — |
| Entities free of frameworks | Always | — |
| Gateway interfaces owned by the use cases | Always | — |
| Input boundary interfaces | You want to test adapters with fake use cases, or decorate use cases | Calling the interactor class directly |
| Separate request and response models | The use case is called from several adapters with different needs | Using one record for request and response, or domain types |
| Output boundary and presenter | Several user interfaces present the same result differently, or presentation logic is substantial | Returning the response model from the interactor, and letting the controller present it |
| One package per use case | There are many use cases | Grouping a few related use cases together |

The version most teams end up with looks very much like the hexagon of
Chapter 06, with clean architecture's names. That is not a failure: the
dependency rule is the part that delivers most of the value, and it is
the same rule in all three architectures.

!!! tip "Where the presenter earns its keep"
    The presenter pays off when the same use case must be shown in
    different ways — JSON for the website, a sentence for the kiosk, a
    line in a nightly report — and each way has real logic: wording,
    formatting, rounding, localization. If every adapter shows the
    result the same way, returning a response model is simpler.

## Hexagonal, onion, and clean side by side

| | Hexagonal | Onion | Clean |
| --- | --- | --- | --- |
| Year | 2005 | 2008 | 2012 |
| Central rule | Inside talks to outside only through ports it owns | Coupling points toward the center | Source code depends only inward |
| Structure inside | Not specified | Domain model, domain services, application services | Entities, use cases |
| Structure outside | Driving and driven adapters | One outer ring | Interface adapters, then frameworks and drivers |
| Name for driven interfaces | Driven (secondary) ports | Repository and service interfaces in inner rings | Gateways |
| Name for the use case | Application service behind a driving port | Application service | Interactor behind an input boundary |
| Presentation | Left to the driving adapter | Left to the user-interface ring | Output boundary, presenter, view model |
| Ceremony | Medium | Medium | Highest |

## The five change requests

| Request | What changes in the clean library | Assessment |
| --- | --- | --- |
| **CR1** Students may borrow ten books | Member type and limit in `entities`; the column in the persistence adapter; the presenter's message "five books" | The rule changes in one ring; the presenter's wording change shows that presentation, too, has one place |
| **CR2** Self-service machine | A kiosk controller and a `KioskBorrowBookPresenter` producing screen text | No change to the use case; the kiosk's wording has its own tested class |
| **CR3** Text messages instead of email | An `SmsNotifier` implementing `Notifier`; configuration in `main` | No change to the inner rings |
| **CR4** Reservations | Reservation entity and rules; a `ReservationGateway`; new outcomes in the boundaries of borrow and renew (for example `reservedForSomeoneElse()`); presenters handle them | The compiler lists every presenter that must handle the new outcome — useful, and laborious |
| **CR5** Fast "my loans" screen | A `ListMyLoans` use case with its own boundary, response model, and a query gateway | Works, with the full set of types for a simple read |

## Strengths and weaknesses

| Strengths | Weaknesses |
| --- | --- |
| One clear, checkable rule: dependencies point inward | The most types per use case of any architecture in this book |
| Presentation logic has a defined, testable place | Output boundaries make simple request-response code indirect |
| Use cases are explicit, one per package; the structure "screams" the purpose | Mapping between request models, entities, response models, and view models is repetitive |
| Combines and names the best ideas of its predecessors | Many interpretations; "clean architecture" in two projects can mean quite different code |
| Excellent for long-lived systems with several user interfaces | Overkill for small or data-centric applications |

## Common mistakes

| Mistake | What it looks like | Better |
| --- | --- | --- |
| Framework entities in the center | JPA-annotated classes in `entities` | Plain Java entities; map to persistence objects in the adapter |
| The interactor returns a view model | Use cases that format dates or choose HTTP status codes | Response models with plain data; formatting in presenters |
| Controllers that present | The controller builds messages from the response | Let a presenter do it, or consciously return response models |
| Ceremony everywhere | A presenter for a use case that returns a single number | Apply the full pattern where presentation varies; simplify elsewhere |
| Entities crossing boundaries | Response models that contain `Loan` objects | Copy the values the outside needs into the response model |
| Inner rings that know outer names | A use case mentions `HttpStatus` or a table name | Check with ArchUnit; use your own types |

## When to use it

Use clean architecture when:

- the application is **large and long-lived**, with a rich set of use
  cases and real business rules;
- **several user interfaces** present the same use cases differently,
  and presentation has its own logic;
- the team wants one **explicit, shared vocabulary** for every part of a
  request's journey, and accepts the extra types;
- business rules are shared across applications, so the distinction
  between enterprise and application rules matters.

Use the dependency rule, but not the full ceremony, when the application
is medium-sized or has a single main interface. For small, data-centric
applications, Chapter 04 or Chapter 09 fits better.

## Summary

- Clean architecture combines hexagonal, onion, ECB, and related ideas
  into four rings: entities, use cases, interface adapters, and
  frameworks and drivers.
- The dependency rule — source code depends only inward, not even on
  names in outer rings — is its core, and can be checked with ArchUnit.
- A controller builds a request model and calls an input boundary; an
  interactor runs the use case with entities and gateways; it hands a
  response model to an output boundary; a presenter turns it into a view
  model for a humble view.
- The presenter gives presentation logic a testable home; the price is
  more types and more indirection.
- Most teams keep the dependency rule and framework-free inner rings, and
  apply boundaries, models, and presenters where they pay off.
