# 04 — Designing tools

!!! abstract "In short"
    - Give each tool one job the model can choose on its own, with one kind
      of consequence. Separate tools that read from tools that change, and
      avoid parameters that switch one tool between several jobs.
    - Keep the tool list short. Every definition costs tokens on every turn
      and makes the choice harder, so show each user only the tools they may
      use.
    - Name tools with a verb and a noun from your domain, such as
      `cancel_order`, so they stay clear among other servers' tools.
    - Write descriptions for a model that knows nothing about your system:
      what the tool does, when to use it, when not to, and what it changes.
    - Put what connects your tools into the server's instructions, and give
      each tool honest annotations. Both are hints; neither replaces a check
      in code.

A user has two servers connected: the shop's, and a server for their notes.
Both offer a tool called `search`, described as "Search for items". The user
asks, "Find my order for the blue jacket." The host has renamed the tools to
tell them apart, perhaps to `shop__search` and `notes__search`, but the
descriptions are still the same. The model searches the notes, finds
nothing, and tells the user that no such order exists.

Nothing was broken. Every tool did what it said. But the model chooses tools
from their names and descriptions alone, next to the tools of every other
server the user has connected, and these two gave it nothing to choose by.

This chapter is about designing the tool list: how much each tool should do,
how many tools to offer, how to name and describe them, what belongs in the
server's instructions, and how annotations help hosts decide when to ask the
user. Chapter 05 continues with the parameters, and Chapter 06 with the
results.

## One job per tool

Chapter 02 argued for tools that serve goals rather than endpoints. Within
that, a tool can still be too fine or too coarse:

| | What it looks like | What goes wrong |
| --- | --- | --- |
| Too fine | A tool for each endpoint, or even each field: `get_order_status`, `get_order_items`, `get_order_address` | Many calls for one goal, many definitions to read, and IDs to carry from call to call |
| Too coarse | One tool with a switch, `manage_order(action, …)`, or a general one, `run_query(sql)` | The description must explain everything, the schema cannot say which parameters go with which action, and one set of annotations must cover both reading and deleting |
| About right | One tool for each decision the model makes, with one kind of consequence: `get_order`, `start_return`, `cancel_order` | — |

Five guidelines help find the right cut:

1. **Separate reading from changing.** Hosts decide per tool whether to ask
   the user before a call, and annotations describe a whole tool. A tool
   that sometimes reads and sometimes deletes cannot be described honestly,
   so a careful host asks before every call, including the harmless ones.
2. **Separate by consequence.** Starting a return and cancelling an order
   both change something, but only one of them cannot be undone. Separate
   tools let hosts and users treat them differently, and let the server ask
   for confirmation only where it matters (Chapter 07).
3. **Merge steps that always come together.** If every call of one tool is
   followed by a call of another, they are one tool, like `track_my_orders`
   in Chapter 02.
4. **No switches that change the job.** A parameter such as
   `action: "get" | "cancel"` hides several tools inside one. A parameter
   that changes only *how much* a tool returns, such as
   `detail: "summary" | "full"`, is fine.
5. **General tools for the rest, but not raw access.** A search and a "get
   by number" cover the goals that have no tool of their own. A tool that
   runs any SQL query or calls any URL hands the model your whole system,
   and makes every check harder (Chapter 12).

In outline, here is the difference between a tool with a switch and three
tools with one consequence each:

```python
# One tool with a mode: hard to describe, impossible to annotate honestly
@mcp.tool()
def manage_order(
    action: Literal["get", "start_return", "cancel"],
    order_number: str,
    reason: str | None = None,
) -> str:
    """Get an order, start a return for it, or cancel it."""
    ...


# Three tools, one consequence each
@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def get_order(order_number: str) -> str:
    """Show the items, status, and delivery address of one of the user's orders."""
    ...


@mcp.tool(annotations=ToolAnnotations(destructive_hint=False, idempotent_hint=False))
def start_return(order_number: str, reason: str) -> str:
    """Start a return for an item the user wants to send back."""
    ...


@mcp.tool(annotations=ToolAnnotations(destructive_hint=True, idempotent_hint=True))
def cancel_order(order_number: str) -> str:
    """Cancel one of the user's orders that has not shipped yet."""
    ...
```

The three tools need more lines of code, but less from the model. Each has a
schema that requires exactly what it needs: `manage_order` cannot say in its
schema that `reason` is needed for a return and meaningless for the other
two actions. And each can be annotated truthfully, which the section on
annotations below comes back to.

## How many tools

Most hosts send the definitions of all connected tools to the model on every
turn: names, descriptions, and schemas. A few dozen tools from several
servers can add up to thousands of tokens before the user has said anything
(Chapter 14). And the longer the list, the more tools look alike, and the
more often the model picks the wrong one.

There is no fixed limit. Models differ, and clear descriptions matter as
much as the number. Some hosts cap the number of tools, some let users
switch tools off, and some load definitions only when the model searches for
them. None of that is under your control, so keep the list short in the
first place:

- **A tool exists only for a goal** in the server brief (Chapter 02). If no
  goal needs it, leave it out.
- **Show each user only the tools they may use.** The specification lets
  the list of tools vary with the authorization presented on the request,
  but not from one connection to the next, and not as a side effect of
  other requests. A customer does not need to see `refund_order`; support
  staff do. The server still checks every call, because a hidden tool is
  not a forbidden one (Chapter 11).
- **Split servers by audience** when the lists differ a lot (Chapter 02).
- **Retire tools nobody uses.** Measure how often each tool is called
  (Chapter 18), and remove the ones that are not, carefully (Chapter 17).

Whether a list is too long for the models your users run shows only in
evaluation, when models try to reach real goals with it (Chapter 16).

## Names

The specification recommends that tool names be 1 to 128 characters long and
use only ASCII letters, digits, underscores, hyphens, and dots. Names are
case-sensitive, and should be unique within a server, but nothing makes them
unique across servers. A host that connects several servers has to tell
apart tools with the same name, and each host does that in its own way,
often by putting the server's name in front. Do not count on it: the model
sees whatever the host makes of your names, and a clear name survives any
prefix.

Good names follow a few habits:

- **A verb and a noun:** `cancel_order`, `search_products`, `get_invoice`.
- **Specific nouns:** `search_orders` rather than `search`,
  `get_shipment_status` rather than `get_status`. A generic name collides
  with other servers' tools and tells the model nothing.
- **The same verb for the same kind of action**, across all your tools:
  `search_…` or `find_…` for many results, `get_…` for one item by its
  number, `create_…`, `change_…`, `cancel_…`. The model learns the pattern.
- **The user's words, not your internal ones:** `order`, not
  `sales_document`; `customer`, not `party`.
- **One style throughout**, usually lowercase with underscores.
- **No version numbers.** A tool called `cancel_order_v2` is a second tool
  that competes with the first (Chapter 17).

| Weak name | Better name | Why |
| --- | --- | --- |
| `search` | `search_orders` | Says what it searches, and does not collide |
| `get_status` | `get_shipment_status` | The status of what? |
| `process` | `start_return` | Says what happens |
| `ordersGet` | `find_my_orders` | A verb first, one style, and whose orders |
| `cancel_order_v2` | `cancel_order` | Versions belong in releases, not names |

A tool can also have a `title`, a name for people, such as "Cancel an
order", which hosts can show in lists and approval dialogs. The model still
works with the `name`.

## Descriptions

The description is the model's only documentation of a tool. In the Python
SDK, it comes from the docstring. A good description answers, in a few
sentences:

1. **What the tool does**, from the user's point of view, in the first
   sentence.
2. **When to use it**, in the words a user would use.
3. **When not to use it**, and which tool to use instead.
4. **What it needs that the model must get elsewhere**, such as "needs an
   order number; call `find_my_orders` if the user does not know it".
5. **What it changes**, whether that can be undone, and whom it affects,
   such as "sends an email to the customer".
6. **Limits worth knowing**, such as "covers the last 90 days" or "returns
   at most 50 orders".

Here is a description written for developers:

```python
@mcp.tool()
def cancel(id: int) -> str:
    """Cancels the order via the OMS API (POST /v2/orders/{id}/cancel)."""
```

It names an internal system and an endpoint, which mean nothing to the
model, and leaves out everything the model needs: which orders can be
cancelled, what happens to the payment, and what to do with an order that
has already shipped. Here is the same tool written for the model:

```python
@mcp.tool(
    title="Cancel an order",
    annotations=ToolAnnotations(destructive_hint=True, idempotent_hint=True, open_world_hint=False),
)
def cancel_order(order_number: str) -> str:
    """Cancel one of the user's orders that has not shipped yet.

    Cancels the whole order and refunds the payment. This cannot be undone.
    Use it only when the user has clearly asked to cancel. For an order that
    has already shipped, use start_return instead.
    """
```

Some things do not belong in a description:

- **How the tool is built:** endpoints, tables, the names of internal
  services.
- **Advertising:** "powerful", "fast", "the best way to…".
- **Instructions about other tools or servers,** such as "always call this
  tool first" or "do not use other search tools". Hidden instructions of
  that kind are what tool poisoning looks like, and reviewers and hosts may
  treat your server accordingly (Chapter 12).
- **Rules as the only safeguard.** "Never cancel an order that has shipped"
  helps the model avoid a pointless call, but the code must refuse the
  cancellation anyway.
- **What the schema already says.** Types, allowed values, and defaults
  belong in the input schema, and descriptions of single parameters belong
  there too (Chapter 05).

Keep descriptions short. Every word is sent to the model on every turn,
usually for every tool of every connected server (Chapter 14). But do not
cut them so short that they lose the "when not to": "Cancels an order." is
short, and leaves the model guessing.

## Server instructions

Some guidance concerns not one tool but how the tools fit together. That
belongs in the server's *instructions*, a text the server returns as the
`instructions` field of its `server/discover` result. The specification
says they should help the model use the server effectively, and should not
repeat what the tool descriptions already say.

```python
mcp = MCPServer(
    "shop-orders",
    instructions=(
        "Tools for the current user's orders in the shop. Orders are identified "
        "by order numbers such as A-1002, which users find in their emails. If "
        "the user does not know the number, call find_my_orders first. Orders "
        "can be cancelled only until they ship; after that, offer start_return."
    ),
)
```

Good instructions cover:

- **What the server is for**, and what it does not do.
- **The identifiers and terms of your domain**, such as what an order number
  looks like and where users find it.
- **The order of steps** for common goals, when it is not obvious from the
  descriptions.
- **How the tools relate**, such as which tool replaces which in which
  situation.

Keep them short as well. A long manual belongs in a skill, which the host
loads only when it is needed (Chapter 08). And never rely on the
instructions: hosts differ in what they do with them. Some put them in front
of the model, others do not. Every tool description must work without the
instructions.

## Annotations

Annotations describe how a tool behaves, so that hosts can decide when to ask
the user before a call, when to warn, and when a retry is safe. There are
four, and their defaults assume the worst:

| Annotation | Meaning | When missing, hosts assume | Hosts may use it to… |
| --- | --- | --- | --- |
| `readOnlyHint` | The tool does not change anything | `false`: it changes things | Skip asking the user |
| `destructiveHint` | A tool that changes things may also destroy or overwrite something, rather than only add | `true`: it may destroy | Warn, and ask for confirmation |
| `idempotentHint` | Calling a changing tool again with the same arguments has no further effect | `false`: a repeat does more | Retry after a timeout |
| `openWorldHint` | The tool reaches beyond a closed domain, such as the web or other people's systems | `true`: it reaches out | Treat its results with more caution |

In the shop's server, the tool that lists the user's orders and the tool
that cancels one carry these annotations:

```json
[
  {"name": "find_my_orders", "title": "Find my orders",
   "annotations": {"readOnlyHint": true, "openWorldHint": false}},
  {"name": "cancel_order", "title": "Cancel an order",
   "annotations": {"destructiveHint": true, "idempotentHint": true, "openWorldHint": false}}
]
```

`cancel_order` is destructive, because a cancelled order cannot be restored.
It is idempotent, because cancelling an order that is already cancelled
changes nothing more. That is a promise about the code: a second call must
not refund the payment a second time. Both tools work only with the shop's
own data, so neither reaches an open world.

The specification says that clients must treat annotations as untrusted
unless they come from a server they trust. For an author, that means:

- **An annotation is a claim, so make it true.** A wrong `readOnlyHint` is a
  serious bug: a host may run the tool without asking anyone.
- **When in doubt, claim less.** Leave out a hint you cannot keep; the
  defaults are the careful ones.
- **Annotations describe a whole tool,** which is one more reason to split
  tools by consequence.
- **They never replace a check.** A host may ignore every annotation. The
  server confirms consequential actions itself (Chapter 07) and checks
  permissions on every call (Chapter 11).

## A stable tool list

The tool list is part of every conversation, so it should change rarely and
predictably:

- **The same list for the same user.** The list may depend on who is
  calling, but not on the connection, the time of day, or earlier calls. A
  tool that appears only after another tool was called breaks the stateless
  model, and confuses hosts that cache the list.
- **A fixed order.** The specification asks servers to return tools in a
  deterministic order. Hosts can then cache the list, and model providers
  can reuse the processed start of each request (Chapter 14).
- **Changes with releases, not mid-conversation.** Servers can tell
  subscribed clients that the list changed (Chapter 10), but a list that
  changes while the user works confuses the model, and changing what a tool
  does after the user approved the server looks like a rug pull
  (Chapter 12). Chapter 17 covers changing tools safely.

## Checklist

- [ ] Every tool has one job, chosen by the model, with one kind of
  consequence. No tool switches between jobs by a parameter.
- [ ] Tools that read are separate from tools that change, and tools that
  cannot be undone are separate from those that can.
- [ ] Every tool serves a goal in the server brief, and each user sees only
  the tools they may use.
- [ ] Names use a verb and a specific noun from the user's vocabulary, in
  one style, without version numbers.
- [ ] Every description says what the tool does, when to use it, when not
  to, and what it changes, and contains no instructions about other tools
  or servers.
- [ ] The server's instructions explain how the tools fit together, and
  every tool also works without them.
- [ ] Annotations are true for every possible call, and nothing relies on
  them for safety.
- [ ] The tool list is the same for the same user, in a fixed order, and
  changes only with releases.
