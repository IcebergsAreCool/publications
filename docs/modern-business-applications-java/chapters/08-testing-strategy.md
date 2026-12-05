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
mocks. The tests are fast and green, and the application still fails in
production, because the SQL was wrong, the Kafka message had a different
format, or the token had no organization in it.

A good testing strategy avoids both. It tests each thing at the level where
it can be tested best, and it relies on the architecture to make that
possible.

## The shape of the test suite

The hexagon ([Chapter 04](04-architecture.md)) divides the code into a
core without dependencies and adapters with exactly one technology each.
The test suite follows that division:

| Level | What it proves | Runs with | Speed | How many |
| --- | --- | --- | --- | --- |
| Core tests | Business rules, invariants, permission checks | Plain JUnit | Milliseconds | Many: hundreds |
| Adapter tests | SQL, mapping, Kafka serialization, REST and MCP translation | Real PostgreSQL, Kafka, Keycloak in local containers | Seconds | Some for every adapter |
| Module tests | One module with its adapters works as a whole | The module in Quarkus, infrastructure in containers | Seconds | A few per use case |
| Contract tests | APIs and events stay compatible with their users | Schema comparisons, contract files | Seconds | One per API and event type |
| Architecture tests | Module borders and the dependency rule hold | ArchUnit | Seconds | A small fixed set |
| End-to-end tests | The main paths work in a deployed system | Browser automation | Minutes | A handful |

The largest group is at the top, and the smallest at the bottom.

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

Some habits make core tests easy to write and read:

- **Name tests after the business rule** they check, so a failing test
  explains itself.
- **Control time.** The core receives a `Clock`
  ([Chapter 02](02-modern-java.md)); tests move it forward. Deadlines over
  weekends and public holidays are tested in milliseconds.
- **Use test data builders** such as `aTicket()`, which create valid
  objects with sensible defaults, so each test states only what matters to
  it.
- **Use fakes, not mocks, for driven ports.** An in-memory `Tickets`
  repository that really stores tickets in a map behaves like the real
  thing. A mock that is told what to return tests only what the test
  already assumed.

Use cases are tested the same way: with the fake adapters, and with an
`Actor` value for the user ([Chapter 07](07-security-and-identity.md)).
Every permission rule of the core has its own test.

## Adapter tests against real infrastructure

An adapter's job is to talk to one technology correctly. Whether the SQL
runs, whether the Kafka event can be read by the schema, whether the REST
resource returns the right status code: none of this can be tested with a
mock. Test adapters against the real thing.

Locally, the real thing runs in containers. Quarkus **Dev Services** start
PostgreSQL, Kafka, Keycloak, and others automatically when a test needs
them, and stop them afterwards. The same versions as in production are
used, so the test finds the same problems.

Typical adapter tests in the helpdesk:

- The repository saves a ticket and loads it again, with all states and
  comments, and rejects a save with an outdated version.
- The outbox relay publishes an event exactly as the schema describes it.
- The Kafka consumer processes an event twice and changes the data once.
- The REST resource turns a "ticket not open" outcome into a Problem
  Details response with status 409.
- The MCP tool `get_ticket` refuses a ticket of another organization.

## Contract tests

Some failures only appear between two parties: the helpdesk changes a
field, and a partner's system breaks. **Contract tests** catch these
changes before they are released.

- **REST APIs.** The build compares the OpenAPI description with the last
  released version and fails on changes that would break callers.
- **Events.** The schema registry, or a check in the build, rejects event
  schemas that are not compatible with the previous version.
- **Partners.** For important partners, both sides can agree on example
  requests and responses, and each side tests against them. This is called
  *consumer-driven contract testing*.

## Architecture tests

The module borders and the dependency rule erode quietly, one shortcut at a
time. **Architecture tests** check the structure of the code instead of its
behavior, and fail the build when a rule is broken:

- The domain does not depend on the application part of the core.
- No class in a core module uses Quarkus, Jakarta, or Kafka. (The build
  already prevents this; the test gives a clearer message.)
- The adapters of one module do not use classes of another module.
- Only the persistence adapter of a module uses its tables.

## End-to-end tests

A small number of tests use the deployed system the way a user does, with
a real browser: a customer contact opens a ticket, a support agent resolves
it, the contact sees the solution. They prove that the frontend, gateway,
backend, Keycloak, and Kafka work together.

Keep them few. They are slow, they break for reasons outside the
application, and every rule they check is already checked faster at a
lower level. Their job is to prove that the pieces are connected, not to
test the rules again.

## Testing AI features

The triage suggestion uses a model whose answers vary. Two kinds of tests
handle this:

- **Tests with a fake model.** Almost all tests replace the `TriageAdvisor`
  port with a fake that returns fixed proposals. They check what the core
  does with a proposal: that an unknown category is rejected, that a team
  that does not serve this customer is not accepted, and that a timeout of
  the model leaves the ticket unassigned instead of failing. These tests are
  fast, free, and always give the same result.
- **An evaluation against real examples.** An **evaluation set** is a
  collection of past tickets with their correct category and team. Running
  the real model over it measures how often it is right. The result is a
  number that is tracked over time, not a pass or fail on each ticket. A
  new model or prompt is accepted when the number does not get worse.

The [AI-Ready Application Guide](../../ai-ready-application-guide/chapters/11-evaluation.md)
covers evaluation in depth.

## Tests and other departments

In a large enterprise, the real database, Kafka, and Keycloak belong to
other departments ([Chapter 09](09-running-in-the-cloud.md)). Tests must not
depend on them:

- Every test that needs infrastructure starts its own local copy, so it
  never waits for another department or competes for a shared
  environment.
- What the application supplies to those departments, such as Keycloak
  clients, Kafka topics, and Grafana dashboards, is kept as code and
  checked in the build.
- After each deployment, a few **smoke tests** check that the application
  reaches the real services in that environment: it can log in, read from
  its schema, and publish to its topic.

## What else to test

| Concern | How |
| --- | --- |
| Load | Load tests before important releases, with realistic numbers of tickets and agents |
| Security | Automated scans of dependencies and container images in every build; tests for each permission rule and for access across organizations |
| Frontend | Component tests for screens with logic; the end-to-end tests above for the main paths |
| Database migrations | Every migration runs against a copy of the previous schema in the build |

## Where this is applied

Chapter 20 builds the test suite of the helpdesk: core tests with builders
and a controllable clock, adapter and module tests with Dev Services,
contract and architecture tests, the fake model and the evaluation set,
and end-to-end tests with Playwright.
