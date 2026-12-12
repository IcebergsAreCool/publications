# 01 — What an MCP server is for

!!! abstract "In short"
    - An MCP server offers tools and other building blocks to AI
      applications, which put them in front of a model. The server talks to
      the AI application, never to the model.
    - The server sees very little: the arguments the model chose, what the
      client claims about itself, and, for a remote server, who is calling.
      It never sees the conversation.
    - Since revision 2026-07-28, the protocol is stateless. Every request
      stands on its own, and any instance of a server can answer it.
    - The model, the host, the user, and the operator all depend on what the
      server sends, and an attacker reads along.
    - An MCP server is the right answer when agents in many AI applications
      need to act for their users. For programs that developers write
      against your system, a REST API is still the better tool.

A user asks their AI assistant: "Has my order shipped yet?" The assistant
knows nothing about orders. It does not know the shop, its API, or the
user's customer number. What it has is a list of tools from the MCP servers
the user has connected, each with a name, a description, and a schema. The
model reads that list, picks a tool, fills in the arguments, and reads the
answer.

If the shop's tools are clear, the user has an answer within seconds. If
they are not, the model picks the wrong tool, asks the user for an order ID
they do not know, or gives up and suggests contacting support.

This chapter explains what an MCP server is, what it can and cannot see, who
reads what it sends, and how the protocol works since revision 2026-07-28.
It ends with the cases where an MCP server is the wrong answer.

## Hosts, clients, and servers

The Model Context Protocol (MCP) has three roles:

| Role | What it is | Examples |
| --- | --- | --- |
| Host | The AI application the user works with. It runs or calls the model, shows the conversation, decides which tools the model sees, and decides which calls need the user's approval. | A chat assistant on the desktop or in the browser, an IDE with an agent, a coding agent in a terminal, an agent platform a company builds for itself |
| Client | The part of the host that talks to one MCP server. A host has one client for each server it is connected to. | — |
| Server | A program that offers tools, resources, and prompts, and through extensions also skills and tasks. | What this book is about |

The word *agent* in this book means a model in a host that works toward a
goal by deciding for itself which tools to call. Here is what happens when
the user asks about their order:

```mermaid
sequenceDiagram
    actor U as User
    participant H as Host
    participant M as Model
    participant S as MCP server
    participant B as Shop system
    H->>S: tools/list
    S-->>H: names, descriptions, schemas
    U->>H: "Has my order shipped yet?"
    H->>M: conversation and tool definitions
    M-->>H: call track_my_orders
    opt The host asks first
        H->>U: Allow track_my_orders?
        U-->>H: Allow
    end
    H->>S: tools/call track_my_orders
    S->>B: look up orders and shipments
    B-->>S: data
    S-->>H: result
    H->>M: conversation and result
    M-->>H: answer
    H-->>U: "Order A-1002 is on its way."
```

Three things in this picture shape every later chapter.

**The model never talks to the server.** It asks the host to call a tool.
The host decides whether to make the call, may ask the user first, and puts
the result into the model's context. Whatever your server returns, the
model reads.

**One host, many servers.** The host puts the tools of all connected servers
into one list. Your tools sit next to tools from servers you have never
seen, perhaps with similar names and overlapping purposes. Chapter 04 shows
how to keep yours easy to tell apart.

**Servers do not see each other.** Each client talks to exactly one server.
A server cannot call another server through the host, and it cannot see what
another server returned.

### What the server sees, and what it does not

A server works with remarkably little information:

| The server sees | The server does not see |
| --- | --- |
| The method, such as `tools/call`, and the arguments the model filled in | The user's words |
| The protocol revision and the capabilities the client declares | The rest of the conversation |
| The client's name and version, as the client states them | Which model is used, and why it chose this call |
| For a remote server: the access token, which says which user and which client are calling | Other servers, and what they returned |
| | Whether the host asked the user before the call |

Three consequences follow.

1. **The arguments are all the intent you get.** A tool cannot look back at
   what the user said. If it needs more than its arguments, it must ask the
   user through the host (Chapter 07), or return an error that tells the
   model what is missing (Chapter 06).
2. **Never assume that anything was checked before the call.** Whether the
   host asked the user is invisible to the server, and hosts differ. An
   action that is hard to undo needs its own confirmation (Chapter 07) and
   its own permission check (Chapter 11).
3. **What the client says about itself is a claim.** Its name and version
   identify it the way a browser's user agent string does: anyone can send
   any value. Only a verified token says who is calling (Chapter 11).

## What a server offers

MCP defines a handful of building blocks. They differ above all in who
decides when they are used:

| Building block | What it is | Who decides when it is used |
| --- | --- | --- |
| Tool | An operation with a name, a description, and a schema for its arguments | The model |
| Resource | Content to read, identified by a URI, such as a document or a record | The host or the user |
| Prompt | A message template, often offered as a slash command | The user |
| Skill (extension) | A workflow written for the model, loaded only when needed | The model, after the user has approved the skill |
| Task (extension) | A long-running request that the host follows up on later | The server, for each request |
| MCP App (extension) | An interactive view that a tool brings along | The host, which shows it |

Most servers start with tools, and many never need more. Chapter 03 explains
how to choose; Chapters 08 and 09 cover skills and tasks.

## Four readers, and one more

Everything a server sends has a reader. Each reads it differently, and each
one's needs pull the design in a particular direction.

### The model

The model reads the definitions of your tools on every turn of the
conversation: most hosts send them along with every request to the model.
It reads them literally. It cannot ask you what a description means,
and it knows nothing about your system except what you wrote. If two tools
sound alike, it guesses. If a parameter wants an internal ID, it invents one
or asks the user for it.

The model also acts quickly and repeats itself. An error message it does not
understand leads to the same call again, slightly changed, several times in
a row. And every token you send costs the user money and takes space in the
model's context, which it shares with everything else in the conversation
(Chapter 14).

Part II of this book is about writing for this reader.

### The host

The host speaks the protocol. It finds out what your server supports,
caches your lists for as long as you allow, shows your server's name, icons,
and tool titles, asks the user for approval, and decides which tools the
model gets to see. It also reads your tools' *annotations*, such as "this
tool only reads", to decide when it may skip asking the user. So annotations
must be honest (Chapter 04).

Hosts differ more than you might expect. Some support skills, a few support
tasks, many support neither. Some show the model your structured data, others
only your text. Design for what all of them can do, and use the extensions
where a host supports them.

### The user

The user connects your server, logs in, approves calls and skills, and
answers the questions your server asks. They see your server mostly through
the host: its consent screens, its approval dialogs, and what the assistant
tells them afterwards. They need to understand what they grant, and to stay
in control of what matters. An assistant must never give them more rights
than they have, and should not take any away by confusing things.

### The operator

The operator is the team that runs the server. They need to see what agents
do with each tool, to limit agents that cause too much load or cost, and to
change tools without breaking the hosts and agents that depend on them.

### The attacker

The last reader was not invited. An attacker can write content that your
server returns, such as an email, a ticket, a file, or a web page, and hide
instructions for the model in it. Or they publish a server of their own and
hope that users connect it next to yours. The model cannot reliably tell
their text from yours. Chapter 12 is about defending against this reader.

## How the protocol works

MCP messages are *JSON-RPC* messages: a request names a method and carries
parameters and an ID, and the response carries either a result or an error
with the same ID. Here is a complete server with one tool:

```python
from mcp.server import MCPServer

mcp = MCPServer("weather")


@mcp.tool()
def get_forecast(city: str) -> str:
    """Get tomorrow's weather forecast for a city."""
    return f"Tomorrow in {city}: sunny, 21 °C."


if __name__ == "__main__":
    mcp.run()
```

When a host calls this tool over HTTP, the request looks like this:

```http
POST /mcp HTTP/1.1
Content-Type: application/json
Accept: application/json, text/event-stream
MCP-Protocol-Version: 2026-07-28
Mcp-Method: tools/call
Mcp-Name: get_forecast
```

```json
{
  "jsonrpc": "2.0",
  "id": 2,
  "method": "tools/call",
  "params": {
    "name": "get_forecast",
    "arguments": {"city": "Vienna"},
    "_meta": {
      "io.modelcontextprotocol/protocolVersion": "2026-07-28",
      "io.modelcontextprotocol/clientCapabilities": {},
      "io.modelcontextprotocol/clientInfo": {"name": "example-host", "version": "1.0"}
    }
  }
}
```

And the server answers:

```json
{
  "jsonrpc": "2.0",
  "id": 2,
  "result": {
    "resultType": "complete",
    "content": [{"type": "text", "text": "Tomorrow in Vienna: sunny, 21 °C."}],
    "structuredContent": {"result": "Tomorrow in Vienna: sunny, 21 °C."},
    "isError": false,
    "_meta": {"io.modelcontextprotocol/serverInfo": {"name": "weather", "version": ""}}
  }
}
```

The parts of this exchange each have a job:

| Part | Its job |
| --- | --- |
| `protocolVersion` and `clientCapabilities` in `_meta` | Every request says which revision it speaks and what the client supports. Nothing has to happen before it. |
| `clientInfo` in `_meta` | The client's name and version, as the client states them. |
| The headers `MCP-Protocol-Version`, `Mcp-Method`, and `Mcp-Name` | Copies of values from the body, so that a gateway or load balancer can route and limit requests without reading the body. If they do not match the body, the server rejects the request. |
| `resultType` | Every result says what kind it is. `complete` is a normal answer. `input_required` means the server needs something first (Chapter 07); with the Tasks extension, `task` means the work continues in the background (Chapter 09). |
| `content` and `structuredContent` | The answer as text, and the same answer as data. |
| `serverInfo` in the result's `_meta` | The server names itself in every result. |

Look at `content` and `structuredContent` again: the SDK sent the same
sentence twice, once as text and once as data. For one short sentence that
does not matter. For a long list it can double what the user pays.
Chapters 06 and 14 come back to this.

### Discovery

A client that wants to know more about a server before it uses it sends
`server/discover`. The weather server answers:

```json
{
  "resultType": "complete",
  "supportedVersions": ["2026-07-28"],
  "capabilities": {
    "tools": {"listChanged": true},
    "resources": {"listChanged": true, "subscribe": true},
    "prompts": {"listChanged": true}
  },
  "ttlMs": 0,
  "cacheScope": "private",
  "_meta": {"io.modelcontextprotocol/serverInfo": {"name": "weather", "version": ""}}
}
```

It lists the protocol revisions the server speaks, what it offers, and who
it is, together with *cache hints*: how long the client may reuse this
answer (`ttlMs`), and whether shared caches may keep it (`cacheScope`).
Clients may call `server/discover` first, but they do not have to: every
other request already carries everything the server needs. Chapter 10 covers
discovery and caching.

### No sessions

Earlier revisions of MCP began every connection with a handshake and kept a
*session* until the connection ended. Revision 2026-07-28 removed both. For
a server author, that has five consequences:

1. **Any instance can answer any request.** A server can run as several
   copies behind a load balancer without routing a client always to the same
   copy (Chapter 10).
2. **There is no memory per connection.** If work spans several calls, the
   server stores what it needs and hands the model a *handle* to pass back
   in later calls (Chapter 07).
3. **The server never sends requests to the client.** To ask the user
   something, it answers with an *input-required result*, and the client
   repeats the request with the answers (Chapter 07).
4. **Long work runs as a task,** which the host checks on later, instead of
   keeping a connection open (Chapter 09).
5. **Notifications are opt-in.** A client that wants to hear about changes
   to the tool list asks for them with a long-running request,
   `subscriptions/listen` (Chapter 10).

Hosts that speak revision 2025-11-25 or earlier still start with the old
handshake, called `initialize`, and expect a session. The Python SDK answers
both kinds of client from the same endpoint, and decides for each request
by its protocol version. That convenience has a price: for older clients,
the server keeps sessions in its memory, and several copies of the server
then need a load balancer that sends each session to the same copy
(Chapters 10 and 17).

### Two transports

The same messages travel over two *transports*:

- With **stdio**, the host starts the server as a local program and writes
  messages to its standard input, one per line; the server answers on its
  standard output. Nothing else may be written to standard output, so a
  local server logs to standard error.
- With **Streamable HTTP**, the server runs elsewhere, and the client sends
  each message as an HTTP `POST` to one address. The server answers with a
  single JSON response, or with a stream of events when it sends progress
  along the way.

Chapter 02 helps decide between a local and a remote server, and Chapter 10
covers both transports in detail.

## When an MCP server is the wrong answer

MCP is not the only way to let agents and programs use a system, and it is
not always the best.

| Situation | Better answer | Why |
| --- | --- | --- |
| Developers integrate your system into their own code | A REST API with an OpenAPI description | Programs need a precise, stable contract, not descriptions written for a model. A program does not choose its calls at run time. |
| Agents run in a terminal or a sandbox with a shell, and you already ship a command-line tool | The command-line tool, perhaps with a skill that explains it | The agent reads the tool's help text only when it needs it, instead of carrying tool definitions in every turn. But it only works where agents may run programs, and gives you no login per user. |
| Agents already have the general tools they need, such as fetching web pages or querying a database, and lack only the know-how | A skill on its own | The missing piece is instructions, not new abilities. |
| The work always takes the same steps, with no judgment involved | A scheduled job or a workflow engine, without an agent | Fixed steps belong in ordinary code, which does them the same way every time. |

An MCP server is the right answer when several of these hold:

- The work needs an agent's judgment, such as understanding a request or
  combining several steps.
- Users choose their own AI application, and you want to be usable from all
  of them with one integration.
- The agent must act for a specific user, with that user's rights, which
  needs a login that works in any host.
- You want to decide exactly what an agent may do, rather than handing it a
  shell or a database connection.

An MCP server rarely replaces an API. Partners and your own frontend keep
using the REST API; the MCP server is the door for agents. Chapter 02 shows
how the two can share one implementation, and the
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/05-rest-and-mcp-adapters.md)
describes that design in depth.

## Checklist

- [ ] You know which hosts the server is meant for, and what they support:
  extensions, structured content, approval dialogs.
- [ ] Every tool works with nothing but its arguments. None relies on the
  conversation, or on the host having asked the user.
- [ ] The client's name and version are treated as claims, never as
  identity.
- [ ] No state is kept in memory between requests. State that spans calls is
  stored and referenced by a handle.
- [ ] You have checked that an MCP server is the right answer, rather than a
  REST API, a command-line tool, or a skill on its own.
