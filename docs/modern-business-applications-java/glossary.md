# Glossary

Short explanations of the terms this book uses. The chapter named at the end
of an entry explains the term in depth. Abbreviations are listed at the
[end of this page](#abbreviations).

## Terms

Access control
:   Deciding who may do what. In this book, Keycloak manages who may use which
    part of the application, and the core decides rules that depend on a
    specific ticket or contract. (Chapters 07 and 17)

Access token
:   A short-lived credential that a client sends with each request to show
    that it may act for a user. Keycloak issues it after the user logs in.
    (Chapter 07)

Adapter
:   Code that connects the core to one specific technology. *Driving*
    adapters receive requests from outside, such as the REST API, the MCP
    server, or a Kafka consumer. *Driven* adapters carry out the core's
    requests, such as storing a ticket in PostgreSQL. Adapters translate;
    they do not make business decisions. (Chapter 04)

Agent
:   Two different things in this book. A *support agent* is a person in a
    support team who works on tickets. An *AI agent* is software that works
    toward a goal by deciding for itself which tools to call; it reaches the
    application through MCP. When the meaning is not clear from the context,
    the book uses the full term.

Aggregate
:   A group of domain objects that are always changed together and kept
    consistent in one transaction, such as a ticket with its comments. Other
    code refers to an aggregate only by its ID. (Chapter 03)

AI gateway
:   The single way from the application to AI models. It holds the
    provider keys, routes requests to the right model, limits tokens, falls
    back to another model when one fails, and records usage and cost. In this
    book, it runs outside the application's cluster as a central service that
    all applications share, built with Envoy AI Gateway. (Chapters 09 and 19)


API gateway
:   The single entry point in front of the application. It ends TLS, routes
    requests to the frontend or the backend, applies rate limits, and rejects
    requests without a valid token. In this book, it runs outside the
    application's cluster as the company's central entry point, built with
    Envoy Gateway. (Chapters
    09 and 23)

Architecture test
:   An automated test that checks the structure of the code instead of its
    behavior, for example that the core does not use Quarkus, or that one
    module does not read another module's tables. This book uses ArchUnit.
    (Chapters 11 and 20)

Argo CD
:   A tool that keeps a Kubernetes cluster in the state described in a Git
    repository. See *GitOps*. (Chapter 23)

Backend for frontend
:   A part of the backend that serves one particular frontend. In this book,
    it handles the login for the React app: Quarkus keeps the user's tokens on
    the server and gives the browser only a session cookie. (Chapters 17 and
    18)

Bounded context
:   A part of the business in which every term has one clear meaning. The
    same word can mean different things in different contexts: a "customer"
    in the Customers module carries a contract; in the Tickets module it is
    just the organization a ticket belongs to. In this book, each bounded
    context becomes one business module. (Chapter 03)

Business module
:   One of the four parts of the helpdesk application: Customers, Tickets,
    Teams, and Service levels. Each has its own core, adapters, database
    tables, and events. (Chapters 04 and 11)

Container image
:   A packaged application with everything it needs to run, which a container
    runtime such as Kubernetes can start anywhere. (Chapter 22)

Contract
:   In the running example, the support agreement with a customer
    organization. It sets the response and resolution times for each ticket
    priority.

Core
:   The center of a hexagonal application: the domain model and the use
    cases, written in plain Java, with no dependency on frameworks,
    databases, or protocols. (Chapter 04)

Dead-letter topic
:   A Kafka topic that receives events a consumer could not process, even
    after retries, so that they do not block the events behind them and can
    be examined later. (Chapter 16)

Dev Services
:   A Quarkus feature that starts the infrastructure an application needs,
    such as PostgreSQL, Kafka, Keycloak, or Grafana, in containers
    automatically during development and tests. (Chapters 20 and 22)

Domain event
:   A record of something that happened in the business, named in the past
    tense, such as `TicketCreated` or `DeadlineMissed`. Modules inform each
    other through domain events instead of calling each other. (Chapters 03
    and 16)

Domain model
:   The classes that represent the business concepts and their rules, such
    as tickets, priorities, and deadlines. (Chapters 03 and 12)

Domain-driven design
:   An approach to software design that starts from the business: its
    language, its rules, and the borders between its parts. (Chapter 03)

Embedding
:   A list of numbers that represents the meaning of a text. Texts with
    similar meaning have embeddings that are close to each other, which makes
    *vector search* possible. (Chapter 19)


End-to-end test
:   A test that uses the whole running system the way a user does, from the
    browser through the gateway to the database. This book uses Playwright.
    (Chapter 20)

Escalation
:   In the running example, raising a ticket's attention when its deadline
    is at risk, for example by notifying the team lead. (Chapter 12)

Eventual consistency
:   Data in different modules may disagree for a short time, until the
    events between them have been processed. The opposite is *strong
    consistency* inside one aggregate. (Chapter 05)

Evaluation set
:   A fixed collection of real examples with known good answers, such as
    past tickets with their correct team. It measures how well an AI feature
    works, and whether a new model or prompt makes it better or worse.
    (Chapter 20)


Flyway
:   A tool that changes the database schema step by step, with versioned SQL
    scripts that run when the application starts. (Chapter 14)

GitOps
:   Running a system from a Git repository: every change to the deployment is
    a commit, and a tool such as Argo CD applies it to the cluster. (Chapter
    23)

Grafana stack
:   The observability tools used in this book. Grafana Alloy collects the
    data inside the cluster; Mimir stores metrics, Loki stores logs, Tempo
    stores traces, and Grafana shows dashboards and sends alerts. All but
    Alloy run outside the cluster as a central service. (Chapter 21)

Helm chart
:   A package that describes how to install an application on Kubernetes,
    with settings that can differ per environment. (Chapter 23)

Hexagonal architecture
:   An architecture with a core of business logic and adapters around it,
    connected through ports that the core defines. Also called *ports and
    adapters*. (Chapter 04)

Hibernate ORM with Panache
:   The persistence library used in the adapters of this book. Hibernate maps
    Java objects to database tables; Panache makes the common cases shorter.
    (Chapter 14)

Idempotent consumer
:   A consumer that gives the same result whether it processes an event once
    or several times. Kafka may deliver an event more than once, so every
    consumer in this book is idempotent. (Chapter 16)

Identity provider
:   The service where users log in and that issues tokens. This book uses
    Keycloak. (Chapter 07)

Incident
:   An unplanned problem with a running system, such as a module that cannot
    reach Kafka. In this book, the central log monitoring opens incidents in
    the IT ticket system automatically. (Chapter 21)

IT ticket system
:   The system in which the company's IT departments track incidents and
    requests, such as ServiceNow or Jira Service Management. Not to be
    confused with the helpdesk this book builds, which serves the company's
    customers. (Chapters 09 and 21)

Kafka
:   A platform that stores events in topics and delivers them to any number
    of consumers. In this book, all events between modules and to other
    systems travel through a central Kafka cluster outside the application's
    cluster. (Chapters 06 and 16)

Keycloak
:   An open-source identity provider. In this book, it runs outside the
    application's cluster as the company's central identity provider,
    handles login, and manages access control: users, groups, roles, and
    permissions. (Chapter 17)

Kubernetes
:   A platform that runs containers on a cluster of machines and keeps them
    running. (Chapters 09 and 23)

LangChain4j
:   A Java library for working with AI models: prompts, structured
    output, embeddings, and tools. Quarkus integrates it with the Quarkus
    LangChain4j extension. (Chapter 19)


Large language model
:   An AI model trained on large amounts of text that can understand and
    produce language. In this book, it suggests a category, priority, and
    team for new tickets and writes summaries. It only proposes; the core
    decides. (Chapters 04 and 19)


Log monitoring
:   A central service that collects the logs of many applications and
    watches them for known problems. When a rule matches, it opens an
    incident in the IT ticket system. (Chapters 09 and 21)

MCP server
:   The adapter that offers the application's use cases to AI agents as
    *tools* through the Model Context Protocol. In this book, it is built with
    the Quarkus MCP Server extension and checks the same permissions as the
    REST API. (Chapters 06 and 15)


Modular monolith
:   One deployable application that is divided into business modules with
    clear borders. It is simpler to run than separate services, and a module
    can still be moved into its own service later. (Chapter 04)

Multi-tenancy
:   Serving several customer organizations from one application while
    keeping their data apart. In the running example, a customer contact sees
    only the tickets of their own organization. (Chapter 07)

Native image
:   A Java application compiled ahead of time into a standalone executable.
    It starts faster and uses less memory, but takes longer to build.
    (Chapter 22)

Object storage
:   Storage for whole files, each kept under a name in a *bucket* and read
    and written over HTTP. In this book, ticket attachments are stored in
    S3-compatible object storage outside the cluster. (Chapter 14)

Observability
:   Being able to tell what a running system is doing, and why, from what it
    reports: logs, metrics, and traces. (Chapters 09 and 21)

Open-weight model
:   An AI model whose weights are published, so a company can run it on
    its own hardware, for example with vLLM on its own GPU servers, and keep data
    inside the company. (Chapters 19 and 23)


OpenAPI
:   A standard format that describes a REST API: its paths, parameters, and
    data. This book generates the TypeScript client of the React app from it.
    (Chapters 15 and 18)

OpenTelemetry
:   An open standard and set of libraries for collecting logs, metrics, and
    traces in the same way from any application. (Chapter 21)

Outbox
:   A table in the module's own database where events are written in the
    same transaction as the business change. A separate step then publishes
    them to Kafka. This way, an event is never lost and never sent for a
    change that was rolled back. Also called *transactional outbox*.
    (Chapters 05 and 16)

Partition
:   A part of a Kafka topic. Events with the same key, such as the same
    ticket ID, go to the same partition and stay in order. (Chapter 06)

Pattern matching
:   A Java feature that tests the type and shape of a value and takes it
    apart in one step, for example in a `switch` over the states of a ticket.
    (Chapter 02)

Platform team
:   A team or department that provides a shared service, such as the
    Kubernetes cluster, the database, or Kafka, for many applications. In a
    large enterprise, the application team uses these services and supplies
    its own configuration for them as code. (Chapters 09 and 23)

Policy enforcer
:   The part of the Quarkus Keycloak Authorization extension that checks
    every request against the permissions defined in Keycloak. (Chapter 17)

Port
:   An interface that the core defines. *Driving* ports are the use cases
    that the outside world may call, such as "create a ticket". *Driven*
    ports describe what the core needs, such as "save a ticket" or "publish
    an event". (Chapters 04 and 13)

Quarkus
:   The Java framework used for the backend adapters in this book. It is
    built for containers and Kubernetes, and can also produce native images.
    (Chapter 11)

React
:   The JavaScript library used for the frontend in this book, written in
    TypeScript. (Chapter 18)

Record
:   A Java class that only carries data, declared in one line, with
    equality, hash code, and accessors generated. Records suit value objects
    and events well. (Chapter 02)

Resolution time
:   In the running example, the time within which a ticket must be solved,
    as set by the customer's contract. Compare *response time*.

Response time
:   In the running example, the time within which a support agent must first
    reply to a new ticket, as set by the customer's contract. Compare
    *resolution time*.

Schema registry
:   A service that stores the agreed format of each kind of event, so that
    producers and consumers can check that they understand each other.
    (Chapter 16)

Sealed type
:   A Java interface or class that lists all of its subtypes. The compiler can
    then check that code handles every case, for example every state of a
    ticket. (Chapters 02 and 12)

Service level
:   The promised quality of a service, here the response and resolution times
    in a customer's contract. The Service levels module tracks these
    deadlines. (Chapter 12)

Single-page application
:   A web application that loads once and then updates the page in the
    browser, fetching data from an API. The React frontend in this book is
    one. (Chapter 18)

Static content
:   Files that are the same for every user, such as the built React app,
    style sheets, and images. In this book, they are kept in a storage
    bucket outside the cluster and served through the API gateway, not by
    the backend. (Chapters 09 and 22)

Structured output
:   An answer from a model in a fixed format, such as JSON with given
    fields, instead of free text. The core can then check every field like
    any other input. (Chapter 19)


Ticket
:   In the running example, one support request from a customer, from its
    creation to its closure. (Chapter 12)

Topic
:   A named stream of events in Kafka, such as `tickets`. (Chapter 06)

Trace
:   The record of one request on its way through the system, from the
    browser through the gateway and the backend to Kafka and the database.
    (Chapter 21)

Use case
:   One thing the application does for its users, in the language of the
    business, such as "assign a ticket to a team". Use cases are the driving
    ports of the core. (Chapter 13)

Value object
:   A domain object defined only by its values, with no identity of its own,
    such as a priority or a time span. Two value objects with the same values
    are equal. (Chapter 03)

Vector search
:   Finding the stored items whose embeddings are closest to a given one,
    for example solved tickets similar to a new ticket. This book uses
    pgvector in PostgreSQL. (Chapter 19)


Virtual thread
:   A lightweight Java thread. An application can run many thousands of them,
    so blocking code, such as waiting for the database, scales without
    complex asynchronous programming. (Chapter 02)

## Abbreviations

| Abbreviation | Meaning |
| --- | --- |
| ACID | Atomicity, consistency, isolation, durability: the guarantees of a database transaction |
| AKS | Azure Kubernetes Service |
| API | Application programming interface |
| BFF | Backend for frontend |
| CD | Continuous delivery: automatically deploying every change that passes the pipeline |
| CDI | Contexts and Dependency Injection: the Jakarta standard for dependency injection that Quarkus uses |
| CDN | Content delivery network: servers close to users that cache static content |
| CI | Continuous integration: the automated build and test pipeline |
| CSS | Cascading Style Sheets |
| DDD | Domain-driven design |
| EKS | Amazon Elastic Kubernetes Service |
| GKE | Google Kubernetes Engine |
| HTML | Hypertext Markup Language |
| HTTP | Hypertext Transfer Protocol |
| IdP | Identity provider |
| ITSM | IT service management: how a company's IT departments handle incidents, requests, and changes |
| JPA | Jakarta Persistence: the standard Java API for object-relational mapping |
| JSON | JavaScript Object Notation |
| JVM | Java Virtual Machine |
| JWT | JSON Web Token |
| LLM | Large language model |
| LTS | Long-term support |
| MCP | Model Context Protocol: the open protocol AI agents use to call tools |
| OIDC | OpenID Connect: user login built on OAuth 2 |
| OPA | Open Policy Agent: a general-purpose policy engine |
| ORM | Object-relational mapper |
| OTLP | OpenTelemetry Protocol: the format for sending logs, metrics, and traces |
| PKCE | Proof Key for Code Exchange: protects the OAuth login flow against stolen codes |
| REST | Representational State Transfer: the common style for HTTP APIs |
| S3 | Simple Storage Service: Amazon's object storage, whose API many other storage products also offer |
| SLA | Service-level agreement |
| SPA | Single-page application |
| SQL | Structured Query Language |
| TLS | Transport Layer Security |
| UI | User interface |
