# 24 — Evolving the application

!!! abstract "In short"
    - A new business rule, such as support around the clock, travels
      through several modules. Sealed types and the compiler show every
      place that must handle it.
    - A database column is renamed in three migrations over two releases,
      so that the old and the new version can run side by side.
    - An incompatible event is published in two versions for a while, with
      the same event ID, so that consumers can move at their own pace.
    - The partner API gets a second version next to the first, and the
      first announces its end in standard headers.
    - The Service levels module moves into its own service without a
      change to its code.

## The problem: the list from Chapter 10

[Chapter 10](10-change-over-time.md) imagined the helpdesk three years
after its start, with five changes on the list. Sales want premium
contracts with support around the clock. The `priority` field of
`TicketCreated` should become an object with a level and a reason. The
partner API needs a breaking change. Java and Quarkus are due for an
upgrade. And the Service levels module should become a service of its own,
run by another team.

This chapter makes these changes to the helpdesk, one after another, while
the helpdesk keeps running.

## What this chapter changes

| Change | Modules and files | Releases |
| --- | --- | --- |
| Support around the clock | Customers, Service levels, frontend | One, behind a feature flag |
| `priority` with a reason | Tickets: domain, migrations, events | Two |
| `TicketCreated` version 2 | Tickets, Teams, Service levels | Several, at each consumer's pace |
| Partner API version 2 | Tickets: a new resource, a filter for v1 | One, then the end of v1 months later |
| Platform upgrades | All | Monthly |
| Service levels as its own service | A new Maven module, a new Helm release | Two |

## Support around the clock

Until now, every contract counted business hours. Premium contracts should
be able to count every hour of the day, every day of the year. The change
starts where the rule lives.

**Service levels.** The business calendar from
[Chapter 12](12-domain-core.md) gets its second implementation:

```java
public sealed interface BusinessCalendar permits BusinessHours, AroundTheClock {
    Duration businessTimeBetween(Instant from, Instant to);
}

public record AroundTheClock() implements BusinessCalendar {

    @Override
    public Duration businessTimeBetween(Instant from, Instant to) {
        return from.isBefore(to) ? Duration.between(from, to) : Duration.ZERO;
    }
}
```

The `ServiceLevelClock` does not change; it calls the calendar, whatever
kind it is. But the build now fails in two places, and that is the point.
The persistence mapper of the module stores calendars as JSON, and its
`switch` over `BusinessCalendar` has no case for `AroundTheClock`. The same
is true of the Kafka reader that turns the calendar in `ContractChanged`
into a value. The compiler has found every place that must decide what the
new calendar means, before any test runs.

**Customers.** The contract gets the option, and `ContractChanged` gets a
new value for its calendar field, `"kind": "around-the-clock"`. That is a
compatible change: readers that know only business hours would ignore an
unknown kind, and the Service levels module now knows it.

**Frontend.** The contract form offers the new option, and the generated
API types already contain it after `npm run generate-api`.

**The flag.** Sales want to announce the new contract on the first of next
month. Until then, the Customers module must not accept it. A configuration
property, `helpdesk.customers.around-the-clock.enabled`, is read by the
module's composition root, which hands the list of available calendars to
the use case. On the first of the month, the operations team changes the
property in the production values file, and Argo CD rolls it out. Two weeks
later, a small pull request removes the flag, because flags that stay
become riddles ([Chapter 10](10-change-over-time.md)).

The tests follow the code. The parameterized calendar test of
[Chapter 20](20-testing.md) gets a second table for the new calendar, and
the use case tests of the Customers module check that the option is
refused while the flag is off.

## Renaming a column

The ticket's priority should get a reason, such as "board meeting at 11",
and the column `priority` should become `priority_level`, next to a new
`priority_reason`. Renaming a column in one step would break the instances
of the old version that still run during the rollout
([Chapter 23](23-running-on-kubernetes.md)). The change therefore takes
three migrations over two releases.

The first release **expands** the schema and migrates the data:

```sql
-- V12__add_priority_level_and_reason.sql
alter table tickets add column priority_level text;
alter table tickets add column priority_reason text;
```

```sql
-- V13__copy_priority_to_priority_level.sql
update tickets set priority_level = priority where priority_level is null;
```

The new version of the application writes both `priority` and
`priority_level`, and reads `priority_level`. Old instances still read and
write `priority`, which stays correct. Because old instances may write
tickets after the copy has run, the new version also reads `priority` when
`priority_level` is empty. For a large table, the copy would run in
batches, in a background job, rather than in one statement; the tickets
table of the helpdesk is small enough for a migration.

The second release, once no instance of the first version runs any more,
**contracts** the schema:

```sql
-- V14__drop_priority.sql
update tickets set priority_level = priority where priority_level is null;
alter table tickets alter column priority_level set not null;
alter table tickets drop column priority;
```

The code of the second release no longer knows the old column. The
migration test of [Chapter 20](20-testing.md) runs each step against the
schema of the release before it, so a step that only works on an empty
table fails in the pipeline.

## A new version of an event

The domain now has a priority with a reason, and readers of `TicketCreated`
want it. But changing the type of the field `priority` from a string to an
object is not compatible, and three modules and two systems outside the
helpdesk read the event. The Tickets module therefore publishes **both
versions** for a while.

The event mapper of [Chapter 16](16-events-with-kafka.md) returns a list
now, and for `TicketCreated`, the list has two entries:

```java
case TicketCreated e -> {
    var eventId = UUID.randomUUID();
    yield List.of(
            entry(eventId, e.ticketId(), "TicketCreated", 1, e.createdAt(),
                    new TicketCreatedV1(e.ticketId(), e.number(), e.customerId(),
                            e.category(), e.priority().level())),
            entry(eventId, e.ticketId(), "TicketCreated", 2, e.createdAt(),
                    new TicketCreatedV2(e.ticketId(), e.number(), e.customerId(),
                            e.category(), PriorityV2.from(e.priority()))));
}
```

Both versions go to the same topic, with the same key, one right after the
other, and with the **same event ID**. (The outbox's column for the event
ID is therefore not unique; each row has its own position.) Each consumer moves to version 2 at
its own pace: its reader starts to read version 2 and to ignore version 1.
Because both versions carry the same ID, a consumer that switches in the
middle of the stream never processes an event twice. It may have processed
an event's version 1 just before the switch, and its table of processed
events skips the same event's version 2 just after.

When the last consumer has moved, the Tickets module stops publishing
version 1. Who still reads it? Inside the company, the consumer groups of
the topic answer that question, and the messaging team can show which
groups have read version 1 recently. Consumers outside the helpdesk are
listed in the registry of event schemas, with a contact for each.

A consumer that rebuilds a local copy reads old events, too, including
version 1 events from before the change. Its reader therefore keeps
understanding version 1, and converts it into version 2 as it reads, with
a reason of "unknown". This conversion is called **upcasting**, and it
lets the rest of the consumer know only the newest version.

## Version 2 of the partner API

Partners want the priority's reason, and several other changes that cannot
be made compatibly. The partner API gets a second version next to the
first ([Chapter 10](10-change-over-time.md)). The new resource class,
`PartnerTicketResourceV2` at `/partner/v2/tickets`, has its own request and
response records, and calls the same use cases. Version 1 stays exactly as
it is, and the contract check of [Chapter 20](20-testing.md) makes sure of
that.

Version 1 announces its end in every response, with standard headers. A
response filter adds them to every request under `/partner/v1/`:

```java
@ServerResponseFilter
public void announceEndOfVersion1(ContainerRequestContext request, ContainerResponseContext response) {
    if (request.getUriInfo().getPath().startsWith("/partner/v1/")) {
        var headers = response.getHeaders();
        headers.add("Deprecation", "@1890777600");                    // since 1 December 2029
        headers.add("Sunset", "Sun, 30 Jun 2030 00:00:00 GMT");       // switched off on this date
        headers.add("Link", "<https://developer.example.com/helpdesk/partner-v2>; rel=\"successor-version\"");
    }
}
```

`Deprecation` says since when the version is deprecated, `Sunset` when it
will stop working, and `Link` where its successor is documented. Partners'
developers who look at responses see them, and API tools can warn about
them automatically. Most partners still learn about it from an email,
which the partner managers send with the same dates.

The metric `helpdesk.partner.requests` from
[Chapter 21](21-observability.md), tagged with the partner and the version,
shows who still uses version 1. A month before the sunset, the partner
managers call those who do. On the sunset date, a release removes the
version 1 resource, its records, and the filter.

## Changing an MCP tool

Agents asked for a way to see why a ticket has its priority, so
`get_ticket` returns the reason now, and its description mentions it. A
description is part of the tool's contract with every model that reads it
([Chapter 10](10-change-over-time.md)). Before the change is merged, a
small set of tasks in plain language, such as "Why is ticket HD-004711 so
urgent?", runs against a real model connected to the MCP server, and
checks that the model calls the right tool with the right arguments. The
tasks live next to the evaluation set of [Chapter 20](20-testing.md), and
run in the same way.

## Keeping the platform current

**Libraries.** Renovate proposes updates of Maven and npm dependencies, the
base image, and the Helm chart's images as pull requests. Its configuration
groups the Quarkus platform's BOMs into one pull request, because they are
released and tested together. With the test suite of
[Chapter 20](20-testing.md), most updates are merged within days.

**Quarkus.** A new Quarkus version sometimes renames configuration
properties or changes APIs. The command `quarkus update`, also available as
the Maven goal `quarkus:update`, applies prepared recipes that rewrite the
project for the new version: it changes the BOM version, renames
properties, and adapts code. The rest is a normal pull request, reviewed and
tested like any other. The helpdesk follows the Quarkus LTS releases, and
updates within a month of each.

**Java.** Moving to the next LTS release of Java takes three changes: the
release in the parent `pom.xml`, the Java version in the pipeline, and the
base image. The core uses no library beyond the shared kernel, so the risk
lies in the adapters, and the adapter tests cover it.

**Models.** When the AI platform team announces that a model behind the
alias `helpdesk-triage` will be retired, it points the alias at a candidate
in the test environment first. The evaluation set of
[Chapter 20](20-testing.md) runs against it, and the switch in production
happens only when the scores are at least as good as the baseline.

## Service levels as its own service

The Service levels module has grown, and the team that runs the company's
contract management will take it over, as a service of its own. Thanks to
the borders that the build and the architecture tests kept for three years
([Chapter 11](11-project-setup.md)), the module already owns its schema,
its topic, its consumer groups, and its credentials, and it calls no other
module. Extracting it changes no line of its core or its adapters.

1. **Build it as its own application.** A new Maven module,
   `backend/service-levels-app/`, depends on the module's adapters and on
   the platform, carries the Quarkus Maven plugin, and gets the Service
   levels part of the configuration from the monolith's
   `application.properties`. The pipeline builds a second image,
   `helpdesk-service-levels`.
2. **Deploy it with no instances.** A second Helm release, using the same
   chart with its own values, creates the deployment with zero replicas,
   and the secret with the module's own database and Kafka credentials.
3. **Start it next to the monolith.** The new service is scaled up. For a
   short while, both the monolith and the new service run the module. That
   is safe: both use the same consumer group, so Kafka divides the
   partitions of `helpdesk.tickets` between all instances, and each event
   is still processed once; the outbox relays share the advisory lock of
   the same schema; and two deadline checks that touch the same clock are
   kept apart by optimistic locking. The gateway's route for
   `/api/service-levels` moves to the new service in the same step.
4. **Remove the module from the monolith.** The monolith's `app` module no
   longer depends on the Service levels adapters, and its configuration
   loses that section. With this release, the new service processes every
   partition alone.

Because the new service uses the same consumer group, it continues exactly
where the monolith stopped, without reading any event twice and without
missing one. Because it uses the same schema and credentials, no data
moves. A structural change that would be a project in a tangled
application takes two releases and a few hours of watching dashboards.

## Recording the decision

Each of these changes involved decisions that the next team will want to
understand. The helpdesk records them as architecture decision records in
`code/adr/`, one short Markdown file per decision, numbered:

```markdown
# 12. Extract the Service levels module into its own service

Status: accepted

## Context

The contract management team will own service levels from next quarter.
The module communicates only through Kafka and owns its schema, topic,
and credentials.

## Decision

Build the module as its own Quarkus application, deploy it next to the
monolith with the same consumer group, then remove it from the monolith.

## Consequences

Two images and two Helm releases instead of one. The contract management
team releases service levels on its own schedule. Changes to the shared
kernel now need the agreement of both teams.
```

The last sentence matters. After the extraction, the shared kernel of
[Chapter 11](11-project-setup.md) is shared between two teams, and every
change to it needs both. That is a good reason to keep it as small as it
is.

## The theory behind this chapter

Every change in this chapter follows [Chapter 10](10-change-over-time.md):
expand and contract, compatible changes and new versions for APIs and
events, small and regular platform updates, moving module borders step by
step, and recording decisions. The borders that make the last change cheap
come from [Chapter 04](04-architecture.md).
