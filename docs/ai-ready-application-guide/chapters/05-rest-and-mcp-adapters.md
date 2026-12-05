# 05 — One core, two doors: REST and MCP

!!! abstract "In short"
    - REST and MCP are two doors into the same building. Both are thin
      adapters that call the same use cases.
    - An adapter only translates: it checks who is calling, turns the request
      into a command, calls the use case, and turns the outcome into a
      response.
    - Expose task-shaped use cases as MCP tools. Do not generate an MCP server
      from an existing REST API.
    - Confirmation of risky actions, idempotency, and limits belong in the
      core, so they hold on both doors.
    - Long-running work is one job in the core. REST exposes it by
      convention, with `202` and a status resource; MCP through its Tasks
      extension, where the server decides per request.

Most AI-ready applications now serve two kinds of clients. Ordinary software,
such as web front ends, mobile apps, and partner systems, calls a REST API. AI
agents and assistants call *tools* through the
[Model Context Protocol (MCP)](https://modelcontextprotocol.io). An MCP tool
is an operation with a name, a description written for a model, and an input
schema.

This chapter shows how both protocols can call **the same use cases**. A rule,
a permission check, or a validation step is then written once and enforced on
both doors.

## Both are driving adapters

In hexagonal terms, REST and MCP are the same kind of thing: a driving adapter
that translates an outside protocol into a call to a use case. Neither one is
"the real API" with the other bolted on.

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

If an adapter does anything else, such as checking a business rule, querying
the database, or calling the model, then logic has leaked out of the core. The
other adapter will not have that logic, and the two doors will behave
differently.

The next two sections show both adapters for the triage use case from
Chapter 04. Look for the line that calls the use case: it is the same in
both.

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

Errors from the core are mapped to HTTP status codes in one central place,
not in every endpoint:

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

The MCP adapter offers the same use case as a **tool**. The example uses
`FastMCP` from the official Python SDK; the structure is the same in other
SDKs. Note that the descriptions are written for a model: they say when to
use the tool and what to do with the result.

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

Compare the two adapters. The **call to the use case is identical**. Only the
translation around it differs:

| | REST | MCP |
| --- | --- | --- |
| Input | Path parameter | Tool argument |
| Errors | HTTP status codes | Tool errors with a message for the model |
| Output | Response model in the OpenAPI document | Structured tool output |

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

Some AI assistants run on the user's own computer and start the MCP server as
a local program. They talk to it through standard input and output, the
*stdio* transport, instead of over the network. For them, add a second entry
point. It reuses `build_use_cases` unchanged; only the source of the user's
identity differs:

```python
# mcp_stdio.py — for local, single-user use
use_cases = build_use_cases(load_settings())
mcp = mcp_server.build_mcp(use_cases, identity.actor_from_local_config)
mcp.run()  # stdio transport
```

**One process or two?** Start with one process when both channels scale
together, are released together, and are exposed to the same network. Split
them when agent traffic behaves differently, needs different rate limits, or
must be isolated for security. The hexagon makes this a deployment decision,
not a rewrite.

## Identity and access control

*Authentication* (checking who is calling) differs by protocol.
*Authorization* (deciding what they may do) does not. Each adapter checks the
caller's credentials in its own protocol's way and produces the same
`Actor`. The core then decides what that actor may do, the same way for every
channel. Chapter 06 covers this in detail: how to identify the client
application and give it its own list of tools, and how to identify the user
and determine their rights.

## Errors: one set of outcomes, two translations

Define the possible outcomes once, in the core, and translate them in each
adapter:

| Core outcome | REST | MCP |
| --- | --- | --- |
| Success | `200` with JSON body | Tool result with structured content |
| Needs human review (Chapter 13) | `200` with `needs_human_review: true` and a `review_id` (or `202` if the work is queued) | Tool result with `needs_human_review: true` and a `review_id`, described in the output schema so the agent knows not to act on it |
| `TicketNotFound` | `404` problem details | Tool result with `isError: true` and a message the model can act on |
| `NotAuthorized` | `403` | `isError: true`, no detail about the resource |
| `InvalidCommand` | `422` | `isError: true` naming the invalid field |
| `ModelUnavailable` | `503` with `Retry-After` | `isError: true`, suggesting retry later or human handoff |
| Not authenticated | `401` | HTTP `401` with `WWW-Authenticate` at the transport, before any MCP message is handled |

MCP has two kinds of errors. **Protocol errors**, such as an unknown tool or a
malformed request, are usually reported by the SDK. **Tool errors** come back
as a normal result marked `isError: true`. Errors from the core are tool
errors. The model reads them and can recover, for example by asking the user
for the correct ticket ID. So write these messages for a model: specific,
saying what to do next, and free of internal details.

## Schemas: shared commands, separate contracts

It is tempting to generate both the OpenAPI document and the MCP tool schema
from one model. Instead, share the **command and result types** in the core,
but give each adapter its own **contract types**, as in the examples above
(`TriageResponse` and `TriageOutput`). The two contracts have different
readers.

REST contracts are read by developers and code generators. They value
stability, versioning, and names based on resources. MCP tool contracts are
read by *a model, while it is working*. The tool name, the descriptions, and
the allowed values decide whether the model calls the right tool with the
right arguments. These contracts value names based on tasks and descriptions
that explain. In effect they are prompts, so version and evaluate them like
prompts (Chapter 10).

Keep the adapter types as thin copies of the core types, so their meaning
cannot drift apart. Add a test that fails if a core result gains a field that
neither adapter exposes.

## Granularity: expose use cases, not endpoints

Do not generate an MCP server automatically from an existing REST API. REST
APIs often expose resources and basic create, read, update, and delete
operations, such as `GET /tickets/{id}` and `PATCH /tickets/{id}`. An agent
given only these building blocks has to combine them correctly. Every step in
between is a chance to make a mistake, or to skip a rule that only the UI
enforced.

A hexagonal application already has a better unit: the use case. Expose
task-shaped use cases as tools, such as `triage_ticket`, `draft_reply`, and
`request_refund`. Expose read-only lookups either as tools or as MCP
**resources** (`ticket://T-10423`); resources let the client decide what to
load. Not every use case belongs on every door. Choosing which ones each
adapter and each client gets is a deliberate product and security decision
(Chapter 06).

Some tasks need several use cases in sequence. If that sequence must be exact,
make it a composite use case and expose it as one tool. If it needs judgment,
teach agents the workflow with a skill served by this same adapter
(Chapter 07).

## Consequential actions: confirmation belongs in the core

MCP tool annotations such as `readOnlyHint` and `destructiveHint` help an AI
application decide when to ask the user "are you sure?". But they are only
**hints**. Nobody enforces them, AI applications treat them differently, and
a REST client never sees them.

Make confirmation part of the use case instead, by splitting each
consequential action into two steps, *propose* and *confirm*:

```python
class ProposeRefund:     # safe: computes and stores a proposal
    def __call__(self, actor, cmd) -> RefundProposal: ...

class ConfirmRefund:     # consequential: requires a valid, unexpired proposal
    def __call__(self, actor, cmd: ConfirmRefundCommand) -> RefundReceipt: ...
```

Before it confirms, the core checks that the proposal exists, belongs to the
same user, has not expired, and is within limits. In the web UI, the user
sees the proposal and clicks to confirm. On MCP you have two options. You can
offer agents only `propose_refund` and leave confirmation to a person in the
UI. Or you can offer both tools and let the AI application ask the user, *in
addition to* the core's checks. Either way, the rule holds on every channel.

This is *confirmation* by the person who made the request. When a different
person must decide, for example because a limit was exceeded, use the
*approval* flow from Chapters 08 and 13 instead.

## Idempotency and retries

Agents retry. So do mobile apps on unreliable networks. A retried request
must not refund twice. The standard solution is an *idempotency key*: a
unique value the client sends with the request, and sends again unchanged
when it retries. The core stores each key with its outcome and, when the same
key comes back, returns the stored result instead of acting again.

Accept the key on both doors: as an `Idempotency-Key` header on REST, and as a
tool parameter (or request metadata) on MCP. Require it from agent clients for
consequential use cases (Chapter 08).

## Long-running work: REST jobs and MCP tasks

Some use cases take longer than a request should wait: triaging a batch of 50
tickets, building a report over a year of data, or anything that is held for
approval. Both protocols have a way to say "accepted, check back later", but
the two work quite differently. Chapter 08 shows how the core runs such work
as a `Job`. This section compares how the two adapters expose it.

**On REST, it is a convention.** The usual pattern, described for example in
[REST API design for long-running tasks](https://restfulapi.net/rest-api-design-for-long-running-tasks/),
works like this. The client posts the request. The server answers
`202 Accepted`, with a `Location` header that points to a new status
resource. The client polls that resource with `GET`, and it reports the
current state and, if you like, the progress. When the work is done, the
status resource contains the result or links to it. A `DELETE` on the status
resource cancels the job.

```text
POST /triage-batches   Idempotency-Key: 4b1e9c…   {"ticket_ids": [50 IDs]}
  → 202 Accepted       Location: /jobs/J-981   Retry-After: 5
GET /jobs/J-981
  → 200 {"status": "working", "progress": {"done": 12, "total": 50}}
GET /jobs/J-981
  → 200 {"status": "completed",
         "result": {"triaged": 48, "held_for_review": 2}}
```

Everything beyond this skeleton is up to you: the names of the states, the
fields, where the result lives, how long the status resource stays, and
whether clients can be notified instead of polling. So write the states down
in the contract, and include the unhappy ones, `failed` and `cancelled`, not
only the path where everything works. Report a failure as problem details
inside the status resource.

**On MCP, it is part of the protocol.** The
[Tasks extension](https://modelcontextprotocol.io/extensions/tasks/overview)
(`io.modelcontextprotocol/tasks`) standardizes the same idea. A client that
supports tasks says so with its requests. The server can then answer a
`tools/call` with a task instead of the result: a task ID, the initial state,
a suggested polling interval (`pollIntervalMs`), and a lifetime (`ttlMs`). The
client polls with `tasks/get` until the task reaches a final state. The states
are fixed: `working`, `input_required`, `completed`, `failed`, and
`cancelled`. The last three are final and never change. A completed task
carries the same result the tool would have returned directly.

The two patterns differ in more than names:

**Who decides.** On REST, the decision is made when the API is designed. The
contract says that `POST /triage-batches` returns `202`, and every client is
written for it. On MCP, the server decides for each request. The same
`triage_tickets` tool can answer directly for three tickets and start a task
for three hundred, and the tool looks the same to the model either way. But
the server may return a task only to a client that has declared support for
the extension, and support in AI applications still varies.

**Who waits.** On REST, the client's own code polls, written by a developer
who read the documentation. On MCP, the AI application polls, and it can hand
the model the final result as if the call had returned directly. That spares
the model from calling a status tool in a loop, which costs tokens and
invites mistakes.

**Asking for input along the way.** MCP has a state for this,
`input_required`. The task then lists what it needs, for example a question
for the user, and the client answers with `tasks/update`. REST has no
standard for this; you would add a state and an endpoint for the answer
yourself. Either way, use this only for input from the person who made the
request. Approval by someone else goes through the approval flow
(Chapters 08 and 13), never through the agent that is waiting for the result.

**Notifications.** Both default to polling. On REST, push is your own
design, such as webhooks, Server-Sent Events, or a message topic. MCP defines
it: a client that subscribes with `subscriptions/listen` receives
`notifications/tasks` messages that carry the full task state.

**Cancellation.** `DELETE` on REST and `tasks/cancel` on MCP both *ask* for
a cancel, but the work may already be finished. The MCP extension says so
explicitly: a canceled task may still end as `completed` or `failed`. Treat a
REST cancel the same way, and let the core decide what a late cancel means
(Chapter 08).

| | REST (convention) | MCP (Tasks extension) |
| --- | --- | --- |
| Defined by | Your API contract | The protocol extension |
| Who decides that the work runs in the background | The API design, per endpoint | The server, per request, only for clients that declared support |
| Start | `202 Accepted` with `Location` | `tools/call` returns a task with a `taskId` |
| Check progress | `GET` on the status resource | `tasks/get` |
| Pace of polling | `Retry-After` | `pollIntervalMs` |
| States | Your own; document them | `working`, `input_required`, `completed`, `failed`, `cancelled` |
| Result | In the status resource, or linked from it | In the completed task: the tool's normal result |
| Input along the way | Not standardized | `input_required`, answered with `tasks/update` |
| Push instead of polling | Your own: webhooks, Server-Sent Events, a message topic | Opt-in `notifications/tasks` |
| Cancel | `DELETE` on the status resource | `tasks/cancel`, which the server may not honor |
| Lifetime | Your own; afterwards `404` or `410 Gone` | `ttlMs` in the task |

Behind both doors stands the same `Job` in the core, and the adapters only
translate. Four rules keep the two doors consistent:

1. **Use the MCP states on REST, too.** Then both adapters translate the same
   core states, and the channel parity tests later in this chapter can compare
   them.
2. **Make the start idempotent.** A retried `POST` or `tools/call` with the
   same idempotency key returns the existing job instead of starting a second
   one.
3. **Bind every job to the actor who started it.** A job ID is not a
   credential. On every status, result, and cancel call, on both doors, the
   core checks that this actor may see this job. Otherwise anyone who guesses
   or overhears an ID can read the result: broken object-level authorization
   (Chapter 12).
4. **Have a fallback for MCP clients without task support.** Either finish
   the work within the call, or offer such clients two ordinary tools backed
   by the same job: `start_triage_batch`, which returns a job ID, and
   `get_job_status`. Say in the descriptions how long the model should wait
   before checking again.

## Limits and observability per channel

Agent traffic can arrive in bursts, and it can be expensive, because each tool
call may start a model call. Apply rate limits and quotas per client *and* per
user in the driving adapters (Chapter 08). Tag every log line, metric, and
audit event with the channel. You can then answer questions such as "what
share of our model spending comes from agents?" without changing the core.

## Testing both doors

This section covers the tests specific to having two doors. Chapter 09
builds the complete test strategy around them.

The hexagon gives a clean set of test layers:

1. **Use case tests** run the core with in-memory fakes for every driven
   port, including a fake model that returns prepared proposals. They cover
   business rules, authorization, and validation once, for all channels.
2. **Adapter tests** check translation only. A REST test checks that
   `TicketNotFound` becomes a `404`; an MCP test checks that it becomes
   `isError: true` with a helpful message.
3. **Channel parity tests** are what having two doors adds. They run the same
   table of scenarios through both adapters and check that the outcomes
   match. If a rule was accidentally built into only one adapter, the test
   fails:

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

On top of these comes **tool-use evaluation**: checking that real models pick
the right tool and arguments from the descriptions you wrote. Tool
descriptions are prompts, so this belongs with the evaluation practices in
Chapter 11.

## Anti-patterns

A few designs look attractive but cause trouble later.

**An MCP server that calls your own REST API.** It works, but it is one
adapter driving another. Every request is authenticated twice and converted
twice. Errors from the core get lost, because everything becomes an HTTP
status that must be interpreted again. And there is a constant temptation to
forward the user's token. Call the use case directly instead. Wrapping a REST
API in an MCP server is acceptable only for a third-party API whose core you
do not own.

**Business rules in tool descriptions.** "Never triage tickets from VIP
customers" in a tool description is a suggestion to a model, not a control.
Put the rule in the core.

**A separate "AI service" with its own copy of the logic.** If the agent
channel has its own implementation of triage, the two versions will drift
apart, and only one of them will be evaluated.

**Identity in arguments.** Never let a tool parameter say who the user is
(Chapter 06).

**One giant `execute` tool** that accepts free-form instructions. It hides
what the caller wants from authorization, auditing, and evaluation. The rule
is simple: one use case, one tool.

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
- [ ] Long-running use cases run as one core job, exposed as `202` and a
  status resource on REST and as tasks on MCP, with the same states, bound
  to the actor who started them, and with a fallback for MCP clients without
  task support.
- [ ] Channel parity tests run in CI.
