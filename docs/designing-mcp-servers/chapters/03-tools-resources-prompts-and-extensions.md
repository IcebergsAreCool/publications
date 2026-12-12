# 03 — Tools, resources, prompts, and extensions

!!! abstract "In short"
    - MCP's building blocks differ above all in who decides when they are
      used: the model calls tools, the host or the user picks resources, and
      the user chooses prompts.
    - Tools are the default. Anything the model must be able to do or look
      up on its own belongs in a tool, because the tool list is what hosts
      put in front of the model.
    - Resources suit content that users attach to a conversation, and large
      content that a tool result points to. Prompts suit starting points that
      users choose on purpose.
    - Extensions add interactive views (MCP Apps), workflows (Skills),
      long-running work (Tasks), ways to get a token without a user or
      through a company's identity provider, and a description of the server
      that clients can read before they connect (Server Cards). Each works
      only with hosts that support it, so a server offers them on top of its
      tools, never instead.
    - Roots, Sampling, and Logging are deprecated. Do not build new servers
      on them.

A team adds the shop's returns policy to its MCP server. The policy is a
document, so they offer it as a resource. In testing, the assistant never
reads it. It answers questions about returns from general knowledge, and
tells a customer they have 14 days when the shop allows 30. The resource was
there all along, but the model never saw it: a resource is something the
host or the user picks, not the model.

A second team offers the same policy as a tool, `get_returns_policy`. Now
the model reads it, all twenty pages, in every conversation about a return,
and the user pays for every page.

Both teams chose the building block by what the thing *is*, a document. The
better question is who should decide when it is used. This chapter goes
through MCP's building blocks with that question in mind: tools, resources,
prompts, and the extensions that add interactive views, workflows,
long-running work, more ways to authorize, and discovery before connecting.
It ends with the deprecated features that new servers should not use.

## Who decides

Chapter 01 introduced the building blocks briefly. This table adds how hosts
usually offer each one, and what each is good for:

| Building block | Who decides when it is used | How hosts usually offer it | Good for |
| --- | --- | --- | --- |
| Tool | The model | In the list of tools the model sees on every turn | Anything the model must do or look up on its own |
| Resource | The host or the user | A picker or a mention with which the user attaches content; reading by the host itself | Content users add to a conversation; files that a tool result points to |
| Prompt | The user | Slash commands or a menu | Starting points users choose on purpose |
| MCP App (extension) | The host, when the model has called the tool | An interactive view next to the tool's result | Things that text describes badly, such as a map, a chart, or a form |
| Skill (extension) | The model, once the user has approved the skill | A short description the model always sees, with the full text loaded when needed | Workflows that take many calls |
| Task (extension) | The server, for each request | A status the host checks on later | Work that takes minutes or hours |

Support differs a great deal between hosts. Practically every host supports
tools. Fewer support resources and prompts, and they offer them in different
ways. Support for extensions is only starting. A server that works only
through resources or prompts works only in some hosts. Check what the hosts
you target support before you choose, and for extensions, consult the
[client support matrix](https://modelcontextprotocol.io/extensions/client-matrix).

## One server, three building blocks

Here is a small server that uses tools, resources, and prompts for the same
goal, returning an item:

```python
from typing import Annotated

from pydantic import Field

from mcp.server import MCPServer
from mcp.types import Completion, PromptReference

mcp = MCPServer("returns")


@mcp.tool()
def start_return(order_number: str, reason: str) -> str:
    """Start a return for an item the user wants to send back.

    Use this once the user has said which order and why.
    """
    return f"Return R-2001 started for {order_number}. A shipping label is on its way by email."


@mcp.resource("policy://returns", title="Returns policy", mime_type="text/markdown")
def returns_policy() -> str:
    """The shop's current returns policy."""
    return "# Returns\n\nItems can be returned within 30 days of delivery."


@mcp.prompt(title="Return an item")
def return_item(
    order_number: Annotated[str, Field(description="The order number, such as A-1002")],
) -> str:
    """Return an item from one of your orders."""
    return (
        f"I want to return an item from order {order_number}. "
        "Ask me which item and why, then start the return."
    )


@mcp.completion()
async def complete_argument(ref, argument, context):
    if isinstance(ref, PromptReference) and argument.name == "order_number":
        recent = ["A-1002", "A-0987", "A-0950"]  # the user's recent orders
        return Completion(values=[n for n in recent if n.startswith(argument.value)])
    return None
```

Each building block reaches a different reader:

- **The tool** appears in the model's list on every turn. The model calls
  `start_return` when the conversation is about a return, whether or not the
  user ever heard of the server.
- **The resource** appears wherever the host lists resources. A user who
  wants the policy in the conversation attaches it; otherwise it stays out
  of the model's context.
- **The prompt** appears as a command, such as "Return an item". The host
  asks the user for the order number, and the completion handler suggests
  the user's recent orders while they type. The host then sends
  `prompts/get`, and puts the message it gets back into the conversation as
  if the user had typed it.

Notice what is not in the picture: the model reading the returns policy to
decide whether a return is allowed. The 30-day rule is a rule the shop must
enforce, so it belongs in the code behind `start_return`, which refuses a
return that is too late and says why. The model only needs the outcome. Text
that tells the model about a rule is never a substitute for code that
enforces it.

The same returns policy could be offered in four ways:

| As… | The model sees it | Cost | Fits when |
| --- | --- | --- | --- |
| A resource | Only when the user or host attaches it | Nothing until then | Users want to read or quote the document |
| A tool that returns it | Whenever the model decides it needs it | The whole text, every time | The model needs the document to answer questions, and it is short |
| Rules in the tool's code | Never; it sees the outcome | Nothing | The rules must hold, whatever the model believes |
| A skill | Its description always, the full text when a workflow needs it | A few lines per turn, the rest when loaded | The model must follow a procedure of several steps (Chapter 08) |

## Tools

Tools are the building block every host supports and the model uses on its
own initiative. That makes them the default: if the model must be able to
do something or look something up without the user's help, it needs a tool.
That includes reading. A lookup the model decides on, such as the status of
an order, is a tool, even though it changes nothing.

Chapters 04 to 06 are about designing tools: which tools to offer and how to
describe them, their input schemas, and their results and errors.

## Resources

A resource is content identified by a URI. The server lists fixed resources
with `resources/list`, and describes whole families of them with *resource
templates*, URI patterns such as `orders://{order_number}/invoice`, listed
with `resources/templates/list`. The host reads a resource with
`resources/read`. Each resource can carry a name, a title, a description, a
MIME type, its size, and annotations: who the content is meant for (the
user, the model, or both), how important it is, and when it last changed.

Resources fit four needs:

1. **Content users add to a conversation**, such as a document, a record, or
   a log file, chosen from a list in the host.
2. **Files a tool result points to.** A tool can return a *resource link*
   instead of a large file, and the host reads it only if it needs it
   (Chapter 06).
3. **The files of a skill**, which the host reads through `resources/read`
   (Chapter 08).
4. **The views of MCP Apps**, which live at `ui://` addresses (below).

A few rules apply to every resource:

- **A URI is not a permission.** A client can ask for any URI it can
  construct, whether or not your server ever listed it. Check on every
  `resources/read` that the caller may see the content, as you would for a
  tool call (Chapter 11), and validate the URI before using any part of it,
  for example in a file path (Chapter 12).
- **Use your own URI scheme**, such as `orders://`. The specification
  recommends `https://` only for content that the client can fetch directly
  from the web.
- **An unknown resource is an error**, not an empty answer. Since revision
  2026-07-28, the server answers with JSON-RPC error `-32602`; older servers
  used `-32002`.
- **Say how long a client may cache what it read.** Every `resources/read`
  result carries cache hints. Content that differs from user to user must be
  marked `private`, so that no shared cache serves it to someone else
  (Chapter 10).

Clients can also ask to be told when a resource changes, through a
subscription (Chapter 10).

## Prompts

A prompt is a template for a message, or a short conversation, that the
user chooses. It has a name, a title, a description, and arguments, each
with a description and a flag for whether it is required. When the user
picks it, the host asks for the arguments and sends `prompts/get`. The
result is a list of messages, from the user or the assistant, which can
contain text, images, resource links, or embedded resources. The host puts
them into the conversation.

The completion handler in the example above serves `completion/complete`,
through which a host suggests values while the user fills in an argument.
The same mechanism works for the parameters of resource templates.

Prompts are good for starting points that users choose on purpose: "Write
the weekly report", "Review this pull request", "Return an item". They also
make a server's main goals visible to users, who might otherwise not know
what to ask.

Prompts are not the place for:

- **Guidance the model always needs.** A prompt reaches the model only when
  the user picks it. Guidance for every conversation belongs in tool
  descriptions and server instructions (Chapter 04), and procedures the
  model should follow on its own belong in skills (Chapter 08).
- **Rules.** A prompt is a suggestion. The user can change the text, and the
  model can stray from it. What must hold belongs in code.

## Extensions

An *extension* is an optional addition to MCP that lives outside the core
specification. Each has an identifier of the form `{vendor-prefix}/{name}`;
official extensions use the prefix `io.modelcontextprotocol`. Extensions are
off by default and need both sides to opt in:

- The server lists the extensions it supports in the `capabilities` of its
  `server/discover` result, under `extensions`.
- The client lists the extensions it supports in the capabilities it sends
  with every request.

Because the client's capabilities arrive with each request, a server checks
them for each request, too. **Use an extension in a response only if that
request's client declared it.** Every other client must still get a useful
answer, which is why an extension adds to tools and never replaces them.

Extensions move through three stages: *experimental*, which may change at
any time; *beta*, which prefers changes that only add; and *stable*, which
changes only with a new protocol revision. An extension can also move into
the core protocol, as Tasks is about to. At the time of writing, the official
extensions include:

| Extension | What it adds | Stage at the time of writing | In this book |
| --- | --- | --- | --- |
| MCP Apps (`io.modelcontextprotocol/ui`) | Interactive views that tools bring along | Stable | Below |
| Skills (`io.modelcontextprotocol/skills`) | Workflows written for the model | Beta | Chapter 08 |
| Tasks (`io.modelcontextprotocol/tasks`) | Long-running requests | Beta, on its way into the core protocol | Chapter 09 |
| OAuth Client Credentials, Enterprise-Managed Authorization | Ways for clients to get tokens without a user at the keyboard, or through a company's identity provider | Stable | Chapter 11 |
| Server Cards | A description of a server that clients can read before they connect | Beta | Chapter 19 |

The [overview of extensions](https://modelcontextprotocol.io/extensions/overview)
lists all of them, with their current stage.

### MCP Apps

With MCP Apps, a tool can bring an interactive view: a map of a shipment, a
chart, or a form to edit a booking. The tool names an HTML resource with a
`ui://` address, and a host that supports the extension shows that page in
a sandbox next to the tool's result. The Python SDK includes the extension:

```python
from mcp.server import MCPServer
from mcp.server.apps import Apps

TRACKING_HTML = "<!doctype html><html><body><div id='map'></div></body></html>"

apps = Apps()


@apps.tool(resource_uri="ui://orders/tracking.html")
def show_tracking(order_number: str) -> str:
    """Show where an order's shipment is, on a map if the host can display one."""
    return f"Order {order_number} left the warehouse in Linz this morning and arrives tomorrow."


apps.add_html_resource("ui://orders/tracking.html", TRACKING_HTML, title="Shipment tracking")

mcp = MCPServer("orders", extensions=[apps])
```

The server now lists `io.modelcontextprotocol/ui` among its extensions, and
the tool definition carries a reference to the view:

```json
{
  "name": "show_tracking",
  "description": "Show where an order's shipment is, on a map if the host can display one.",
  "inputSchema": {"...": "..."},
  "_meta": {"ui": {"resourceUri": "ui://orders/tracking.html"}}
}
```

The host reads the page with `resources/read`; it has the MIME type
`text/html;profile=mcp-app`. Inside the sandbox, the page talks to the host
through messages: it receives the tool's result, and it can ask the host to
call tools, send a message into the conversation, or add to the model's
context. The host decides which of these it allows.

Four design rules follow:

1. **The text result must stand on its own.** Hosts without the extension
   show only the text, and the model reads only the text in any host. The
   view is for the user; the tool's result is for the model.
2. **Calls from the view are ordinary tool calls.** They reach the server
   like any other call, and the server checks them in the same way. A tool
   meant only for the view can be marked so that hosts keep it out of the
   model's list (`visibility: ["app"]`), but hiding a tool is not a security
   control.
3. **Keep the page's permissions narrow.** A view declares which outside
   addresses it may load content from or connect to, and which device
   features, such as the camera, it wants. Ask for nothing it does not need.
4. **Treat the view as part of your tool's contract.** It changes with the
   tool, and is tested with it (Chapter 15).

### Skills and tasks

Two extensions change what a server can offer beyond a single call, and each
has a chapter of its own. *Skills* teach the model workflows that take many
tool calls, written in plain language and loaded only when needed
(Chapter 08). *Tasks* let a request continue after the response, for work
that takes minutes or hours (Chapter 09). Both are in beta and supported by
few hosts, so both chapters also cover what to offer the hosts that do not
support them.

### OAuth Client Credentials and Enterprise-Managed Authorization

MCP's standard authorization assumes a person at a browser. The client sends
the user to the authorization server, the user logs in and agrees, and the
client receives a token for your server (Chapter 11). Two stable extensions
cover the cases where that does not fit. Neither changes much in the MCP
server itself, which still checks a token on every request; most of the work
falls to the client and the authorization server. What changes is whom the
token speaks for, and that matters to your tools.

**OAuth Client Credentials**
(`io.modelcontextprotocol/oauth-client-credentials`) is for callers without
a user: a nightly job, a build pipeline, another company's backend. The
client gets its token with the OAuth `client_credentials` grant, and proves
who it is with a signed JWT, which the extension recommends, or with a
client secret. For a server author, that means:

- **A token may name no user.** It names an application. A tool that acts
  for "the current user" has nobody to act for, so it refuses such a token,
  unless you have defined exactly what that application may do. A token
  without a user is never a token with every right.
- **The token is checked like any other:** its signature, its issuer, that
  it was issued for this server, its expiry, and its scopes.
- **The server can announce the extension** among the capabilities in its
  `server/discover` result. The extension recommends it, so that clients
  can find out that the server supports the flow.

**Enterprise-Managed Authorization**
(`io.modelcontextprotocol/enterprise-managed-authorization`) is for
companies that want their own identity provider to decide which MCP servers
their employees may use. The employee logs in to the company's identity
provider once, in their AI application. When the application needs a token
for your server, it exchanges that login at the identity provider for a
signed statement of who the user is, addressed to your authorization server:
an *Identity Assertion JWT Authorization Grant* (ID-JAG). The application
presents that statement to your authorization server, and receives an access
token in return. The user sees no
consent screen for each server: the company's policy decides, and an
administrator can withdraw access for every server in one place. For a
server author, that means:

- **Your authorization server must accept the statements.** It checks their
  signature against the identity provider's keys, their issuer, audience,
  and expiry, and maps the user they name to an account in your system, by
  the identity provider's ID for the user or, when linking accounts, by
  email address.
- **The server declares in its authorization metadata that clients must use
  this flow,** and it can publish a description of itself that
  administrators use to set up access rules in their identity provider.
- **Tokens may carry fewer scopes than usual,** because the company's policy
  restricts them. A tool must answer a missing scope with a clear error
  (Chapter 11).

Enterprise-Managed Authorization matters for servers that companies buy for
their employees. Several identity providers already support it, but support
in hosts is only starting for both extensions, so check the hosts you
target. The Python SDK supports both on the client side; on the server side,
they need nothing beyond the token checks every remote server makes.
Chapter 11 covers both, together with MCP's standard authorization.

### Server Cards

`server/discover` describes a server, but only to a client that already
knows where the server is. A *server card* describes a remote server before
anyone connects: a small public JSON document with the server's name, title,
version, description, and icons, links to its website and source code, and
the addresses where it can be reached, each with the protocol revisions it
supports. Development tools can use it to set up a connection automatically,
and registries and search engines to find servers. The recommended address
is the server's MCP endpoint followed by `/server-card`, such as
`https://mcp.shop.example/mcp/server-card`. A website can also list its
cards in a catalog at `/.well-known/ai-catalog.json`.

A few rules apply to a card:

- **No tools, and no capabilities.** A card deliberately leaves out tools,
  resources, prompts, and the extensions the server supports. Those come
  from the live server, which may show each user something different.
- **Nothing private.** No credentials, no details of your internal network,
  and nothing specific to a user or a session. Anyone can read the card.
- **The same facts as `server/discover`.** Both state the server's identity
  and protocol revisions, and when they disagree, clients trust the live
  server. Generate both from the same source.
- **Served like a public file:** over HTTPS, with caching headers, and with
  a rate limit. It may be readable from any web page.
- **Remote servers only.** Servers that users install locally are described
  by the MCP Registry's `server.json` and by bundles.

Server Cards are in beta at the time of writing, and version 2.3 of the
Python SDK has no support for them; a server serves its card as a static
JSON document. Chapter 19 covers Server Cards together with the MCP Registry
and the other ways users find a server.

## Deprecated features not to build on

Revision 2026-07-28 deprecated Roots, Sampling, Logging, and Dynamic Client
Registration; the HTTP+SSE transport had been deprecated since 2025. A
deprecated feature still works for now, but new implementations should not
adopt it. It stays for at least twelve months, so the four deprecated in
2026-07-28 can be removed from the first revision released on or after
2027-07-28.

| Feature | What it did | What to do instead |
| --- | --- | --- |
| Roots | The host told the server which folders it may work in | Take paths as tool arguments, as resource URIs, or from the server's configuration |
| Sampling | The server asked the host's model to generate text | Call a model provider's API directly, with your own key and budget |
| Logging | The server sent log messages to the client | Log to standard error in a local server, and use OpenTelemetry in a remote one (Chapter 18) |
| HTTP+SSE transport | The transport of the first revision, with two endpoints | Streamable HTTP (Chapter 10) |
| Dynamic Client Registration | Clients registering themselves with the authorization server | Client ID Metadata Documents (Chapter 11) |

Sampling and Roots were requests from the server to the client. In revision
2026-07-28, a server can still make them as part of an input-required
result (Chapter 07), but only until they are removed. A server that needs a
model calls one itself, with its own key, and pays for it.

## Choosing a building block

| If you want… | Use |
| --- | --- |
| The model to look something up or act on its own | A tool |
| Users to add a document or a record to a conversation | A resource |
| A tool result to point to a large file | A resource link, and a resource behind it |
| Users to start a common goal with one command | A prompt |
| Users to see a map or a chart, or fill in a form | An MCP App, together with a text result |
| The model to follow a workflow of many steps | A skill (Chapter 08) |
| Work that takes minutes or hours | A task (Chapter 09) |
| A rule that must always hold | Code in the tool, never only text |

## Checklist

- [ ] Every building block is chosen by who should decide when it is used,
  not by what the content is.
- [ ] Everything the model must be able to do on its own is reachable
  through a tool.
- [ ] Rules that must hold are enforced in code, not described in a
  resource, a prompt, or a skill.
- [ ] Every `resources/read` checks that the caller may see the content, and
  validates the URI.
- [ ] Content that differs between users is marked `private` in its cache
  hints.
- [ ] Extensions are used only for requests whose client declared them, and
  every tool gives a useful text result without them.
- [ ] Tokens that name no user, such as those from client credentials, get
  only the rights defined for that application.
- [ ] A published server card contains nothing private and states the same
  facts as `server/discover`.
- [ ] The server does not rely on Roots, Sampling, Logging, the HTTP+SSE
  transport, or Dynamic Client Registration.
