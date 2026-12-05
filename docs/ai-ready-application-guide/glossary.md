# Glossary

Short explanations of the terms this guide uses. The chapter named at the end
of an entry explains the term in depth.

Access token
:   A short-lived credential that a client sends with each request to show
    that it may act for a user. An authorization server issues it after the
    user logs in. ([Chapter 06](chapters/06-access-control.md))

Actor
:   The guide's name for "who is making this call": the user, their tenant,
    the client application, the permissions the user granted to that client,
    and the channel. Every driving adapter builds an `Actor`, and the core
    decides what it may do. ([Chapter 06](chapters/06-access-control.md))

Adapter
:   Code that connects the core to one specific technology. *Driving*
    adapters receive requests from outside, such as a REST API, an MCP server,
    or a test. *Driven* adapters carry out the core's requests to the outside,
    such as a database or a model provider. Adapters translate; they do not
    make business decisions. ([Chapter 04](chapters/04-hexagonal-architecture.md))

Agent
:   An AI system that works toward a goal by deciding for itself which tools
    to call. In this guide, agents reach your application through MCP and are
    treated like any other outside caller.

AI-ready
:   Describes an application that people, other software, and AI agents can
    all use, and that can use AI for some of its steps, while its own rules
    decide what happens. ([Chapter 01](chapters/01-foundations.md))

Approval
:   A decision by a *different* person with the authority to allow an action,
    for example a supervisor approving a refund above a limit. Compare
    *confirmation*. ([Chapter 13](chapters/13-user-experience-and-oversight.md))

Audience
:   The part of an access token (the `aud` claim) that names the API it was
    issued for. A server must reject tokens issued for another API.
    ([Chapter 06](chapters/06-access-control.md))

Authentication and authorization
:   Authentication checks *who* is calling: is the credential genuine?
    Authorization decides *what* they may do. In a hexagonal application, the
    adapters authenticate and the core authorizes.

Blast radius
:   How much damage one actor can cause in a given time. The core limits it
    with per-action, aggregate, and velocity limits.
    ([Chapter 08](chapters/08-agent-scale-traffic.md))

Broken object-level authorization
:   Often shortened to BOLA. A caller may use an operation but names an object
    that belongs to someone else, such as another customer's ticket. It is the
    most common API vulnerability. ([Chapter 12](chapters/12-security-and-governance.md))

Channel
:   The way a request reaches the application: the web UI, REST, MCP, the
    command line, or a test.

Client
:   The software that calls your application: your web front end, a partner's
    system, an AI assistant, or a nightly job. A client often acts for a
    *user*, but it is not the user. ([Chapter 06](chapters/06-access-control.md))

Client profile
:   Configuration that says which operations, skills, and limits a particular
    client gets. ([Chapter 06](chapters/06-access-control.md))

Composition root
:   The one place in the code that creates the adapters and connects them to
    the core, for example `bootstrap.py`. Swapping a model is a change here.
    ([Chapter 04](chapters/04-hexagonal-architecture.md))

Confirmation
:   The person who made a request saying "yes, do this" before a
    consequential action happens. Compare *approval*.
    ([Chapter 05](chapters/05-rest-and-mcp-adapters.md))

Core
:   The center of a hexagonal application: its use cases and domain model.
    The core holds the business rules and knows nothing about HTTP, MCP,
    databases, or model providers. ([Chapter 04](chapters/04-hexagonal-architecture.md))

Dependency rule
:   Source code dependencies point inward. Adapters depend on the core; the
    core never depends on an adapter. ([Chapter 04](chapters/04-hexagonal-architecture.md))

Driving and driven
:   The two sides of a hexagon. The driving side handles calls *into* the
    application. The driven side handles calls the application makes *out* to
    other systems. ([Chapter 04](chapters/04-hexagonal-architecture.md))

Entity-Control-Boundary
:   Often shortened to ECB. An older, use-case-driven way of sorting the
    objects of an application into entities, controls, and boundaries.
    ([Chapter 16](chapters/16-hexagonal-vs-ecb.md))

Evaluation
:   Measuring how well an AI feature, as the application delivers it, does
    its job on a representative set of examples, including what the
    application does with the model's bad answers. Unlike a test, which passes
    or fails, an evaluation produces scores and rates that you compare against
    thresholds.
    ([Chapter 11](chapters/11-evaluation.md))

Hexagonal architecture
:   Also called *ports and adapters*. An architecture in which a core of
    business logic talks to the outside world only through interfaces it owns
    (ports), and technology-specific code (adapters) plugs into those
    interfaces. The central idea of this guide.
    ([Chapter 04](chapters/04-hexagonal-architecture.md))

Human in the loop
:   A person who must decide before the application goes on. A person *on
    the loop* checks afterwards and can undo. A person *out of the loop* sees
    only overall signals. ([Chapter 13](chapters/13-user-experience-and-oversight.md))

Idempotency key
:   A unique value that a client sends with a request. If the same request
    arrives again, the application returns the first result instead of acting
    twice. ([Chapter 08](chapters/08-agent-scale-traffic.md))

Identity provider
:   Often shortened to IdP. The service where users log in, such as a
    company's single sign-on. It issues the tokens your application checks.
    ([Chapter 06](chapters/06-access-control.md))

Kill switch
:   A switch that lets an operator stop one part of the application at once,
    without deploying code. It can cover one actor, one use case, the whole
    agent channel, or the model. ([Chapter 08](chapters/08-agent-scale-traffic.md))

Lethal trifecta
:   An agent that has access to private data, reads untrusted content, and can
    send information outside. With all three, an injected instruction can
    steal data. Removing any one of them blocks that attack.
    ([Chapter 12](chapters/12-security-and-governance.md))

Model Context Protocol
:   Usually shortened to MCP. An open protocol through which AI applications
    connect to servers that offer tools, resources, and prompts. In this
    guide, the MCP server is the door through which AI agents use your
    application. ([Chapter 05](chapters/05-rest-and-mcp-adapters.md))

MCP host, client, and server
:   The *host* is the AI application a person works with, such as a desktop
    assistant. It contains one MCP *client* for each *server* it connects to.
    Your application provides the server.

OAuth 2 and OpenID Connect
:   The standard protocols for letting a user log in at an identity provider
    and give an application limited access on their behalf. OpenID Connect
    (OIDC) adds user login on top of OAuth 2.
    ([Chapter 06](chapters/06-access-control.md))

Operation
:   One thing the application offers to its callers, such as "triage a
    ticket", with a name, an input, a result, and a known list of outcomes.
    In the core it is a *use case*; on REST it is an endpoint, and on MCP a
    tool. ([Chapter 02](chapters/02-use-case-and-value.md))

PKCE
:   Proof Key for Code Exchange, pronounced "pixie". A safeguard in the OAuth
    login flow that stops an intercepted authorization code from being used
    by anyone else. ([Chapter 06](chapters/06-access-control.md))

Port
:   An interface that the core owns. *Input* ports are the use cases that the
    outside world may call. *Output* ports describe what the core needs from
    outside, such as "load a ticket" or "propose a triage".
    ([Chapter 04](chapters/04-hexagonal-architecture.md))

Prompt injection
:   Text that a model follows as an instruction although it came from someone
    with no right to give instructions. *Direct* injection comes from the
    user. *Indirect* injection hides in content the model reads, such as a
    ticket, an email, or a web page. ([Chapter 12](chapters/12-security-and-governance.md))

Proposal
:   The guide's word for model output: a suggestion that the core checks and
    may reject. It is never a decision in itself.
    ([Chapter 12](chapters/12-security-and-governance.md))

Resource (MCP)
:   Read-only content that an MCP server offers, such as a document or a
    ticket, identified by a URI. ([Chapter 05](chapters/05-rest-and-mcp-adapters.md))

Scope
:   A named permission that a user grants to a client, such as
    `tickets:triage`. Scopes limit what a client may do *for* the user. They
    never give the user rights they do not already have.
    ([Chapter 06](chapters/06-access-control.md))

Server-side request forgery
:   Often shortened to SSRF. Tricking a server into requesting a URL the
    attacker chose, typically an internal address.
    ([Chapter 12](chapters/12-security-and-governance.md))

Service actor
:   The identity used by work that runs without a user, such as a nightly
    job. It has its own small, explicit set of rights.
    ([Chapter 06](chapters/06-access-control.md))

Skill
:   A packaged set of instructions that teaches an agent how to combine tools
    for a recurring task. A skill grants no permissions.
    ([Chapter 07](chapters/07-workflows-as-skills.md))

stdio and Streamable HTTP
:   The two standard ways to connect to an MCP server. With *stdio*, the host
    starts the server as a local program and talks to it through standard
    input and output. With *Streamable HTTP*, the server runs elsewhere and is
    reached over HTTPS. ([Chapter 05](chapters/05-rest-and-mcp-adapters.md))

Task (MCP)
:   A long-running tool call that the client can check on, and cancel, later.
    ([Chapter 08](chapters/08-agent-scale-traffic.md))

Tenant
:   One customer organization in a shared application. One tenant's data must
    never be visible to another.

Token bucket
:   A common way to limit request rates. Each client has a bucket of tokens
    that refills at a fixed rate, and each call uses up one or more tokens.
    Short bursts are allowed, but the sustained rate is capped.
    ([Chapter 08](chapters/08-agent-scale-traffic.md))

Tool (MCP)
:   An operation that an MCP server offers to agents, described by a name, a
    description, and an input schema. In this guide, each tool calls one use
    case. ([Chapter 05](chapters/05-rest-and-mcp-adapters.md))

Tool poisoning
:   Hiding instructions for the agent's model in a tool's name, description,
    or schema. A *rug pull* changes tool definitions after the user has
    approved the server. ([Chapter 12](chapters/12-security-and-governance.md))

Use case
:   One thing a user or system can ask the application to do, such as
    "triage a ticket". It is the unit of design in a hexagonal application.
    ([Chapter 04](chapters/04-hexagonal-architecture.md))

Velocity limit
:   A limit on how many actions may happen in a very short time, such as three
    refunds per minute. It catches runaway loops early.
    ([Chapter 08](chapters/08-agent-scale-traffic.md))
