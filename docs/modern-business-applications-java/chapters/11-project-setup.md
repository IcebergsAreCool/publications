# 11 — Project setup and module structure

!!! abstract "In short"
    - The helpdesk lives in a repository of its own,
      [IcebergsAreCool/helpdesk](https://github.com/IcebergsAreCool/helpdesk): a Maven project for the
      backend, a React project for the frontend, the API descriptions, and
      everything needed to deploy it.
    - Each business module has two Maven modules: a `core` in plain Java and
      `adapters` that use Quarkus. A build rule stops anyone from adding a
      framework to a core module.
    - A small **shared kernel** holds the few plain Java types that every
      module uses. A **platform** module holds the technical building blocks
      that every module's adapters need.
    - One Quarkus application, `app`, combines all modules. Architecture
      tests in that module check the rules the build cannot express.

## The problem: the first week decides a lot

A new project starts with an empty folder and a deadline. In the first week,
someone creates a Quarkus project, puts the first REST resource next to the
first entity, and calls the database from both. It works, and nobody has time
to change it later. Three years later, the structure of that first week is
still there, and every rule from [Chapter 04](04-architecture.md) has become
a matter of discipline.

This chapter sets up the structure before the first line of business code,
so that the architecture holds from the first day. The build itself enforces
the most important rules. What the build cannot enforce, tests do.

## What this chapter builds

| Path in the repository | What it holds |
| --- | --- |
| `api/` | The OpenAPI description of the frontend API and the partner API |
| `backend/pom.xml` | The parent: Java version, Quarkus version, plugins, and the list of modules |
| `backend/shared-kernel/` | Plain Java types that all modules share |
| `backend/platform/` | Quarkus building blocks that all modules' adapters share |
| `backend/<module>/core/` | The core of each business module, in plain Java |
| `backend/<module>/adapters/` | The adapters of each business module, using Quarkus |
| `backend/app/` | The Quarkus application, its configuration, and the architecture tests |

## The layout

The complete repository looks like this. The start page showed a shorter
version; the parts added here are the `.github/`, `adr/`, and `api/`
folders, two technical modules of the backend, and the runbooks.

```text
helpdesk/
├── .github/                 the pipeline and Renovate's rules (Chapter 22)
├── adr/                     architecture decision records
├── api/                     helpdesk-api.yaml: the OpenAPI contract of the REST APIs
├── backend/                 Maven project, Java 25 and Quarkus
│   ├── pom.xml              the parent: versions, plugins, and modules
│   ├── shared-kernel/       plain Java: identifiers, Actor, Violation, UnitOfWork
│   ├── platform/            Quarkus: outbox, Problem Details, actors from tokens
│   ├── customers/
│   │   ├── core/            plain Java: domain model, use cases, ports
│   │   └── adapters/        Quarkus: REST, MCP, Kafka, persistence, AI
│   ├── tickets/             same layout as customers
│   ├── teams/               same layout as customers
│   ├── service-levels/      same layout as customers
│   ├── app/                 the Quarkus application that combines all modules
│   └── scripts/             the check of new migrations against the last release
├── frontend/                React and TypeScript app, built with Vite
└── deploy/
    ├── compose/             Docker Compose for local development
    ├── helm/                the Helm chart for the application, Alloy, and the smoke test
    ├── argocd/              Argo CD applications for GitOps
    ├── runbooks/            one runbook for each alert and log-monitoring rule
    ├── schemas/             the registration of the event schemas
    └── terraform/           Keycloak roles, Kafka topics, buckets, dashboards, routes
```

The repository's `README.md` says how to build, test, and run all of it.

The API description sits at the top, outside the backend, because two
projects use it. The backend checks that its endpoints match it, and the
frontend generates its API client from it
([Chapter 18](18-react-frontend.md)).

## The Maven project

The parent `pom.xml` in `backend/` does three things. It sets the Java
release to 25 for every module, and compiles with parameter names, which
Quarkus uses in several places ([Chapter 19](19-ai-features.md)). It imports
the bills of materials (BOMs) of the current Quarkus LTS release, so that no
module states a library version of its own. And it lists the modules:

```xml
<modules>
    <module>shared-kernel</module>
    <module>platform</module>
    <module>customers/core</module>
    <module>customers/adapters</module>
    <module>tickets/core</module>
    <module>tickets/adapters</module>
    <module>teams/core</module>
    <module>teams/adapters</module>
    <module>service-levels/core</module>
    <module>service-levels/adapters</module>
    <module>app</module>
</modules>

<dependencyManagement>
    <dependencies>
        <dependency>
            <groupId>io.quarkus.platform</groupId>
            <artifactId>quarkus-bom</artifactId>
            <version>${quarkus.platform.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
        <dependency>
            <groupId>io.quarkus.platform</groupId>
            <artifactId>quarkus-langchain4j-bom</artifactId>
            <version>${quarkus.platform.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
        <dependency>
            <groupId>io.quarkus.platform</groupId>
            <artifactId>quarkus-amazon-services-bom</artifactId>
            <version>${quarkus.platform.version}</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
        <!-- the project's own modules, so that children can omit versions -->
    </dependencies>
</dependencyManagement>
```

The Quarkus platform releases its BOMs together and tests them together, so
Quarkus, LangChain4j, and the Amazon services extensions always fit each
other. The MCP server extension comes from the Quarkiverse and is not part of
the platform; its version is set once in the parent.

The artifacts are named after their folders: `tickets-core`,
`tickets-adapters`, and so on. All Java code lives below the package
`com.example.helpdesk`.

## A core module

A core module depends on the shared kernel, and on nothing else except its
test libraries. Here is `tickets/core/pom.xml`, without its header:

```xml
<artifactId>tickets-core</artifactId>

<dependencies>
    <dependency>
        <groupId>com.example.helpdesk</groupId>
        <artifactId>shared-kernel</artifactId>
    </dependency>
    <dependency>
        <!-- test helpers of the shared kernel, such as ActorBuilder and MutableClock -->
        <groupId>com.example.helpdesk</groupId>
        <artifactId>shared-kernel</artifactId>
        <type>test-jar</type>
        <scope>test</scope>
    </dependency>
    <dependency>
        <groupId>org.junit.jupiter</groupId>
        <artifactId>junit-jupiter</artifactId>
        <scope>test</scope>
    </dependency>
    <dependency>
        <groupId>org.assertj</groupId>
        <artifactId>assertj-core</artifactId>
        <scope>test</scope>
    </dependency>
</dependencies>

<build>
    <plugins>
        <plugin>
            <groupId>org.apache.maven.plugins</groupId>
            <artifactId>maven-enforcer-plugin</artifactId>
        </plugin>
        <plugin>
            <!-- the fakes and builders, for the contract tests of the adapters (Chapter 20) -->
            <groupId>org.apache.maven.plugins</groupId>
            <artifactId>maven-jar-plugin</artifactId>
            <executions>
                <execution>
                    <goals><goal>test-jar</goal></goals>
                </execution>
            </executions>
        </plugin>
    </plugins>
</build>
```

Test code can be shared, too. The shared kernel's test classes, such as a
builder for actors and a clock that tests can move, and a core's fakes and
builders are packaged as a second jar with the classifier `tests`, which
other modules use in their tests only.

Because the core does not depend on Quarkus, its code cannot use Quarkus.
The compiler simply does not find the classes. But a dependency is quickly
added, and a well-meant `@ApplicationScoped` on a use case would pull CDI
into the core. The last lines therefore switch on a rule that the parent
defines in its `pluginManagement`, and that every core module uses:

```xml
<execution>
    <id>core-stays-plain-java</id>
    <goals><goal>enforce</goal></goals>
    <configuration>
        <rules>
            <bannedDependencies>
                <excludes>
                    <exclude>io.quarkus*</exclude>
                    <exclude>jakarta.*</exclude>
                    <exclude>org.hibernate*</exclude>
                    <exclude>org.apache.kafka</exclude>
                    <exclude>dev.langchain4j</exclude>
                </excludes>
                <message>A core module is plain Java, without frameworks. See Chapter 04.</message>
            </bannedDependencies>
        </rules>
    </configuration>
</execution>
```

The rule also checks transitive dependencies. If someone adds a library to
a core module that brings Jakarta annotations along, the build fails with
the message above, and the reviewer does not have to notice.

Inside a core module, the packages follow [Chapter 04](04-architecture.md):
`com.example.helpdesk.tickets.domain` for the domain model, and
`com.example.helpdesk.tickets.application` for the use cases and ports.

## An adapters module

An adapters module depends on its own core, on the platform module, and on
the Quarkus extensions it uses. The Tickets module uses almost all of them:

| Extension | Used for | Chapter |
| --- | --- | --- |
| `quarkus-rest-jackson`, `quarkus-hibernate-validator`, `quarkus-smallrye-openapi` | REST resources, request checks, and the API description | 15 |
| `quarkus-mcp-server-http` | The MCP server | 15 |
| `quarkus-hibernate-orm-panache`, `quarkus-jdbc-postgresql`, `quarkus-flyway`, `quarkus-flyway-postgresql` | Persistence | 14 |
| `quarkus-amazon-s3`, with the `url-connection-client` | Attachments in object storage | 14 |
| `quarkus-messaging-kafka`, `quarkus-scheduler` | Events, outbox relay | 16 |
| `quarkus-oidc` | Login and tokens | 17 |
| `quarkus-langchain4j-openai`, `quarkus-smallrye-fault-tolerance` | AI features | 19 |

Each adapters module is a plain library, not a Quarkus application. For
Quarkus to find its beans when the `app` module starts, the library must
carry an index of its classes. The Jandex Maven plugin creates that index
during the build:

```xml
<plugin>
    <groupId>io.smallrye</groupId>
    <artifactId>jandex-maven-plugin</artifactId>
    <executions>
        <execution>
            <id>make-index</id>
            <goals><goal>jandex</goal></goals>
        </execution>
    </executions>
</plugin>
```

The adapters are organized by technology, one package each:
`adapters.rest`, `adapters.mcp`, `adapters.persistence`,
`adapters.messaging`, `adapters.storage`, and `adapters.ai`. A last package,
`adapters.config`, is the module's composition root: the place where the
core's use cases are created ([Chapter 13](13-use-cases-and-ports.md)).

## The shared kernel

Some types appear in every module. Every use case receives an `Actor`
([Chapter 07](07-security-and-identity.md)), every module refers to customers
and teams by their IDs, and every use case reports broken rules as
`Violation` values ([Chapter 03](03-domain-modelling.md)). Defining these
types four times would be silly, and converting between four versions of
`CustomerId` would be worse.

Domain-driven design calls such a shared piece of model a **shared kernel**:
a small part of the model that several bounded contexts agree to share. The
helpdesk's shared kernel contains the identifiers that cross module borders
(`CustomerId`, `TeamId`, `TicketId`, `UserId`, `AgentId`, `ClientId`), the
`Actor` with its `Permission` and `Channel` types, `Violation`,
`InvalidValue`, and the small `Values` helper for broken rules, `Page` and
`PageRequest` for lists, and the `UnitOfWork` port for transactions with
its `ConcurrentChange` ([Chapter 13](13-use-cases-and-ports.md)). It is
plain Java and has no dependencies at all.

The shared kernel is deliberately small, because every change to it touches
all four modules. A type belongs there only if all modules mean exactly the
same thing by it. A `Ticket` does not belong there: the Tickets module, the
Teams module, and the Service levels module each have their own idea of a
ticket, and that is the point of having bounded contexts. Domain events do
not belong there either. Modules exchange events as JSON on Kafka, and each
module reads them with its own classes
([Chapter 16](16-events-with-kafka.md)).

## The platform module

The adapters of all four modules need the same technical building blocks:
an outbox table and a relay that publishes it to Kafka, a table of events
that a consumer has already processed, the translation of a token into an
`Actor`, the login and `/api/me` for the frontend, error responses in the
Problem Details format, ETags and idempotency keys, the error codes and the
module field of the logs, the implementation of `UnitOfWork` with Quarkus
transactions, and a `Clock` for production. The platform module holds
them. It uses Quarkus, and adapters depend on it;
a core never does.

The platform contains no business logic, and no module's knowledge. If code
in the platform mentions a ticket, it is in the wrong place.

## The application

The `app` module is the only Quarkus application in the project. It depends
on the four adapters modules, carries the Quarkus Maven plugin that builds
the application and its container image, and holds the configuration in
`src/main/resources/application.properties`.

The configuration is long, because each module brings its own datasource,
Kafka channels, and settings. It stays readable when it is grouped by
module, and when every key that belongs to a module carries the module's
name:

```properties
# --- Tickets ----------------------------------------------------------------
quarkus.datasource.tickets.db-kind=postgresql
quarkus.hibernate-orm.tickets.datasource=tickets
quarkus.hibernate-orm.tickets.packages=com.example.helpdesk.tickets.adapters.persistence
mp.messaging.outgoing.tickets-out.topic=helpdesk.tickets
helpdesk.tickets.attachments.bucket=helpdesk-tickets-attachments

# --- Service levels ---------------------------------------------------------
quarkus.datasource.service-levels.db-kind=postgresql
mp.messaging.incoming.service-levels-ticket-events.topic=helpdesk.tickets
```

The names of datasources and persistence units need no quotes, even
`service-levels` with its hyphen: Quarkus reads the segment between
`datasource.` and the next known key as the name.

Values that differ between environments, such as addresses and secrets, are
not in this file. They come from environment variables at runtime
([Chapter 23](23-running-on-kubernetes.md)), and Quarkus profiles such as
`%dev` and `%test` set what differs during development and tests.

## Architecture tests

The build already guarantees two things: a core cannot use a framework, and
a module cannot use another module unless its `pom.xml` says so. Three rules
remain that Maven cannot express. The domain must not depend on the
application part of the core. Modules must not use each other's classes,
even if someone adds the Maven dependency. And only the persistence adapter
of a module may use its database entities.

These rules are checked with ArchUnit, in
`app/src/test/java/com/example/helpdesk/app/ArchitectureTest.java`. The
`app` module sees all classes, so the rules cover the whole application.
The test jars of the cores are left out, as their fakes are not part of the
application:

```java
@AnalyzeClasses(packages = "com.example.helpdesk",
        importOptions = {ImportOption.DoNotIncludeTests.class, ArchitectureTest.DoNotIncludeTestJars.class})
class ArchitectureTest {

    @ArchTest
    static final ArchRule domain_does_not_use_application =
            noClasses().that().resideInAPackage("..domain..")
                    .should().dependOnClassesThat().resideInAPackage("..application..")
                    .because("the domain is the innermost part of the core (Chapter 04)");

    @ArchTest
    static final ArchRule modules_do_not_use_each_other =
            slices().matching("com.example.helpdesk.(*)..")
                    .should().notDependOnEachOther()
                    .ignoreDependency(alwaysTrue(),
                            resideInAnyPackage("com.example.helpdesk.kernel..",
                                               "com.example.helpdesk.platform.."))
                    .because("modules talk to each other only through Kafka events");

    @ArchTest
    static final ArchRule only_persistence_adapters_use_entities =
            noClasses().that().resideOutsideOfPackage("..adapters.persistence..")
                    .should().dependOnClassesThat().areAnnotatedWith(Entity.class)
                    .because("a module's tables belong to its persistence adapter");
}
```

The `because` clauses matter more than they seem. When a rule fails a year
from now, the developer who broke it reads the reason in the build output,
and finds the chapter that explains it. Later chapters add two rules to the
same class: every REST endpoint and MCP tool states who may call it
([Chapter 17](17-security-with-keycloak.md)), and every class that receives
requests or events names its module for the logs
([Chapter 21](21-observability.md)).

## Running it for the first time

With Java 25 and a container runtime such as Docker or Podman installed,
two commands start the whole backend in development mode:

```console
$ git clone https://github.com/IcebergsAreCool/helpdesk.git
$ cd helpdesk/backend
$ ./mvnw install -DskipTests
$ ./mvnw quarkus:dev -pl app
```

The first command builds all modules once. The second starts the
application. Quarkus notices that no database, Kafka, or Keycloak is
configured for development, and its **Dev Services** start each of them in
a container, configured to match the application. Changes to any module of
the project, core or adapters, are picked up on the next request, without a
restart. The Dev UI at `http://localhost:8080/q/dev-ui` shows what is
running.

[Chapter 22](22-build-and-ship.md) adds Docker Compose for running the whole
system with the frontend, and describes what Dev Services start in detail.

## The theory behind this chapter

The module structure follows the hexagon and the modular monolith of
[Chapter 04](04-architecture.md). The shared kernel and the split into
bounded contexts come from [Chapter 03](03-domain-modelling.md), and the
architecture tests are part of the testing strategy of
[Chapter 08](08-testing-strategy.md).
