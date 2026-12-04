# 06 — Access control for REST and MCP

Chapter 05 connected a REST adapter and an MCP adapter to the same use cases.
This chapter covers who may use those doors. Access control in a hexagonal
application works in layers, and each layer has a fixed place.

It begins with **authentication**: is the credential genuine? That question
is answered in the driving adapters, through one identity module that both
share. **Layer 1** then identifies the *client application* — the copilot,
the partner's agent, the nightly job — and shapes which operations it can see
and call. **Layer 2** identifies the *user* that client acts for and
determines what that user may do in the application. On top of both layers,
the core enforces **business rules** such as limits, approvals, and blast
radius (Chapter 08).

Every layer applies identically to REST and MCP, because both adapters
produce the same `Actor` and call the same use cases.

## The shared Actor: one identity, different credentials

Authentication is protocol-specific; authorization is not. Each adapter
produces the same `Actor` value, and the core authorizes it the same way.
This section gives the overview. The layers below cover client
identification (layer 1) and user identification and rights (layer 2) in
detail.

| | REST | MCP over Streamable HTTP | MCP over stdio |
| --- | --- | --- | --- |
| Credential | OAuth 2 / OIDC bearer token, session cookie, or API key | OAuth 2.1 access token, per the MCP authorization specification | None on the wire; the process runs as the local user |
| Who validates it | REST adapter middleware | MCP adapter / HTTP middleware (the server acts as an OAuth resource server) | Launcher configuration |
| Produces | `Actor(user_id, tenant, scopes, channel="rest")` | `Actor(user_id, tenant, scopes, channel="mcp")` | `Actor(local_user, …, channel="mcp-stdio")` |

Four rules keep this arrangement safe. The first is never to take identity
from tool arguments or request bodies. A tool parameter called `user_id` is
an invitation for a model — or an injected prompt — to impersonate someone.
Identity comes only from the validated credential.

The second is to act on behalf of the end user, not the agent. The MCP token
should represent the human who authorized the client, so that the core
applies that person's permissions. The client's identity is still recorded,
separately, in the `Actor` for auditing.

The third is to use the same vocabulary of scopes in both channels, for
example `tickets:triage`, so that a single policy covers both. A channel may
grant a *narrower* set — agents often should not have every scope a human
has — but a scope never means something different on another channel.

The fourth is not to pass tokens through. If the core needs to call another
service, a driven adapter obtains its own credentials. Forwarding the
caller's MCP token to downstream APIs breaks audience restrictions and makes
the audit trail unreliable.

## Layer 1: per-client tool lists — identify the client, shape the door

A single MCP server is often used by very different clients. Examples include
an internal support copilot, a general-purpose desktop assistant used by
staff, a partner's agent, and an automated nightly job. They should not all
see the same tools. A partner's agent has no business seeing
`request_refund`. A small, fast model in a chat widget works better with
three tools than with thirty. Every extra tool in a list costs context and
gives the model another chance to pick the wrong one.

The same need exists on REST. Different consumers get different operations,
documentation, and limits. This section shows how to identify the client, how
to present a separate tool list per client in MCP, and how to achieve the
equivalent on REST, all from one catalog.

### Three identities, not one

Keep three questions apart. Each one has its own answer and its own source of
trust:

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

Rank identification methods by how far you can trust them:

| Method | Trust | Use for |
| --- | --- | --- |
| **OAuth access token** (Streamable HTTP). The token's client claim, such as `client_id` or `azp`, as issued by your authorization server. | Verified | Selecting the profile; authorization input |
| **Client registration.** Pre-registered clients; *Client ID Metadata Documents*, where the client ID is an HTTPS URL the client controls; or Dynamic Client Registration. These are the options in the MCP authorization specification. | Verified to the degree your registration policy verifies it | Deciding which profile a newly seen client may get |
| **mTLS client certificate** for server-to-server agents | Verified | Machine clients such as batch jobs |
| **Per-client endpoint or credential** for stdio servers, set in the launcher configuration (for example a client-specific API key in the environment) | As strong as the credential | Local and desktop installations |
| **Self-reported implementation info**, such as `clientInfo` name and version, or `User-Agent` | Untrusted: any client can claim any name | Telemetry, compatibility workarounds; **never** profile selection or authorization |

Map unknown or newly registered clients to a minimal default profile. Promote
a client to a richer profile only through an explicit decision, such as an
admin approving a registration or a contract with a partner. Never promote
one automatically because of what it claims to be.

### One catalog, many profiles

Describe every operation once, together with how it is bound to each
channel. Then define client profiles as configuration over that catalog. The
catalog and the profiles live in the adapter layer and the composition root,
not in the core. They decide which doors exist for whom, not what is allowed
behind them.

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

Filtering by scopes as well as the profile means a user with fewer
permissions sees fewer tools, even in a rich client. The model is not
tempted into calls that would fail anyway.

### Serving per-client tool lists in MCP

There are two implementation options. Both reuse the same `UseCases` and the
same catalog.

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
server API. The `tools/list` handler returns the visible operations for the
authenticated actor, and the `tools/call` handler re-checks visibility before
invoking. This option is more flexible, and the list can also reflect the
user's scopes. The example is illustrative; check your SDK for its current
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

Whichever option you choose, remember that **`tools/list` is not access
control**. A client can call a tool that was never listed to it, so
`tools/call` must enforce the same visibility, and the use case still
authorizes as always. Hiding tools is least privilege for the model's
context; enforcement is a separate layer, and it is mandatory. When a client
calls a hidden tool, answer exactly as you would for a tool that does not
exist, so that the list of tools it cannot see does not leak.

The profile governs more than tools. Apply it to skills, prompts, and
resources as well. A skill (Chapter 07) that names a tool the client cannot
see is broken for that client, so filter skills by profile and add a CI check
that every skill in a profile references only operations in that profile.

Profiles may vary the wording, but not the meaning. Per-client
*descriptions* are fine — a shorter text for a small model, for example — but
names stay stable, and `triage_ticket` must mean the same thing everywhere.
If visibility can change during a session, for example after step-up
authentication grants a new scope, declare `tools.listChanged` and send
`notifications/tools/list_changed`. Finally, make sure caches never mix
lists: a per-client list must not be served from a shared cache to another
client. Where the protocol revision supports cache hints on list results,
mark these results as private.

### Achieving the same on REST

REST has no `tools/list`, but each part of the pattern has a REST equivalent
driven by the same catalog and profiles.

**Identify the client.** Use the same verified methods: the OAuth client in
the access token (`client_id` or `azp`, including client-credentials tokens
for machine clients), mTLS certificates for business-to-business
integrations, or per-client API keys (stored hashed, rotatable, scoped). If an
API gateway already identifies consumers (as "consumers", "apps", or "usage
plans"), pass its verified client ID to the adapter in a header that only the
gateway can set. Treat `User-Agent` and custom self-identification headers as
untrusted telemetry, as on MCP.

**Enforce exposure.** A dependency on every route checks that the operation
is in the client's profile. Return `404` for operations the client is not
meant to know about, and `403` when the client may know about the operation
but this user may not perform it. The core authorizes as always.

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

**Present a per-client contract.** The OpenAPI document is REST's `tools/list`.
Serve each client a filtered document that contains only its operations,
using its descriptions:

```python
from fastapi.openapi.utils import get_openapi

@app.get("/openapi.json", include_in_schema=False)
def openapi_for_client(actor: Actor = Depends(authenticate)):
    names = {op.name for op in visible_operations(catalog, profiles, actor)}
    routes = [r for r in app.routes if getattr(r, "name", None) in names]
    return get_openapi(title="Support API", version=API_VERSION, routes=routes)
```

Disable the framework's default, unfiltered document in that case (in FastAPI,
`FastAPI(openapi_url=None)`). For partners, publish the same filtered
documents in a developer portal. API management products often call the
grouping an "API product". Define it from the profile configuration, not by
hand.

**Per-audience prefixes.** The REST equivalent of option A is separate route
prefixes per audience, such as `/partner/v1/...` and `/internal/v1/...`. Each
prefix is a router built from the catalog for that profile. This suits
contracts with very different stability promises.

**Dynamic affordances.** The REST equivalent of option B is to tell the
client, per request, what it can do next. This takes two common forms. A
capabilities endpoint, such as `GET /me/capabilities`, returns the names of
the visible operations; web UIs use it to decide which buttons to show.
Hypermedia links in responses, in HAL or JSON:API style, go further: they
include only the actions this client and user may take on this particular
resource.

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

Start with **snapshot tests per profile**: assert the exact `tools/list` and
the filtered OpenAPI operations for each profile, so that any change to a
profile or to the catalog shows up in review as a diff. Then prove that
**hidden means rejected**. For each profile, call every operation that is
*not* exposed, through both adapters, and assert an unknown-tool error on MCP
and a `404` on REST.

Two more tests close the gaps. A **spoofing** test sends a request with a
forged `clientInfo` or `User-Agent` and asserts that the profile does not
change. And a **parity** test runs the scenario tables from
[Testing both doors](05-rest-and-mcp-adapters.md#testing-both-doors) for each
profile, checking that the same client gets the same outcomes through both
adapters.

## Layer 2: identify the user, determine their rights

Layer 1 decided which *doors* a client application gets. Layer 2 decides who
is standing in the doorway: **which user the call is made for, and what that
user may do in the application.** A support copilot may expose
`triage_ticket` (layer 1), but only users with a support role in the right
tenant may triage, and only tickets they are allowed to see (layer 2).

### The access-control layers at a glance

| Layer | Question | Decided by | Location |
| --- | --- | --- | --- |
| 0. Authentication | Is the credential genuine, unexpired, and meant for us? | Token validation | Driving adapter (shared identity module) |
| 1. Client profile | Which operations does this *client* get? | Client profile (above) | Driving adapter |
| 2a. Delegation | Which permissions has the user granted *this client*? | OAuth scopes in the token | Driving adapter, carried in `Actor` |
| 2b. User rights | What may *this user* do in the application? | Roles, memberships, ownership | **Core**, behind a port |
| 3. Business rules | Is this action allowed *now*, for *this* resource? | Domain policy, limits (Chapter 08) | **Core** |

The effective permission for any call is the **intersection** of these
layers:

```text
allowed = in_client_profile(op)          # layer 1
      and op.required_scopes ⊆ token.scopes   # layer 2a: delegated to client
      and user_has_right(actor, op, resource) # layer 2b: user's own rights
      and policy_allows(actor, op, resource)  # layer 3
```

A rich client cannot give a user more rights than they have. A powerful user
cannot give a narrow client more than its profile and the scopes they
consented to.

### Principles that apply to both protocols

Use a standard protocol: **OAuth 2 and OpenID Connect**. An identity provider
(IdP) authenticates the user, with passwords, MFA, passkeys, or single
sign-on, and your application never handles user passwords at all; it only
validates tokens. Equivalent secure options, such as SAML federation behind an
OIDC broker, end in the same place: a validated token.

Be clear about what the token is for. **The token says *who* the user is and
*what they delegated*; the core decides *what is allowed*.** Put stable
identity into the token — subject, tenant, and granted scopes — but resolve
roles, group memberships, and resource-level rights in the core through a
port. Otherwise a role revoked an hour ago survives in a token that is still
valid.

**Validate every token fully.** Check the signature against the issuer's
published keys (JWKS), and check the issuer, the audience, the expiry, and
the not-before time. The audience check deserves emphasis: `aud` must name
*this* API or MCP server, and a token issued for another API must be rejected
even if everything else about it is valid. For opaque tokens, or when
immediate revocation matters, use token introspection (RFC 7662).

Limit what a stolen token is worth. **Short-lived access tokens**, with
refresh tokens held by the client, mean that revocation takes effect within
minutes. For high-value APIs, consider **sender-constrained tokens**:
mTLS-bound tokens (RFC 8705) or DPoP (RFC 9449) make a stolen token useless to
the thief.

And as in the rest of this chapter, **never accept user identity from
request bodies or tool arguments**. Only the validated token or session
determines who the user is.

### One identity module, two adapters

Token validation and `Actor` construction are shared by both driving
adapters. They live in one inbound identity module, not in the core and not
duplicated per protocol:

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

The core then resolves the user's rights through a driven port. It does not
read roles from the token. Written out in the use case, the `may_triage`
check from Chapter 04 becomes two checks:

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

Behind `PermissionDirectory` can sit role tables in your database, IdP
group lookups, or a policy engine. Examples include relationship-based
access control (ReBAC) in the style of Google Zanzibar, or a policy language
such as Rego or Cedar. The use case does not care which, so the choice can
change without touching business logic.

### On REST

The right OAuth flow depends on what kind of client calls the API:

| Client | Flow | User identity comes from |
| --- | --- | --- |
| Your own web front end | OIDC authorization code + PKCE through a **backend-for-frontend** (BFF). The BFF keeps tokens server-side and gives the browser an `HttpOnly`, `Secure`, `SameSite` session cookie | The BFF's session, translated into a token or `Actor` for the API |
| Mobile or desktop app | Authorization code + PKCE in the system browser | Access token (`Authorization: Bearer …`) |
| Partner application acting for its users | Authorization code + PKCE with a user consent screen, or token exchange (RFC 8693) if the partner already authenticated the user through federation | Access token whose `sub` is the user and whose `azp` is the partner |
| Back-end job without a user | Client credentials grant, optionally with mTLS | No user: a **service actor** with its own explicitly granted rights |
| CLI or device with limited input | Device authorization grant (RFC 8628) | Access token |

API keys identify *clients*, not users. If a partner uses an API key, it must
still convey *which* user it acts for through a mechanism you can verify,
such as token exchange or signed assertions, never through a plain
`X-User-Id` header.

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

Map the outcomes consistently, so that clients can tell the cases apart:

| Situation | Response |
| --- | --- |
| No token, or an invalid one | `401` with `WWW-Authenticate` |
| Valid token, but a required scope was not delegated | `403` with `WWW-Authenticate: Bearer error="insufficient_scope", scope="tickets:triage"`, so the client can ask the user to grant more |
| Valid token and scope, but the *user* lacks the right | `403` from the core's `NotAuthorized`, or `404` if the resource's existence must not be revealed |
| Sensitive operation that needs fresh or stronger authentication | `401` with a step-up challenge (RFC 9470), for example requiring MFA (`acr_values`) or a recent login (`max_age`) |

### On MCP

For remote MCP servers over Streamable HTTP, the
[MCP authorization specification](https://modelcontextprotocol.io/specification/latest/basic/authorization)
standardizes OAuth. The MCP server is an **OAuth resource server**, and
the MCP client (the AI host) obtains tokens from your authorization server on
the user's behalf:

1. The client calls the MCP endpoint without a token. The server answers
   `401` with a `WWW-Authenticate` header pointing to its **Protected Resource
   Metadata** document (RFC 9728, at `/.well-known/oauth-protected-resource`).
2. That document names the **authorization server(s)**. The client discovers
   their endpoints through authorization server metadata (RFC 8414) or OpenID
   Connect discovery.
3. The client registers or identifies itself (pre-registration, Client ID
   Metadata Documents, or Dynamic Client Registration). Layer 1 uses this
   client identity.
4. The **user logs in at your IdP** in a browser and consents to the
   requested scopes. The flow is authorization code with **PKCE**, and the
   client includes the **`resource` parameter** (RFC 8707) naming your MCP
   server, so the token's audience is bound to it.
5. The client sends `Authorization: Bearer <token>` on every MCP HTTP
   request. The server validates it exactly as the REST adapter does, using
   the same `TokenValidator`, and builds the `Actor` with `channel="mcp"`.
6. If a tool needs a scope the token lacks, the server can answer with an
   `insufficient_scope` challenge naming the needed scopes. The client can
   then request a step-up from the user.

The user logs in once per client, in the browser, at your IdP. The AI model
never sees passwords, MFA codes, or the token itself. The host keeps them.

With the Python SDK, the MCP adapter plugs the shared validator into the
server's token-verification hook. The example is illustrative, so check your
SDK version for the exact names:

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

`current_actor` is the function the MCP tool adapters in Chapter 05 call. From
there on, every tool passes the same `Actor` into the same use cases as REST,
and the same `PermissionDirectory` decides.

A few points are specific to MCP. First, there are **two different kinds of
denial**. Token problems — a missing or invalid token, the wrong audience, an
insufficient scope — are answered at the HTTP layer with `401` or `403` and
`WWW-Authenticate`, before any MCP message is processed. A *user* who lacks
the right to act on a specific ticket is a different matter: that is a domain
outcome, returned as a tool result with `isError: true` (see the error table
in Chapter 05).

Second, the MCP specification forbids **token passthrough**. If a driven
adapter must call a downstream API *as the user*, it uses OAuth token
exchange (RFC 8693) to obtain a new token with the correct audience, or it
uses its own service credentials together with an explicit on-behalf-of field
that the downstream service trusts.

Third, **users hold the rights, not agents**. An agent has no rights of its
own beyond what layer 1 and the delegated scopes allow for the user it acts
for. Agents that run without a user, such as scheduled jobs, act as a
service actor with an explicit, minimal set of rights and its own audit
identity.

In organizations, connect the authorization server to the corporate IdP, so
that MCP logins use the same accounts, MFA, and offboarding as everything
else. Newer MCP authorization extensions aim to let the enterprise IdP decide
which MCP clients may connect on behalf of its users; check the specification
and your IdP for current support.

Finally, local stdio servers sit outside the HTTP authorization flow
altogether. The server runs as the local operating-system user. If it must
act against a remote API for that user, it obtains a user token once — for
example with the device authorization grant — stores it in the operating
system's credential store rather than in a plain configuration file, and
refreshes it like any other OAuth client.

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
| Downstream calls as the user | Token exchange (RFC 8693) | Token exchange; never passthrough |

### Testing layer 2

**Token tests** run against both adapters and cover every way a token can be
wrong: missing, expired, from the wrong issuer, for the wrong audience (a
valid token for another API), with a bad signature, or with an insufficient
scope. All of them must be rejected at the transport layer. **Rights tests**
run in the core with an in-memory `PermissionDirectory`. They keep the client
and scopes fixed and vary the users' roles and tenants, which proves layer 2b
independently of any protocol.

**Intersection tests** combine the layers: a powerful user in a narrow
client, and a narrow user in a powerful client. Both the tool list and the
calls must reflect the intersection. A **revocation** test removes a user's
role and asserts that the very next call is denied, even though the token is
still valid. And **impersonation** tests confirm that tool arguments and
request bodies carrying another user's ID change nothing.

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
