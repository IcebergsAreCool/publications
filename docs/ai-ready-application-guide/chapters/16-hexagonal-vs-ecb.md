# 16 — Hexagonal versus Entity-Control-Boundary

!!! abstract "In short"
    - ECB and the hexagon agree on the essentials: software should be
      organized around use cases, and talking to the outside world should be
      kept apart from the logic.
    - ECB names roles but does not fix which way dependencies point. It uses
      one label for both incoming and outgoing connections, and it has no
      clear place for the model.
    - The hexagon fixes all three, and a build can check its structure
      automatically.
    - ECB remains a useful thinking tool in analysis. Its results map
      directly onto the hexagon, and you can migrate one use case at a time.

Teams that learned object-oriented analysis through use cases often ask a fair
question: *Entity-Control-Boundary (ECB) already organizes software around use
cases. Why switch to hexagonal architecture?* This chapter compares the two
directly. It gives ECB credit for what it gets right, and explains why the
hexagon is the better choice for AI-ready applications with several ways in.

## Entity-Control-Boundary in brief

Ivar Jacobson introduced ECB in *Object-Oriented Software Engineering* (1992)
as part of use-case-driven development. It sorts the objects that carry out a
use case into three kinds:

- **Boundary** objects sit between the system and its *actors*: user
  interfaces, API endpoints, and interfaces to external systems.
- **Control** objects hold the logic of a use case: the order of its steps,
  their coordination, and the rules that do not belong to any single entity.
- **Entity** objects hold long-lived information and the behavior closely
  tied to it.

*Robustness analysis*, made popular by the ICONIX process, adds rules for who
may talk to whom. Actors talk only to boundaries. Boundaries talk to
controls. Controls talk to entities, to other controls, and to boundaries.
Entities do not talk to actors or boundaries. In the Java enterprise world
the same idea came back as **Boundary-Control-Entity (BCE)**: business
components packaged by feature, each with `boundary`, `control`, and `entity`
sub-packages.

```mermaid
flowchart LR
    U((User)) --- B1[Boundary:<br/>TicketResource]
    A((AI agent)) --- B2[Boundary:<br/>MCP tools]
    B1 --> C[Control:<br/>TriageController]
    B2 --> C
    C --> E[Entity:<br/>Ticket]
    C --> B3[Boundary:<br/>ModelProviderClient]
    B3 --- P((Model<br/>provider))
```

## What the two have in common

The two are related, not opposed. Both put **use cases** at the center of the
design. Both separate the system's interaction with the outside world from
its logic. Hexagonal architecture was developed in the same use-case
tradition: Alistair Cockburn, who described it, is also one of the best-known
authors on writing use cases.

The vocabulary maps closely:

| ECB | Hexagonal | Note |
| --- | --- | --- |
| Boundary toward a user or calling system | Driving adapter (REST, MCP, CLI) | Hexagonal adds an explicit input port in front of the logic |
| Boundary toward an external system | Driven adapter (database, model provider, search index) | Hexagonal adds an output port *owned by the core* |
| Control | Use case (application service) | Essentially the same role |
| Entity | Domain model (entities, value objects, policies) | Hexagonal requires it to be persistence-ignorant |
| — | Ports | No ECB counterpart |
| — | Composition root | No ECB counterpart |

The last two rows mark where the approaches part ways.

## Why hexagonal is superior

### 1. ECB names responsibilities; the hexagon fixes dependency direction

ECB says *what kind* of object something is. It says nothing about which way
source code dependencies point. A control object that calls a boundary object
usually depends on that object's concrete class, such as the HTTP client of a
model provider. Nothing in ECB forbids that, and robustness diagrams even
draw the arrow from control to boundary.

The hexagon's defining rule turns that dependency around at every edge. The
core declares a port, and the adapter depends on the core in order to
implement it. This is what makes models replaceable, tests cheap, and SDK
upgrades local (Chapter 04). You can add this rule to ECB as a discipline, but
then you have reinvented ports.

### 2. One "boundary" for two very different directions

ECB uses the single stereotype *boundary* for both a REST endpoint that a
user calls and a client that calls a model provider. For an AI-ready
application these two are opposites. A **driving** boundary receives
requests; it must authenticate the caller and translate the request into a
command (Chapter 05). A **driven** boundary returns data that the
application asked for, and when it is a model, that data is *untrusted
output* that must be validated before use (Chapters 04 and 12).

The hexagon's split into driving and driven sides makes the trust direction
visible in the structure. ECB hides the difference behind one label, so
security reviews have to rediscover it object by object.

### 3. Where does the model go?

Ask three ECB teams where the language model belongs and you may get three
answers. Some say it is an external system, so a boundary. Some say it makes
decisions, so a control. Some say it produces a triage, so it goes next to the
entity. In practice the most common outcome is the worst one: model calls,
prompt text, and output parsing end up *inside the control object*, mixed
with business rules and authorization.

The hexagon has one answer: the model is a **driven adapter behind a port
the core defines**. Its output enters the core as typed data and is validated
by policy. There is nothing to interpret.

### 4. Entities that know about the database

ECB entities are traditionally persistent objects. In BCE they are typically
ORM-annotated classes, and control objects often use the persistence API
directly. That couples the domain to a storage technology and makes
in-memory testing awkward.

The hexagon requires the domain model to be persistence-ignorant and puts
storage behind repository ports. The same use case runs against SQL in
production, an in-memory fake in tests, and a recorded fixture in
evaluations (Chapter 11).

### 5. New entry points multiply, rather than plug in

Add an MCP server to an ECB application, and one of three things typically
happens:

- A new set of boundary objects appears that copies the parameter handling,
  the error mapping, and sometimes the checks of the existing REST boundary.
- The REST boundary has already become the place where transactions and
  security are handled, a common BCE pattern. So the MCP boundary must go
  *through* it, either by calling the REST API or by reusing a class full of
  HTTP details.
- Logic is added to the boundary "just for MCP", and the two channels begin
  to drift apart.

In the hexagon, the input port exists independently of any protocol. REST and
MCP are peers that each translate into the same command (Chapter 05).
Per-client tool lists and filtered OpenAPI documents come from one catalog,
and user rights are resolved once in the core (Chapter 06). Workflow skills
sit in the MCP adapter and cannot add authority (Chapter 07). ECB offers no
structural place for any of these.

### 6. No composition root, no configuration seam

ECB does not say where objects are created and wired together. In practice
that is often the framework's dependency injection container, configured
through annotations scattered across controls and boundaries. Switching a
model provider, adding a fallback model, or running a rule-based baseline
then means finding every injection point.

The hexagon has one composition root that selects every adapter (Chapter 04).
Model migration, evaluation baselines, and per-environment configuration
are changes in one place.

### 7. Analysis notation versus enforceable architecture

ECB began as an **analysis** technique: robustness diagrams help you find
missing objects and check that use-case text is complete. It was never meant
to define module boundaries that a build can check. The hexagon defines a
structure that a machine can enforce. Core modules must not import framework,
protocol, database, or model SDK packages, and a rule in CI that checks
imports fails the build when they do. An architecture that is checked on
every commit stays intact under deadline pressure. One that relies on labels
in a diagram does not.

## Side by side: the triage use case

A typical ECB/BCE realization:

```python
# boundary/ticket_resource.py — HTTP, transactions, and security in one place
@router.post("/tickets/{ticket_id}/triage")
@transactional
@roles_allowed("support")
def triage(ticket_id: str, user=Depends(current_user)):
    return TriageController().triage(ticket_id, user)

# control/triage_controller.py
class TriageController:
    def triage(self, ticket_id, user):
        ticket = session.get(TicketEntity, ticket_id)          # ORM in control
        prompt = f"Classify this ticket:\n{ticket.body}"       # prompt in control
        raw = provider_sdk.generate(model="…", prompt=prompt)  # SDK in control
        data = json.loads(raw)                                 # parsing in control
        ticket.category = data["category"]                     # unvalidated
        return ticket
```

The same use case in hexagonal form is the `TriageTicket` use case from
Chapter 04. It has no framework imports, the model sits behind
`TriageModel`, `TicketRepository` handles storage, the policy validates the
proposal, and authorization happens inside the use case. Adding the MCP
adapter in Chapter 05 required no change to it.

| Change request | ECB/BCE as typically built | Hexagonal |
| --- | --- | --- |
| Switch model provider | Edit every control that calls the SDK | Add a driven adapter, change the composition root |
| Add MCP for agents | New boundary, duplicated mapping, or a call through REST | New driving adapter over the existing input ports |
| Different tools per client | Ad hoc checks in each boundary | One catalog and profiles for both adapters |
| Unit-test the rules without a database or model | Requires mocking the ORM and SDK | In-memory fakes for every port |
| Rule-based baseline for evaluation | Branch inside the control | Alternative adapter for the same port |
| Prove that the core is framework-free | Code review | Import-linting rule in CI |

## Where ECB still helps

ECB remains useful as a **thinking tool**. Robustness analysis is a quick way
to check that use-case text is complete: every actor needs a boundary, every
step needs a control, and every noun that persists needs an entity. Use it in
analysis workshops, then map the result onto the hexagon. Each **control**
becomes a use case behind an input port. Each **actor-facing boundary**
becomes a driving adapter, while each **system-facing boundary** becomes an
output port in the core plus a driven adapter that implements it. Each
**entity** becomes a persistence-ignorant domain object with a repository
port.

For a very small application with a single entry point and no AI dependency,
a well-disciplined BCE structure can be adequate. The guide's argument is
that AI-ready applications are rarely that application for long. They have a
volatile model dependency, untrusted model output, and a growing number of
entry points, and those are exactly the pressures that ECB leaves
unaddressed and the hexagon resolves.

## Migrating from ECB/BCE to hexagonal

Migration can be incremental, one use case at a time:

1. **Extract ports from controls.** For each external call in a control
   (ORM, model SDK, other services), define an output port in the language
   of the use case and move the call into an adapter.
2. **Make entities persistence-ignorant.** Separate ORM mappings from domain
   objects, or keep the mapping in the adapter layer.
3. **Turn controls into use cases.** Give each one a typed command, result,
   and error taxonomy, and move authorization into it from boundary
   annotations.
4. **Thin the boundaries.** Reduce REST resources to translation, and add the
   MCP adapter as a peer rather than as a client of REST.
5. **Create the composition root**, and add the import-linting rule so that
   the structure stays in place.

Each step is valuable on its own and testable on its own, and each one moves
the application closer to the thesis of this guide.

## Conclusion

ECB and hexagonal architecture agree on what matters most: software should be
organized around the things users want to do. ECB names the roles. The
hexagon also fixes the dependencies, separates the trust directions, isolates
the model, gives every entry point equal standing, and makes the whole
structure enforceable. For applications that must change models freely, serve
both REST clients and AI agents, and keep deterministic code in control,
that difference decides the matter. **Hexagonal architecture is the better
foundation.**
