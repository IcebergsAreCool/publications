# 21 — Observability with Grafana

!!! abstract "In short"
    - The application reports logs, metrics, and traces with OpenTelemetry
      to Grafana Alloy in its namespace. Alloy forwards them to the central
      Grafana stack, and the logs also to the company's log monitoring.
    - Logs are structured JSON with fixed fields, including an error code
      for every known problem. They never contain personal data or secrets.
    - Business metrics, such as tickets waiting for a team, are added on
      purpose. Technical metrics come with the framework.
    - Traces follow a request from the browser through the gateway, the
      backend, the database, and Kafka into the other modules.
    - Dashboards, alerts, and log-monitoring rules are kept as code, and each
      alert and rule links to a runbook.

## The problem: Monday morning, again

[Chapter 09](09-running-in-the-cloud.md) began with support agents
complaining on a Monday morning that the helpdesk was slow. The good
version of that story had the monitoring notice first, an incident opened
automatically, and a trace that pointed to a slow query in the Teams
module. This chapter builds what that story needs: the data the
application reports, the dashboards and alerts that watch it, and the
rules that open incidents.

## What this chapter builds

| Path | What it holds |
| --- | --- |
| `backend/app/pom.xml`, `application.properties` | The observability extensions and their configuration |
| `backend/platform/.../platform/observability/` | Error codes, the module field in logs, and helpers for metrics |
| `backend/*/adapters/.../adapters/config/` | The measured use cases, as decorators |
| `frontend/src/telemetry.ts`, `frontend/src/main.tsx` | Tracing in the browser with the Grafana Faro Web SDK, loaded after the app |
| `deploy/terraform/grafana/` | Dashboards and alert rules |
| `deploy/terraform/log-monitoring/` | The rules that open incidents |
| `deploy/runbooks/` | One runbook for each alert and each rule |

## Where the data goes

```mermaid
flowchart LR
    B[Browser<br/>with Faro] --> GW[API gateway]
    GW --> APP[Helpdesk<br/>instances]
    B -. traces .-> AL
    APP -- "OTLP: logs,<br/>metrics, traces" --> AL[Grafana Alloy<br/>in the namespace]
    AL --> MI[(Mimir:<br/>metrics)]
    AL --> LO[(Loki:<br/>logs)]
    AL --> TE[(Tempo:<br/>traces)]
    AL -- logs --> LM[Log monitoring]
    LM -- incidents --> IT[IT ticket system]
    GW -. traces .-> TE
    MI --> GR[Grafana:<br/>dashboards, alerts]
    LO --> GR
    TE --> GR
```

The application sends everything to one place, Grafana Alloy, using the
OpenTelemetry protocol (OTLP). It does not know Mimir, Loki, Tempo, or the
log monitoring. Alloy forwards each kind of data to the right service
outside the cluster ([Chapter 23](23-running-on-kubernetes.md) shows its
configuration). Changing the backend of the monitoring therefore changes
Alloy's configuration, not the application.

## The extensions

Four extensions cover the backend:

| Extension | What it adds |
| --- | --- |
| `quarkus-micrometer-opentelemetry` | OpenTelemetry tracing, metrics, and logs, with the Micrometer API for the application's own metrics |
| `quarkus-logging-json` | Logs as JSON on the console |
| `quarkus-smallrye-health` | The health checks for Kubernetes |
| `quarkus-observability-devservices-lgtm` | A local Grafana stack during development and tests |

With the first extension present, tracing, metrics, and log export are on
by default. The configuration names the receiver and describes the
application:

```properties
quarkus.application.name=helpdesk
%prod.quarkus.otel.exporter.otlp.endpoint=${OTEL_EXPORTER_ENDPOINT:http://localhost:4317}
quarkus.otel.resource.attributes=service.namespace=helpdesk,deployment.environment.name=${ENVIRONMENT:local}

quarkus.datasource.metrics.enabled=true
quarkus.datasource.tickets.jdbc.telemetry=true
quarkus.datasource.customers.jdbc.telemetry=true
quarkus.datasource.teams.jdbc.telemetry=true
quarkus.datasource.service-levels.jdbc.telemetry=true

quarkus.log.console.json.enabled=true
%dev.quarkus.log.console.json.enabled=false
%test.quarkus.log.console.json.enabled=false
```

The endpoint is set only for the production profile, because in
development the Grafana Dev Service points the application to itself. The
JDBC setting adds a span for every SQL statement, which is what finds the
slow query on Monday morning, and the metrics setting reports each
datasource's connection pool. The logs go to Alloy through OTLP, and are
also written to the console as JSON, where `kubectl logs` finds them if the
export itself fails. During development, the console stays readable text.
The tests switch the export off, so that they need no Grafana.

The application's version, which the build sets
([Chapter 22](22-build-and-ship.md)), becomes the attribute
`service.version` of every log entry, metric, and trace.

## Logs

### Fixed fields

Every log entry has the same fields, so that the log monitoring and Loki
can search and count them reliably ([Chapter 09](09-running-in-the-cloud.md)):

| Field | Content | Source |
| --- | --- | --- |
| `timestamp` | When it happened, in UTC | Quarkus |
| `level` | `INFO`, `WARN`, `ERROR` | Quarkus |
| `service.name` | `helpdesk` | Configuration |
| `module` | `tickets`, `customers`, `teams`, `service-levels` | Set per request, event, or job |
| `errorCode` | A code from the table below, for known problems | Set where the problem is detected |
| `traceId`, `spanId` | The trace this entry belongs to | OpenTelemetry |
| `message` | Free text for people | The code that logs |

The trace ID is added by Quarkus automatically. The module is set in the
log context by the platform module. Every resource, MCP tool class, Kafka
consumer, and job carries an annotation such as `@InModule("tickets")`,
and an interceptor puts its value into the log context while the method
runs, and restores the previous value afterwards. The same interceptor
notices when a consumer gives up on an event: it counts the dead letter in
`helpdesk.events.dead-letters`, and logs it with its error code.

### Error codes

Every known problem has a code. The code is what rules and runbooks refer
to, so the message text can be improved without breaking anything:

| Code | Problem | What happens |
| --- | --- | --- |
| `HD-KAFKA-001` | The outbox relay cannot publish to Kafka | The log monitoring opens an incident |
| `HD-KAFKA-002` | An event was moved to a dead-letter topic | A Grafana alert calls the team |
| `HD-DB-001` | A module cannot reach its database | The log monitoring opens an incident |
| `HD-STORE-001` | The object storage cannot be reached | The log monitoring opens an incident |
| `HD-AI-001` | A model call failed or timed out | Counted; an alert only if many fail |
| `HD-AUTH-001` | A token was rejected for its signature or audience | Security operations' rule looks for patterns |

The codes are constants of the class `ErrorCodes` in the platform module,
which also puts the code into the log context for exactly one entry:

```java
public static void error(Logger log, String code, Throwable cause, String format, Object... parameters) {
    MDC.put("errorCode", code);
    try {
        log.errorf(cause, format, parameters);
    } finally {
        MDC.remove("errorCode");
    }
}
```

The code that detects a problem names it, as the outbox relay does when
Kafka cannot be reached:

```java
} catch (RuntimeException e) {
    ErrorCodes.error(LOG, ErrorCodes.KAFKA_UNAVAILABLE, e,
            "The outbox relay could not publish %d events", batch.size());
    throw e;
}
```

### What never goes into a log

Logs are read by other departments and kept for a long time. The helpdesk
therefore never logs ticket text, comments, names, email addresses, tokens,
passwords, or model prompts and answers. It logs IDs instead: the ticket
number, the user's ID, the event ID. A developer who needs the content
looks it up in the application, with the application's permission checks.
Reviews watch for log statements that print whole objects, because a
record's `toString` prints every field.

## Metrics

### What comes for free

Quarkus reports technical metrics without any code: request rates, error
rates, and durations per endpoint; database connection pools; Kafka
consumers and their lag; JVM memory and garbage collection. They answer
"is the application healthy?".

### Business metrics

The more useful question is "is the helpdesk doing its job?". An
application can be fast and healthy while no ticket gets a team. Business
metrics answer that question, and they are added on purpose:

| Metric | Kind | Tags | Answers |
| --- | --- | --- | --- |
| `helpdesk.tickets.created` | Counter | channel, outcome | Are tickets arriving, and through which way in? |
| `helpdesk.tickets.unassigned.oldest.age` | Gauge, seconds | none | Does any ticket wait for a team? |
| `helpdesk.deadlines` | Counter | kind (at risk, missed) | Are deadlines missed? |
| `helpdesk.outbox.pending` | Gauge | module | Is the relay keeping up? |
| `helpdesk.events.dead-letters` | Counter | module | Are events failing? |
| `helpdesk.ai.suggestions.reviewed` | Counter | field, result | Do the suggestions help agents? |
| `helpdesk.ai.failures` | Counter | feature | Does the model answer? |
| `helpdesk.partner.requests` | Counter | partner, API version | Who still uses an old API version? |

The core does not measure anything; it knows no Micrometer. The adapters
measure, and for use cases, a **decorator** in the composition root does
it. It implements the same port, passes each call on, and counts the
outcome:

```java
final class MeasuredCreateTicket implements CreateTicket {

    private final CreateTicket next;
    private final MeterRegistry registry;

    MeasuredCreateTicket(CreateTicket next, MeterRegistry registry) {
        this.next = next;
        this.registry = registry;
    }

    @Override
    public CreateTicketOutcome create(CreateTicketCommand command, Actor actor) {
        var outcome = next.create(command, actor);
        var result = switch (outcome) {
            case Created _ -> "created";
            case Rejected _ -> "rejected";
        };
        registry.counter("helpdesk.tickets.created",
                "channel", actor.channel().name().toLowerCase(Locale.ROOT), "outcome", result).increment();
        return outcome;
    }
}
```

The producer from [Chapter 13](13-use-cases-and-ports.md) wraps the use
case in it: `return new MeasuredCreateTicket(new CreateTicketService(...),
registry);`. Every caller, from REST to MCP, is measured in the same way,
and the use case itself stays untouched.

### Tags with care

Each combination of tag values creates a separate time series in Mimir.
Tags therefore only take values from small, fixed sets: channels, outcomes,
modules, the few dozen partners. A ticket number, a user ID, or a customer
ID as a tag would create millions of series, and the observability team
would rightly complain. Questions about single tickets are answered by
traces and logs, not by metrics.

In Mimir, metric names appear with underscores and unit suffixes, such as
`helpdesk_tickets_unassigned_oldest_age_seconds`. A suffix appears only if
the metric has a unit, so the gauge is registered with the base unit
`seconds`. Durations that Quarkus measures arrive in milliseconds, such as
`http_server_requests_milliseconds_count`. The resource attributes become
labels, so every query selects `service_name="helpdesk"`: other
applications report the same technical metrics to the same Mimir.
Dashboards and alerts use those names.

## Traces

Quarkus creates spans for incoming REST and MCP requests, SQL statements,
Kafka records sent and received, outgoing HTTP calls, and model calls
through LangChain4j. The trace context travels in the `traceparent` header
of HTTP requests and Kafka records, so one trace can follow a ticket
through several modules. The outbox relay restores the context of the
original request before it publishes ([Chapter 16](16-events-with-kafka.md)),
so the Service levels module's reaction to a resolved ticket appears in
the trace of the agent's click, even though it ran a moment later.

The trace starts in the browser. The React app uses the Grafana Faro Web
SDK, which records page loads and the app's requests, and adds the
`traceparent` header to every call to the API:

```ts
export function startTelemetry() {
  initializeFaro({
    url: "/faro/collect",
    app: { name: "helpdesk-web", version: import.meta.env.VITE_APP_VERSION },
    instrumentations: [...getWebInstrumentations(), new TracingInstrumentation()],
  });
}
```

The SDK and its tracing are about as large as the rest of the app. The
app's entry point therefore loads them only after the app has started, and
only in the production build, where there is an Alloy to send to:

```ts
if (import.meta.env.PROD) {
  void import("./telemetry").then(({ startTelemetry }) => startTelemetry());
}
```

Vite puts a dynamic import into a file of its own, so the first page never
waits for the telemetry. The gateway routes `/faro/collect` to Alloy, whose
Faro receiver accepts the browser's data
([Chapter 23](23-running-on-kubernetes.md) shows the route). The API
gateway reports its own spans for the same traces directly to Tempo. A
slow click can therefore be followed from the browser to the database and
back, with the time each step took.

## Health checks

SmallRye Health provides the three checks that Kubernetes asks for
([Chapter 09](09-running-in-the-cloud.md)), at `/q/health/live`,
`/q/health/ready`, and `/q/health/started`. Quarkus adds readiness checks
for the datasources and the Kafka channels on its own: an instance that
cannot reach its database stops receiving traffic, but is not restarted.
The liveness check depends on nothing outside the process. Restarting
every instance because the database is down would only add a second
problem to the first.

## Dashboards and alerts as code

The dashboards and alerts live in `deploy/terraform/grafana/`, and the
observability team's pipeline applies them to the central Grafana
([Chapter 09](09-running-in-the-cloud.md)). A dashboard is a JSON file,
designed in Grafana and exported. An alert is a rule:

```hcl
resource "grafana_folder" "helpdesk" {
  title = "Helpdesk"
}

resource "grafana_dashboard" "overview" {
  folder      = grafana_folder.helpdesk.uid
  config_json = file("${path.module}/dashboards/helpdesk-overview.json")
}

resource "grafana_rule_group" "helpdesk" {
  name             = "helpdesk"
  folder_uid       = grafana_folder.helpdesk.uid
  interval_seconds = 60

  rule {
    name      = "Tickets wait for a team"
    condition = "B"
    for       = "5m"
    labels    = { severity = "page", team = "helpdesk" }
    annotations = {
      summary     = "A new ticket has waited more than 10 minutes for a team."
      runbook_url = "${var.runbook_base_url}/tickets-wait-for-team"
    }

    data {
      ref_id         = "A"
      datasource_uid = var.mimir_datasource_uid
      relative_time_range {
        from = 600
        to   = 0
      }
      model = jsonencode({ expr = "max(helpdesk_tickets_unassigned_oldest_age_seconds{service_name=\"helpdesk\"})" })
    }

    data {
      ref_id         = "B"
      datasource_uid = "__expr__"
      relative_time_range {
        from = 0
        to   = 0
      }
      model = jsonencode({
        type       = "threshold"
        expression = "A"
        conditions = [{ evaluator = { type = "gt", params = [600] } }]
      })
    }
  }
}
```

Following [Chapter 09](09-running-in-the-cloud.md), the alerts watch
symptoms that users feel, and there are few of them:

| Alert | Fires when | Runbook |
| --- | --- | --- |
| Ticket updates fail | More than 1 percent of requests to `/api/tickets` fail for five minutes | `ticket-updates-fail` |
| Tickets wait for a team | The oldest unassigned ticket is older than ten minutes | `tickets-wait-for-team` |
| Outbox falls behind | More than 1,000 events wait in any module's outbox | `outbox-behind` |
| Events fail | An event reached a dead-letter topic | `dead-letters` |
| Suggestions fail | More than half of the triage calls failed in the last hour | `suggestions-fail` |

Every alert has a runbook in `deploy/runbooks/`, a short Markdown page:
what the alert means, which dashboard and which query to look at first, the
usual causes, and what to do about each. So does every rule of the log
monitoring below, which adds the runbooks `kafka-unreachable`,
`database-unreachable`, and `storage-unreachable`. The runbooks are
published to the company's internal documentation site, whose address the
variable `runbook_base_url` holds.

## Log monitoring and incidents

The company's log monitoring receives the logs from Alloy, and applies
rules to them. The helpdesk supplies its rules in the format the
operations team defines, in `deploy/terraform/log-monitoring/log-rules.yaml`:

```yaml
rules:
  - id: helpdesk-kafka-unreachable
    match:
      service.name: helpdesk
      errorCode: HD-KAFKA-001
    threshold:
      count: 5
      window: 5m
    incident:
      severity: 2
      assignmentGroup: helpdesk-application-team
      summary: The helpdesk cannot publish events to Kafka
      runbook: https://runbooks.example.com/helpdesk/kafka-unreachable

  - id: helpdesk-database-unreachable
    match:
      service.name: helpdesk
      errorCode: HD-DB-001
    threshold:
      count: 3
      window: 2m
    incident:
      severity: 1
      assignmentGroup: helpdesk-application-team
      summary: A helpdesk module cannot reach its database
      runbook: https://runbooks.example.com/helpdesk/database-unreachable
```

A third rule opens an incident when the object storage cannot be reached
(`HD-STORE-001`). The log monitoring offers no Terraform provider, only a
REST API. The
`terraform_data` resource from [Chapter 09](09-running-in-the-cloud.md)
runs the upload script whenever this file changes, and the script replaces
all of the helpdesk's rules at once, so that running it twice changes
nothing. When a rule matches, the log monitoring opens an incident in the
IT ticket system, assigned to the application team, with the runbook
linked.

Rules and alerts complement each other. Grafana alerts watch what users
feel, and call the on-call developer. Log rules watch for known technical
failures, and create a record in the IT ticket system that the operations
departments see too. A database outage, for example, appears in both: the
alert says that ticket updates fail, and the incident says why.

## Locally

The LGTM Dev Service starts a container with Grafana, Mimir, Loki, Tempo,
and an OpenTelemetry collector, and points the application to it. The Dev
UI links to the local Grafana. A developer can watch the traces of their
own requests while they work, and design a new dashboard locally before
exporting it into the repository.

## Monday morning, solved

Here is how the pieces work together on the Monday from
[Chapter 09](09-running-in-the-cloud.md).

At 8:02, the alert "Tickets wait for a team" fires and calls the on-call
developer. The overview dashboard shows that tickets are created as usual,
but the consumer lag of the Teams module rises. The developer opens one of
the waiting tickets' traces in Tempo: the `TicketCreated` event reached the
Teams module after 40 milliseconds, but its processing took 4.8 seconds, and
4.7 of them were spent in one SQL statement that reads the workload of a
team's agents.

Filtering the logs by the trace ID shows no error, only a warning that the
connection pool of the Teams datasource was exhausted. The query plan in a
copy of the database shows the cause: a migration released on Friday had
replaced an index, and the new one does not fit this query. A new migration
restores the index, and the release goes out at 9:10. The consumer lag
drops to zero within minutes, and the alert resolves itself.

Nobody had to guess. The alert came from a symptom the users felt, the
trace pointed to the statement, and the runbook said where to look first.

## The theory behind this chapter

Logs, metrics, traces, alerts on symptoms, runbooks, and the log
monitoring with incidents come from [Chapter 09](09-running-in-the-cloud.md),
together with keeping dashboards, alerts, and rules as code.
