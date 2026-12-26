# 12 — A tour of other patterns

!!! abstract "In short"
    - Several well-known patterns are smaller than the architectures in
      Parts II to IV. They organize one *part* of an application, and
      combine with any of the architectures.
    - **MVC, MVP, and MVVM** organize the user interface. They belong in
      the presentation layer, or in a driving adapter.
    - **Functional core, imperative shell** puts decisions in pure
      functions and all input and output in a thin shell around them.
    - **Microkernel** builds a small core that plug-ins extend; **pipes
      and filters** chains independent processing steps; **DCI** models
      the *roles* objects play in a use case.
    - Each solves a specific problem. Knowing them helps you recognize
      the problem, and choose the pattern only when you have it.

The architectures of the previous chapters each answered the big
questions of Chapter 01 for a whole application: how is the code
grouped, and which way do dependencies point? Along the way, several
other names have come up — MVC in Chapter 05, DCI in Chapter 08's list
of influences. And Brookmere Library's system has parts that none of
the architectures so far said much about: the screens of the
self-service machine, the nightly import of new books from the book
supplier, the different file formats that supplier sends.

This chapter is a tour of patterns for those parts. Each section
explains one pattern, where it comes from, shows it in the library, and
says how it relates to the architectures of the rest of the book.

## MVC, MVP, and MVVM

### Where they come from

Trygve Reenskaug invented *Model-View-Controller* (MVC) in 1979, while
working on the Smalltalk system at Xerox PARC. His goal was to let users
see and change the same information in several ways at once — a table
and a chart of the same numbers — and keep them all in step. The idea
has been reinterpreted so often since then that "MVC" now names a family
of patterns for user interfaces, not one design.

All of them separate three concerns:

- the **model**: the information shown and changed;
- the **view**: what the user sees;
- something in between that turns user actions into changes and changes
  into updates of the view.

They differ in what that third part is, and in who knows whom:

```mermaid
flowchart LR
    subgraph MVC
        direction TB
        U1((User)) --> C1[Controller]
        C1 --> M1[Model]
        M1 -. notifies .-> V1[View]
        V1 --> M1
    end
    subgraph MVP
        direction TB
        U2((User)) --> V2[View]
        V2 --> P2[Presenter]
        P2 --> M2[Model]
        P2 --> V2
    end
    subgraph MVVM
        direction TB
        U3((User)) --> V3[View]
        V3 -. data binding .-> VM3[View model]
        VM3 --> M3[Model]
    end
```

| Pattern | The part in between | Who updates the view | Typical home |
| --- | --- | --- | --- |
| **MVC** (classic) | Controller: handles input | The view observes the model and redraws itself | Smalltalk; desktop toolkits |
| **MVC** (web, "Model 2") | Controller: handles an HTTP request, prepares data, picks a template | The template is rendered once per request | Spring MVC, Ruby on Rails, ASP.NET MVC |
| **MVP** (Model-View-Presenter) | Presenter: handles input and pushes data into a passive view | The presenter, through a view interface | Desktop and Android applications; testable views |
| **MVVM** (Model-View-ViewModel) | View model: exposes data and commands as properties | Data binding: the view follows the view model automatically | WPF, JavaFX, modern web frameworks |

!!! note "Two different presenters"
    The *presenter* of MVP and the *presenter* of clean architecture
    (Chapter 08) are related but not the same. In clean architecture,
    the presenter turns a use case's response into a view model. In MVP,
    the presenter also handles the user's input. Both share the goal of
    keeping the view humble.

### Web MVC in the library

The library's website shows a member's loans as an HTML page. In Spring
MVC, a `@Controller` (not `@RestController`) handles the request, puts
data into a `Model`, and returns the name of a template, which Spring
renders:

```java
package com.example.library.web.pages;

import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;

import java.time.LocalDate;
import java.util.List;

@Controller
class MyLoansPage {

    interface MyLoans {
        List<Line> forMember(String memberId);

        record Line(String title, LocalDate dueOn, boolean overdue) {}
    }

    private final MyLoans myLoans;

    MyLoansPage(MyLoans myLoans) {
        this.myLoans = myLoans;
    }

    @GetMapping("/members/{memberId}/loans/page")
    String show(@PathVariable String memberId, Model model) {
        model.addAttribute("loans", myLoans.forMember(memberId));
        return "my-loans";            // the template my-loans.html renders the list
    }
}
```

Here `Model` is Spring's container for the template's data — not the
domain model. The controller is a driving adapter in the sense of
Chapter 06: it receives a request, calls the application, and passes
the result to a view. Everything about MVC happens *outside* the core.

### MVVM on the kiosk

The self-service machine has a screen with two fields — member card and
book barcode — a button, and a message line. In MVVM, a *view model*
holds the screen's state and its commands, and knows nothing about
buttons or fonts. The view binds its fields to the view model's
properties. This plain-Java view model uses the JDK's
`PropertyChangeSupport` to tell a bound view when a property changes:

```java
package com.example.library.kiosk;

import java.beans.PropertyChangeListener;
import java.beans.PropertyChangeSupport;

public class BorrowScreenViewModel {
    /** What the screen can ask the application to do. */
    public interface BorrowAction {
        String borrow(String memberCard, String bookBarcode);
    }

    private final PropertyChangeSupport changes = new PropertyChangeSupport(this);
    private final BorrowAction action;
    private String memberCard = "";
    private String bookBarcode = "";
    private String message = "Scan your card and the book.";

    public BorrowScreenViewModel(BorrowAction action) {
        this.action = action;
    }

    public void setMemberCard(String value) {
        boolean before = canBorrow();
        memberCard = value;
        changes.firePropertyChange("canBorrow", before, canBorrow());
    }

    public void setBookBarcode(String value) {
        boolean before = canBorrow();
        bookBarcode = value;
        changes.firePropertyChange("canBorrow", before, canBorrow());
    }

    public boolean canBorrow() {
        return !memberCard.isBlank() && !bookBarcode.isBlank();
    }

    public void borrow() {
        if (!canBorrow()) {
            return;
        }
        String old = message;
        message = action.borrow(memberCard, bookBarcode);
        changes.firePropertyChange("message", old, message);
        setBookBarcode("");
    }

    public String message() { return message; }

    public void addListener(PropertyChangeListener listener) {
        changes.addPropertyChangeListener(listener);
    }
}
```

The `BorrowAction` can be the kiosk adapter of Chapter 06, wrapped in a
lambda: `(card, book) -> kioskCommand.borrow(card, book)`. The view model
can be tested without any screen at all: set the fields, call `borrow()`,
check `message()`. A JavaFX or web view only binds to it.

### How they relate to the architectures

MVC and its relatives organize the **presentation**. They are not
alternatives to layered, hexagonal, or clean architecture; they live
inside the presentation layer or the driving adapter. A common confusion
in small applications is to treat MVC's "model" as the place for all
business logic. In a larger application, the MVC model is usually a
view model or a response record, and the business rules sit behind a
port, as in the rest of this book.

## Functional core, imperative shell

### Where it comes from

Gary Bernhardt described this pattern in 2012, in a screencast called
*Functional Core, Imperative Shell* and a talk called *Boundaries*. The
idea: write the decisions of a program as *pure functions* — functions
that compute a result only from their inputs, change nothing, and read
nothing from outside — and surround them with a thin *shell* that does
all the reading, writing, and waiting.

```mermaid
flowchart LR
    IN[Shell: read<br/>database, clock, request] --> CORE["Functional core<br/>pure decisions"]
    CORE --> OUT[Shell: act<br/>write, send, respond]
```

| | Functional core | Imperative shell |
| --- | --- | --- |
| Contains | Decisions and calculations | Input and output: database, network, clock, files |
| Style | Pure functions over immutable values | Ordinary imperative code |
| Has many paths? | Yes: all the rules and their combinations | No: few branches, mostly straight-line code |
| Tested by | Many fast unit tests, with plain values | A few integration tests |

### The library's decision as a pure function

The domain model of Chapter 03 already avoids reading the clock or the
database. But its objects change themselves: `book.lend()` sets a flag,
`loan.renew()` moves a date. A functional core goes one step further:
the decision returns a *value* that says what should happen, and changes
nothing.

```java
package com.example.library.fcis;

import java.time.LocalDate;

public final class BorrowDecision {
    private BorrowDecision() {
    }

    /** Everything the decision needs, read by the shell beforehand. */
    public record Facts(boolean bookOnLoan, int activeLoans, boolean anyLoanOverdue,
                        long unpaidFeesCents, LocalDate today) {}

    public sealed interface Outcome {
        record Approved(LocalDate dueOn) implements Outcome {}

        record Refused(String reason) implements Outcome {}
    }

    public static Outcome decide(Facts facts) {
        if (facts.bookOnLoan()) return new Outcome.Refused("BOOK_NOT_AVAILABLE");
        if (facts.activeLoans() >= 5) return new Outcome.Refused("TOO_MANY_LOANS");
        if (facts.anyLoanOverdue()) return new Outcome.Refused("HAS_OVERDUE_LOANS");
        if (facts.unpaidFeesCents() > 500) return new Outcome.Refused("UNPAID_FEES");
        return new Outcome.Approved(facts.today().plusDays(21));
    }
}
```

The test needs no fakes, no mocks, and no setup — just values in and a
value out:

```java
package com.example.library.fcis;

import org.junit.jupiter.api.Test;

import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;

class BorrowDecisionTest {
    LocalDate today = LocalDate.of(2027, 3, 1);

    @Test
    void approvesWithTheDueDate() {
        var outcome = BorrowDecision.decide(new BorrowDecision.Facts(false, 4, false, 500, today));
        assertThat(outcome).isEqualTo(new BorrowDecision.Outcome.Approved(LocalDate.of(2027, 3, 22)));
    }

    @Test
    void refusesWithUnpaidFeesOverTheLimit() {
        var outcome = BorrowDecision.decide(new BorrowDecision.Facts(false, 0, false, 501, today));
        assertThat(outcome).isEqualTo(new BorrowDecision.Outcome.Refused("UNPAID_FEES"));
    }
}
```

The shell gathers the facts, calls `decide`, and acts on the outcome.
Its `switch` over the sealed outcome is the only branching it does:

```java
package com.example.library.fcis;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.util.UUID;

public class BorrowShell {
    private final JdbcClient db;
    private final Clock clock;

    public BorrowShell(JdbcClient db, Clock clock) {
        this.db = db;
        this.clock = clock;
    }

    @Transactional
    public String borrow(String memberId, String bookId) {
        LocalDate today = LocalDate.now(clock);
        var facts = new BorrowDecision.Facts(
                db.sql("select on_loan from books where id = :id").param("id", bookId)
                        .query(Boolean.class).single(),
                db.sql("select count(*) from loans where member_id = :id and returned_on is null")
                        .param("id", memberId).query(Integer.class).single(),
                db.sql("select count(*) > 0 from loans where member_id = :id "
                                + "and returned_on is null and due_on < :today")
                        .param("id", memberId).param("today", today).query(Boolean.class).single(),
                db.sql("select unpaid_fees_cents from members where id = :id")
                        .param("id", memberId).query(Long.class).single(),
                today);

        return switch (BorrowDecision.decide(facts)) {
            case BorrowDecision.Outcome.Approved approved -> {
                db.sql("insert into loans (id, book_id, member_id, borrowed_on, due_on, renewals) "
                                + "values (:id, :book, :member, :today, :due, 0)")
                        .param("id", UUID.randomUUID().toString()).param("book", bookId)
                        .param("member", memberId).param("today", today)
                        .param("due", approved.dueOn()).update();
                db.sql("update books set on_loan = true where id = :id").param("id", bookId).update();
                yield "Due on " + approved.dueOn();
            }
            case BorrowDecision.Outcome.Refused refused -> "Refused: " + refused.reason();
        };
    }
}
```

### How it relates to the architectures

A functional core is a way to build the *inside* of a hexagon, onion, or
clean architecture, or the inside of a slice. Its decisions are even
easier to test than a domain model's, because they have no state at
all. Its shell plays the role of the use case plus adapters.

The cost is the facts record: the shell must know in advance what the
decision will need, and load it. For decisions that need a little data,
that is a gift. For decisions that explore a large object graph — "is any
book in this member's family overdue?" — loading everything up front can
be wasteful, and the stateful domain model of Chapter 03 is often more
natural. Many applications mix both: entities for state, pure functions
for the hard calculations.

## Microkernel

### The idea

A *microkernel* architecture, also called a *plug-in architecture*, has
a small **core system** with the minimum needed to run, and
**plug-ins** that add features. The core defines extension points —
interfaces — and finds the plug-ins that implement them, often at
runtime. The plug-ins do not know each other.

```mermaid
flowchart LR
    P1[CSV importer] --> CORE
    P2[MARC importer] --> CORE
    P3[ONIX importer] --> CORE
    CORE["Core: import service<br/>extension point: CatalogImporter"]
```

The name comes from operating systems, where a microkernel keeps only
the essentials in the kernel and runs everything else as separate
services. *Pattern-Oriented Software Architecture* (1996) described it
for applications. Familiar examples are development environments such
as Eclipse and IntelliJ IDEA, web browsers with extensions, and build
tools such as Maven and Jenkins.

### Catalogue importers in the library

Brookmere receives lists of new books from suppliers, in several
formats: simple CSV files, the MARC format that libraries use, and ONIX,
the format of the book trade. New suppliers bring new formats. The
import is a natural microkernel: one core, one extension point, one
plug-in per format.

```java
package com.example.library.catalogimport;

public record CatalogRecord(String isbn, String title, String author) {}
```

```java
package com.example.library.catalogimport;

import java.io.IOException;
import java.io.Reader;
import java.util.List;

/** Extension point: one implementation per file format. */
public interface CatalogImporter {
    String format();

    List<CatalogRecord> read(Reader input) throws IOException;
}
```

A plug-in implements the extension point. It can live in its own JAR,
built and shipped separately:

```java
package com.example.library.catalogimport.csv;

import com.example.library.catalogimport.CatalogImporter;
import com.example.library.catalogimport.CatalogRecord;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.Reader;
import java.util.List;

public class CsvImporter implements CatalogImporter {
    @Override
    public String format() {
        return "csv";
    }

    @Override
    public List<CatalogRecord> read(Reader input) throws IOException {
        try (var lines = new BufferedReader(input)) {
            return lines.lines()
                    .skip(1)                                   // header line
                    .map(line -> line.split(";", -1))
                    .map(f -> new CatalogRecord(f[0], f[1], f[2]))
                    .toList();
        }
    }
}
```

The core finds plug-ins with `java.util.ServiceLoader`, the JDK's
built-in plug-in mechanism. A plug-in JAR announces its implementation
in a file named after the extension point,
`META-INF/services/com.example.library.catalogimport.CatalogImporter`,
which contains one line: `com.example.library.catalogimport.csv.CsvImporter`.

```java
package com.example.library.catalogimport;

import java.io.IOException;
import java.io.Reader;
import java.util.List;
import java.util.ServiceLoader;

public class ImportService {
    private final List<CatalogImporter> importers;

    public ImportService() {
        this(ServiceLoader.load(CatalogImporter.class).stream()
                .map(ServiceLoader.Provider::get)
                .toList());
    }

    public ImportService(List<CatalogImporter> importers) {
        this.importers = importers;
    }

    public List<CatalogRecord> importFile(String format, Reader input) throws IOException {
        CatalogImporter importer = importers.stream()
                .filter(candidate -> candidate.format().equalsIgnoreCase(format))
                .findFirst()
                .orElseThrow(() -> new IllegalArgumentException("No importer for " + format));
        return importer.read(input);
    }
}
```

Adding the ONIX format is now a new JAR on the classpath. The core does
not change, is not recompiled, and does not even need to know the
plug-in exists. The second constructor lets tests pass importers
directly, without `ServiceLoader`.

### How it relates to the architectures

A microkernel is dependency inversion again: the core owns the
interface, the plug-ins implement it. The difference from a hexagon's
driven port is in purpose and number. A port usually has one adapter in
production, chosen by the configuration. An extension point has many
plug-ins, all active at once, often discovered at runtime, and added by
people who never touch the core.

Use it when an application must be **extended by others**, or when one
dimension — file formats, payment methods, rules per customer — grows
without end.

## Pipes and filters

### The idea

*Pipes and filters* breaks a processing task into independent steps —
*filters* — connected by *pipes* that carry data from one step to the
next. Each filter reads input, transforms it, and writes output. It
knows nothing about the filters before or after it.

```mermaid
flowchart LR
    S[Read file] --> F1[Parse] --> F2[Normalize] --> F3[Drop duplicates] --> F4[Validate] --> D[Store]
```

The pattern is famous from Unix, where Doug McIlroy's idea of pipes
joined small programs into larger ones: `cat books.csv | sort | uniq`.
It appears in compilers, in image processing, in data pipelines, and in
every Java stream.

### The nightly import as a pipeline

The catalogue import does more than read a file. Titles arrive with
extra spaces, ISBNs with hyphens, and the same book appears twice when
two suppliers list it. Each of these is a filter. In Java, a filter can
be a `Function` from one stream to another, so filters compose with
`andThen`:

```java
package com.example.library.catalogimport;

import java.util.HashSet;
import java.util.List;
import java.util.function.Function;
import java.util.stream.Stream;

public final class ImportPipeline {
    private ImportPipeline() {
    }

    static Function<Stream<CatalogRecord>, Stream<CatalogRecord>> normalize() {
        return records -> records.map(r -> new CatalogRecord(
                r.isbn().replace("-", "").trim(),
                r.title().strip().replaceAll("\\s+", " "),
                r.author().strip()));
    }

    static Function<Stream<CatalogRecord>, Stream<CatalogRecord>> dropDuplicates() {
        return records -> {
            var seen = new HashSet<String>();
            return records.filter(r -> seen.add(r.isbn()));
        };
    }

    static Function<Stream<CatalogRecord>, Stream<CatalogRecord>> keepValid() {
        return records -> records.filter(r -> r.isbn().matches("\\d{13}") && !r.title().isEmpty());
    }

    public static List<CatalogRecord> run(List<CatalogRecord> input) {
        return normalize()
                .andThen(dropDuplicates())
                .andThen(keepValid())
                .apply(input.stream())
                .toList();
    }
}
```

```java
package com.example.library.catalogimport;

import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class ImportPipelineTest {
    @Test
    void cleansDeduplicatesAndValidates() {
        var result = ImportPipeline.run(List.of(
                new CatalogRecord("978-0-441-47812-5", "  The Left Hand  of Darkness ", "Ursula K. Le Guin"),
                new CatalogRecord("9780441478125", "The Left Hand of Darkness", "Ursula K. Le Guin"),
                new CatalogRecord("12345", "Broken", "Nobody")));

        assertThat(result).containsExactly(
                new CatalogRecord("9780441478125", "The Left Hand of Darkness", "Ursula K. Le Guin"));
    }
}
```

Each filter can be tested alone, reordered, or replaced. A new rule —
"skip books the library already owns" — is a new filter, inserted in
one line.

### How it relates to the architectures

Pipes and filters organizes **processing**, not interaction. It fits
batch jobs, imports and exports, and streams of events. Inside the
library, the import pipeline is one feature: a vertical slice, or an
adapter feeding the catalogue module, built internally as a pipeline.
At larger scale, the same pattern becomes data pipelines with message
brokers between the filters.

## DCI: Data, Context, and Interaction

### The idea

Trygve Reenskaug, the inventor of MVC, and James Coplien described
*DCI* in 2009. They observed that object-oriented code captures well
what objects *are* — their data — but poorly what the system *does*:
the steps of a use case get scattered across many classes, so no single
place shows the algorithm.

DCI separates three things:

- **Data**: simple objects that hold state, with little behaviour — what
  the system *is*.
- **Context**: an object for one use case. It assigns *roles* to data
  objects, and starts the interaction.
- **Interaction**: the behaviour of the use case, written as *role
  methods*: what an object does while it plays a role.

The classic example is a money transfer: in the *transfer* context, one
account plays the role of *source* and another the role of
*destination*. "Withdraw" is a method of the source role, not of every
account.

### Lending, the DCI way

In Java, objects cannot take on new methods at runtime, so DCI is
usually approximated: the context wraps each data object in a small
role class that adds the role methods. In the lending context, a member
plays the role of *borrower*, and a book plays the role of *lent item*:

```java
package com.example.library.dci;

import java.time.LocalDate;
import java.util.List;

public final class LendBookContext {
    // Data: plain state, no lending behaviour
    public record MemberData(String id, long unpaidFeesCents, List<LocalDate> dueDatesOfActiveLoans) {}

    public record BookData(String id, boolean onLoan) {}

    public record Result(boolean lent, String reason, LocalDate dueOn) {}

    // Roles: what the data objects do in this context
    private record Borrower(MemberData data) {
        boolean mayBorrowOn(LocalDate today) {
            return data.dueDatesOfActiveLoans().size() < 5
                    && data.dueDatesOfActiveLoans().stream().noneMatch(today::isAfter)
                    && data.unpaidFeesCents() <= 500;
        }
    }

    private record LentItem(BookData data) {
        boolean isAvailable() {
            return !data.onLoan();
        }

        LocalDate dueDateWhenLentOn(LocalDate today) {
            return today.plusDays(21);
        }
    }

    private final Borrower borrower;
    private final LentItem item;
    private final LocalDate today;

    public LendBookContext(MemberData member, BookData book, LocalDate today) {
        this.borrower = new Borrower(member);
        this.item = new LentItem(book);
        this.today = today;
    }

    // Interaction: the use case, readable in one place
    public Result execute() {
        if (!item.isAvailable()) {
            return new Result(false, "BOOK_NOT_AVAILABLE", null);
        }
        if (!borrower.mayBorrowOn(today)) {
            return new Result(false, "MEMBER_MAY_NOT_BORROW", null);
        }
        return new Result(true, null, item.dueDateWhenLentOn(today));
    }
}
```

The whole use case is in `execute()`, and every rule it uses is in a
role method next to it. The `MemberData` record knows nothing about
lending; in another context — sending a newsletter — the same data
might play the role of *recipient*, with entirely different methods.

### How it relates to the architectures

DCI influenced clean architecture: Robert C. Martin listed it among the
architectures he combined, and the *interactor* of Chapter 08 plays a
similar part to a DCI context — one object per use case, holding its
flow. DCI itself has remained rare in mainstream Java, because the
language does not support roles directly, and approximations add code.
Its lasting lesson is worth keeping, though: make each use case readable
in one place, and put behaviour where it belongs to a *role*, not to a
class that plays many.

## Patterns beyond one application

Several names you will meet describe how *several* applications work
together. They are system architectures, outside the scope of this book,
but worth placing:

| Name | What it is about | Relation to this book |
| --- | --- | --- |
| Microservices | Many small applications, each with its own data, deployed independently | A modular monolith's modules can become services (Chapter 11) |
| Service-oriented architecture (SOA) | Applications offering services to each other, often through a central bus | An older relative of microservices |
| Event-driven architecture | Applications that communicate mainly by publishing and reacting to events | The in-process events of Chapters 10 and 11, across the network |
| Serverless | Functions run by a cloud platform on demand | Each function is small; the ideas of a functional core fit well |
| Space-based architecture | Data held in memory across many machines for very high load | Specialized; rarely needed for business applications |

## Summary

| Pattern | Organizes | Use it when | Lives in |
| --- | --- | --- | --- |
| MVC, MVP, MVVM | The user interface | There is a user interface with its own state and logic | The presentation layer or a driving adapter |
| Functional core, imperative shell | Decisions versus input and output | Decisions are complex and should be trivially testable | The inside of any architecture |
| Microkernel | Extension by plug-ins | Others must extend the application, or one dimension keeps growing | A part of the application, around an extension point |
| Pipes and filters | Step-by-step processing | Data flows through independent transformations | Batch jobs, imports, streams |
| DCI | The roles objects play in a use case | A use case's flow should be readable in one place | The use cases of the core |

- None of these patterns replaces the architectures of Parts II to IV.
  Each solves a narrower problem, and combines with them.
- Recognize the problem first — a growing number of formats, a pure
  calculation, a complex screen — and then reach for the pattern.
