# 10 — Change over time

!!! abstract "In short"
    - A business application changes for its whole life: its rules, its data,
      its interfaces, its platform, and sometimes its structure.
    - Make every change in small steps that keep the running system working.
      Databases, APIs, and events change by first adding the new, then
      moving the users, and only then removing the old.
    - Keep the platform current in small, regular updates. A long-skipped
      upgrade becomes a project; a monthly one is routine.
    - Legacy applications are replaced one piece at a time, with the new
      application growing around the old one, not in one big switch-over.

## The problem: three years later

The helpdesk has been running for three years. This quarter, five changes
are on the list:

1. Sales introduce a premium contract with support around the clock.
2. The field `priority` in the `TicketCreated` event should become an
   object with a level and a reason. Three other systems read the event.
3. The partner API needs a breaking change; twelve partners use it.
4. Java 29 and a new Quarkus version are due.
5. The Service levels module has grown, and another team should take it
   over as its own service.

And the company wants to retire the old helpdesk that some departments
still use.

Each of these changes is ordinary. The question is whether they can be
made without stopping the helpdesk, without breaking the twelve partners,
and without a project that takes half a year.

## Kinds of change

| Change | Typical example | Approach |
| --- | --- | --- |
| Business rules | New contract type | Change the core; tests prove the old rules still hold |
| Database | Split a column, add a table | Expand and contract |
| REST and MCP | Rename a field, change a tool | Compatible changes; versions for breaking ones |
| Events | Change a field's type | Compatible schemas; new event version if necessary |
| Platform | Java, Quarkus, PostgreSQL versions | Small, regular, automated updates |
| Module borders | Move responsibility, extract a service | Step by step, using the existing events |
| Legacy replacement | Retire the old helpdesk | Grow the new around the old |

## Business rules

Rule changes are the most frequent, and the architecture makes them the
easiest. The premium contract changes the Service levels core: its clock
must count every hour instead of business hours. Thanks to the model in
[Chapter 03](03-domain-modelling.md), the change is local. A new kind of
calendar is added to the contract, the clock uses it, and the core tests
cover both the new calendar and every old one.

Sealed types help here too. If a new contract level is added to a sealed
type, the compiler lists every `switch` that has to decide what it means
([Chapter 02](02-modern-java.md)).

When a rule change should go live at a certain date, or only for some
customers first, a **feature flag** switches it on by configuration. Remove
the flag once the change is fully live; old flags are a source of
confusion.

## Database changes: expand and contract

During a deployment, old and new instances of the application run at the
same time, against the same database. A migration that renames a column
breaks the old instances immediately. Database changes therefore follow
the **expand and contract** pattern, in separate releases:

1. **Expand.** Add the new structure next to the old one, for example a new
   column. The new version writes both, and reads the new one where it is
   filled.
2. **Migrate.** Copy the existing data into the new structure, in batches,
   while the application runs.
3. **Contract.** Once no running version uses the old structure, remove it.

Each step is a Flyway migration, versioned with the code and run by the
application at startup. The database team reviews migrations like any
other change to its service.

## API changes

### Compatible changes

Most API changes can be made without breaking callers:

- Adding an optional field to a request or response.
- Adding a new endpoint or a new MCP tool.
- Adding a new value to a list of values, if callers were told to expect
  unknown ones.

Make callers robust from the start: document that they must ignore fields
they do not know. The build checks every change of the OpenAPI description
against the last release ([Chapter 08](08-testing-strategy.md)).

### Breaking changes

When a change cannot be made compatible, the partner API gets a **new
version** next to the old one: `/partner/v2/tickets` beside
`/partner/v1/tickets`. Both are thin adapters over the same use cases, so
the second version costs little. The old version is marked as
*deprecated*, with a date on which it will be switched off, and partners
are told directly. A response header tells every caller of the old version
about the date. On that date, the old adapter is removed.

The frontend API needs no versions. The React app and the backend are
released together, and the gateway serves the matching frontend.

### MCP tools

For an AI agent, the description of a tool is part of the contract: it is
what the model reads to decide how to use the tool. Changing a description
can change how agents behave. Treat descriptions like code: review them,
and check with a few real tasks that agents still use the tools
correctly.

## Event changes

Events are read by consumers the publisher may not even know, and they are
kept for a long time. Changing them needs the most care.

**Compatible changes** follow the same rule as for APIs: add optional
fields; never rename, remove, or change the type of an existing one. The
schema registry rejects schemas that are not compatible with the previous
version ([Chapter 06](06-integration.md)).

For a change like the `priority` field from the list above, which is not
compatible, publish a **new version of the event** next to the old one:

1. The Tickets module publishes both `TicketCreated` version 1 and
   version 2 for a while, from the same outbox entry.
2. Consumers move to version 2 at their own pace.
3. When nobody reads version 1 any more, it is no longer published.

Consumers that need to read old events, for example to rebuild a local
copy, convert version 1 into version 2 when they read it.

## Keeping the platform current

Java, Quarkus, the database, Kafka, and every library receive updates:
fixes for security problems, new features, and support for newer versions
of the services around them. The cost of an update grows with the number
of versions skipped.

- **Update small and often.** A tool such as Renovate or Dependabot
  proposes library updates automatically. With a good test suite, most of
  them are merged within days.
- **Follow the LTS releases of Java.** Move to each new long-term support
  release within its first year. The core uses few libraries, so most of
  the work is in the adapters.
- **Follow the framework.** Quarkus releases often; staying close to the
  current version keeps each step small. Its update tooling rewrites much of
  the code that changes between versions.
- **Re-evaluate AI models.** Providers retire models. The evaluation set
  ([Chapter 08](08-testing-strategy.md)) shows whether a new model is at
  least as good before it replaces the old one.

The shared services change too, on the providing department's schedule. A
new PostgreSQL or Kafka version is tested early with the local copies in
the test suite, before the department upgrades the shared service.

## Changing module borders

### Moving responsibility

Sometimes the business finds that a responsibility sits in the wrong
module. Escalations, for example, may move from Teams to Service levels.
Because modules communicate only through events and own their data, such a
move is a sequence of small steps: the new owner starts to build its own
copy of the data from the events, takes over the decision, and publishes
the events; then the old owner stops.

### Extracting a module into a service

The Service levels module should become a separate service, run by
another team. In a modular monolith that follows the rules of
[Chapter 04](04-architecture.md), it already:

- owns its database schema;
- reads and writes Kafka topics, and calls no other module directly;
- has its own core and adapters.

Extracting it therefore needs no change to its code:

1. Build the module as its own Quarkus application, with its own container
   image and Helm chart.
2. Deploy it next to the monolith, with its consumers switched off.
3. Switch its consumers on in the new service and off in the monolith,
   in one release. Kafka's consumer groups hand over where the monolith
   stopped.
4. Remove the module from the monolith's build.

This is the payoff of the strict borders: a structural change that would
be a large project in a tangled application becomes a release.

## Modernizing a legacy application

The old helpdesk still serves some departments. Replacing it in one big
switch-over is risky: everything has to work on day one, and there is no
way back. The safer approach is the **strangler fig pattern**, named after
a plant that grows around a tree until it can stand on its own:

```mermaid
flowchart LR
    U[Users] --> GW[API gateway]
    GW -- "new functions" --> N[New helpdesk]
    GW -- "everything else" --> L[Old helpdesk]
    L -. "changes as events<br/>(change data capture)" .-> K{{Kafka}}
    K --> N
```

1. **Put the gateway in front.** All users reach both systems through the
   gateway, which routes by path.
2. **Move one function at a time.** For example, opening tickets first.
   The gateway routes that path to the new helpdesk; everything else still
   goes to the old one.
3. **Keep the data in step.** Where the new helpdesk needs data that still
   lives in the old system, it receives the changes as events. A tool for
   **change data capture**, such as Debezium, reads the old database's
   change log and publishes it to Kafka. An anti-corruption layer
   translates the old model into the new language.
4. **Retire the old system** when no path leads to it any more.

Each step can be released, measured, and rolled back on its own.

## Recording decisions

In three years, nobody remembers why the helpdesk uses local copies
instead of calls between modules, or why the AI gateway sits outside the
cluster. Without that knowledge, the next team either keeps a decision it
does not understand or undoes it without knowing the reasons.

An **architecture decision record** (ADR) is a short text, kept in the
repository, that records one decision: the situation, the options, the
choice, and its consequences. It takes a few minutes to write and saves
long discussions later. The decisions on the
[start page](../index.md) of this book are good candidates for the first
records.

Architecture tests ([Chapter 08](08-testing-strategy.md)) are the other
half: they keep the most important decisions true automatically.

## Where this is applied

Chapter 24 makes several of these changes to the helpdesk: it adds the
premium contract end to end, changes the schema and the partner API
safely, introduces a new event version, and extracts the Service levels
module into its own service.
