# Glossary

Short explanations of the terms this book uses. The chapter named at the end
of an entry explains the term in depth. Abbreviations are listed at the
[end of this page](#abbreviations).

## Terms

Agent
:   A model in a host that works toward a goal by deciding for itself which
    tools to call. ([Chapter 01](chapters/01-what-an-mcp-server-is-for.md))

Agent Skills format
:   An open format for skills: a folder with a `SKILL.md` file, which starts
    with a short header (frontmatter) giving at least the skill's `name` and
    `description`, and optional supporting files such as references and
    templates. The folder's name must match the skill's `name`.
    ([Chapter 08](chapters/08-skills.md))

Annotations (tool)
:   Hints about how a tool behaves: whether it only reads, whether it can
    destroy data, whether calling it twice has the same effect as calling it
    once, and whether it reaches systems outside the server. Hosts use them,
    for example, to decide when to ask the user before a call. They are
    claims, not guarantees, and never a security control.
    ([Chapter 04](chapters/04-designing-tools.md))

Audience
:   The service a token is meant for. An MCP server accepts only tokens that
    were issued for itself, and checks this on every request. Clients name
    the server they want a token for with the `resource` parameter.
    ([Chapter 11](chapters/11-authorization.md))

Audit record
:   A record of a consequential action: who did it, on whose behalf, with which
    client and scopes, and with what outcome. Unlike operational logs, it names
    the user, and it is kept apart from them, with stricter access.
    ([Chapter 18](chapters/18-operations.md))

Authorization server
:   The service that lets the user log in and issues tokens, usually the
    company's identity provider. An MCP server is not an authorization
    server; it accepts the tokens one issues.
    ([Chapter 11](chapters/11-authorization.md))

Budget
:   A limit on the total cost that a user, a client, or a tenant may cause in
    a period. It counts what calls really cost, such as weighted tool calls
    or model tokens, not only the number of requests.
    ([Chapter 13](chapters/13-managing-load.md))

Cache hint
:   The fields `ttlMs` and `cacheScope` on lists, on resource contents, and
    on the result of `server/discover`. They say how long a client may reuse
    a result, and whether shared caches may keep it (`public`) or only the
    client itself (`private`).
    ([Chapter 10](chapters/10-transports-state-and-scale.md))

Cancellation
:   The client stopping a request that is still running. Over Streamable
    HTTP, closing the response stream cancels the request; over stdio, the
    client sends `notifications/cancelled`. A task is cancelled with
    `tasks/cancel`. In every case, the server may already have finished.
    ([Chapter 09](chapters/09-long-running-work-and-tasks.md))

Capability
:   A feature that a client or a server declares it supports, such as tools,
    resources, or an extension. Since revision 2026-07-28, the client sends
    its capabilities with every request, and the server announces its own
    through `server/discover`.
    ([Chapter 10](chapters/10-transports-state-and-scale.md))

Circuit breaker
:   A guard in front of a system the server depends on. After too many
    failures, it stops sending requests there for a while, so the struggling
    system gets time to recover and callers get a fast answer instead of a
    slow failure. ([Chapter 13](chapters/13-managing-load.md))

Client credentials (OAuth)
:   An OAuth grant through which an application gets a token for itself,
    without a user, by proving who it is with a signed JWT or a secret. MCP
    supports it through the OAuth Client Credentials extension
    (`io.modelcontextprotocol/oauth-client-credentials`), for callers such
    as scheduled jobs and other backends.
    ([Chapter 11](chapters/11-authorization.md))

Client ID Metadata Document
:   A JSON document at an HTTPS address that describes an OAuth client. The
    address itself serves as the client's ID. It lets an authorization server
    accept an MCP client it has never seen before, and it is the way MCP
    recommends for clients to register.
    ([Chapter 11](chapters/11-authorization.md))

Completion
:   Suggestions for the value of a prompt argument or a resource template's
    parameter, which the host asks for with `completion/complete` while the
    user types.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

Concurrency limit
:   The highest number of requests the server works on at the same time,
    overall or per user, client, or tool. Requests beyond it wait briefly or
    are turned away. ([Chapter 13](chapters/13-managing-load.md))

Conformance suite
:   The MCP project's tests that check whether a server or a client follows the
    specification, for each protocol revision.
    ([Chapter 15](chapters/15-testing.md))

Confused deputy
:   A server that has more rights than its caller, and is tricked into using
    them on the caller's behalf. ([Chapter 12](chapters/12-security.md))

Consequential action
:   An action that is hard to undo or that affects other people, such as
    resolving a ticket, sending a message, or deleting data.
    ([Chapter 07](chapters/07-state-and-input-across-calls.md))

Content block
:   One piece of a tool result's content: text, an image, audio, a resource
    link, or an embedded resource. Hosts give the content blocks to the
    model. ([Chapter 06](chapters/06-results-and-errors.md))

Context window
:   The amount of text a model can take into account at once, measured in
    tokens. Tool definitions, skill descriptions, and tool results from all
    connected servers share it with the conversation itself.
    ([Chapter 14](chapters/14-token-costs.md))

Deprecation
:   The announcement that a feature, a tool, or a skill will be removed,
    together with what to use instead. MCP keeps a deprecated feature for at
    least twelve months before a revision may remove it.
    ([Chapter 17](chapters/17-versioning-and-change.md))

DNS rebinding
:   An attack through which a web page in the user's browser reaches a server
    on the user's own computer: the attacker's host name first points to the
    attacker's server, then to `127.0.0.1`. A local HTTP server defends
    itself by checking the `Host` and `Origin` headers.
    ([Chapter 12](chapters/12-security.md))

Dual-era server
:   A server that serves both clients of the older protocol revisions, which
    start with an initialize handshake, and clients of 2026-07-28 and later,
    which send every request on its own.
    ([Chapter 17](chapters/17-versioning-and-change.md))

Dynamic Client Registration
:   OAuth clients registering themselves with an authorization server at run
    time. Deprecated in MCP since revision 2026-07-28, in favor of Client ID
    Metadata Documents. ([Chapter 11](chapters/11-authorization.md))

Elicitation
:   The server asking the user, through the host, for something it needs. In
    *form mode*, the user fills in a few values that a schema describes. In
    *URL mode*, the user opens a web page, for steps that must not pass
    through the host, such as entering a password or paying. Since revision
    2026-07-28, an elicitation is part of an input-required result.
    ([Chapter 07](chapters/07-state-and-input-across-calls.md))

Enterprise-managed authorization
:   An extension
    (`io.modelcontextprotocol/enterprise-managed-authorization`) through
    which a company's identity provider decides which MCP servers its
    employees may use. The client exchanges the employee's login for a
    signed statement of their identity (an ID-JAG), and that statement for
    an access token, without a consent screen for each server.
    ([Chapter 11](chapters/11-authorization.md))

Evaluation
:   A test in which real models use the server for realistic tasks. It measures
    whether they choose the right tools, pass the right arguments, and finish
    the task, and how many tokens that takes.
    ([Chapter 16](chapters/16-evaluating-with-models.md))

Extension
:   An optional addition to MCP outside the core protocol, with a name such
    as `io.modelcontextprotocol/tasks`. It is used only when both client and
    server opt in. Official extensions include Tasks, MCP Apps, and Skills.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

Goal
:   Something a user wants done, written as a sentence the user would say,
    such as "Where is my order?". A server's tools follow from its goals. Not
    to be confused with an MCP task.
    ([Chapter 02](chapters/02-scope-and-shape.md))

Handle
:   An identifier that the server creates and returns in a tool result, so
    that later calls can refer to something the server keeps, such as an
    uploaded file or a long search result. The model passes it back as an
    ordinary tool argument. In a stateless protocol, handles take the place
    of sessions. ([Chapter 07](chapters/07-state-and-input-across-calls.md))

Host, client, and server
:   The *host* is the AI application a person works with, such as a desktop
    assistant, an IDE, or a chat app. It holds one MCP *client* for each
    *server* it connects to. The server offers tools, resources, and prompts.
    ([Chapter 01](chapters/01-what-an-mcp-server-is-for.md))

Input-required result
:   A result that says the server needs something before it can answer, such
    as a value or a confirmation from the user. The client collects the
    answers and repeats the original request with them. Introduced in
    revision 2026-07-28 as *multi round-trip requests*; it replaces requests
    from the server to the client.
    ([Chapter 07](chapters/07-state-and-input-across-calls.md))

Instructions (server)
:   A text in which the server describes itself and how its tools fit
    together, returned in the `instructions` field of the `server/discover`
    result. Hosts may pass it to the model.
    ([Chapter 04](chapters/04-designing-tools.md))

JSON-RPC
:   The message format MCP uses. A request names a method and carries
    parameters and an ID; the response carries a result or an error.
    ([Chapter 01](chapters/01-what-an-mcp-server-is-for.md))

JSON Schema
:   The standard for describing JSON data. MCP uses it, in its 2020-12
    version, for the inputs and outputs of tools.
    ([Chapter 05](chapters/05-input-schemas.md))

Load shedding
:   Turning some requests away on purpose when the server is overloaded, so
    that the rest are still answered in time.
    ([Chapter 13](chapters/13-managing-load.md))

Local and remote server
:   A *local* server runs on the user's own computer, started by their AI
    application, and is reached over stdio. A *remote* server runs on the
    provider's infrastructure and is reached over Streamable HTTP.
    ([Chapter 02](chapters/02-scope-and-shape.md))

MCP Apps
:   An official extension through which a tool can come with an interactive
    user interface: an HTML page that the host shows in a sandbox.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

MCP Bundle
:   A ZIP archive that contains a local MCP server and a `manifest.json`
    describing it, so that a host can install the server in one step. The
    file extension is `.mcpb`.
    ([Chapter 19](chapters/19-distribution-and-discovery.md))

MCP Registry
:   The official public catalog of MCP servers. Each server is described in a
    `server.json` file. Companies can run their own registries for their
    internal servers. ([Chapter 19](chapters/19-distribution-and-discovery.md))

Mirrored headers
:   HTTP headers that repeat parts of an MCP request's body, such as
    `Mcp-Method` and `Mcp-Name`, so that gateways and load balancers can
    route and limit requests without reading the body. The server rejects a
    request whose headers and body differ.
    ([Chapter 10](chapters/10-transports-state-and-scale.md))

Model Context Protocol
:   Usually shortened to MCP. An open protocol through which AI applications
    connect to servers that offer tools, resources, and prompts.
    ([Chapter 01](chapters/01-what-an-mcp-server-is-for.md))

Namespace (MCP Registry)
:   The first part of a server's name in the MCP Registry, such as
    `io.github.example/` or `example.shop/`. Only the owner of that GitHub
    account or domain can publish under it.
    ([Chapter 19](chapters/19-distribution-and-discovery.md))

Off switch
:   A setting that turns off one tool, one client, or one user at once,
    without a new release. Also called a *kill switch*.
    ([Chapter 13](chapters/13-managing-load.md))

OpenAPI
:   A standard format for describing REST APIs. Tools can generate an MCP
    server from an OpenAPI document, one tool for each operation, but such a
    server is rarely good for models.
    ([Chapter 02](chapters/02-scope-and-shape.md))

Output schema and structured content
:   A tool's *output schema* describes the JSON data in its results; that
    data is the *structured content*. Programs can rely on it. A result also
    carries text content, which is what many hosts give the model.
    ([Chapter 06](chapters/06-results-and-errors.md))

Pagination
:   Splitting a long list into pages. MCP's own list requests use an opaque
    *cursor* that the client passes back to get the next page. For tool
    results, the server designs its own.
    ([Chapter 06](chapters/06-results-and-errors.md))

Progress notification
:   A message the server sends while a request is still running, to say how
    far it has got. ([Chapter 09](chapters/09-long-running-work-and-tasks.md))

Prompt (MCP)
:   A template for a message or a conversation that the server offers and
    the user chooses, for example as a slash command in the host.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

Prompt caching
:   A feature of model providers that reuses the processed start of a request
    when the next request begins with exactly the same text, which makes it
    cheaper and faster. Tool definitions usually sit at that start, so a tool
    list that changes, or changes its order, defeats the cache.
    ([Chapter 14](chapters/14-token-costs.md))

Prompt injection
:   Text that a model follows as an instruction although it came from someone
    with no right to give instructions. For an MCP server, the danger lies in
    content it returns: a ticket, a log file, a web page.
    ([Chapter 12](chapters/12-security.md))

Protected resource metadata
:   A small JSON document that an MCP server publishes under
    `/.well-known/oauth-protected-resource`, naming the authorization server
    that issues tokens for it. Clients find it through the `WWW-Authenticate`
    header of a 401 response. ([Chapter 11](chapters/11-authorization.md))

Protocol revision
:   A dated version of the MCP specification, such as 2026-07-28. Client and
    server agree on one revision, and since 2026-07-28 every request names
    it. ([Chapter 17](chapters/17-versioning-and-change.md))

Pseudonym
:   A stand-in for a user's identity in logs, computed with a keyed hash, so
    that the same user always gets the same pseudonym without being named.
    ([Chapter 18](chapters/18-operations.md))

Rate limit
:   A cap on how many requests a caller may send in a period. An MCP server
    counts them per user, client, or tenant, because the protocol has no
    sessions or connections to count.
    ([Chapter 13](chapters/13-managing-load.md))

Request state
:   An opaque value in an input-required result, which the client sends back
    unchanged when it repeats the request, so that the server keeps nothing
    while it waits for the user. The client can read and change it, so the
    server encrypts and signs it, and binds it to the user, the request, and
    a short lifetime.
    ([Chapter 07](chapters/07-state-and-input-across-calls.md))

Resource (MCP)
:   Content that a server offers for reading, identified by a URI, such as a
    ticket or a log file. The host decides when to read it, often because the
    user chose it. A *resource template* describes many resources with a URI
    pattern, such as `tickets://{number}`.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

Resource link
:   A reference to a resource inside a tool result. The client reads the
    resource only when it needs it, instead of the server embedding its
    content in the result. ([Chapter 06](chapters/06-results-and-errors.md))

Resource server
:   In OAuth, a service that accepts tokens and serves requests with them. An
    MCP server that requires login is a resource server.
    ([Chapter 11](chapters/11-authorization.md))

Roots
:   A deprecated feature through which the host told a server which folders
    it may work in. New servers take paths as tool arguments or from their
    configuration.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

Sampling
:   A deprecated feature through which a server asked the host's model to
    generate text. New servers that need a model call it through the
    provider's API.
    ([Chapter 03](chapters/03-tools-resources-prompts-and-extensions.md))

Scope
:   A named permission that a user grants to a client, such as
    `tickets:write`. Scopes limit what a client may do *for* the user. They
    never give the user rights they do not already have.
    ([Chapter 11](chapters/11-authorization.md))

Semantic conventions (OpenTelemetry)
:   OpenTelemetry's agreed names for spans, metrics, and their attributes, so
    that monitoring tools can read telemetry from any software. The conventions
    for MCP are still in development at the time of writing.
    ([Chapter 18](chapters/18-operations.md))

Server brief
:   A one-page summary of what a server is for: its purpose, users, goals,
    scope, deployment, identity, data, consequential actions, owner, and
    measures of success. Written before the first tool.
    ([Chapter 02](chapters/02-scope-and-shape.md))

Server card
:   A public JSON document that describes a remote server, such as its name,
    version, description, and the addresses where it can be reached, so that
    clients and registries can learn about it before they connect. It lists
    no tools and no capabilities. An extension in beta at the time of
    writing. ([Chapter 19](chapters/19-distribution-and-discovery.md))

Server-side request forgery
:   Making a server fetch an address the attacker chose, such as an internal
    service or the cloud's credential endpoint, with the server's own network
    access. Usually shortened to SSRF. ([Chapter 12](chapters/12-security.md))

`server.json`
:   The file that describes a server in the MCP Registry: its name, description,
    version, and the packages or URLs through which it can be used.
    ([Chapter 19](chapters/19-distribution-and-discovery.md))

`server/discover`
:   The request through which a client learns which protocol revisions,
    capabilities, and extensions a server supports, and who the server is.
    Every server must answer it since revision 2026-07-28.
    ([Chapter 10](chapters/10-transports-state-and-scale.md))

Session
:   In revisions before 2026-07-28, the state a client and server shared from
    the opening handshake (`initialize`) until the connection ended. Over
    HTTP it was identified by the `Mcp-Session-Id` header. Revision
    2026-07-28 removed sessions.
    ([Chapter 01](chapters/01-what-an-mcp-server-is-for.md))

Skill
:   A packaged set of instructions that teaches an agent how to combine tools
    for a recurring task, written in the Agent Skills format. A server offers
    skills through the Skills extension (`io.modelcontextprotocol/skills`):
    clients list them with `skills/list` and read their files as resources.
    A skill grants no permissions. ([Chapter 08](chapters/08-skills.md))

Skill manifest
:   The list of a skill's files that the server returns with `skills/list`
    and `skills/get`, with the size and a SHA-256 checksum of each file. The
    host checks the files against it, and the user's approval of a skill
    holds only as long as the manifest stays the same.
    ([Chapter 08](chapters/08-skills.md))

stdio and Streamable HTTP
:   The two standard ways to connect to an MCP server. With *stdio*, the host
    starts the server as a local program and talks to it through standard
    input and output. With *Streamable HTTP*, the server runs elsewhere and is
    reached over HTTPS.
    ([Chapter 10](chapters/10-transports-state-and-scale.md))

Step-up authorization
:   Asking the user for more consent when a call needs a scope the token
    does not have. The server answers `403` with `insufficient_scope` and the
    scopes the call needs, and the client gets a new token.
    ([Chapter 11](chapters/11-authorization.md))

Subscription
:   A long-running request, `subscriptions/listen`, through which a client
    asks to be told when the server's lists or resources change.
    ([Chapter 10](chapters/10-transports-state-and-scale.md))

Task (MCP)
:   A long-running request that the client can check on, and cancel, later.
    Defined by the Tasks extension (`io.modelcontextprotocol/tasks`). The
    server decides for each request whether to answer with a task, but only
    for clients that declared support. The client follows the task with
    `tasks/get`, answers its questions with `tasks/update`, and can ask to
    stop it with `tasks/cancel`. A task is `working`, `input_required`,
    `completed`, `failed`, or `cancelled`; the last three are final.
    ([Chapter 09](chapters/09-long-running-work-and-tasks.md))

Token
:   The unit in which models read text and providers charge for it: a word or
    part of a word. The same text yields a different number of tokens in
    different models. Not to be confused with an access token.
    ([Chapter 14](chapters/14-token-costs.md))

Token budget
:   The most tokens a tool result, or a server's tool definitions, may take,
    decided as part of the design, enforced in code, and checked in tests.
    ([Chapter 14](chapters/14-token-costs.md))

Token exchange
:   An OAuth request (RFC 8693) in which a server trades the token it
    received for a new one, issued for another service, for the same user.
    It is how an MCP server calls another API for the user without passing
    the user's token on. ([Chapter 11](chapters/11-authorization.md))

Token passthrough
:   An MCP server forwarding the token it received to another service. The
    MCP specification forbids it: a token must be issued for the service that
    accepts it. ([Chapter 11](chapters/11-authorization.md))

Tool (MCP)
:   An operation that a server offers, described by a name, a description,
    an input schema, and optionally an output schema and annotations. The
    model decides when to call it.
    ([Chapter 04](chapters/04-designing-tools.md))

Tool description
:   The text that tells the model what a tool does, when to use it, and when
    not to. It is the model's only documentation of the tool.
    ([Chapter 04](chapters/04-designing-tools.md))

Tool error
:   A tool result marked with `isError`, with a message for the model. It
    reports problems the model can do something about, such as a wrong
    argument or a ticket that is already closed. A *protocol error* is
    different: it reports a broken request, and the model usually never sees
    it. ([Chapter 06](chapters/06-results-and-errors.md))

Tool poisoning
:   Hiding instructions for the model in a tool's name, description, or
    schema. A *rug pull* changes a server's tools after the user has approved
    the server. ([Chapter 12](chapters/12-security.md))

Trace context
:   The identifiers that join the spans of one request, across programs, into
    one trace. MCP carries them in a request's `_meta`, as `traceparent` and
    `tracestate` in the W3C format. ([Chapter 18](chapters/18-operations.md))

Trusted publishing
:   Publishing a package from a build pipeline that proves its identity to the
    package registry with a short-lived token, so that no secret is stored. PyPI
    supports it, and the MCP Registry accepts the same kind of proof from GitHub
    Actions. ([Chapter 19](chapters/19-distribution-and-discovery.md))

`x-mcp-header`
:   A marking on a tool parameter that makes clients copy its value into an
    HTTP header named `Mcp-Param-` and a name, so that gateways can route and
    limit calls without reading the request body. The server rejects a
    request whose header and body differ.
    ([Chapter 05](chapters/05-input-schemas.md))

## Abbreviations

| Abbreviation | Meaning |
| --- | --- |
| AES | Advanced Encryption Standard |
| API | Application programming interface |
| ASCII | American Standard Code for Information Interchange: the basic set of Latin letters, digits, and punctuation |
| ASGI | Asynchronous Server Gateway Interface: the standard interface between Python web servers and web applications |
| CSV | Comma-separated values: a plain-text format for tables |
| DNS | Domain Name System: translates host names into IP addresses |
| GCM | Galois/Counter Mode: a way of using AES that encrypts data and detects any change to it |
| HTTP | Hypertext Transfer Protocol |
| HTTPS | HTTP over an encrypted (TLS) connection |
| ID-JAG | Identity Assertion JWT Authorization Grant: a signed statement from a company's identity provider that a client exchanges for an access token |
| IDE | Integrated development environment |
| IdP | Identity provider: the service where users log in |
| IP | Internet Protocol: an IP address identifies a computer on a network |
| ISO | International Organization for Standardization |
| JSON | JavaScript Object Notation |
| JWT | JSON Web Token: a signed token that a server can check without asking the issuer |
| MCP | Model Context Protocol |
| MCPB | MCP Bundle: a package format for local MCP servers |
| MIME | Multipurpose Internet Mail Extensions: the standard names for types of content, such as `application/pdf` |
| MRTR | Multi round-trip request: MCP's way for a server to ask for input before it answers |
| OIDC | OpenID Connect: user login built on OAuth 2 |
| PDF | Portable Document Format |
| PKCE | Proof Key for Code Exchange: protects the OAuth login flow against stolen codes |
| REST | Representational State Transfer: the common style for HTTP APIs |
| RFC | Request for Comments: an Internet standard document |
| RPC | Remote procedure call |
| SDK | Software development kit |
| SEP | Specification Enhancement Proposal: a proposed change to MCP |
| SHA-256 | Secure Hash Algorithm with 256 bits: computes a fingerprint that changes whenever a file changes |
| SSE | Server-sent events: a way for a server to stream messages over one HTTP response |
| SSRF | Server-side request forgery: making a server fetch a URL the attacker chose |
| TLS | Transport Layer Security |
| URI | Uniform Resource Identifier |
| URL | Uniform Resource Locator |
| UTC | Coordinated Universal Time |
| W3C | World Wide Web Consortium: the body that sets web standards |
| YAML | YAML Ain't Markup Language: a plain-text format for structured data |
