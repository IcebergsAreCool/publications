# 13 — Comparing and choosing

!!! abstract "In short"
    - The architectures in this book are relatives, not rivals. Most of
      them answer the same two questions — how to group code, and which
      way dependencies point — in different combinations.
    - Hexagonal, onion, and clean architecture share one rule:
      dependencies point toward the business rules. They differ mainly in
      how much they prescribe around it. Layered and ECB leave that rule
      out; vertical slices and modular monoliths group by feature or
      business capability instead of by role.
    - No architecture is best everywhere. The right choice depends on how
      complex the rules are, how many ways in and out the application has,
      how long it will live, and how many people work on it.
    - Real applications combine them: a modular monolith whose complex
      modules are hexagons, whose simple modules are slices, with CQRS
      where reads differ from writes.

The library council has heard about the work of the past eleven
chapters. Brookmere's system will become the lending system of all six
libraries in the city, with a mobile app, a link to the city's payment
service, reservations, and a second development team. The council's
question is simple: *which of these architectures should we use?*

This chapter answers it. It lays all the architectures side by side,
compares them on the same use case and the same change requests, gives
each one a clear "use it when", and ends with a decision guide, the
common combinations, and how to move from one architecture to another.

## How the architectures are related

The architectures were not invented in isolation. Each grew from earlier
ideas, and several were written as answers to the weaknesses of others:

```mermaid
flowchart LR
    PAR[Information hiding<br/>Parnas 1972] --> LAY[Layered]
    PAR --> MOD[Modular monolith]
    UC[Use cases<br/>Jacobson] --> ECB[Entity-Control-Boundary]
    ECB --> HEX[Hexagonal]
    UC --> HEX
    DIP[Dependency inversion<br/>Martin] --> HEX
    DIP --> ONI[Onion]
    LAY --> DDDL[Evans's layers<br/>with a domain layer]
    DDDL --> ONI
    HEX --> CLE[Clean]
    ONI --> CLE
    ECB --> CLE
    DCI[DCI] --> CLE
    CQS[Command-query<br/>separation, Meyer] --> CQRS[CQRS]
    CQRS --> ES[Event sourcing]
    PBF[Package by feature] --> VSA[Vertical slices]
    BC[Bounded contexts<br/>Evans] --> MOD
```

Three families stand out:

| Family | Members | Shared idea |
| --- | --- | --- |
| **Organized by technical role** | Layered; ECB in its analysis form | Sort code by what kind of work it does |
| **Domain at the center** | Hexagonal, onion, clean | Business rules depend on nothing; technology depends on them |
| **Organized by business purpose** | Vertical slices, modular monolith (and BCE packaging) | Keep what changes together in one place |

CQRS and event sourcing sit across the families: they separate reading
from writing, and can be applied inside any of them.

## The map

Chapter 01 introduced two questions every architecture answers. Here are
the answers, side by side:

| Architecture | How is code grouped? | Which way do dependencies point? | What does it prescribe inside? |
| --- | --- | --- | --- |
| Layered | By technical role: presentation, business, data | Downward, ending at the data layer | Little: one layer per role |
| ECB / BCE | By business component, then by object role | Not fixed; cycles between boundary and control are common | Boundary, control, entity per use case |
| Hexagonal | Inside versus outside | Inward, on both sides | Ports and adapters at the border; nothing inside |
| Onion | Rings around the domain model | Inward | Domain model, domain services, application services |
| Clean | Rings, and one package per use case | Inward, strictly, including names | Entities, use cases with boundaries and models, presenters |
| Vertical slices | By feature: one slice per request | Chosen per slice | Nothing fixed; each slice decides |
| CQRS / event sourcing | Write side versus read side | Usually inward on the write side | Commands, queries, projections; events as storage |
| Modular monolith | By business capability (module) | Between modules: toward APIs, without cycles | Public API, hidden internals, owned data; any style inside |

```mermaid
---
config:
  themeVariables:
    quadrant1Fill: "rgba(92, 107, 192, 0.30)"
    quadrant2Fill: "rgba(92, 107, 192, 0.20)"
    quadrant3Fill: "rgba(92, 107, 192, 0.06)"
    quadrant4Fill: "rgba(92, 107, 192, 0.13)"
    quadrantPointFill: "#7986cb"
    quadrantInternalBorderStrokeFill: "rgba(121, 134, 203, 0.6)"
    quadrantExternalBorderStrokeFill: "rgba(121, 134, 203, 0.8)"
---
quadrantChart
    title Grouping versus dependency direction
    x-axis Grouped by technical role --> Grouped by business purpose
    y-axis Toward the database --> Toward the business rules
    quadrant-1 Features around a protected domain
    quadrant-2 Layers around a protected domain
    quadrant-3 Classic layers
    quadrant-4 Features, each with its own style
    "Layered": [0.12, 0.15]
    "ECB / BCE": [0.6, 0.35]
    "Onion": [0.22, 0.88]
    "Hexagonal": [0.35, 0.85]
    "Clean": [0.45, 0.93]
    "Vertical slices": [0.88, 0.32]
    "Modular monolith": [0.85, 0.7]
```

Clean architecture sits further right than the onion because it groups
use cases into their own packages — screaming architecture. The modular
monolith sits high because module APIs protect each module's inside,
but how high depends on how each module is built.

## The same use case, eight times

Every chapter built *borrow a book*. In every version, a small web
controller translates HTTP; the interesting differences are behind it.
This table shows where the rest of the use case ended up:

| Architecture | Use-case flow | Rules L1–L4 | SQL | Email |
| ------- | -------------- | --------- | -------- | ------------ |
| Layered | `LoanService` | Inside `LoanService` | Generated by JPA from entities | `EmailGateway`, called by the service |
| ECB / BCE | `Lending` (control) | `LendingRules` (control) | JPA, used in the control | `ConfirmationMailer` (boundary), called by the control |
| Hexagonal | `BorrowBookService` | `LendingPolicy` (domain) | Driven adapters | `EmailNotifier`, behind the `Notifier` port |
| Onion | `BorrowBookService` | `LendingPolicy` (domain services ring) | Infrastructure ring | `EmailNotifier`, behind `Notifier` |
| Clean | `BorrowBookInteractor` | `LendingPolicy` (entities) | Gateway implementations | A gateway implementation |
| Vertical slices | `BorrowBook.Handler` | `LendingPolicy` (shared domain) | Inside the handler | `Mailer`, called by the handler |
| Modular monolith | `LendingService` | `LendingPolicy`, inside lending | `LoanStore`, in lending's schema | The notifications module, on an event |

And this one shows how each version is held together, and what a test of
rule L3 needs:

| Architecture | Transactions | Wiring | Testing rule L3 needs |
| --- | --- | --- | --- |
| Layered | Annotation on the service | Annotations | Mocks of three repositories |
| ECB / BCE | Annotation on the boundary | Container annotations | Plain JUnit for the rules control |
| Hexagonal | Decorator in the configuration | One configuration class | Plain JUnit, or fakes through the port |
| Onion | Decorator in the bootstrap ring | One configuration class | Plain JUnit, or fakes |
| Clean | Decorator in the main component | One configuration class | Plain JUnit, or fakes and a recording presenter |
| Vertical slices | Annotation on the handler | Annotations | Plain JUnit for the domain; a database for the slice |
| Modular monolith | Annotation on the module service | Annotations; modules verified | Plain JUnit for the domain; a module test with fakes |

Look down the column *Rules L1–L4*. In every architecture except the
layered one, the rules ended up in a class with no technical
dependencies. That is the most important lesson of this table: even the
architectures that do not insist on it make it easy to keep the rules
apart. What differs is whether the *flow* around the rules — loading,
saving, notifying — is also kept free of technology.

### How much code it takes

Counted from the listings in each chapter — every production type that
*borrow a book* needs, including the domain model, the data access, and
the email code, but excluding tests and the main class:

| Version | Types | What makes up the difference |
| --- | --- | --- |
| Version zero (Chapter 03) | 1 | Everything in one method |
| ECB / BCE | 12 | No separate repositories; entities double as persistence objects |
| Layered | 14 | Persistence entities and repositories; rules in the service |
| Vertical slices | 14 | Domain model, one slice, a little shared code; no ports |
| Onion | about 23 | Domain model, repository and notifier interfaces, adapters, configuration |
| Modular monolith | 23 | Four modules, each with a small API, plus lending's domain model |
| Hexagonal | 24 | Ports on both sides, adapters, configuration, a transaction decorator |
| Clean | 26 | Request and response models, two boundaries, presenter, view model |

These numbers say less than they seem to. Most of the extra types in the
hexagonal and clean versions are interfaces of a few lines and small
records; the code that does real work is about the same everywhere. And
the numbers grow differently. The domain model is written once and
shared by every later use case. Ports and adapters are shared by many
use cases. The layered version's low number hides that its rules live
inside service methods, where the next use case cannot reuse them.

Still, the table makes the cost visible. An architecture with more types
is worth it only if it buys something you need.

## The eight properties

Chapter 03 named eight properties to judge every architecture. Here are
the results, each rated *strong*, *medium*, or *weak* for a well-built
example of the architecture:

| Property | Layered | ECB / BCE | Hexagonal | Onion | Clean | Vertical slices | Modular monolith |
| -------- | ---- | ---- | ---- | ---- | ---- | ---- | ---- |
| One obvious place for each rule | Medium | Medium | Strong | Strong | Strong | Medium | Strong within a module |
| Rules testable without infrastructure | Weak | Medium | Strong | Strong | Strong | Medium | Depends on the module |
| Small change impact for business changes | Medium | Medium | Strong | Strong | Medium | Strong | Strong |
| Second entry point without copying | Strong | Medium | Strong | Strong | Strong | Medium | Strong |
| Replaceable technology | Weak | Weak | Strong | Strong | Strong | Weak | Depends on the module |
| Easy to navigate for newcomers | Strong | Strong | Medium | Medium | Medium | Strong | Strong |
| Low ceremony | Strong | Strong | Medium | Medium | Weak | Strong | Medium |
| Checkable by the build | Strong | Weak | Strong | Strong | Strong | Strong | Strong |

Two patterns stand out. The domain-centered architectures are strong on
testability and replaceable technology, and pay with ceremony and a
steeper start. The feature-centered architectures are strong on change
impact and navigation, and pay with weaker protection of the rules
unless a shared domain model is added. The modular monolith takes the
feature-centered strengths at the top level and leaves the rest to each
module.

## The five change requests compared

| Request | Layered | ECB / BCE | Hexagonal / onion | Clean | Vertical slices | CQRS added | Modular monolith |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **CR1** New rule | Service, if not copied elsewhere | The rules control | Domain only, plus loading the field | Entities, plus presenter wording | Domain, plus SQL in each slice that loads members | No change on the read side | Two modules: data in membership, rule in lending |
| **CR2** Second entry point | New presentation component | New boundary; repeated transaction and error handling | New driving adapter only | New controller and presenter | Call the public handler | Same as the base | New adapter calling the module API |
| **CR3** Different channel | Service changes for a technical reason | Control changes for a technical reason | New driven adapter only | New gateway implementation only | Every notifying slice, unless shared code hides the channel | A new event listener | Notifications module only |
| **CR4** New feature | Every layer; services grow | Fits components; more cross-component entity access | Inside for rules, adapters for technology | Inside, plus new outcomes in every presenter | New slices; existing slices check reservations | New events; projections extended | New module; careful about cycles |
| **CR5** Fast read screen | Pass-through service | Simple query in a control | Port and adapter, or a detour through entities | Full set of use-case types | One query slice | The problem it was made for | Read model inside the module |

Read the CR3 column across. Only the architectures that put an interface
*owned by the application* in front of the notification — hexagonal,
onion, clean — and the modular monolith, which uses events, handle a new
channel without touching the business code. That one column explains
most of why domain-centered architectures exist.

Read the CR5 column. Every architecture that forces reads through the
model built for writes makes reading awkward. That column explains why
CQRS exists, and why vertical slices handle reads so well.

## One vocabulary, many names

Much of the confusion between architectures is about words. Many terms
name the same idea:

| Idea | Layered | ECB | Hexagonal | Onion | Clean |
| --- | --- | --- | --- | --- | --- |
| Code that receives requests from users | Presentation layer, controller | Boundary (to an actor) | Driving (primary) adapter | User-interface ring | Controller (interface adapters) |
| The steps of a use case | Service | Control | Application service behind a driving port | Application service | Interactor behind an input boundary |
| Business rules and data | Business objects or entities | Entity | Domain model | Domain model and domain services | Entities |
| Interface for something outside that the application calls | — | — | Driven (secondary) port | Repository or service interface in an inner ring | Gateway, output boundary |
| Code that implements it | Data-access layer | Boundary (to a system) | Driven adapter | Infrastructure ring | Gateway implementation (interface adapters) |
| Where objects are created and connected | Framework | Container | Configurator, composition root | Dependency resolution, bootstrap | Main component |

If you map an ECB analysis onto a hexagon — a useful path, since
robustness analysis is a good way to explore use cases — each control
becomes a use case behind a driving port. Each boundary to a person
becomes a driving adapter. Each boundary to another system becomes a
driven port in the application, plus an adapter that implements it. Each
entity becomes a domain object without persistence annotations, with a
repository port.

## When to use each architecture

This is the heart of the chapter. For each architecture: when it is the
right choice, when it is not, and the signals that you have outgrown it.

### Layered architecture

**Use it when** the application is mostly forms over data — create,
show, edit, and delete records with few rules; the team needs a
structure everyone already knows; the application is small, or will not
live long; or you follow a framework's conventions closely.

**Avoid it when** the business rules are many and change often, or when
the application will gain several entry points and external systems.

**You have outgrown it when** tests of rules need a database or a page
of mocks; the same rule appears in several services; persistence
annotations shape your business objects; or each layer package has
hundreds of unrelated classes.

### Entity-Control-Boundary

**Use it when** you work from use cases and want a vocabulary shared by
analysis and code — robustness analysis remains one of the quickest ways
to check a use case; or you build a small to medium Jakarta EE
application where BCE packaging is the established style.

**Avoid it as** the only architecture for an application with many
external systems or entry points; it does not fix dependency direction.

**You have outgrown it when** controls depend on several external
technologies; transaction and error handling are copied between
boundaries; or components freely use each other's entities.

### Hexagonal architecture

**Use it when** the application has real business rules worth testing
on their own; it has, or will have, several ways in (web, mobile, kiosk,
messages, scheduled jobs) or ways out that may change (notification
channels, payment providers, AI models); it will live for years; and the
team values fast tests.

**Avoid it when** the application is simple data management, where ports
and mappings add cost without benefit; or when the team cannot yet
apply dependency inversion correctly — a half-understood hexagon is
worse than an honest layered application.

**You have outgrown it — or rather, need to add to it — when** the
inside becomes large and unstructured (add the onion's rings); reads
strain the write model (add CQRS); or several teams work in one
hexagon (divide it into modules).

### Onion architecture

**Use it when** the domain model is large and rich, with many rules
across entities; you want the build to enforce the rings through
separate modules; or the team works with domain-driven design.

**Avoid it when** the core is small: a hexagon with two inner packages
gives the same benefit with fewer decisions.

**Signals to reconsider:** endless debates about whether a class is a
domain or an application service usually mean the rings are finer than
the problem.

### Clean architecture

**Use it when** the application is large and long-lived, with many use
cases; several user interfaces present the same results differently,
with real presentation logic; the team wants one explicit vocabulary for
the whole journey of a request; or business rules are shared across
several applications.

**Avoid it in full when** the application is small or medium, or has one
main interface. Keep the dependency rule and framework-free inner rings,
and leave out boundaries and presenters where they do not pay.

**Signals to simplify:** presenters that only copy fields, request
models identical to response models, and developers who need five files
open to change one message.

### Vertical slice architecture

**Use it when** the application has many features of varying
complexity; work arrives feature by feature; a large share of the work
is reading data; and the team has the discipline to notice duplicated
knowledge and extract it.

**Avoid it when** the business rules are complex and interwoven across
all features — then a strong domain carries the weight, and slices only
organize the use cases around it; or when infrastructure is expected to
change often, since every slice holds its own data access.

**You have outgrown it — or need to add to it — when** the same rule
appears in several slices; `shared` grows into a layer; or slices start
calling each other.

### CQRS and event sourcing

**Use CQRS when** reading and writing have very different needs: many
screens with joined data, high read traffic, search; and the write side
has real rules that reads should not distort. Start with the first or
second degree (Chapter 10).

**Add event sourcing when** history is a requirement — audit, legal
traceability, "what did we know when?"; you expect to need read models
nobody has thought of yet; and the team is ready to learn it on a
well-chosen part of the application.

**Avoid both** for simple data management, for the whole application by
default, and as the first architecture of a new team.

### Modular monolith

**Use it when** the application covers several distinct business areas;
several teams work on it; it might need microservices one day, but not
yet; or you want independent parts without operating a distributed
system. For medium and large business applications, it is a strong
default.

**Avoid it when** the application is small, with one business area and
one team; one well-built hexagon or layered application is enough.

**Signals to extract a module into a service:** one module needs to
scale very differently, be released on its own schedule, use a different
technology, or be owned by an independent organization.

### The smaller patterns

| Pattern | Use it when |
| --- | --- |
| MVC, MVP, MVVM | Any user interface with its own state and logic; they live in the presentation layer or a driving adapter |
| Functional core, imperative shell | Decisions are complex and you want them trivially testable; the decision needs a known, modest amount of data |
| Microkernel | Others must extend the application, or one dimension (formats, payment methods, rules per customer) keeps growing |
| Pipes and filters | Data flows through independent transformations: imports, exports, batch jobs |
| DCI | A use case's flow should be readable in one place, and objects play clearly different roles in different use cases |

## A decision guide

The guide below asks the questions in the order in which they usually
decide the matter. It suggests a starting point, not a final answer.

```mermaid
flowchart TD
    A{Several distinct business<br/>areas, or several teams?} -- yes --> MM[Modular monolith.<br/>Then choose per module:<br/>start again below for each]
    A -- no --> B{Mostly forms over data,<br/>few business rules?}
    B -- yes --> C{Many features, delivered<br/>one by one?}
    C -- yes --> VS[Vertical slices]
    C -- no --> LY[Layered]
    B -- no --> D{Several entry points, or external<br/>systems that may change?}
    D -- yes --> E{Large domain with many<br/>rules across entities?}
    D -- no --> F{Will it live for years,<br/>with rules that change?}
    F -- yes --> HX
    F -- no --> LY2[Layered, with a<br/>domain model inside]
    E -- yes --> ON[Hexagonal border,<br/>onion rings inside]
    E -- no --> G{Several user interfaces presenting<br/>results differently?}
    G -- yes --> CL[Clean architecture]
    G -- no --> HX[Hexagonal]
```

Then, for every part of the application, ask two more questions:

| Question | If yes |
| --- | --- |
| Do reads need a very different shape or scale from writes? | Add CQRS to that part, starting with separate query classes or read tables |
| Is the history of changes itself a requirement? | Consider event sourcing for that part only |

And for analysis, whatever you choose: if the team works from use cases,
draw robustness diagrams (Chapter 05) to check them, and map the result
onto the chosen architecture with the vocabulary table above.

### Questions that matter more than they seem

| Question | Why it matters |
| --- | --- |
| How long will the application live? | Structure pays back over years, not weeks |
| How complex are the rules, really? | Count rules, not entities. Ten tables with no rules is data management |
| How many people will work on it, in how many teams? | Teams need boundaries; one person needs mostly clarity |
| What will change: the business, the technology, or both? | Business change wants a protected domain; technology change wants adapters |
| How experienced is the team? | An architecture the team does not understand will not be followed |
| How will the rules be checked? | Choose an architecture whose rules your build can verify |

## Combining architectures

Real applications rarely use one architecture everywhere. The common
combinations work because each architecture answers a different
question:

| Combination | Who answers what |
| --- | --- |
| Modular monolith of hexagons | Modules group by business capability; each complex module protects its domain with ports |
| Hexagon with onion rings inside | The hexagon structures the border; the onion structures the core |
| Hexagon with CQRS | Commands go through the domain; queries read a read model through a thin query port |
| Vertical slices with a shared domain | Slices organize use cases; the domain model holds the rules |
| Clean dependency rule, hexagonal simplicity | Strict inward dependencies; no presenters or boundaries where they do not pay |
| Any of these with MVVM in the user interface | The presentation pattern lives in the driving adapter |

### The answer for Brookmere

The council's question has a concrete answer. For the city-wide lending
system, this book would recommend:

```mermaid
flowchart LR
    subgraph APP["Modular monolith"]
        direction TB
        LEN["lending<br/>hexagon, domain model,<br/>CQRS read model for 'my loans'"]
        RES["reservations<br/>hexagon"]
        MEM["membership<br/>vertical slices"]
        CAT["catalog<br/>vertical slices,<br/>import as pipes and filters<br/>with format plug-ins"]
        NOT["notifications<br/>event listeners,<br/>channel adapters"]
        PAY["payments<br/>hexagon around the<br/>city's payment service"]
    end
    WEB[Website and app] --> LEN & RES & MEM & CAT
    KIOSK["Kiosk<br/>MVVM"] --> LEN
```

| Part | Architecture | Reason |
| --- | --- | --- |
| Whole system | Modular monolith, verified by Spring Modulith | Six business areas, two teams, one deployment |
| `lending` | Hexagonal, with the domain model of Chapter 03 and a read model for "my loans" | The core rules, several entry points, a busy read screen |
| `reservations` | Hexagonal | Real rules (queues, pickup deadlines) and a second team |
| `membership`, `catalog` | Vertical slices, mostly transaction scripts | Data management with few rules |
| Catalogue import | Pipes and filters, with a plug-in per supplier format | A processing pipeline that grows with every supplier |
| `notifications` | Event listeners with one adapter per channel | Pure reactions; new channels are new adapters |
| `payments` | Hexagonal | An external system the library does not control, behind a port |
| Kiosk screen | MVVM | A small user interface with its own state |
| Event sourcing | Not yet | No requirement for full history; reconsider for fees if auditors ask |

Every choice in this table can change later without rewriting the
system, because the module boundaries keep the choices independent.

## Moving between architectures

Few teams get to start fresh. Most inherit an architecture and want to
move toward another. The safe way is always the same: one small,
verifiable step at a time, with the application working after each one.

### From a ball of mud to layers or slices

1. Write a few end-to-end tests around the most important use cases, so
   that you notice when something breaks.
2. Pick one use case. Move its HTTP code into a controller and the rest
   into one service method or one slice.
3. Repeat, use case by use case. Choose layers if the team knows them;
   choose slices if features are very different from each other.
4. Add an ArchUnit rule as soon as the first part is in place. ArchUnit's
   `FreezingArchRule` records the violations that exist today, and fails
   only on new ones, so a rule can be introduced before the code fully
   follows it.

### From layered to hexagonal

1. **Pull the rules out of the services** into plain domain classes, one
   rule at a time, with unit tests.
2. **Create ports for what the services call.** For each repository or
   gateway the service uses, define an interface in the application, in
   the language of the use case, and let the existing implementation
   implement it.
3. **Separate persistence objects from domain objects** where JPA shapes
   the domain; map between them in the adapter.
4. **Move framework annotations out** of the application into
   configuration classes or decorators.
5. **Add the ArchUnit rule** that the inside must not depend on adapters
   or frameworks.

Each step is useful on its own. A team can stop after step 2 and already
test its use cases with fakes.

### From ECB or BCE to hexagonal

Use the vocabulary table: controls become use cases, actor boundaries
become driving adapters, system boundaries become driven ports plus
adapters, entities become persistence-ignorant domain objects with
repository ports. Migrate one business component at a time; the
component structure of BCE is already a good start for modules.

### From one big application to modules

1. Decide the module boundaries on paper first, using the heuristics of
   Chapter 11.
2. Move code into the module packages without changing it.
3. Run Spring Modulith's `verify()` or an ArchUnit slices rule, and list
   the violations. They are your to-do list.
4. Resolve violations one by one: replace direct access with API calls,
   replace reverse dependencies with events, move tables into module
   schemas.
5. Keep the check in the build from the start, frozen if necessary, so
   that no new violations appear while you work.

## Myths and misunderstandings

| Myth | Reality |
| --- | --- |
| "Hexagonal architecture means six of something." | The hexagon is only a drawing with room for ports. There is nothing six about it |
| "Hexagonal, onion, and clean are competing alternatives." | They share their central rule. Choose one vocabulary, and the amount of prescription you want |
| "Clean architecture requires a presenter for every use case." | The dependency rule is required; presenters pay off where presentation varies |
| "We use Spring, so we have an architecture." | A framework supports many architectures; Spring is equally happy with layers, hexagons, or slices |
| "Interfaces everywhere means low coupling." | An interface in the wrong place, shaped by the wrong side, inverts nothing (Chapter 02) |
| "Microservices are an application architecture." | They are a way to deploy and connect applications. Each microservice still needs an architecture inside |
| "Layered architecture is outdated." | It is the right choice for many applications with simple rules |
| "Vertical slices mean no domain model." | Slices can share a rich domain model; they only refuse to force every request through one |
| "CQRS requires event sourcing and two databases." | Its first degree is just separate classes for commands and queries over one database |
| "The architecture is decided once, at the start." | Architecture is decided continuously. Record decisions, check them in the build, and revisit them |

## Making the choice stick

Whatever you choose, three practices decide whether it survives:

| Practice | What it means |
| --- | --- |
| **Write it down** | Record the choice, the reasons, and the alternatives in a short *architecture decision record* (ADR), kept with the code. A future developer needs the *why* more than the *what* |
| **Check it in the build** | Turn the rules into ArchUnit tests, Spring Modulith verification, or build modules. Rules that are checked on every change are followed; rules in a wiki page are not |
| **Revisit it** | Name the signals that would make you change course — those listed under "you have outgrown it" — and look for them every few months |

## Summary

- The architectures in this book form three families: organized by
  technical role (layered, ECB), domain at the center (hexagonal, onion,
  clean), and organized by business purpose (vertical slices, modular
  monolith). CQRS and event sourcing cut across them.
- Hexagonal, onion, and clean architecture share the rule that
  dependencies point toward the business rules; they differ in how much
  they prescribe around it, and in their names for the same ideas.
- Domain-centered architectures excel at testability and replaceable
  technology; feature-centered ones at change locality and navigation.
  Ceremony grows from layered and slices, through onion, hexagonal, and
  modular monolith, to clean.
- Choose by the complexity of the rules, the number of ways in and out,
  the lifetime of the application, and the number of teams. Use the
  decision guide as a starting point.
- Combine architectures: modules at the top, a protected domain where
  the rules are, simple slices where they are not, CQRS where reads
  differ, event sourcing where history matters.
- Move between architectures one verifiable step at a time, and keep
  the rules in the build.

## Three rules to remember

1. Draw the dependency arrows before you draw the boxes. The arrows are
   the architecture.
2. Choose the simplest architecture your problem allows, and name the
   signals that will tell you to move on.
3. Make the architecture's rules part of the build, from the first day.
