# 05 — One core, two doors: REST and MCP

Most AI-ready applications now serve two kinds of clients. Conventional
software — web front ends, mobile apps, partner integrations — calls a REST
API. AI agents and assistants call tools through the
[Model Context Protocol (MCP)](https://modelcontextprotocol.io). This chapter
shows how hexagonal architecture lets both protocols drive **the same use
cases**, so that a rule, a permission check, or a validation step is written
once and enforced everywhere.

## Both are driving adapters

In hexagonal terms, REST and MCP are the same kind of thing: a driving adapter
that translates an external protocol into a call on an input port. Neither one
is "the API" with the other bolted on.

```mermaid
flowchart LR
    Browser[Web app / partner] -- HTTPS + JSON --> REST[REST adapter]
    Agent[AI agent / assistant] -- MCP tool call --> MCP[MCP adapter]
    REST -- "Actor + TriageTicketCommand" --> UC[TriageTicket use case]
    MCP -- "Actor + TriageTicketCommand" --> UC
    UC --> Ports[Driven ports:<br/>tickets, model, audit]
```

Each adapter does exactly four things:

1. **Authenticate** the caller using the protocol's mechanism and build a
   protocol-neutral `Actor`.
2. **Translate the input** into a typed command.
3. **Invoke the use case.**
4. **Translate the outcome** — a result or a domain error — into the
   protocol's response format.

If an adapter does anything else — checks a business rule, queries the
database, calls the model — logic has leaked out of the core, and the other
adapter will behave differently.

## The REST adapter

```python
# adapters/inbound/rest_api.py
from fastapi import APIRouter, Depends, Request
from pydantic import BaseModel

from triage.application.triage_ticket import TriageTicketCommand, TriageResult
from triage.bootstrap import UseCases
from triage.domain.actor import Actor


class TriageResponse(BaseModel):
    ticket_id: str
    category: str
    priority: str
    summary: str
    needs_human_review: bool
    review_id: str | None = None

    @classmethod
    def of(cls, r: TriageResult) -> "TriageResponse":
        return cls(**r.__dict__)


def build_router(use_cases: UseCases, authenticate) -> APIRouter:
    router = APIRouter()

    @router.post("/tickets/{ticket_id}/triage", response_model=TriageResponse)
    def triage_ticket(ticket_id: str, actor: Actor = Depends(authenticate)):
        result = use_cases.triage_ticket(actor, TriageTicketCommand(ticket_id))
        return TriageResponse.of(result)

    return router
```

Domain errors are mapped to HTTP once, centrally, rather than in every
endpoint:

```python
# adapters/inbound/rest_errors.py
from fastapi.responses import JSONResponse
from triage.application.errors import (TicketNotFound, NotAuthorized,
                                       InvalidCommand, ModelUnavailable)

STATUS = {TicketNotFound: 404, NotAuthorized: 403,
          InvalidCommand: 422, ModelUnavailable: 503}


def install_error_handlers(app) -> None:
    for exc_type, status in STATUS.items():
        @app.exception_handler(exc_type)
        def handle(request, exc, status=status):
            headers = {"Retry-After": "30"} if status == 503 else None
            return JSONResponse(status_code=status, headers=headers,
                                media_type="application/problem+json",
                                content={"type": f"/errors/{type(exc).__name__}",
                                         "title": exc.public_message,
                                         "status": status})
```

## The MCP adapter

The MCP adapter exposes the same use case as a **tool**. The example uses the
official Python SDK's `FastMCP` interface; the structure is identical in other
SDKs.

```python
# adapters/inbound/mcp_server.py
from mcp.server.fastmcp import FastMCP
from mcp.server.fastmcp.exceptions import ToolError
from mcp.types import ToolAnnotations
from pydantic import BaseModel, Field

from triage.application.errors import (TicketNotFound, NotAuthorized,
                                       InvalidCommand, ModelUnavailable)
from triage.application.triage_ticket import TriageTicketCommand
from triage.bootstrap import UseCases


class TriageOutput(BaseModel):
    ticket_id: str
    category: str = Field(description="One of: billing, outage, account, other")
    priority: str = Field(description="One of: low, normal, high, urgent")
    summary: str
    needs_human_review: bool = Field(
        description="If true, the triage is held until a person reviews it. "
                    "Do not act on it.")
    review_id: str | None = Field(
        default=None,
        description="The pending review, when needs_human_review is true. "
                    "Report it to the user; do not retry to get another answer.")


def build_mcp(use_cases: UseCases, current_actor) -> FastMCP:
    mcp = FastMCP("support-triage", streamable_http_path="/")

    @mcp.tool(annotations=ToolAnnotations(
        title="Triage support ticket",
        readOnlyHint=False, destructiveHint=False,
        idempotentHint=True, openWorldHint=False))
    def triage_ticket(ticket_id: str) -> TriageOutput:
        """Classify a support ticket by category and priority and write a short
        summary. Use this when a user asks to sort, prioritize, or summarize a
        specific ticket. Requires the ticket ID (for example "T-10423").
        The triage is saved on the ticket."""
        actor = current_actor()
        try:
            r = use_cases.triage_ticket(actor, TriageTicketCommand(ticket_id))
        except TicketNotFound:
            raise ToolError(f"No ticket with ID {ticket_id!r}. "
                            "Ask the user to check the ID.")
        except NotAuthorized:
            raise ToolError("The current user may not triage this ticket.")
        except InvalidCommand as exc:
            raise ToolError(exc.public_message)
        except ModelUnavailable:
            raise ToolError("Triage is temporarily unavailable. "
                            "Try again later or ask a person to triage it.")
        return TriageOutput(**r.__dict__)

    return mcp
```

Compare the two adapters. The **use case call is identical**. Only the
translation on either side differs: path parameters versus tool arguments,
HTTP status codes versus tool errors, OpenAPI response models versus MCP
structured output.

!!! note "SDK versions"
    MCP SDKs evolve quickly. Treat the code above as illustrative of the
    structure and check your SDK's current API for tool annotations,
    structured output, and authentication helpers. Because the adapter is thin,
    an SDK upgrade is a small, local change — another benefit of the hexagon.

## Wiring both adapters in one composition root

Both adapters receive the *same* `UseCases` instance. They can run in one
process or as separate deployables built from the same core package.

```python
# main.py — one process serving REST at / and MCP at /mcp
import contextlib
from fastapi import FastAPI

from triage.bootstrap import build_use_cases, load_settings
from triage.adapters.inbound import rest_api, rest_errors, mcp_server, identity

settings = load_settings()
use_cases = build_use_cases(settings)

mcp = mcp_server.build_mcp(use_cases, identity.actor_from_mcp_token)


@contextlib.asynccontextmanager
async def lifespan(app: FastAPI):
    async with mcp.session_manager.run():
        yield


app = FastAPI(lifespan=lifespan)
rest_errors.install_error_handlers(app)
app.include_router(rest_api.build_router(use_cases, identity.actor_from_bearer))
app.mount("/mcp", mcp.streamable_http_app())
```

For a local assistant that launches the server as a subprocess, add a second
entry point that uses the stdio transport. It reuses `build_use_cases`
unchanged; only the identity source differs:

```python
# mcp_stdio.py — for local, single-user use
use_cases = build_use_cases(load_settings())
mcp = mcp_server.build_mcp(use_cases, identity.actor_from_local_config)
mcp.run()  # stdio transport
```

**One process or two?** Start with one when both channels share scaling,
release cadence, and network exposure. Split into separate deployables when
agent traffic has a different load profile, needs different rate limits, or
must be isolated for security reasons. The hexagon makes this a deployment
decision, not a rewrite.

## Identity and access control

Authentication is protocol-specific; authorization is not. Each adapter
authenticates the caller with its protocol's mechanism and produces the same
protocol-neutral `Actor`. The core then authorizes that actor the same way
for every channel. Chapter 06 covers this in detail: how to identify the
client application and give it its own tool list (layer 1), and how to
identify the user and determine their rights through OAuth on REST and MCP
(layer 2).

## Errors: one taxonomy, two mappings

Define errors once in the core and map them per adapter:

| Core outcome | REST | MCP |
| --- | --- | --- |
| Success | `200` with JSON body | Tool result with structured content |
| Needs human review (Chapter 13) | `200` with `needs_human_review: true` and a `review_id` (or `202` if the work is queued) | Tool result with `needs_human_review: true` and a `review_id`, described in the output schema so the agent knows not to act on it |
| `TicketNotFound` | `404` problem details | Tool result with `isError: true` and a message the model can act on |
| `NotAuthorized` | `403` | `isError: true`, no detail about the resource |
| `InvalidCommand` | `422` | `isError: true` naming the invalid field |
| `ModelUnavailable` | `503` with `Retry-After` | `isError: true`, suggesting retry later or human handoff |
| Not authenticated | `401` | HTTP `401` with `WWW-Authenticate` at the transport, before any MCP message is handled |

MCP distinguishes **protocol errors** (unknown tool, malformed request —
reported as JSON-RPC errors, usually by the SDK) from **tool execution errors**
(reported as a normal result with `isError: true`). Domain errors are tool
execution errors: the model sees them and can recover, for example by asking
the user for a correct ticket ID. Write those messages for a model reader:
specific, actionable, and free of internal details.

## Schemas: shared commands, channel-specific contracts

It is tempting to generate both the OpenAPI document and the MCP tool schema
from one model. Share the **command and result types** in the core, but give
each adapter its own **contract types**, as in the examples above
(`TriageResponse` and `TriageOutput`), because the two contracts have
different readers.

REST contracts are read by developers and code generators. They favor
stability, versioning, and resource-oriented naming. MCP tool contracts, on
the other hand, are read by a *model at runtime*. The tool name, the
description, the parameter descriptions, and the enum values directly affect
whether the model calls the right tool with the right arguments. These
contracts favor task-oriented naming and explanatory descriptions. They are
part of the prompt surface, so version and evaluate them as Chapter 10
describes for prompts.

Keep the adapter types thin mappings of the core types so they cannot drift
semantically, and add a test that fails if a core result gains a field neither
adapter exposes.

## Granularity: expose use cases, not endpoints

Do not auto-generate an MCP server from an existing REST API. A REST API often
exposes resources and CRUD operations (`GET /tickets/{id}`,
`PATCH /tickets/{id}`). An agent given those primitives must orchestrate
them correctly, and every intermediate step is a chance to go wrong or to
bypass a rule that only the UI enforced.

In a hexagonal application you already have a better unit: the use case.
Expose task-shaped use cases as tools (`triage_ticket`, `draft_reply`,
`request_refund`). Expose read-only lookups as tools or, where the client
should decide what to load into context, as MCP **resources**
(`ticket://T-10423`). Not every use case belongs in every channel; choosing the
set for each adapter, and for each client, is an explicit product and
security decision (Chapter 06).

Some tasks need several use cases in sequence. If that sequence must be exact,
make it a composite use case and expose it as one tool. If it needs judgment,
teach agents the workflow with a skill served by this same adapter
(Chapter 07).

## Consequential actions: confirmation belongs in the core

MCP tool annotations such as `readOnlyHint` and `destructiveHint` help a
client decide when to ask the user for confirmation. They are **hints**,
supplied by the server and not enforced by anyone. Hosts differ in how they
treat them, and a REST client sees none of them.

Make confirmation part of the use case instead. Split consequential actions
into *propose* and *confirm*:

```python
class ProposeRefund:     # safe: computes and stores a proposal
    def __call__(self, actor, cmd) -> RefundProposal: ...

class ConfirmRefund:     # consequential: requires a valid, unexpired proposal
    def __call__(self, actor, cmd: ConfirmRefundCommand) -> RefundReceipt: ...
```

The core checks that the proposal exists, belongs to the same user, has not
expired, and is within limits. The REST UI shows the proposal and calls
`confirm` when the human clicks. The MCP adapter can expose only
`propose_refund` to agents and leave confirmation to a human channel, or
expose both and rely on the host's confirmation prompt *in addition to* the
core's checks. The rule holds regardless of channel.

This is *confirmation* by the person who made the request. When a different
person must decide, for example because a limit was exceeded, use the
*approval* flow from Chapters 08 and 13 instead.

## Idempotency and retries

Agents retry. So do mobile clients on flaky networks. Support an idempotency
key on use cases with side effects and accept it from both channels: an
`Idempotency-Key` header for REST and a tool parameter (or request
metadata) for MCP. Require it from agent clients on consequential use cases
(Chapter 08). The core stores the key with the outcome and
returns the original result on repeat, so a retried tool call never refunds
twice.

## Limits and observability per channel

Apply rate limits and quotas per client *and* per actor in the driving
adapters (Chapter 08); agent traffic can be bursty and expensive because each tool call
may trigger a model call in a driven adapter. Tag every log line, metric, and
audit event with the channel. This answers operational questions such as
"what share of model spend is driven by agents?" without any change to the
core.

## Testing both doors

This section covers the tests specific to having two doors. Chapter 09
builds the complete test strategy around them.

The hexagon gives a clean test pyramid. At the base, **use case tests** run
the core with in-memory fakes for every driven port, including a fake model
that returns scripted proposals. They cover business rules, authorization, and
validation once, for all channels.

Above them, **adapter tests** check translation only. A REST test asserts
that `TicketNotFound` becomes a `404`; an MCP test asserts that it becomes
`isError: true` with a helpful message. Use the framework's test client and
the MCP SDK's in-memory client session for these.

What is specific to having two doors is the **channel parity test**. It runs
the same scenario table through both adapters and asserts equivalent
outcomes, so if a rule is accidentally implemented in only one adapter, the
test fails:

```python
SCENARIOS = [
    ("T-1", "agent-with-scope", "ok"),
    ("T-1", "agent-without-scope", "not_authorized"),
    ("T-404", "agent-with-scope", "not_found"),
]

@pytest.mark.parametrize("ticket, actor, expected", SCENARIOS)
def test_rest_and_mcp_agree(ticket, actor, expected, rest_client, mcp_client):
    assert outcome_of(rest_client.triage(ticket, as_=actor)) == expected
    assert outcome_of(mcp_client.call_tool("triage_ticket", ticket, as_=actor)) == expected
```

At the top of the pyramid sits **tool-use evaluation**, which checks that real
models select the right tool and arguments from the descriptions you wrote.
It belongs with the evaluation practices in Chapter 11, because tool
descriptions are prompts.

## Anti-patterns

A few designs look attractive and cause trouble later.

**An MCP server that calls your own REST API** works, but it is an adapter
driving another adapter. It brings double authentication, double
serialization, lost domain errors (everything becomes an HTTP status that has
to be re-interpreted), and a constant temptation to forward tokens. Call the
use case directly. A REST-wrapping MCP bridge is acceptable only for a
third-party API whose core you do not own.

**Business rules in tool descriptions** are not rules. "Never triage tickets
from VIP customers" in a docstring is a suggestion to a model, not a control;
put the rule in the core. In the same way, **a separate "AI service" with
its own copy of the logic** is a trap. If the agent channel has its own
implementation of triage, the two will diverge, and only one of them will be
evaluated.

**Identity in arguments** is covered in Chapter 06, but it bears repeating:
never let a tool parameter say who the user is. Finally, avoid **one giant
`execute` tool** that accepts free-form instructions. It hides intent from
authorization, auditing, and evaluation. The rule is simple: one use case,
one tool.

## Checklist

- [ ] REST and MCP adapters call the same input ports with the same command
  types.
- [ ] Neither adapter contains business rules, data access, or model calls.
- [ ] Both adapters produce the same `Actor` type; identity never comes from
  arguments.
- [ ] Domain errors are mapped centrally per adapter, and MCP error messages
  are written for a model reader.
- [ ] The set of use cases exposed via MCP is an explicit, reviewed decision.
- [ ] Access control follows Chapter 06: client profiles (layer 1) and user
  identity and rights (layer 2) apply identically to both adapters.
- [ ] Consequential actions are confirmed in the core, not only by tool
  annotations or UI.
- [ ] Idempotency, rate limits, and channel tagging apply to both adapters.
- [ ] Channel parity tests run in CI.
