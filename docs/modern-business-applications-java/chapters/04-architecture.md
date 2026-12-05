# 04 — Architecture: hexagon and modular monolith

!!! abstract "In short"
    - Each module of the application is a **hexagon**: a core of plain Java
      with the business rules, and **adapters** around it that connect the
      core to the outside world through **ports** the core defines.
    - Dependencies point inward. The core knows nothing about Quarkus, HTTP,
      MCP, Kafka, PostgreSQL, or AI models.
    - The whole application is a **modular monolith**: one deployable
      application, divided into modules that own their data and talk to
      each other only through events.
    - The build and automated tests enforce these borders. Splitting a
      module into its own service later is a small step, not a rewrite.

## The problem: rules that leak everywhere

Many business applications start with a simple layering: controllers on
top, services in the middle, the database at the bottom. A few years
later, the picture looks different.

The rule "only an agent of the assigned team may resolve a ticket" is now
checked in the REST controller, checked again in the React app, and has
been forgotten in the batch import. The service classes use the
framework's annotations, its transaction handling, and its HTTP client, so
a framework upgrade touches every one of them. When an MCP server for AI
agents is added, it calls the application's own REST API, or copies the
service code, because the services expect HTTP request objects. And to get
the customer's contract level, the ticket service joins the customer tables
directly, so the Customers team can no longer change its tables without
breaking Tickets.

Two ideas prevent this. Inside a module, **hexagonal architecture** keeps
the rules in a core that nothing technical can reach into. Between modules,
the **modular monolith** keeps the borders that domain-driven design found
([Chapter 03](03-domain-modelling.md)).

## Hexagonal architecture

Alistair Cockburn described hexagonal architecture, also called *ports and
adapters*. It divides an application into three parts. (The hexagon is only
a picture; the number of sides means nothing.)

At the center is the **core**. It holds the domain model and the **use
cases**: what the application does, in the language of the business, such
as "create a ticket" or "assign a ticket to a team". The core is plain
Java.

The core talks to the outside world only through **ports**, which are
interfaces that the core itself defines. *Driving ports*, also called
inbound ports, are the use cases that the outside world may call. *Driven
ports*, or outbound ports, describe what the core needs from the outside
world, such as "save a ticket", "publish an event", or "propose a team for
this ticket".

**Adapters** connect a port to one specific technology. *Driving adapters*
receive requests and call a use case; a REST resource, an MCP tool, a Kafka
consumer, and a test are all driving adapters. *Driven adapters* implement
a driven port. A PostgreSQL repository, a Kafka publisher, a client for the
AI gateway, and an in-memory fake for tests are examples.

```mermaid
flowchart LR
    subgraph Driving["Driving adapters"]
        REST[REST resource]
        MCP[MCP tool]
        KIN[Kafka consumer]
        TEST[Test]
    end
    subgraph Core["Core of the Tickets module"]
        UC[Use cases<br/>driving ports]
        DOM[Domain model]
        OUT[Driven ports]
        UC --> DOM
        UC --> OUT
    end
    subgraph Driven["Driven adapters"]
        DB[(PostgreSQL<br/>repository)]
        KOUT[Kafka publisher<br/>via outbox]
        AI[AI gateway client]
        FS[File storage]
    end
    REST --> UC
    MCP --> UC
    KIN --> UC
    TEST --> UC
    OUT -. implemented by .-> DB
    OUT -. implemented by .-> KOUT
    OUT -. implemented by .-> AI
    OUT -. implemented by .-> FS
```

One rule makes all of this work, the **dependency rule**: source code
dependencies point inward. Adapters depend on the core. The core never
imports an adapter, a framework class, or a client library.

### Ports in the helpdesk

Here are the ports of the Tickets module, written in the language of the
business:

| Port | Kind | Example |
| --- | --- | --- |
| `CreateTicket` | Driving | A customer contact reports a problem |
| `ResolveTicket` | Driving | A support agent resolves a ticket with a solution |
| `ReopenTicket` | Driving | A customer says the problem is not solved |
| `Tickets` | Driven | Load and save ticket aggregates |
| `TicketEvents` | Driven | Publish domain events |
| `TriageAdvisor` | Driven | Propose category, priority, and team for a new ticket |
| `Attachments` | Driven | Store and fetch the files of a ticket |

Notice what is absent: there is no "TicketController", no "TicketEntity",
and no "KafkaService". Those are adapter names. A port is named after what
the business needs, not after how it is done.

### AI models are driven adapters

An AI model is a driven adapter like any other. The core defines a port
such as `TriageAdvisor`, which returns a typed proposal. The adapter behind
it builds the prompt, calls the model through the AI gateway, and turns the
answer into that type.

The core treats the proposal as untrusted input. It checks that the
proposed category exists, that the proposed team serves this customer, and
that the priority is allowed. Then a support agent, or a business rule,
decides. The model only proposes.

This has practical benefits. Replacing the model, adding a fallback, or
using a simple rule instead of a model changes one adapter. And tests use a
fake advisor that returns fixed proposals, so they are fast and cost
nothing.

### Where each concern lives

| Concern | Where it lives |
| --- | --- |
| Business rules and invariants | Core: domain model |
| Data-dependent permission checks | Core: use cases |
| Checking model proposals | Core: use cases and policies |
| HTTP status codes, JSON, OpenAPI | Driving adapter: REST |
| MCP tool names and descriptions | Driving adapter: MCP |
| SQL, tables, Flyway migrations | Driven adapter: persistence |
| Kafka topics, serialization, outbox | Adapters: messaging |
| Prompts, model names, AI gateway | Driven adapter: AI |
| Login, tokens, role checks per endpoint | Framework and Keycloak, before the adapter |
| Wiring adapters to ports | Composition root |

### The composition root

Something has to create the adapters and hand them to the core. This place
is called the **composition root**. In this book, it is the adapters module
of each business module: Quarkus creates the adapters, and small *producer*
methods create the core's use cases with the right adapters. The core
classes themselves carry no framework annotations; they are created like
any other Java object.

### Inside the core

The core itself has two parts. The **domain** holds entities, value
objects, aggregates, domain events, and policies, and it has no
dependencies at all, not even on the ports. The **application** part holds
the use cases and the driven ports. A use case loads aggregates through a
port, calls the domain, and then saves and publishes the results.

```text
tickets/core/src/main/java/.../tickets/
├── domain/         Ticket, TicketState, Priority, TicketCreated, ...
└── application/    CreateTicket, ResolveTicket, Tickets (port), TriageAdvisor (port), ...
```

## The modular monolith

The four bounded contexts become four **business modules**, and the whole
application is a **modular monolith**: one deployable application, divided
into modules with clear borders.

```mermaid
flowchart TB
    subgraph App["One deployable application"]
        subgraph C["Customers"]
            C1[core] --- C2[adapters]
        end
        subgraph K["Tickets"]
            K1[core] --- K2[adapters]
        end
        subgraph M["Teams"]
            M1[core] --- M2[adapters]
        end
        subgraph S["Service levels"]
            S1[core] --- S2[adapters]
        end
    end
    S2 <--> KF{{Kafka}}
    M2 <--> KF
    K2 <--> KF
    C2 <--> KF
```

Each module owns everything that belongs to it. Besides its core and its
adapters, that includes a database schema that no other module reads,
Kafka topics to which only it writes, and, if it stores files, its own
storage bucket.

Modules talk to each other **only through domain events on Kafka**. When
the Tickets module needs the customer's contract level, it does not ask the
Customers module. It keeps its own copy, updated from `ContractChanged`
events ([Chapter 05](05-data-and-consistency.md)).

This is stricter than many modular monoliths, which allow modules to call
each other's interfaces within the same process. The strictness has a
purpose: a module that already communicates only through Kafka and owns
its data can move into its own service without changing how it works.

### Enforcing the borders

Borders that are only written down in a wiki do not survive the first
deadline. This book therefore lets the build enforce them. Each business
module consists of two Maven modules, `core` and `adapters`. The `core`
module has no dependency on Quarkus or any other framework, so code there
*cannot* use them; the compiler simply refuses. And no business module
depends on another business module.

Some rules are beyond what the build can express. For those, architecture
tests written with ArchUnit check that the domain does not use the
application part, that adapters do not call each other across modules, and
that only a module's own adapters touch its tables. They run with every
build, like any other test.

## When microservices are worth it

A **microservice** architecture splits the application into separately
deployed services. It brings real benefits, and real costs:

| Benefit | Cost |
| --- | --- |
| Teams release independently | Many deployments, pipelines, and versions to coordinate |
| Services scale independently | Network calls that can fail, time out, or be slow |
| A failure stays in one service | Distributed debugging and tracing are required |
| Different technology per service | More infrastructure to request from other departments |

Microservices are worth their cost when several teams must release
independently, when parts of the application see very different load, or
when rules require strict isolation. They are not worth it for one team
building one application, which is how most applications start.

The modular monolith keeps the option open. Because modules already own
their data and communicate through Kafka, moving the Service levels module
into its own service later means building it as its own application,
deploying it, and no longer starting it inside the monolith. [Chapter 24](24-evolving.md)
does exactly that.

## Compared with other styles

The most common alternative is the **layered architecture**, which puts
the database at the bottom and lets the business logic depend on it. The
hexagon reverses that dependency and gives every entry point the same
standing.

**Clean architecture** and **onion architecture** follow the same
dependency rule as the hexagon, and are compatible with everything in this
book. **Entity-Control-Boundary** also puts use cases at the center, but
does not say which way dependencies point. The
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/16-hexagonal-vs-ecb.md)
compares it with the hexagon in detail.

## Where this is applied

[Chapter 11](11-project-setup.md) sets up the Maven modules and the architecture tests. [Chapter 13](13-use-cases-and-ports.md)
builds the use cases and ports of the Tickets module. Chapters 14 to 19
build the adapters, one technology at a time, and [Chapter 19](19-ai-features.md) puts the AI
model behind its port.
