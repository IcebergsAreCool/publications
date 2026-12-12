# 10 — Transports, state, and scale

!!! abstract "In short"
    - A local server speaks stdio: the protocol on standard output, logs on
      standard error, credentials from the environment, and nothing else.
    - A remote server speaks Streamable HTTP: one address, one `POST` per
      message, and an HTTP status that says what went wrong. Closing a
      response stream cancels the request; a broken stream loses it.
    - Any instance must be able to answer any request. What spans requests
      lives in shared stores. Only clients of older revisions still need
      sticky sessions.
    - Mirrored headers let gateways route and limit requests by method and
      tool without reading the body. The server rejects requests whose
      headers and body disagree.
    - Cache hints decide how often clients ask again, and subscriptions tell
      them when to. A change must reach every instance that holds an open
      subscription.

In the demo, the catalog server ran as one process on a laptop, and the MCP
Inspector talked to it directly. In production, it runs as six copies behind
a load balancer, with an API gateway in front and a new release every day.
Hosts cache its tool list, agents call it in parallel, and some clients
still speak last year's protocol revision.

This chapter covers what changes on the way from the laptop to production:
the two transports and their rules, a stateless server with several
instances, gateways, discovery and caching, and subscriptions to changes.
Chapter 11 adds authorization, and Chapter 13 covers limits.

## Two transports

| | stdio | Streamable HTTP |
| --- | --- | --- |
| Who starts the server | The host, as a child process on the user's computer | The provider, as a service |
| Messages | One JSON-RPC message per line on standard input and output | One HTTP `POST` per message, to one address |
| Logs | Standard error | The server's usual logging |
| Who can connect | Only the host that started the process | Anything that can reach the address |
| Credentials | From the environment, set by the user in the host's settings | An OAuth access token on every request (Chapter 11) |
| Cancelling a request | The client sends `notifications/cancelled` | The client closes the response stream |
| When the connection breaks | The host restarts the process; requests in flight are lost | The request is lost; the client sends it again as a new request |

The same server code can serve both (Chapter 02). The rules around it
differ, and the rest of this chapter takes them one at a time.

## A local server over stdio

A local issue-tracker server that reads the user's API token from the
environment:

```python
import logging
import os
import sys

from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

logging.basicConfig(stream=sys.stderr, level=logging.INFO)  # stdout carries the protocol
log = logging.getLogger("tracker")

TOKEN = os.environ.get("TRACKER_TOKEN")  # set by the user in the host's server configuration

mcp = MCPServer("tracker")


@mcp.tool()
def my_open_issues() -> list[str]:
    """List the issues assigned to the user that are still open."""
    if not TOKEN:
        raise ToolError("TRACKER_TOKEN is not set. Ask the user to add it to the server settings.")
    log.info("listing open issues")
    return ["TRK-12 Login fails on Safari", "TRK-17 Export misses the header row"]


if __name__ == "__main__":
    mcp.run()
```

A local server follows a few rules:

- **Standard output is for protocol messages only.** One stray `print()`,
  or a library that writes a progress bar to standard output, corrupts the
  stream, and the host drops the connection. Log to standard error, which
  hosts usually show in their logs. The specification asks clients not to
  treat output on standard error as a sign of failure.
- **Credentials come from the environment.** The specification tells local
  servers not to use MCP's OAuth flow. The user puts a token in the host's
  configuration for the server, or the server reads it from the operating
  system's keychain. Never ask for a secret in a tool argument: the model
  would see it, and so would the conversation's history.
- **A missing credential is a tool error, not a crash.** A server that
  exits at startup shows up in most hosts as "server failed to start". A
  tool error reaches the model, which can tell the user what to do.
- **Exit when standard input closes.** That is how the host ends the
  server, and the SDK handles it. If the server crashes, the host should
  restart it; requests in flight are lost, and nothing in memory survives.
- **Nothing is a session.** One process may serve a conversation for hours,
  but the protocol does not promise that. Revision 2026-07-28 treats the
  open pipe like any other connection: state that spans requests needs a
  handle (Chapter 07).

Hosts that support both old and new revisions start by sending
`server/discover`, to find out which revision the server speaks. The SDK
answers it.

## A remote server over Streamable HTTP

Over HTTP, every message is a `POST` to the server's one address. A tool
call looks like this:

```http
POST /mcp HTTP/1.1
Host: mcp.shop.example
Content-Type: application/json
Accept: application/json, text/event-stream
MCP-Protocol-Version: 2026-07-28
Mcp-Method: tools/call
Mcp-Name: find_products

{"jsonrpc": "2.0", "id": 7, "method": "tools/call",
 "params": {"name": "find_products", "arguments": {"query": "boots"}, "_meta": {...}}}
```

The server answers with a single JSON response, or with a stream of
server-sent events when it sends progress along the way. The SDK answers
with JSON when the handler finishes quickly and sends nothing on the way.
It switches to a stream as soon as the handler reports progress, or after
15 seconds of silence, and then sends a keep-alive comment every 15
seconds, so that proxies do not close the connection as idle.

HTTP status codes carry part of the protocol. The SDK sends these by
itself:

| Status | When |
| --- | --- |
| `200 OK` | The request was handled. A tool error is a `200` too: it is a result (Chapter 06) |
| `202 Accepted` | A notification was accepted. It has no response |
| `400 Bad Request` | The headers and the body disagree (`-32020`), the protocol revision is not supported (`-32022`, with the supported revisions), required fields in `_meta` are missing (`-32602`), or a required client capability is missing (`-32021`) |
| `401 Unauthorized`, `403 Forbidden` | The access token is missing or invalid, or lacks a scope (Chapter 11) |
| `403 Forbidden` | The `Origin` header names a web page that may not call the server |
| `404 Not Found` | The method does not exist (`-32601`) |
| `405 Method Not Allowed` | A `GET` or `DELETE`: the long-lived `GET` stream and explicit session ends of older revisions no longer exist |
| `413 Content Too Large` | The request body is larger than the limit, 4 MiB by default |
| `421 Misdirected Request` | The `Host` header names a host the server does not serve |

Two behaviors matter for tool design:

- **Closing the stream cancels the request.** When the user stops the
  assistant, the client closes the response stream, and the server must
  treat that as a cancellation. Over HTTP, no `notifications/cancelled` is
  sent. Chapter 09 shows how a tool notices and finishes cleanly.
- **A broken stream loses the request.** Revision 2026-07-28 removed the
  resumable streams of earlier revisions. If a proxy cuts the connection,
  the client sends the request again, as a new request with a new ID. A
  tool that changes something must therefore be safe to call twice, for
  example with an idempotency key (Chapter 09).

### Running it in production

A small catalog server, set up for production:

```python
from starlette.requests import Request
from starlette.responses import JSONResponse

from mcp.server import CacheHint, MCPServer
from mcp.server.transport_security import TransportSecuritySettings

HOUR = 3_600_000

mcp = MCPServer(
    "catalog",
    cache_hints={
        "server/discover": CacheHint(ttl_ms=HOUR, scope="public"),
        "tools/list": CacheHint(ttl_ms=HOUR, scope="public"),
    },
)


@mcp.tool()
def find_products(query: str) -> list[str]:
    """Find products in the public catalog whose name contains the query."""
    names = ["Rain jacket", "Rain boots", "Sun hat"]
    return [name for name in names if query.lower() in name.lower()]


@mcp.custom_route("/health", methods=["GET"])
async def health(request: Request) -> JSONResponse:
    return JSONResponse({"status": "ok"})


app = mcp.streamable_http_app(
    transport_security=TransportSecuritySettings(
        allowed_hosts=["mcp.shop.example"],
        allowed_origins=["https://app.shop.example"],
    ),
)
```

`app` is an ASGI application, which Uvicorn serves:
`uvicorn catalog:app --host 0.0.0.0 --port 8000 --workers 4`. Three details:

- **Name the hosts and origins.** An app built for the local computer
  checks the `Host` and `Origin` headers by itself, to stop DNS rebinding
  (Chapter 12). Behind a real host name, list the names the server answers
  to; otherwise the SDK answers every request with `421`. List as origins
  the web applications that call the server from a browser. Desktop hosts
  and hosts that run on servers send no `Origin`, and the SDK lets such
  requests through.
- **A health route** for the load balancer, outside the MCP endpoint and
  without authorization. It says whether the process can answer, not
  whether every system behind it is up.
- **Every worker is an instance.** Four Uvicorn workers are four processes
  with four separate memories, even on one machine. Everything in the next
  section applies to them.

Proxies in front of the server need three settings: no buffering of
`text/event-stream` responses (the SDK sends `X-Accel-Buffering: no` for
proxies that honor it), an idle timeout longer than the keep-alive interval,
and a request timeout longer than your slowest tool call.

## Any instance, any request

Revision 2026-07-28 promises that any instance can answer any request.
Servers must not rely on earlier requests over the same connection, and
should not require that related requests reach the same process. So
whatever spans requests lives where every instance finds it:

| State | Where it lives | Chapter |
| --- | --- | --- |
| Handles and the data behind them | A shared database or cache, with an owner and a lifetime | 07 |
| Keys that protect request state | The same key list on every instance | 07 |
| Tasks, their results, and the work queue | A shared store and a durable queue | 09 |
| Open subscription streams | One instance each; changes reach them through a shared channel | This chapter |
| Rate limits and budgets | Shared counters, or the gateway | 13 |
| Sessions of clients that speak older revisions | The memory of one instance | Below, and 17 |

The last row is the exception. A client of revision 2025-11-25 or earlier
starts with the `initialize` handshake, and the SDK keeps its session in
the memory of the instance that answered. Later requests carry the session
ID in the `Mcp-Session-Id` header, and must reach the same instance. You
have two choices:

- **Sticky routing.** The load balancer sends requests with the same
  `Mcp-Session-Id` to the same instance. The SDK ends sessions after 30
  minutes without requests (later requests get `404`, and the client starts
  over), and refuses new sessions beyond 10,000 per instance with `503`.
- **`stateless_http=True`.** An argument to `streamable_http_app()`. Older
  clients then get no session, and any instance can answer them, but the
  server can no longer send them requests of its own, such as questions to
  the user. Requests of revision 2026-07-28 are not affected either way.

Deployments cut open streams: slow tool calls in progress and subscriptions.
Let instances finish what they are doing before they stop. Stop sending them
new requests, wait for running calls up to a limit, such as Uvicorn's
`--timeout-graceful-shutdown`, and accept that clients send cut requests
again and listen again for changes.

## Gateways and mirrored headers

Every HTTP request of revision 2026-07-28 repeats what is in its body as
headers. `Mcp-Method` names the method; `Mcp-Name` names the tool, the
prompt, or the resource's URI. Tool parameters marked with `x-mcp-header`
are copied into `Mcp-Param-…` headers (Chapter 05). Load balancers,
gateways, and monitoring can act on a request without reading its body:

- **Route** calls to expensive tools to their own pool of instances.
- **Limit** calls per tool, per client, and per tenant (Chapter 13).
- **Log and measure** per method and per tool (Chapter 18).

The server makes the headers trustworthy. It must reject a request whose
headers do not match its body; otherwise, a gateway would limit one tool
while the server runs another. The SDK checks this, and answers a mismatch
with `400` and error `-32020`. A gateway that relies on the headers has
rules of its own:

- **Check the protocol revision first.** Only requests of revisions that
  require the headers are checked by the server. For older ones, read the
  body, or apply no rule that depends on the headers.
- **Forward `Mcp-Param-…` headers you do not know.** The specification
  requires intermediaries to pass them on.
- **Do not mirror secrets.** Headers end up in access logs. The
  specification tells server authors not to mark passwords, keys, tokens,
  or personal data with `x-mcp-header`.

## Discovery and cache hints

`server/discover` tells a client what the server is: the protocol revisions
it speaks, its capabilities, and its name. The catalog server answers:

```json
{
  "resultType": "complete",
  "supportedVersions": ["2026-07-28"],
  "capabilities": {
    "prompts": {"listChanged": true},
    "resources": {"listChanged": true, "subscribe": true},
    "tools": {"listChanged": true}
  },
  "ttlMs": 3600000,
  "cacheScope": "public",
  "_meta": {"io.modelcontextprotocol/serverInfo": {"name": "catalog", "version": ""}}
}
```

Every server must answer `server/discover`, and the SDK does. Clients may
ask, but they do not have to: every request carries the protocol version
and the client's capabilities anyway. If the server has instructions for
the model (Chapter 04), they are part of this result too.

The result ends with *cache hints*, like every result of `tools/list`,
`prompts/list`, `resources/list`, `resources/templates/list`, and
`resources/read`. `ttlMs` says how long a client may reuse the result, and
`cacheScope` says who may share it: with `"public"`, a gateway or caching
proxy may serve the same answer to every user; with `"private"`, a cached
answer serves only the user, or rather the authorization, that it was
fetched for.

The SDK's default is `0` and `"private"`: never reuse, never share. That is
safe, but it makes every client ask again before every use, which is load
for nothing (Chapter 13). Set the hints per method with `cache_hints`, as
the catalog server does, or per result:

| Result | Suggested hints |
| --- | --- |
| `server/discover` | `public`, an hour or more. It changes with releases |
| `tools/list` and `prompts/list`, the same for every user | `public`, as long as you accept clients using an old list after a release |
| `tools/list` that depends on the user's rights | `private`, minutes |
| `resources/read` of documentation or other shared content | `public`, long |
| `resources/read` of the user's own data | `private`, short or `0` |

A few rules come with the hints:

- **The time to live is the staleness you accept.** After a release,
  clients may use the old tool list until it expires. Choose it with that
  in mind, and tell subscribed clients about the change (below).
- **`cacheScope` is no access control.** The server checks the caller on
  every request, whatever it said about caching. And a list that depends
  on the user is `private`, always: Chapter 08 shows the same rule for
  skills.
- **The same scope for all pages** of a list that comes in pages.
- **Interim results are not cached.** An input-required result and the
  answer to a repeated request (Chapter 07) carry no hints.
- **Clients should not poll on the time to live.** The specification asks
  clients that poll anyway to add random delays and to back off. Chapter 13
  covers what to do about clients that do not.

## Subscriptions

A client that wants to hear about changes sends `subscriptions/listen`, a
request whose response stays open as a stream of notifications. It names
what it wants to hear about:

```json
{
  "jsonrpc": "2.0",
  "id": 41,
  "method": "subscriptions/listen",
  "params": {
    "notifications": {
      "toolsListChanged": true,
      "resourceSubscriptions": ["stock://JK-2041-BL"]
    },
    "_meta": {...}
  }
}
```

The server first sends `notifications/subscriptions/acknowledged`, listing
what it agrees to send. After that come the notifications themselves,
`notifications/tools/list_changed` or `notifications/resources/updated`
with the resource's URI, each marked with the ID of the listen request in
`_meta`. The server must not send anything the client did not ask for. A
client may hold several subscriptions at once, and ends one by closing its
stream.

Inside a request, a tool announces a change with `ctx.notify_tools_changed()`
or `ctx.notify_resource_updated(uri)`. Most changes happen outside any
request, though: a stock level changes in the warehouse system, not in an
MCP call. And with several instances, the change happens on one instance
while the subscriber's stream is open on another. The SDK passes every
event through a *subscription bus*, and its default bus reaches only the
streams of its own process. For several instances, give the server a bus
that passes events through a shared channel, such as Redis:

```python
import json
import logging
from collections.abc import Callable

from redis.asyncio import Redis

from mcp.server.subscriptions import ServerEvent
from mcp.shared.subscriptions import event_from_wire, event_to_notification

log = logging.getLogger(__name__)


class RedisSubscriptionBus:
    """Delivers change events to the subscribers of every instance, through Redis pub/sub."""

    def __init__(self, redis: Redis, channel: str) -> None:
        self._redis = redis
        self._channel = channel
        self._listeners: dict[object, Callable[[ServerEvent], None]] = {}

    async def publish(self, event: ServerEvent) -> None:
        notification = event_to_notification(event, {})
        params = notification.params.model_dump(exclude_none=True) if notification.params else {}
        message = json.dumps({"method": notification.method, "params": params})
        await self._redis.publish(self._channel, message)

    def subscribe(self, listener: Callable[[ServerEvent], None]) -> Callable[[], None]:
        token = object()
        self._listeners[token] = listener
        return lambda: self._listeners.pop(token, None)

    async def run(self) -> None:
        """Pass events from Redis to this instance's open streams, while the server runs."""
        async with self._redis.pubsub() as pubsub:
            await pubsub.subscribe(self._channel)
            async for message in pubsub.listen():
                if message["type"] != "message":
                    continue
                data = json.loads(message["data"])
                if (event := event_from_wire(data["method"], data["params"])) is None:
                    continue
                for listener in list(self._listeners.values()):
                    try:
                        listener(event)
                    except Exception:
                        log.exception("a subscription listener failed")
```

`publish` sends an event to every instance; `subscribe` registers one of
this instance's open streams; `run` delivers what arrives from Redis. The
SDK's listen handler does the rest: it filters events per stream, marks
them with the subscription's ID, and ends streams whose clients stopped
reading. A warehouse server uses the bus, and publishes a change that its
stock system reports:

```python
from contextlib import asynccontextmanager

import anyio
from redis.asyncio import Redis

from mcp.server import MCPServer
from mcp.server.subscriptions import ResourceUpdated

from bus import RedisSubscriptionBus

STOCK = {"JK-2041-BL": 12}

bus = RedisSubscriptionBus(Redis.from_url("redis://redis:6379"), channel="warehouse-events")


@asynccontextmanager
async def lifespan(server: MCPServer):
    async with anyio.create_task_group() as tg:
        tg.start_soon(bus.run)
        yield
        tg.cancel_scope.cancel()


mcp = MCPServer("warehouse", subscriptions=bus, lifespan=lifespan)


@mcp.resource("stock://{sku}")
def stock(sku: str) -> str:
    """How many units of a product are in stock."""
    return f"{STOCK.get(sku, 0)} units of {sku} in stock"


async def stock_changed(sku: str, units: int) -> None:
    """Called by the stock system's event consumer, outside any MCP request."""
    STOCK[sku] = units
    await bus.publish(ResourceUpdated(uri=f"stock://{sku}"))
```

A client subscribed on one instance hears about a change published on
another. Some things to plan for:

- **A notification says only that something changed.** The client reads
  the resource again, with its own token, and the read checks its rights.
  The SDK does not check whether a client may read the URIs it subscribes
  to, so a subscription reveals when a resource changes. Keep secrets out
  of URIs, and give resources of different users URIs of their own.
- **Delivery is not guaranteed.** Events are not stored or replayed. A
  client whose stream breaks listens again and reads what it cares about,
  so a lost event costs a refresh, not correctness.
- **Streams are a limited resource.** The SDK's listen handler accepts
  1,024 streams per instance by default, and refuses more. Every stream
  holds a connection through the load balancer for as long as it is open.
- **Clients of older revisions** subscribed with `resources/subscribe` and
  received notifications on their session. The SDK still serves them, with
  `ctx.session.send_resource_updated(uri)` (Chapter 17).

## Local servers over HTTP

Some local servers listen on HTTP instead of stdio, for example because a
browser-based tool calls them, or several applications share one process.
That brings the remote server's exposure to the user's computer: every web
page the user opens can try to send requests to `localhost`. If you must
use HTTP locally:

- **Listen on `127.0.0.1` only,** never on all addresses. That is the SDK's
  default.
- **Keep the `Host` and `Origin` checks.** The SDK turns them on by itself
  for an app built for the local computer. Chapter 12 explains the attack
  they stop.
- **Require a secret,** such as a random token that the host passes to the
  server when it starts it, or listen on a Unix socket that only the user
  can open.

The simpler answer is stdio, which only the host that started the server can
reach.

## Checklist

- [ ] A local server writes nothing but protocol messages to standard
  output, logs to standard error, and reads credentials from the
  environment or the keychain, never from tool arguments.
- [ ] A remote server answers on one address, and its tools are safe to
  call twice, because a broken stream makes the client send a request
  again.
- [ ] Tools notice cancellation and stop cleanly.
- [ ] Proxies do not buffer event streams, and their timeouts are longer
  than the keep-alive interval and the slowest tool call.
- [ ] The `Host` and `Origin` checks name the real host and the web
  applications that may call the server.
- [ ] Nothing that spans requests lives in one instance's memory. Older
  clients get sticky routing, or `stateless_http=True`.
- [ ] Gateways act on mirrored headers only for requests whose revision
  requires them, forward unknown `Mcp-Param-…` headers, and no secret is
  mirrored into a header.
- [ ] Every cacheable result has hints chosen on purpose: `public` only
  for what is the same for everyone, and a time to live you accept as
  staleness after a release.
- [ ] Changes reach the subscribers of every instance, through a shared
  bus, and resource URIs contain no secrets.
- [ ] A local server that must use HTTP listens on `127.0.0.1` only and
  requires a secret.
