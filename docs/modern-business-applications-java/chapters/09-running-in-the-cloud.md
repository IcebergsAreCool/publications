# 09 — Running in the cloud

!!! abstract "In short"
    - In a large enterprise, the application team runs its application;
      other departments provide the cluster, the gateways, the database,
      Kafka, Keycloak, and monitoring. The application connects to them and
      supplies its part of their configuration as code.
    - The application's cluster holds only stateless parts. Every instance
      can be stopped, restarted, or replaced at any time.
    - The application tells the world how it is doing through health
      checks, logs, metrics, and traces. Known problems in the logs open
      incidents in the IT ticket system automatically.
    - Everything the application needs from the infrastructure is described
      as code, reviewed, and applied by a pipeline, never set up by hand.
    - Gateways in front of the application handle what every application
      needs: TLS, routing, rate limits, token checks, and access to AI
      models.

## The problem: Monday morning, 8:15

On Monday morning, support agents complain that the helpdesk is slow.
Customers say their new tickets do not show up. Who notices first, and how
quickly can someone find the cause?

In a well-run application, the answer is that the monitoring noticed at
8:02, an incident was opened in the IT ticket system at 8:03, and the
on-call developer saw in a trace that the Teams module was waiting for a
slow database query. Without good operations, the answer is: the first
support agent who calls someone.

This chapter covers what it takes for a business application to run
reliably in a cloud environment, and how the application team works with
the departments around it.

## The enterprise setting

The [start page](../index.md#infrastructure-around-the-application) lists
the services that surround the helpdesk, and who typically provides them.
At the center is a **Kubernetes platform team**, which runs the cluster and
gives the application a *namespace*, its own area of the cluster, for each
environment. Around it, other departments provide the API gateway, the
storage for static content, Keycloak, PostgreSQL, Kafka, file storage, the
AI gateway, the Grafana stack, the log monitoring, and the IT ticket
system. The application team builds and runs the application itself, and
supplies what those departments need from it.

This split is not a technical choice; it is how large organizations work.
Each department has specialists, operating rules, and support hours for its
service, and many applications share it. The architecture of this book is
built for that reality.

### Working with the departments

Requests to other departments take time, and misunderstandings take
longer. Three habits make the cooperation smooth.

The first is to **know what to ask for, and to ask early**. A new database
schema or a Keycloak client may take days or weeks, so list the needs of
each environment at the start of a project.

The second is to **supply your part as code**. Everything the application
needs from a shared service is described in files in the application's
repository:

| Service | What the application supplies as code |
| --- | --- |
| Kubernetes | Helm chart and values per environment |
| API gateway | Routes, rate limits, host names |
| Keycloak | Clients, roles, groups, and permissions |
| PostgreSQL | Schema migrations with Flyway |
| Kafka | Topics, access rights, event schemas |
| Grafana | Dashboards and alerts |
| Log monitoring | Log format and the rules that open incidents |

These files are reviewed like code, versioned, and handed to the providing
department in the same way every time, often automatically through a
pipeline that the department offers. The section
[Infrastructure as code](#infrastructure-as-code) below shows how.

The third habit is to **agree on the service**. For each shared service,
know the agreed availability, the maintenance windows, the contact for
problems, and what happens in an emergency. The application's own promises
to its users cannot be better than those of the services it depends on.

## The application in the cluster

The cluster runs only the application's stateless parts: its instances and
the collector for monitoring data. Everything that keeps data lives outside
the cluster ([Chapter 05](05-data-and-consistency.md)). That makes the
application's part easy to operate, because any instance can be replaced at
any time.

A few properties make an application a good citizen of a Kubernetes
cluster:

| Property | What it means for the helpdesk |
| --- | --- |
| Configuration from the environment | Addresses, feature switches, and limits come from configuration per environment, not from code. The same image runs in every environment. |
| Secrets from a secret store | Passwords and client secrets are read at runtime from the company's secret store, never from the image or the repository. |
| Several instances | At least two instances run at any time, so a restart or an update does not interrupt users. |
| Health checks | The application tells Kubernetes whether it is alive and whether it is ready to receive requests. |
| Graceful shutdown | When stopped, an instance finishes current requests and Kafka events before it ends. |
| Resource limits | CPU and memory are requested and limited, so one application cannot starve others. |

### Health checks

Kubernetes regularly asks each instance how it is doing, through three
kinds of **health checks**. The *liveness* check asks whether the process is
working at all; if not, Kubernetes restarts it. The *readiness* check asks
whether the instance can handle requests right now; if not, the gateway
stops sending it traffic, but the instance is not restarted. And the
*startup* check asks whether the instance has finished starting; until it
has, the other two checks wait.

Readiness may depend on what the instance needs for its work, such as the
database. Liveness must not. If the database is down, restarting every
instance only makes things worse.

## Observability

**Observability** means being able to tell what a running system is doing,
and why, from what it reports. It rests on three kinds of data:

| Signal | Answers | In the helpdesk |
| --- | --- | --- |
| Logs | What happened, in detail? | "Ticket HD-004711 could not be assigned: no team with skill 'SAP'" |
| Metrics | How much, how fast, how often? | Tickets created per minute, deadlines at risk, response times of the API |
| Traces | Where did the time go in one request? | A ticket update through gateway, backend, database, and Kafka |

**OpenTelemetry** is the open standard for collecting all three in the same
way. The application reports to a collector inside the cluster, Grafana
Alloy, which forwards the data to the central Grafana stack outside it.

### Logs

Logs are written as **structured JSON**, with fixed fields that every entry
has: the time, the level, the module, an error code for known problems,
and the trace ID. Free text goes into a message field. Structured logs can
be searched and counted reliably; free-text logs can only be read.

Logs never contain personal data, tokens, or secrets. Other departments
read them, they are kept for a long time, and they are copied to several
systems.

### Metrics

Technical metrics, such as request rates, error rates, and memory use, come
almost for free from the framework. **Business metrics** are worth adding
on purpose: tickets created per hour, tickets waiting for assignment,
deadlines at risk, and the share of AI suggestions that agents accept. They
show problems that technical metrics miss. An application can be fast and
healthy while no ticket gets assigned.

### Traces

A **trace** follows one request on its way through the system. Each step,
such as the gateway, the REST resource, the database query, and the Kafka
publish, records how long it took. The trace ID travels with the request,
in HTTP headers and in Kafka events, so a trace can follow a ticket from the
browser all the way to the Service levels module. On Monday morning, it is
the trace that shows the slow query.

### Alerts

Alerts call a person, so they must be worth it. Alert on **symptoms that
users feel**, such as "more than 1 percent of ticket updates fail" or
"tickets wait more than 10 minutes for a team", rather than on every
technical cause. Each alert links to a short **runbook** that explains what
the alert means, how to check it, and what to do.

### Log monitoring and incidents

Next to Grafana, the company runs a central **log monitoring** that watches
the logs of all applications. Rules supplied by the application team look
for known problems, for example a module that cannot reach Kafka, or many
failed logins. When a rule matches, the log monitoring opens an
**incident** in the company's **IT ticket system**, assigns it to the
application team, and links it to the runbook.

Do not confuse the two ticket systems. The helpdesk serves the company's
customers; the IT ticket system is where the IT departments track incidents
in their own systems, the helpdesk included.

## Gateways in front

### The API gateway

All traffic from outside reaches the application through the company's
**API gateway**, which the network team runs outside the cluster. It
handles what every application needs, in one place. It ends the encrypted
TLS connection and presents the company's certificates. It routes requests
by their path, sending the React app to the static content, and API and
MCP requests to the application. It rejects requests without a valid token
before they ever reach the cluster. And it applies rate limits, with
separate limits for people, partner systems, and AI agents.

The gateway does not make business decisions. It rejects early what is
clearly wrong, and leaves everything else to the application
([Chapter 07](07-security-and-identity.md)).

### Static content

The React app consists of files that are the same for every user: HTML,
JavaScript, CSS, and images. They do not need the backend. The build
uploads them to a storage bucket, and the gateway serves them under the
same address as the API. Their file names contain a hash of their content,
so browsers can keep them for a long time and still load a new version
immediately after a release. Where users are far away, a CDN in front of the
gateway keeps copies close to them.

### The AI gateway

The application never calls a model provider directly. It calls the
company's **AI gateway**, which holds the provider keys, routes each request
to the right model, limits the tokens each application may use, switches to
a second model when the first one fails, and records usage and cost. Each
model call is traced like any other call, with its model, tokens, duration,
and cost.

## Environments

The helpdesk runs in several environments, for example development, test,
and production. Each has its own namespace, its own schemas and topics, its
own Keycloak clients, and its own configuration. The same container image
moves from one environment to the next; only the configuration differs.

Deployments follow **GitOps**. The desired state of each environment is
described in a Git repository, and Argo CD, run by the platform team,
applies every change to the cluster. A release is a commit, and a rollback
is another commit. GitOps is one form of infrastructure as code, which the
next section describes.

## Infrastructure as code

A new test environment is needed for a large customer project. In many
companies, that means a week of tickets to other departments, a wiki page
with forty manual steps, and an environment that differs from production in
ways nobody notices until something breaks. Two years later, nobody knows
why a certain Kafka topic has twelve partitions, or who created the
Keycloak client that a partner still uses.

**Infrastructure as code** (IaC) means describing infrastructure in files
that a tool reads and applies, instead of setting it up by hand. The files
live in Git, are reviewed like code, and produce the same result every time
they are applied.

### Principles

| Principle | What it means |
| --- | --- |
| Declarative | The files describe the desired state, such as "a topic `helpdesk.tickets` with 12 partitions". The tool works out what to change to get there. |
| Versioned and reviewed | Every change is a commit with a review. The history shows who changed what, when, and why. |
| Repeatable | Applying the same files twice changes nothing the second time. Applying them to a new environment creates the same setup. |
| One source, values per environment | All environments use the same files. Only a small set of values differs, such as sizes, host names, and the number of instances. |
| Plan before apply | The tool first shows what it would change. A person, or a rule, approves the plan before it is applied. |
| No manual changes | Changes made by hand are overwritten or reported as *drift*: a difference between the files and reality. |
| No secrets in the files | The files refer to entries in the secret store; the secrets themselves never enter Git. |

### Tools for each layer

No single tool covers everything, so the helpdesk uses the tools that the
platform departments support:

| Layer | Tool | Applied by |
| --- | --- | --- |
| The application in Kubernetes: deployments, services, configuration | Helm chart with values per environment | Argo CD, continuously (GitOps) |
| The application's share of the shared services: Keycloak clients and roles, Kafka topics and access rights, buckets, Grafana dashboards and alerts, gateway routes | Terraform or OpenTofu, with the providers of each service | The pipeline of the providing department, after review |
| The database schema | Flyway migrations | The application itself, at startup |
| Event schemas | Schema files | The pipeline, which registers them in the schema registry |

Terraform describes the resources of many systems in one language, through
*providers*: plugins for Keycloak, Kafka, Grafana, S3-compatible storage,
and many others. OpenTofu is an open-source fork of Terraform with the same
language. Here is a short example from the helpdesk:

```hcl
resource "kafka_topic" "tickets" {
  name               = "helpdesk.tickets"
  partitions         = 12
  replication_factor = 3
  config = {
    "retention.ms" = "1209600000" # 14 days
  }
}

resource "keycloak_role" "support_agent" {
  realm_id    = var.realm_id
  client_id   = keycloak_openid_client.helpdesk.id
  name        = "support-agent"
  description = "Reads, comments on, and resolves tickets"
}
```

The topic and the role are now part of the application's repository. The
reason for each is in the commit that created it, and a new environment
gets the same ones automatically.

### When there is no provider: scripts

Not every service has a Terraform provider. The company's log monitoring
may only offer a REST API for its rules. The IT ticket system may need a
call to set up the team that receives the helpdesk's incidents. And an
in-house system may only be configurable through a command-line tool. For
such custom integrations, Terraform can run a script as part of its run.

The usual way to do this is a `terraform_data` resource with a
`local-exec` *provisioner*: a command that Terraform runs on the machine it
runs on, typically the pipeline. The following example uploads the
helpdesk's log-monitoring rules whenever the rules file changes:

```hcl
resource "terraform_data" "log_monitoring_rules" {
  # Run again whenever the content of the rules file changes
  triggers_replace = [filesha256("${path.module}/log-rules.yaml")]

  provisioner "local-exec" {
    command = "./scripts/upload-log-rules.sh ${path.module}/log-rules.yaml"
    environment = {
      LOG_MONITORING_URL = var.log_monitoring_url
    }
  }
}
```

The rules stay in the repository, are reviewed like any other change, and
reach every environment through the same pipeline. To *read* data from a
custom system instead, such as the ID of a team in the IT ticket system,
the `external` data source runs a script that returns JSON, which other
resources can then use.

Scripts are a useful escape hatch, but Terraform knows much less about what
they do than about a real resource:

| Limit | Consequence | What to do |
| --- | --- | --- |
| Terraform does not know the state the script created | No drift detection, and the plan only says "the script will run" | Let the script replace the whole configuration each time, rather than change parts of it |
| The script may run more than once | A script that adds a rule on every run creates duplicates | Make the script idempotent: running it twice gives the same result as once |
| Nothing is removed automatically | Deleting the resource does not undo what the script did | Add a second provisioner with `when = destroy` that removes it |
| The script runs on the pipeline's machine | It needs its tools, network access, and credentials there | Keep scripts small, take credentials from the pipeline's secret store through environment variables, never from the files |
| Errors are only as good as the script | A script that ignores a failed call reports success | Stop on the first error and return a non-zero exit code |

When a custom integration is used by many applications, a script is no
longer the right tool. The department that owns the service can offer a
proper Terraform provider, or a generic provider for REST APIs can manage
its resources with real state, plans, and drift detection. Scripts are
best kept for the one integration that only the helpdesk needs.

### Who owns which files

In a large enterprise, infrastructure as code follows the same split as the
services themselves ([the enterprise setting](#the-enterprise-setting)).
The providing department owns the platform. The Kafka team, for example,
writes and runs the code for the Kafka cluster itself. It often offers
reusable *modules*, such as "a topic with the company's standard settings",
along with rules that every request must follow, such as a maximum
retention time.

The application team owns its share. It describes its topics, roles,
dashboards, and routes in its own repository, using the department's
modules. A pipeline connects the two sides. A change to the application's
share is reviewed by the application team, checked automatically against
the department's rules, and then applied by the department's pipeline, or
sent to the department as a pull request.

This replaces most service requests to other departments with reviewed
code. It is faster for the application team, and safer for the department,
because every change is checked in the same way.

### Testing infrastructure code

Infrastructure code can be wrong like any other code, so the pipeline
checks it on every change. Format and lint checks catch syntax errors and
common mistakes. A plan against each environment shows exactly what would
change, and is attached to the review. Policy checks, run with tools such
as OPA or Conftest, test the plan against the company's rules, such as "no
topic without a retention time" or "no public bucket".

The Helm chart gets its own test: every build installs it in a local
cluster started with kind, so a broken chart fails before it reaches a
shared environment. And on a schedule, drift checks compare the files with
reality, and report any change that someone made by hand.

## Where this is applied

[Chapter 21](21-observability.md) adds structured logs, metrics, traces, dashboards, alerts, and
log-monitoring rules. [Chapter 22](22-build-and-ship.md) builds the container image and the
pipeline, including the checks for infrastructure code. [Chapter 23](23-running-on-kubernetes.md) deploys
the helpdesk into its namespace with Helm and Argo CD, and describes its
share of the shared services with Terraform.
