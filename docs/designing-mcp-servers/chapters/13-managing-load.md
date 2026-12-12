# 13 — Managing load

!!! abstract "In short"
    - Agents never tire, call tools in parallel, and retry in loops. A few
      hundred agents can cause more load than thousands of people. Size
      every limit for agents.
    - Put each control where the information it needs lives: floods at the
      gateway, limits per tool and per caller in the server, and protection
      of databases and services in front of them.
    - Count by who is calling, from the token, never by connection or IP
      address. Weight each tool by what a call costs.
    - A limit must tell the model what to do: when to try again, what to do
      instead, or that trying again will not help. A limit without a way
      forward makes agents loop.
    - The cheapest load is the load that never happens: batch tools,
      filters, small pages, cache hints, subscriptions, and sensible polling
      intervals.
    - Timeouts and circuit breakers protect the systems behind the server.
      Shed load early when overloaded, and keep an off switch for every
      tool.

At nine on a Monday, a scheduled job starts a reporting agent for each of
400 sales representatives. Each agent asks the orders server for the
week's orders of every one of its customers, several calls at a time. The
order database, sized for the shop's website, slows down. Tool calls that
took a tenth of a second now take twenty, hosts give up waiting, and the
models call again. Ten minutes later, the database stops answering, and
the shop's website with it. Every request was valid, and nobody attacked
anything.

This chapter covers how an MCP server survives its callers: where each
control belongs, limits that count what calls cost, messages that make
agents slow down, tools that cause less load, protection for the systems
behind the server, and off switches. The
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/08-agent-scale-traffic.md)
covers agent-scale traffic for an application with REST and MCP adapters,
including idempotency, limits on how much may change, and approvals; this
chapter adds what is specific to MCP servers.

## Why agent traffic is different

| How agents behave | What it does to the server |
| --- | --- |
| They never tire. A person reads a result for a minute; an agent calls the next tool within a second | Many times the load of a person, per user |
| They call in parallel. Hosts run several tool calls of one turn at once, and agents start sub-agents | Bursts from a single user |
| They retry. A model that gets an error or no answer often calls again at once, with the same arguments or slightly different ones | A slow server gets more calls, not fewer |
| They act on vague requests. "Check all my customers" becomes one call per customer | Fan-out nobody planned for |
| They start together. Scheduled jobs start on the hour, for every user at once | Peaks at nine o'clock |
| Their hosts check in. Hosts fetch discovery results and tool lists, check tasks, and listen again after a break | Load without any tool call |

The worst case combines the first three: a model that misreads an error
can call the same tool hundreds of times in one conversation, as fast as
the server answers. Limits that were set for people never trigger, because
people never did that.

## Where each control belongs

| Layer | Controls | What it knows |
| --- | --- | --- |
| Gateway or load balancer | Request rate per client and tenant, request size, blocked clients, shedding when overloaded; rules per tool through `Mcp-Method` and `Mcp-Name` (Chapter 10) | The client and tenant from the token, and the mirrored headers. Not what a call will cost |
| The server | Limits per caller weighted by tool, concurrency per caller, budgets, off switches per tool, messages written for the model | The tool, its arguments, the caller, and what a call costs |
| The tools | Limits per call: page sizes, IDs per batch, rows per export | The arguments |
| In front of databases and services | Timeouts, connection pools, limits per dependency, circuit breakers | How each dependency is doing |

The gateway is the cheapest place to turn a request away, and the only
place that protects the server itself. The server is the only place that
knows what a call costs and can tell the model what to do instead. Use
both: coarse limits at the gateway, and fine ones in the server.

## Count by caller, not by connection

The protocol has no sessions (Chapter 10), and connections say little
about who is calling. A hosted assistant serves thousands of users from a
few IP addresses, so a limit per address punishes all of them for one
user's agent. One agent, in turn, can open many connections. Count against
the identities in the token instead (Chapter 11):

- **The user,** from the `sub` claim: one person's agents together.
- **The client,** from the client ID: one application, such as a hosted
  assistant or a company's own agent.
- **The tenant,** from a claim your identity provider sets: one customer
  company, for limits and budgets from its contract.
- **The tool,** from the request: what is being called.

A machine client without a user counts as its own caller, through its
client ID (Chapter 11). A server without authorization can count only by
client, or by address at the gateway, which is one more reason to require
a token for anything that costs much.

## Limits in the server

The SDK lets a server run *middleware*: functions that see every request
before the server handles it. Middleware fits limits that apply to every
tool. Here are two:

```python
import math
import time
from collections import Counter
from dataclasses import dataclass

from mcp.server.auth.middleware.auth_context import get_access_token
from mcp.types import CallToolResult, TextContent


def caller_key() -> str:
    token = get_access_token()
    return (token.subject or token.client_id) if token else "local"  # never the connection or IP


def tool_error(text: str) -> CallToolResult:
    return CallToolResult(content=[TextContent(type="text", text=text)], is_error=True)


@dataclass
class Bucket:
    units: float
    updated: float


class ToolLimits:
    """Off switches per tool, and a rate limit per caller, weighted by what each tool costs."""

    def __init__(
        self, per_minute: int, costs: dict[str, int], hints: dict[str, str], switched_off: set[str]
    ) -> None:
        self.per_minute = per_minute
        self.costs = costs
        self.hints = hints  # what to do instead, per tool
        self.switched_off = switched_off  # read from your configuration service, not from code
        self.buckets: dict[str, Bucket] = {}

    async def __call__(self, ctx, call_next):
        if ctx.method != "tools/call":
            return await call_next(ctx)
        tool = (ctx.params or {}).get("name", "")
        if tool in self.switched_off:
            return tool_error(f"{tool} is switched off for now. Tell the user, and do not retry.")
        cost = self.costs.get(tool, 1)
        now = time.monotonic()
        bucket = self.buckets.setdefault(caller_key(), Bucket(self.per_minute, now))
        refill = (now - bucket.updated) * self.per_minute / 60
        bucket.units, bucket.updated = min(self.per_minute, bucket.units + refill), now
        if bucket.units < cost:
            wait = math.ceil((cost - bucket.units) * 60 / self.per_minute)
            unit = "second" if wait == 1 else "seconds"
            message = f"Rate limit reached for {tool}. Wait {wait} {unit} or more."
            return tool_error(f"{message} {self.hints.get(tool, '')}".strip())
        bucket.units -= cost
        return await call_next(ctx)
```

`ToolLimits` gives every caller a bucket of units that refills
continuously, `per_minute` units a minute. Each call takes as many units as
its tool costs, so a caller can spend a burst at once, but not more than
the rate on average. This is a *token bucket*, the usual algorithm for rate
limits; the sample calls its tokens units, because this book has enough
tokens already.

- **Units, not calls.** A call to `get_order` reads one row; a call to
  `search_orders` scans an index. Counting both as one request lets a
  caller who only searches cause many times the load of one who only
  reads. Weigh each tool by what it costs your systems: rows read, time
  taken, or money spent on a paid service behind it.
- **The limit answers the model.** A refused call returns a tool result
  with `isError: true`, so the model reads it. The message says how long to
  wait, and the hint for the tool says what to do instead.
- **Off switches come first.** A tool that is switched off answers with a
  message that tells the model to stop, whatever its bucket holds. More on
  switches below.
- **The caller comes from the token.** `caller_key()` takes the user, or the
  client for a machine client. Without a token, as over stdio and in tests
  with the in-memory client, all calls share one key.

Middleware sees requests before the SDK checks them, so `ctx.params` is the
request's raw parameters, and the tool name may not even exist; unknown
names cost one unit and fail later. The SDK marks the middleware interface
as provisional: it may change in a later 2.x release, so keep middleware
small and covered by tests.

A rate limit misses slow calls. Sixty calls a minute are harmless when each
takes a tenth of a second, and fill thirty workers when each takes thirty.
So the second middleware limits how many calls a caller has running at
once:

```python
class ConcurrencyLimit:
    """At most a few calls at a time per caller, so one agent cannot occupy every worker."""

    def __init__(self, per_caller: int) -> None:
        self.per_caller = per_caller
        self.running: Counter[str] = Counter()

    async def __call__(self, ctx, call_next):
        if ctx.method != "tools/call":
            return await call_next(ctx)
        key = caller_key()
        if self.running[key] >= self.per_caller:
            return tool_error("Too many calls at once. Wait for the running ones to finish.")
        self.running[key] += 1
        try:
            return await call_next(ctx)
        finally:
            self.running[key] -= 1
```

It turns extra calls away instead of letting them wait. A waiting call
holds a connection and uses up the time the host waits for an answer, and
the model learns nothing from it. A refusal is answered at once, and tells
the model why.

The orders server uses both:

```python
import anyio

from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

from limits import ConcurrencyLimit, ToolLimits


async def query_orders(customer: str) -> str:  # stands in for the order database
    await anyio.sleep(0.1)
    return f"3 orders for {customer}"


mcp = MCPServer(
    "orders",
    middleware=[
        ToolLimits(
            per_minute=60,
            costs={"get_order": 1, "search_orders": 5},
            hints={"get_order": "For many orders, use search_orders with a filter instead."},
            switched_off=set(),
        ),
        ConcurrencyLimit(per_caller=4),
    ],
)


@mcp.tool()
async def get_order(order_number: str) -> str:
    """Show one order in full."""
    return f"Order {order_number}: processing"


@mcp.tool()
async def search_orders(customer: str) -> str:
    """Find a customer's orders."""
    try:
        with anyio.fail_after(5):  # well below the time a host waits for a tool call
            return await query_orders(customer)
    except TimeoutError:
        raise ToolError("The order database is slow right now. Try again in a minute.") from None
```

Middleware runs in the order of the list, the first one outermost. A call
that is switched off or over its rate never counts as running. With these
settings, a caller can search twelve times in a burst, and then once every
five seconds. A search beyond that gets "Rate limit reached for
search_orders. Wait 4 seconds or more." A call to `get_order` beyond its
limit also gets the hint: "For many orders, use search_orders with a filter
instead." The timeout in `search_orders` is covered below.

The buckets and counters live in the memory of one process. That is right
for a local server, and wrong for a remote one: with six instances, a
caller gets six times the limit, and every restart resets it (Chapter 10).
In production, keep the counters in a shared store, such as Redis, with
one atomic update per call. Or let the gateway enforce limits per caller,
and keep in the server only what the gateway cannot know.

## Budgets

A rate limit protects the next minute. A *budget* protects the month: it
caps the total that a tenant, a client, or a user may cause in a period.

- **Count what costs money or risk:** weighted units per day, rows
  exported, messages sent, model tokens if the server calls a model, and
  fees for a paid service behind it.
- **Set budgets from contracts and normal use.** A tenant's budget comes
  from what it pays for. A user's budget within it starts at several times
  what a typical day needs, and is adjusted from the measurements in
  Chapter 18.
- **Say that retrying will not help.** "Your company's export budget for
  today is used up: 5,000 of 5,000 rows. It renews at midnight UTC. Do not
  retry; tell the user." A model that does not know the difference between
  a rate limit and a budget keeps trying.
- **Warn people, not the model.** Tell a tenant's administrator when the
  budget is 80 percent used. A warning in every result costs tokens and
  helps no one in the conversation.
- **Limit what can change.** Budgets for consequential actions, such as at
  most 50 records per export and 500 per day, turn an injected instruction
  or a runaway loop into an incident instead of a disaster (Chapter 12).

Budgets also catch the loops that rate limits only slow down. An agent that
calls the same tool around the clock never exceeds a rate, but it runs out
of budget.

## Telling agents to slow down

The specification requires servers to rate limit tool calls, but leaves
the how to the server: it defines no error code for a limit and no
`Retry-After`. What the caller learns depends on where the limit sits:

| Where | Signal | Who reads it |
| --- | --- | --- |
| Gateway, for a whole HTTP request | `429 Too Many Requests` with `Retry-After`, or `503 Service Unavailable` when overloaded | The client. Some wait and retry by themselves; others fail the call, and the model reads a generic error |
| Server, for one tool call | A tool result with `isError: true` and a message | The model, which can wait, choose another tool, or tell the user |
| Task results | `pollIntervalMs` (Chapter 09) | The client, which should check no more often |
| List and discovery results | `ttlMs` (Chapter 10) | The client, which may reuse the result that long |

Use the gateway for floods, where the caller deserves no explanation, and
the server for limits that a model should understand. Give discovery and
tool lists their own, generous limits at the gateway: a host without a
tool list cannot work at all, and these requests are cheap when cache
hints are set.

A limit message follows the rules for errors from Chapter 06, with extra
care for what comes next:

| Situation | Message |
| --- | --- |
| Rate limit | Rate limit reached for get_order. Wait 3 seconds or more. For many orders, use search_orders with a filter instead. |
| Too many calls at once | Too many calls at once. Wait for the running ones to finish. |
| Budget used up | Your company's export budget for today is used up. It renews at midnight UTC. Do not retry; tell the user. |
| Tool switched off | search_orders is switched off for now. Tell the user, and do not retry. |
| Slow system behind the server | The order database is slow right now. Try again in a minute. |

Every message says that the call was refused, not that it failed halfway;
how long to wait, in seconds, or that waiting will not help; and, where
there is one, a better way to reach the goal. "Use the batch tool" turns a
hundred calls into one.

## Designing for less load

Load that never happens needs no limit. Most of it is avoided by the tool
design from Part II and Part III:

| Design | What it saves | Chapter |
| --- | --- | --- |
| A tool for the goal, not one per step | Calls per task | 04 |
| A batch tool, such as `get_orders` with up to 50 order numbers | Fifty calls become one | Below |
| Filters and counts in the tool | Pages read only to count or to filter | 05 |
| Small default pages, with a maximum | Rows read and sent | 06 |
| Long cache hints for lists that change with releases | Repeated discovery and tool lists | 10 |
| Subscriptions instead of polling | Reads of resources that did not change | 10 |
| Tasks for slow work, with a `pollIntervalMs` that suits the work | Calls held open, retries after timeouts, needless checks | 09 |
| Errors that say what to do | Retry loops | 06 |

A *batch tool* takes a list instead of a single item, with a maximum
length in its schema. It answers one call where the model would have made
fifty, and lets the server read all items in one query. Its cost should
grow with the number of items: a fixed cost per tool, as in `ToolLimits`,
would make a batch of fifty as cheap as a single call. Point to batch tools
and searches in the descriptions and limit messages of single-item tools,
as the hint for `get_order` points to `search_orders`.

Models also repeat themselves. A model that did not understand an answer
often asks the same question again, seconds later, with the same
arguments. For reading tools, keep answers for a few seconds per user and
arguments, and answer a repeat from there without touching the database.
For changing tools, an idempotency key or a check of the current state
makes a repeat harmless (Chapter 09).

## Protecting the systems behind the server

The database, the search index, and the paid services behind the server
have limits of their own, and usually other users too, such as the shop's
website. Protect them in front of each one:

- **Timeouts below the host's.** Hosts stop waiting for a tool call after
  some time, from tens of seconds to several minutes, depending on the
  host. Work that goes on after that is wasted, and the model's retry
  adds more. `search_orders` gives up after five seconds with
  `anyio.fail_after`, and returns a message the model can act on. Work
  that is slow by nature becomes a task (Chapter 09).
- **Stop when the call is cancelled.** When the user stops the assistant,
  the client closes the stream, and the SDK cancels the tool. Let the
  cancellation reach the query, and do not catch it (Chapter 09).
- **Separate pools.** Give each dependency its own connection pool, and
  expensive tools their own limit, so that slow exports cannot take the
  connections that `get_order` needs. This pattern is called a
  *bulkhead*.
- **Circuit breakers.** After many failures in a row, stop calling the
  failing system for a while, and answer at once: "The order database is
  unavailable. Try again in a few minutes." A fast refusal costs less than
  a slow failure, for everyone, and gives the system time to recover.
- **Few retries.** Retry a failed call to a dependency once at most, after
  a random delay. The model retries too, and the host may as well; retries
  in three layers multiply.
- **Stay below the provider's limit.** For a paid service with a rate
  limit, slow down before it refuses: a bucket shared by all instances,
  set somewhat below the provider's limit.

## Shedding load

When the server itself is overloaded, it is better to answer some requests
at once with "no" than all of them late. That is *load shedding*.

- **Shed in front of the server.** A limit on the number of requests each
  instance works on at a time, answered with `503` and `Retry-After`.
  Uvicorn's `--limit-concurrency` option does this for one process;
  gateways and load balancers do it for all of them.
- **Shed the expensive work first.** Mirrored headers tell the gateway
  which tool a request calls (Chapter 10). Keep answering discovery, tool
  lists, and cheap tools; turn away exports and searches.
- **Keep the SDK's limits.** The SDK answers request bodies larger than
  4 MiB with `413`, refuses listen requests beyond 1,024 open
  subscriptions per instance, and, for clients of older revisions, answers
  with `503` beyond 10,000 sessions per instance. `streamable_http_app()`
  takes `max_request_body_size` and `max_sessions`: lower them if your
  instances are small, and raise them only when measurements show the
  need.
- **Scale for growth, shed for bursts.** New instances take a minute or
  more to start. They help with load that grows over the morning, not
  with a burst that arrives within seconds.

## Off switches

When something goes wrong at machine speed, there is no time for a
release. An *off switch* is a setting that stops part of the server within
a minute:

| Switch | When to use it |
| --- | --- |
| One tool | The tool is broken, misused, or its system is down |
| One client | An application loops or misbehaves |
| One user or tenant | An account is abused or compromised |
| All tools that change something | An incident in which the data may be wrong |
| The whole server | The last resort. The website and the other channels keep running |

- **Read switches from configuration, not from code,** and check them on
  every call, as `switched_off` in `ToolLimits` does. A switch that needs a
  release is no switch.
- **Keep the tool in the list.** A switched-off tool still appears in
  `tools/list`, and answers with a message that tells the model to stop
  and tell the user. Removing it would change the tool list in the middle
  of conversations, which confuses the model and defeats the host's
  caches (Chapter 04 and Chapter 14). Remove a tool that stays off for
  good with the next release.
- **Practice.** Flip every switch in a drill, and measure how long it
  takes until no more calls get through.

## Local servers

A local server has one user, but it runs on that user's computer, which is
doing everything else too. An agent that runs thirty `git` processes in
parallel, or reads a 4 GB log file, makes the whole computer slow, and the
user blames the assistant.

- **Limit parallel work.** An `anyio.CapacityLimiter` around subprocesses
  and heavy work keeps it to a few at a time, however many calls arrive.
- **Limit sizes.** Cap the files a tool reads, the output it keeps from a
  command, and the result it returns (Chapter 14).
- **Limit time.** Give subprocesses a timeout, and end them when the call
  is cancelled (Chapter 09).
- **Leave nothing running.** No background work that outlives its calls,
  and exit when standard input closes (Chapter 10).
- **Watch, do not poll.** React to file system events instead of scanning a
  directory every second.

## Testing with agent-like load

Ordinary load tests simulate many users working at human speed. Add tests
that simulate a few callers at machine speed: one user with fifty calls in
parallel, the same call in a loop, a slow dependency with timeouts and
retries, a scheduled start of hundreds of agents at once, and every off
switch. Chapter 15 covers these tests. In production, watch calls per
caller and minute, refusals per tool, and identical calls repeated; the
last one is often the first sign of a loop (Chapter 18).

## Checklist

- [ ] Limits count per user, client, and tenant from the token, never per
  connection or IP address.
- [ ] Each tool has a cost, and limits count units, not calls.
- [ ] A concurrency limit per caller keeps slow calls from taking every
  worker.
- [ ] All instances share the counters, or the gateway enforces the
  limits.
- [ ] Budgets cap what a tenant and a user may cost, and change, per day.
- [ ] Limit messages say how long to wait and what to do instead. Budget
  and switch messages say not to retry.
- [ ] The gateway answers floods with `429` and overload with `503`, both
  with `Retry-After`, and gives discovery and tool lists their own limits.
- [ ] Batch tools, filters, small pages, cache hints, subscriptions, and
  polling intervals keep load low.
- [ ] Repeated identical reads are answered from a short cache; repeated
  changes are harmless.
- [ ] Calls to databases and services have timeouts below the host's,
  their own pools, circuit breakers, and few retries.
- [ ] Every tool, client, and tenant can be switched off within a minute,
  without a release. Switched-off tools stay listed and say so.
- [ ] Local servers limit parallel subprocesses, sizes, and time, and stop
  work when a call is cancelled.
- [ ] Load tests include bursts, loops, slow dependencies, and switch
  drills.
