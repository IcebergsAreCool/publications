# 04 — Hexagonal architecture

This chapter states the central thesis of the guide: **hexagonal architecture
(ports and adapters) is the best architecture for an AI-ready application.**
Every later chapter builds on it. Model choice, evaluation, security, user
oversight, and operations all get simpler once the application has a core that
is independent of models, protocols, and infrastructure.

## The shape of a hexagonal application

Hexagonal architecture, introduced by Alistair Cockburn, divides an
application into three parts.

At the center is **the core**. It holds the domain model and the *use
cases*: what the application does, expressed in the language of the
business. The core knows nothing about HTTP, MCP, databases, queues, or model
providers.

The core talks to the outside world only through **ports**, which are
interfaces that the core itself owns. They come in two kinds. *Driving
ports* (inbound) are the use cases that the outside world may invoke.
*Driven ports* (outbound) are the capabilities the core needs from the outside
world, such as "load a ticket", "propose a classification", or "record an
audit event".

**Adapters** connect a port to a specific technology. On the driving side, a
REST controller, an MCP server, a command-line tool, and a test harness are
all adapters that call into the core. On the driven side, a PostgreSQL
repository, a hosted-model client, a local-model client, and an in-memory
fake are all adapters that the core calls out to.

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

The single rule that makes this work is the **dependency rule**: source code
dependencies point inward. Adapters depend on the core. The core never imports
an adapter, a web framework, a protocol SDK, or a provider SDK.

## Why hexagonal is the best fit for AI

AI-enabled applications have two properties that make the hexagon not merely
good but the best available choice.

**1. The most volatile dependency is the model.** Models, providers, prices,
context limits, and data terms change faster than any other part of the
system. Chapter 01 lists "changing dependencies" as a defining property of AI
work. In a hexagonal application the model is just another driven adapter
behind a port the core defines. Swapping a hosted model for a self-hosted one,
adding a fallback, or replacing generation with a deterministic rule touches
one adapter and its configuration, not the business logic.

**2. The number of entry points is growing.** The same capability is now
expected through a web UI, a public REST API, an internal batch job, and
increasingly an AI agent through the Model Context Protocol (MCP). Layered
architectures tend to tangle the first entry point with the business logic,
so every new channel duplicates rules or calls back into another channel's
API. In a hexagonal application each channel is a thin driving adapter over
the same use cases. Chapter 05 shows this in detail for REST and MCP.

Beyond these two, the hexagon directly enforces the guide's core principle,
*keep deterministic software in control*:

| Concern | Where it lives in the hexagon |
| --- | --- |
| Authorization and business rules | Core (use cases and domain policies) |
| Validation of model output | Core, applied to what the model port returns |
| Choice of model, prompt, and provider | Driven adapter behind the model port |
| Protocol details: HTTP status codes, MCP tool schemas | Driving adapters |
| Persistence, retrieval, indexing | Driven adapters |
| Wiring, configuration, secrets | Composition root |

Model output enters the core through a port, so it arrives as typed data that
the core must validate. Users and agents enter through driving adapters, so
they cannot reach the database or the model except through a use case that
checks who they are and what they may do.

### Compared with the alternatives

The most common alternative is a **layered (n-tier) architecture**. It
places the database at the bottom and lets the domain depend on it. Over
time, the domain absorbs persistence and framework concerns, while the
presentation layer accumulates business rules. The hexagon inverts the
dependency on persistence and gives every entry point equal standing.

Many applications drift into a **framework-centric architecture**, in which
controllers call the ORM and the model SDK directly. It is fast to start and
expensive to change. Adding an MCP server next to the controllers then either
duplicates logic or, worse, makes the MCP server call the application's own
REST API.

AI has added a third option, the **agent-centric architecture**. It puts a
model loop at the center and lets it call tools that talk directly to
infrastructure. That hands control flow to the least predictable component
in the system. In a hexagonal application, by contrast, an agent is an
*external actor* that drives the application through a port, exactly like a
human using a browser.

Two older styles are closer relatives. **Entity-Control-Boundary**
(ECB, also BCE) shares the hexagon's focus on use cases. However, it names
responsibilities without fixing the direction of dependencies, it uses one
"boundary" label for both incoming requests and outgoing calls, and it has no
clear place for the model. Chapter 16 compares the two in depth. **Clean
architecture** and **onion architecture** share the hexagon's dependency
rule and are compatible with everything in this guide. This guide uses the
hexagonal vocabulary because its explicit distinction between the driving and
the driven side maps directly onto "who calls the application" and "what the
application calls" — and models belong to the second group.

### When it feels like overkill

For a throwaway prototype or a single-purpose script, a hexagon can look like
ceremony. Keep it light rather than skipping it: one use-case function, one
model port, one adapter. The cost is a few interfaces; the benefit appears the
first time you change the model, add a channel, or write a test that must not
call a paid API. AI prototypes have a way of becoming production systems, and
retrofitting boundaries is much harder than starting with them.

## Use cases are the unit of design

A use case is one thing a user or system can ask the application to do, such
as *triage a ticket*, *draft a reply*, or *approve a refund*. Chapter 02 frames
the product use case; in the hexagon, that same use case becomes an input
port with a typed command and a typed result.

Design use cases around tasks, not tables. "Triage ticket" is a use case;
"update ticket row" is not. Task-shaped use cases are easier to authorize,
easier to evaluate, and, as Chapter 05 shows, map naturally to both REST
operations and MCP tools.

## A worked example: ticket triage

The rest of the guide uses a running example. A support application lets an
agent or a human request an AI-assisted triage of a ticket: a category, a
priority, and a short summary. A human must review low-confidence or
high-priority results; Chapter 13 shows where that review belongs and how to
build it.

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

Every concern from Chapters 10–12 has an obvious home. Authorization happens
before the model sees anything. The policy validates the proposal against an
allowlist of categories, enforces length limits, and flags low-confidence or
high-priority results for human review. The audit event is recorded
regardless of which channel the request came from.

This first version saves a flagged triage and relies on clients to honor the
flag. Chapter 13 refines it: a result that needs review is held in the core
until a person has decided.

### Driven adapters

The model adapter owns the prompt, the provider client, timeouts, and
parsing. It converts provider-specific failures into the core's
`ModelUnavailable` and returns a `TriageProposal`, never raw text:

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

A `RuleBasedTriageModel` implementing the same port is a legitimate fallback
and a baseline for evaluation (Chapter 02 asks you to compare against simpler
alternatives; the hexagon makes that comparison a configuration switch).

### The composition root

Only `bootstrap.py` knows which adapters are in use:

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

The model may propose an action, but only the core decides whether it happens.
Responsibilities split cleanly across the hexagon. Driving adapters
*authenticate*, because they know the protocol's credentials, and translate
the result into a protocol-neutral `Actor`. The core *authorizes*: its use
cases decide what that actor may do. Driven adapters *never* make policy
decisions; they only perform I/O.

Use typed commands and results at the port boundary. Validate generated
content in the core before it reaches downstream ports. Put timeouts, input and
output limits, and retry budgets in the driven adapters, and make the core
treat `ModelUnavailable` as an expected outcome. Avoid automatic retries for
operations with side effects unless the use case is idempotent.

## Design for failure

Define fallback behavior as part of the use case contract: what happens on
timeout, provider outage, quota exhaustion, or validation failure. For some
tasks the right fallback is a clear error or a handoff to a person, not a
lower-quality answer. Because the fallback is a port implementation or a
policy decision, it is testable without a network.

Keep provider credentials in a managed secret store and inject them only in
the composition root. Use separate credentials and resource limits for
development, test, and production.

## Make the system inspectable

Give each request a correlation identifier at the driving adapter and pass it
through the core to every driven adapter. Record the channel (REST, MCP, CLI),
the use case, model and prompt versions, latency, outcome category, and policy
decisions. Do not log sensitive prompts or responses by default; the model
adapter is the single place where redaction for model traffic is applied.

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
