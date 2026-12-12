# 17 — Versioning and change

!!! abstract "In short"
    - A server serves several protocol revisions at once, for as long as
      hosts use them. Revision 2026-07-28 and the older ones differ in
      sessions, input requests, and subscriptions.
    - The protocol changes every six months. Deprecated features stay for
      at least twelve months; follow the changelog and test with SDK
      betas.
    - Tools are a public interface without version numbers. Adding is safe;
      removing, renaming, and new required parameters break agents,
      skills, and programs. Check every release for breaking changes.
    - Retire a tool in steps: add the replacement, mark the old one, watch
      its use, remove it, and answer calls to it with directions for a
      while.
    - Descriptions, skills, and instructions change behavior without
      breaking anything. Evaluate them before release.

The orders team renamed `search_orders` to `find_orders`, because the new
tool could filter by state. Within an hour, a customer's reporting agent
failed every morning run: its skill named `search_orders`, and the call
now ended with "Unknown tool". A partner's program that read the
`total` field of each result failed too, because the new results called it
`amount`. Neither the skill nor the program belonged to the team, and
neither was in its tests.

An MCP server's interface is used by models, by skills that others wrote,
by programs, and by hosts that cache it. This chapter covers how it
changes without breaking them: several protocol revisions at once,
changes in the protocol itself, changes to tools, retiring tools, and
telling clients about changes.

## What changes

| What | Who depends on it | Chapter |
| --- | --- | --- |
| The protocol revision | Hosts and their SDKs | This chapter |
| Extensions | Hosts that support them | This chapter, 08, 09 |
| Tool names and input schemas | Models, skills, programs | This chapter |
| Output schemas and result fields | Programs, MCP Apps | 06 |
| Descriptions, instructions, error messages | Models | 16 |
| Annotations | Hosts, which ask users before calls | 04 |
| Skills | Models, and users who approved them | 08 |
| What a tool does | Users, who approved the server | 12 |

## Several protocol revisions at once

Since revision 2026-07-28, every request names its revision: in its
`_meta` field, and over HTTP also in the `MCP-Protocol-Version` header.
There is no handshake; the server accepts or refuses each request on its
own. Older clients still start with the `initialize` handshake of
revision 2025-11-25 and earlier, and agree on a revision for the whole
session.

A server that speaks both, which the specification calls *dual-era*,
serves each request by the era it comes from. The Python SDK does this
without configuration: the same server answers requests of 2026-07-28
statelessly, and gives an `initialize` request a session of the older
kind. Version 2.3 negotiates every revision back to 2024-11-05.

Clients find out what a server speaks in two ways:

- **`server/discover`** lists the server's revisions in
  `supportedVersions`. A client that speaks both eras usually sends it
  first, and falls back to `initialize` when the server does not
  understand the request.
- **An unsupported revision** gets error `-32022` with both the revisions
  the server supports and the one the client asked for. The client picks a
  revision both speak, and sends the request again.

For your server's design, the eras differ in three places. Chapter 15
tests them with both kinds of client:

| | Revision 2026-07-28 | Older revisions |
| --- | --- | --- |
| State between requests | Handles only; any instance answers any request | Also a session, held by one instance, so sticky routing (Chapter 10) |
| Asking the user | Input-required results, with `Resolve` in the SDK (Chapter 07) | Requests from the server, such as `ctx.elicit()` |
| Changes | `subscriptions/listen`; `ctx.notify_resource_updated(uri)` reaches these streams | `resources/subscribe`; the server calls `ctx.session.send_resource_updated(uri)` on each subscribed session |

The last row needs care. The SDK's `notify_resource_updated` reaches only
`subscriptions/listen` streams. A server that promised updates to older
clients keeps track of the sessions that subscribed, and notifies each of
them itself, on the instance that holds the session; the change reaches
that instance through the same shared channel as in Chapter 10.

How long to serve the older revisions depends on your users' hosts, not on
the calendar. Record the revision of every request: the SDK's traces
carry it, and the metrics of Chapter 18 can too. When the share of older
clients is small enough, announce a date, and stop. Until then, the tests
for both eras stay.

## Following the protocol

MCP publishes a new revision every six months, on the last Tuesday of
March and of September; the next is planned for 30 March 2027. The SDKs
publish beta versions about six weeks before a release. Features follow a
fixed lifecycle:

- **Deprecated features stay for at least twelve months,** counted from
  the revision that deprecated them, and are removed at the earliest in
  the first revision released after that. They may also stay longer. For a
  security risk, the window can shrink to ninety days.
- **The official SDKs mark deprecated features** in the language's usual
  way, and should warn when they are used. Python's warnings in your test output
  are the first sign.
- **Nothing has been removed yet** under this policy. The features
  deprecated in 2026-07-28, Roots, Sampling, Logging, and Dynamic Client
  Registration, can go from the first revision on or after 28 July 2027.
  Chapter 03 lists what to use instead.

A server team keeps up with little effort: read the changelog of every
revision, run the tests against the SDK's beta, and run the conformance
suite of Chapter 15 against the draft revision. Upgrade the SDK with every
minor release, so that no upgrade is large.

Extensions have a lifecycle of their own. An *experimental* extension can
change at any time; a *beta* one prefers additions; a *stable* one changes
only with a new revision of the core protocol. An extension keeps its name
when it moves between stages, or into the core protocol. Every extension
must be switched on by both sides, so a server checks what the client
declared before it uses one, and falls back to core behavior otherwise,
as Chapters 08 and 09 show for skills and tasks.

## Changing tools without breaking agents

Tools have no version numbers. A tool called `find_orders_v2` is a second
tool that competes with the first in the model's list (Chapter 04). So the
tool list itself is the interface, and every release must keep what
others rely on:

| Change | Safe? | Why |
| --- | --- | --- |
| A new tool | Yes | It costs tokens and may compete with similar tools (Chapters 04, 14) |
| A new optional parameter | Yes | Old calls still work |
| A new result field | Yes | Programs ignore fields they do not know |
| A wider parameter, such as a new allowed value | Yes | Old values still work |
| A changed description or error message | No break, but behavior changes | Evaluate it (Chapter 16) |
| A removed or renamed tool | No | Skills, cached lists, and programs call the old name |
| A removed or renamed parameter | No | Skills and programs send it |
| A new required parameter | No | Old calls lack it |
| A narrower parameter, such as a removed allowed value | No | Old values fail |
| A removed result field | No | Programs and MCP Apps read it |
| A reading tool that starts to change things | No | Hosts ask users again, or refuse |
| A tool that does something else under the same name | No | Users approved what it did before (Chapter 12) |

The lock file of Chapter 15 shows every change. A second check decides
which of them break something, by comparing the list with the one of the
last release:

```python
def parameters(tool: dict) -> tuple[dict, set[str]]:
    schema = tool.get("inputSchema", {})
    return schema.get("properties", {}), set(schema.get("required", []))


def result_fields(tool: dict) -> set[str]:
    return set(tool.get("outputSchema", {}).get("properties", {}))


def read_only(tool: dict) -> bool:
    return tool.get("annotations", {}).get("readOnlyHint", False)


def without_text(schema: dict) -> dict:
    """A parameter's schema without the parts written for models and people."""
    return {key: value for key, value in schema.items() if key not in ("description", "title")}


def breaking_changes(old: list[dict], new: list[dict]) -> list[str]:
    """Changes between two published tool lists that can break agents, skills, or programs."""
    found = []
    new_tools = {tool["name"]: tool for tool in new}
    for before in old:
        name = before["name"]
        after = new_tools.get(name)
        if after is None:
            found.append(f"{name}: removed")
            continue
        old_params, old_required = parameters(before)
        new_params, new_required = parameters(after)
        for param in sorted(old_params.keys() - new_params.keys()):
            found.append(f"{name}: parameter {param} removed")
        for param in sorted(new_required - old_required):
            found.append(f"{name}: parameter {param} is now required")
        for param in sorted(old_params.keys() & new_params.keys()):
            if without_text(old_params[param]) != without_text(new_params[param]):
                found.append(f"{name}: parameter {param} changed; check that old values still work")
        for field in sorted(result_fields(before) - result_fields(after)):
            found.append(f"{name}: result field {field} removed")
        if read_only(before) and not read_only(after):
            found.append(f"{name}: no longer read-only, so hosts may ask users before each call")
    return found
```

The check is strict on purpose. Any change to a parameter's schema, other
than its description, is reported, because only a person can tell whether
a new schema still accepts every old value. A test runs it against the
tool list of the last release, saved with the release:

```python
import json
from pathlib import Path

import pytest

from compat import breaking_changes
from mcp import Client
from orders import mcp

HERE = Path(__file__).parent


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_no_breaking_changes_since_the_last_release():
    released = json.loads((HERE / "tools.released.json").read_text())
    async with Client(mcp) as client:
        tools = (await client.list_tools()).tools
    current = [tool.model_dump(mode="json", by_alias=True, exclude_none=True) for tool in tools]
    assert breaking_changes(released, current) == []
```

When the test fails, the change is either a mistake, or a breaking change
that needs the steps below. Never make one silently.

## Retiring a tool

A tool that is used cannot simply disappear. Retire it in steps:

1. **Add the replacement** under a name that says what it does, not
   `_v2`. Both tools exist for a while.
2. **Mark the old tool.** Its description starts with what to use instead:
   "Deprecated: use find_orders, which can also filter by state." Models
   read it and prefer the replacement; keep the rest of the description
   short, because it still costs tokens.
3. **Watch its use** per client in the metrics of Chapter 18. A tool that
   only one partner still calls needs a message to that partner, not a
   date in a changelog.
4. **Announce a date,** in the release notes, and in the documentation of
   Chapter 19.
5. **Remove it from the list,** and tell subscribed clients that the list
   changed.
6. **Answer calls to it with directions** for a while. Skills, cached
   lists, and programs will call it after it is gone.

The last step fits in a middleware, like the limits of Chapter 13:

```python
from mcp.types import CallToolResult, TextContent

RETIRED = {"search_orders": "find_orders"}  # removed tools, and what replaced them


async def retired_tools(ctx, call_next):
    """Answer calls to removed tools with directions, for agents and skills that still use them."""
    name = (ctx.params or {}).get("name") if ctx.method == "tools/call" else None
    if name in RETIRED:
        text = f"{name} was replaced by {RETIRED[name]}. List the tools to see its parameters."
        return CallToolResult(content=[TextContent(type="text", text=text)], is_error=True)
    return await call_next(ctx)
```

```python
from typing import Literal

from mcp.server import MCPServer
from mcp.types import ToolAnnotations

from retired import retired_tools

mcp = MCPServer("orders", version="3.0.0", middleware=[retired_tools])


@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def find_orders(
    customer: str, state: Literal["open", "shipped", "cancelled"] | None = None, limit: int = 10
) -> str:
    """Find a customer's orders, newest first, optionally only those in one state."""
    return f"No orders found for {customer}."
```

A call to `search_orders` now gets a tool error that the model can act on,
instead of "Unknown tool": "search_orders was replaced by find_orders.
List the tools to see its parameters." A model with a fresh tool list
makes the next call right; one whose host cached the old list learns
that it must ask again.

Result fields retire the same way: add the new field, keep the old one
next to it for a while, and say in the output schema's description which
one to use.

## Telling clients

Clients learn about changes in several ways, and none of them reaches
everyone at once:

- **Change notifications.** Clients that listen with
  `subscriptions/listen` get `notifications/tools/list_changed`, and list
  the tools again (Chapter 10).
- **Cache hints.** Clients that do not listen keep a list as long as its
  `ttlMs` allows. After a release, some use the old list until it expires.
- **The server's version.** `MCPServer(..., version="3.0.0")` puts it in
  `server/discover` and in every result's server information. Use the
  version of your package, and change it with every release, so that
  problems reported by hosts can be matched to a release.
- **Release notes** for people: what changed, what is deprecated, and the
  dates. Partners who build on your output schemas need them most.

Hosts that pin tool definitions, and warn users when they change, will
show every change to a description. That is one more reason to change
descriptions only with releases, and to say in the release notes why
(Chapter 12).

## Skills and instructions

Skills change like code, with one difference: every change to a skill's
files asks users to approve it again (Chapter 08). Bundle skill changes
into releases, and say in the release notes why the skill changed. Server
instructions change behavior like descriptions do: evaluate them, and
change them with releases.

## Checklist

- [ ] The server serves the protocol revisions its users' hosts speak, and
  tests run for each era.
- [ ] Features that differ between eras, such as input requests and
  subscriptions, work in both, or say clearly that they need the newer
  one.
- [ ] The share of requests per revision is measured, and old revisions
  are dropped by announcement, not by surprise.
- [ ] Someone reads the changelog of each revision, and the tests run
  against SDK betas.
- [ ] Deprecated features of the protocol are not used in new code.
- [ ] Extensions are used only when the client declared them, with a
  fallback otherwise.
- [ ] Tool names carry no version numbers.
- [ ] Every release is checked for breaking changes against the tool list
  of the last release.
- [ ] Tools are retired in steps, with their use measured, a date
  announced, and directions for calls after removal.
- [ ] The server's version changes with every release.
- [ ] Release notes list changes, deprecations, and dates.
