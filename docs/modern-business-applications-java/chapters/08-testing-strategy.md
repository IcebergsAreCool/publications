# 08 — Testing strategy

!!! abstract "In short"
    - Most tests should test the core, in plain Java, without a framework,
      database, or network. They run in milliseconds and cover the business
      rules.
    - Adapters are tested against real infrastructure, started locally in
      containers. Mocks of databases and Kafka give false confidence.
    - Contract tests and architecture tests catch problems that no single
      test can see: broken APIs, incompatible events, and eroding module
      borders.
    - AI features need two kinds of tests: fast tests with a fake model, and
      an evaluation against real examples that measures quality instead of
      asserting it.

## The problem: slow tests or false confidence

Teams that build business applications often end up in one of two places.

In the first, every test starts the whole application, a database, Kafka,
and Keycloak. The test suite takes forty minutes, fails now and then for
reasons nobody understands, and developers stop running it before they
push.

In the second, everything outside the class under test is replaced by
mocks. The tests are fast and green, and yet the application fails in
production, because the SQL was wrong, the Kafka message had a different
format, or the token had no organization in it.

A good testing strategy avoids both. It tests each thing at the level where
it can be tested best, and it relies on the architecture to make that
possible.

## The shape of the test suite

The hexagon ([Chapter 04](04-architecture.md)) divides the code into a core
without dependencies and adapters with exactly one technology each. The
test suite follows that division:

| Level | What it proves | Runs with | Speed | How many |
| --- | --- | --- | --- | --- |
| Core tests | Business rules, invariants, permission checks | Plain JUnit | Milliseconds | Many: hundreds |
| Adapter tests | SQL, mapping, Kafka serialization, REST and MCP translation | Real PostgreSQL, Kafka, Keycloak in local containers | Seconds | Some for every adapter |
| Module tests | One module with its adapters works as a whole | The module in Quarkus, infrastructure in containers | Seconds | A few per use case |
| Contract tests | APIs and events stay compatible with their users | Schema comparisons, contract files | Seconds | One per API and event type |
| Architecture tests | Module borders and the dependency rule hold | ArchUnit | Seconds | A small fixed set |
| End-to-end tests | The main paths work in a deployed system | Browser automation | Minutes | A handful |

The largest group is at the top of the table, and the smallest at the
bottom.

## Core tests

The core is plain Java, so its tests are plain unit tests. They need no
framework, start nothing, and run in milliseconds:

```java
@Test
void a_resolved_ticket_cannot_be_reopened_after_14_days() {
    var clock = MutableClock.at("2026-11-02T09:00:00Z");
    var ticket = aTicket().resolvedAt(clock.instant()).build();

    clock.advance(Duration.ofDays(15));

    assertThatThrownBy(() -> ticket.reopen(clock.instant(), "Still broken"))
            .isInstanceOf(ReopenPeriodExpired.class);
}
```

The test is named after the business rule it checks, so a failing test
explains itself. It also controls time. The core receives a `Clock`
([Chapter 02](02-modern-java.md)), and the test moves it forward, so
deadlines over weekends and public holidays are tested in milliseconds.
And it builds its ticket with a **test data builder**, `aTicket()`, which
creates valid objects with sensible defaults. Each test then only states
what matters to it.

For driven ports, core tests use fakes rather than mocks. An in-memory
`Tickets` repository that really stores tickets in a map behaves like the
real thing. A mock that is told what to return only tests what the test
already assumed.

Use cases are tested the same way, with the fake adapters and with an
`Actor` value for the user ([Chapter 07](07-security-and-identity.md)).
Every permission rule of the core has its own test.

## Adapter tests against real infrastructure

An adapter's job is to talk to one technology correctly. Whether the SQL
runs, whether the Kafka event matches the schema, whether the REST resource
returns the right status code: none of this can be tested with a mock.
Adapters are therefore tested against the real thing.

Locally, the real thing runs in containers. Quarkus **Dev Services** start
PostgreSQL, Kafka, Keycloak, and others automatically when a test needs
them, and stop them afterwards. They use the same versions as production,
so the tests find the same problems.

In the helpdesk, a typical repository test saves a ticket and loads it
again, with all its states and comments, and checks that a save with an
outdated version is rejected. A test of the outbox relay checks that it
publishes an event exactly as the schema describes it, and a consumer test
processes the same event twice and expects the data to change only once.
On the driving side, a test checks that the REST resource turns a "ticket
not open" outcome into a Problem Details response with status 409, and
another checks that the MCP tool `get_ticket` refuses a ticket of another
organization.

## Contract tests

Some failures only appear between two parties: the helpdesk changes a
field, and a partner's system breaks. **Contract tests** catch such changes
before they are released.

For REST APIs, the build compares the OpenAPI description with the last
released version, and fails on any change that would break callers. For
events, the schema registry, or a check in the build, rejects schemas that
are not compatible with the previous version. And for important partners,
both sides can agree on example requests and responses, which each side
then tests against. This is called *consumer-driven contract testing*.

## Architecture tests

Module borders and the dependency rule erode quietly, one shortcut at a
time. **Architecture tests** check the structure of the code instead of its
behavior, and fail the build when a rule is broken.

In the helpdesk, they check that the domain does not depend on the
application part of the core, and that no class in a core module uses
Quarkus, Jakarta, or Kafka. The build already prevents the latter, but the
test gives a clearer message. They also check that the adapters of one
module do not use classes of another module, and that only the persistence
adapter of a module uses its tables.

## End-to-end tests

A small number of tests use the deployed system the way a user does, with a
real browser. A customer contact opens a ticket, a support agent resolves
it, and the contact sees the solution. These tests prove that the
frontend, gateway, backend, Keycloak, and Kafka work together.

Keep them few. They are slow, they break for reasons outside the
application, and every rule they check is already checked faster at a lower
level. Their job is to prove that the pieces are connected, not to test the
rules again.

## Testing AI features

The triage suggestion uses a model whose answers vary, and two kinds of
tests handle this.

Almost all tests replace the `TriageAdvisor` port with a **fake model** that
returns fixed proposals. These tests check what the core does with a
proposal: that an unknown category is rejected, that a team that does not
serve this customer is not accepted, and that a timeout of the model leaves
the ticket unassigned instead of failing. They are fast, free, and always
give the same result.

The real model is measured with an **evaluation set**: a collection of past
tickets with their correct category and team. Running the model over it
shows how often it is right. The result is a number that is tracked over
time, not a pass or fail for each ticket. A new model or prompt is accepted
when the number does not get worse.

The [AI-Ready Application Guide](../../ai-ready-application-guide/chapters/11-evaluation.md)
covers evaluation in depth.

## Tests and other departments

In a large enterprise, the real database, Kafka, and Keycloak belong to
other departments ([Chapter 09](09-running-in-the-cloud.md)), and tests must
not depend on them. Every test that needs infrastructure starts its own
local copy, so it never waits for another department, or competes with
other teams for a shared environment.

What the application supplies to those departments, such as Keycloak
clients, Kafka topics, and Grafana dashboards, is kept as code and checked
in the build as well. After each deployment, a few **smoke tests** then
check that the application reaches the real services in that environment:
it can log in, read from its schema, and publish to its topic.

## What else to test

| Concern | How |
| --- | --- |
| Load | Load tests before important releases, with realistic numbers of tickets and agents |
| Security | Automated scans of dependencies and container images in every build; tests for each permission rule and for access across organizations |
| Frontend | Component tests for screens with logic; the end-to-end tests above for the main paths |
| Database migrations | Every migration runs against a copy of the previous schema in the build |

## Where this is applied

[Chapter 20](20-testing.md) builds the test suite of the helpdesk: core tests with builders
and a controllable clock, adapter and module tests with Dev Services,
contract and architecture tests, the fake model and the evaluation set,
and end-to-end tests with Playwright.
