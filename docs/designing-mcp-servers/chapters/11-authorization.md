# 11 — Authorization

!!! abstract "In short"
    - A remote server that acts for users needs OAuth. A local server takes
      its credentials from the environment instead.
    - The MCP server is an OAuth *resource server*. It publishes protected
      resource metadata, answers a request without a valid token with `401`
      and a pointer to that metadata, and checks every token: signature,
      issuer, expiry, scopes, and that it was issued for this server.
    - Scopes say what the user allowed the client to do. Keep them few,
      grouped by consequence, and ask for more when a call needs them, with
      `403` and `insufficient_scope`.
    - The token names the user. Every tool still checks what that user may
      do with the object at hand.
    - Tokens without a user, from machine clients, get rights you defined
      for them.
    - A token is never passed on. To call another API for the user, the
      server exchanges it for a token issued for that API, for the same
      user.

The orders server worked on the developer's laptop without any login. On
its first day as a remote server, a question comes up that the laptop never
asked: whose orders? An assistant somewhere on the internet calls
`cancel_order` with an order number. The server must know which person the
call is for, whether that person allowed this assistant to cancel orders,
and whether the order is theirs.

MCP answers the first two questions with OAuth 2.1, which the specification
adopts for servers reached over HTTP. The third is the server's own
business, on every call. This chapter covers both, from the server's side:
what it publishes, how it checks a token, how scopes are designed and
requested, and what changes for callers without a user. The
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/06-access-control.md)
covers the design of user rights in depth.

## When a server needs authorization

| Server | Authorization |
| --- | --- |
| Local, over stdio | None from MCP. The user is the one who started it; credentials for other systems come from the environment (Chapter 10) |
| Remote, with public data only, such as a product catalog | Optional. Without login, the server still needs limits per client (Chapter 13) |
| Remote, acting for users | OAuth, as this chapter describes |
| Remote, called by other programs without a user | OAuth with client credentials (below) |

The specification makes authorization optional, and leaves the choice to
the server. In practice, a remote server that touches anyone's data needs
it, and adding it later breaks every client that connected without it.

## How a client gets a token

Three parties take part. The *MCP server* is the resource server: it holds
what the user wants to reach, and it accepts tokens. The *authorization
server*, usually the company's identity provider, logs the user in, asks for
consent, and issues tokens. The *client* in the host gets a token for the
user and sends it with every request.

```mermaid
sequenceDiagram
    participant U as User in a browser
    participant A as Authorization server
    participant C as Client in the host
    participant S as MCP server
    C->>S: POST /mcp without a token
    S-->>C: 401 with WWW-Authenticate pointing to the metadata
    C->>S: GET protected resource metadata
    S-->>C: resource, authorization servers, scopes
    C->>A: GET authorization server metadata
    C->>U: open the login page, with PKCE and resource
    U->>A: log in and consent
    A-->>C: authorization code, through the redirect
    C->>A: exchange the code for a token
    A-->>C: access token for the MCP server
    C->>S: POST /mcp with Authorization Bearer token
    S-->>C: result
```

The server's part is small, and precise:

1. **Publish protected resource metadata** (RFC 9728): a JSON document that
   names the server and the authorization servers that issue tokens for it.
2. **Answer a request without a valid token with `401`,** and a
   `WWW-Authenticate` header that points to the metadata.
3. **Check every token on every request.** Nothing else in the request is
   trusted until the token is.

Everything else, the login page, consent, client registration, and issuing
tokens, belongs to the authorization server. Do not build one into the MCP
server. The SDK can host one, but its documentation advises against it for
new servers: use your company's identity provider, or a hosted one.

## A resource server in Python

The orders server checks JSON Web Tokens signed by the shop's identity
provider:

```python
import anyio
import jwt

from mcp.server import MCPServer
from mcp.server.auth.provider import AccessToken, TokenVerifier
from mcp.server.auth.settings import AuthSettings

ISSUER = "https://login.shop.example"
RESOURCE = "https://mcp.shop.example/mcp"


class JwtVerifier(TokenVerifier):
    """Accepts only access tokens that the shop's identity provider issued for this server."""

    def __init__(self, jwks_url: str) -> None:
        self.keys = jwt.PyJWKClient(jwks_url)  # fetches and caches the provider's public keys

    async def verify_token(self, token: str) -> AccessToken | None:
        try:
            key = await anyio.to_thread.run_sync(self.keys.get_signing_key_from_jwt, token)
            claims = jwt.decode(
                token,
                key,
                algorithms=["RS256"],
                audience=RESOURCE,
                issuer=ISSUER,
                options={"require": ["exp", "iss", "aud", "sub", "client_id"]},
            )
        except jwt.PyJWTError:
            return None  # the SDK answers 401
        return AccessToken(
            token=token,
            client_id=claims["client_id"],
            scopes=claims.get("scope", "").split(),
            expires_at=claims["exp"],
            resource=RESOURCE,
            subject=claims["sub"],
            claims=claims,
        )


verifier = JwtVerifier(f"{ISSUER}/.well-known/jwks.json")

mcp = MCPServer(
    "orders",
    token_verifier=verifier,
    auth=AuthSettings(
        issuer_url=ISSUER,  # as strings, so that no trailing slash is added
        resource_server_url=RESOURCE,
        required_scopes=["orders:read"],
        validate_token_resource=True,
    ),
)
```

The verifier makes every check that the specification and OAuth require:

- **The signature,** with the identity provider's public keys, and only
  with the algorithm you expect. Never accept the algorithm a token names
  for itself.
- **The issuer:** the identity provider you trust, not just anyone who can
  sign a token.
- **The audience:** this server. A token that the same identity provider
  issued for another service is not valid here, even for the same user.
  The specification requires this check, and `validate_token_resource=True`
  makes the SDK check it once more against `resource_server_url`.
- **The expiry,** and the claims the tools rely on.

A token that fails any check gets `None`, and the SDK answers `401`. If
your identity provider issues opaque tokens instead of JWTs, the verifier
asks the provider about each token with token introspection (RFC 7662), and
caches the answer for a short time.

`AuthSettings` does the rest. The SDK serves the metadata at
`/.well-known/oauth-protected-resource/mcp`:

```json
{
  "resource": "https://mcp.shop.example/mcp",
  "authorization_servers": ["https://login.shop.example"],
  "scopes_supported": ["orders:read"],
  "bearer_methods_supported": ["header"]
}
```

It answers requests without a valid token with `401` and a pointer to that
document:

```http
HTTP/1.1 401 Unauthorized
WWW-Authenticate: Bearer error="invalid_token", error_description="Authentication required",
    resource_metadata="https://mcp.shop.example/.well-known/oauth-protected-resource/mcp"
```

And it refuses tokens without the scopes in `required_scopes` with `403`.
The specification also recommends a `scope` parameter in the `401`, which
the SDK leaves out; clients then ask for the scopes in `scopes_supported`.

### The server's address

The address in `resource` is the server's identity in OAuth. The client
asks for a token *for* this address, the authorization server writes it
into the token's audience, and the server compares it. It must be the same
string in all three places:

- **The public address,** as clients see it, such as
  `https://mcp.shop.example/mcp`, not the internal address behind the load
  balancer.
- **With `https`, without a fragment,** and preferably without a trailing
  slash.
- **Stable.** Changing it invalidates every token and every client's
  stored authorization.

## Who is calling

With a valid token, `get_access_token()` returns it inside any tool. The
token says who the user is, and which scopes they granted:

```python
from mcp.server.auth.middleware.auth_context import get_access_token
from mcp.server.mcpserver.exceptions import ToolError

from server import mcp

ORDERS = {"A-1100": {"customer": "user-4711", "state": "processing"}}


def require(scope: str) -> str:
    """Return the ID of the user the token speaks for, if the token carries the scope."""
    token = get_access_token()
    if token is None or token.subject is None:
        raise ToolError("This tool works only for a signed-in user.")
    if scope not in token.scopes:
        raise ToolError(
            f"The user has not allowed this app to use '{scope}'. "
            "Tell the user that this needs their consent, and stop."
        )
    return token.subject


@mcp.tool()
def cancel_order(order_number: str) -> str:
    """Cancel one of the user's orders that has not shipped yet."""
    user_id = require("orders:write")
    order = ORDERS.get(order_number)
    if order is None or order["customer"] != user_id:
        raise ToolError(f"There is no order {order_number} for this user.")
    order["state"] = "cancelled"
    return f"Order {order_number} is cancelled."
```

Two checks happen here, and both are needed:

- **The scope** says whether the user allowed *this client* to cancel
  orders.
- **The ownership** says whether *this user* may cancel *this order*. A
  valid token with the right scope still must not cancel someone else's
  order. The error says the order does not exist, rather than that it
  belongs to someone else, so that order numbers cannot be probed.

The user's ID comes from the token, never from an argument. A tool that
takes `customer_id` as a parameter lets the model, or whoever wrote the text
the model read, choose whose orders to touch (Chapter 05). The `sub` claim
is unique only per issuer. A server that accepts tokens from several
issuers keys users by issuer and subject together.

## Designing scopes

A *scope* names something the user can allow a client to do. Scopes limit
what a client can do with the user's rights; they never add rights. A user
who is not support staff cannot refund an order, whatever scope the token
carries.

| Guideline | Example |
| --- | --- |
| Few scopes, by area and consequence | `orders:read`, `orders:write`, `orders:refund` |
| Not one per tool | `search_orders` and `get_order` both need `orders:read` |
| A separate scope for what costs money or cannot be undone | `orders:refund`, `payments:send` |
| No catch-all scopes | Not `orders:*` or `admin` |
| `scopes_supported` lists only what basic use needs | `orders:read`; more is asked for when needed |

Users see scopes on the consent screen, so name them for what they allow.
Do not list `offline_access` among your scopes, which the specification
discourages: whether a client may refresh its tokens is the authorization
server's business.

## Asking for more later

A user starts with `orders:read`, and later asks the assistant to cancel an
order. The client needs a token with `orders:write`. The specification
describes how the server asks for it: answer the call with `403`, error
`insufficient_scope`, and the scopes the call needs. The client then asks
the user for consent once more, gets a new token, and sends the call again.

That answer must come before the tool runs, as an HTTP response, and the
SDK only checks scopes for the whole endpoint. The mirrored headers make a
check per tool simple: `Mcp-Method` and `Mcp-Name` say which tool a request
calls, and the SDK guarantees that they match the body (Chapter 10).

```python
from starlette.datastructures import Headers
from starlette.middleware import Middleware
from starlette.responses import JSONResponse
from starlette.types import ASGIApp, Receive, Scope, Send

from mcp.server.auth.middleware.bearer_auth import AuthenticatedUser
from mcp.server.transport_security import TransportSecuritySettings

import tools  # noqa: F401  registers the tools
from server import mcp

TOOL_SCOPES = {"cancel_order": ["orders:read", "orders:write"]}
METADATA = "https://mcp.shop.example/.well-known/oauth-protected-resource/mcp"


class ScopeChallenge:
    """Answers 403 when a tool needs scopes the token lacks, so the client can ask the user."""

    def __init__(self, app: ASGIApp) -> None:
        self.app = app

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        user = scope.get("user")  # a request without a valid token goes on to the SDK's 401
        if scope["type"] == "http" and isinstance(user, AuthenticatedUser):
            headers = Headers(scope=scope)
            is_call = headers.get("mcp-method") == "tools/call"
            needed = TOOL_SCOPES.get(headers.get("mcp-name", ""), []) if is_call else []
            if any(s not in user.scopes for s in needed):
                challenge = (
                    f'Bearer error="insufficient_scope", scope="{" ".join(needed)}", '
                    f'resource_metadata="{METADATA}"'
                )
                response = JSONResponse(
                    {"error": "insufficient_scope"},
                    status_code=403,
                    headers={"WWW-Authenticate": challenge},
                )
                await response(scope, receive, send)
                return
        await self.app(scope, receive, send)


app = mcp.streamable_http_app(
    transport_security=TransportSecuritySettings(allowed_hosts=["mcp.shop.example"]),
)
app.user_middleware.append(Middleware(ScopeChallenge))  # innermost: runs after the token check
```

A call to `cancel_order` with a read-only token now gets:

```http
HTTP/1.1 403 Forbidden
WWW-Authenticate: Bearer error="insufficient_scope", scope="orders:read orders:write",
    resource_metadata="https://mcp.shop.example/.well-known/oauth-protected-resource/mcp"
```

Some details matter:

- **Name every scope the call needs,** in one challenge, as the
  specification asks: here `orders:read` too. Clients combine the scopes
  they had with the ones you name, and give up after a few attempts.
- **The middleware runs after the token check,** so a request without a
  valid token still gets the SDK's `401`, not a `403`.
- **The tool keeps its own check.** Clients of older revisions send no
  `Mcp-Name` header, and a header check is only one layer. `require()` in
  the tool is the check that always runs.
- **Machine clients may give up** instead of asking again: the
  specification lets clients without a user abort on `insufficient_scope`.

### Hide the tool, or show it?

The tool list may differ by the token presented. Should a user with only
`orders:read` see `cancel_order` at all? Decide by whether consent could
change the answer:

- **Show what the user could get with consent.** If the tool is hidden,
  the model never calls it, and the user never gets the chance to agree.
- **Hide what the user can never use.** A customer never gets
  `refund_order`, whatever they agree to; that tool is for support staff,
  and only costs the customer's model tokens and attention (Chapter 04).

A list that depends on the user carries `"cacheScope": "private"`
(Chapter 10), and hidden is never the same as forbidden: every tool checks
every call.

## How clients register

Before a client can ask for a token, the authorization server must know it.
The specification lists the ways, in the order clients try them:

| Way | How it works | Status |
| --- | --- | --- |
| Pre-registration | You register the client in advance, and give it a client ID | For clients you know, such as your own app, or a host your company uses |
| Client ID Metadata Document | The client ID is an `https` address where the client publishes its name and redirect addresses. The authorization server fetches it | Recommended for clients you do not know in advance |
| Dynamic Client Registration | The client registers itself through an endpoint of the authorization server | Deprecated since revision 2026-07-28 |

For a server author, the decision is the authorization server's support. A
server that strangers' assistants should be able to use needs an
authorization server that supports Client ID Metadata Documents, and says
so in its metadata with `client_id_metadata_document_supported`. The
authorization server then has duties of its own: check that the document's
`client_id` is exactly the address it was fetched from, accept only the
redirect addresses the document lists, guard its fetches against requests
to internal addresses (Chapter 12), and show the client's host name on the
consent screen, so that users can tell a real client from an impostor.
Companies can add a policy of their own, such as accepting only clients
from certain domains.

## Callers without a user

A nightly job that collects order statistics has no user to log in. With
the OAuth Client Credentials extension (Chapter 03), it gets a token for
itself, as an application. For the server, that token names a client, and
no person. How such a token looks depends on the authorization server:
some leave out the `sub` claim, others set it to the client ID. Decide by a
list of machine clients you set up yourself, not by guessing:

```python
from dataclasses import dataclass

from mcp.server.auth.middleware.auth_context import get_access_token
from mcp.server.mcpserver.exceptions import ToolError

SERVICE_ACCOUNTS = {"nightly-reports": "svc-reporting"}  # machine clients you registered yourself


@dataclass(frozen=True)
class Caller:
    account: str  # the user, or the service account of a machine client
    is_service: bool
    scopes: frozenset[str]


def current_caller() -> Caller:
    token = get_access_token()
    if token is None:
        raise ToolError("This tool needs a signed-in caller.")
    if token.client_id in SERVICE_ACCOUNTS and token.subject in (None, token.client_id):
        return Caller(SERVICE_ACCOUNTS[token.client_id], True, frozenset(token.scopes))
    if token.subject is None:
        raise ToolError("This token names no user, and its client is not a known service.")
    return Caller(token.subject, False, frozenset(token.scopes))
```

Each machine client acts as a service account with rights you defined, as
narrow as its job. A token without a user is never a token with every
right. Tools that act for "the current user", such as `cancel_order`,
refuse service callers, unless you have decided what they mean for one.
And because nobody watches a machine client, log what it does in an audit
trail of its own.

## Enterprise-managed authorization

With Enterprise-Managed Authorization (Chapter 03), the company's identity
provider decides which employees may use your server, and the client
exchanges the employee's login for a token from your authorization server,
without a consent screen. The work falls to the authorization server, which
checks the identity provider's statements and maps the employee to an
account in your system. The MCP server sees an ordinary access token and
checks it as above. Two things change for the tools: the company's policy
may grant fewer scopes than a user would, so missing scopes must lead to
clear errors, and the user's ID comes from the company's identity provider,
which the authorization server must map consistently.

## Calling other systems

The orders server calls the payment service to refund an order. It must
not send the user's token along. The specification forbids it: a server
accepts only tokens issued for itself, and must not pass them on. A token
passed on would let the payment service accept a token not meant for it,
and would make the MCP server a door for stolen tokens. Use one of these
instead:

| Way | When |
| --- | --- |
| Token exchange (RFC 8693) | Your identity provider exchanges the user's token for a new one, addressed to the payment service, for the same user |
| The server's own credentials | The downstream system trusts the server to act for users, and gets the user's ID for its own checks and its audit log |
| The user's own connection to a third party | The user connects their account, for example at a calendar provider, once, through URL-mode elicitation (Chapter 07). The server stores that token encrypted, and uses it only for this user |

The second way makes your server a deputy that acts with more rights than
the user has. It must check the user's rights itself before every call
(Chapter 12).

### From the MCP server to a REST API

A user asks the assistant what they paid for an order. The client calls
`get_payments` on the orders server, with the user's token for the orders
server. The payments live in the payment service, a REST API that the
same identity provider protects. The payment service must learn which
user the request is for, and that the user allowed it. So the orders
server forwards the user's authorization, not the user's token: it
exchanges the token for a new one, issued for the payment service, for
the same user. In the diagram, token 1 is the user's token for the orders
server, and token 2 the new one for the payment service.

```mermaid
sequenceDiagram
    participant C as Client in the host
    participant S as Orders server (MCP)
    participant A as Authorization server
    participant P as Payment service (REST)
    C->>S: get_payments, token 1
    S->>S: check token 1
    S->>A: exchange token 1
    A-->>S: token 2, same user
    S->>P: GET /payments, token 2
    P->>P: check token 2 and the user's rights
    P-->>S: payments
    S-->>C: result
```

The exchange is an ordinary request to the authorization server's token
endpoint, defined in RFC 8693:

```python
import os

import httpx

from mcp.server.auth.middleware.auth_context import get_access_token
from mcp.server.mcpserver.exceptions import ToolError

from server import ISSUER, mcp

TOKEN_ENDPOINT = f"{ISSUER}/oauth/token"
PAYMENTS = "https://payments.shop.example"
ORDERS_SERVER = httpx.BasicAuth("orders-mcp", os.environ["ORDERS_MCP_SECRET"])  # its own client ID

http = httpx.AsyncClient(timeout=10)


async def token_for_payments(scope: str) -> str:
    """Exchange the user's token for one that the payment service accepts, for the same user."""
    user_token = get_access_token()
    if user_token is None or user_token.subject is None:
        raise ToolError("This tool works only for a signed-in user.")
    response = await http.post(
        TOKEN_ENDPOINT,
        auth=ORDERS_SERVER,  # the orders server proves who it is
        data={
            "grant_type": "urn:ietf:params:oauth:grant-type:token-exchange",
            "subject_token": user_token.token,  # and for whom it asks
            "subject_token_type": "urn:ietf:params:oauth:token-type:access_token",
            "resource": PAYMENTS,  # the new token is valid at the payment service only
            "scope": scope,
        },
    )
    if response.status_code != 200:
        raise ToolError("The payments of this user cannot be shown. Tell the user, and stop.")
    return response.json()["access_token"]


@mcp.tool()
async def get_payments(order_number: str) -> str:
    """Show the payments and refunds for one of the user's orders."""
    token = await token_for_payments("payments:read")
    response = await http.get(
        f"{PAYMENTS}/payments",
        params={"order": order_number},
        headers={"Authorization": f"Bearer {token}"},
    )
    if response.status_code in (403, 404):  # the payment service checked the user's rights
        raise ToolError(f"There are no payments for order {order_number} for this user.")
    if response.status_code != 200:
        raise ToolError("The payment service is not available. Tell the user to try again later.")
    lines = [f"{p['date']} {p['kind']} {p['amount']} {p['currency']}" for p in response.json()]
    return "\n".join(lines) or f"Order {order_number} has no payments yet."
```

The request names two parties. The orders server authenticates as itself,
with its own client ID and secret at the authorization server; a signed
key (`private_key_jwt`) avoids the shared secret. The user's token, as
`subject_token`, says for whom it asks. `resource` names the payment
service, and `scope` the least that the call needs. The authorization
server then decides:

- **Whether the user's token is valid,** and still active.
- **Whether the orders server may exchange tokens for the payment
  service** at all. Its administrators set this per client and target;
  without such a rule, the exchange is refused.
- **Which scopes the new token gets:** never more than the user may have,
  and only those the rule allows.

The payment service receives a token like this one:

```json
{
  "iss": "https://login.shop.example",
  "aud": "https://payments.shop.example",
  "sub": "user-4711",
  "scope": "payments:read",
  "act": {"sub": "orders-mcp"},
  "exp": 1796212800
}
```

- **The payment service checks it** as the MCP server checks its own:
  signature, issuer, its own address as the audience, expiry, and scope.
  Then it applies its own rules to `user-4711`, and finds whether the
  order is theirs. The user's rights are checked where the data is, so a
  bug in the orders server cannot show one user another user's payments.
- **The user stays the user.** `sub` names the same person. Many
  authorization servers also name the orders server in the `act` claim,
  the *actor*, so that the payment service and its audit log can tell a
  request through the orders server from one by the user's own app.
- **The new token is narrow and short-lived.** Ask for the scope that the
  call needs, not for everything the user has. To spare the authorization
  server a request per call, cache the new token for the same incoming
  token until shortly before it expires; never share it between users.
- **Failures are tool errors in plain words.** A refused exchange, a `403`,
  or a `404` tells the model what to tell the user, not why; the details
  go to the server's log. Someone else's order gets the same answer as an
  order that does not exist.
- **The order number is a query parameter,** which `httpx` encodes, and
  not part of the path, where `../admin` would change the endpoint that
  the server calls (Chapter 12).
- **Neither token reaches the model,** in results, errors, or logs
  (Chapter 18).

Many identity providers support token exchange, some under another name,
such as the on-behalf-of flow of Microsoft Entra ID, which follows the
same idea with its own parameters. Check what yours supports before you
design around it.

Two cases need another way. A REST API that cannot take such tokens, such
as an older internal service that knows only API keys, gets the second way
of the table: the orders server calls with its own credentials and sends
the user's ID along, and the API accepts that ID only from callers it has
authenticated as trusted services. The orders server then checks the
user's rights to every object before every call. And a third party's API,
behind another identity provider, does not accept tokens from yours: the
user connects their account there, the third way of the table.

## Testing authorization

The SDK's in-memory client skips authorization entirely: there is no HTTP,
so there is no token. Tests that use it test the tools, not the checks.
Test authorization over HTTP, with tokens the test signs itself:

```python
import time

import httpx
import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa

import server
from app import app

KEY = rsa.generate_private_key(public_exponent=65537, key_size=2048)


class OwnKeys:
    def get_signing_key_from_jwt(self, token):
        return KEY.public_key()


server.verifier.keys = OwnKeys()  # the tests sign their own tokens


def token(scope: str, audience: str = server.RESOURCE) -> str:
    claims = {"iss": server.ISSUER, "aud": audience, "sub": "user-4711", "client_id": "test"}
    claims |= {"scope": scope, "exp": int(time.time()) + 60}
    return jwt.encode(claims, KEY, algorithm="RS256")


@pytest.fixture(scope="module")
def anyio_backend():
    return "asyncio"


@pytest.fixture(scope="module")
async def client():
    async with app.router.lifespan_context(app):
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(transport=transport, base_url="https://mcp.shop.example") as c:
            yield c


async def cancel(client: httpx.AsyncClient, access_token: str | None) -> httpx.Response:
    headers = {
        "Accept": "application/json, text/event-stream",
        "MCP-Protocol-Version": "2026-07-28",
        "Mcp-Method": "tools/call",
        "Mcp-Name": "cancel_order",
    }
    if access_token:
        headers["Authorization"] = f"Bearer {access_token}"
    meta = {"io.modelcontextprotocol/protocolVersion": "2026-07-28",
            "io.modelcontextprotocol/clientCapabilities": {}}
    params = {"name": "cancel_order", "arguments": {"order_number": "A-1100"}, "_meta": meta}
    body = {"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": params}
    return await client.post("/mcp", headers=headers, json=body)


@pytest.mark.anyio
async def test_no_token_points_to_the_metadata(client):
    response = await cancel(client, None)
    assert response.status_code == 401
    assert "resource_metadata=" in response.headers["WWW-Authenticate"]


@pytest.mark.anyio
async def test_token_for_another_server_is_refused(client):
    other_server = token("orders:read orders:write", audience="https://other.example/mcp")
    response = await cancel(client, other_server)
    assert response.status_code == 401


@pytest.mark.anyio
async def test_missing_scope_asks_for_it(client):
    response = await cancel(client, token("orders:read"))
    assert response.status_code == 403
    assert 'scope="orders:read orders:write"' in response.headers["WWW-Authenticate"]


@pytest.mark.anyio
async def test_enough_scope_cancels(client):
    response = await cancel(client, token("orders:read orders:write"))
    assert response.status_code == 200
    assert "is cancelled" in response.text
```

Add cases for expired tokens, other issuers, other users' objects, and
service callers. Chapter 15 covers testing in general.

## Checklist

- [ ] A remote server that touches anyone's data requires a token from the
  first release; a local server takes credentials from the environment.
- [ ] The server publishes protected resource metadata, and answers
  requests without a valid token with `401` and a pointer to it.
- [ ] Every token is checked on every request: signature with a fixed
  algorithm, issuer, audience equal to the server's public address, expiry.
- [ ] The authorization server is your identity provider or a hosted one,
  not code inside the MCP server, and it supports Client ID Metadata
  Documents if strangers' clients should connect.
- [ ] Scopes are few, grouped by consequence, named for the consent
  screen, and `scopes_supported` lists only what basic use needs.
- [ ] A call that needs more scopes gets `403` with `insufficient_scope`
  and every scope it needs, and the tool checks the scope itself as well.
- [ ] Every tool takes the user from the token, never from an argument,
  and checks the user's right to the object at hand.
- [ ] Machine clients act as service accounts with rights defined for
  them, and their actions are logged.
- [ ] No token is passed on. Calls to other APIs for the user carry a
  token exchanged for that API, with the narrowest scope, and the API
  checks the user's rights itself.
- [ ] Authorization is tested over HTTP, with missing, expired, foreign,
  and insufficient tokens.
