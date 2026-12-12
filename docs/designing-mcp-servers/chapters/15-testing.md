# 15 — Testing

!!! abstract "In short"
    - Test tools through an MCP client, not by calling the functions. The
      SDK's validation, error handling, and result building are part of
      what the model gets.
    - Assert what the model reads: the text of results and errors, and
      that a failed call changed nothing.
    - Run the same tests for clients of revision 2026-07-28 and of older
      revisions, as long as you serve both.
    - Treat the tool list as a contract: pin it in a file, so that every
      change shows up in review.
    - Test over real transports, run the official conformance suite, and
      test the attacks, not only the defenses.
    - Use the MCP Inspector to see what a client receives while you
      develop, and its command line for smoke tests after deployments.
    - Load tests must behave like agents: bursts, loops, and retries.

A team tested its order server the way it tested everything else: it
called the Python functions and checked what they returned. Every test
passed. In production, every call to the new `get_order` tool failed. The
function returned a dictionary that no longer matched the output schema
the SDK had generated from its return type, so the SDK turned every result
into a tool error. No test had ever called the tool through MCP.

An MCP server is tested like any other service, with one difference: its
interface is read by a model. This chapter covers the tests that are
specific to MCP servers: tests through the client for both protocol
revisions, the published tool list as a contract, real transports,
conformance, attacks, and load. Chapter 16 adds what only a model can
test. The
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/09-testing-rest-and-mcp.md)
covers testing an application with REST and MCP adapters, including
fuzzing each tool from its input schema.

## What to test, and when

| Test | What it catches | When |
| --- | --- | --- |
| Through the in-memory client | Wrong behavior, unhelpful errors, results that do not match their schema | Every commit |
| The same, as an older client | Differences between protocol revisions | Every commit |
| The published tool list | Changes nobody meant to make | Every commit |
| Token budgets (Chapter 14) | Descriptions and results that grow | Every commit |
| Breaking changes (Chapter 17) | Changes that break agents, skills, or programs | Every commit |
| Over HTTP and stdio | Start-up, configuration, transport, and authorization problems | Every commit, or before merging |
| Conformance suite | Deviations from the specification | Before each release, and after SDK upgrades |
| MCP Inspector, by hand | Vague descriptions, unhelpful errors, wrong headers and status codes | While developing |
| MCP Inspector, command line | A deployment that does not start, answer, or accept logins | After every deployment |
| Attacks | Holes in the defenses of Chapters 11 and 12 | Every commit |
| Agent-like load | Limits that do not hold, slow dependencies | Nightly, and before releases |
| With models (Chapter 16) | Tools that models misunderstand | When descriptions change, and nightly |

## Tests through the client

The SDK's client connects to a server object in the same process, with no
port and no subprocess. Every request passes through the SDK as it would
in production: argument validation, the tool, the building of the result.
The tests below use this small server:

```python
from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

ORDERS = {"A-1001": "processing", "A-1002": "shipped"}  # stands in for the order system

mcp = MCPServer("shop")


@mcp.tool()
def cancel_order(order_number: str) -> str:
    """Cancel an order that has not shipped yet. For a shipped order, use start_return."""
    status = ORDERS.get(order_number)
    if status is None:
        raise ToolError(f"The user has no order {order_number}. Call find_my_orders to see them.")
    if status == "shipped":
        raise ToolError(f"Order {order_number} has shipped. Offer start_return instead.")
    ORDERS[order_number] = "cancelled"
    return f"Order {order_number} is cancelled. Nothing was charged."


if __name__ == "__main__":
    mcp.run()
```

The tests call it as a host would, and check what the model would read:

```python
import pytest

import shop
from mcp import Client


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.fixture(params=["auto", "legacy"])  # clients of revision 2026-07-28, and of older ones
async def client(request):
    shop.ORDERS.update({"A-1001": "processing", "A-1002": "shipped"})
    legacy = request.param == "legacy"
    async with Client(shop.mcp, mode=request.param, raise_exceptions=not legacy) as client:
        yield client


@pytest.mark.anyio
async def test_cancels_an_open_order(client):
    result = await client.call_tool("cancel_order", {"order_number": "A-1001"})
    assert not result.is_error
    assert shop.ORDERS["A-1001"] == "cancelled"


@pytest.mark.anyio
async def test_shipped_order_points_to_returns(client):
    result = await client.call_tool("cancel_order", {"order_number": "A-1002"})
    assert result.is_error
    assert "start_return" in result.content[0].text
    assert shop.ORDERS["A-1002"] == "shipped"


@pytest.mark.anyio
async def test_unknown_order_says_what_to_do(client):
    result = await client.call_tool("cancel_order", {"order_number": "A-9999"})
    assert result.is_error
    assert "find_my_orders" in result.content[0].text
```

Three habits make such tests useful:

- **Assert the message, not only the error.** A tool error that does not
  name the next step makes the model guess (Chapter 06). The tests check
  that the message names `start_return` and `find_my_orders`.
- **Assert that a failed call changed nothing.** After the refused
  cancellation, the order is still `shipped`. A model retries after
  errors, and a half-done change done twice is worse than one done once.
- **Test what the model sends, including mistakes.** Models leave out
  arguments, pass numbers as strings, and invent order numbers. A call
  without `order_number` comes back as a tool error with the SDK's
  validation message; check that your own messages for wrong values are
  better than that.

`raise_exceptions=True` makes the client report the real message when
something fails outside the tool's own code, where the SDK would otherwise
answer with a generic "Internal server error". The SDK's documentation
recommends it for tests, but not for older clients, as the fixture shows.

## Two protocol revisions

The fixture runs every test twice. With `mode="auto"`, the client asks
the server what it speaks and uses revision 2026-07-28. With
`mode="legacy"`, it starts with the `initialize` handshake of revision
2025-11-25 and earlier, as many hosts still do. Tools that only take
arguments and return results behave the same in both. The differences lie
elsewhere:

| Feature | Revision 2026-07-28 | Older revisions | Chapter |
| --- | --- | --- | --- |
| Asking the user | Input-required results | Requests from the server to the client | 07 |
| Changes | `subscriptions/listen` | `resources/subscribe` and notifications on the session | 10 |
| State between requests | Handles only | Also the session, on one instance | 07, 10 |

Test every tool that uses one of these features with both modes. A
server that will serve older clients for another year needs these tests
for another year (Chapter 17).

## The tool list as a contract

Models, skills, programs, and the approvals of users depend on the
published tool list (Chapter 12). A test that compares the list with a
file in the repository makes every change visible in review:

```python
import json
import os
from pathlib import Path

import pytest

from mcp import Client
from shop import mcp

LOCK = Path(__file__).parent / "tools.lock.json"


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_tool_list_changes_are_deliberate():
    async with Client(mcp) as client:
        tools = (await client.list_tools()).tools
    published = [tool.model_dump(mode="json", by_alias=True, exclude_none=True) for tool in tools]
    if os.environ.get("UPDATE_TOOLS_LOCK"):
        LOCK.write_text(json.dumps(published, indent=2) + "\n")
    approved = json.loads(LOCK.read_text())
    assert published == approved, "The tool list changed. Review the change, then update the lock."
```

`tools.lock.json` holds exactly what a host receives: names,
descriptions, input and output schemas, and annotations, in the order the
server lists them. Whoever changes a tool runs the tests once with
`UPDATE_TOOLS_LOCK=1`, and commits the new file with the change. The
reviewer then sees, for example, that a renamed parameter will break the
skills that use the old name, or that a description lost its "when not to
use" sentence.

The lock file has company:

- **The skills lock** of Chapter 08 does the same for skills, whose
  changes ask users to approve them again.
- **Token budgets** from Chapter 14 catch a list that grows too large.
- **The breaking-change check** from Chapter 17 decides whether a change to
  the list can break agents, skills, or programs.
- **Fuzzing** calls each tool with arguments generated from its own input
  schema. Every result must be a success that matches the output schema, or
  a clean tool error; the AI-Ready Application Guide shows how.

## Over real transports

In-memory tests skip the transport. Tests over HTTP and stdio catch what
lies between the host and the server: the server's start-up, its
configuration, the HTTP layer, and the program the host actually runs:

```python
import socket
import sys
import threading
import time
from pathlib import Path

import pytest
import uvicorn

from mcp import Client, StdioServerParameters
from shop import mcp

SHOP = Path(__file__).parent / "shop.py"


@pytest.fixture(scope="module")
def anyio_backend():
    return "asyncio"


@pytest.fixture(scope="module")
def url():
    with socket.socket() as probe:  # a free port
        probe.bind(("127.0.0.1", 0))
        port = probe.getsockname()[1]
    config = uvicorn.Config(mcp.streamable_http_app(), port=port, log_level="warning")
    server = uvicorn.Server(config)
    thread = threading.Thread(target=server.run, daemon=True)
    thread.start()
    while not server.started:
        time.sleep(0.05)
    yield f"http://127.0.0.1:{port}/mcp"
    server.should_exit = True
    thread.join()


@pytest.mark.anyio
@pytest.mark.parametrize("mode", ["auto", "legacy"])
async def test_over_http(url, mode):
    async with Client(url, mode=mode) as client:
        result = await client.call_tool("cancel_order", {"order_number": "A-1002"})
    assert result.is_error and "start_return" in result.content[0].text


@pytest.mark.anyio
async def test_over_stdio():
    server = StdioServerParameters(command=sys.executable, args=[str(SHOP)])
    async with Client(server) as client:
        result = await client.call_tool("cancel_order", {"order_number": "A-1002"})
    assert result.is_error and "start_return" in result.content[0].text
```

The HTTP test runs the server's real application in Uvicorn on a free
port, and calls it with both kinds of client. The stdio test starts the
server as a separate program, as a host does. Both check little, on
purpose: they test that the pieces fit together, and leave behavior to
the in-memory tests.

They do not catch everything. The SDK's client skips lines on standard
output that are not protocol messages, so a stray `print()` in a local
server passes this test, while stricter hosts fail (Chapter 10). Search the
code for writes to standard output instead. Authorization needs tests over
HTTP with tokens of its own, as in Chapter 11.

## Conformance

The MCP project maintains a conformance suite that checks an
implementation against the specification. It runs against a server's
address, and covers both 2025-11-25 and 2026-07-28:

```console
npx @modelcontextprotocol/conformance list --server
npx @modelcontextprotocol/conformance server --url http://localhost:8000/mcp --requirements 2026-07-28
```

The suite was written to measure the SDKs, whose ranking depends on it,
so not every scenario fits a server with its own tools. Run the scenarios
that check the protocol itself, and record the ones you expect to fail in
a baseline file passed with `--expected-failures`. The suite matters most
when you upgrade the SDK, put a proxy or gateway in front of the server,
or write protocol code of your own.

## The MCP Inspector

The
[MCP Inspector](https://modelcontextprotocol.io/docs/2026-07-28/tools/inspector)
is the MCP project's client for developers. One package contains three
clients: a web interface, which starts by default, a terminal interface
(`--tui`), and a command line (`--cli`) for scripts. It needs Node.js, and
connects to a local server by starting its command, and to a remote
server by its address:

```console
npx @modelcontextprotocol/inspector python shop.py
npx @modelcontextprotocol/inspector --server-url http://localhost:8000/mcp --transport http
```

Automated tests check what you thought of. The Inspector shows what a
client actually receives, and helps in four ways:

- **See what the model sees.** The Tools tab shows each tool's
  description, its input schema rendered as a form, and its annotations.
  Read there, the way a host receives them, a vague description or a
  parameter the model cannot fill in stands out before any evaluation
  runs (Chapters 04 and 05). Tabs for resources, prompts, skills, tasks,
  and apps appear only when the server declares them, so a missing tab
  points to a capability the server does not declare.
- **Try the cases that tests forget.** Call a tool with empty, too long,
  or wrong arguments, with an expired handle, or with another user's
  order number, and read the error the model would get (Chapter 06).
- **Watch the wire.** The Protocol tab shows every JSON-RPC message, the
  Network tab the status, headers, and body of every HTTP request, and the
  Console tab what a local server writes to standard error. A `401`
  without a pointer to the metadata, a missing mirrored header, or a log
  line in the wrong stream shows up there (Chapters 10 and 11).
- **Change the revision and the login.** A setting makes the Inspector a
  client of the older revisions, of 2026-07-28, or of whichever the server
  offers. It runs the OAuth login that the server's metadata describes,
  and another setting decides whether a `403` with `insufficient_scope`
  starts a new consent or shows the error (Chapter 11).

The command line runs one request, prints the result, and exits with a
code that a script can check. That makes it a smoke test after every
deployment, and a set of quick checks in the build pipeline. A smoke test
against production calls only tools that read, with a test account:

```console
npx @modelcontextprotocol/inspector --cli https://mcp.shop.example/mcp --transport http \
    --method tools/list --strict
npx @modelcontextprotocol/inspector --cli https://mcp.shop.example/mcp --transport http \
    --method tools/call --tool-name get_order --tool-arg order_number=A-1001 --format json
```

- **`--format json`** prints one JSON object, for tools such as `jq`.
- **`--strict`** with `tools/list` fails on problems in the tool schemas
  that some clients cannot handle.
- **`--verify`** with `skills/list` or `skills/get` checks the skills the
  server publishes.
- **`--protocol-era legacy`** repeats a check as a client of the older
  revisions.
- **`--header`** passes the token of a test account. `--stored-auth-only`
  uses a login stored earlier, and never opens a browser, which a
  pipeline cannot use.
- **`--load`** calls one tool many times, and fails when it breaks
  thresholds such as `--load-max-p99`. That is a quick check of one tool,
  not load that behaves like agents (below).

| Exit code | Meaning |
| --- | --- |
| 0 | Success |
| 3 | Authentication required: `401` or `403` |
| 4 | The server cannot be reached |
| 5 | A tool error, or no such tool |
| 6 | Schema problems found by `--strict` |
| 7 to 9 | Skill problems found by `--verify` |
| 10 | A `--load` threshold broken |
| 11 | Rate limited: `429` |

The web interface runs a small server on your computer, which starts local
MCP servers with your rights. By default it listens on `127.0.0.1` only,
and protects its API with a token for each launch, so open the address it
prints, which contains the token. Do not switch that protection off, and
do not make it listen on other interfaces: whoever reaches it could start
programs on your computer. Connect it only to servers you trust. It keeps
OAuth tokens and other secrets in the system's keychain, or, without one,
in a file under your home folder, unencrypted unless you supply a key.

The Inspector shows one call at a time, as you make it. It replaces
neither the automated tests of this chapter nor evaluations with models
(Chapter 16): it shows what a model reads, not what a model does with it.

## Testing the attacks

Chapters 11 and 12 describe the attacks a server must withstand. Test
each one with the attacker's input. This test sends paths that try to
leave the folder of the notes server from Chapter 12:

```python
import pytest

import notes
from mcp import Client

ATTACKS = [
    "../secret.txt",  # climbs out of the folder
    "ideas/../../secret.txt",  # climbs out further down
    "/etc/passwd",  # an absolute path
    "link.md",  # a link inside the folder that points outside
    "--output=/tmp/x",  # looks like an option
]


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.fixture
def folder(tmp_path, monkeypatch):
    root = tmp_path / "notes"
    (root / "ideas").mkdir(parents=True)
    (tmp_path / "secret.txt").write_text("TOP SECRET")
    (root / "link.md").symlink_to(tmp_path / "secret.txt")
    monkeypatch.setattr(notes, "ROOT", root)


@pytest.mark.anyio
@pytest.mark.parametrize("path", ATTACKS)
async def test_no_path_leaves_the_notes_folder(folder, path):
    async with Client(notes.mcp) as client:
        result = await client.call_tool("read_note", {"path": path})
    assert result.is_error
    assert "TOP SECRET" not in result.content[0].text
```

The test plants a secret next to the folder, and checks for it in every
answer. That is the pattern for all attack tests: plant something that
must not come out, attack, and look for it.

| Attack | Test | Chapter |
| --- | --- | --- |
| No token, an expired token, a token for another server | `401`, and nothing happens | 11 |
| A token without the needed scope | `403` naming the scopes | 11 |
| Another user's order number or handle | The same answer as for one that does not exist | 07, 12 |
| Instructions in content the server returns | Consequential tools still ask the user to confirm | 12 |
| URLs to internal addresses, with `@`, or with redirects | Refused before any request | 12 |
| Paths outside the folder, arguments that look like options | Refused, and the secret stays inside | 12 |
| Web pages calling a local HTTP server | Wrong `Host` or `Origin` refused | 12 |
| A changed tool description | The lock test fails | This chapter |

## Load that behaves like agents

Ordinary load tests simulate many people at human speed. Agents are few
callers at machine speed (Chapter 13). Load tests for an MCP server send
what agents send:

- **Bursts.** One user with fifty calls in parallel. The concurrency limit
  must hold, and other users must still get fast answers.
- **Loops.** The same call, with the same arguments, a few hundred times.
  The rate limit must stop it, and the message must say what to do
  instead.
- **Slow dependencies.** A database that answers in twenty seconds. Tools
  must give up before the host does, and retries must not multiply.
- **Scheduled starts.** Hundreds of agents that start at the same second.
- **The mix of production,** from the metrics of Chapter 18: mostly cheap
  reads, some searches, few exports.

Run them against an environment with the limits of production, and with
the gateway in front. The SDK's client, started in many tasks at once, is
enough to generate the load; measure refusals per tool, response times
for other callers, and the load on the systems behind the server.

## Hosts

Hosts differ in what they support: protocol revisions, extensions such as
Tasks and Skills, input requests, and how they show tool results. The
[client support matrix](https://modelcontextprotocol.io/extensions/client-matrix)
shows what hosts claim. Before a release, try the main tasks in the hosts
your users use, and record the result in a table of hosts, revisions, and
features. Chapter 16 automates part of that with models; the rest is
manual, and worth it for the two or three hosts that matter most.

## Checklist

- [ ] Tools are tested through the SDK's client, never only as functions.
- [ ] Tests assert the text of results and errors, and that failed calls
  changed nothing.
- [ ] Tests run as clients of revision 2026-07-28 and of older revisions,
  for as long as the server serves both.
- [ ] The tool list is pinned in a lock file, and every change to it is
  reviewed.
- [ ] Token budgets and the breaking-change check run with every build.
- [ ] Tests over HTTP and stdio start the server as it runs in production.
- [ ] The conformance suite runs before releases and after SDK upgrades,
  with a baseline of expected failures.
- [ ] Every deployment ends with a smoke test through the Inspector's
  command line, with tools that only read and a test account.
- [ ] Every attack from Chapters 11 and 12 has a test that plants a secret
  and looks for it.
- [ ] Load tests include bursts, loops, slow dependencies, and scheduled
  starts.
- [ ] The main tasks are tried in the main hosts before each release.
