# Modern Business Applications in Java

This book is for developers and architects who build business applications
in Java: systems that handle support requests, take orders, manage
customers, and enforce the rules a company lives by. Such systems often run
for ten years or more, outlive several frameworks, and change every time the
business does.

The book has two parts. **Part I** explains the ideas behind a modern
business application: how to model the business, how to structure the code,
and how to handle data, integration, security, AI, testing, and operations.
**Part II** puts those ideas into practice and builds one complete
application, step by step: a Java backend built with Quarkus, and a web
frontend built with React.

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](modern-business-applications-java.pdf){ .md-button .md-button--primary }

</div>

## The idea in one picture

The book makes one central argument: **keep the business logic in a core of
plain Java, and connect everything else to it through adapters.** Frameworks,
databases, message brokers, AI models, and user interfaces are important, but
they are details that change. The business rules are what the company
actually owns.

```mermaid
flowchart LR
    subgraph In["Ways in"]
        UI[React web app]
        API[REST API]
        MCP[AI agents<br/>via MCP]
        EV[Events<br/>from Kafka]
    end
    subgraph Core["Core: plain Java"]
        UC[Use cases]
        DOM[Domain model<br/>and rules]
    end
    subgraph Out["Things the core uses"]
        DB[(PostgreSQL)]
        MSG[Kafka]
        LLM[AI models]
        EXT[External services]
    end
    UI --> API
    API --> UC
    MCP --> UC
    EV --> UC
    UC --> DOM
    UC --> DB
    UC --> MSG
    UC --> LLM
    UC --> EXT
```

Every way in is a thin adapter over the same use cases. The React web app
and partner systems use the REST API, and AI agents use the
[Model Context Protocol](https://modelcontextprotocol.io) (MCP). All of them
reach the same business rules, so each rule is written once and holds on
every path. The frontend shows data and collects input; it never decides a
business rule on its own.

AI models sit on the other side of the core, like the database. The core
asks a model for a proposal through an interface it owns, and then checks
that proposal against its own rules. The model never decides.

This shape is called *hexagonal architecture*, or *ports and adapters*. The
book combines it with a *modular monolith*: one deployable application,
divided into business modules with clear borders, that can be split into
separate services later if there is a real reason to.

## How the book is built

Every theory chapter in Part I has at least one practice chapter in Part II
that applies it. You can read the book front to back, or jump from a theory
chapter to its practice and back.

```mermaid
flowchart LR
    subgraph P1["Part I: Theory"]
        T1[01–02<br/>Modern applications<br/>and modern Java]
        T2[03–04<br/>Domain and<br/>architecture]
        T3[05–07<br/>Data, integration,<br/>security]
        T4[08–10<br/>Testing, operations,<br/>change]
    end
    subgraph P2["Part II: Practice"]
        P1a[11<br/>Project setup]
        P2a[12–13<br/>Domain core,<br/>use cases]
        P3a[14–19<br/>Adapters: database, REST, MCP,<br/>events, security, UI, AI]
        P4a[20–24<br/>Tests, observability,<br/>Kubernetes, evolution]
    end
    T1 --> P1a
    T2 --> P2a
    T3 --> P3a
    T4 --> P4a
```

| Theory (Part I) | Practice (Part II) |
| --- | --- |
| 01 What makes a business application modern | 11 Project setup and module structure |
| 02 Modern Java for business code | 11, 12 (used throughout) |
| 03 Modelling the business domain | 12 The domain core in plain Java |
| 04 Architecture: hexagon and modular monolith | 11 Project setup, 13 Use cases and ports, 19 AI features with LangChain4j |
| 05 Data, transactions, and consistency | 14 Persistence with PostgreSQL and file storage, 16 Domain events with Kafka |
| 06 Integration: APIs and events | 15 REST API and MCP server, 16 Domain events with Kafka |
| 07 Security and identity | 17 Security with Keycloak, 23 Running on Kubernetes |
| 08 Testing strategy | 20 Testing the application |
| 09 Running in the cloud | 21 Observability with Grafana, 22 Build and ship, 23 Running on Kubernetes |
| 10 Change over time | 24 Evolving the application |

## The running example

Both parts follow one application: **a helpdesk ticket system** for a
company that supports business customers. A customer reports a problem, the
ticket is routed to the right support team, an agent works on it, and the
ticket is resolved within the response and resolution times the customer's
contract promises. It is small enough to build completely in the book, and
realistic enough to need everything a real business application needs:
rules, workflows, deadlines, integration, permissions, and audit.

The application has four business modules:

| Module | Responsibility |
| --- | --- |
| Customers | Customer organizations, their contacts, and support contracts |
| Tickets | Tickets from creation to closure: status, priority, comments, attachments |
| Teams | Support teams, agents, skills, and the routing of tickets to them |
| Service levels | Response and resolution deadlines per contract, warnings, and escalations |

The modules talk to each other through domain events on Kafka, not by
reaching into each other's data. Each module publishes the events it owns and
keeps a local copy of the data it needs from others, so a module keeps
working when another one is slow or down, and can later move into its own
service without changing how it communicates.

```mermaid
flowchart LR
    C[Customers] -- "ContractChanged" --> T{{Kafka}}
    K[Tickets] -- "TicketCreated,<br/>TicketResolved,<br/>TicketReopened" --> T
    M[Teams] -- "TicketAssigned" --> T
    S[Service levels] -- "DeadlineAtRisk,<br/>DeadlineMissed" --> T
    T --> K
    T --> M
    T --> S
```

The helpdesk uses AI in three places:

- **Suggestions for new tickets.** A model proposes a category, a priority,
  and a team, and writes a short summary. The core checks the proposal; an
  agent accepts or changes it.
- **Similar tickets.** When an agent opens a ticket, the application shows
  solved tickets with a similar problem, found by vector search.
- **AI agents as users.** Customers and support agents can use their own AI
  assistants to create tickets, ask for their status, or add comments
  through MCP, with exactly the permissions they have in the web app.

The [AI-Ready Application Guide](../ai-ready-application-guide/index.md)
covers the AI side in depth: evaluation, safety, and human oversight. This
book shows how to build it into a Java business application.

## Technology used in Part II

Part I is independent of any framework. Part II uses one concrete, current
stack, so that every example compiles and runs.

| Concern | Choice | Discussed alternative |
| --- | --- | --- |
| Language | Java 25 (LTS) | — |
| Backend framework | Quarkus | Spring Boot, Jakarta EE |
| Build | Maven, with a `core` and an `adapters` module per business module; npm for the frontend | Gradle |
| Database | PostgreSQL with Flyway migrations | — |
| Persistence | Hibernate ORM with Panache, mapped to the domain in the adapter | jOOQ |
| REST API | Quarkus REST with SmallRye OpenAPI and Hibernate Validator | — |
| AI agent access | Quarkus MCP Server extension | — |
| AI features | Quarkus LangChain4j in the adapters, behind ports the core defines; structured output checked by the core | Calling the provider's API directly |
| Vector search | pgvector in PostgreSQL | A separate vector database |
| File storage | The Quarkus Amazon S3 extension, which works with any S3-compatible storage | — |
| Events | Kafka for all events between modules and to other systems, with Quarkus Messaging; a transactional outbox so that no event is lost; idempotent consumers; event schemas in a schema registry | CDI events inside one process; Debezium for reading the outbox |
| Security | Quarkus OIDC with Keycloak for login; permissions as Keycloak client roles, checked with `@RolesAllowed` on every endpoint and MCP tool | Keycloak Authorization Services with the Quarkus policy enforcer; any OpenID Connect provider |
| Frontend | React with TypeScript, built with Vite; API client generated from the OpenAPI description | Server-rendered HTML with Qute and htmx |
| Backend tests | JUnit, AssertJ, `@QuarkusTest` with Dev Services, ArchUnit | — |
| Frontend tests | Vitest and React Testing Library; Playwright for end-to-end tests | — |
| Observability | Quarkus OpenTelemetry and Micrometer extensions, sending to Grafana | — |
| Deployment | JVM container image built with Jib, deployed to Kubernetes | Native image with GraalVM or Mandrel |
| Infrastructure as code | Helm for the application, applied by Argo CD; Terraform for the application's share of the shared services; policy checks with OPA | OpenTofu instead of Terraform; Crossplane; Pulumi |

The core of the application uses none of these libraries. Only the adapters
do, so each choice can be replaced without touching business rules.

## Infrastructure around the application

A business application never runs alone. In production it sits behind a
gateway, relies on an identity provider, reaches AI models through an AI
gateway, reports to an observability stack, and runs on a Kubernetes
cluster. Part II connects the application to all of these, and runs a local
copy of each during development and tests.

The infrastructure stays outside the hexagon. The core does not know which
gateway, identity provider, model, or monitoring tool is in use; adapters and
configuration connect it to them.

The book assumes the setting of a large enterprise. There, an application
team does not run its own database, message broker, or identity provider.
Other departments provide them as shared services for many applications,
each with its own specialists, its own operating rules, and its own support
hours. Even the Kubernetes cluster is often run by a specialized platform
team, and the application team gets a namespace in it.

That is why the infrastructure in this book sits outside the application's
cluster. The cluster runs only the stateless parts of the application: its
pods and the collector for monitoring data. Because nothing in the cluster
keeps data, the cluster can be rebuilt or replaced at any time without
losing anything.

| Service | Typically provided by | What the application team supplies |
| --- | --- | --- |
| Kubernetes cluster, Argo CD, cert-manager | Kubernetes platform team | The Helm chart and its values for each environment |
| API gateway, CDN | Network or edge team | Routes, rate limits, and host names, as configuration |
| Static content storage | Storage team | The built frontend, uploaded by the pipeline |
| Keycloak | Identity and access management team | The application's clients, roles, groups, and permissions, as code |
| PostgreSQL | Database team | Schema migrations with Flyway |
| Kafka and schema registry | Integration or messaging team | Topics, access rights, and event schemas, as code |
| File storage | Storage team | Buckets and their access rules |
| AI gateway and models | AI platform team | The models it needs and its token budget |
| Grafana stack | Operations or observability team | Dashboards and alerts, as code |
| Log monitoring | Operations or security operations team | A fixed log format, and the rules that turn log entries into incidents, as code |
| IT ticket system | IT service management team | Severities, the team that receives each incident, and a runbook link for each rule |

The IT ticket system is not the helpdesk this book builds. The helpdesk
serves the company's customers; the IT ticket system is where the IT
departments track incidents in their own systems, including this
application.

The names of these departments differ from company to company; the split is
much the same. The data still belongs to the application: each module has its
own database schema, its own Kafka topics, and its own storage bucket, and
only that module may use them. Everything the application team supplies is
kept as code in the application's repository, so it can be reviewed,
versioned, and handed to the providing department in the same way every
time.

```mermaid
flowchart LR
    U[Browser with<br/>React app]
    A[REST client]
    AG[AI agent<br/>via MCP]
    subgraph EDGE["Edge, outside the cluster"]
        GW[API gateway]
        ST[Static content<br/>in a storage bucket]
    end
    subgraph DATA["Data services, outside the cluster"]
        DB[(PostgreSQL<br/>with pgvector)]
        KAFKA[(Kafka)]
        FS[(File storage<br/>S3-compatible)]
    end
    subgraph CENTRAL["Central services, outside the cluster"]
        IDP[Keycloak]
        OBS[Grafana with Mimir,<br/>Loki, and Tempo]
        LM[Log monitoring]
        ITSM[IT ticket system]
    end
    subgraph AIP["AI platform, outside the cluster"]
        AIGW[AI gateway]
        SLM[Self-hosted<br/>model]
        HM[Hosted model<br/>provider]
    end
    subgraph K8s["Kubernetes cluster, run by the platform team"]
        APP[Application<br/>pods]
        OTEL[Grafana Alloy]
    end
    U --> GW
    A --> GW
    AG --> GW
    GW --> ST
    GW --> APP
    GW -. checks<br/>tokens .-> IDP
    APP -. login and<br/>permissions .-> IDP
    APP --> DB
    APP <--> KAFKA
    APP --> FS
    APP --> AIGW
    AIGW --> SLM
    AIGW --> HM
    APP --> OTEL
    OTEL --> OBS
    OTEL -- logs --> LM
    LM -- incidents --> ITSM
    GW --> OBS
    AIGW --> OBS
```

| Concern | Choice | Discussed alternative | Covered in |
| --- | --- | --- | --- |
| Authentication | Keycloak as the company's central OpenID Connect identity provider, run outside the application's cluster and shared by all applications. The React app logs in through the backend (backend for frontend): Quarkus OIDC keeps the tokens out of reach of the browser's scripts and gives the browser only a secure session cookie. REST and MCP clients send access tokens. | A managed identity provider such as Entra ID or Auth0; the React app as a public client with PKCE | 07, 17 |
| Access control | Keycloak is the one place where access is managed: users, groups, roles, and permissions. Each permission is a small client role, such as `ticket:resolve`, and job roles such as *support agent* bundle them as composite roles. Quarkus checks the permission on every REST endpoint and MCP tool. The gateway rejects partner and MCP requests with an invalid token. Rules that depend on business data, such as "only an agent of the assigned team may close this ticket" or "a customer contact sees only the tickets of their own organization", stay in the core and use the permissions from the token. | Keycloak Authorization Services with the Quarkus policy enforcer; an external policy engine such as OpenFGA or OPA | 07, 17 |
| MCP | The application's MCP server, served by Quarkus at its own path behind the API gateway. AI agents log in through Keycloak with OAuth, as the MCP specification requires, and act for a user with exactly that user's permissions. The gateway gives AI agents their own rate limits, separate from people and partner systems. | An MCP gateway that combines several MCP servers behind one address | 06, 15, 17, 23 |
| AI gateway | Envoy AI Gateway, run outside the application's cluster as a central service that all of the company's applications share. It is the only way from the application to a model: it holds the provider keys, routes each request to the right model, limits tokens per application and per module, falls back to a second model when the first fails, and records usage and cost. The application reaches it over HTTPS with its own credentials, and never holds a provider key itself. | LiteLLM; the application calling one provider directly | 09, 19, 23 |
| AI models (LLM) | A hosted model from a provider such as Anthropic, OpenAI, or Google where quality matters most; an open-weight model served with vLLM on the company's own GPU servers, next to the AI gateway, where data must not leave the company; Ollama on the developer's machine. The application can switch between them through configuration. | — | 19, 23 |
| PostgreSQL | A central PostgreSQL service outside the application's cluster, run by the platform team with backups, replicas, and the pgvector extension. Each module gets its own schema and its own database user, so no module can read another module's tables. | A managed service such as Amazon RDS, Azure Database for PostgreSQL, or Cloud SQL; CloudNativePG inside the cluster | 05, 14, 23 |
| Kafka | A central Kafka cluster with a schema registry, outside the application's cluster and shared by all applications. The application's topics and access rights are kept as code; each module may write only to its own topics. | A managed service such as Confluent Cloud or Amazon MSK; Strimzi inside the cluster | 06, 16, 23 |
| File storage | S3-compatible object storage outside the application's cluster, run by the platform team, for ticket attachments. The file itself goes to a bucket of the Tickets module; its name, type, size, and checksum go to PostgreSQL with the ticket. Uploads are checked for size, type, and malware before they are stored. Downloads use short-lived links that the application hands out only after the core has checked that the user may see the ticket. | A managed service such as Amazon S3, Azure Blob Storage, or Google Cloud Storage; self-hosted Ceph | 05, 14, 23 |
| Embeddings and vector search | Embeddings of solved tickets stored with pgvector in the module's PostgreSQL schema, so there is no extra database to run, back up, and secure | Qdrant or another vector database | 19 |
| AI observability | Every model call is traced with OpenTelemetry: model, tokens, latency, cost, and whether the agent accepted the suggestion. The data goes to the same Grafana dashboards as the rest of the application. Prompt and answer text is stored only where data protection allows it. | Langfuse or another tool for LLM observability | 19, 21 |
| Observability | The Grafana stack, run outside the application's cluster as a central service for all applications: Mimir stores metrics, Loki logs, and Tempo traces; Grafana shows dashboards and sends alerts. Inside the cluster, Grafana Alloy collects OpenTelemetry data from the application and forwards it; the gateways send their data directly. The application's dashboards and alerts are kept as code in its repository. Locally, Quarkus Dev Services starts the all-in-one Grafana image. | Grafana Cloud, or another backend that accepts OpenTelemetry data | 09, 21 |
| Log monitoring and incidents | The company's central log monitoring, outside the cluster, run by the operations team. Grafana Alloy forwards the application's logs to it as well as to Loki. Rules watch for known problems, such as a module that cannot reach Kafka or repeated failed logins, and open an incident in the company's IT ticket system, assigned to the application team, with a link to the runbook. The application writes structured JSON logs with fixed fields (time, level, module, error code, trace ID) and never logs personal data or secrets, because other departments read these logs. | Elastic or Splunk for log monitoring; ServiceNow or Jira Service Management as the IT ticket system; Grafana alerts sending incidents directly | 09, 21 |
| API gateway | Envoy Gateway, run outside the application's cluster as the company's central entry point for all applications. It ends TLS, routes each request to the static content or the application, applies rate limits, and checks the access tokens of partner systems and AI agents, all in one place. It forwards requests into the cluster over mutual TLS, so the cluster accepts traffic only from the gateway. | Kong, a cloud provider's API gateway | 06, 23 |
| Static content | The built React app (HTML, JavaScript, CSS, images), uploaded by the CI pipeline to its own bucket in the S3-compatible storage, outside the cluster. The API gateway serves it under the same address as the API, so the login cookie works without cross-site settings. Files with hashed names are cached for a long time; a CDN in front where users are far away. | A small web server container in the cluster; served by the Quarkus application itself, for small deployments | 09, 18, 22, 23 |
| Kubernetes | Any conformant cluster, run by a Kubernetes platform team, with a namespace per application and environment; Helm charts deployed with Argo CD (GitOps); cert-manager for certificates; only stateless workloads in the cluster; kind for local development | A managed cluster such as EKS, AKS, or GKE | 09, 22, 23 |

Three rules hold throughout:

1. Who may use which part of the application is managed in Keycloak, not in
   code. A rule that depends on a specific ticket or contract is a business
   rule, and the core decides it.
2. A model only proposes. The core checks every proposal, and a person or a
   business rule decides. An AI agent has no more rights than the user it
   acts for.
3. Every piece of infrastructure, Kafka and the models included, runs
   locally as well, with Quarkus Dev Services, Docker Compose, or kind, so
   that no test depends on a shared environment, and the application team
   can work without waiting for another department.

## The sample code

The complete helpdesk application lives in a repository of its own,
[IcebergsAreCool/helpdesk](https://github.com/IcebergsAreCool/helpdesk). The chapters give paths from the
root of that repository, such as `backend/pom.xml`.

```text
helpdesk/
├── adr/                     architecture decision records
├── api/                     helpdesk-api.yaml: the OpenAPI contract of the REST APIs
├── backend/                 Maven project, Java 25 and Quarkus
│   ├── shared-kernel/       plain Java: identifiers, Actor, Violation, UnitOfWork
│   ├── platform/            Quarkus: outbox, Problem Details, actors from tokens
│   ├── customers/
│   │   ├── core/            plain Java: domain model, use cases, ports
│   │   └── adapters/        Quarkus: REST, MCP, Kafka, persistence, AI
│   ├── tickets/             same layout as customers
│   ├── teams/               same layout as customers
│   ├── service-levels/      same layout as customers
│   └── app/                 the Quarkus application that combines all modules
├── frontend/                React and TypeScript app, built with Vite
└── deploy/
    ├── compose/             Docker Compose for local development
    ├── helm/                Helm charts for the application and its infrastructure
    ├── argocd/              Argo CD applications for GitOps
    ├── runbooks/            one runbook for each alert and log-monitoring rule
    └── terraform/           Keycloak roles, Kafka topics, buckets, dashboards, routes
```

Each business module is split into a `core` and an `adapters` Maven module.
The `core` modules have no dependency on Quarkus or any other framework, so
the build itself enforces the main rule of the book: business logic in plain
Java. ArchUnit tests check the remaining rules, such as which module may use
which other module's events. A small shared kernel holds the plain Java
types that every module uses, and a platform module holds the technical
building blocks that every module's adapters need.

The repository always holds the finished application. Each practice
chapter names the files it builds or changes, and the code shown in a
chapter is taken from those files. The repository's own pipeline builds and
tests every change ([Chapter 22](chapters/22-build-and-ship.md)).

## Who should read what

| If you are… | Start with |
| --- | --- |
| New to business applications | Part I in order, then Part II |
| An experienced Java developer | Chapters 03–04, then Part II |
| An architect reviewing a design | Part I, then the checklist |
| Adding AI to a business application | Chapters 04, 06, and 19, then the AI-Ready Application Guide |
| Modernizing an existing application | Chapters 04, 10, and 24 |
| Running the application in production | Chapters 09, 21, and 23 |

## What is in the book

### Part I: Theory

- [01 — What makes a business application modern](chapters/01-modern-business-applications.md): long life, changing
  rules, many clients including AI agents, compliance, and the cloud, and
  what each demands from the design.
- [02 — Modern Java for business code](chapters/02-modern-java.md): records, sealed types, pattern
  matching, virtual threads, and how they make business code clearer and
  simpler.
- [03 — Modelling the business domain](chapters/03-domain-modelling.md): domain-driven design in practice:
  bounded contexts, aggregates, value objects, and domain events.
- [04 — Architecture: hexagon and modular monolith](chapters/04-architecture.md): core, ports, and
  adapters; AI models as adapters that only propose; modules with clear
  borders; when microservices are worth their cost.
- [05 — Data, transactions, and consistency](chapters/05-data-and-consistency.md): where transactions begin and
  end, strong consistency inside a module, eventual consistency between
  modules, the transactional outbox, and where files belong.
- [06 — Integration: APIs and events](chapters/06-integration.md): contract-first REST APIs for the
  own frontend and for partners, MCP for AI agents, errors, and versioning;
  event-driven integration with Kafka: topics, partitions, ordering,
  delivery guarantees, and event schemas.
- [07 — Security and identity](chapters/07-security-and-identity.md): authentication with OpenID Connect,
  central access control in the identity provider, what the core still
  decides, AI agents acting for a user, multi-tenancy, and audit.
- [08 — Testing strategy](chapters/08-testing-strategy.md): what to test at each level, why most tests
  should run without a framework, and how to test features whose answers
  vary.
- [09 — Running in the cloud](chapters/09-running-in-the-cloud.md): configuration, health, logs, metrics, and
  traces; log monitoring and incidents; API gateways, AI gateways, static content, and running on
  Kubernetes with a stateless cluster; and working with the departments
  that provide the shared services: what to ask for, what to supply as
  code, and what to agree on; infrastructure as code.
- [10 — Change over time](chapters/10-change-over-time.md): evolving the database, APIs, and module
  borders, and modernizing a legacy application step by step.

### Part II: Practice

- [11 — Project setup and module structure](chapters/11-project-setup.md): the helpdesk's repository, the
  Quarkus and Maven project, a framework-free `core` and an `adapters`
  module per business module, and ArchUnit rules that keep the architecture
  intact.
- [12 — The domain core in plain Java](chapters/12-domain-core.md): the ticket and service-level
  aggregates with records, sealed types for ticket states, and tests.
- [13 — Use cases and ports](chapters/13-use-cases-and-ports.md): application services, inbound and outbound
  ports, and transactions.
- [14 — Persistence with PostgreSQL and file storage](chapters/14-persistence.md): repositories with
  Hibernate ORM and Panache, Flyway migrations, mapping aggregates to
  tables, and ticket attachments in S3-compatible object storage.
- [15 — REST API and MCP server](chapters/15-rest-and-mcp.md): Quarkus REST resources and MCP tools as
  adapters over the same use cases, OpenAPI, validation, and error
  responses.
- [16 — Domain events with Kafka](chapters/16-events-with-kafka.md): topics and event schemas for the four
  modules, publishing through the outbox with Quarkus Messaging, idempotent
  consumers, retries, a dead-letter topic, and topics and access rights in
  the central Kafka kept as code.
- [17 — Security with Keycloak](chapters/17-security-with-keycloak.md): login with Quarkus OIDC; the
  application's clients, permission roles, job roles, and groups in the
  central Keycloak, kept as code; permission checks on every endpoint and
  MCP tool, OAuth for MCP clients, and the business checks that stay in the
  core.
- [18 — Web frontend with React](chapters/18-react-frontend.md): a React and TypeScript app built with
  Vite, a typed API client generated from OpenAPI, login through the
  backend, and forms that show the core's validation errors.
- [19 — AI features with LangChain4j](chapters/19-ai-features.md): the model behind a port,
  suggestions for new tickets as structured output that the core checks,
  similar tickets with pgvector, calls through the central AI gateway, and
  switching between hosted and self-hosted models.
- [20 — Testing the application](chapters/20-testing.md): backend unit tests without a
  framework, `@QuarkusTest` with Dev Services, architecture tests, a fake
  model for AI features and an evaluation set for the real one, frontend
  tests with Vitest, and end-to-end tests with Playwright.
- [21 — Observability with Grafana](chapters/21-observability.md): logs, metrics, and traces from
  Quarkus with OpenTelemetry, tokens and cost of model calls, dashboards and
  alerts in the central Grafana kept as code, structured logs and the rules
  that let the central log monitoring open incidents in the IT ticket
  system, and finding one slow ticket update across frontend, gateway,
  backend, and Kafka.
- [22 — Build and ship](chapters/22-build-and-ship.md): the backend container image with Jib, the
  frontend build uploaded to its storage bucket, the choice between JVM and
  native image, Dev Services and Docker Compose for local development, and
  a CI/CD pipeline.
- [23 — Running on Kubernetes](chapters/23-running-on-kubernetes.md): deploying the application and Grafana
  Alloy into the namespace the platform team provides, with Helm and
  Argo CD; and connecting to the services other departments provide: the
  API gateway, the static content, Keycloak, PostgreSQL, Kafka, file
  storage, the AI gateway, and Grafana, with the application's share of
  them described in Terraform.
- [24 — Evolving the application](chapters/24-evolving.md): adding a feature end to end, changing
  the schema and the API safely, and moving a module into its own service.

### Reference

- **25 — Checklist:** the whole book as a checklist for design reviews.
- [Glossary](glossary.md): the terms and abbreviations used in this book,
  in plain words.

## Three rules to remember

1. Model the business first; choose the technology second.
2. Keep the business rules in plain Java, free of frameworks.
3. Start with one well-structured application; split it only when there is a
   real reason to.
