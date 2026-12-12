# Designing MCP Servers

This book is for developers and architects who build an MCP server: the
program through which AI agents use a product, a company's data, or a tool
on someone's own computer. It explains what to consider before the first
line of code, while designing the tools, while securing and running the
server, and as it changes over time.

An MCP server looks simple. An SDK turns a Python function into a tool in a
few lines, and a demo works within an hour. The hard questions come after
the demo:

- Will a model pick the right tool from its description alone?
- How many tokens do the tool list and the answers cost the calling model,
  in every conversation?
- How does an agent learn a workflow that takes ten calls, not one?
- What happens to a job that runs for twenty minutes?
- What happens when thousands of agents call the same tool at once?
- Can a stranger's AI assistant log in, with exactly the user's permissions?
- What stops a malicious document from turning the server against its user?
- Will next year's change break the agents that rely on the server today?

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](designing-mcp-servers.pdf){ .md-button .md-button--primary }

</div>

## The idea in one picture

The book makes one central argument: **an MCP server is a user interface
for a model.** Its main reader is not a programmer who studies the
documentation once. It is a model that reads the server's tool list again
in every conversation, has nothing else to go on, and acts on what it reads.

```mermaid
flowchart LR
    U[User]
    subgraph Host["Host: the AI application"]
        M[Model]
        C1[MCP client]
        C2[MCP client]
    end
    subgraph S["Your MCP server"]
        T[Tools]
        SK[Skills]
        R[Resources]
        P[Prompts]
    end
    O[Other MCP servers]
    B[(Systems behind<br/>your server)]
    U <--> M
    M <--> C1
    M <--> C2
    C1 <-- MCP --> S
    C2 <-- MCP --> O
    S --> B
```

The *host* is the AI application a person works with, such as a desktop
assistant, an IDE, or a chat app. It holds one MCP *client* for each server
it connects to, and it puts the tools of all those servers in front of the
same model. Your server's tools compete with the tools of servers you have
never seen.

Here is a tool, written with the official MCP Python SDK:

```python
@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def find_my_tickets(
    state: Annotated[
        Literal["open", "waiting_for_customer", "resolved"],
        Field(description="Only tickets in this state."),
    ] = "open",
    limit: Annotated[int, Field(ge=1, le=50)] = 10,
) -> list[TicketSummary]:
    """List the current user's support tickets, newest first.

    Use this when the user asks about their tickets in general. To read one
    ticket in full, use get_ticket with its number instead.
    """
```

And here is what the model gets to see of it (shortened: the output schema
and some generated fields are left out):

```json
{
  "name": "find_my_tickets",
  "description": "List the current user's support tickets, newest first.\n\nUse this when the user asks about their tickets in general. To read one\nticket in full, use get_ticket with its number instead.\n",
  "inputSchema": {
    "type": "object",
    "properties": {
      "state": {
        "type": "string",
        "enum": ["open", "waiting_for_customer", "resolved"],
        "default": "open",
        "description": "Only tickets in this state."
      },
      "limit": {"type": "integer", "minimum": 1, "maximum": 50, "default": 10}
    }
  },
  "annotations": {"readOnlyHint": true}
}
```

The function name becomes the tool's name, the docstring its description,
and the type hints its schema. The model sees nothing else: not the code,
not the README, not the ticket system's documentation. The docstring is no
longer a comment for programmers. It is the instruction a model acts on.

A tool explains one step. Real work takes many: find the ticket, read the
customer's contract, check for a known outage, and only then reply. A
*skill* teaches the model such a workflow, written in plain language and
served by the same server. And some steps take longer than anyone wants to
wait for an answer; for those, the server hands out a *task* that the host
checks on later. Tools, skills, and tasks together make up what the model
learns about your system.

### Four readers, and one you did not invite

Everything an MCP server sends is read by someone, and each reader needs
something different.

| Reader | Reads | Needs | Chapters |
| --- | --- | --- | --- |
| The model | Names, descriptions, schemas, results, errors, and skills | To choose the right tool, follow the right workflow, and use the answer, with nothing else to go on, and without filling its context | 03–08, 14, 16 |
| The host | Discovery, capabilities, caching hints, task states, signals to slow down, and metadata | A server that follows the protocol and says honestly what it offers | 09, 10, 13, 17, 19 |
| The user | Consent screens, questions, skill approvals, and what the assistant reports | To stay in control: approve what matters, and never gain or lose rights through an assistant | 07, 08, 11 |
| The operator | Traces, metrics, and logs | To see what agents do, limit them, and change the server without breaking them | 13, 15, 17, 18 |

The fifth reader is an attacker. They write content that your server
returns to the model, such as a ticket or a log file, or they run a server
next to yours in the same host. The model cannot tell their text from
yours. Chapter 12 is about this reader.

Three consequences run through the book:

1. **Design for the model.** Names, descriptions, schemas, results, errors,
   and skills are the model's only guide (Parts II and III).
2. **Do not trust the model.** The server checks permissions and rules on
   every call, whatever the model was told or believes (Part IV).
3. **Test with the model.** Whether a tool or a skill is usable shows only
   when a model tries to use it (Part V).

## The protocol revision in this book

The book follows MCP revision **2026-07-28**, the current revision at the
time of writing. It changed more for server authors than any revision before
it:

- The protocol is stateless. There is no handshake and no session. Every
  request carries the protocol version and the client's capabilities, so
  any instance of a server can answer any request.
- A server describes itself through the `server/discover` request.
- A server no longer sends requests to the client. When it needs something
  from the user, such as a missing value or a confirmation, it answers with
  an *input-required result*, and the client repeats the request with the
  answers.
- Lists of tools, resources, and prompts no longer depend on a session, and
  carry hints for how long a client may cache them.
- Tasks, MCP Apps, and Skills are *extensions* rather than part of the core
  protocol. Roots, Sampling, and Logging are deprecated.

Many hosts will speak the previous revision, 2025-11-25, for some time. The
Python SDK answers both from the same server. Where the older revision
behaves differently in a way that matters for your design, the book says so.
Chapter 17 covers supporting several revisions at once.

Two extensions get a chapter of their own, because they change what a
server can offer beyond a single tool call:

| Extension | What it adds | Status at the time of writing |
| --- | --- | --- |
| [Skills](https://modelcontextprotocol.io/extensions/skills/overview) (`io.modelcontextprotocol/skills`) | Workflows written for the model, which the host loads only when needed and the user approves | In beta; supported partly by a few hosts (Chapter 08) |
| [Tasks](https://modelcontextprotocol.io/extensions/tasks/overview) (`io.modelcontextprotocol/tasks`) | Long-running requests that the host checks on, answers questions for, and cancels later | In beta, on its way into the core protocol; supported by very few hosts (Chapter 09) |

Because support in hosts is still thin, both chapters also cover what to
offer hosts that do not support the extension yet.

## Remote and local servers

Almost every decision in this book comes out differently for a remote
server used by many people and for a local server used by one. Chapter 02
explains how to choose; the chapters after it treat both kinds wherever they
differ.

| | Remote server | Local server |
| --- | --- | --- |
| Runs | On the provider's infrastructure, often behind an API gateway | On the user's own computer, started by their AI application |
| Transport | Streamable HTTP | stdio |
| Users | Many, often from different organizations | One: the person who installed it |
| Identity | OAuth, through an identity provider | The user's own account on the computer; credentials from the environment |
| Main risks | Wrong permissions, one customer's data reaching another, agent-scale traffic | Instructions hidden in local files, reading files it should not, running commands |
| Reaches users through | Registries and the hosts' connector settings | A package the user installs in one step |

## Code in this book

The book explains ideas, not one application. It has no running example:
each code sample is short, stands on its own, and shows the idea in the
text around it.

The code samples are written in **Python**, with the official
[MCP Python SDK](https://github.com/modelcontextprotocol/python-sdk),
version 2. That version speaks the 2026-07-28 revision and still answers
clients of older revisions. The samples are tested against version 2.3 of
the SDK. Where the protocol itself matters more than the code, the book also
shows the JSON that goes over the wire, because that is what the host and
the model see, whatever language the server is written in.

| Concern | Choice | Discussed alternative |
| --- | --- | --- |
| Language | Python 3.12 or later | — |
| MCP library | The official MCP Python SDK, version 2, with its `MCPServer` class | The SDK's low-level `Server` class |
| Skills and Tasks | Built on the SDK's extension interface, because version 2.3 has neither extension built in | The SDK's own support, once your version has it |
| Web server for the remote server | The SDK's ASGI app, mounted in Starlette and served with Uvicorn | FastAPI |
| Data and schemas | Pydantic models and type hints, from which the SDK generates JSON Schema | Typed dictionaries, dataclasses |
| Authorization | The SDK's resource-server support, with the company's OpenID Connect identity provider as authorization server | — |
| Tests | pytest with the SDK's in-memory client; the MCP Inspector for trying a server by hand | — |
| Evaluation | A small Python harness that gives a model the server's tools and skills and a task, and checks the outcome | — |
| Observability | OpenTelemetry | — |
| Packaging | A container image for a remote server; an MCP Bundle for a local server | Installing from PyPI with `uvx` |

!!! note "SDK versions"
    MCP SDKs change quickly. Version 2 of the Python SDK renamed the
    high-level class from `FastMCP` to `MCPServer`, and older articles and
    examples still use the old name. Check the
    [SDK documentation](https://py.sdk.modelcontextprotocol.io/) for the
    version you use.

## How this book relates to the AI-Ready Application Guide

The [AI-Ready Application Guide](../ai-ready-application-guide/index.md)
treats an MCP server as one door into an application, next to its REST API.
This book treats the server as a product in its own right. It links instead
of repeating: where the guide covers a topic in depth, this book adds what
is specific to MCP and points there.

| Topic | In this book | In the AI-Ready Application Guide |
| --- | --- | --- |
| Where the server sits in an application | In brief (02) | In depth: hexagonal architecture, MCP as a thin adapter (04, 05) |
| Tools, schemas, and results designed for models | In depth (04–06) | Granularity and errors, in brief (05) |
| Workflows for agents | The Skills extension from the server's side: serving, versioning, approval, fallbacks (08) | When a workflow is a skill and when a use case, and skills per actor (07) |
| Long-running work | The Tasks extension from the server's side: states, storage, input, cancellation (09) | REST jobs and MCP tasks over the same core (05, 08) |
| Which client sees which tools, and what each user may do | MCP authorization from the server's side (11) | In depth: client profiles and user rights (06) |
| Attacks | The attacks an MCP server author must plan for (12) | All attacks on REST and MCP, and defense in depth (12) |
| Managing load: limits, budgets, and off switches | From the MCP server's side: MCP-aware gateways, signals that agents and hosts understand, task polling, and caching hints (13) | In depth, for REST and MCP over the same core (08) |
| Token costs the server causes in the calling model | In depth: what the server adds to every conversation, and how to measure and reduce it (14) | Not covered; its budgets count the application's own model calls (08) |
| Testing | Protocol tests, contract tests, and evaluation with models (15, 16) | The test pyramid for REST and MCP (09) |

## Who should read what

| If you are… | Start with |
| --- | --- |
| About to build your first MCP server | Part I, then Part II |
| Turning an existing API into an MCP server | Chapters 02, 04, and 06 |
| Teaching agents your workflows | Chapters 03 and 08 |
| Offering work that takes minutes or hours | Chapters 07 and 09 |
| Responsible for security | Chapters 11 and 12 |
| Expecting heavy agent traffic | Chapters 10 and 13 |
| Keeping down what your server costs its users in tokens | Chapters 04, 06, and 14 |
| Running a server in production | Chapters 10, 13, 17, and 18 |
| Publishing a server for others to install | Chapters 17 and 19 |
| Reviewing a server that already exists | The checklist (20), then the chapters behind any gaps |

Every chapter opens with a short summary, so you can decide quickly whether
to read on. Unfamiliar terms are explained in the [glossary](glossary.md).

<div class="web-only" markdown>

You can also hover over an abbreviation such as MCP or SSE to see what it
stands for.

</div>

## What is in the book

### Part I: Decide what to build

- [01 — What an MCP server is for](chapters/01-what-an-mcp-server-is-for.md):
  hosts, clients, and servers; what a server sees and what it does not; who
  reads what it sends; how the stateless protocol works; and when a REST
  API, a command-line tool, or a skill on its own is the better answer.
- [02 — Scope and shape](chapters/02-scope-and-shape.md): starting from the
  goals users want agents to reach; a tool for each goal rather than for
  each endpoint; wrapping an existing API; one server or several; local,
  remote, or both; who owns and runs the server; and a one-page brief.

### Part II: Design what the model sees

- [03 — Tools, resources, prompts, and extensions](chapters/03-tools-resources-prompts-and-extensions.md): which building block
  fits which need, and who controls each: the model, the host, or the user.
  MCP Apps for interactive views, where skills and tasks fit, and the
  deprecated features not to build on.
- [04 — Designing tools](chapters/04-designing-tools.md): tools for user goals instead of endpoints, and
  how coarse or fine each should be; how many tools a model can handle;
  names that stay clear among other servers' tools; descriptions that say
  when, and when not, to use a tool; server instructions; and annotations as
  hints, not guarantees.
- [05 — Input schemas](chapters/05-input-schemas.md): few required parameters, enumerations, and
  defaults; identifiers the model can actually get hold of; validation with
  messages the model can act on; and parameters mirrored into headers for
  gateways.
- [06 — Results and errors](chapters/06-results-and-errors.md): text and structured content, output schemas,
  how much to return, pagination and truncation, resource links instead of
  large embedded content, marking content that comes from others, and errors
  that tell the model what to do next.

### Part III: Beyond a single call

- [07 — State and input across calls](chapters/07-state-and-input-across-calls.md): handles instead of sessions for
  work that spans several calls; asking the user for a missing value or a
  confirmation with input-required results, in form mode or URL mode; and
  protecting the state of an unfinished request while the client holds it.
- [08 — Skills](chapters/08-skills.md): when a workflow belongs in a skill, and when in a tool;
  writing a skill for your own tools; serving it with `skills/list`,
  `skills/get`, and `resources/read`; manifests and checksums built with
  each release, because every change makes users approve the skill again;
  different skills for different users; fallbacks for hosts without the
  extension; and tests that keep skills and tools in step.
- [09 — Long-running work and tasks](chapters/09-long-running-work-and-tasks.md): progress and cancellation for slow
  calls; when to answer with a task instead; creating the task durably
  before answering, and only for clients that declared support; task
  states, polling hints, and lifetime; questions along the way with
  `tasks/update`; cancellation that may come too late; task IDs bound to the
  user who started them; tasks in a stateless server with several
  instances; and what to offer clients without the extension.

### Part IV: Run it safely

- [10 — Transports, state, and scale](chapters/10-transports-state-and-scale.md): stdio and Streamable HTTP; a
  stateless server behind a load balancer and a gateway; discovery; caching
  hints; subscriptions to changes; and the rules a local server must follow.
- [11 — Authorization](chapters/11-authorization.md): when a server needs it; the server as an OAuth
  resource server; protected resource metadata; checking that a token was
  issued for this server; client registration with Client ID Metadata
  Documents; scopes and asking for more consent later; callers without a
  user, through client credentials; enterprise-managed authorization; and
  why a server never passes a token on.
- [12 — Security](chapters/12-security.md): the attacks an MCP server author must plan for, and the
  defense for each: instructions hidden in the server's own results, tool
  poisoning and rug pulls, skills as a way to smuggle in instructions, the
  confused deputy, server-side request forgery, command and path injection
  in local servers, and DNS rebinding.
- [13 — Managing load](chapters/13-managing-load.md): why agent traffic is different: callers that
  never tire, work in parallel, and retry in loops. Where each control
  belongs: the gateway, the server, or the systems behind it. Rate limits,
  concurrency limits, and budgets per user, client, and tenant, weighted by
  what each tool costs; signals that make agents and hosts slow down; tools,
  result sizes, caching hints, and task polling designed to cause less load;
  timeouts and circuit breakers that protect the systems behind the server;
  shedding load when the server is overloaded; off switches; and keeping a
  local server from overloading the user's own computer.
- [14 — Token costs](chapters/14-token-costs.md): what a server costs the calling model before any
  tool is called: the tool definitions, server instructions, and skill
  descriptions that the host puts in front of the model on every turn. What
  each call adds: results, errors that lead to retries, and workflows that
  take more calls than they need. Measuring tokens per tool and per task,
  across models; tool lists that stay stable, so the host's prompt cache
  can reuse them; text and structured content that do not say everything
  twice; resource links, pagination, and short answers by default with
  details on request; skills and hosts that load tool definitions only when
  needed; and a token budget for every result.

### Part V: Ship and evolve

- [15 — Testing](chapters/15-testing.md): protocol tests, the tool list and the skill manifests as
  contracts under test, tests over the in-memory client and over real
  transports, compatibility with several hosts and protocol revisions,
  security tests, and load tests that behave like agents.
- [16 — Evaluating with models](chapters/16-evaluating-with-models.md): measuring whether models pick the right
  tool, pass the right arguments, follow a skill, and finish the task, at
  what cost in tokens, across models and hosts; and treating descriptions
  and skills as code that needs regression tests.
- [17 — Versioning and change](chapters/17-versioning-and-change.md): supporting several protocol revisions;
  adding, changing, and retiring tools and skills without breaking agents;
  telling clients about changes; and following the protocol's own
  deprecations and extensions.
- [18 — Operations](chapters/18-operations.md): traces from host to server and beyond, metrics per
  tool and per task, including the size of results in tokens, logs without
  personal data, alerts on load and limits, and handling incidents.
- [19 — Distribution and discovery](chapters/19-distribution-and-discovery.md): server metadata, the MCP Registry and
  company registries, server cards, bundles for local servers, documentation
  for the people who install a server, and the signals that make a server
  trustworthy.

### Reference

- [20 — Checklist](chapters/20-checklist.md): the whole book as a checklist for design reviews and
  releases.
- [Glossary](glossary.md): the terms used in this book, in plain words.

## Three rules to remember

1. Write every name, description, skill, and message for a model that has
   nothing else to go on.
2. Enforce in code what must hold. A description, an annotation, a skill,
   or an instruction to the model is never a security control.
3. Treat everything the server publishes — its tools, schemas, skills, and
   results — as a contract that agents depend on, and change it as carefully
   as a public API.

## Keep the book current

MCP changes quickly. New protocol revisions appear about twice a year, and
extensions move from experimental to stable, or into the core protocol. Each
chapter names the revision and the extension status it relies on. Before you
rely on a detail, check the
[specification's changelog](https://modelcontextprotocol.io/specification/2026-07-28/changelog),
the [overview of extensions](https://modelcontextprotocol.io/extensions/overview),
and the [client support matrix](https://modelcontextprotocol.io/extensions/client-matrix).
