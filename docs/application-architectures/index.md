# Application Architectures Explained

This book is for people who can write a program, and now want to know
how to *organize* one: where each piece of code should go, which parts
may know about which, and why it matters. It explains the best-known
application architectures from the ground up — layered,
Entity-Control-Boundary, hexagonal, onion, clean, vertical slices, CQRS
and event sourcing, the modular monolith, and several smaller patterns.
Then it compares them, and says when to use which.

Every programmer has met code that is hard to change. A small change to
a business rule touches a dozen files. A test needs a database, a mail
server, and five minutes to start. Nobody dares to replace the old
library everything depends on. Most of the time, the cause is not bad
code in any one place. It is the *structure*: which parts depend on
which. Architectures are tried-and-tested answers to that problem. The
questions this book answers all follow from it:

- What is an application architecture, and what does it decide?
- What do layers, boundaries, ports, adapters, rings, and slices mean,
  and what problem was each idea invented to solve?
- Why do so many architectures insist that dependencies point toward
  the business rules, and how do you make them do that in Java?
- What do hexagonal, onion, and clean architecture have in common, and
  where do they really differ?
- When is it better to organize code by feature than by technical layer?
- When are separate models for reading and writing worth the extra work?
- How do you split one application into modules that stay apart?
- Which architecture should *you* use, for *your* application?

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](application-architectures.pdf){ .md-button .md-button--primary }

</div>

## The idea in one picture

Every architecture in this book answers two questions. **How is the code
grouped?** By technical role (all web code together, all database code
together), or by business purpose (everything about borrowing books
together). And **which way do the dependencies point?** Toward the
database, or toward the business rules.

```mermaid
---
config:
  themeVariables:
    quadrant1Fill: "rgba(92, 107, 192, 0.30)"
    quadrant2Fill: "rgba(92, 107, 192, 0.20)"
    quadrant3Fill: "rgba(92, 107, 192, 0.06)"
    quadrant4Fill: "rgba(92, 107, 192, 0.13)"
    quadrantPointFill: "#7986cb"
    quadrantInternalBorderStrokeFill: "rgba(121, 134, 203, 0.6)"
    quadrantExternalBorderStrokeFill: "rgba(121, 134, 203, 0.8)"
---
quadrantChart
    title Two questions every architecture answers
    x-axis Grouped by technical role --> Grouped by business purpose
    y-axis Depends on the database --> Depends on the business rules
    quadrant-1 Domain-centered features
    quadrant-2 Domain-centered layers
    quadrant-3 Classic layers
    quadrant-4 Feature-first
    "Layered": [0.15, 0.2]
    "ECB / BCE": [0.6, 0.38]
    "Hexagonal": [0.35, 0.85]
    "Onion": [0.25, 0.9]
    "Clean": [0.42, 0.92]
    "Vertical slices": [0.88, 0.3]
    "Modular monolith": [0.9, 0.72]
```

The positions are rough: an architecture can be built well or badly,
and several of them can be combined. Chapter 13 draws this map in
detail.

| Architecture | Main idea in one sentence | Chapter |
| --- | --- | --- |
| Layered | Stack the code in layers by technical role; each layer uses only the one below | 04 |
| Entity-Control-Boundary | Sort the objects of each use case into boundaries to the outside, controls for the flow, and entities for the data | 05 |
| Hexagonal (ports and adapters) | Put the application inside, talk to everything outside through ports it owns, and plug technology in as adapters | 06 |
| Onion | Arrange the code in rings around the domain model; every dependency points inward | 07 |
| Clean | Rings for entities, use cases, interface adapters, and frameworks, with one strict rule: source code depends only inward | 08 |
| Vertical slices | Organize by feature; each request is one slice from the endpoint to the database | 09 |
| CQRS and event sourcing | Use separate models for changing data and for reading it; optionally store changes as a list of events | 10 |
| Modular monolith | One deployable application, divided into business modules with hidden insides and explicit interfaces | 11 |
| Other patterns | MVC and its relatives, functional core with an imperative shell, microkernel, pipes and filters, DCI | 12 |

Three ideas run through the book:

1. **Architecture is about dependencies.** Which code may know about
   which other code decides what a change breaks, what a test needs,
   and what you can replace. Every chapter draws its dependency arrows.
2. **Protect what changes for business reasons from what changes for
   technical reasons.** Loan rules change when the library changes its
   policy. The database changes when the technology does. Code that
   mixes the two changes for both reasons.
3. **No architecture is best everywhere.** Each one buys something —
   testability, flexibility, independence of teams — and pays for it
   with extra code and extra concepts. The right choice depends on how
   complex your rules are, how long the application will live, and how
   many people work on it (Chapter 13).

## One application, built many times

To compare architectures fairly, you have to see them solve the same
problem. This book uses one small application throughout: the lending
system of **Brookmere Library**, a fictional public library. Members
borrow books, renew loans, and return books, sometimes late. The rules
are few but real: at most five books at once, no new loans while a book
is overdue, a fee for late returns, at most two renewals (Chapter 03).

Each architecture chapter builds the same use case, *borrow a book*,
in its own style, with real Java code you can compile. Then it puts the
same five change requests to the result: a new rule, a second way into
the application, a different way to send notifications, a new feature,
and a fast screen for reading data. Chapter 13 lays all the results
side by side.

```mermaid
flowchart LR
    M((Member)) --> APP[Brookmere lending<br/>application]
    L((Librarian)) --> APP
    APP --> DB[(Database)]
    APP --> MAIL[Email service]
    APP --> CLK[Clock]
```

## Code in this book

The samples are written in **Java**, because most of the original
writing about these architectures uses Java or a close relative, and
because Java's interfaces and packages make dependencies easy to see.
Every complete listing starts with its `package` line and its imports.
Read the imports: they show what a class depends on, and that is what
architecture is about.

The business rules are plain Java, without any framework. Frameworks
appear only where an architecture puts them: in the web, database, and
email code at the edge.

| Concern | Choice in this book | Alternatives the book mentions |
| --- | --- | --- |
| Language | Java 21 or later (records, sealed types, pattern matching) | Kotlin, C#; the ideas carry over |
| Build | Maven | Gradle |
| Web and database code | Spring Boot 4 (Spring MVC, `JdbcClient`, Spring Data JPA) | Quarkus, Jakarta EE, Micronaut |
| Entity-Control-Boundary chapter | Jakarta EE (JAX-RS, CDI, JPA), where that style comes from | Spring |
| Tests | JUnit and AssertJ | TestNG, Hamcrest |
| Checking the architecture | ArchUnit | Java modules, Maven modules, jMolecules |
| Modular monolith | Spring Modulith | ArchUnit, Java modules |

No earlier knowledge of Spring is needed. Where a framework annotation
appears, the text explains what it does. The complete listings in the
book were compiled with the libraries named here, and the architecture
tests were run.

!!! note "Versions change"
    The book names the versions it was checked with: Spring Boot 4.2,
    Spring Modulith 2.2, and ArchUnit 1.5. The architectures themselves
    are decades old and change slowly; framework details change faster.
    If an annotation has moved, the idea around it still holds.

## How each chapter is built

The architecture chapters (04 to 11) follow the same pattern, so you can
compare them easily:

- **"In short"** at the top: the chapter's main points in a few lines.
- **Where it comes from**: who described the architecture, when, and
  which problem they wanted to solve.
- **The idea**: the parts, the rules, and a diagram of the dependencies.
- **The library, built this way**: the package structure and the code
  for *borrow a book*, followed by the path of one request through it.
- **Testing**: what a test of the business rules needs.
- **The five change requests**: what each one costs in this
  architecture.
- **Strengths, weaknesses, and common mistakes**, in tables.
- **When to use it**, and a **summary** you can use as a checklist.

Boxes marked as tips, warnings, and notes contain practical advice that
is easy to miss. The warnings are about mistakes that compile and run,
and only hurt later.

## Who should read what

| If you are… | Start with |
| --- | --- |
| New to architecture | Part I, in order, then the architecture chapters in order |
| Comfortable with interfaces and dependency injection | Chapter 01, then Chapter 03 for the example, then the architectures that interest you |
| Working on a layered application that has become hard to change | Chapters 04, 06, and the migration section of Chapter 13 |
| Choosing an architecture for a new project | Chapter 13 first, then the chapters it points you to |
| Unsure how hexagonal, onion, and clean differ | Chapters 06 to 08, then the comparison in Chapter 13 |
| Planning to split an application, perhaps into microservices | Chapters 09 and 11 |

Unfamiliar terms are explained where they first appear and in the
[glossary](glossary.md).

<div class="web-only" markdown>

You can also hover over an abbreviation such as ECB or CQRS to see what
it stands for.

</div>

## What is in the book

### Part I: Foundations

- [01 — Why application architecture matters](chapters/01-why-architecture-matters.md):
  what an architecture decides, the forces it balances, the big ball of
  mud, business rules versus technical details, and a short history of
  the architectures in this book.
- [02 — Java building blocks for architecture](chapters/02-java-building-blocks.md):
  packages and visibility, dependencies, coupling and cohesion,
  interfaces, dependency injection, dependency inversion, the
  composition root, tests with fakes, and checking rules with ArchUnit.
- [03 — The running example: a lending library](chapters/03-the-running-example.md):
  Brookmere Library's use cases and rules, a domain model in plain Java,
  a first version without any architecture, and the five change requests
  every later chapter answers.

### Part II: Organizing by technical role

- [04 — Layered architecture](chapters/04-layered-architecture.md):
  presentation, business, and persistence layers; strict and relaxed
  layering; transaction scripts and domain models; and why the
  dependencies end at the database.
- [05 — Entity-Control-Boundary](chapters/05-entity-control-boundary.md):
  Jacobson's three kinds of objects, robustness analysis, the
  Boundary-Control-Entity style in Jakarta EE, and how ECB differs from
  MVC.

### Part III: The domain at the center

- [06 — Hexagonal architecture](chapters/06-hexagonal-architecture.md):
  ports and adapters, the driving and driven sides, a composition root,
  tests without infrastructure, mapping between models, and transactions.
- [07 — Onion architecture](chapters/07-onion-architecture.md): rings
  around the domain model, domain services and application services,
  Maven modules that enforce the rings, and how the onion relates to the
  hexagon.
- [08 — Clean architecture](chapters/08-clean-architecture.md): entities,
  use cases, interface adapters, and frameworks; the dependency rule;
  input and output boundaries; presenters; and how much ceremony is
  worth it.

### Part IV: Other ways to divide an application

- [09 — Vertical slice architecture](chapters/09-vertical-slice-architecture.md):
  features instead of layers, one slice per request, choosing the style
  inside each slice, and handling shared code.
- [10 — CQRS and event sourcing](chapters/10-cqrs-and-event-sourcing.md):
  commands and queries, separate read models, eventual consistency,
  storing events instead of state, projections, and when the cost is
  worth it.
- [11 — Modular monolith](chapters/11-modular-monolith.md): business
  modules with hidden insides, finding module boundaries, communication
  by interfaces and events, Spring Modulith, and the road to
  microservices.

### Part V: More patterns

- [12 — A tour of other patterns](chapters/12-other-patterns.md): MVC,
  MVP, and MVVM; functional core and imperative shell; microkernel;
  pipes and filters; and DCI.

### Part VI: Choosing

- [13 — Comparing and choosing](chapters/13-comparing-and-choosing.md):
  all architectures side by side, the five change requests compared, a
  translation table between their vocabularies, when to use each one, a
  decision guide, combinations, and migration paths.

### Reference

- [Glossary](glossary.md): the terms used in this book, in plain words.

## What this book does not cover

The book is about the structure *inside* one application. It touches on
how several applications work together — microservices, messaging,
deployment — only where an application architecture leads there
(Chapter 11). It does not teach Java itself, a framework in depth, or
domain-driven design as a whole, although it explains the parts of
domain-driven design that the architectures rely on. For a complete
business application built step by step, see *Modern Business
Applications in Java* on this site.

## Three rules to remember

1. Draw the dependency arrows. If they point from your business rules to
   your database, your rules will change whenever your database does.
2. Choose the simplest architecture your problem allows, and know which
   signal tells you to move on.
3. Make the rules of your architecture checkable by the build. An
   architecture that only lives in a diagram does not survive the first
   deadline.
