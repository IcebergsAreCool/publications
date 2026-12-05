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
    - Gateways in front of the application handle what every application
      needs: TLS, routing, rate limits, token checks, and access to AI
      models.

## The problem: Monday morning, 8:15

On Monday morning, support agents complain that the helpdesk is slow.
Customers say their new tickets do not show up. Who notices first, and how
quickly can someone find the cause?

In a well-run application, the answer is: the monitoring noticed at 8:02,
an incident was opened in the IT ticket system at 8:03, and the on-call
developer saw in a trace that the Teams module waits for a slow database
query. Without good operations, the answer is: the first support agent
who calls someone.

This chapter covers what it takes for a business application to run
reliably in a cloud environment, and how the application team works with
the departments around it.

## The enterprise setting

The [start page](../index.md#infrastructure-around-the-application) lists
the services that surround the helpdesk and who typically provides them.
In short:

- A **Kubernetes platform team** runs the cluster and gives the application
  a *namespace*, its own area in the cluster, per environment.
- Other departments provide the **API gateway**, the **static content**
  storage, **Keycloak**, **PostgreSQL**, **Kafka**, **file storage**, the
  **AI gateway**, the **Grafana** stack, the **log monitoring**, and the
  **IT ticket system**.
- The application team builds and runs the application, and supplies what
  those departments need from it.

This split is not a technical choice; it is how large organizations work.
Each department has specialists, operating rules, and support hours for
its service, and many applications share it. The architecture of this book
is built for it.

### Working with the departments

Requests to other departments take time, and misunderstandings take
longer. Three habits make the cooperation smooth.

**Know what to ask for, and ask early.** A new database schema or a
Keycloak client may take days or weeks. List the needs of each environment
at the start of a project.

**Supply your part as code.** Everything the application needs from a
shared service is described in files in the application's repository:

| Service | What the application supplies as code |
| --- | --- |
| Kubernetes | Helm chart and values per environment |
| API gateway | Routes, rate limits, host names |
| Keycloak | Clients, roles, groups, and permissions |
| PostgreSQL | Schema migrations with Flyway |
| Kafka | Topics, access rights, event schemas |
| Grafana | Dashboards and alerts |
| Log monitoring | Log format and the rules that open incidents |

Changes are reviewed like code, versioned, and handed to the providing
department in the same way every time, often automatically through a
pipeline that the department offers.

**Agree on the service.** For each shared service, know the agreed
availability, the maintenance windows, the contact for problems, and what
happens in an emergency. The application's own promises to its users
cannot be better than those of the services it depends on.

## The application in the cluster

The cluster runs only the application's stateless parts: its instances and
the collector for monitoring data. Everything that keeps data lives outside
([Chapter 05](05-data-and-consistency.md)). This makes the application's
part easy to operate: any instance can be replaced at any time.

Several properties make an application a good citizen of a Kubernetes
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

Kubernetes asks each instance regularly how it is doing:

- **Liveness**: is the process working at all? If not, Kubernetes restarts
  it.
- **Readiness**: can it handle requests now? If not, the gateway stops
  sending it traffic, but it is not restarted.
- **Startup**: has it finished starting? Until then, the other checks
  wait.

Readiness may depend on what the instance needs to do its work, such as
the database. Liveness must not: if the database is down, restarting every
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
way. The application reports to a collector, Grafana Alloy, inside the
cluster, which forwards the data to the central Grafana stack outside it.

### Logs

Logs are written as **structured JSON**, with fixed fields that every
entry has: time, level, module, an error code for known problems, and the
trace ID. Free text goes into a message field. Structured logs can be
searched and counted reliably; free-text logs can only be read.

Logs never contain personal data, tokens, or secrets. Other departments
read them, they are kept for a long time, and they are copied to several
systems.

### Metrics

Technical metrics, such as request rates, error rates, and memory use,
come almost for free from the framework. **Business metrics** are worth
adding on purpose: tickets created per hour, tickets waiting for
assignment, deadlines at risk, the share of AI suggestions that agents
accept. They show problems that technical metrics miss: an application can
be fast and healthy while no ticket gets assigned.

### Traces

A **trace** follows one request on its way through the system. Each step,
such as the gateway, the REST resource, the database query, and the Kafka
publish, records its time. The trace ID travels with the request, in HTTP
headers and in Kafka events, so a trace can follow a ticket from the
browser to the Service levels module. On Monday morning, the trace shows
the slow query.

### Alerts

Alerts call a person, so they must be worth it. Alert on **symptoms that
users feel**, such as "more than 1 percent of ticket updates fail" or
"tickets wait more than 10 minutes for a team", rather than on every
technical cause. Each alert links to a short **runbook**: what the alert
means, how to check, and what to do.

### Log monitoring and incidents

Next to Grafana, the company runs a central **log monitoring** that watches
the logs of all applications. Rules supplied by the application team look
for known problems, for example a module that cannot reach Kafka or many
failed logins. When a rule matches, the log monitoring opens an
**incident** in the company's **IT ticket system**, assigned to the
application team, with a link to the runbook.

Do not confuse the two ticket systems. The helpdesk serves the company's
customers; the IT ticket system is where the IT departments track
incidents in their own systems, the helpdesk included.

## Gateways in front

### The API gateway

All traffic from outside reaches the application through the company's
**API gateway**, run outside the cluster by the network team. It handles
what every application needs, in one place:

- It ends the encrypted TLS connection and presents the company's
  certificates.
- It routes requests by path: the React app to the static content, API and
  MCP requests to the application.
- It rejects requests without a valid token before they reach the cluster.
- It applies rate limits, with separate limits for people, partner
  systems, and AI agents.

The gateway does not make business decisions. It rejects early what is
clearly wrong; the application decides the rest
([Chapter 07](07-security-and-identity.md)).

### Static content

The React app consists of files that are the same for every user: HTML,
JavaScript, CSS, and images. They do not need the backend. The build
uploads them to a storage bucket, and the gateway serves them under the
same address as the API. File names contain a hash of their content, so
browsers can keep them for a long time and still load a new version
immediately after a release. Where users are far away, a CDN in front of
the gateway keeps copies close to them.

### The AI gateway

The application never calls a model provider directly. It calls the
company's **AI gateway**, which holds the provider keys, routes each request
to the right model, limits the tokens each application may use, switches to
a second model when the first fails, and records usage and cost. Each model
call is traced like any other call, with its model, tokens, duration, and
cost.

## Environments

The helpdesk runs in several environments, for example development, test,
and production. Each has its own namespace, its own schemas and topics,
its own Keycloak clients, and its own configuration. The same container
image moves from one environment to the next; only the configuration
differs.

Deployments follow **GitOps**: the desired state of each environment is
described in a Git repository, and Argo CD, run by the platform team,
applies every change to the cluster. A release is a commit; a rollback is
another commit.

## Where this is applied

Chapter 21 adds structured logs, metrics, traces, dashboards, alerts, and
log-monitoring rules. Chapter 22 builds the container image and the
pipeline. Chapter 23 deploys the helpdesk into its namespace and connects
it to the services of the other departments.
