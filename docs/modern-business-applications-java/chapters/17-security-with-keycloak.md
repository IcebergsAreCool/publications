# 17 — Security with Keycloak

!!! abstract "In short"
    - Each permission of the helpdesk is a small client role in Keycloak,
      such as `ticket:resolve`. Job roles such as *support agent* are
      composite roles that bundle permissions. All of it is kept as code in
      Terraform.
    - Quarkus OIDC handles all three kinds of clients in one configuration:
      the React app logs in through the backend and receives a session
      cookie; partner systems and AI agents send access tokens.
    - `@RolesAllowed` checks the permission on every REST endpoint and every
      MCP tool. Endpoints without an annotation are refused.
    - The adapter turns the token into an `Actor`, and the core checks the
      rules that depend on the ticket.

## The problem: one set of permissions, three kinds of clients

The helpdesk has the users and roles of [Chapter 07](07-security-and-identity.md):
customer contacts, support agents, team leads, administrators, auditors,
partner systems, and AI agents that act for any of them. A support agent
who resolves a ticket in the web app, through the MCP server, or through a
partner integration must meet the same rules in each case.

The three kinds of clients log in differently. The React app runs in a
browser and should never hold a token. A partner's system logs in as itself,
without a user. An AI agent acts for a user who has agreed to it. Yet the
application wants to ask one simple question everywhere: may this caller
resolve tickets?

## What this chapter builds

| Path | What it holds |
| --- | --- |
| `deploy/terraform/keycloak/` | The helpdesk's client, permissions, roles, groups, mappers, and the clients of partners and AI assistants |
| `backend/app/src/main/resources/application.properties` | The OIDC configuration |
| `backend/shared-kernel/.../kernel/` | `Permission` and the constants in `Permissions` |
| `backend/platform/.../platform/security/` | `TokenActors`, the login and logout endpoints, and the request filter against cross-site requests |
| `backend/*/adapters/.../adapters/rest/*Actors.java` | Each module's way of adding the user's teams to the actor |
| `backend/app/src/test/resources/helpdesk-realm.json` | The realm for Keycloak in development and tests |

## Permissions as roles

[Chapter 07](07-security-and-identity.md) asks for two levels: permissions
for single kinds of action, and roles that bundle them for a kind of work.
Keycloak offers several ways to model this. The helpdesk uses the simplest
one that serves REST and MCP alike: **both levels are client roles** of the
`helpdesk` client.

Each permission is a small client role with a name of the form
`subject:action`. Each job role is a **composite role** that contains its
permissions. When Keycloak issues a token, it writes the user's effective
roles into it, with every composite role already expanded. A support agent's
token therefore contains `support-agent`, and also `ticket:read`,
`ticket:comment`, `ticket:resolve`, and `suggestion:review`. The application
checks only the permissions, never the job roles, as Chapter 07 recommends.

| Permission | Allows |
| --- | --- |
| `ticket:create` | Opening tickets |
| `ticket:read` | Reading tickets and their public comments |
| `ticket:comment` | Commenting on tickets |
| `ticket:resolve` | Resolving tickets |
| `ticket:reopen` | Reopening resolved tickets |
| `ticket:reassign` | Moving tickets to another team or agent |
| `ticket:prioritize` | Changing the priority of tickets |
| `suggestion:review` | Accepting or changing AI suggestions |
| `contract:maintain` | Maintaining customers, contacts, and contracts |
| `team:maintain` | Maintaining teams and skills |
| `audit:read` | Reading audit trails |

Keycloak also offers **Authorization Services**, a richer model of
resources, scopes, and policies, with a *policy enforcer* in Quarkus that
checks requests by their URL path. It is a good fit for applications whose
permissions follow their URLs. The helpdesk's permissions do not: all MCP
tools share one path, `/mcp`, and the tool being called is only known
inside the request. Permission roles work in the same way for an endpoint
and for a tool, they arrive in the token, and checking them needs no call
to Keycloak.

## Keycloak as code

The identity and access management team runs Keycloak. The helpdesk
supplies its part as Terraform files in `deploy/terraform/keycloak/`, which
the team's pipeline applies after review
([Chapter 09](09-running-in-the-cloud.md)).

### The client and its roles

The `helpdesk` client is the backend's own client. It is *confidential*,
which means it has a secret, and it uses the authorization code flow for
the web app's login:

```hcl
resource "keycloak_openid_client" "helpdesk" {
  realm_id                        = var.realm_id
  client_id                       = "helpdesk"
  name                            = "Helpdesk"
  access_type                     = "CONFIDENTIAL"
  standard_flow_enabled           = true
  direct_access_grants_enabled    = false
  valid_redirect_uris             = ["https://${var.host}/*"]
  valid_post_logout_redirect_uris = ["https://${var.host}/"]
}
```

The permissions and job roles are listed once, as data, and created with
`for_each`:

```hcl
locals {
  permissions = {
    "ticket:create"     = "Open tickets"
    "ticket:read"       = "Read tickets"
    "ticket:comment"    = "Comment on tickets"
    "ticket:resolve"    = "Resolve tickets"
    "ticket:reopen"     = "Reopen resolved tickets"
    "ticket:reassign"   = "Move tickets to another team or agent"
    "ticket:prioritize" = "Change the priority of tickets"
    "suggestion:review" = "Accept or change AI suggestions"
    "contract:maintain" = "Maintain customers, contacts, and contracts"
    "team:maintain"     = "Maintain teams and skills"
    "audit:read"        = "Read audit trails"
  }

  job_roles = {
    "customer-contact"       = ["ticket:create", "ticket:read", "ticket:comment", "ticket:reopen"]
    "support-agent"          = ["ticket:read", "ticket:comment", "ticket:resolve", "suggestion:review"]
    "contract-administrator" = ["contract:maintain"]
    "team-administrator"     = ["team:maintain"]
    "auditor"                = ["ticket:read", "audit:read"]
    "partner-system"         = ["ticket:create", "ticket:read"]
  }
}

resource "keycloak_role" "permission" {
  for_each    = local.permissions
  realm_id    = var.realm_id
  client_id   = keycloak_openid_client.helpdesk.id
  name        = each.key
  description = each.value
}

resource "keycloak_role" "job" {
  for_each        = local.job_roles
  realm_id        = var.realm_id
  client_id       = keycloak_openid_client.helpdesk.id
  name            = each.key
  composite_roles = [for permission in each.value : keycloak_role.permission[permission].id]
}

resource "keycloak_role" "team_lead" {
  realm_id  = var.realm_id
  client_id = keycloak_openid_client.helpdesk.id
  name      = "team-lead"
  composite_roles = [
    keycloak_role.job["support-agent"].id,
    keycloak_role.permission["ticket:reassign"].id,
    keycloak_role.permission["ticket:prioritize"].id,
  ]
}
```

*Team lead* is defined on its own, because it contains another job role,
*support agent*. A permission added to support agents later reaches team
leads automatically.

The groups that receive these roles, such as *second-level support*, are
described in the same folder, with their role mappings. Which person
belongs to which group is not code: it comes from the company's directory,
or is maintained by the people responsible for access.

### What the token must contain

The application needs two pieces of information in every token besides the
roles: the customer organization of a contact, and the proof that the
token is meant for the helpdesk. Both are added by mappers in a client
scope, `helpdesk-api`, which every client that calls the helpdesk uses:

```hcl
resource "keycloak_openid_client_scope" "helpdesk_api" {
  realm_id = var.realm_id
  name     = "helpdesk-api"
}

resource "keycloak_openid_user_attribute_protocol_mapper" "organization" {
  realm_id        = var.realm_id
  client_scope_id = keycloak_openid_client_scope.helpdesk_api.id
  name            = "organization"
  user_attribute  = "organization"
  claim_name      = "organization"
}

resource "keycloak_openid_audience_protocol_mapper" "audience" {
  realm_id                 = var.realm_id
  client_scope_id          = keycloak_openid_client_scope.helpdesk_api.id
  name                     = "helpdesk-audience"
  included_client_audience = keycloak_openid_client.helpdesk.client_id
}
```

The organization is a user attribute that the Customers module's
administrators maintain for each contact. Staff of the helpdesk have none,
which is exactly what the core's `Visibility` expects
([Chapter 13](13-use-cases-and-ports.md)).

### Partner systems

Each partner gets its own client, which logs in with its client ID and
secret, without a user. Its service account receives the role
*partner-system*, and a fixed claim names the one customer organization it
works for:

```hcl
resource "keycloak_openid_client" "partner" {
  for_each                 = var.partners   # partner ID => customer ID
  realm_id                 = var.realm_id
  client_id                = "partner-${each.key}"
  access_type              = "CONFIDENTIAL"
  service_accounts_enabled = true
  standard_flow_enabled    = false
}

resource "keycloak_openid_client_service_account_role" "partner" {
  for_each                = var.partners
  realm_id                = var.realm_id
  service_account_user_id = keycloak_openid_client.partner[each.key].service_account_user_id
  client_id               = keycloak_openid_client.helpdesk.id
  role                    = keycloak_role.job["partner-system"].name
}

resource "keycloak_openid_hardcoded_claim_protocol_mapper" "partner_organization" {
  for_each    = var.partners
  realm_id    = var.realm_id
  client_id   = keycloak_openid_client.partner[each.key].id
  name        = "organization"
  claim_name  = "organization"
  claim_value = each.value
}
```

A partner can therefore never open a ticket for another organization: the
organization comes from Keycloak, not from the partner's request. The
client secret is generated by Keycloak and handed to the partner through
the company's process for secrets, never by email.

### AI assistants

AI assistants that the company allows to act for its users are registered
as clients too. They are *public* clients, because an assistant on a
user's computer cannot keep a secret, so they must use PKCE. The user must
consent before the assistant may act for them. And the client's role scope
is limited:

```hcl
resource "keycloak_openid_client" "assistant" {
  realm_id                   = var.realm_id
  client_id                  = "assistant-desktop"
  access_type                = "PUBLIC"
  standard_flow_enabled      = true
  pkce_code_challenge_method = "S256"
  consent_required           = true
  full_scope_allowed         = false
  valid_redirect_uris        = ["http://127.0.0.1/*"]
}

resource "keycloak_generic_role_mapper" "assistant" {
  for_each  = toset(["ticket:read", "ticket:create", "ticket:comment"])
  realm_id  = var.realm_id
  client_id = keycloak_openid_client.assistant.id
  role_id   = keycloak_role.permission[each.key].id
}
```

With `full_scope_allowed` switched off, a token issued to the assistant
contains only those of the user's roles that the client's scope also
allows. A team lead who uses the assistant can read, open, and comment on
tickets through it, but not reassign them, even though the same person may
reassign tickets in the web app. This is how [Chapter 07](07-security-and-identity.md)'s
rule is implemented: an agent never has more rights than its user, and may
have fewer.

## The Quarkus configuration

One OIDC configuration in the application serves all three kinds of
clients:

```properties
quarkus.oidc.auth-server-url=${KEYCLOAK_URL}/realms/company
quarkus.oidc.client-id=helpdesk
quarkus.oidc.credentials.secret=${HELPDESK_OIDC_SECRET}
quarkus.oidc.application-type=hybrid
quarkus.oidc.token.audience=helpdesk
quarkus.oidc.token.principal-claim=sub
quarkus.oidc.roles.source=accesstoken
quarkus.oidc.roles.role-claim-path=resource_access/helpdesk/roles

quarkus.oidc.authentication.java-script-auto-redirect=false
quarkus.oidc.authentication.cookie-same-site=strict
quarkus.oidc.logout.path=/logout
quarkus.oidc.logout.post-logout-path=/

quarkus.oidc.resource-metadata.enabled=true
quarkus.http.auth.permission.mcp.paths=/mcp/*
quarkus.http.auth.permission.mcp.policy=authenticated

quarkus.security.jaxrs.deny-unannotated-endpoints=true
```

The application type `hybrid` is the key. A request with an
`Authorization: Bearer` header is treated as a call from a service, and its
access token is verified. A request without one is treated as coming from
a browser: if it carries a valid session cookie, the user is logged in;
otherwise the login starts. Partner systems and AI agents therefore use
tokens, and the web app uses its cookie, in the same application.

`token.audience` rejects tokens that were issued for another application,
even if Keycloak signed them. `principal-claim` makes the user's stable ID
in Keycloak, the `sub` claim, the name of the logged-in user, rather than a
user name that can change. `roles.source` and `roles.role-claim-path`
tell Quarkus to read the roles from the helpdesk's client roles in the
access token, in every case.

The last line is a safety net. A REST method without a security annotation
is refused, so a developer who forgets `@RolesAllowed` on a new endpoint
gets a failing test, not an open endpoint.

## Login through the backend

The React app never sees a token ([Chapter 07](07-security-and-identity.md)).
The login works like this:

1. **The app sends the user to `/login`.** This is a small endpoint in the
   platform module that requires authentication. Because the browser has no
   session yet, Quarkus redirects it to Keycloak.
2. **The user logs in at Keycloak,** with the company's password and
   multi-factor policy, and Keycloak redirects the browser back with a
   one-time code.
3. **The backend exchanges the code for tokens,** directly with Keycloak,
   using the client secret, and sets the session cookie.
4. **The `/login` endpoint redirects to the page the user wanted,** taken
   from a parameter that must be a path within the application, so that
   the endpoint cannot be abused to redirect elsewhere.

From then on, every request of the app carries the cookie. The cookie is
`HttpOnly`, so scripts cannot read it, `Secure`, and `SameSite=Strict`.
Quarkus keeps the tokens in it, encrypted with a key that only the backend
knows, and refreshes them when they expire. To the browser, the cookie is
an opaque value; no script, and no browser extension, can extract a token
from it. Where the company's rules require that tokens never leave the
server at all, Quarkus offers token state managers that keep them in a
database or in Redis, and the cookie then carries only a session ID.

When the session has expired, a request from the app must not be answered
with a redirect to Keycloak, which a script cannot follow. The app
therefore marks its requests with the header `X-Requested-With:
JavaScript`, and with `java-script-auto-redirect=false`, Quarkus answers
such requests with status 499 instead. The app reacts by sending the user
to `/login` again ([Chapter 18](18-react-frontend.md)).

The same header protects against cross-site request forgery. A form on a
foreign web page can make the browser send a request with the helpdesk's
cookie, but it cannot add a custom header. A request filter in the
platform module rejects every state-changing request to `/api` that
arrives with a session cookie but without the header. The `SameSite`
attribute of the cookie is a second, independent protection.

Logging out is a request to `/logout`. Quarkus deletes the cookie, ends the
session at Keycloak, and sends the browser back to the start page.

## Checking permissions

The permissions are defined once, as constants in the shared kernel, so
that annotations can use them:

```java
public final class Permissions {
    public static final String CREATE_TICKETS = "ticket:create";
    public static final String READ_TICKETS = "ticket:read";
    public static final String RESOLVE_TICKETS = "ticket:resolve";
    // one constant for each permission

    private Permissions() {}
}
```

An enumeration, `Permission`, wraps the same names for the core, which
works with values rather than strings. Every REST method and every MCP
tool names the permission it needs, as
[Chapter 15](15-rest-and-mcp.md) showed:

```java
@POST
@Path("/{number}/resolve")
@RolesAllowed(Permissions.RESOLVE_TICKETS)
public Response resolve(...) { ... }
```

Quarkus checks the annotation before the method runs. For REST, a missing
permission is answered with 403. For an MCP tool, the client receives an
MCP error with the code -32005 instead of an HTTP status, as the protocol
requires. In both cases, the use case is never called.

## From token to actor

The core does not know tokens; it receives an `Actor`
([Chapter 07](07-security-and-identity.md)). The platform module builds the
parts that every module needs from the token:

```java
@RequestScoped
public class TokenActors {

    private final SecurityIdentity identity;

    TokenActors(SecurityIdentity identity) {
        this.identity = identity;
    }

    public UserId user() {
        return new UserId(identity.getPrincipal().getName());
    }

    public Actor current(Channel channel, Set<TeamId> teams) {
        var token = (JsonWebToken) identity.getPrincipal();
        return new Actor(
                user(),
                claim(token, "organization").map(CustomerId::new),
                Permission.fromRoles(identity.getRoles()),
                teams,
                channel,
                claim(token, "azp").filter(client -> !client.equals("helpdesk")).map(ClientId::new));
    }

    private static Optional<String> claim(JsonWebToken token, String name) {
        return Optional.ofNullable(token.<String>getClaim(name));
    }
}
```

`azp`, the *authorized party*, names the client that requested the token.
For the web app, that is the helpdesk itself; for a partner system or an AI
assistant, it is their client, which becomes the actor's `actingClient`. The
audit trail can therefore say "commented by agent-0815 through
assistant-desktop".

The user's teams are not in the token. They are business data of the Teams
module, and they change more often than roles do. Each module that needs
them keeps a copy, updated from `TeamMembershipChanged` events
([Chapter 16](16-events-with-kafka.md)), and adds them to the actor:

```java
@RequestScoped
public class TicketActors {

    private final TokenActors tokens;
    private final TeamMemberships memberships;

    TicketActors(TokenActors tokens, TeamMemberships memberships) {
        this.tokens = tokens;
        this.memberships = memberships;
    }

    public Actor current(Channel channel) {
        return tokens.current(channel, memberships.teamsOf(tokens.user()));
    }
}
```

From here on, the core decides with plain Java, as
[Chapter 13](13-use-cases-and-ports.md) showed with `TicketAccess`.

## AI agents and OAuth

The MCP specification describes how an AI agent obtains a token for a
user, based on OAuth. The helpdesk takes part in three ways.

When an agent calls `/mcp` without a token, the HTTP permission above
answers 401, with a `WWW-Authenticate` header that points to the helpdesk's
**protected resource metadata**. Quarkus publishes this small document
because `resource-metadata.enabled` is set. It names Keycloak as the
server where tokens for the helpdesk are issued.

The agent then sends the user to Keycloak. The user logs in, sees which
assistant asks for access, and agrees. Keycloak issues a token for the
assistant's client, with the helpdesk as its audience and the roles that
the client's scope allows.

From then on, the agent sends the token with every MCP request, and the
helpdesk treats it like any other access token. The tools check the same
permissions as the REST endpoints, the use cases apply the same rules, and
the actor records the assistant as the acting client.

## Development and tests

In development and tests, Dev Services start Keycloak in a container and
import a realm from `helpdesk-realm.json`, configured with
`quarkus.keycloak.devservices.realm-path`. The file contains the
`helpdesk` client with the same permissions and roles as the Terraform
files, and a handful of test users: a contact of the customer *acme*, a
contact of *globex*, an agent of the network team, a team lead, and an
auditor. A test in the build reads both the realm file and the Terraform
files, and fails if their roles differ, so that development never runs with
permissions that production does not have.

Most tests do not need Keycloak at all. `@TestSecurity` sets the user and
the roles for a test, and `@OidcSecurity` adds claims such as the
organization. [Chapter 20](20-testing.md) uses both for the tests that try
to read another organization's tickets.

## The theory behind this chapter

Authentication with OpenID Connect, the backend for frontend, role-based
access control, composite roles, the split between Keycloak and the core,
AI agents acting for a user, and multi-tenancy all come from
[Chapter 07](07-security-and-identity.md). Keeping the application's part
of Keycloak as code comes from [Chapter 09](09-running-in-the-cloud.md).
