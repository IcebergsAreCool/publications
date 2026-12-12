# 02 — Scope and shape

!!! abstract "In short"
    - Start from what users want their agents to do, written as sentences a
      user would say, not from the endpoints of your API.
    - A tool for each user goal is easier for a model than a tool for each
      endpoint: fewer calls, fewer IDs to carry from call to call, and fewer
      tokens.
    - Generating tools from an API description is quick, but it rarely gives
      a good server. Use it as a starting point at most.
    - Split servers by audience, trust, and deployment, not by your
      organization chart, and decide early whether a server runs locally,
      remotely, or both.
    - The team that owns the system behind a server should own the server,
      because its descriptions are knowledge about that system.

"Our API has 180 endpoints. Can we have an MCP server by Friday?" A
converter can do it in an afternoon. It reads the API's description and
turns every endpoint into a tool. The result has 180 tools, each described
by a one-line summary that was written for developers, and most of them
expect IDs that a model has no way of knowing.

In every conversation, the host sends all 180 definitions to the model. The
model has to find the right three among them, call them in the right order,
and carry IDs from one answer to the next. Often it finds the wrong ones;
always it pays for reading all of them.

This chapter is about deciding what a server is for before deciding what it
looks like: which goals it serves, which tools follow from them, whether it
wraps an API or is built into the application, how many servers to build,
where they run, and who owns them.

In this book, a *goal* is something a user wants done, such as "find out
where my order is". The word *task* is reserved for the Tasks extension
(Chapter 09).

## Start from goals, not from endpoints

Collect the goals first. Ask what users would ask an AI assistant to do with
your product. Good sources are the requests that reach your support team,
the searches users type into your product, the actions they repeat most
often in your user interface, and what partners ask for.

Write each goal as a sentence that a user would actually say. A sentence
like that keeps you honest about what the user can provide: an order date
or the name of a product, rarely an internal ID. For each goal, note who
asks, whether it reads or changes something, and how bad a mistake would
be. For an online shop, the start of such a list might look like this:

| Goal, as a user would say it | Who asks | Reads or changes | If it goes wrong |
| --- | --- | --- | --- |
| "Where is my order?" | Customer | Reads | Harmless |
| "Cancel the blue jacket I ordered yesterday." | Customer | Changes | Hard to undo once it has shipped |
| "Which orders are late this week?" | Support staff | Reads | Harmless |
| "Refund order A-1002." | Support staff | Changes | Money leaves the company |

Then decide the scope. Pick the goals the first version serves, and write
down what the server deliberately does not do, such as "it does not manage
payment methods". A clear scope keeps the tool list short, and it gives
everyone a reason to say no to the 181st tool.

Decide also how you will know whether the server works. The measures that
matter are about goals, not about calls:

- **Completion:** how often an agent reaches the user's goal.
- **Calls per goal:** how many tool calls it takes to get there.
- **Tokens per goal:** what reaching the goal costs the user.

Chapter 16 shows how to measure them with real models; Chapter 14 explains
where the tokens go.

## A tool for each goal, not for each endpoint

Take "Where is my order?" and a shop API with an endpoint for the current
customer, one that lists a customer's orders, and one that returns the
shipment of an order. A server generated from that API offers three tools:
`get_me`, `list_orders`, and `get_shipment`. To answer the question, the
model calls `get_me` to learn the customer's ID, passes it to `list_orders`,
and then calls `get_shipment` once for each open order, carrying the order
IDs over from the previous answer. Every answer lands in its context in
full.

A tool built for the goal does those steps itself:

```python
import httpx
from pydantic import BaseModel

from mcp.server import MCPServer

mcp = MCPServer("shop")
api = httpx.AsyncClient(base_url="https://api.shop.example")  # authentication: Chapter 11


class OrderStatus(BaseModel):
    order_number: str
    placed_on: str
    status: str
    tracking_url: str | None = None


@mcp.tool()
async def track_my_orders() -> list[OrderStatus]:
    """Show the current user's open orders and where each shipment is.

    Use this when the user asks where an order is or when it will arrive.
    """
    me = (await api.get("/me")).json()
    orders = (await api.get("/orders", params={"customer": me["id"], "state": "open"})).json()
    statuses = []
    for order in orders:
        shipment = (await api.get(f"/orders/{order['id']}/shipment")).json()
        statuses.append(OrderStatus(
            order_number=order["number"],
            placed_on=order["created"][:10],
            status=shipment["status"],
            tracking_url=shipment.get("tracking_url"),
        ))
    return statuses
```

The calls to the API are the same. What changes is who makes them:

| | A tool for each endpoint | A tool for the goal |
| --- | --- | --- |
| Tool calls the model makes | Two, plus one for each open order | One |
| IDs the model carries between calls | The customer's ID and every order ID | None |
| What lands in the model's context | Three complete API answers, one of them per order | One short list with the fields that matter |
| Where the steps are worked out | In the model, again in every conversation | In your code, tested once |

That does not mean one tool for every sentence a user might say. A server
with a tool for each phrasing has the same problem as one with a tool for
each endpoint: too many tools that look alike. Aim for a small set of tools
that covers the goals: a few that do the common work in one step, and a few
general ones, such as a search and a "get by number", for everything else.
Chapter 04 discusses how coarse or fine a tool should be.

## Wrapping an existing API

Most servers are built for a system that already has an API. There are
three common shapes:

| Shape | How it works | Good for | Watch out for |
| --- | --- | --- | --- |
| Generated from the API description | A tool for each operation in the API's OpenAPI document, generated automatically | Experiments, and small APIs with excellent descriptions | Too many tools, descriptions written for developers, IDs the model cannot get, and every change to the API becomes a change to the tools |
| A separate server in front of the API | A server written for agents that calls the API, like the example above | Systems whose API is stable, or that belong to another team or company | A second program to deploy and run, the credentials for calling the API, and the API's own rate limits |
| Inside the application | The server is another way into the application, next to its REST API, and calls the same internal operations | Applications you build and own | Server and application are released together |

The third shape is the one the
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/04-hexagonal-architecture.md)
argues for: one core with the business rules, and both the REST API and the
MCP server as thin layers on top of it. Each rule is written once and holds
on every path.

The second shape raises a question that the first two chapters have quietly
skipped: **with whose credentials does the server call the API?** It acts
for the user, so it needs the user's rights. But it must not simply forward
the token it received from the host. That token was issued for the MCP
server, not for the API, and passing it on is forbidden by the MCP
specification. The server gets its own token for the API instead.
Chapter 11 shows how.

None of these shapes replaces the API itself. Partners and your own
frontend keep calling the REST API, which offers them a precise, stable
contract. The MCP server is the door for agents.

## One server or several

As the list of goals grows, the question comes up whether it should be one
server or several. Split when one of these differs:

| Split when… | Why | Example |
| --- | --- | --- |
| …the audiences differ | Different goals need different tools and different wording | A server for customers, and one for support staff |
| …the trust differs | A server that only reads can be connected without much worry; one that changes data needs more care, and more consent | A read-only reporting server next to an administration server |
| …the deployment differs | A local and a remote server have different users, risks, and ways to ship updates | A local server that reads the user's files, and a remote one for shared data |
| …the release cycles differ | A server changes whenever its tools change, and every change can affect agents | A stable server for orders, and a fast-moving one for a product still in beta |

Keep goals together when they share data and users would always connect
both servers anyway. Every extra server is one more connection for the user
to set up, one more login, and one more set of tools in the host. And do
not split along your organization chart: a user who wants their order
refunded does not care which department owns refunds.

There is a middle way for different audiences. One server can show each
user only the tools that fit their role. That keeps the list short for the
model and saves users a second connection. It is a convenience, though, not
a security control: the server still checks every call (Chapter 11).

Whatever you choose, remember that your tools share one list with every
other server the user connects. Names like `search` or `get_status` will
collide. Chapter 04 shows how to name tools so they stay clear.

## Local or remote

A *local* server runs on the user's own computer and is started by their AI
application. A *remote* server runs on your infrastructure and is reached
over the network. The choice affects almost everything that follows:

| | Remote server | Local server |
| --- | --- | --- |
| Runs | On your infrastructure, usually behind an API gateway | On the user's computer, started by their AI application |
| Transport | Streamable HTTP | stdio |
| Users | Many, often from different organizations | One |
| Identity | OAuth, through an identity provider | The user's own account on the computer, and credentials from the environment |
| Updates | You deploy once, and everyone has the new version | Each user updates, so many versions are in use at once |
| Main risks | Wrong permissions, one customer's data reaching another, traffic from many agents | Instructions hidden in local files, reading files it should not, running commands |

Four questions usually decide it:

1. **Does the server need the user's computer?** Files, local programs,
   devices, or a local network all point to a local server.
2. **Does it serve shared data to many users?** Central data, central
   limits, and a central record of who did what all point to a remote
   server.
3. **Must it work in hosts that run in the browser or in the cloud?** Such a
   host cannot start a program on the user's computer, so the server must be
   remote.
4. **Who keeps it up to date?** With a local server, you depend on every
   user to install updates, and must support old versions for a long time.

Sometimes the answer is both. The same code can serve both ways, with one
entry point for each transport:

```python
import sys

from mcp.server import MCPServer

mcp = MCPServer("notes")


@mcp.tool()
def add_note(text: str) -> str:
    """Save a short note for the user."""
    return "Saved."


if __name__ == "__main__":
    if "--http" in sys.argv:
        mcp.run(transport="streamable-http", port=8000)  # remote: needs authorization, Chapter 11
    else:
        mcp.run()  # local: the host starts this process and talks over stdio
```

Sharing code does not mean sharing assumptions. Over HTTP, the server is
reachable by anything that can reach its address. By default, the SDK
listens only on the local computer, and even there a malicious web page can
try to reach it through the browser (Chapter 12). Before the HTTP entry
point listens on any other address, it needs authorization (Chapter 11).

## Who owns and runs the server

A server's tool descriptions, error messages, and skills are knowledge
about the system behind it: what an order state means, when a refund is
allowed, which fields matter to a customer. That knowledge lives in the team
that owns the system. So that team should own the server, release it
together with the system, and change its tools when the system's rules
change.

A central team that wraps every department's API tends to produce generic
descriptions, and tools that fall behind the systems they describe. A
central team can provide what all servers need: a template, the
authorization setup, the gateway, the registry, and reviews. The tools
themselves belong with the system.

Owning a server also means running it:

- A remote server is a production service, with monitoring, limits, and
  someone on call (Chapters 13 and 18).
- It must follow the protocol as it changes, and support older revisions
  for a while (Chapter 17).
- A server that others install needs documentation, support, and a listing
  where users find it (Chapter 19).
- Every token your server sends is paid for by its users. Keeping that
  cost down is part of the job (Chapter 14).

## A one-page server brief

Before writing the first tool, answer the questions of this chapter on a
single page. The example column shows the brief for the customer side of
the shop server:

| Question | Example: the shop's server for customers |
| --- | --- |
| Purpose, in one sentence | Let customers check, change, and cancel their orders through their own AI assistant |
| Users and their roles | Customers with an account in the shop |
| Goals, as users would say them | "Where is my order?", "Cancel the blue jacket", "Change the delivery address of my last order" |
| Out of scope | Payment methods, product questions, account deletion |
| Hosts it must work in | Common chat assistants on the desktop and in the browser |
| Local, remote, or both | Remote |
| Identity | Customers log in with their shop account through OAuth |
| Data it reads, data it changes | Reads orders and shipments; changes orders that have not shipped |
| Actions that are hard to undo, and how they are confirmed | Cancelling an order: the server asks the user to confirm (Chapter 07) |
| Owner, and who is on call | The team that owns the order system |
| How success is measured | Completion of the three goals, calls and tokens per goal |

The brief is short enough to review in a meeting, and it settles most
arguments before they reach the code. Keep it next to the server's code and
update it when the scope changes.

## Checklist

- [ ] The server's goals are written down as sentences users would say, with
  who asks, what changes, and how bad a mistake would be.
- [ ] What the server does not do is written down, too.
- [ ] Tools follow from goals; no tool exists only because an endpoint
  does.
- [ ] Success is measured per goal: completion, calls, and tokens.
- [ ] A server in front of an API calls it with its own credentials, never
  with the token it received.
- [ ] Servers are split by audience, trust, deployment, or release cycle,
  not by organization chart.
- [ ] The choice between local, remote, or both is made, and the HTTP entry
  point has authorization before it listens beyond the local computer.
- [ ] The team that owns the system behind the server owns the server.
- [ ] A one-page brief exists and is kept up to date.
