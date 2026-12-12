# 18 — Operations

!!! abstract "In short"
    - Follow each request from the host through the server into the
      systems behind it. MCP carries trace context in `_meta`, and the SDK
      creates a span for every request.
    - Measure per tool: calls, errors, duration, and the size of results in
      tokens, and the protocol revision of requests. Count per client and
      per user from the logs.
    - Log every tool call without its arguments and results. They contain
      personal data, and content written by others. Name users by
      pseudonyms.
    - Alert on what users and agents feel: errors and slow answers per tool,
      limits that refuse many calls, results that grow, and loops.
    - Prepare for incidents specific to MCP: a looping agent, injected
      content, a leaked token, a changed tool. Off switches and the tool
      lock make them short.

On Monday morning, users report that the assistant "hangs" when they ask
about orders. The host's team sees slow tool calls to the orders server.
The orders team sees nothing unusual: average response times are fine,
and there are no errors. It takes two hours to find out that one tool,
`search_orders`, takes thirty seconds for customers with many orders, that
it is called mostly by one partner's agent in a loop, and that the
average hid it among thousands of fast `get_order` calls.

Operating an MCP server is operating a service, with three differences:
the callers are agents, the interesting unit is the tool and the task
rather than the request, and what passes through contains users' data and
other people's text. This chapter covers traces, metrics, logs, alerts,
and incidents for MCP servers. The
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/14-operations.md)
covers operating an AI-ready application in general.

## What to observe

| Signal | Answers | Contains |
| --- | --- | --- |
| Traces | Where did the time go in this request, from the host into the database? | Methods, tools, durations, errors |
| Metrics | How are the tools doing, and who uses them how much? | Counts and durations per tool, client, and revision |
| Logs | What happened in this call, and which calls belong together? | One line per tool call, without content |
| Audit records | Who did what, with which client, on whose behalf? | Consequential actions, kept for as long as the law requires |

## Traces from the host into the systems behind

The specification reserves three keys in a request's `_meta` for
OpenTelemetry: `traceparent`, `tracestate`, and `baggage`, in the W3C
formats. A host that traces its own work puts the trace context there,
and the server continues the trace. Unlike HTTP headers, this works over
stdio too.

The Python SDK creates a span for every request it receives, with no code
of yours: a span named after the method and the tool, such as `tools/call
get_order`, with the attributes `mcp.method.name`, `mcp.protocol.version`,
`jsonrpc.request.id`, and, for tool calls, `gen_ai.tool.name`. A tool
error sets the attribute `error.type`. When the request carries trace context,
the span continues the host's trace; otherwise it starts a new one.

The SDK only uses OpenTelemetry's API. Nothing is sent anywhere until the
server sets up the OpenTelemetry SDK with an exporter:

```python
from opentelemetry import metrics, trace
from opentelemetry.exporter.otlp.proto.http.metric_exporter import OTLPMetricExporter
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.sdk.metrics import MeterProvider
from opentelemetry.sdk.metrics.export import PeriodicExportingMetricReader
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor


def start_telemetry(service: str, version: str) -> None:
    """Send traces and metrics to the collector named in OTEL_EXPORTER_OTLP_ENDPOINT."""
    resource = Resource.create({"service.name": service, "service.version": version})
    tracing = TracerProvider(resource=resource)
    tracing.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
    trace.set_tracer_provider(tracing)
    reader = PeriodicExportingMetricReader(OTLPMetricExporter())
    metrics.set_meter_provider(MeterProvider(resource=resource, metric_readers=[reader]))
```

The traces then go to the collector of your monitoring system, with the
service's name and version, so that a slow release can be told from the
one before. Continue them into the systems behind the server with
OpenTelemetry's instrumentation for your HTTP client and database driver:
a span for each query shows whether `search_orders` is slow, or the
database.

The attribute names follow OpenTelemetry's semantic conventions for MCP,
which are still in development. Some details differ between the
conventions and the SDK, such as the value that marks a tool error, so
build dashboards on what your server actually records.

## Metrics per tool

The SDK's spans give durations per request, but averages over spans hide
what the story at the start of this chapter needed: the slow tool and the
caller behind it. A middleware records what the server needs, and one log
line per tool call:

```python
import hashlib
import hmac
import json
import logging
import os
import time

from opentelemetry import metrics, trace

from mcp.server.auth.middleware.auth_context import get_access_token

log = logging.getLogger("orders.calls")
meter = metrics.get_meter("orders")
durations = meter.create_histogram(
    "mcp.server.operation.duration", unit="s", description="Time to answer an MCP request"
)
result_sizes = meter.create_histogram(
    "orders.tool.result.tokens", unit="{token}", description="Estimated size of tool results"
)
PSEUDONYM_KEY = os.environ["PSEUDONYM_KEY"].encode()  # secret, so that nobody can reverse them


def pseudonym(subject: str) -> str:
    """The same user always gets the same pseudonym, which names nobody."""
    return hmac.new(PSEUDONYM_KEY, subject.encode(), hashlib.sha256).hexdigest()[:16]


def as_dict(result) -> dict:
    return result.model_dump(by_alias=True) if hasattr(result, "model_dump") else result


async def observe(ctx, call_next):
    """Measure every request, and log every tool call: without arguments, results, or names."""
    start = time.perf_counter()
    tool = (ctx.params or {}).get("name") if ctx.method == "tools/call" else None
    attributes = {"mcp.method.name": ctx.method, "mcp.protocol.version": ctx.protocol_version}
    if tool:
        attributes["gen_ai.tool.name"] = tool
    outcome, tokens = "exception", 0
    try:
        result = await call_next(ctx)
        outcome = "ok"
        if tool:
            data = as_dict(result)
            outcome = "tool_error" if data.get("isError") else "ok"
            tokens = round(sum(len(block.get("text", "")) for block in data["content"]) / 4)
        return result
    finally:
        if outcome != "ok":
            attributes["error.type"] = outcome
        durations.record(time.perf_counter() - start, attributes)
        if tool:
            result_sizes.record(tokens, {"gen_ai.tool.name": tool})
            token = get_access_token()
            log.info(json.dumps({
                "tool": tool,
                "outcome": outcome,
                "ms": round((time.perf_counter() - start) * 1000),
                "result_tokens": tokens,
                "client": token.client_id if token else None,
                "user": pseudonym(token.subject) if token and token.subject else None,
                "trace_id": format(trace.get_current_span().get_span_context().trace_id, "032x"),
            }))
```

It records two metrics:

- **`mcp.server.operation.duration`**, the duration metric that the
  semantic conventions define, per method, tool, outcome, and protocol
  revision. Percentiles per tool show the slow tool; the outcome shows tool
  errors next to failures; the revision shows how many requests still come
  from older clients (Chapter 17).
- **`orders.tool.result.tokens`**, the size of each result, estimated as
  in Chapter 14. Its largest values per tool show where a limit is
  missing. The name starts with the service's own prefix, because the
  conventions define no such metric.

Metric attributes must have few values. Tools, methods, outcomes, and
revisions are fine. User IDs are not: they make a metric as large as the
user base, and they are personal data. Calls per user and per client
belong in the logs, where monitoring systems can count them when needed.

The SDK hands the middleware the result as a plain dictionary in the
form it will be sent; results from other middleware, such as the limits of
Chapter 13, may be objects. `as_dict` accepts both.

The server registers the middleware, and starts telemetry when it runs:

```python
from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

from observe import observe
from telemetry import start_telemetry

VERSION = "3.1.0"

mcp = MCPServer("orders", version=VERSION, middleware=[observe])


@mcp.tool()
def get_order(order_number: str) -> str:
    """Show one order in full."""
    if order_number != "A-1001":
        raise ToolError(f"The user has no order {order_number}.")
    return "Order A-1001: processing, 2 items, 59.90 EUR"


def main() -> None:
    start_telemetry("orders", VERSION)
    mcp.run(transport="streamable-http")
```

The meter and the histograms exist before `start_telemetry` runs;
OpenTelemetry connects them to the real provider once it is set. Tests
set up an in-memory provider instead, and check what was recorded.

## Logs without personal data

Each tool call produces one line:

```json
{"tool": "get_order", "outcome": "ok", "ms": 1, "result_tokens": 11, "client": "support-copilot", "user": "6dd878610a1b3b45", "trace_id": "5d57f29a78ce413960cd9fd627dfbebe"}
```

What it leaves out matters as much as what it contains:

- **No arguments and no results.** They contain order numbers, addresses,
  and messages, and they contain text written by others, including
  injected instructions that log viewers may render (Chapter 12). The
  semantic conventions treat them as sensitive too, and record them only
  when switched on. If you need them to debug, switch them on for one
  client, for an hour, with access for few people.
- **Pseudonyms instead of users.** A keyed hash gives each user the same
  pseudonym in every line, so that the calls of one user can be counted
  and followed, without naming anyone. Whoever holds the key can check a
  given user's pseudonym, so keep the key with the same care as the user
  data.
- **The trace ID,** which joins the line to the trace, and the trace to
  the host's.
- **No tokens and no secrets,** ever. Check what the libraries you use
  log, especially at debug level.

Consequential actions also need an audit record: who did what, on whose
behalf, with which client and scopes, and the outcome. That record names
the user, because its purpose is accountability, and it is kept apart
from operational logs, with stricter access and the retention the law
requires.

MCP has no identifier for one run of an agent. Calls that belong to one
task are joined by the host's trace, when the host sends one, or by
client, user, and time. Measure tasks in evaluations (Chapter 16), and use
production data to find the tasks worth evaluating.

## Dashboards and alerts

| Signal | Shows | Alert when |
| --- | --- | --- |
| Error share per tool | Broken tools, or systems behind them | It rises well above its usual level |
| Duration percentiles per tool | Slow tools, slow dependencies | The slowest calls approach the time hosts wait |
| Refusals per tool and client | Limits that bite, agents that loop (Chapter 13) | One client gets most of the refusals |
| Calls per user and minute | Fan-out, loops | A user far above the usual maximum |
| Identical calls in a row | Loops | The same call many times within minutes |
| Result size per tool | Missing limits (Chapter 14) | The largest results grow |
| Budgets used per tenant | Cost, abuse (Chapter 13) | A tenant nears its budget early in the period |
| Requests per protocol revision | Who still uses old revisions (Chapter 17) | Only for planning |
| Calls to deprecated and retired tools | Who still depends on them (Chapter 17) | Only for planning |
| Untrusted content followed by an export or a message | Possible injection (Chapter 12) | Every time, for review |

Alert on what callers feel, per tool: averages over all tools hide the
one that fails. And send each alert to someone who can act on it: a loop
to whoever can switch off a client, a slow database to its owners.

## Incidents

Most incidents are those of any service. A few are specific to MCP, and
the first minutes decide how much damage they do:

| Incident | First step | Then |
| --- | --- | --- |
| An agent loops, or floods a tool | Switch off the client or the tool (Chapter 13) | Tell the client's owner; add a limit or a better error message |
| A tool returns injected content that led to actions | Switch off the tool's consequential partners, such as sending or exporting | Find affected users through the audit records; close the way out (Chapter 12) |
| A token leaked | Revoke it at the authorization server | Check what it was used for in the logs; check that tokens for other servers are refused (Chapter 11) |
| Tool definitions changed unexpectedly | Compare the published list with the lock file (Chapter 15) | Roll back, and find how the change got into the release (Chapter 12) |
| A host sends malformed requests after an update | Check the revision and client in the logs | Tell the host's makers; block the client version if it does harm |
| A system behind the server fails | Let the circuit breaker answer fast (Chapter 13) | Say so in tool errors, so models tell users instead of retrying |

After each incident, add what would have caught it earlier: a test, an
evaluation case, a limit, or an alert. And practice the off switches
before you need them.

## Checklist

- [ ] The OpenTelemetry SDK is set up with an exporter, so the SDK's spans
  reach your monitoring.
- [ ] Traces continue into the systems behind the server.
- [ ] Metrics show durations and outcomes per tool, and the protocol
  revision of requests.
- [ ] The size of results is measured per tool.
- [ ] Metric attributes contain no user IDs or other values without limit.
- [ ] Every tool call is logged without arguments, results, or secrets,
  with a pseudonym for the user and the trace ID.
- [ ] Consequential actions have an audit record, kept apart from
  operational logs.
- [ ] Alerts watch errors, durations, refusals, loops, and result sizes
  per tool, and reach someone who can act.
- [ ] Runbooks cover looping agents, injected content, leaked tokens, and
  changed tool definitions.
- [ ] Every incident ends with a new test, evaluation case, limit, or
  alert.
