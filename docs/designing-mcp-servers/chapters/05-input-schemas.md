# 05 — Input schemas

!!! abstract "In short"
    - A tool's input schema is generated from its parameters and type hints.
      It tells the model what to pass, and lets the server reject what does
      not fit.
    - Every required parameter is a question the model must answer. Require
      little, choose defaults that fit the most common goal, and never ask
      for what the server already knows, above all who the user is.
    - Accept identifiers the model can get hold of: what the user knows, or
      what another tool returns, under the same name.
    - Use enumerations, formats, and limits wherever they apply, and
      describe what is not obvious.
    - When a call breaks a rule, return a tool error that says what was
      wrong and what to do instead. The model reads it and tries again.
    - Mirror a parameter into an HTTP header only when gateways need it, and
      never a secret or personal data.

A tool to cancel an order requires three parameters: `customer_id`,
`order_id`, and `reason_code`, all integers. The user says, "Cancel the
jacket I ordered yesterday." The model knows none of the three numbers. It
can ask the user for their customer ID, which they do not know. It can call
other tools and hope one of them returns the IDs. Or it can guess: a
`customer_id` of 1, and an `order_id` it saw somewhere earlier in the
conversation. If the server believes the arguments, it cancels someone
else's order.

The schema is the part of a tool the model fills in. This chapter is about
designing it: which parameters to require, which values the model can
actually supply, how to describe allowed values, how to respond when the
arguments are wrong, and when to copy a parameter into an HTTP header for
the infrastructure in front of the server.

## What the model sees

The Python SDK generates the input schema from the function's parameters.
Each part of the signature becomes a part of the schema:

| In Python | In the input schema | What the model learns |
| --- | --- | --- |
| `order_number: str` | `"type": "string"`, and the name listed under `required` | It must pass a text |
| `limit: int = 10` | `"type": "integer", "default": 10` | It may leave the value out |
| `Literal["open", "shipped"]` | `"enum": ["open", "shipped"]` | The allowed values |
| `Field(ge=1, le=50)` | `"minimum": 1, "maximum": 50` | The allowed range |
| `Field(pattern=r"^A-\d{4}$")` | `"pattern": "^A-\\d{4}$"` | The shape of the value |
| `date` | `"type": "string", "format": "date"` | A date, such as `2026-12-14` |
| `Field(description="…")` | `"description": "…"` | What the value means |
| A Pydantic model | A nested object with its own properties | A group of values that belong together |

Here is a tool that uses several of these, with a reusable type for the
order number:

```python
from datetime import date
from typing import Annotated, Literal

from pydantic import Field

from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

mcp = MCPServer("shop-orders")

OrderNumber = Annotated[
    str,
    Field(
        pattern=r"^A-\d{4}$",
        description="The order number as the user sees it in emails, such as A-1002.",
    ),
]


@mcp.tool()
def cancel_order(
    order_number: OrderNumber,
    reason: Literal["changed_mind", "found_cheaper", "delivery_too_slow", "other"] = "other",
) -> str:
    """Cancel one of the user's orders that has not shipped yet."""
    return f"Order {order_number} is cancelled."
```

And here is the input schema the model gets:

```json
{
  "type": "object",
  "properties": {
    "order_number": {
      "description": "The order number as the user sees it in emails, such as A-1002.",
      "pattern": "^A-\\d{4}$",
      "title": "Order Number",
      "type": "string"
    },
    "reason": {
      "default": "other",
      "enum": ["changed_mind", "found_cheaper", "delivery_too_slow", "other"],
      "title": "Reason",
      "type": "string"
    }
  },
  "required": ["order_number"],
  "title": "cancel_orderArguments"
}
```

The model now knows that it needs exactly one value, what that value looks
like, and where the user would find it. The SDK adds a `title` to every
property, derived from its name; it costs a few tokens and says little the
name does not.

Since revision 2026-07-28, input schemas may use any keyword of JSON Schema
2020-12. That does not mean every model or host handles every keyword well.
Choices between alternative objects (`oneOf`, `anyOf`), references within
the schema (`$ref`), and deep nesting all make a schema harder to fill in. A
flat object with simple types is the safest design. The one alternative that
is everywhere is harmless: the SDK writes an optional parameter such as
`cursor: str | None = None` as either a string or `null`. And no client
fetches a reference from the network: the specification forbids following
`$ref` to a network address.

## Require little

Every required parameter is a question the model must answer: from the
conversation, from another tool's result, or by asking the user. Each
question is a chance to get it wrong, and some cost a turn of the
conversation.

- **Choose defaults that fit the most common goal.** Open orders, the last
  90 days, ten results. The model can still pass other values when the user
  asks for them.
- **Never ask the model for what the server knows:** today's date, the
  user's language, settings the user has stored.
- **Above all, never ask for the user's identity.** A `customer_id`
  parameter lets the model act for any customer it names, whether by
  mistake or because instructions hidden in some document told it to. Who
  the user is comes from the verified access token, on every call
  (Chapter 11). The same holds for anything that limits what the user may
  see, such as their company or their role.
- **Offer only the filters users need.** Every optional parameter adds
  tokens to the definition and a decision for the model. A filter that no
  goal requires can go.

## Identifiers the model can get hold of

A value can reach the model in only three ways: the user says it, another
tool returns it, or the schema lists it. Design every identifier for one of
these.

- **Accept what users know:** order numbers from their emails, names, dates,
  or "my last order". The server translates them into its internal IDs.
- **When an internal ID is unavoidable, make sure some tool returns it,**
  under the same name. If `find_my_orders` returns `order_number`, then
  `cancel_order` takes `order_number`, not `order_id` or `orderRef`.
- **Describe an identifier the same way everywhere.** A reusable type, like
  `OrderNumber` above, keeps the name, pattern, and description identical
  across tools.
- **Do not guess when a value is ambiguous.** If the user ordered two
  jackets yesterday, return both and let the model ask which one
  (Chapter 06), or ask the user through the host (Chapter 07).

## Enumerations, formats, and limits

The more precisely the schema says what is allowed, the fewer wrong calls
the model makes:

- **Use an enumeration for every closed set**, such as order states or
  reasons for a cancellation. Explain values whose meaning is not obvious
  in the parameter's description.
- **Do not enumerate large or changing sets.** Thousands of product
  categories do not belong in a schema that is sent on every turn. Let the
  model search, or accept free text and resolve it in the server.
- **Use standard formats.** Dates and times in ISO 8601, times with their
  time zone. For amounts, say which form: `"59.90"` with a separate
  currency, or whole cents in a parameter named `amount_cents`. Put units
  in names, such as `weight_kg`.
- **Set limits**, such as a minimum and maximum for numbers and a maximum
  length for free text. They tell the model what is sensible, and they
  protect the server from huge inputs.
- **Use a boolean only for a real yes or no.** Two booleans such as
  `only_open` and `only_shipped` can contradict each other; one enumeration
  cannot.
- **Avoid parameters of any shape,** such as a `dict` or `Any`. They give
  the model no guidance and the server nothing to check.

## Validation the model can act on

Arguments are checked in two places. The SDK checks every call against the
schema before the function runs. Whether the host also checks before
sending the call varies, so the server never assumes it. And some rules
cannot be expressed in a schema at all: a delivery date must lie in the
future, an order must not have shipped yet, the user must own the order.
Those are checked in code.

The specification is clear about how to report a broken rule: as a *tool
error*, a normal result marked with `isError: true`, not as a protocol
error. Hosts pass tool errors on to the model, so that it can correct the
call and try again.

For arguments that do not fit the schema, the SDK produces the tool error
itself. Its message comes from the validation library:

```text
Error executing tool change_delivery_date: 1 validation error for change_delivery_dateArguments
order_number
  String should match pattern '^A-\d{4}$' [type=string_pattern_mismatch, input_value='1002', input_type=str]
    For further information visit https://errors.pydantic.dev/2.14/v/string_pattern_mismatch
```

A model can work with that, but it was written for Python developers, and it
costs tokens. The better defense is a schema that makes the mistake unlikely
in the first place: the pattern, together with a description that shows an
example, tells the model what an order number looks like before it ever
tries.

For rules checked in code, raise a `ToolError` with a message written for the
model. It should say what was wrong, what is allowed, and what to do next:

```python
@mcp.tool()
def change_delivery_date(
    order_number: OrderNumber,
    new_date: Annotated[date, Field(description="The new delivery date.")],
) -> str:
    """Move the delivery of an order that has not shipped yet to another day."""
    today = date.today()
    if new_date <= today:
        raise ToolError(
            f"new_date must be after today ({today.isoformat()}). "
            "Ask the user for a later date."
        )
    if new_date.weekday() == 6:
        raise ToolError(
            "There are no deliveries on Sundays. Suggest the Saturday before "
            "or the Monday after to the user."
        )
    return f"Order {order_number} will now arrive on {new_date:%A, %d %B}."
```

The model gets the message as the tool's result:

```text
Error executing tool change_delivery_date: There are no deliveries on Sundays.
Suggest the Saturday before or the Monday after to the user.
```

It knows what went wrong, and it knows what to say to the user. Without that
message, it would most likely try the same Sunday again, or another Sunday.
Chapter 06 covers tool errors in general, including errors that have nothing
to do with the arguments.

## Parameters mirrored into headers

A gateway or load balancer in front of a remote server often needs to know
something about a request without reading its body: which tool is called,
so that it can apply that tool's rate limit; or which warehouse, region, or
customer account a call concerns, so that it can send it to the right
deployment. Revision 2026-07-28 covers the first need with two standard
headers: `Mcp-Method`, which every request carries, and `Mcp-Name`, which
names the tool, resource, or prompt a request is about. For the second, a
server can mark a tool parameter with `x-mcp-header`. The client then copies
the parameter's value into a header named `Mcp-Param-` followed by the given
name:

```python
@mcp.tool()
def check_stock(
    warehouse: Annotated[
        Literal["linz", "graz", "salzburg"],
        Field(description="The warehouse to check.", json_schema_extra={"x-mcp-header": "Warehouse"}),
    ],
    sku: Annotated[str, Field(description="The article number, such as JK-2041-BL.")],
) -> str:
    """Show how many pieces of an article a warehouse has in stock."""
    return f"{warehouse}: 14 pieces of {sku} in stock."
```

A call of this tool over HTTP carries the warehouse twice, in the body and in
a header:

```http
POST /mcp HTTP/1.1
Content-Type: application/json
Accept: application/json, text/event-stream
MCP-Protocol-Version: 2026-07-28
Mcp-Method: tools/call
Mcp-Name: check_stock
Mcp-Param-Warehouse: linz
```

```json
{
  "jsonrpc": "2.0",
  "id": 7,
  "method": "tools/call",
  "params": {
    "name": "check_stock",
    "arguments": {"warehouse": "linz", "sku": "JK-2041-BL"},
    "_meta": {"io.modelcontextprotocol/protocolVersion": "2026-07-28", "...": "..."}
  }
}
```

The server compares the two. If the header is missing or differs from the
body, it rejects the request with HTTP status 400 and the error code
`-32020`, so that nobody can route a request by one value and execute it
with another. The SDK does this check for you:

```json
{
  "jsonrpc": "2.0",
  "id": 7,
  "error": {
    "code": -32020,
    "message": "Mcp-Param-Warehouse header does not match the request body's 'warehouse' argument"
  }
}
```

The specification sets a few rules for such parameters:

- **Only simple values:** strings, integers, and booleans, not numbers with
  decimals, lists, or objects.
- **Only top-level parameters,** not values inside a nested object or a
  list.
- **A valid header name,** unique among the tool's parameters regardless of
  case. A client drops a tool whose `x-mcp-header` breaks these rules from
  its list, and the SDK refuses to register it.
- **Encoding is the client's job.** Values that are not plain ASCII, or that
  begin or end with spaces, travel Base64-encoded in the form
  `=?base64?…?=`. A missing or `null` value means no header.

Two rules matter more than the others. **Never mark a secret or personal
data,** such as a password, a token, or an email address: headers are seen,
and often logged, by every proxy and gateway on the way. And **routing is
not authorization.** A gateway may send a call to the Linz deployment
because of the header, but whether the user may see Linz's stock is decided
by the server, from the user's token (Chapter 11).

Over stdio, there are no headers, and clients may ignore the marking
altogether. Use it only where infrastructure needs it: for routing, and for
limits per warehouse, project, or customer account (Chapter 13).

## Schemas are a contract

Hosts cache tool lists, agents learn the parameters, and evaluations are
built on them. Adding an optional parameter is safe. Making a parameter
required, renaming or removing one, narrowing an enumeration, or changing a
type breaks callers that worked yesterday. Treat every such change as a
breaking change (Chapter 17), and test the schemas as part of the server's
contract (Chapter 15).

## Checklist

- [ ] Every required parameter is one the model can fill in from what the
  user says, from another tool's result, or from the schema itself.
- [ ] Defaults fit the most common goal.
- [ ] No parameter asks for the user's identity or for anything else the
  token or the server already knows.
- [ ] The same identifier has the same name, pattern, and description in
  every tool, and some tool returns every identifier another tool needs.
- [ ] Closed sets are enumerations, values have formats and limits, and
  nothing accepts data of any shape.
- [ ] Rules beyond the schema are checked in code, and a broken rule
  returns a tool error that says what was wrong and what to do next.
- [ ] Parameters mirrored into headers serve routing or limits, and none
  carries a secret or personal data.
- [ ] Changes to schemas are treated as changes to a contract.
