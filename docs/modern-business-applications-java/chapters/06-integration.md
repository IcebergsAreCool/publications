# 06 — Integration: APIs and events

!!! abstract "In short"
    - The helpdesk is used by people, partner systems, AI agents, and the
      other modules. Each needs a different way in, but all of them reach
      the same use cases.
    - Use **REST** when a caller needs an answer now, **MCP** when the caller
      is an AI agent, and **events on Kafka** when others only need to know
      that something happened.
    - Design APIs contract-first, around business tasks rather than tables,
      with clear errors and a plan for change.
    - Design events as facts with a key, a schema, and enough data to be
      understood on their own.

## The problem: everybody wants in

Within a year of going live, the helpdesk has many callers. Support agents
and customer contacts use the React web app. A large customer's monitoring
system opens tickets automatically when it detects an outage. Support
agents and customer contacts use AI assistants to look up tickets and add
comments. The helpdesk's other modules react to what happens in Tickets.
And other systems of the company, such as a reporting platform, want their
share of the data.

If each of them gets its own special path into the data, the helpdesk ends
up with many sets of rules that slowly drift apart. This chapter shows how
to give each caller the right kind of entry point, while all of them use
the same use cases ([Chapter 04](04-architecture.md)).

## Choosing the style

| Style | Use it when | In the helpdesk |
| --- | --- | --- |
| REST | The caller needs an answer now and knows the API | Web app, partner systems |
| MCP | The caller is an AI agent that discovers tools at runtime | AI assistants of agents and customers |
| Events on Kafka | Others need to know that something happened; nobody waits for an answer | Between modules, to reporting |

Synchronous calls between the helpdesk's own modules are deliberately
missing from the table. A module that calls another module synchronously
stops working when the other one is slow or down. Between modules, events
are the default.

## REST APIs

**REST** is the common style for HTTP APIs: resources with addresses, which
are read and changed with HTTP methods such as `GET` and `POST`.

### Contract first

An API is a contract with its callers. Describe it in **OpenAPI**, a
standard format for paths, parameters, data, and errors, and treat that
description as the source of truth.

Working contract-first pays off in several ways. Partners can review the
API before it is built. The TypeScript client of the React app is generated
from the description, so the frontend and backend cannot disagree about
field names. And a check in the build compares the description with the
previous version, and reports any change that would break callers.

Quarkus can also generate the description from the code. Either way, the
description is reviewed like code and stored in the repository.

### Tasks, not tables

A common mistake is to expose the database through the API: a `PUT
/tickets/42` that takes the whole ticket, including its state. Then any
client can set any state, and the rules end up in the clients.

Design the API around **business tasks** instead, so that each task maps to
one use case:

| Task | Request |
| --- | --- |
| Open a ticket | `POST /tickets` |
| Read a ticket | `GET /tickets/{number}` |
| Add a comment | `POST /tickets/{number}/comments` |
| Resolve a ticket | `POST /tickets/{number}/resolve` with the solution |
| Reopen a ticket | `POST /tickets/{number}/reopen` with a reason |
| List my organization's open tickets | `GET /tickets?state=open` |

`POST /tickets/{number}/resolve` is not textbook REST, but it says exactly
what happens, and it maps one-to-one to the `ResolveTicket` use case with
its rules.

### Errors

Callers need to tell three kinds of failure apart: their request was wrong,
they are not allowed to do something, or something broke on the server.
HTTP status codes carry the kind, and a standard body carries the details.
**Problem Details** is a standard JSON format for errors, with a type, a
title, and fields of your own:

```json
{
  "type": "https://helpdesk.example.com/problems/ticket-not-open",
  "title": "The ticket is not open",
  "status": 409,
  "ticketNumber": "HD-004711",
  "state": "CLOSED"
}
```

Business outcomes from the core, such as "the ticket is closed", map to
specific types. Callers can react to the type, and the React app can show a
helpful message instead of "Error 409".

### Safe retries

A partner's monitoring system sends `POST /tickets`, and the connection
breaks before the answer arrives. Was the ticket created? If the system
simply retries, there may be two tickets for one outage.

An **idempotency key** solves this. The caller sends a unique key with the
request, for example in an `Idempotency-Key` header, and the helpdesk
remembers the key together with the result for a while. A second request
with the same key gets the same result, and no second ticket is created.

### Lists

Lists of tickets can be long. Return them in pages, with a limit and a
cursor to the next page, and allow filters that match real tasks, such as
state, team, and priority. Never return an unlimited list.

### One API or several

The React app and the partner systems use the same use cases, but not
necessarily the same endpoints. The web app needs data shaped for its
screens, while partners need a stable, documented API that changes rarely.
This book therefore uses a small API for the frontend, which may change
with every release, and a separate partner API under its own path, with
versions. Both are thin adapters over the same use cases.

## MCP for AI agents

The **Model Context Protocol** (MCP) is an open protocol that AI agents use
to discover and call tools. An **MCP server** offers the application's
functions as *tools*, each with a name, a description, and a schema for its
input and output.

In the hexagon, the MCP server is one more driving adapter, next to the
REST resources, and each tool calls one use case:

| Tool | Use case |
| --- | --- |
| `find_tickets` | List tickets the user may see, with filters |
| `get_ticket` | Read one ticket with its comments |
| `create_ticket` | Open a ticket |
| `add_comment` | Add a comment to a ticket |

Tools work well for agents when they are written for a reader who has never
seen the application. The description is what the model reads to decide
whether and how to use a tool. "Opens a new support ticket for the user's
organization. Use it only when the user reports a new problem." is far
more useful than "Create ticket."

Results should be small and structured, giving the agent what it needs to
continue rather than a whole page of data. It also helps to start with the
tasks that agents actually need. A tool for closing tickets can come later,
together with a confirmation step for the user.

Most importantly, tools use the same permissions as everywhere else. The
agent acts for a user, and may do exactly what that user may do
([Chapter 07](07-security-and-identity.md)).

The [AI-Ready Application Guide](../../ai-ready-application-guide/chapters/05-rest-and-mcp-adapters.md)
discusses REST and MCP side by side in more depth.

## Events with Kafka

**Kafka** stores events in **topics** and delivers them to any number of
consumers. Unlike a classic message queue, Kafka keeps events for a
configured time after they have been read. A new consumer can therefore
read the history, and a consumer that was down can catch up.

### Topics, keys, and order

Each module publishes to its own topics, for example `helpdesk.tickets` for
all ticket events. A topic is split into **partitions**, which Kafka can
spread across servers, and order is guaranteed only within a partition.

Every event also has a **key**. Events with the same key always go to the
same partition, and therefore stay in order. In the helpdesk, the key of a
ticket event is the ticket ID, so `TicketCreated`, `TicketAssigned`, and
`TicketResolved` for one ticket are always read in that order.

### Consumers and delivery

Consumers that belong together form a **consumer group**. Kafka shares the
partitions of a topic among the members of a group. A module with three
running instances therefore processes events three times as fast, and each
event still reaches the module only once.

Kafka delivers each event **at least once**. After a crash, a consumer may
receive events again that it had already processed, which is why every
consumer in this book is idempotent
([Chapter 05](05-data-and-consistency.md)). An event that cannot be
processed even after several retries goes to a **dead-letter topic**. There
it no longer blocks the events behind it, and a person can look at it.

### Designing events

A good event is a fact, named in the past tense, that a reader can
understand without asking back:

```json
{
  "eventId": "7f3c1e9a-...",
  "type": "TicketResolved",
  "occurredAt": "2026-11-23T14:05:12Z",
  "ticketId": "4711",
  "customerId": "acme",
  "teamId": "network",
  "resolvedBy": "agent-0815"
}
```

Every event starts with the same envelope: a unique event ID, the type, the
time it happened, and the trace ID that observability needs. After that, it
carries the data readers need. If every reader would otherwise have to call
back to learn the customer of a ticket, the customer ID belongs in the
event. It should not carry more than readers need, though, especially not
personal data.

Finally, publish business events, not table changes. `TicketResolved` is an
event; "row in table ticket updated" is not.

### Schemas

Producers and consumers must agree on the format of each event. A **schema
registry** stores the agreed format of each event type, and producers and
consumers check their events against it. The registry also checks every new
version of a schema for **compatibility**: by default, a new version must
still be readable by consumers that only know the old one. Adding an
optional field is compatible; renaming or removing a field is not.
[Chapter 10](10-change-over-time.md) shows how to make changes that are not
compatible.

## Putting it together

A partner's monitoring system detects an outage at a customer and opens a
ticket. The request passes through the same use case as one from the web
app, and the event reaches the other modules through Kafka:

```mermaid
sequenceDiagram
    participant P as Partner system
    participant R as REST adapter
    participant UC as CreateTicket
    participant DB as Tickets database
    participant K as Kafka
    participant T as Teams
    participant S as Service levels
    P->>R: POST /partner/v1/tickets (idempotency key)
    R->>UC: CreateTicketCommand
    UC->>DB: Save ticket and TicketCreated (outbox)
    R-->>P: 201 Created, HD-004712
    DB-->>K: Relay publishes TicketCreated
    K-->>T: TicketCreated: choose a team
    K-->>S: TicketCreated: start the clock
```

## Systems outside the company's control

When the helpdesk exchanges data with a system it does not control, such as
a partner's monitoring tool or the company's email system, an adapter
translates between the foreign model and the helpdesk's language. This
**anti-corruption layer** ([Chapter 03](03-domain-modelling.md)) keeps
foreign terms, codes, and quirks out of the core. If the partner changes
its format, only the adapter changes.

## Where this is applied

[Chapter 15](15-rest-and-mcp.md) builds the REST resources and the MCP server over the same use
cases. [Chapter 16](16-events-with-kafka.md) sets up the topics, event schemas, outbox relay, and
consumers with Kafka.
