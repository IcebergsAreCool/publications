# Glossary

Short explanations of the terms this book uses. The chapter named at the end
of an entry explains the term in depth. Abbreviations are listed at the
[end of this page](#abbreviations).

## Terms

Actor
:   A person or system outside the application that interacts with it: a
    member, a librarian, the mail server, a timer. Used in use cases, in
    ECB, and in hexagonal architecture.
    ([Chapter 03](chapters/03-the-running-example.md),
    [Chapter 06](chapters/06-hexagonal-architecture.md))

Adapter
:   In hexagonal architecture, code outside the application that connects
    one technology to one port. A *driving* adapter, such as a web
    controller, calls the application; a *driven* adapter, such as a SQL
    repository, is called by it.
    ([Chapter 06](chapters/06-hexagonal-architecture.md))

Anemic domain model
:   Classes named like a domain model — `Loan`, `Member` — that contain
    only data, with all rules in services. Martin Fowler calls it an
    anti-pattern: the cost of a domain model without its benefit.
    ([Chapter 04](chapters/04-layered-architecture.md))

Application architecture
:   The decisions about how the code inside one application is divided
    into parts, what each part is responsible for, and which parts may
    depend on which. Compare *system architecture*.
    ([Chapter 01](chapters/01-why-architecture-matters.md))

Application service
:   A class that carries out one use case, or a few related ones, by
    coordinating domain objects, repositories, and other services. It
    holds the steps, not the rules. A ring of its own in onion
    architecture. ([Chapter 07](chapters/07-onion-architecture.md))

Architecture decision record (ADR)
:   A short document, kept with the code, that records one architectural
    decision, its reasons, and the alternatives considered.
    ([Chapter 13](chapters/13-comparing-and-choosing.md))

ArchUnit
:   A Java library that checks architecture rules — which packages may
    depend on which — as ordinary unit tests, so that the build fails on
    a violation. ([Chapter 02](chapters/02-java-building-blocks.md))

Bean
:   In Spring, an object that the framework creates, keeps, and passes to
    the constructors of other objects that need it.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Big ball of mud
:   A system without a recognizable structure, in which everything
    depends on everything. Named by Brian Foote and Joseph Yoder in 1997.
    ([Chapter 01](chapters/01-why-architecture-matters.md))

Boundary
:   In ECB, an object that connects the system to an actor: a user
    interface, an API endpoint, or the interface to another system. In
    clean architecture, an *input* or *output boundary* is an interface at
    the edge of a use case.
    ([Chapter 05](chapters/05-entity-control-boundary.md),
    [Chapter 08](chapters/08-clean-architecture.md))

Boundary-Control-Entity (BCE)
:   The Java enterprise form of ECB: packages by business component, each
    with `boundary`, `control`, and `entity` sub-packages.
    ([Chapter 05](chapters/05-entity-control-boundary.md))

Bounded context
:   A part of a system within which a model and its words have one
    consistent meaning. A term from domain-driven design, and the best
    guide to module boundaries.
    ([Chapter 11](chapters/11-modular-monolith.md))

Business rule
:   A decision the business makes, written as code: "a member with an
    overdue loan may not borrow". This book numbers the library's rules
    L1 to L7. ([Chapter 03](chapters/03-the-running-example.md))

Clean architecture
:   Robert C. Martin's architecture of four rings — entities, use cases,
    interface adapters, frameworks and drivers — with the dependency rule
    at its center. ([Chapter 08](chapters/08-clean-architecture.md))

Cohesion
:   How strongly the things inside one part belong together. High
    cohesion means a part has one clear purpose.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Command
:   A request to change something: borrow, renew, return. In CQRS,
    commands go to the write side. Compare *query*.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Command–query separation (CQS)
:   Bertrand Meyer's rule that a method should either change state or
    return information, never both.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Command Query Responsibility Segregation (CQRS)
:   Using one model to change data and a separate model to read it. It
    comes in degrees, from separate classes over one database to
    separate stores. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Composition root
:   The one place where the application's objects are created and
    connected: a `main` method or a configuration class. Cockburn calls
    it the *configurator*; clean architecture calls it the main component.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Contract test
:   An abstract test that describes how every implementation of an
    interface must behave, run once for each implementation — for example
    for an in-memory fake and a real database adapter.
    ([Chapter 06](chapters/06-hexagonal-architecture.md))

Control
:   In ECB, an object that carries out the logic of a use case: the order
    of its steps, and rules that belong to no single entity.
    ([Chapter 05](chapters/05-entity-control-boundary.md))

Coupling
:   How strongly two parts depend on each other. Low coupling means a part
    can change without forcing changes elsewhere.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Crypto-shredding
:   Encrypting personal data with a key per person, and deleting the key
    to make the data unreadable — a way to "delete" data from events that
    are never changed. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

DCI (Data, Context, Interaction)
:   A pattern by Trygve Reenskaug and James Coplien in which a context
    object for each use case gives data objects *roles*, and the use
    case's behaviour is written as role methods.
    ([Chapter 12](chapters/12-other-patterns.md))

Decorator
:   An object that implements the same interface as another, wraps it,
    and adds behaviour — such as running each call in a transaction.
    ([Chapter 06](chapters/06-hexagonal-architecture.md))

Dependency
:   A "knows about" relation: class A depends on class B when A cannot be
    compiled without B. Changes, requirements, and knowledge travel along
    dependencies. ([Chapter 02](chapters/02-java-building-blocks.md))

Dependency injection
:   Giving an object the objects it needs from outside, usually through
    its constructor, instead of letting it create or look them up.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Dependency inversion principle
:   High-level code should not depend on low-level code; both should
    depend on abstractions owned by the high-level side. The technique
    that makes dependencies point toward the business rules.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Dependency rule
:   Clean architecture's rule: source code may only depend on rings
    further in, and nothing in an inner ring may name anything in an
    outer ring. ([Chapter 08](chapters/08-clean-architecture.md))

Domain
:   The subject an application is about — at Brookmere, lending books.
    ([Chapter 01](chapters/01-why-architecture-matters.md))

Domain model
:   The code that represents the domain: its objects and the rules about
    them. In this book, plain Java without framework dependencies.
    ([Chapter 03](chapters/03-the-running-example.md))

Domain service
:   A stateless class holding a business rule that needs several domain
    objects, such as `LendingPolicy`. A ring of its own in onion
    architecture. ([Chapter 03](chapters/03-the-running-example.md),
    [Chapter 07](chapters/07-onion-architecture.md))

Domain-driven design (DDD)
:   An approach to modelling software around the business domain,
    described by Eric Evans in 2003. Its building blocks — entities, value
    objects, domain services, repositories, bounded contexts — appear in
    many architectures in this book.
    ([Chapter 03](chapters/03-the-running-example.md),
    [Chapter 11](chapters/11-modular-monolith.md))

Driven port, driven adapter
:   On the driven (secondary) side of a hexagon: an interface the
    application needs, such as a repository, and the adapter that
    implements it. ([Chapter 06](chapters/06-hexagonal-architecture.md))

Driving port, driving adapter
:   On the driving (primary) side of a hexagon: an interface the
    application offers, such as a use case, and the adapter that calls
    it. ([Chapter 06](chapters/06-hexagonal-architecture.md))

Entity
:   In domain-driven design, an object with an identity that stays the
    same while its data changes. In ECB, an object holding long-lived
    information. In clean architecture, any enterprise-wide business
    rule. In JPA, a class mapped to a table. The book says which meaning
    it uses. ([Chapter 03](chapters/03-the-running-example.md),
    [Chapter 08](chapters/08-clean-architecture.md))

Entity-Control-Boundary (ECB)
:   Ivar Jacobson's sorting of the objects of a use case into boundaries,
    controls, and entities. ([Chapter 05](chapters/05-entity-control-boundary.md))

Event
:   A record of something that has happened, named in the past tense:
    `BookBorrowed`. Used to inform other parts of the application, to
    update read models, and, in event sourcing, as the stored data.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md),
    [Chapter 11](chapters/11-modular-monolith.md))

Event sourcing
:   Storing every change as an event, instead of storing the current
    state, and rebuilding the state by replaying the events.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Event store
:   A store that saves events in order per entity (in *streams*) and
    loads them again. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Eventual consistency
:   A state in which two parts of a system — such as a write model and a
    read model — agree, but not at every instant; the second catches up
    after a short delay. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Extension point
:   An interface in a microkernel's core that plug-ins implement.
    ([Chapter 12](chapters/12-other-patterns.md))

Fake
:   A working, simplified implementation used in tests, such as a
    repository that keeps objects in a map. Compare *mock* and *stub*.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Functional core, imperative shell
:   A pattern by Gary Bernhardt: decisions as pure functions in the core;
    all input and output in a thin shell around them.
    ([Chapter 12](chapters/12-other-patterns.md))

Gateway
:   In clean architecture, an interface through which a use case reaches
    data or an external system — a driven port under another name.
    ([Chapter 08](chapters/08-clean-architecture.md))

Hexagonal architecture
:   Alistair Cockburn's architecture of an inside (domain and use cases)
    and an outside (technology), connected only through ports owned by
    the inside. Also called *ports and adapters*.
    ([Chapter 06](chapters/06-hexagonal-architecture.md))

Humble object
:   A pattern that separates the hard-to-test part of something — a view,
    a framework callback — from the easy-to-test logic, and makes the
    hard part as simple as possible.
    ([Chapter 08](chapters/08-clean-architecture.md))

Interactor
:   In clean architecture, the class that runs one use case, behind an
    input boundary. ([Chapter 08](chapters/08-clean-architecture.md))

Interface
:   A Java type that lists method signatures without implementing them.
    Lets code depend on *what* another object does, not *how*.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Layer
:   A group of code with one technical role, in a stack where each layer
    uses only layers below it. Compare *tier*.
    ([Chapter 04](chapters/04-layered-architecture.md))

Layered architecture
:   Code stacked in layers by technical role, typically presentation,
    business, and data access. *Strict* layering allows only the next
    layer down; *relaxed* layering any layer below.
    ([Chapter 04](chapters/04-layered-architecture.md))

Microkernel
:   An architecture of a small core extended by plug-ins through
    extension points. Also called *plug-in architecture*.
    ([Chapter 12](chapters/12-other-patterns.md))

Microservices
:   A system made of many small, separately deployed applications, each
    with its own data. A system architecture, not an application
    architecture. ([Chapter 11](chapters/11-modular-monolith.md))

Mock
:   A test object, usually made with a library such as Mockito, that
    returns what it is told and checks which calls happened.
    ([Chapter 02](chapters/02-java-building-blocks.md),
    [Chapter 04](chapters/04-layered-architecture.md))

Modular monolith
:   One deployable application divided into business modules, each with
    a public API, hidden internals, and its own data.
    ([Chapter 11](chapters/11-modular-monolith.md))

Module
:   A part of an application with a defined interface and hidden
    internals. In Java, a package, a build module, a Java module, or a
    Spring Modulith module. ([Chapter 02](chapters/02-java-building-blocks.md),
    [Chapter 11](chapters/11-modular-monolith.md))

Model-View-Controller (MVC)
:   A family of user-interface patterns that separate the information
    shown (model), what the user sees (view), and the handling of input
    (controller). Invented by Trygve Reenskaug in 1979.
    ([Chapter 12](chapters/12-other-patterns.md))

Model-View-Presenter (MVP)
:   A user-interface pattern in which a presenter handles input and
    pushes data into a passive view.
    ([Chapter 12](chapters/12-other-patterns.md))

Model-View-ViewModel (MVVM)
:   A user-interface pattern in which the view binds to the properties
    and commands of a view model.
    ([Chapter 12](chapters/12-other-patterns.md))

Onion architecture
:   Jeffrey Palermo's architecture of rings around the domain model —
    domain services, application services, then user interface,
    infrastructure, and tests — with all dependencies pointing inward.
    ([Chapter 07](chapters/07-onion-architecture.md))

Optimistic concurrency
:   Detecting, rather than preventing, simultaneous changes: a change is
    accepted only if the data still has the version the changer read.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Package
:   A named group of Java classes, matching a folder. The smallest unit of
    architecture in Java. ([Chapter 02](chapters/02-java-building-blocks.md))

Package-private
:   The visibility of a Java class or member without `public`,
    `protected`, or `private`: usable only within its package.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Pipes and filters
:   An architecture for processing, in which independent steps (filters)
    are connected by channels (pipes) that carry data from one to the
    next. ([Chapter 12](chapters/12-other-patterns.md))

Port
:   In hexagonal architecture, an interface at the edge of the
    application, owned and designed by the application.
    ([Chapter 06](chapters/06-hexagonal-architecture.md))

Presenter
:   In clean architecture, the class that receives a use case's response
    model through the output boundary and turns it into a view model. In
    MVP, the class that also handles user input.
    ([Chapter 08](chapters/08-clean-architecture.md),
    [Chapter 12](chapters/12-other-patterns.md))

Projection
:   Code that listens to events and keeps a read model up to date.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Pure function
:   A function whose result depends only on its inputs, and which changes
    nothing outside itself. ([Chapter 12](chapters/12-other-patterns.md))

Query
:   A request for information that changes nothing. In CQRS, queries go
    to the read side. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Read model
:   Data shaped for reading — for one screen or one report — and kept up
    to date from the write side.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Record
:   A short Java class declaration, since Java 16, for classes that only
    hold data. The compiler adds constructor, accessors, `equals`,
    `hashCode`, and `toString`.
    ([Chapter 02](chapters/02-java-building-blocks.md))

Repository
:   An object that behaves like a collection of entities: find them, put
    them back. It hides how they are stored.
    ([Chapter 06](chapters/06-hexagonal-architecture.md))

Request model, response model
:   In clean architecture, plain data structures that carry a use case's
    input and output across its boundaries.
    ([Chapter 08](chapters/08-clean-architecture.md))

Robustness analysis
:   Drawing the boundaries, controls, and entities each step of a use
    case needs, to check that the use case is complete. Made popular by
    the ICONIX process. ([Chapter 05](chapters/05-entity-control-boundary.md))

Screaming architecture
:   Robert C. Martin's advice that the top-level structure of the code
    should show what the application does, not which framework it uses.
    ([Chapter 08](chapters/08-clean-architecture.md))

Sealed interface
:   A Java interface, since Java 17, that lists the only types allowed to
    implement it, so that a `switch` can cover them all.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Slice
:   In vertical slice architecture, everything needed to handle one kind
    of request, from endpoint to database.
    ([Chapter 09](chapters/09-vertical-slice-architecture.md))

Snapshot
:   In event sourcing, a saved state after many events, so that replay
    can start from it. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Spring Modulith
:   A Spring project that detects the modules of an application from its
    packages, verifies their boundaries, and supports events and tests
    between modules. ([Chapter 11](chapters/11-modular-monolith.md))

Stream (of events)
:   All events of one entity, in order.
    ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Stub
:   A test object that returns fixed answers, such as a clock that always
    shows the same day. ([Chapter 02](chapters/02-java-building-blocks.md))

System architecture
:   How several applications and services work together. Compare
    *application architecture*.
    ([Chapter 01](chapters/01-why-architecture-matters.md))

Tier
:   A physical place where code runs: browser, application server,
    database server. Compare *layer*.
    ([Chapter 04](chapters/04-layered-architecture.md))

Transaction
:   A group of database changes that are saved together, or not at all.
    ([Chapter 03](chapters/03-the-running-example.md),
    [Chapter 06](chapters/06-hexagonal-architecture.md))

Transaction script
:   A style in which each user action is one procedure that works
    directly on data, with the rules inside it.
    ([Chapter 04](chapters/04-layered-architecture.md))

Upcasting
:   Converting an old version of a stored event into the current version
    when it is loaded. ([Chapter 10](chapters/10-cqrs-and-event-sourcing.md))

Use case
:   A description of one goal a user reaches with the system, step by
    step. Introduced by Ivar Jacobson; at the center of ECB, hexagonal,
    and clean architecture. ([Chapter 03](chapters/03-the-running-example.md))

Value object
:   A small, usually immutable object defined only by its values, such
    as `Money` or `MemberId`. Two value objects with the same values are
    equal. ([Chapter 03](chapters/03-the-running-example.md))

Vertical slice architecture
:   Jimmy Bogard's architecture that organizes code by request, with
    little coupling between slices and much within each.
    ([Chapter 09](chapters/09-vertical-slice-architecture.md))

View model
:   Data prepared for display: formatted, worded, ready to show. Used in
    clean architecture and in MVVM.
    ([Chapter 08](chapters/08-clean-architecture.md),
    [Chapter 12](chapters/12-other-patterns.md))

## Abbreviations

| Abbreviation | Stands for |
| --- | --- |
| ADR | Architecture decision record |
| API | Application programming interface |
| BCE | Boundary-Control-Entity |
| CDI | Contexts and Dependency Injection (Jakarta EE) |
| CQRS | Command Query Responsibility Segregation |
| CQS | Command–query separation |
| CRUD | Create, read, update, delete |
| DCI | Data, Context, and Interaction |
| DDD | Domain-driven design |
| DIP | Dependency inversion principle |
| ECB | Entity-Control-Boundary |
| GDPR | General Data Protection Regulation (EU) |
| ICONIX | A use-case-driven modelling process (a name, not an abbreviation) |
| JAX-RS | Jakarta RESTful Web Services |
| JDBC | Java Database Connectivity |
| JPA | Jakarta Persistence (formerly Java Persistence API) |
| MVC | Model-View-Controller |
| MVP | Model-View-Presenter |
| MVVM | Model-View-ViewModel |
| OOSE | Object-Oriented Software Engineering, Jacobson's 1992 method and book |
| SMTP | Simple Mail Transfer Protocol |
| SOA | Service-oriented architecture |
| SQL | Structured Query Language |
| UML | Unified Modeling Language |
