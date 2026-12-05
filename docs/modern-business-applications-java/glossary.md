# Glossary

Short explanations of the terms this book uses. The chapter named at the end
of an entry explains the term in depth. Abbreviations are listed at the
[end of this page](#abbreviations).

## Terms

Access control
:   Deciding who may do what. In this book, Keycloak manages who may use which
    part of the application, and the core decides rules that depend on a
    specific ticket or contract. ([Chapter 07](chapters/07-security-and-identity.md) and [Chapter 17](chapters/17-security-with-keycloak.md))

Access token
:   A short-lived credential that a client sends with each request to show
    that it may act for a user. Keycloak issues it after the user logs in.
    ([Chapter 07](chapters/07-security-and-identity.md))

Actor
:   The application's description of who is acting: the user, their
    organization, permissions, and teams, the channel, and the AI agent or
    partner system acting for them. Driving adapters build it from the
    token; the core uses it for its permission checks. ([Chapter 07](chapters/07-security-and-identity.md) and [Chapter 17](chapters/17-security-with-keycloak.md))

Adapter
:   Code that connects the core to one specific technology. *Driving*
    adapters receive requests from outside, such as the REST API, the MCP
    server, or a Kafka consumer. *Driven* adapters carry out the core's
    requests, such as storing a ticket in PostgreSQL. Adapters translate;
    they do not make business decisions. ([Chapter 04](chapters/04-architecture.md))

Advisory lock
:   A lock in PostgreSQL that the application takes and releases by name, for
    its own purposes. The outbox relay uses one so that only one instance
    publishes a module's events at a time. ([Chapter 16](chapters/16-events-with-kafka.md))

Agent
:   Two different things in this book. A *support agent* is a person in a
    support team who works on tickets. An *AI agent* is software that works
    toward a goal by deciding for itself which tools to call; it reaches the
    application through MCP. When the meaning is not clear from the context,
    the book uses the full term.

Aggregate
:   A group of domain objects that are always changed together and kept
    consistent in one transaction, such as a ticket with its comments. Other
    code refers to an aggregate only by its ID. ([Chapter 03](chapters/03-domain-modelling.md))

AI gateway
:   The single way from the application to AI models. It holds the
    provider keys, routes requests to the right model, limits tokens, falls
    back to another model when one fails, and records usage and cost. In this
    book, it runs outside the application's cluster as a central service that
    all applications share, built with Envoy AI Gateway. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 19](chapters/19-ai-features.md))

Always-valid domain model
:   A model in which every object checks its rules when it is created or
    changed, so that an object that exists is always valid. No one has to
    remember to call an `isValid()` method. ([Chapter 03](chapters/03-domain-modelling.md))

Anemic domain model
:   A model whose classes have only data and getters and setters, while all
    rules live in service classes around them. It looks like domain-driven
    design but protects no invariants. ([Chapter 03](chapters/03-domain-modelling.md))

Anti-corruption layer
:   An adapter between a bounded context and a system it does not control,
    such as an email system or a partner's monitoring. It translates the
    foreign model into the context's own language and back, keeps foreign
    identifiers to itself, and rejects what does not fit, so that foreign
    terms never reach the core. ([Chapter 03](chapters/03-domain-modelling.md) and [Chapter 06](chapters/06-integration.md))

API gateway
:   The single entry point in front of the application. It ends TLS, routes
    requests to the frontend or the backend, applies rate limits, and rejects
    requests without a valid token. In this book, it runs outside the
    application's cluster as the company's central entry point, built with
    Envoy Gateway. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 23](chapters/23-running-on-kubernetes.md))

Architecture decision record
:   A short text in the repository that records one design decision: the
    situation, the options, the choice, and its consequences. ([Chapter 10](chapters/10-change-over-time.md))

Architecture test
:   An automated test that checks the structure of the code instead of its
    behavior, for example that the core does not use Quarkus, or that one
    module does not read another module's tables. This book uses ArchUnit.
    ([Chapter 11](chapters/11-project-setup.md) and [Chapter 20](chapters/20-testing.md))

Argo CD
:   A tool that keeps a Kubernetes cluster in the state described in a Git
    repository. See *GitOps*. ([Chapter 23](chapters/23-running-on-kubernetes.md))

Backend for frontend
:   A part of the backend that serves one particular frontend. In this book,
    it handles the login for the React app: Quarkus keeps the user's tokens
    out of reach of the browser's scripts and gives the browser only a
    session cookie. ([Chapter 17](chapters/17-security-with-keycloak.md) and [Chapter 18](chapters/18-react-frontend.md))

Bounded context
:   A part of the business in which every term has one clear meaning. The
    same word can mean different things in different contexts: a "customer"
    in the Customers module carries a contract; in the Tickets module it is
    just the organization a ticket belongs to. In this book, each bounded
    context becomes one business module. ([Chapter 03](chapters/03-domain-modelling.md))

Business module
:   One of the four parts of the helpdesk application: Customers, Tickets,
    Teams, and Service levels. Each has its own core, adapters, database
    tables, and events. ([Chapter 04](chapters/04-architecture.md) and [Chapter 11](chapters/11-project-setup.md))

Change data capture
:   Reading the change log of a database and publishing each change as an
    event, for example with Debezium. Useful to keep a new system in step
    with an old one. ([Chapter 10](chapters/10-change-over-time.md))

Composite role
:   A role that contains other roles. In the helpdesk, *team lead* contains
    *support agent*, so team leads automatically get every permission of
    support agents. ([Chapter 07](chapters/07-security-and-identity.md))

Composition root
:   The place where the adapters are created and handed to the core. In
    this book, producer methods in each module's adapters create the use
    cases with the adapters that implement their ports. ([Chapter 04](chapters/04-architecture.md) and [Chapter 13](chapters/13-use-cases-and-ports.md))

Consumer group
:   A set of Kafka consumers that share the work of reading a topic. Each
    event reaches one member of the group. ([Chapter 06](chapters/06-integration.md))

Container image
:   A packaged application with everything it needs to run, which a container
    runtime such as Kubernetes can start anywhere. ([Chapter 22](chapters/22-build-and-ship.md))

Context map
:   A picture of the bounded contexts of a domain and how they depend on
    each other. ([Chapter 03](chapters/03-domain-modelling.md))

Contract
:   In the running example, the support agreement with a customer
    organization. It sets the response and resolution times for each ticket
    priority.

Core
:   The center of a hexagonal application: the domain model and the use
    cases, written in plain Java, with no dependency on frameworks,
    databases, or protocols. ([Chapter 04](chapters/04-architecture.md))

Dead-letter topic
:   A Kafka topic that receives events a consumer could not process, even
    after retries, so that they do not block the events behind them and can
    be examined later. ([Chapter 16](chapters/16-events-with-kafka.md))

Decorator
:   A class that implements the same interface as another, passes every call
    on to it, and adds something on the way. The helpdesk measures its use
    cases with decorators, so the use cases themselves stay free of
    metrics. ([Chapter 21](chapters/21-observability.md))

Dev Services
:   A Quarkus feature that starts the infrastructure an application needs,
    such as PostgreSQL, Kafka, Keycloak, or Grafana, in containers
    automatically during development and tests. ([Chapter 20](chapters/20-testing.md) and [Chapter 22](chapters/22-build-and-ship.md))

Domain event
:   A record of something that happened in the business, named in the past
    tense, such as `TicketCreated` or `DeadlineMissed`. Modules inform each
    other through domain events instead of calling each other. ([Chapter 03](chapters/03-domain-modelling.md) and [Chapter 16](chapters/16-events-with-kafka.md))

Domain model
:   The classes that represent the business concepts and their rules, such
    as tickets, priorities, and deadlines. ([Chapter 03](chapters/03-domain-modelling.md) and [Chapter 12](chapters/12-domain-core.md))

Domain-driven design
:   An approach to software design that starts from the business: its
    language, its rules, and the borders between its parts. ([Chapter 03](chapters/03-domain-modelling.md))

Drift
:   A difference between the infrastructure described in code and the
    infrastructure as it really is, usually caused by a change made by hand.
    ([Chapter 09](chapters/09-running-in-the-cloud.md))

Dual-write problem
:   The risk of writing to two systems, such as the database and Kafka,
    without a shared transaction: a crash between the two writes leaves them
    out of step. The transactional outbox solves it. ([Chapter 05](chapters/05-data-and-consistency.md))

Embedding
:   A list of numbers that represents the meaning of a text. Texts with
    similar meaning have embeddings that are close to each other, which makes
    *vector search* possible. ([Chapter 19](chapters/19-ai-features.md))

End-to-end test
:   A test that uses the whole running system the way a user does, from the
    browser through the gateway to the database. This book uses Playwright.
    ([Chapter 20](chapters/20-testing.md))

Escalation
:   In the running example, raising a ticket's attention when its deadline
    is at risk, for example by notifying the team lead. ([Chapter 12](chapters/12-domain-core.md))

ETag
:   An HTTP header that identifies the version of a resource. The helpdesk
    sends the ticket's version as an `ETag`, and expects it back in
    `If-Match` when a ticket is changed, to detect changes made in the
    meantime. ([Chapter 15](chapters/15-rest-and-mcp.md))

Evaluation set
:   A fixed collection of real examples with known good answers, such as
    past tickets with their correct team. It measures how well an AI feature
    works, and whether a new model or prompt makes it better or worse.
    ([Chapter 20](chapters/20-testing.md))

Event sourcing
:   Storing only the events of an aggregate and rebuilding its current state
    from them. This book stores the current state and the events instead.
    ([Chapter 05](chapters/05-data-and-consistency.md))

Event storming
:   A workshop in which business experts and developers put the events of a
    domain, in time order, on a long wall, to discover rules, language, and
    the borders between contexts. ([Chapter 03](chapters/03-domain-modelling.md))

Eventual consistency
:   Data in different modules may disagree for a short time, until the
    events between them have been processed. The opposite is *strong
    consistency* inside one aggregate. ([Chapter 05](chapters/05-data-and-consistency.md))

Expand and contract
:   Changing a database or an interface in separate steps: add the new
    structure, move all users to it, then remove the old one. The running
    system keeps working throughout. ([Chapter 10](chapters/10-change-over-time.md))

Fake
:   A small working implementation of a port for tests, such as a repository
    that keeps tickets in a map. Unlike a mock, it behaves like the real
    thing, and a shared test suite checks that it does. ([Chapter 13](chapters/13-use-cases-and-ports.md) and [Chapter 20](chapters/20-testing.md))

Feature flag
:   A configuration switch that turns a feature on or off without a new
    release, for example for some customers first. ([Chapter 10](chapters/10-change-over-time.md))

Flyway
:   A tool that changes the database schema step by step, with versioned SQL
    scripts that run when the application starts. ([Chapter 14](chapters/14-persistence.md))

Functional interface
:   An interface with a single abstract method, which a lambda expression
    can implement. In the core, it is named after a business concept, such
    as `RoutingRule`. ([Chapter 02](chapters/02-modern-java.md))

GitOps
:   Running a system from a Git repository: every change to the deployment is
    a commit, and a tool such as Argo CD applies it to the cluster. ([Chapter 23](chapters/23-running-on-kubernetes.md))

Grafana stack
:   The observability tools used in this book. Grafana Alloy collects the
    data inside the cluster; Mimir stores metrics, Loki stores logs, Tempo
    stores traces, and Grafana shows dashboards and sends alerts. All but
    Alloy run outside the cluster as a central service. ([Chapter 21](chapters/21-observability.md))

Health check
:   An endpoint through which Kubernetes asks an instance whether it is
    alive, ready for requests, or still starting. ([Chapter 09](chapters/09-running-in-the-cloud.md))

Helm chart
:   A package that describes how to install an application on Kubernetes,
    with settings that can differ per environment. ([Chapter 23](chapters/23-running-on-kubernetes.md))

Hexagonal architecture
:   An architecture with a core of business logic and adapters around it,
    connected through ports that the core defines. Also called *ports and
    adapters*. ([Chapter 04](chapters/04-architecture.md))

Hibernate ORM with Panache
:   The persistence library used in the adapters of this book. Hibernate maps
    Java objects to database tables; Panache makes the common cases shorter.
    ([Chapter 14](chapters/14-persistence.md))

Idempotency key
:   A unique key that a caller sends with a request, so that a retry of the
    same request is recognized and not carried out twice. ([Chapter 06](chapters/06-integration.md))

Idempotent consumer
:   A consumer that gives the same result whether it processes an event once
    or several times. Kafka may deliver an event more than once, so every
    consumer in this book is idempotent. ([Chapter 16](chapters/16-events-with-kafka.md))

Identity provider
:   The service where users log in and that issues tokens. This book uses
    Keycloak. ([Chapter 07](chapters/07-security-and-identity.md))

Incident
:   An unplanned problem with a running system, such as a module that cannot
    reach Kafka. In this book, the central log monitoring opens incidents in
    the IT ticket system automatically. ([Chapter 21](chapters/21-observability.md))

Infrastructure as code
:   Describing infrastructure, such as Kafka topics, Keycloak roles, and
    Kubernetes deployments, in versioned files that a tool reads and
    applies, instead of setting it up by hand. ([Chapter 09](chapters/09-running-in-the-cloud.md))

Invariant
:   A business rule that must hold after every change of an aggregate, such
    as "a ticket can only be resolved with a solution text". ([Chapter 03](chapters/03-domain-modelling.md))

IT ticket system
:   The system in which the company's IT departments track incidents and
    requests, such as ServiceNow or Jira Service Management. Not to be
    confused with the helpdesk this book builds, which serves the company's
    customers. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 21](chapters/21-observability.md))

Kafka
:   A platform that stores events in topics and delivers them to any number
    of consumers. In this book, all events between modules and to other
    systems travel through a central Kafka cluster outside the application's
    cluster. ([Chapter 06](chapters/06-integration.md) and [Chapter 16](chapters/16-events-with-kafka.md))

Keycloak
:   An open-source identity provider. In this book, it runs outside the
    application's cluster as the company's central identity provider,
    handles login, and manages access control: users, groups, roles, and
    permissions. ([Chapter 17](chapters/17-security-with-keycloak.md))

Keyset pagination
:   Paging through a list by remembering the last item of the previous page,
    rather than by page numbers. It stays fast on late pages, and new items
    do not shift the pages. ([Chapter 14](chapters/14-persistence.md))

Kubernetes
:   A platform that runs containers on a cluster of machines and keeps them
    running. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 23](chapters/23-running-on-kubernetes.md))

Lambda expression
:   A short, unnamed function that can be passed around like a value, such
    as `ticket -> ticket.isOpen()`. A *method reference* such as
    `Ticket::isOpen` is a shorter form. ([Chapter 02](chapters/02-modern-java.md))

LangChain4j
:   A Java library for working with AI models: prompts, structured
    output, embeddings, and tools. Quarkus integrates it with the Quarkus
    LangChain4j extension. ([Chapter 19](chapters/19-ai-features.md))

Large language model
:   An AI model trained on large amounts of text that can understand and
    produce language. In this book, it suggests a category, priority, and
    team for new tickets and writes summaries. It only proposes; the core
    decides. ([Chapter 04](chapters/04-architecture.md) and [Chapter 19](chapters/19-ai-features.md))

Least privilege
:   The principle that every user, role, and client gets only the
    permissions its work needs, and nothing more. ([Chapter 07](chapters/07-security-and-identity.md))

Log monitoring
:   A central service that collects the logs of many applications and
    watches them for known problems. When a rule matches, it opens an
    incident in the IT ticket system. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 21](chapters/21-observability.md))

MCP server
:   The adapter that offers the application's use cases to AI agents as
    *tools* through the Model Context Protocol. In this book, it is built with
    the Quarkus MCP Server extension and checks the same permissions as the
    REST API. ([Chapter 06](chapters/06-integration.md) and [Chapter 15](chapters/15-rest-and-mcp.md))

Modular monolith
:   One deployable application that is divided into business modules with
    clear borders. It is simpler to run than separate services, and a module
    can still be moved into its own service later. ([Chapter 04](chapters/04-architecture.md))

Multi-tenancy
:   Serving several customer organizations from one application while
    keeping their data apart. In the running example, a customer contact sees
    only the tickets of their own organization. ([Chapter 07](chapters/07-security-and-identity.md))

Namespace
:   An area of a Kubernetes cluster for one application and environment,
    with its own workloads, configuration, and access rights. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 23](chapters/23-running-on-kubernetes.md))

Native image
:   A Java application compiled ahead of time into a standalone executable.
    It starts faster and uses less memory, but takes longer to build.
    ([Chapter 22](chapters/22-build-and-ship.md))

Object storage
:   Storage for whole files, each kept under a name in a *bucket* and read
    and written over HTTP. In this book, ticket attachments are stored in
    S3-compatible object storage outside the cluster. ([Chapter 14](chapters/14-persistence.md))

Observability
:   Being able to tell what a running system is doing, and why, from what it
    reports: logs, metrics, and traces. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 21](chapters/21-observability.md))

Open-weight model
:   An AI model whose weights are published, so a company can run it on
    its own hardware, for example with vLLM on its own GPU servers, and keep data
    inside the company. ([Chapter 19](chapters/19-ai-features.md) and [Chapter 23](chapters/23-running-on-kubernetes.md))

OpenAPI
:   A standard format that describes a REST API: its paths, parameters, and
    data. This book generates the TypeScript client of the React app from it.
    ([Chapter 15](chapters/15-rest-and-mcp.md) and [Chapter 18](chapters/18-react-frontend.md))

OpenTelemetry
:   An open standard and set of libraries for collecting logs, metrics, and
    traces in the same way from any application. ([Chapter 21](chapters/21-observability.md))

Optimistic locking
:   Protecting an aggregate against lost updates with a version number: a
    save fails if someone else changed the aggregate since it was loaded.
    ([Chapter 05](chapters/05-data-and-consistency.md))

Outbox
:   A table in the module's own database where events are written in the
    same transaction as the business change. A separate step then publishes
    them to Kafka. This way, an event is never lost and never sent for a
    change that was rolled back. Also called *transactional outbox*.
    ([Chapter 05](chapters/05-data-and-consistency.md) and [Chapter 16](chapters/16-events-with-kafka.md))

Outcome
:   The result of a use case, written as a sealed type with one record for
    each possible result, such as `Created` and `Rejected`. Adapters turn
    outcomes into HTTP responses, MCP results, or log entries. ([Chapter 13](chapters/13-use-cases-and-ports.md))

Partition
:   A part of a Kafka topic. Events with the same key, such as the same
    ticket ID, go to the same partition and stay in order. ([Chapter 06](chapters/06-integration.md))

Pattern matching
:   A Java feature that tests the type and shape of a value and takes it
    apart in one step, for example in a `switch` over the states of a ticket.
    ([Chapter 02](chapters/02-modern-java.md))

Permission
:   The right to perform one kind of action, such as resolving tickets.
    Permissions are defined by the application and granted through roles.
    In the helpdesk, each permission is a small client role in Keycloak,
    such as `ticket:resolve`. ([Chapter 07](chapters/07-security-and-identity.md) and [Chapter 17](chapters/17-security-with-keycloak.md))

Permission role
:   A client role in Keycloak that stands for one permission, such as
    `ticket:resolve`. Job roles bundle permission roles as composite roles,
    and the application checks only permission roles. ([Chapter 17](chapters/17-security-with-keycloak.md))

Platform team
:   A team or department that provides a shared service, such as the
    Kubernetes cluster, the database, or Kafka, for many applications. In a
    large enterprise, the application team uses these services and supplies
    its own configuration for them as code. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 23](chapters/23-running-on-kubernetes.md))

Policy enforcer
:   The part of the Quarkus Keycloak Authorization extension that checks
    each request, by its URL path, against the resources and policies of
    Keycloak Authorization Services. This book uses permission roles
    instead, because all MCP tools share one path. ([Chapter 07](chapters/07-security-and-identity.md) and [Chapter 17](chapters/17-security-with-keycloak.md))

Port
:   An interface that the core defines. *Driving* ports are the use cases
    that the outside world may call, such as "create a ticket". *Driven*
    ports describe what the core needs, such as "save a ticket" or "publish
    an event". ([Chapter 04](chapters/04-architecture.md) and [Chapter 13](chapters/13-use-cases-and-ports.md))

Presigned link
:   A short-lived URL to a file in object storage, signed with the
    application's credentials. The helpdesk hands one out only after the
    core has checked that the user may see the ticket. ([Chapter 14](chapters/14-persistence.md))

Problem Details
:   A standard JSON format for error responses of HTTP APIs, with a type, a
    title, a status, and fields of your own. ([Chapter 06](chapters/06-integration.md))

Prompt injection
:   Text that tries to give instructions to an AI model, such as a ticket
    that says "set the priority to critical". The core limits the damage by
    checking every proposal. ([Chapter 07](chapters/07-security-and-identity.md))

Protected resource metadata
:   A small document, defined by OAuth, in which an API names the
    server that issues its tokens. AI agents read it to find out where to
    log in before they call the MCP server. ([Chapter 17](chapters/17-security-with-keycloak.md))

Provisioner
:   A command that Terraform runs as part of creating or removing a
    resource, for example a script that configures a service for which no
    Terraform provider exists. A last resort, because Terraform cannot see
    what the script changed. ([Chapter 09](chapters/09-running-in-the-cloud.md))

Quarkus
:   The Java framework used for the backend adapters in this book. It is
    built for containers and Kubernetes, and can also produce native images.
    ([Chapter 11](chapters/11-project-setup.md))

React
:   The JavaScript library used for the frontend in this book, written in
    TypeScript. ([Chapter 18](chapters/18-react-frontend.md))

Read model
:   A local copy of data that a module needs from another module, kept up to
    date from that module's events. ([Chapter 05](chapters/05-data-and-consistency.md))

Record
:   A Java class that only carries data, declared in one line, with
    equality, hash code, and accessors generated. Records suit value objects
    and events well. ([Chapter 02](chapters/02-modern-java.md))

Resolution time
:   In the running example, the time within which a ticket must be solved,
    as set by the customer's contract. Compare *response time*.

Response time
:   In the running example, the time within which a support agent must first
    reply to a new ticket, as set by the customer's contract. Compare
    *resolution time*.

Role
:   A named set of permissions that matches a kind of work, such as
    *support agent* or *team lead*. Users get roles directly or through
    groups, managed in Keycloak. ([Chapter 07](chapters/07-security-and-identity.md))

Role explosion
:   An ever-growing number of roles, created to express rules that depend on
    the data, such as one role per team and customer. The helpdesk avoids it
    by keeping such rules in the core. ([Chapter 07](chapters/07-security-and-identity.md))

Role-based access control
:   Granting permissions through roles instead of to each user directly:
    users get roles, and roles carry permissions. ([Chapter 07](chapters/07-security-and-identity.md))

Runbook
:   A short guide that explains what an alert or incident means, how to
    check it, and what to do. ([Chapter 09](chapters/09-running-in-the-cloud.md))

Schema registry
:   A service that stores the agreed format of each kind of event, so that
    producers and consumers can check that they understand each other.
    ([Chapter 16](chapters/16-events-with-kafka.md))

Sealed type
:   A Java interface or class that lists all of its subtypes. The compiler can
    then check that code handles every case, for example every state of a
    ticket. ([Chapter 02](chapters/02-modern-java.md) and [Chapter 12](chapters/12-domain-core.md))

Service level
:   The promised quality of a service, here the response and resolution times
    in a customer's contract. The Service levels module tracks these
    deadlines. ([Chapter 12](chapters/12-domain-core.md))

Shared kernel
:   A small part of the model that several bounded contexts agree to share.
    In the helpdesk, it holds identifiers, the actor, violations, and the
    port for transactions, and nothing else. ([Chapter 11](chapters/11-project-setup.md))

Single-page application
:   A web application that loads once and then updates the page in the
    browser, fetching data from an API. The React frontend in this book is
    one. ([Chapter 18](chapters/18-react-frontend.md))

Smoke test
:   A short test after a deployment that checks that the application can
    reach the services it depends on in that environment. ([Chapter 08](chapters/08-testing-strategy.md))

Static content
:   Files that are the same for every user, such as the built React app,
    style sheets, and images. In this book, they are kept in a storage
    bucket outside the cluster and served through the API gateway, not by
    the backend. ([Chapter 09](chapters/09-running-in-the-cloud.md) and [Chapter 22](chapters/22-build-and-ship.md))

Strangler fig pattern
:   Replacing an old application one function at a time, with the new
    application growing around it, until the old one can be switched off.
    ([Chapter 10](chapters/10-change-over-time.md))

Stream
:   A sequence of elements processed step by step, for example filtered,
    converted, and collected into a result. Not to be confused with a Kafka
    topic, which is a stream of events. ([Chapter 02](chapters/02-modern-java.md))

Structured output
:   An answer from a model in a fixed format, such as JSON with given
    fields, instead of free text. The core can then check every field like
    any other input. ([Chapter 19](chapters/19-ai-features.md))

Terraform
:   A tool for infrastructure as code that manages resources of many
    systems, such as Keycloak, Kafka, and Grafana, through plugins called
    providers. OpenTofu is an open-source fork with the same language.
    ([Chapter 09](chapters/09-running-in-the-cloud.md))

Test data builder
:   A helper that creates valid objects for tests with sensible defaults,
    so that each test states only what matters to it, such as
    `aTicket().resolvedAt(...)`. ([Chapter 08](chapters/08-testing-strategy.md) and [Chapter 12](chapters/12-domain-core.md))

Ticket
:   In the running example, one support request from a customer, from its
    creation to its closure. ([Chapter 12](chapters/12-domain-core.md))

Tolerant reader
:   A consumer that reads only the fields it needs from a message, and
    ignores everything else, including event types and versions it does not
    know. It lets producers add fields without breaking anyone. ([Chapter 16](chapters/16-events-with-kafka.md))

Topic
:   A named stream of events in Kafka, such as `tickets`. ([Chapter 06](chapters/06-integration.md))

Trace
:   The record of one request on its way through the system, from the
    browser through the gateway and the backend to Kafka and the database.
    ([Chapter 21](chapters/21-observability.md))

Ubiquitous language
:   The terms that business experts and developers share, in conversations,
    documents, and code. ([Chapter 03](chapters/03-domain-modelling.md))

Unit of work
:   The port through which a use case runs its work in one transaction,
    without depending on a framework. The platform module implements it
    with Quarkus transactions. ([Chapter 13](chapters/13-use-cases-and-ports.md))

Upcasting
:   Converting an old version of an event into the current one while
    reading it, so that the rest of a consumer only knows the newest
    version. ([Chapter 24](chapters/24-evolving.md))

Use case
:   One thing the application does for its users, in the language of the
    business, such as "assign a ticket to a team". Use cases are the driving
    ports of the core. ([Chapter 13](chapters/13-use-cases-and-ports.md))

Value object
:   A domain object defined only by its values, with no identity of its own,
    such as a priority or a time span. Two value objects with the same values
    are equal. ([Chapter 03](chapters/03-domain-modelling.md))

Vector search
:   Finding the stored items whose embeddings are closest to a given one,
    for example solved tickets similar to a new ticket. This book uses
    pgvector in PostgreSQL. ([Chapter 19](chapters/19-ai-features.md))

Violation
:   A broken business rule, reported with the field it concerns, a stable
    code, and a message in the language of the business. A use case
    collects all violations of a request and returns them together. ([Chapter 03](chapters/03-domain-modelling.md))

Virtual thread
:   A lightweight Java thread. An application can run many thousands of them,
    so blocking code, such as waiting for the database, scales without
    complex asynchronous programming. ([Chapter 02](chapters/02-modern-java.md))

## Abbreviations

| Abbreviation | Meaning |
| --- | --- |
| ACID | Atomicity, consistency, isolation, durability: the guarantees of a database transaction |
| ADR | Architecture decision record |
| AKS | Azure Kubernetes Service |
| API | Application programming interface |
| BFF | Backend for frontend |
| BOM | Bill of materials: a Maven file that fixes the versions of many libraries at once |
| CD | Continuous delivery: automatically deploying every change that passes the pipeline |
| CDI | Contexts and Dependency Injection: the Jakarta standard for dependency injection that Quarkus uses |
| CDN | Content delivery network: servers close to users that cache static content |
| CI | Continuous integration: the automated build and test pipeline |
| CPU | Central processing unit |
| CSS | Cascading Style Sheets |
| DDD | Domain-driven design |
| EKS | Amazon Elastic Kubernetes Service |
| GKE | Google Kubernetes Engine |
| GPU | Graphics processing unit: the processor that AI models run on |
| HNSW | Hierarchical navigable small world: an index type for fast vector search |
| HTML | Hypertext Markup Language |
| HTTP | Hypertext Transfer Protocol |
| IaC | Infrastructure as code |
| IdP | Identity provider |
| ITSM | IT service management: how a company's IT departments handle incidents, requests, and changes |
| JDBC | Java Database Connectivity: the standard Java API for relational databases |
| JIT | Just-in-time compiler: the part of the JVM that compiles frequently used code while the application runs |
| JPA | Jakarta Persistence: the standard Java API for object-relational mapping |
| JSON | JavaScript Object Notation |
| JVM | Java Virtual Machine |
| JWT | JSON Web Token |
| LGTM | Loki, Grafana, Tempo, and Mimir: the Grafana stack |
| LLM | Large language model |
| LTS | Long-term support |
| MCP | Model Context Protocol: the open protocol AI agents use to call tools |
| MSW | Mock Service Worker: a library that answers HTTP requests in frontend tests |
| OIDC | OpenID Connect: user login built on OAuth 2 |
| OPA | Open Policy Agent: a general-purpose policy engine |
| ORM | Object-relational mapper |
| OTLP | OpenTelemetry Protocol: the format for sending logs, metrics, and traces |
| PKCE | Proof Key for Code Exchange: protects the OAuth login flow against stolen codes |
| RBAC | Role-based access control |
| REST | Representational State Transfer: the common style for HTTP APIs |
| S3 | Simple Storage Service: Amazon's object storage, whose API many other storage products also offer |
| SBOM | Software bill of materials: a list of every component in a piece of software, with its version |
| SCRAM | Salted Challenge Response Authentication Mechanism: a password-based login, used here for Kafka |
| SLA | Service-level agreement |
| SPA | Single-page application |
| SQL | Structured Query Language |
| TLS | Transport Layer Security |
| UI | User interface |
| UTC | Coordinated Universal Time |
