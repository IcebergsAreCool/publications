# 04 — Hexagonal architecture

!!! abstract "In short"
    - A hexagonal application has a **core** with the business logic, and
      **adapters** around it that connect the core to the outside world.
    - The core defines the interfaces (**ports**) it needs. The model is just
      one adapter behind such a port, so it can be replaced without touching
      business rules.
    - Every way in, whether web UI, REST API, or AI agent, is a thin adapter
      over the same use cases. Rules are written once.
    - The model only proposes. The core validates the proposal and decides.

This chapter makes the central argument of the guide: **hexagonal
architecture, also called ports and adapters, is the best architecture for an
AI-ready application.** Every later chapter builds on it. Once the business
logic sits in a core of its own, free of models, protocols, and
infrastructure, much else gets simpler: choosing and evaluating a model,
security, human review, and operations.

## The shape of a hexagonal application

Alistair Cockburn introduced hexagonal architecture. It divides an
application into three parts. (The hexagon is only a picture; the number of
sides has no meaning.)

At the center is **the core**. It holds the domain model and the *use
cases*: what the application does, in the language of the business. The core
knows nothing about HTTP, MCP, databases, queues, or model providers.

The core talks to the outside world only through **ports**: interfaces that
the core itself defines. There are two kinds:

- *Driving ports* (inbound) are the use cases that the outside world may
  call, such as "triage a ticket".
- *Driven ports* (outbound) describe what the core needs from the outside
  world, such as "load a ticket", "propose a classification", or "record an
  audit event".

**Adapters** connect a port to one specific technology. On the driving side,
a REST controller, an MCP server, a command-line tool, and a test are all
adapters that call into the core. On the driven side, the core calls out to
adapters such as a PostgreSQL repository, a client for a hosted or a local
model, and an in-memory fake for tests.

A wall socket is a fair comparison. The socket is the port: its shape is
fixed by the house, not by the appliance. Any appliance with the right plug
can be connected, and swapping one appliance for another does not require
rewiring the house.

```mermaid
flowchart LR
    subgraph Driving adapters
        REST[REST API]
        MCP[MCP server]
        CLI[CLI / batch job]
        TEST[Tests]
    end
    subgraph Core["Application core"]
        UC[Use cases<br/>input ports]
        DOM[Domain model<br/>and policies]
        OUT[Output ports]
        UC --> DOM
        UC --> OUT
    end
    subgraph Driven adapters
        DB[(Database)]
        LLM[Model provider]
        IDX[Search index]
        AUD[Audit log]
    end
    REST --> UC
    MCP --> UC
    CLI --> UC
    TEST --> UC
    OUT -.implemented by.-> DB
    OUT -.implemented by.-> LLM
    OUT -.implemented by.-> IDX
    OUT -.implemented by.-> AUD
```

One rule makes all of this work, the **dependency rule**: source code
dependencies point inward. Adapters depend on the core. The core never imports
an adapter, a web framework, a protocol SDK, or a model provider's SDK.

## Why hexagonal is the best fit for AI

Two properties of AI applications make the hexagon not just a good choice but
the best one.

**1. The model is the dependency most likely to change.** Models, providers,
prices, context limits, and data terms change faster than any other part of
the system (Chapter 01). In a hexagonal application the model is just another
driven adapter behind a port that the core defines. You might swap a hosted
model for a self-hosted one, add a fallback, or replace the model with a
simple rule. Each of these changes touches one adapter and its configuration,
not the business logic.

**2. The number of ways in keeps growing.** The same capability is now
expected in a web UI, through a public REST API, in an internal batch job,
and more and more often by an AI agent using the Model Context Protocol
(MCP). In a traditional layered application, the business logic tends to get
tangled up with the first way in. Every new channel then either copies the
rules or calls back into another channel's API. In a hexagonal application,
each channel is a thin driving adapter over the same use cases. Chapter 05
shows this for REST and MCP.

The hexagon also gives every concern a fixed home, and that keeps
deterministic code in control:

| Concern | Where it lives in the hexagon |
| --- | --- |
| Authorization and business rules | Core (use cases and domain policies) |
| Validation of model output | Core, applied to what the model port returns |
| Choice of model, prompt, and provider | Driven adapter behind the model port |
| Protocol details: HTTP status codes, MCP tool schemas | Driving adapters |
| Persistence, retrieval, indexing | Driven adapters |
| Wiring, configuration, secrets | Composition root |

Model output enters the core through a port, so it arrives as typed data that
the core must check. Users and agents enter through driving adapters. They
cannot reach the database or the model except through a use case, and the use
case checks who they are and what they may do.

### Compared with the alternatives

The most common alternative is a **layered (n-tier) architecture**, with the
database at the bottom and the business logic depending on it. Over time, the
business logic picks up database and framework details, and the user
interface layer picks up business rules. The hexagon reverses the dependency
on the database and gives every way in the same standing.

Many applications drift into a **framework-centric architecture**, in which
controllers call the database layer and the model SDK directly. It is quick to
start and expensive to change. An MCP server added next to the controllers
then either copies the logic or, worse, calls the application's own REST
API.

AI has added a third option, the **agent-centric architecture**. It puts a
model loop at the center and lets it call tools that talk directly to
databases and services. That hands control to the least predictable part of
the system. In a hexagonal application, by contrast, an agent is an
*outside caller* that uses the application through a port, exactly like a
person using a browser.

Two older styles are closer relatives:

- **Entity-Control-Boundary** (ECB, also known as BCE) also puts use cases
  at the center. But it does not say which way dependencies point, it uses
  one label, "boundary", for both incoming requests and outgoing calls, and
  it has no clear place for the model. Chapter 16 compares the two in depth.
- **Clean architecture** and **onion architecture** follow the same
  dependency rule as the hexagon and are compatible with everything in this
  guide.

This guide uses the hexagonal vocabulary because it separates two things
clearly: who calls the application (the driving side) and what the
application calls (the driven side). Models belong to the second group.

### When it feels like overkill

For a throwaway prototype or a one-off script, a hexagon can look like
ceremony. Keep it small rather than skipping it: one use-case function, one
model port, one adapter. It costs a few interfaces. It pays off the first time
you change the model, add a channel, or write a test that must not call a
paid API. AI prototypes have a habit of becoming production systems, and
adding clean boundaries later is much harder than starting with them.

## Use cases are the unit of design

A use case is one thing a user or system can ask the application to do, such
as *triage a ticket*, *draft a reply*, or *approve a refund*. Chapter 02
describes the use case from the product side. In the hexagon, the same use
case becomes an input port, with a typed *command* (its input) and a typed
*result*.

Design use cases around tasks, not tables. "Triage ticket" is a use case;
"update ticket row" is not. Use cases shaped like tasks are easier to
authorize and easier to evaluate. As Chapter 05 shows, they also map
naturally to both REST operations and MCP tools.

## A worked example: ticket triage

This section builds the running example from Chapter 01 in code. A person or
an AI agent asks the support application to triage a ticket. A model proposes
a category, a priority, and a short summary. Results with low confidence or
high priority need a person to review them; Chapter 13 shows where that
review belongs and how to build it.

The code below shows the pieces in the order a request meets them: the folder
layout, the driven ports the core needs, the use case itself, an adapter for
the model, and the place where everything is wired together.

### Project layout

```text
triage/
├── domain/                 # entities, value objects, policies: no I/O
│   ├── actor.py            # who is acting, independent of protocol
│   ├── ticket.py
│   ├── triage_policy.py
│   └── review_policy.py    # when a person must decide (Chapter 13)
├── application/            # use cases and the ports they own
│   ├── ports.py            # driven (outbound) ports
│   ├── errors.py           # domain and application errors
│   ├── triage_ticket.py    # a driving (inbound) port and its implementation
│   └── decide_review.py    # a reviewer's decision (Chapter 13)
├── adapters/
│   ├── inbound/
│   │   ├── rest_api.py     # HTTP → use case
│   │   └── mcp_server.py   # MCP → use case
│   └── outbound/
│       ├── sql_tickets.py
│       ├── hosted_triage_model.py
│       ├── rule_based_triage_model.py
│       └── fakes.py        # in-memory doubles for tests
└── bootstrap.py            # composition root: the only place that wires it all
```

The examples are in Python for brevity. The structure is the same in Java,
Kotlin, C#, TypeScript, or Go.

### Driven ports

The core states what it needs, in its own language:

```python
# application/ports.py
from typing import Protocol
from triage.domain.ticket import Ticket, TicketId, TriageProposal, Triage
from triage.domain.actor import Actor


class TicketRepository(Protocol):
    def get(self, ticket_id: TicketId) -> Ticket | None: ...
    def save_triage(self, ticket_id: TicketId, triage: Triage) -> None: ...


class TriageModel(Protocol):
    """Proposes a triage. Implementations may use an LLM, a classifier, or rules.

    Raises ModelUnavailable on timeout, quota exhaustion, or provider failure.
    The returned proposal is untrusted and must be validated by the caller.
    """
    def propose(self, ticket: Ticket) -> TriageProposal: ...


class AuditLog(Protocol):
    def record(self, actor: Actor, event: str, subject: str, data: dict) -> None: ...
```

Notice what is absent: no prompt text, no provider name, no HTTP client, no
token counts. Those belong to the adapter.

### The use case

```python
# application/triage_ticket.py
from dataclasses import dataclass
from triage.application.errors import TicketNotFound, NotAuthorized
from triage.application.ports import TicketRepository, TriageModel, AuditLog
from triage.domain.actor import Actor
from triage.domain.ticket import TicketId
from triage.domain.triage_policy import TriagePolicy


@dataclass(frozen=True)
class TriageTicketCommand:
    ticket_id: str


@dataclass(frozen=True)
class TriageResult:
    ticket_id: str
    category: str
    priority: str
    summary: str
    needs_human_review: bool
    review_id: str | None = None    # set when a review is pending (Chapter 13)


class TriageTicket:
    def __init__(self, tickets: TicketRepository, model: TriageModel,
                 audit: AuditLog, policy: TriagePolicy) -> None:
        self._tickets, self._model = tickets, model
        self._audit, self._policy = audit, policy

    def __call__(self, actor: Actor, cmd: TriageTicketCommand) -> TriageResult:
        ticket = self._tickets.get(TicketId(cmd.ticket_id))
        if ticket is None:
            raise TicketNotFound(cmd.ticket_id)
        if not self._policy.may_triage(actor, ticket):
            raise NotAuthorized("triage", cmd.ticket_id)

        proposal = self._model.propose(ticket)       # untrusted
        triage = self._policy.accept(proposal)       # deterministic validation

        self._tickets.save_triage(ticket.id, triage)
        self._audit.record(actor, "ticket.triaged", str(ticket.id),
                           {"category": triage.category,
                            "review": triage.needs_human_review})
        return TriageResult(str(ticket.id), triage.category, triage.priority,
                            triage.summary, triage.needs_human_review)
```

Read the use case from top to bottom, and every concern has an obvious home:

1. The ticket is loaded, and authorization happens before the model sees
   anything.
2. The model returns a proposal, which is untrusted.
3. The policy checks the proposal. Only known categories are accepted, text
   length is limited, and low-confidence or high-priority results are
   flagged for review.
4. The result is saved, and an audit event is recorded, whichever channel the
   request came from.

This first version saves a flagged triage and relies on clients to honor the
flag. Chapter 13 refines it: a result that needs review is held in the core
until a person has decided.

### Driven adapters

The model adapter owns everything specific to the model: the prompt, the
provider's client library, timeouts, and parsing. It turns the provider's own
errors into the core's `ModelUnavailable`, and it returns a `TriageProposal`,
never raw text:

```python
# adapters/outbound/hosted_triage_model.py
class HostedTriageModel:
    PROMPT_VERSION = "triage-v7"

    def __init__(self, client, model_id: str, timeout_s: float) -> None:
        ...

    def propose(self, ticket: Ticket) -> TriageProposal:
        try:
            raw = self._client.generate(model=self._model_id,
                                        prompt=self._render(ticket),
                                        response_schema=TRIAGE_SCHEMA,
                                        timeout=self._timeout_s)
        except (ProviderTimeout, ProviderRateLimited, ProviderError) as exc:
            raise ModelUnavailable(str(exc)) from exc
        return TriageProposal.parse(raw, prompt_version=self.PROMPT_VERSION)
```

A `RuleBasedTriageModel` that implements the same port is a perfectly good
fallback. It is also a baseline for evaluation: Chapter 02 asks you to compare
the AI with simpler alternatives, and the hexagon turns that comparison into a
configuration switch.

### The composition root

The *composition root* is the one place that creates the adapters and
connects them to the core. Only `bootstrap.py` knows which adapters are in
use:

```python
# bootstrap.py
@dataclass(frozen=True)
class UseCases:
    triage_ticket: TriageTicket


def build_use_cases(settings: Settings) -> UseCases:
    tickets = SqlTicketRepository(settings.database_url)
    model = FallbackTriageModel(
        primary=HostedTriageModel(make_client(settings), settings.model_id,
                                  timeout_s=settings.model_timeout_s),
        fallback=RuleBasedTriageModel(),
    )
    audit = SqlAuditLog(settings.database_url)
    return UseCases(triage_ticket=TriageTicket(tickets, model, audit,
                                               TriagePolicy.from_settings(settings)))
```

The same `UseCases` object is handed to every driving adapter. That is the
foundation for the next chapter.

## Keep trusted controls in the core

The model may propose an action, but only the core decides whether it
happens. The work splits cleanly across the hexagon:

- **Driving adapters authenticate.** They know the protocol's credentials,
  check them, and turn them into a protocol-neutral `Actor`: a description of
  who is calling.
- **The core authorizes.** Its use cases decide what that actor may do.
- **Driven adapters never decide policy.** They only read and write.

Use typed commands and results at every port. Validate generated content in
the core before it goes anywhere else. Put timeouts, size limits, and retry
limits in the driven adapters, and let the core treat `ModelUnavailable` as a
normal, expected outcome. Do not retry operations that change something
automatically, unless the use case guarantees that doing it twice has the
same effect as doing it once (it is *idempotent*).

## Design for failure

Decide what happens when things go wrong, and make it part of the use case:
a timeout, a provider outage, an exhausted quota, or output that fails
validation. For some tasks the right answer is a clear error or a handoff to
a person, not a worse answer. Because the fallback is either another adapter
or a policy decision, you can test it without a network.

Plan as well for answers that differ from one call to the next. Once the core
has accepted an answer, it stores it, and a repeated request gets the stored
answer instead of a new one (Chapter 10).

Keep provider credentials in a managed secret store, and inject them only in
the composition root. Use separate credentials and resource limits for
development, test, and production.

## Make the system inspectable

Give each request a correlation ID in the driving adapter, and pass it through
the core to every driven adapter. For each request, record:

- the channel (REST, MCP, CLI) and the use case,
- the model and prompt versions,
- how long it took and how it ended, and
- the policy decisions that were made.

Do not log sensitive prompts or responses by default. The model adapter is
the one place where model traffic is redacted.

## Architecture review questions

- Does any module in `domain/` or `application/` import a web framework,
  protocol SDK, ORM, or model provider SDK? (It must not. Enforce this with an
  import-linting rule in CI.)
- Can every use case run in a unit test with only in-memory adapters?
- Can the model be replaced by a rule-based adapter through configuration
  alone?
- Is every authorization decision made inside a use case?
- Does each driving adapter contain only translation: protocol in, command;
  result out, protocol response?
