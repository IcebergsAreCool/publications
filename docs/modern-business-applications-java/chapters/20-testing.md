# 20 — Testing the application

!!! abstract "In short"
    - The core tests run in plain JUnit in a few seconds. They cover every
      business rule and every permission rule.
    - The fakes that core tests use are checked against the real adapters
      with a shared test suite, so a green core test means the same thing
      as a green adapter test.
    - Adapter tests use `@QuarkusTest` with Dev Services: real PostgreSQL,
      Kafka, and storage in containers. A dedicated set of tests tries to
      reach another organization's tickets through every way in.
    - Contract tests guard the API and the events; architecture tests guard
      the structure. An evaluation set measures the model.
    - The frontend has component tests with Vitest, and a handful of
      end-to-end tests with Playwright prove that everything is connected.

## The problem: making the strategy real

[Chapter 08](08-testing-strategy.md) described the shape of a good test
suite: many fast tests of the core, some tests of each adapter against real
infrastructure, and a few tests of the whole system. This chapter builds
that suite for the helpdesk, and shows the tools and patterns that make each
level cheap enough to write.

## What this chapter builds

| Path | What it holds |
| --- | --- |
| `backend/*/core/src/test/java/` | Core tests, builders, fakes, and the shared suites for ports |
| `backend/shared-kernel/src/test/java/` | `MutableClock`, the actor builders, and `DirectUnitOfWork`, for the core tests of every module |
| `backend/app/src/test/java/` | Adapter and module tests with `@QuarkusTest`, the fake models, the architecture tests, the contract tests, the tests across organizations, and the evaluation |
| `backend/scripts/sample-data/` | Invented rows for the test of the migrations |
| `backend/tickets/adapters/src/evaluation/` | The evaluation set for the triage suggestions |
| `.github/workflows/helpdesk-evaluation.yml` | The nightly run of the evaluation |
| `frontend/src/**/*.test.tsx`, `frontend/src/test/` | Component tests, with the mock server and test data |
| `frontend/e2e/` | End-to-end tests with Playwright |

## The suite at a glance

| Level | Where | Tools | Count | Time |
| --- | --- | --- | --- | --- |
| Core | `*/core`, `shared-kernel`, `platform` | JUnit, AssertJ | 143 | A few seconds |
| Port suites | `*/core` and `app` | JUnit, `@QuarkusTest` | Four suites, for the ports whose fakes imitate the database | Seconds |
| Adapters and modules | `app` | `@QuarkusTest`, Dev Services, REST Assured, McpAssured, KafkaCompanion | 43 | About two minutes |
| Contracts and architecture | `app`, the pipeline | ArchUnit, oasdiff, JSON Schema | 23 | Seconds |
| Evaluation | `app`, with the set from `tickets/adapters` | JUnit, the real model | One run, one score per field | Minutes, nightly |
| Frontend components | `frontend/src` | Vitest, React Testing Library, MSW | 17 | Seconds |
| End to end | `frontend/e2e` | Playwright, Docker Compose | Five | A few minutes |

The counts are those of the sample in this book's repository; a helpdesk
in production use has many more, but the proportions are what matter. If
the adapter tests outgrow the core tests, rules have probably leaked into
the adapters.

The adapter tests live in the `app` module, not in the adapters modules. A
`@QuarkusTest` starts the whole application, with the one
`application.properties` that the `app` module holds
([Chapter 11](11-project-setup.md)), and an adapters module on its own is
not an application. The tests keep the package of the code they test, so
`JpaTicketsTest` is found in
`app/src/test/java/com/example/helpdesk/tickets/adapters/persistence/`.

## Core tests

[Chapter 12](12-domain-core.md) introduced the two helpers that make core
tests short: the test data builders, such as `aTicket()`, and the
`MutableClock`. [Chapter 13](13-use-cases-and-ports.md) added fakes for the
driven ports, and actor builders such as `anAgent("agent-0815")`. With them,
every business rule and every permission rule gets its own test, named
after the rule.

Rules with many cases are written as parameterized tests, in a form the
business can review. The business calendar is the best example:

```java
@ParameterizedTest(name = "from {0} to {1}: {2}")
@CsvSource({
        "2026-11-06T16:00, 2026-11-09T10:00, PT2H",   // Friday afternoon to Monday morning
        "2026-11-09T07:00, 2026-11-09T08:30, PT0S",   // before opening time
        "2026-11-09T16:30, 2026-11-10T09:30, PT1H",   // evening to next morning
        "2026-12-24T16:00, 2026-12-28T10:00, PT2H",   // across a public holiday and a weekend
})
void counts_business_hours(LocalDateTime from, LocalDateTime to, Duration expected) {
    var calendar = new BusinessHours(BERLIN, LocalTime.of(9, 0), LocalTime.of(17, 0),
            EnumSet.range(MONDAY, FRIDAY), Set.of(LocalDate.of(2026, 12, 25)));

    var counted = calendar.businessTimeBetween(
            from.atZone(BERLIN).toInstant(), to.atZone(BERLIN).toInstant());

    assertThat(counted).isEqualTo(expected);
}
```

Each line is a case that a team lead can check with a calendar in their
hand. When the business reports a wrong deadline, the first step is to add
their case as a new line.

## Fakes that behave like the real thing

Core tests are only as good as their fakes. If `InMemoryTickets` accepted
an outdated update that the real repository would reject, every core test
of conflicts would pass, and production would behave differently.

The helpdesk therefore writes the expectations for each driven port once,
as an abstract test class, and runs it against both the fake and the real
adapter:

```java
public abstract class TicketsContract {

    protected abstract Tickets tickets();

    protected abstract <T> T inTransaction(Supplier<T> work);

    @Test
    void a_ticket_is_loaded_exactly_as_it_was_saved() {
        var ticket = aTicket().assignedTo("network", "agent-0815").withAttachments(2).build();
        inTransaction(() -> { tickets().add(ticket); return null; });

        var loaded = inTransaction(() -> tickets().byNumber(ticket.number()).orElseThrow());

        assertThat(loaded.snapshot()).isEqualTo(ticket.snapshot());
    }

    @Test
    void a_change_based_on_an_outdated_version_is_rejected() {
        var ticket = aTicket().assignedTo("network", "agent-0815").build();
        inTransaction(() -> { tickets().add(ticket); return null; });
        var first = inTransaction(() -> tickets().byNumber(ticket.number()).orElseThrow());
        var second = inTransaction(() -> tickets().byNumber(ticket.number()).orElseThrow());

        first.waitForCustomer(NOW);
        inTransaction(() -> tickets().update(first));
        second.resolve("Restarted the router.", AGENT, NOW);

        assertThatThrownBy(() -> inTransaction(() -> tickets().update(second)))
                .isInstanceOf(ConcurrentChange.class);
    }
}
```

The contract lives in the test sources of the core module, which publishes
them as a test-jar ([Chapter 11](11-project-setup.md)); the `app` module
uses it as a test dependency. Two small classes run it:

```java
class InMemoryTicketsTest extends TicketsContract {
    private final InMemoryTickets tickets = new InMemoryTickets();
    @Override protected Tickets tickets() { return tickets; }
    @Override protected <T> T inTransaction(Supplier<T> work) { return work.get(); }
}

@QuarkusTest
class JpaTicketsTest extends TicketsContract {
    @Inject Tickets tickets;
    @Override protected Tickets tickets() { return tickets; }
    @Override protected <T> T inTransaction(Supplier<T> work) {
        return QuarkusTransaction.requiringNew().call(work::get);
    }
}
```

The same pattern covers `TicketQueries`, including the test that a list
for one organization contains no other organization's tickets, and the
Teams module's `Teams` and `Assignments`. The other fakes are simple
enough to be obviously right, such as a map of contract levels. A port
gets a shared suite as soon as its fake has to imitate what the database
does: versions, order, or which rows a query finds.

## Adapter and module tests

Adapter tests start the application in Quarkus with `@QuarkusTest`. Dev
Services start PostgreSQL, Kafka, and the S3-compatible storage in
containers, once for the whole test run. Keycloak is not needed, because
the tests set the user themselves, and the two models are replaced by
fakes: `FakeTriageAssistant` always gives the same answer, and
`FakeEmbeddingModel` turns words into a vector, so that texts with the same
words lie close together. Both are CDI alternatives in the test sources.
The tests then use the modules from the outside, through the same ways in
as real clients.

### REST

REST Assured sends real HTTP requests. `@TestSecurity` sets the user and
the permissions for one test, and `@OidcSecurity` adds the claims of the
token, such as the organization:

```java
@Test
@TestSecurity(user = "agent-0815", roles = {"ticket:read", "ticket:resolve"})
void resolving_with_an_outdated_version_is_refused() {
    var number = testTickets.assignedTo("network", "agent-0815");
    memberships.add("agent-0815", "network");
    var version = given().get("/api/tickets/{number}", number).then().extract().header("ETag");
    testTickets.addCommentAsCustomer(number, "Any news?");

    given().contentType(JSON)
            .header("X-Requested-With", JAVASCRIPT)
            .header("If-Match", version)
            .body(Map.of("solution", "Restarted the router."))
            .when().post("/api/tickets/{number}/resolve", number)
            .then().statusCode(412)
            .contentType("application/problem+json")
            .body("type", endsWith("/changed-in-the-meantime"));
}
```

`testTickets` is a small helper that creates tickets through the use cases,
so that tests never insert rows behind the module's back, and returns the
new ticket's number as text. `memberships` records the agent as a member
of the team in the Tickets module's copy, as the event from the Teams
module would. The header `X-Requested-With` belongs to every change, as it
does in the React app ([Chapter 17](17-security-with-keycloak.md)).

### Other organizations

[Chapter 07](07-security-and-identity.md) asked for a test, for every way
in, that tries to read another organization's ticket. They live together
in one class in the `app` module, so that a reviewer can see at a glance
that none is missing:

```java
@QuarkusTest
@TestSecurity(user = "contact-acme", roles = {"ticket:read", "ticket:comment", "ticket:reopen"})
@OidcSecurity(claims = @Claim(key = "organization", value = "acme"))
class OtherOrganizationsTest {

    @Inject
    TestTickets testTickets;

    @Test
    @Covers("GET /api/tickets/{number}")
    void the_ticket_cannot_be_read() {
        var number = testTickets.openFor("globex");
        given().get("/api/tickets/{number}", number).then().statusCode(404);
    }

    @Test
    @Covers("POST /api/tickets/{number}/comments")
    void the_ticket_cannot_be_commented() {
        var number = testTickets.openFor("globex");
        given().contentType(JSON).header("X-Requested-With", "JavaScript")
                .body(Map.of("text", "Hello"))
                .post("/api/tickets/{number}/comments", number).then().statusCode(404);
    }

    @Test
    @Covers("GET /api/tickets")
    void the_ticket_does_not_appear_in_lists() {
        var number = testTickets.openFor("globex");
        given().get("/api/tickets?state=open").then().statusCode(200)
                .body("items.number", not(hasItem(number)));
    }

    @Test
    @Covers("tool get_ticket")
    void the_mcp_tool_does_not_reveal_the_ticket() {
        var number = testTickets.openFor("globex");
        McpAssured.newConnectedStreamableClient()
                .when()
                .toolsCall("get_ticket", Map.of("number", number),
                        response -> assertThat(response.isError()).isTrue())
                .thenAssertResults();
    }

    // and one test for each further way in: attachments, reopening,
    // the partner API, and every other MCP tool
}
```

`McpAssured` comes from the MCP server extension's test module. It connects
to the application's MCP endpoint like a real agent, and calls tools
through the protocol.

Before each test, the class checks that it is complete. It finds every
REST endpoint and MCP tool whose `@RolesAllowed` names a permission that
customer contacts or partner systems can hold, with ArchUnit's class
reader, and compares them with the `@Covers` annotations of its tests. The
few ways in that never address an existing ticket, such as opening a new
one, are listed as exceptions. A new endpoint for customers without a test
here fails every test of the class, so it cannot slip through.

### Kafka

The Kafka consumers are tested with KafkaCompanion, which sends and reads
records on the Kafka that Dev Services started. The test that proves
idempotency sends the same event twice:

```java
@QuarkusTest
@QuarkusTestResource(KafkaCompanionResource.class)
class TicketEventsConsumerTest {

    @InjectKafkaCompanion
    KafkaCompanion kafka;

    @Inject
    TestClocks clocks;

    @Test
    void the_same_event_twice_starts_one_clock() {
        var ticketId = UUID.randomUUID().toString();
        var event = TestEvents.ticketCreated(ticketId, "acme", "2026-11-02T09:00:00Z");

        kafka.produceStrings()
                .fromRecords(new ProducerRecord<>("helpdesk.tickets", ticketId, event),
                             new ProducerRecord<>("helpdesk.tickets", ticketId, event))
                .awaitCompletion();

        await().atMost(Duration.ofSeconds(10))
                .untilAsserted(() -> assertThat(clocks.countFor(ticketId)).isEqualTo(1));
    }
}
```

Other tests check that the outbox relay publishes every entry in the order
it was written, that a broken payload ends up in the dead-letter topic, and
that the payload of every event type validates against its JSON schema
([Chapter 16](16-events-with-kafka.md)). The test of the relay writes
events of a type that no reader knows, so the module's consumers ignore
them, as tolerant readers do.

### Database migrations

The pipeline runs one more database test with every change, the script
`backend/scripts/check-migrations.sh`. It creates a database with the
schema of the last release, fills it with that release's sample data, and
runs the new migrations against it. A migration that only works on an
empty database fails here, not in production. The sample data is a file of
invented rows per module, in `backend/scripts/sample-data/`, committed
together with the schema it fits. The script therefore takes the files of
the release, and finally checks that the current files fit the current
schema, because the next release's check will load them.

## Contract tests

The REST contract is checked in two steps. A test in the `app` module
compares the description that Quarkus generates with the committed file
`code/api/helpdesk-api.yaml` ([Chapter 15](15-rest-and-mcp.md)), and fails
with the instruction to update the file. Then the pipeline compares the
committed file with the one from the last release, using oasdiff, and
fails if a partner operation changed in a breaking way:

```bash
cd "$(dirname "${BASH_SOURCE[0]}")"
previous_tag="$(git describe --tags --abbrev=0 --match 'v*')"
git show "${previous_tag}:./helpdesk-api.yaml" > "${previous}"
oasdiff breaking "${previous}" helpdesk-api.yaml --match-path '^/partner/' --fail-on ERR
```

These are the essential lines of `code/api/check-breaking-changes.sh`,
which also handles the first release, when there is nothing to compare
with. The script works in its own folder, and the `./` tells `git show`
that the path is relative to it. So the script does not need to know where
the repository keeps the helpdesk; the migration check of
[Chapter 22](22-build-and-ship.md) finds the backend in the same way.

Breaking changes to the frontend API are allowed, because the React app is
released together with it. Breaking changes to the partner API need a new
version ([Chapter 24](24-evolving.md)).

For events, the schema registry checks the compatibility of each new schema
when the pipeline registers it, and the build validates example events
against their schemas, as shown above.

## Architecture tests

The ArchUnit rules from [Chapter 11](11-project-setup.md) run in the `app`
module with every build. Next to them, two rules check what every way in
must declare. Every REST method and every tool method must carry
`@RolesAllowed`, `@Authenticated`, or a deliberate `@PermitAll`. The
setting `deny-unannotated-endpoints` already refuses requests to
unannotated methods, but the test names the method in the build output,
before anyone calls it. And every class with endpoints, tools, or Kafka
consumers must name its module with `@InModule`, so that its log entries
carry the module ([Chapter 21](21-observability.md)).

Two more tests compare the code with files that other teams read.
`RealmRolesTest` compares the roles of the development realm with the
Terraform files ([Chapter 17](17-security-with-keycloak.md)), and
`OpenApiContractTest` the generated API description with the committed one
([Chapter 15](15-rest-and-mcp.md)).

## Testing the AI features

The use case `SuggestTriage` is tested like any other, with a fake advisor,
`FixedTriageAdvisor`, that returns fixed proposals. These tests check what
matters most: that the model receives the ticket's text and the lists to
choose from, and nothing else; that a prompt injection in the ticket text
changes nothing the core would not allow, because the fake simply returns
what an injected model might return, and the core must reject it; that an
empty proposal leaves the ticket without a suggestion; and that the same
event twice asks the model once. `TriageCheckTest` checks, field by field,
that the core drops an unknown category, a team that does not serve the
customer, and a critical priority for a printer problem. The fake
embedding model can also fail, as the AI gateway may, and
`PgVectorSimilarTicketsTest` checks that the search then finds nothing and
that the embedding stays missing, both without an error.

The real model is measured with the **evaluation set** from
[Chapter 08](08-testing-strategy.md):

```text
tickets/adapters/src/evaluation/
├── triage-cases.jsonl     one case per line: the ticket, the contract, the teams, and the right answer
├── baseline.json          the scores of the current model and prompt, per field
└── README.md              how to run it
```

The thirty cases in the book's repository are invented and show the
format, including two attempts at prompt injection and a ticket in German.
A team's real set holds several hundred anonymized past tickets, with the
category, priority, and team that an experienced agent chose.

A Maven profile, `evaluation`, runs a single test in the `app` module,
`TriageEvaluation`, against a real model; the normal build never runs it.
Its test profile removes the fake assistant and points the adapter at the
address in `AI_GATEWAY_URL`, with the alias `helpdesk-triage`:

```console
$ AI_GATEWAY_URL=https://ai-gateway.test.example.com AI_GATEWAY_KEY=... \
      ./mvnw verify -Pevaluation -pl app -am
```

It sends every case through the adapter and `TriageCheck`, as in
production, counts how often each field of the checked suggestion matches,
and writes a report to `target/evaluation/triage-report.json`. It fails if
a score falls more than two percentage points below the baseline. A
workflow of its own, `helpdesk-evaluation.yml`, runs it every night against
the AI gateway's test environment, and in every pull request that changes
the prompt, the answer record, the check, the configured model, or the
set. When a change improves the scores, the pull request also updates
`baseline.json`, so that the bar only goes up. The baseline in the
repository starts at zero; the first run against the real model sets it.

## Frontend tests

Component tests render one component with React Testing Library, and use
Mock Service Worker to answer its HTTP requests. The most important ones
check that the frontend shows what the core says, without knowing any
rule itself:

```tsx
test("shows the core's violation next to the priority field", async () => {
  server.use(
    http.post("/api/tickets", () =>
      problem({
        type: "https://helpdesk.example.com/problems/invalid-request",
        title: "The request breaks business rules",
        status: 422,
        violations: [
          {
            field: "priority",
            code: "priority.critical-not-allowed",
            message: "Critical priority is reserved for outages and premium contracts.",
          },
        ],
      }),
    ),
  );
  render(<NewTicketForm />, { wrapper: TestProviders });

  await userEvent.type(screen.getByLabelText("Title"), "Printer on floor 3 jams");
  await userEvent.type(screen.getByLabelText("What happened?"), "Every second page jams.");
  await userEvent.selectOptions(screen.getByLabelText("Priority"), "CRITICAL");
  await userEvent.click(screen.getByRole("button", { name: "Open ticket" }));

  expect(await screen.findByText(/reserved for outages/)).toBeVisible();
  expect(screen.getByLabelText("Priority")).toHaveAccessibleDescription(/reserved for outages/);
  expect(screen.getByLabelText("Priority")).toHaveAttribute("aria-invalid", "true");
});
```

`problem` builds an answer with Problem Details, typed by the generated
schema, so a test cannot invent a field that the backend does not send.
The mock server in `src/test/server.ts` answers `/api/me` for every test,
and treats any other request that a test did not expect as an error, so a
component cannot call an address silently.

The test finds elements by their labels and roles, as a user or a screen
reader would, and checks that the message is the field's accessible
description. If a label disappears, the test fails, which keeps the app
accessible as a side effect. A second test checks that the form keeps what
the user typed when the core rejects the ticket
([Chapter 18](18-react-frontend.md)).

## End-to-end tests

Five tests with Playwright run against the whole system, started with
Docker Compose ([Chapter 22](22-build-and-ship.md)): the React app, the
backend, Keycloak, PostgreSQL, Kafka, and the storage. A setup project of
Playwright runs first. It logs in through Keycloak's real login page, once
for each of the four users the tests need, and stores the sessions, which
the tests reuse. The system starts empty, as in production, so the setup
then creates the teams and the customer *acme* with its contact through
the API, as an administrator would through the app. The most important
test follows a ticket through its life:

```ts
test("a contact opens a ticket, an agent resolves it, the contact sees the solution", async ({ browser }) => {
  const contact = await pageFor(browser, "contact-acme");
  await contact.goto("/tickets/new");
  await contact.getByLabel("Title").fill("VPN is down in Hamburg");
  await contact.getByLabel("What happened?").fill("Nobody can connect since 8:00.");
  await contact.getByLabel("Category").selectOption("NETWORK");
  await contact.getByRole("button", { name: "Open ticket" }).click();
  const number = await contact.getByTestId("ticket-number").textContent();

  const agent = await pageFor(browser, "agent-0815");
  await openWhenAssigned(agent, number!);
  await agent.getByLabel("Solution").fill("Restarted the VPN gateway.");
  await agent.getByRole("button", { name: "Resolve" }).click();
  await expect(agent.getByTestId("ticket-status")).toHaveText("Resolved");

  await contact.reload();
  await expect(contact.getByText("Restarted the VPN gateway.")).toBeVisible();
});
```

`openWhenAssigned` reloads the agent's page until the Teams module has
assigned the ticket, which happens through Kafka a moment after it was
created. The test therefore proves more than the screens: it proves that
the modules are connected through their events, which no other test does.
Before the test turns to the contact, it waits until the agent's page
shows the ticket as resolved. Without that, the contact's page could load
before the backend has stored the solution, and the test would fail only
on a slow day. The test of the team lead waits in the same way for the
answer to the move before it leaves the page, because the browser cancels
a request whose page is left.

The other four tests cover logging in and out, an expired session, an
attachment upload and download, and a team lead who reassigns a ticket.
Nothing else is tested end to end. Every rule these tests pass through is
already tested, faster, at a lower level.

## Running the tests

Developers run the core tests of the module they work on all the time; in
Quarkus dev mode, continuous testing runs the affected tests after every
change. `./mvnw verify` in `code/backend` runs everything up to the
architecture tests in a few minutes. The pipeline runs the same, plus the
frontend tests, the migration test, the contract check against the last
release, and the end-to-end tests ([Chapter 22](22-build-and-ship.md)).
The evaluation runs on its own, at night.

## The theory behind this chapter

The levels of the test suite, fakes rather than mocks, real infrastructure
for adapters, contract and architecture tests, and the evaluation set come
from [Chapter 08](08-testing-strategy.md). The tests across organizations
come from [Chapter 07](07-security-and-identity.md).
