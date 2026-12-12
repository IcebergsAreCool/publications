# 07 — State and input across calls

!!! abstract "In short"
    - Revision 2026-07-28 has no sessions. When work spans several calls,
      the server stores what it needs and returns a *handle*: an ID that the
      model passes back in later calls.
    - A handle is a name, not a permission. Check on every call that it
      belongs to the caller, give it a lifetime, and say in the tool's
      description how long it lasts.
    - To ask the user for a missing value or a confirmation, a tool answers
      with an *input-required result*. The client asks the user and repeats
      the call with the answers.
    - Form mode is for answers the client may see. Anything that must not
      pass through the client, such as a password, a payment, or the login
      to another service, goes through URL mode, to a page of your own.
    - While the request is unfinished, the client holds its state. Treat
      that state as input from an attacker: encrypt and sign it, bind it to
      the user and the request, and keep it short-lived.

A user asks a travel assistant to book the morning flight to Frankfurt on
15 January. The model calls `search_flights`, gets two flights with prices,
and calls `book_flight` for the one at 07:10. Three problems show up at
once.

How does `book_flight` know which flight the search found, and at which
price? A server for an older revision might have kept "the last search" in
the session. Revision 2026-07-28 has no session, and the next call may reach
a different instance of the server. The ticket cannot be refunded: did the
user agree to the price? The server cannot see the conversation, and whether
the host asked the user is invisible to it (Chapter 01). And after the
booking, the user wants the flight in their calendar. That takes their
consent at the calendar provider, a login that must not pass through the
assistant.

This chapter covers all three: where state lives when there are no
sessions, how a tool asks the user for something in the middle of a call,
and how to protect the state of a request that waits for the user's answer.

## Where state lives

Without sessions, every piece of state needs a place of its own:

| State | Example | Where it goes |
| --- | --- | --- |
| Small values the next call needs | A date range, a page cursor (Chapter 06) | The arguments: the model passes them back |
| Things the server created, which the model refers to later | A search with held prices, a draft, an upload | The server's store, with a handle for the model |
| Facts about the user that last | Preferences, connected accounts | The server's store, under the user named by the token (Chapter 11) |
| A request that waits for the user's answer | The confirmation of a booking | The request state, which the client holds until it repeats the request |
| Work that takes minutes or hours | A large export | A task (Chapter 09) |

Two things are missing from the table on purpose. Nothing is stored per
connection, because a connection means nothing in revision 2026-07-28, and
nothing is stored in one instance's memory, because the next call may go to
another one. The server's store is shared by every instance (Chapter 10).

## Handles

A *handle* is an ID that a tool returns for something the server created,
and that other tools take as an argument. The travel server creates an
*offer* for each flight it finds, which holds the price for 30 minutes:

```python
import secrets
from datetime import datetime, timedelta, timezone
from typing import Annotated

from pydantic import BaseModel, Field

from mcp.server import MCPServer
from mcp.server.mcpserver import (
    AcceptedElicitation,
    Context,
    Elicit,
    ElicitationResult,
    Resolve,
)
from mcp.server.mcpserver.exceptions import ToolError
from mcp.types import (
    ElicitRequest,
    ElicitRequestURLParams,
    InputRequiredResult,
    ToolAnnotations,
)

mcp = MCPServer("travel")

OFFERS: dict[str, dict] = {}  # in production: a store that every instance shares
OFFER_LIFETIME = timedelta(minutes=30)


def current_user() -> str:
    """Stands in for the user named by the verified access token (Chapter 11)."""
    return "user-17"


def find_flights(origin: str, destination: str, day: str) -> list[tuple[str, str]]:
    """Stands in for the airline's search."""
    return [("OS 123, 07:10-08:25", "189 EUR"), ("LH 456, 12:40-13:55", "214 EUR")]


@mcp.tool(annotations=ToolAnnotations(read_only_hint=True))
def search_flights(origin: str, destination: str, day: str) -> str:
    """Find flights and hold their prices for 30 minutes.

    Each result starts with an offer ID. To book a flight at the quoted price,
    pass its offer ID to book_flight within 30 minutes.
    """
    expires = datetime.now(timezone.utc) + OFFER_LIFETIME
    lines = []
    for flight, price in find_flights(origin, destination, day):
        offer_id = "off_" + secrets.token_urlsafe(16)
        OFFERS[offer_id] = {
            "user": current_user(), "flight": flight, "price": price, "expires": expires
        }
        lines.append(f"{offer_id}: {flight}, {price}")
    return "\n".join(lines)


def load_offer(offer_id: str) -> dict:
    offer = OFFERS.get(offer_id)
    if offer is None or offer["user"] != current_user():
        raise ToolError(
            f"There is no offer {offer_id}. Call search_flights for current offers."
        )
    if offer["expires"] < datetime.now(timezone.utc):
        raise ToolError(
            f"Offer {offer_id} has expired. Call search_flights again for current prices."
        )
    return offer
```

The listing imports everything the chapter's server needs; the next two
listings continue the same file. The search returns one line per flight:

```text
off_jWoNsSCEhJk-WZFugrlJbg: OS 123, 07:10-08:25, 189 EUR
off_4DyPmfArRJhEs33B73SKJw: LH 456, 12:40-13:55, 214 EUR
```

The handle does more than carry state. If `book_flight` took a flight number
and a price, the model could pass any price. With an offer ID, the server
books exactly what it offered. The specification's guidance on tools
describes such handles, and a few rules follow from it:

1. **A handle is a name, not a permission.** Anyone can send any string.
   A server that knows its user checks on every call that the handle
   belongs to that user. `load_offer` gives the same answer whether an
   offer does not exist or belongs to someone else, so the error reveals
   nothing (Chapter 06).
2. **Make handles unguessable.** Use at least 128 random bits, as
   `secrets.token_urlsafe(16)` does. For a server without authorization,
   the handle is all that protects the data. A short prefix such as `off_`
   helps the model, and you in the logs, tell kinds of IDs apart.
3. **Give every handle a lifetime, and say what it is.** The description of
   the tool that creates the handle says how long it lasts, so the model
   knows that an offer from yesterday is gone.
4. **Make an unknown or expired handle a tool error that says what to do.**
   Then the model can call `search_flights` again, instead of giving up or
   trying the same call in a loop.
5. **Decide what a second use means.** Booking deletes the offer, so a
   second `book_flight` with the same ID finds no offer instead of booking a
   second ticket.
6. **Do not change the tool list as a side effect.** A server must not add a
   `book_flight` tool only after a search, or switch into a "booking mode".
   The tool list stays the same, whatever happened before (Chapter 04).

## Asking the user in the middle of a call

The server cannot send requests to the client in revision 2026-07-28. When a
tool needs something from the user, it answers the call with an
*input-required result*: a result with `resultType: "input_required"`, a
set of questions, and optionally a `requestState`. The client asks the user
and sends the same call again, this time with the answers and the request
state:

```mermaid
sequenceDiagram
    participant U as User
    participant M as Model
    participant C as Host (client)
    participant S as Server
    M->>C: book_flight(offer_id)
    C->>S: tools/call
    S-->>C: input_required: question, requestState
    C->>U: Book OS 123 for 189 EUR?
    U-->>C: Yes
    C->>S: tools/call with the answer and the requestState
    S-->>C: complete: Booked …
    C-->>M: the result
```

The specification calls this pattern multi-round-trip requests. For a
server author, it comes with these rules:

| Rule | What it means for the server |
| --- | --- |
| Only `tools/call`, `prompts/get`, and `resources/read` can answer with an input-required result | Other methods never ask the user |
| Ask only in ways the client declared | Every request carries the client's capabilities. A client that declared no `elicitation` cannot ask the user |
| Give each question a key, unique within the request | The answers come back under the same keys, in `inputResponses` |
| The retry is a new request, with a new ID | It may reach another instance, so nothing waits in memory for the answer |
| The client may never answer | The user can close the window. Hold no locks and reserve nothing while you wait |
| An answer may be missing | Ask again for what is missing |
| There may be several rounds | For example, first a missing value, then a confirmation |

The questions are *elicitation* requests: the server asks the user, not the
model. The protocol still allows questions for the host's model (sampling)
and for the user's folders (roots), but both are deprecated (Chapter 03).

That the question bypasses the model is the point. A tool with a parameter
`confirmed: bool` does not get a confirmation, because the model fills in
the parameters. An elicitation reaches the user through the host, and the
model cannot answer it in the user's place.

Ask the user when the server needs the user's own answer:

- **A confirmation of an action that is hard to undo,** such as a payment, a
  booking that cannot be refunded, or a message to many people.
- **A choice that the model must not guess,** such as which of two accounts
  to pay from.
- **A value that only the user knows** and that is not already in the
  conversation.

Do not ask for anything the model can pass as an argument, and do not ask
on every call. Users who confirm ten harmless calls a day stop reading the
questions. And never ask for a secret in a form, which the next section
explains.

## Form mode: confirming a booking

In *form mode*, the client shows the user a form described by a small JSON
Schema and returns what the user entered. The travel server asks for a
confirmation before every booking:

```python
def can_ask_user(ctx: Context, mode: str) -> bool:
    """Whether this request's client declared that it can ask the user in this mode."""
    caps = ctx.client_capabilities
    elicitation = caps.elicitation if caps else None
    if elicitation is None:
        return False
    if mode == "form":  # a bare "elicitation": {} means form mode
        return elicitation.form is not None or elicitation.url is None
    return elicitation.url is not None


class Confirmation(BaseModel):
    confirm: bool = Field(description="Book this flight?")


def ask_to_confirm(offer_id: str, ctx: Context) -> Elicit[Confirmation]:
    offer = load_offer(offer_id)
    if not can_ask_user(ctx, "form"):
        raise ToolError(
            "This app cannot ask the user to confirm a booking, so nothing was booked. "
            "Tell the user they can book the flight at https://travel.example."
        )
    return Elicit(
        f"Book {offer['flight']} for {offer['price']}? The ticket cannot be refunded.",
        Confirmation,
    )


@mcp.tool(annotations=ToolAnnotations(destructive_hint=False, idempotent_hint=False))
def book_flight(
    offer_id: str,
    confirmation: Annotated[ElicitationResult[Confirmation], Resolve(ask_to_confirm)],
) -> str:
    """Book a flight from search_flights. The user confirms the price first."""
    if not (isinstance(confirmation, AcceptedElicitation) and confirmation.data.confirm):
        return "The user did not confirm. Nothing was booked."
    offer = load_offer(offer_id)
    del OFFERS[offer_id]  # an offer can be booked only once
    return f"Booked {offer['flight']} for {offer['price']}. Booking code: K7Q2XM."
```

`Resolve(ask_to_confirm)` tells the SDK to run `ask_to_confirm` before the
tool. The resolver can use the tool's arguments by name. When it returns an
`Elicit`, the SDK answers the call with an input-required result. When the
client repeats the call with the answer, the SDK passes the answer to the
tool as `confirmation`. The parameter does not appear in the tool's input
schema, which contains only `offer_id`.

On the wire, the first answer looks like this (the request state is
shortened, and the `_meta` of the result is left out):

```json
{
  "resultType": "input_required",
  "inputRequests": {
    "travel:ask_to_confirm": {
      "method": "elicitation/create",
      "params": {
        "mode": "form",
        "message": "Book OS 123, 07:10-08:25 for 189 EUR? The ticket cannot be refunded.",
        "requestedSchema": {
          "type": "object",
          "properties": {
            "confirm": {"type": "boolean", "title": "Confirm", "description": "Book this flight?"}
          },
          "required": ["confirm"]
        }
      }
    }
  },
  "requestState": "v1.Z3Dt1-dy4eXoqiWT6xzBB5EiX8Yi1…"
}
```

The SDK names each question after the module and the resolver. The client
asks the user and repeats the call:

```json
{
  "jsonrpc": "2.0",
  "id": 3,
  "method": "tools/call",
  "params": {
    "name": "book_flight",
    "arguments": {"offer_id": "off_jWoNsSCEhJk-WZFugrlJbg"},
    "inputResponses": {
      "travel:ask_to_confirm": {"action": "accept", "content": {"confirm": true}}
    },
    "requestState": "v1.Z3Dt1-dy4eXoqiWT6xzBB5EiX8Yi1…"
  }
}
```

A few things in the sample matter more than the SDK's mechanics.

**The question says everything the user needs to decide.** It names the
flight, the price, and the consequence, in the user's words, not in IDs. The
host shows the user which server asks, but not the conversation that led
here.

**Every answer except a clear yes means no.** The user can *accept* and
send the form, *decline* it, or *cancel* by closing it. `book_flight` books
only after an accepted `confirm: true`, and says so in its result when it
does not.

**The tool checks again on the retry.** Minutes can pass between the
question and the answer. The offer may have expired, or the user may have
booked it from another device. `book_flight` loads the offer again, and the
offer can be booked only once.

**A client that cannot ask gets a useful answer.** Without the check in
`ask_to_confirm`, the SDK answers a client without form mode with a protocol
error, which the model cannot act on. The tool error says that nothing was
booked and where the user can book instead.

Forms are deliberately simple. The schema is a flat object whose fields are
strings, numbers, integers, booleans, or choices from a list of values.
Strings can have a minimum and maximum length and one of the formats
`email`, `uri`, `date`, and `date-time`; numbers can have a minimum and a
maximum. There are no nested objects. A question that does not fit into
such a form is usually several questions, or a job for a page of your own.

## URL mode: what must not pass through the client

Some things must not pass through the host at all. The specification says
that servers must not use form mode for passwords, API keys, access tokens,
or payment details, and offers *URL mode* for them. In URL mode, the client
asks the user to open a URL, and everything else happens on that page,
between the user's browser and your server.

The travel server needs the user's consent at their calendar provider, an
OAuth flow with a third party. The page starts that flow, and the server's
own callback stores the calendar token for the user:

```python
CALENDAR_TOKENS: dict[str, str] = {}  # filled by the server's own OAuth callback


@mcp.tool()
async def add_to_calendar(booking_code: str, ctx: Context) -> str | InputRequiredResult:
    """Add a booked flight to the user's calendar."""
    if current_user() not in CALENDAR_TOKENS:
        if not can_ask_user(ctx, "url"):
            raise ToolError(
                "The user has not connected a calendar. "
                "They can connect one at https://travel.example/connect/calendar."
            )
        answer = (ctx.input_responses or {}).get("connect_calendar")
        if answer is None:
            return InputRequiredResult(input_requests={
                "connect_calendar": ElicitRequest(params=ElicitRequestURLParams(
                    message="Connect your calendar, so that flights can be added to it.",
                    url="https://travel.example/connect/calendar",
                )),
            })
        if answer.action != "accept":
            return "The user did not connect a calendar. Nothing was added."
        raise ToolError(
            "The calendar is not connected yet. Ask the user to finish connecting it "
            "in the browser, then call add_to_calendar again."
        )
    return f"Flight {booking_code} is in the user's calendar."
```

The question on the wire:

```json
{
  "resultType": "input_required",
  "inputRequests": {
    "connect_calendar": {
      "method": "elicitation/create",
      "params": {
        "mode": "url",
        "message": "Connect your calendar, so that flights can be added to it.",
        "url": "https://travel.example/connect/calendar"
      }
    }
  }
}
```

This tool builds the input-required result itself and needs no request
state, because its own store knows whether the calendar is connected. The
SDK does not check the client's capabilities for a result built by hand, so
the tool checks them itself.

**An accepted URL means consent, not completion.** The user agreed to open
the page; whether they finished there, the client does not know. The server
finds out on the retry, from its own store. If the calendar is not connected
yet, the tool error tells the model to let the user finish and call again.

The specification sets rules for URL mode on both sides. The host shows the
user which server asks and the full URL, asks before opening it, and does
not load it in advance. Use a domain that users recognize as yours. On the
server's side:

1. **Check who opens the page.** The page makes the user log in to your
   service and checks that they are the user the request was for.
   Otherwise an attacker can start the flow, send the link to someone else,
   and get that person's calendar connected to the attacker's account.
2. **Put nothing sensitive into the URL.** URLs end up in browser histories
   and logs. No personal data, no tokens.
3. **No URLs that log the user in.** A link that signs in whoever opens it
   is a key lying in the open.
4. **Keep the third party's token at the server.** It never appears in a
   result, and never reaches the client or the model.
5. **Do not use URL mode to authorize the MCP client itself.** Access to
   your server goes through OAuth between the client and your authorization
   server (Chapter 11). URL mode is for what lies beyond: other services,
   payments, and secrets.

## Protecting the state of an unfinished request

Between the first answer and the retry, the server keeps nothing. The client
holds the `requestState` and sends it back, so any instance can take the
retry. But the client can also change the state, send it twice, or send it
with other arguments. The specification therefore requires servers to treat
request state as controlled by an attacker:

- **Protect its integrity** when it affects authorization or business
  logic, with a signature or authenticated encryption.
- **Encrypt it,** because the client, and anything that logs its traffic,
  can read it.
- **Bind it to the user, the request, and a short lifetime,** so that it
  cannot be used by someone else, for another call, or next week.
- **Enforce single use yourself** where an action must happen only once.

When the SDK builds the state, as for `book_flight`, it does most of this.
It encrypts and signs the state with AES-256-GCM, and binds it to the
authenticated user, to the server's name, and to the request: the tool and
its arguments. The state is valid for ten minutes. A changed state, or a
confirmation for one offer sent with another offer's ID, ends in a protocol
error:

```json
{"code": -32602, "message": "Invalid or expired requestState", "data": {"reason": "invalid_request_state"}}
```

By default, the SDK uses a key that only the current process knows. With
several instances, a retry that reaches another instance then fails. Give
every instance the same keys:

```python
import os

from mcp.server import MCPServer
from mcp.server.mcpserver import RequestStateSecurity

mcp = MCPServer(
    "travel",
    request_state_security=RequestStateSecurity(
        keys=[os.environ["REQUEST_STATE_KEY"]],  # the same keys on every instance
        ttl=300,  # seconds
    ),
)
```

The first key in the list encrypts; all of them decrypt. To change keys
without failing requests, put the new key second, then first, and remove
the old one when the lifetime of the last state it encrypted has passed.

Two things remain your job:

- **The state proves what the server wrote, not that it is still true.**
  Check permissions, prices, and stock again on the retry, as `book_flight`
  does with `load_offer`.
- **The SDK accepts the same state more than once** while it is valid. If
  an action must happen once, guard it in your store. Here, the offer
  disappears when it is booked. Elsewhere, an idempotency key or a "used"
  mark does the same job.

If you build request state yourself, put as little into it as possible: an
ID for a record in your store is often enough. Never put secrets into it,
and protect it as described above.

## Checklist

- [ ] No state is kept per connection or in one instance's memory. Work
  that spans calls lives in a store that every instance can reach.
- [ ] Every handle is unguessable, has a lifetime stated in the description
  of the tool that creates it, and is checked against the caller on every
  call.
- [ ] An unknown or expired handle leads to a tool error that tells the
  model how to get a new one.
- [ ] The tool list stays the same, whatever the model did before.
- [ ] Actions that are hard to undo ask the user for confirmation through
  elicitation, never through a parameter that the model fills in.
- [ ] The server asks only in modes the client declared, and clients that
  cannot ask get a tool error that says what happened and what to do.
- [ ] Every answer except an accepted yes is treated as no, and the tool
  checks its preconditions again on the retry.
- [ ] Passwords, tokens, payments, and logins to other services go through
  URL mode, on pages that check who opens them, with nothing sensitive in
  the URL.
- [ ] Request state is encrypted, signed, bound to the user and the
  request, short-lived, and decrypted with keys that every instance shares.
- [ ] Actions that must happen once are guarded in the store, not by the
  request state.
