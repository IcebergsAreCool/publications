# 06 — Access control for REST and MCP

!!! abstract "In short"
    - Every call answers four questions in turn: Is the credential genuine?
      Which application is calling? Which user does it act for, and what may
      that user do? Is the action allowed right now?
    - The client application decides which operations are *visible*. The
      user's rights decide what is *allowed*. A call needs both.
    - Identity comes only from a validated token, never from a tool argument
      or a request body.
    - On both doors, users log in at your identity provider through OAuth.
      Their rights are looked up in the core, not read from the token.

Chapter 05 connected a REST adapter and an MCP adapter to the same use cases.
This chapter is about who may come through those doors, and what they may do
once inside.

## Four questions for every call

Take one request. Alice works in support at the customer Acme. She asks her
support copilot, an AI assistant, to triage ticket T-10423. Before anything
happens, the application answers four questions:

1. **Is the credential genuine?** The token must be valid, unexpired, and
   issued for this application. This is *authentication*.
2. **Which application is calling?** The support copilot may triage tickets.
   A partner's agent would not even see that operation. This is *layer 1*:
   the client.
3. **Who is the user, and what may she do?** Alice must have a support role
   at Acme, and she must have allowed the copilot to triage on her behalf.
   This is *layer 2*: the user.
4. **Is this action allowed right now?** Business rules and limits still
   apply, for example on how many changes one person may make per hour
   (Chapter 08).

Each question has a fixed place in the hexagon:

| Layer | Question | Decided by | Where |
| --- | --- | --- | --- |
| 0. Authentication | Is the credential genuine, unexpired, and meant for us? | Token validation | Driving adapter (shared identity module) |
| 1. Client profile | Which operations does this *client* get? | Client profile | Driving adapter |
| 2a. Delegation | Which permissions has the user granted *this client*? | OAuth scopes in the token | Driving adapter, carried in `Actor` |
| 2b. User rights | What may *this user* do in the application? | Roles, memberships, ownership | **Core**, behind a port |
| 3. Business rules | Is this action allowed *now*, for *this* resource? | Domain policy and limits (Chapter 08) | **Core** |

A call is allowed only if *every* layer allows it:

```text
allowed = in_client_profile(op)                 # layer 1
      and op.required_scopes ⊆ token.scopes     # layer 2a: delegated to client
      and user_has_right(actor, op, resource)   # layer 2b: user's own rights
      and policy_allows(actor, op, resource)    # layer 3
```

This has two useful consequences. A powerful client cannot give a user more
rights than the user has. And a powerful user cannot give a narrow client more
than its profile and the scopes the user agreed to.

Every layer works the same way on REST and MCP, because both adapters produce
the same `Actor` and call the same use cases.

## One Actor for every door

Each door checks credentials in its own way, but all of them produce the same
`Actor` value, and the core treats it the same way. The rest of the chapter
fills in the details; this table gives the overview.

| | REST | MCP over Streamable HTTP | MCP over stdio |
| --- | --- | --- | --- |
| Credential | OAuth 2 / OIDC bearer token, session cookie, or API key | OAuth 2.1 access token, per the MCP authorization specification | None on the wire; the process runs as the local user |
| Who validates it | REST adapter middleware | MCP adapter / HTTP middleware (the server acts as an OAuth resource server) | Launcher configuration |
| Produces | `Actor(user_id, tenant, scopes, channel="rest")` | `Actor(user_id, tenant, scopes, channel="mcp")` | `Actor(local_user, …, channel="mcp-stdio")` |

Four rules keep this safe:

1. **Take identity only from the validated credential**, never from tool
   arguments or request bodies. A tool parameter called `user_id` invites a
   model, or an attacker's injected text, to impersonate someone.
2. **Act for the user, not for the agent.** The MCP token should represent
   the person who authorized the client, so that the core applies that
   person's permissions. The client's identity is still recorded, separately,
   in the `Actor`, for auditing.
3. **Use the same scope names on both doors**, for example `tickets:triage`,
   so that one policy covers both. A channel may grant *fewer* scopes, since
   agents often should not have every permission a person has. But a scope
   never means something different on another channel.
4. **Do not pass tokens on.** If the core needs to call another service, a
   driven adapter gets its own credentials. Forwarding the caller's token to
   other APIs breaks the token's audience restriction and makes the audit
   trail unreliable.

## Layer 1: identify the client, shape the door

One MCP server is often used by very different clients: an internal support
copilot, a general-purpose desktop assistant used by staff, a partner's
agent, and an automated nightly job. They should not all see the same tools.
A partner's agent has no business seeing `request_refund`. A small, fast model
in a chat widget works better with three tools than with thirty. Every extra
tool takes up room in the model's context and is one more chance to pick the
wrong one.

REST has the same need: different consumers get different operations,
documentation, and limits. This section shows how to identify the client, how
to give each client its own tool list on MCP, and how to do the same on REST,
all from one list of operations.

### Three identities, not one

Keep three questions apart. Each has its own answer, and each answer comes
from a different source you can trust:

| Question | Example | Decides |
| --- | --- | --- |
| **Who is the user?** | `alice@example.com`, tenant `acme` | What the actor may do: core authorization |
| **Which client is calling?** | `support-copilot`, `partner-agent-globex`, `nightly-retriage` | Which operations are *exposed*, with which descriptions and limits |
| **Through which channel?** | `rest`, `mcp`, `mcp-stdio` | Protocol translation, telemetry |

Extend the `Actor` from the start of this chapter so that the core can see all
three:

```python
@dataclass(frozen=True)
class Actor:
    user_id: str
    tenant: str
    scopes: frozenset[str]
    client_id: str          # verified client identity
    channel: str            # "rest" | "mcp" | "mcp-stdio"
```

The client identity serves two purposes. In the **adapter**, it selects the
client's *profile*: which tools it sees. In the **core**, it can be a real
business rule input, for example "refunds proposed by agent clients always
require human confirmation". Rules of that second kind belong in the use
case, like any other rule.

### Identifying MCP clients

A client can tell you who it is in several ways. Some can be verified; others
are only claims. Rank them by how far you can trust them:

| Method | Trust | Use for |
| --- | --- | --- |
| **OAuth access token** (remote servers). Your authorization server writes the client's ID into the token (`client_id` or `azp`). | Verified | Choosing the profile; input to authorization |
| **Client registration.** The client is registered in advance, is identified by an HTTPS URL it controls (a *Client ID Metadata Document*), or registers itself (*Dynamic Client Registration*). These are the options in the MCP authorization specification. | As far as your registration process checks it | Deciding which profile a new client may get |
| **mTLS client certificate** for server-to-server agents | Verified | Machine clients such as batch jobs |
| **Per-client credential** for local (stdio) servers, such as a client-specific API key in the launch configuration | As strong as the credential | Local and desktop installations |
| **Self-reported name**, such as `clientInfo` or `User-Agent` | Untrusted: any client can claim any name | Telemetry and compatibility workarounds; **never** for choosing the profile or for authorization |

Give unknown or newly registered clients a minimal default profile. Move a
client to a richer profile only through an explicit decision, such as an
administrator approving a registration or a contract with a partner. Never
do it automatically because of what the client claims to be.

### One catalog, many profiles

Describe every operation once, in a *catalog*, together with how it appears
on each door: its REST route and its MCP tool definition. Then define a
*profile* for each client: a selection from the catalog, with its own limits
and, if needed, its own descriptions. The catalog and the profiles live in the
adapter layer and the composition root, not in the core. They decide which
doors exist for whom, not what is allowed behind them.

```python
# adapters/inbound/catalog.py
@dataclass(frozen=True)
class Operation:
    name: str                              # "triage_ticket"
    invoke: Callable[[UseCases, Actor, dict], object]
    required_scopes: frozenset[str]        # e.g. {"tickets:triage"}
    rest: RestBinding | None = None        # ("POST", "/tickets/{ticket_id}/triage")
    mcp: McpBinding | None = None          # description, input schema, annotations


@dataclass(frozen=True)
class ClientProfile:
    operations: frozenset[str]
    skills: frozenset[str] = frozenset()
    descriptions: Mapping[str, str] = field(default_factory=dict)  # per-client wording
    rate_limit_per_minute: int = 60
```

```yaml
# config/client_profiles.yaml
default:                       # unknown or newly registered clients
  operations: [get_ticket_status]
  rate_limit_per_minute: 20

support-copilot:
  operations: [list_untriaged_tickets, triage_ticket, draft_reply, request_review]
  skills: [triage-backlog]
  rate_limit_per_minute: 300

partner-agent-globex:
  operations: [get_ticket_status, open_ticket]
  descriptions:
    open_ticket: "Open a support ticket on behalf of a Globex customer."

nightly-retriage:
  operations: [list_untriaged_tickets, triage_ticket]
```

An operation is **visible** to a request when it is in the client's profile
*and* the token carries its required scopes:

```python
def visible_operations(catalog, profiles, actor: Actor) -> list[Operation]:
    profile = profiles.get(actor.client_id, profiles["default"])
    return [op for op in catalog
            if op.name in profile.operations
            and op.required_scopes <= actor.scopes]
```

Because the scopes are checked as well as the profile, a user with fewer
permissions sees fewer tools, even in a rich client. The model is not tempted
into calls that would fail anyway.

### Serving per-client tool lists in MCP

There are two ways to build this. Both reuse the same `UseCases` and the same
catalog.

**Option A: one endpoint per profile.** Build one MCP server per profile and
mount each one at its own path. Authentication middleware checks that the
token's client is assigned to that path. This option is static, simple, and
easy to test, and the `FastMCP` API from Chapter 05 is enough:

```python
def build_profile_server(name: str, profile: ClientProfile,
                         catalog, use_cases, current_actor) -> FastMCP:
    mcp = FastMCP(f"support-{name}", streamable_http_path="/")
    for op in catalog:
        if op.mcp and op.name in profile.operations:
            mcp.add_tool(make_tool_fn(op, use_cases, current_actor),
                         name=op.name,
                         description=profile.descriptions.get(op.name,
                                                              op.mcp.description),
                         annotations=op.mcp.annotations)
    return mcp

for name, profile in profiles.items():
    app.mount(f"/mcp/{name}",
              require_client(name, build_profile_server(name, profile, ...)
                                   .streamable_http_app()))
```

If a server has several of these sub-apps, each one's session manager must be
running, for example by entering all of them in the application's lifespan.

**Option B: one endpoint, filtered per request.** Use the SDK's lower-level
server interface. The `tools/list` handler returns the operations visible to
the caller, and the `tools/call` handler checks visibility again before it
runs anything. This option is more flexible, and the list can also reflect
the user's scopes. The example shows the idea; check your SDK for the current
handler signatures:

```python
server = Server("support-triage")

@server.list_tools()
async def list_tools() -> list[types.Tool]:
    actor = current_actor()
    return [to_mcp_tool(op, profiles, actor)
            for op in visible_operations(catalog, profiles, actor) if op.mcp]

@server.call_tool()
async def call_tool(name: str, arguments: dict):
    actor = current_actor()
    op = next((o for o in visible_operations(catalog, profiles, actor)
               if o.name == name), None)
    if op is None:
        raise ValueError(f"Unknown tool: {name}")  # same answer as a nonexistent tool
    return op.invoke(use_cases, actor, arguments)
```

!!! warning "Hiding a tool is not access control"
    A client can call a tool that was never listed to it. So `tools/call`
    must enforce the same visibility as `tools/list`, and the use case still
    checks permissions as always. Hiding tools keeps the model's context small
    and focused; enforcement is a separate layer, and it is mandatory. When a
    client calls a hidden tool, answer exactly as you would for a tool that
    does not exist, so that the client cannot learn which tools it is
    missing.

A few more rules complete the picture:

- **Apply the profile to everything the client sees**, including skills,
  prompts, and resources. A skill (Chapter 07) that names a tool the client
  cannot see is broken for that client. Filter skills by profile, and add a
  CI check that every skill in a profile uses only operations in that
  profile.
- **Vary the wording, never the meaning.** Per-client descriptions are fine,
  such as a shorter text for a small model. But names stay stable, and
  `triage_ticket` means the same thing everywhere.
- **Announce changes during a session.** If visibility can change while a
  session is open, for example after the user grants a new scope, declare
  `tools.listChanged` and send `notifications/tools/list_changed`.
- **Never share cached lists between clients.** One client's tool list must
  not be served from a shared cache to another client. Where the protocol
  version supports cache hints on list results, mark these lists as private.

### Achieving the same on REST

REST has no `tools/list`, but each part of the pattern has a REST
counterpart, driven by the same catalog and profiles.

**Identify the client.** Use the same verified methods as on MCP:

- the client ID in the OAuth access token, including tokens that machine
  clients get for themselves,
- mTLS certificates for business-to-business connections, or
- per-client API keys that are stored hashed, can be rotated, and are
  limited in scope.

An API gateway may already identify callers; it may call them "consumers",
"apps", or "usage plans". In that case, have it pass the verified client ID to
the adapter in a header that only the gateway can set. As on MCP, treat
`User-Agent` and other self-identifying headers as untrusted telemetry.

**Enforce exposure.** A check on every route makes sure the operation is in
the client's profile. Return `404` for operations the client is not meant to
know about. Return `403` when the client may know about the operation but this
user may not perform it. The core checks permissions as always.

```python
def exposed(operation: str):
    def check(actor: Actor = Depends(authenticate)) -> Actor:
        if operation not in {op.name for op in visible_operations(catalog, profiles, actor)}:
            raise HTTPException(status_code=404)
        return actor
    return check

@router.post("/tickets/{ticket_id}/triage")
def triage_ticket(ticket_id: str, actor: Actor = Depends(exposed("triage_ticket"))):
    ...
```

**Present a per-client contract.** The OpenAPI document is REST's
counterpart of `tools/list`. Serve each client a filtered document that
contains only its operations, with its descriptions:

```python
from fastapi.openapi.utils import get_openapi

@app.get("/openapi.json", include_in_schema=False)
def openapi_for_client(actor: Actor = Depends(authenticate)):
    names = {op.name for op in visible_operations(catalog, profiles, actor)}
    routes = [r for r in app.routes if getattr(r, "name", None) in names]
    return get_openapi(title="Support API", version=API_VERSION, routes=routes)
```

In that case, switch off the framework's default, unfiltered document (in
FastAPI, `FastAPI(openapi_url=None)`). For partners, publish the same filtered
documents in a developer portal. API management products often call such a
grouping an "API product". Generate it from the profile configuration instead
of maintaining it by hand.

**Separate prefixes per audience.** The REST counterpart of option A is a
separate route prefix for each audience, such as `/partner/v1/...` and
`/internal/v1/...`. Each prefix is a router built from the catalog for that
profile. This suits contracts with very different promises about stability.

**Tell the client what it can do next.** The REST counterpart of option B is
to tell the client, in each response, which actions are available. There are
two common ways. A *capabilities endpoint*, such as `GET /me/capabilities`,
returns the names of the visible operations; web UIs use it to decide which
buttons to show. *Hypermedia links* in responses, in the style of HAL or
JSON:API, go further: they include only the actions this client and user may
take on this particular resource.

```json
{
  "id": "T-10423",
  "status": "open",
  "_links": {
    "self":   { "href": "/tickets/T-10423" },
    "triage": { "href": "/tickets/T-10423/triage", "method": "POST" }
  }
}
```

A client without `triage_ticket` in its profile gets the same ticket without
the `triage` link. That is the closest REST comes to a per-request tool list.

### Summary: one profile, both doors

| Concern | MCP | REST |
| --- | --- | --- |
| Verified client identity | OAuth token client, client registration, mTLS, per-client credential for stdio | OAuth token client, mTLS, API key, gateway consumer |
| Untrusted hints | `clientInfo` | `User-Agent`, custom headers |
| Presenting the list | Filtered `tools/list`, prompts, resources, skills | Filtered OpenAPI, developer portal product, capabilities endpoint, hypermedia links |
| Enforcing exposure | `tools/call` rejects hidden tools as unknown | Route dependency returns `404` |
| Static variant | Endpoint per profile (`/mcp/partner`) | Prefix per audience (`/partner/v1`) |
| Authorization | Use case in the core, always | Use case in the core, always |
| Limits and telemetry | Per client profile, tagged with `client_id` | Per client profile, tagged with `client_id` |

### Testing per-client exposure

Four tests cover per-client exposure:

1. **Snapshot tests per profile.** Record the exact `tools/list` and the
   filtered OpenAPI document for each profile, so that any change to a
   profile or to the catalog shows up in code review as a diff.
2. **Hidden means rejected.** For each profile, call every operation that is
   *not* exposed, through both adapters. Expect an unknown-tool error on MCP
   and a `404` on REST.
3. **Spoofing.** Send a request with a forged `clientInfo` or `User-Agent`,
   and check that the profile does not change.
4. **Parity.** Run the scenario tables from
   [Testing both doors](05-rest-and-mcp-adapters.md#testing-both-doors) for
   each profile, and check that the same client gets the same outcomes
   through both adapters.

## Layer 2: identify the user, determine their rights

Layer 1 decided which *doors* a client application gets. Layer 2 decides who
is standing in the doorway: **which user the call is made for, and what that
user may do in the application.** The support copilot may offer
`triage_ticket` (layer 1). But only users with a support role in the right
tenant may triage, and only tickets they are allowed to see (layer 2).

### Principles for both doors

**Use the standard protocols: OAuth 2 and OpenID Connect.** Users log in at
an *identity provider* (IdP), with a password, MFA, a passkey, or single
sign-on. Your application never sees passwords; it only checks the tokens the
IdP issues. Other secure options, such as SAML federation behind an OIDC
broker, end in the same place: a token you validate.

**The token says who the user is; the core decides what they may do.** Put
stable facts into the token: the user (`sub`), the tenant, and the scopes the
user granted. Look up roles, group memberships, and rights on specific
objects in the core, through a port. Otherwise a role that was revoked an
hour ago lives on in a token that is still valid.

**Validate every token completely.** Check its signature against the
issuer's published keys, and check the issuer, the audience, the expiry time,
and the not-before time. The audience check is the one most often forgotten.
The token's `aud` must name *this* API or MCP server. A token issued for a
different API must be rejected, even if everything else about it is valid. If
you cannot decode a token yourself, or if revoking access must take effect at
once, ask the authorization server about each token (*token introspection*).

**Limit what a stolen token is worth.** Use short-lived access tokens that
the client renews with a refresh token. Revoking access then takes effect
within minutes. For high-value APIs, consider *sender-constrained* tokens.
They are bound to a certificate or key that only the legitimate client holds
(mTLS-bound tokens or DPoP), so a thief cannot use them.

**Never accept user identity from request bodies or tool arguments.** Only
the validated token or session decides who the user is.

### One identity module, two adapters

Checking the token and building the `Actor` work the same way for both doors.
So they live in one shared module on the inbound side, not in the core and
not copied for each protocol:

```python
# adapters/inbound/identity.py
import jwt                                   # PyJWT
from jwt import PyJWKClient


@dataclass(frozen=True)
class VerifiedIdentity:
    subject: str          # stable user ID from the IdP ("sub")
    tenant: str
    client_id: str        # "azp" / "client_id": which client obtained the token
    scopes: frozenset[str]
    raw_claims: Mapping[str, object]


class TokenValidator:
    def __init__(self, issuer: str, audience: str, jwks_url: str) -> None:
        self._issuer, self._audience = issuer, audience
        self._jwks = PyJWKClient(jwks_url)

    def validate(self, token: str) -> VerifiedIdentity:
        key = self._jwks.get_signing_key_from_jwt(token)
        claims = jwt.decode(token, key.key, algorithms=["RS256", "ES256"],
                            audience=self._audience, issuer=self._issuer,
                            options={"require": ["exp", "iat", "sub", "aud", "iss"]})
        return VerifiedIdentity(
            subject=claims["sub"],
            tenant=claims["tenant"],
            client_id=claims.get("azp") or claims["client_id"],
            scopes=frozenset(claims.get("scope", "").split()),
            raw_claims=claims)


def to_actor(identity: VerifiedIdentity, channel: str) -> Actor:
    return Actor(user_id=identity.subject, tenant=identity.tenant,
                 scopes=identity.scopes, client_id=identity.client_id,
                 channel=channel)
```

The core then looks up the user's rights through a driven port; it does not
read roles from the token. Written out in the use case, the `may_triage`
check from Chapter 04 becomes two checks, one for the delegated scope (2a)
and one for the user's own right (2b):

```python
# application/ports.py
class PermissionDirectory(Protocol):
    def has_right(self, actor: Actor, right: str, resource: ResourceRef) -> bool:
        """User's own rights: roles, group membership, ownership, tenant."""

# application/triage_ticket.py  (inside the use case)
if "tickets:triage" not in actor.scopes:                       # 2a
    raise NotAuthorized("triage", cmd.ticket_id, reason="scope not granted")
if not self._permissions.has_right(actor, "ticket.triage", ticket.ref):  # 2b
    raise NotAuthorized("triage", cmd.ticket_id)
```

Behind `PermissionDirectory` there might be role tables in your database,
group lookups at the IdP, or a policy engine. Policy engines include
relationship-based access control (ReBAC) in the style of Google Zanzibar and
policy languages such as Rego or Cedar. The use case does not care which, so
the choice can change without touching business logic.

### On REST

Which OAuth login flow fits depends on the kind of client. The names in the
table are the standard OAuth terms, which your identity provider's
documentation also uses. The most common one, *authorization code with PKCE*,
works like this: the client sends the user to the IdP's login page and gets
back a one-time code, which it exchanges for a token.

| Client | Flow | User identity comes from |
| --- | --- | --- |
| Your own web front end | Authorization code with PKCE, run by a **backend-for-frontend** (BFF): a small server-side part of your web app that keeps the tokens and gives the browser only a secure session cookie | The BFF's session |
| Mobile or desktop app | Authorization code with PKCE in the system browser | Access token (`Authorization: Bearer …`) |
| Partner application acting for its users | Authorization code with PKCE and a consent screen for the user; or *token exchange* if the partner has already logged the user in through a trusted federation | Access token naming the user (`sub`) and the partner (`azp`) |
| Back-end job without a user | Client credentials, optionally with mTLS | No user: a **service actor** with its own, explicitly granted rights |
| Command-line tool or device without a keyboard | Device authorization: the user logs in on another device, such as a phone | Access token |

API keys identify *clients*, not users. If a partner uses an API key, it must
still tell you *which* user it acts for, in a way you can verify, such as
token exchange or signed assertions. A plain `X-User-Id` header is not
enough.

In FastAPI, the REST adapter wires the shared validator in as a dependency:

```python
# adapters/inbound/rest_auth.py
bearer = HTTPBearer(auto_error=False)

def authenticate(creds: HTTPAuthorizationCredentials | None = Depends(bearer)) -> Actor:
    if creds is None:
        raise HTTPException(401, headers={"WWW-Authenticate": 'Bearer realm="support"'})
    try:
        identity = validator.validate(creds.credentials)
    except jwt.PyJWTError:
        raise HTTPException(401, headers={
            "WWW-Authenticate": 'Bearer error="invalid_token"'})
    return to_actor(identity, channel="rest")
```

Answer each kind of failure in the same way every time, so that clients can
tell the cases apart:

| Situation | Response |
| --- | --- |
| No token, or an invalid one | `401` with `WWW-Authenticate` |
| Valid token, but the user did not grant a required scope | `403` with `WWW-Authenticate: Bearer error="insufficient_scope", scope="tickets:triage"`, so the client can ask the user to grant more |
| Valid token and scope, but the *user* lacks the right | `403` from the core's `NotAuthorized`, or `404` if you must not reveal that the resource exists |
| Sensitive operation that needs a stronger or more recent login | `401` with a *step-up* challenge, for example requiring MFA (`acr_values`) or a fresh login (`max_age`) |

### On MCP

For remote MCP servers, reached over Streamable HTTP, the
[MCP authorization specification](https://modelcontextprotocol.io/specification/latest/basic/authorization)
defines how OAuth works. Your MCP server plays the role of an OAuth
*resource server*: it accepts and checks tokens, but does not issue them. The
AI application, acting as MCP *client*, gets tokens from your authorization
server on the user's behalf. The flow has six steps:

1. The client calls the MCP endpoint without a token. The server answers
   `401`, with a `WWW-Authenticate` header that points to its **Protected
   Resource Metadata**: a small JSON document at
   `/.well-known/oauth-protected-resource`.
2. That document names the **authorization server** to use. The client looks
   up that server's endpoints in the metadata it publishes.
3. The client registers or identifies itself: it is registered in advance,
   uses a Client ID Metadata Document, or registers dynamically. Layer 1 uses
   this client identity.
4. **The user logs in at your IdP** in a browser and agrees to the requested
   scopes. The flow is authorization code with **PKCE**. The client adds a
   **`resource` parameter** naming your MCP server, so that the token is
   issued for your server and no other.
5. The client sends `Authorization: Bearer <token>` with every MCP HTTP
   request. The server checks it exactly as the REST adapter does, with the
   same `TokenValidator`, and builds the `Actor` with `channel="mcp"`.
6. If a tool needs a scope that the token lacks, the server answers with an
   `insufficient_scope` challenge naming the scopes it needs. The client can
   then ask the user to grant them.

The user logs in once per client, in the browser, at your IdP. The AI model
never sees passwords, MFA codes, or the token itself; the AI application
keeps them.

With the Python SDK, the MCP adapter plugs the shared validator into the
server's token-checking hook. The example shows the idea; check your SDK
version for the exact names:

```python
# adapters/inbound/mcp_auth.py
from mcp.server.auth.provider import AccessToken, TokenVerifier
from mcp.server.auth.settings import AuthSettings
from mcp.server.auth.middleware.auth_context import get_access_token


class UserAccessToken(AccessToken):
    subject: str
    tenant: str


class SharedTokenVerifier(TokenVerifier):
    def __init__(self, validator: TokenValidator) -> None:
        self._validator = validator

    async def verify_token(self, token: str) -> AccessToken | None:
        try:
            i = self._validator.validate(token)
        except Exception:
            return None                      # SDK answers 401 with the challenge
        return UserAccessToken(token=token, client_id=i.client_id,
                               scopes=sorted(i.scopes), expires_at=i.raw_claims["exp"],
                               subject=i.subject, tenant=i.tenant)


def current_actor() -> Actor:
    t = get_access_token()                   # set by the SDK's auth middleware
    return Actor(user_id=t.subject, tenant=t.tenant, scopes=frozenset(t.scopes),
                 client_id=t.client_id, channel="mcp")


mcp = FastMCP(
    "support-triage",
    token_verifier=SharedTokenVerifier(validator),
    auth=AuthSettings(issuer_url="https://login.example.com",
                      resource_server_url="https://support.example.com/mcp",
                      required_scopes=["support:use"]),
)
```

`current_actor` is the function that the MCP tools in Chapter 05 call. From
there on, every tool passes the same `Actor` into the same use cases as REST,
and the same `PermissionDirectory` decides.

A few points are specific to MCP.

**There are two kinds of denial.** The first is a problem with the token: it
is missing or invalid, it was issued for another audience, or it lacks a
scope. These are answered at the HTTP level with `401` or `403` and
`WWW-Authenticate`, before any MCP message is processed. The second is a
*user* who may not act on a specific ticket. That is an outcome of the use
case, returned as a tool result with `isError: true` (see the error table in
Chapter 05).

**Tokens are never passed on.** The MCP specification forbids forwarding the
client's token to other services. If a driven adapter must call another API
*as the user*, it exchanges the token for a new one issued for that API
(OAuth *token exchange*). Or it uses its own service credentials, together
with an explicit "on behalf of" field that the other service trusts.

**Users hold the rights, not agents.** An agent has no rights of its own. It
gets only what layer 1 and the granted scopes allow, for the user it acts
for. Agents that run without a user, such as scheduled jobs, act as a
*service actor*: an identity with its own small, explicit set of rights and
its own entry in the audit log.

**Connect to the company's identity provider.** In organizations, connect the
authorization server to the corporate IdP, so that MCP logins use the same
accounts, MFA, and offboarding as everything else. Newer MCP authorization
extensions aim to let the company's IdP decide which MCP clients may connect
for its users; check the specification and your IdP for current support.

**Local stdio servers work differently.** They sit outside the HTTP
authorization flow and run as the user who started them. If such a server
must call a remote API for that user, it gets a user token once, for example
with the device authorization flow. It stores the token in the operating
system's credential store, not in a plain configuration file, and renews it
like any other OAuth client.

### Summary: user identity on both doors

| Concern | REST | MCP (Streamable HTTP) |
| --- | --- | --- |
| User authenticates at | Your IdP (OIDC) via BFF, app, or partner | Your IdP, through the MCP authorization flow |
| Flow | Authorization code + PKCE; client credentials for service actors; device grant for CLIs | Authorization code + PKCE with `resource` indicator; discovery via Protected Resource Metadata |
| Credential on each call | Session cookie (BFF) or bearer token | Bearer token on every HTTP request |
| Validation | Shared `TokenValidator` | Shared `TokenValidator` behind the SDK's verifier hook |
| Delegated permissions | Scopes | Scopes, with `insufficient_scope` step-up |
| User's rights | Core, `PermissionDirectory` | Core, `PermissionDirectory`. Identical |
| Token denial | `401` / `403` with `WWW-Authenticate` | `401` / `403` with `WWW-Authenticate` at the HTTP layer |
| Rights denial | `403` / `404` from `NotAuthorized` | Tool result `isError: true` from `NotAuthorized` |
| Downstream calls as the user | Token exchange | Token exchange; never passed on |

### Testing layer 2

Five kinds of test cover layer 2:

1. **Token tests** run against both adapters and cover every way a token can
   be wrong: missing, expired, from the wrong issuer, for the wrong audience
   (a valid token for another API), with a bad signature, or without a
   required scope. Each must be rejected before any use case runs.
2. **Rights tests** run in the core with an in-memory `PermissionDirectory`.
   They keep the client and scopes fixed and vary the user's roles and
   tenant. This tests layer 2b without any protocol.
3. **Intersection tests** combine the layers: a powerful user in a narrow
   client, and a narrow user in a powerful client. Both the tool list and the
   calls must reflect what *both* allow.
4. **Revocation tests** remove a user's role and check that the very next
   call is denied, even though the token is still valid.
5. **Impersonation tests** check that tool arguments and request bodies
   naming another user change nothing.

## Standards referenced in this chapter

You do not need these to follow the chapter, but your identity provider's and
your SDK's documentation will refer to them.

| Standard | What it covers |
| --- | --- |
| OAuth 2.1 and OpenID Connect | Delegated access and user login |
| [MCP authorization specification](https://modelcontextprotocol.io/specification/latest/basic/authorization) | How MCP clients obtain and send tokens |
| RFC 7636 | PKCE for the authorization code flow |
| RFC 7662 | Token introspection |
| RFC 8414 | Authorization server metadata |
| RFC 8628 | Device authorization grant |
| RFC 8693 | Token exchange |
| RFC 8705 | Certificate-bound (mTLS) access tokens |
| RFC 8707 | Resource indicators (the `resource` parameter) |
| RFC 9449 | DPoP: tokens bound to a client's key |
| RFC 9470 | Step-up authentication challenge |
| RFC 9728 | Protected Resource Metadata |

## Checklist

- [ ] Every adapter produces the same `Actor`; identity never comes from tool
  arguments or request bodies.
- [ ] Clients are identified by verified credentials (token client, mTLS, API
  key), never by `clientInfo` or `User-Agent`; unknown clients get a minimal
  default profile.
- [ ] One catalog and one set of client profiles drive both the MCP tool lists
  and the REST exposure and OpenAPI documents.
- [ ] Hidden operations are rejected on call (unknown tool / `404`), not only
  omitted from lists; skills only reference operations in their profile.
- [ ] Users authenticate at an IdP via OAuth 2 / OIDC (authorization code +
  PKCE); both adapters share one token validator checking signature, issuer,
  audience, and expiry.
- [ ] MCP over HTTP implements the MCP authorization flow: Protected Resource
  Metadata, `resource`-bound tokens, `insufficient_scope` step-up, and no
  token passthrough.
- [ ] User rights are resolved in the core via a `PermissionDirectory` port,
  not read from token claims; effective access is the intersection of client
  profile, delegated scopes, user rights, and business rules.
