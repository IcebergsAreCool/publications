# Chapter 19: BMad for IT Architects

*This chapter is written for IT architects: the people responsible for technical decisions and system design, for making sure what gets built works at scale, and for keeping today's decisions from becoming tomorrow's technical debt.*

It covers the architect's role across the four activities and how to use Winston as a structured thinking partner. It also covers what version 7's short, filtered architecture means for your work, how to keep the architecture alive while epics are built, and the Quarkus and Angular decisions that most need to be written down. Chapter 7 describes Winston's documents in detail; this chapter is about how an architect works with them.

## The Architect's Place in BMad

Of all the roles in a software team, the architect's changes the most with BMad. What architects do stays the same. What changes is *when* they do it and *how* their decisions reach the code.

In a traditional workflow the architect is often reactive: reviewing pull requests, answering chat questions, steering a codebase whose direction was set without them. BMad makes the architect proactive. Shared decisions are made and written down *before* the code that depends on them, and every build session reads them. By the time Amelia builds a story, the decisions it needs are cited in the story and linked in its context.

Version 7 changes the timing in a second way. Version 6 settled the whole architecture once, in a Solutioning phase, before any story existed. Version 7 splits it in two. The **architecture spine** settles the decisions that several epics share, early in the initiative. Each **epic technical design** is written just in time, when that epic starts, against the code that earlier epics have already shipped. The architect is involved at every epic start, not just once at the beginning, and decides each detail when the most is known about it.

The sequencing prevents the most expensive kind of engineering mistake: architectural decisions made implicitly during implementation, discovered late, and unwound at great cost.

---

## Your Primary Agent: Winston

Winston (`bmad-agent-architect`) favors boring, dependable technology over fashion. He explains options and trade-offs in plain language and saves concise documents under `_bmad-output/`. You can open him with a question:

```text
/bmad-agent-architect Help me choose between Postgres row-level security and application-level tenant checks for our app.
```

**Winston is strong at:**

- Settling only the decisions where independent choices would clash, and leaving the rest to the coding sessions
- Designing a feature against the live codebase, respecting the patterns that already work in production
- Designing AI and agent systems: model boundaries, evaluation hooks, guardrails, latency budgets, and cost ceilings
- Weighing build versus buy, with weighted criteria, total cost of ownership, and lock-in
- Writing decision records, API contracts, migration plans, security reviews, production readiness reviews, and postmortems
- Auditing an existing repository for what slows AI coding agents down
- Checking every decision against the PRD's numeric OKR bounds and its invariants

**Winston needs your expertise for:**

- Constraints that are not visible in the code: regulation, organizational standards, infrastructure commitments
- Where the system needs to be in three years, not just what the current PRD asks for
- Trade-offs that depend on your team's actual skills rather than on textbook best practice
- Institutional memory: what has been tried before and why it failed

Treat Winston as a structured thinking partner, not an oracle. You bring the domain knowledge; he brings structure, challenges the reasoning, and makes sure nothing load-bearing stays implicit.

---

## How Architects Engage Across the Four Activities

**Clarify.** Validate technical assumptions before they become requirements. `bmad-deep-recon` researches a technical question with cited sources, from the web or from your own repository. What are the real production characteristics of the approach you are considering? Does the vendor's library actually support native compilation? Research now prevents surprises in the architecture later.

**Plan — the PRD.** Make sure the PRD states the numbers you will design against. In version 7 these are **OKRs with three bands** — Passable, Good, Excellent — each with a note on how production will measure it, and **invariants**: binary rules that every epic inherits. Push back on requirements without measurable criteria. "Fast" is not a requirement. "Search returns results within 200 ms at the 99th percentile with 500 concurrent users" is one you can design against.

Dimensions to check in every PRD:

- Latency and throughput targets, as percentiles, not averages
- Security and authentication requirements, including compliance obligations
- Scalability model: horizontal or vertical, stateless or stateful, one region or several
- Availability and recovery: uptime targets, recovery time, acceptable data loss
- Data retention, residency, and deletion
- Integration constraints: existing systems, third-party APIs, internal contracts

**Plan — the spine.** Once the PRD is settled, work with Winston on the architecture spine. Read the PRD in full first. Every OKR bound and every invariant should be traceable to a decision, a convention, or an explicit statement that it needs none.

**Build and verify — epic by epic.** At each epic's inception, Winston writes the epic technical design when the epic introduces non-trivial contracts: the seams between its stories, schemas and migrations, state flows, and local decisions. Between epics, your job is oversight, not daily involvement: read the stories of the next epic for architectural fit, and handle the changes that reach the architecture.

**Learn and adjust.** The retrospective checks the shipped code against every traced requirement and invariant. Read it as an architect: repeated deviations from a decision mean either the decision is unclear or it is wrong. Either way, it is your move.

---

## The Filter, and What It Means for You

Version 7 applies a strict filter to the shared architecture. A decision belongs there only when all three of these are true: two people building separately could choose incompatibly, the choice is not obvious, and it involves a real trade-off (Chapter 7). Everything else is left to the coding sessions, and the document says so.

For architects used to comprehensive architecture documents, this takes some adjustment. The forty-page document that anticipated every decision is gone on purpose: people skim it and agents half-read it. A short spine with only the load-bearing decisions is read in full by every session. The details the filter rejects are not lost. They are decided later, closer to the code — in an epic's technical design, in a build session's plan, or in `AGENTS.md` when they are conventions agents would otherwise get wrong.

A practical way to apply the filter is to sort each candidate decision into one of four places:

| Where it goes | When | Example from the user management service |
|---|---|---|
| **`AD-n` decision in the spine** | Separate builders could choose incompatibly, it is not obvious, and it is a real trade-off | AD-1 Keycloak owns identity; AD-2 native executable in production |
| **Consistency convention in the spine** | Many epics must agree, but no deep trade-off is involved | RFC 7807 error envelope; ISO 8601 dates; UUID identifiers |
| **Epic technical design** | Only one epic's stories must agree | The reset-token handoff between stories 1.2 and 1.3 |
| **`AGENTS.md` or nothing** | An agent would get it wrong without being told — or a sensible default is fine | "Use `@QuarkusIntegrationTest` for API tests" — or nothing at all |

The last row matters as much as the first. A decision that any competent developer would make the same way does not need recording. Writing it down anyway makes the document longer and the important decisions harder to find.

---

## Architecture for Quarkus and Angular Stacks

Teams building on Quarkus and Angular face a recurring set of decisions. The tables list the candidates. Run each one through the filter: many become `AD-n` decisions, some become conventions, and some belong in `AGENTS.md`.

**Quarkus backend:**

| Decision area | Questions to settle | Usually lands in |
|---|---|---|
| REST layer | Quarkus REST with reactive types (`Uni`, `Multi`) or blocking endpoints? | `AD-n` — mixing models causes thread-model bugs |
| Persistence | Hibernate ORM with Panache, active record or repository? Hibernate Reactive? | `AD-n` |
| Authentication | Quarkus OIDC extension? Keycloak integration pattern? Token propagation between services? | `AD-n` |
| Configuration | Profiles? Vault for secrets? | Convention; `AD-n` if secrets handling is contested |
| Build and deployment | JVM or native executable? Container image strategy? | `AD-n` when an OKR bound drives it |
| Observability | OpenTelemetry tracing? Metrics? Structured log format? | Convention |
| Database migrations | Flyway or Liquibase? Who owns migrations? | `AD-n` for ownership, convention for the tool |
| Testing | `@QuarkusTest` versus `@QuarkusIntegrationTest`? Testcontainers or Dev Services? | `AGENTS.md` |

**Angular frontend:**

| Decision area | Questions to settle | Usually lands in |
|---|---|---|
| State management | NgRx Store, ComponentStore, Signals, or plain services? | `AD-n` |
| Application structure | Standalone components? Lazy-loaded feature routes? | Convention |
| API communication | Hand-written services or clients generated from OpenAPI? | `AD-n` — it decides who owns the contract |
| Authentication | OIDC client library? Token storage? | `AD-n` — a security decision |
| Component patterns | Container and presentational split? | Convention |
| Testing | Unit runner? Playwright or Cypress for end-to-end tests? | `AGENTS.md` |

Your job in the session is to supply the context that makes each decision right for *your* situation, not just generally reasonable. On an existing codebase, Winston reads the code first and records the decisions already working in production as `[ADOPTED]`, deciding only what new work adds or changes.

### Three Quarkus Decisions That Are Often Left Implicit

**Reactive versus blocking endpoints.** Quarkus supports both. Mixing them in one service creates complexity and subtle bugs where blocking work runs on an event-loop thread. The spine must say which model the service uses, and that the choice applies to every endpoint.

**Panache active record versus repository.** Both are valid, and both appear in Quarkus tutorials, so a model that has seen both will use either. Active record is simpler; the repository pattern is easier to test in isolation. Record the choice and the reason, or the codebase will contain both by the third epic.

**Test annotations.** `@QuarkusTest` runs fast in JVM mode; `@QuarkusIntegrationTest` tests the packaged application — including, with AD-2, the native executable. The choice decides what the tests prove. Because it is a convention agents get wrong rather than a trade-off between builders, it belongs in `AGENTS.md`.

---

## The Living Architecture

The spine and the epic designs are not written once and filed. They change as the system does, under a few rules that keep them trustworthy:

**At initiative start**, Winston writes the spine: paradigm and boundaries, the `AD-n` decisions, conventions, the verified stack, the structural seed, and the contract index. It is stable but not immutable.

**At each epic's inception**, the epic technical design adds local decisions, numbered above the highest `AD-n` already used, so no ID is ever allocated twice. Contracts that several epics share are indexed in the spine and owned by the epic that introduces them.

**When something changes**, the change flows from the top. Sofia's "this changed, what now" names the documents that no longer hold. When the architecture is among them, she stops and lists the fresh chat you need with Winston, with a brief. Winston updates the spine. Decision IDs stay stable: a changed decision is amended in place, and a retired ID is never reused, so a story citing `AD-2` always means the same thing. Record why a decision changed; understanding that is often as valuable as knowing the current decision.

**Deferred decisions are written down.** The spine's *Explicitly deferred decisions* section names each decision deliberately left for later, the epic that owns it, and the trigger to revisit it. The difference between a deferral and architecture debt is whether it is written down.

**At any time**, Winston can validate an architecture document read-only, without editing it, or update it when the system has moved on.

### What Makes a Strong Decision

For a choice with real alternatives, Winston's `decision-record` template asks for the context, the decision drivers, the options considered, the decision, its consequences, a confirmation, and links. Four of them carry most of the value:

1. **What was decided?** One or two sentences.
2. **Why?** Specific requirements and constraints. Not "it seemed better", but "OKR-3 requires new pods to serve traffic within two seconds, and the JVM start-up measured on our hardware is too slow for that".
3. **Which alternatives were rejected, and why?** An alternative rejected without recorded reasoning will be re-evaluated, often expensively, when a new person joins.
4. **What are the consequences?** Benefits and costs. What becomes easier? What becomes harder? What debt does it accept?

The **confirmation** section deserves special mention: how will we know the decision holds? For AD-2, a start-up time check in the pipeline confirms it on every build. A decision with a confirmation check cannot drift silently.

---

## The Architect's Gates

Version 6 had one formal gate, the Implementation Readiness Check, run once before the first sprint. Version 7 removed it and moved its checks to where each problem arises: Sofia's coverage checks, the stories' citations of decisions, the refined story files, and the dependency checks in `tickets.py` (Chapter 7). For an architect, three habits take the gate's place:

**Epic start review.** At each epic's inception, read the refined stories before anyone builds them. Do they respect the service boundaries? Do they rely on contracts that do not exist yet? Do they cite the decisions that bind them? Correcting a story costs minutes; correcting a built epic costs days.

**Mid-epic spot checks.** For an epic with real architectural complexity, read one or two built stories halfway through. Catching a deviation pattern at story three is far cheaper than catching it at story ten.

**Drift review at the end of each epic.** Run `bmad-review` with the adversarial lens on the epic's diff, with the architecture as an area to keep in mind:

```text
/bmad-review the epic/sign-in-and-recovery branch — adversarial lens; also consider drift from arch-spine-user-management: service boundary violations, pattern inconsistencies, security architecture deviations, and implicit decisions that should be recorded
```

Each finding is one of two things. An intentional deviation that needs recording goes to Winston as a decision update. An accidental deviation that needs correcting goes to Sofia as a ticket. The code review lenses also help between these checks, because they compare every diff against the plan and the decisions it links.

---

## Architecture for Brownfield Projects

On an existing codebase, the architect's first task is reconstruction, not creation. Winston reads the code before proposing anything and records the decisions already working in production as `[ADOPTED]`. The spine then describes what exists, makes the implicit decisions explicit, and decides only what new work adds or changes.

Two Winston tools are made for this situation. An **agent-readiness** assessment audits the repository for what confuses AI coding agents: hidden friction, misleading comments, inconsistent patterns. A **migration plan** handles moving data, traffic, or APIs from an old system to a new one, with parity proof and rollback gates. Chapter 9 covers the brownfield approach as a whole.

---

## Designing AI and Agent Systems

More and more systems contain a language model somewhere — a support assistant, a classification step, a retrieval pipeline. Version 7 treats this as an architecture concern with its own sections:

- The spine's **AI and probabilistic boundaries** keep deterministic code in charge of authentication, money, and state. They define fallbacks for outages and low-confidence answers, and set evaluation gates and spending caps.
- The epic design fixes context and token budgets, isolates tenants and enforces access control *before* retrieval, and records a **tool permission table**: each tool, the data it can reach, its side effects, and its authentication and tenant checks.
- Winston's security review probes indirect prompt injection and least-privilege approval gates (Chapter 14), and TEA's Evaluate skill tests the behavior with scored evaluations (Chapter 15).

The architect's question is the same as for any dependency: what happens when it fails, and how is the damage contained? The difference is that a model can fail by being confidently wrong. The design has to assume that it sometimes will.

---

## The Architect's Communication Responsibilities

Architecture is communication as much as design. A spine that only Winston and the lead developer can interpret is not doing its job. It has to work for several readers: a junior developer building their first story, a product manager asking why a feature cannot just be added, a new architect taking over mid-project, a security auditor years from now — and every agent session that reads it without any of the conversations behind it.

That last reader changes the standard. An agent cannot ask what you meant. Write each decision so that someone who was not there can apply it correctly:

**Expand the acronyms and give the reason in the reader's terms.** "We chose OIDC over SAML" means little to a developer who has never worked with single sign-on. "We chose OIDC (OpenID Connect) over SAML because it is JSON-based and fits our existing token handling, while SAML would need XML parsing and validation code" explains the choice.

**State the implementation consequence.** "We use the strangler fig pattern for extracting the monolith" is half a decision. "This means new functionality is always built as a separate service, and monolith code moves to a service only when it needs to change; the monolith is never extended" is a whole one.

**Mark the boundaries.** What would make you revisit the decision? "This assumes a single-tenant deployment. If multi-tenancy becomes a requirement, revisit it, because the shared schema it relies on gets much harder."

> **Architecture review test:** For each decision, ask: could a developer who has never worked on this system make the right implementation choice from this text alone? If not, the decision needs more context, not more technical detail.

---

## Microservices or Monolith: A Decision Guide

One of the most consequential architecture decisions is how to divide the system into services. Winston raises it early, when it is cheap to get right.

**Start with the data.** Where are the natural ownership boundaries? A service that owns its data — no other service writes it directly — is a natural candidate. A service that shares tables with others is not.

**Follow the team structure.** Conway's law is real: the architecture tends to mirror how the teams communicate. A two-person team building a monolith and a ten-person team building services can both be making the right choice for their organization.

**Count the operational cost.** Every service is a deployment, a monitoring target, a logging domain, a failure mode, and a network round trip. A team without operational maturity should not add that complexity before it runs a monolith well.

**Default to the strangler fig.** For a new system with growth ambitions, start with a modular monolith and extract services when there is evidence that a part needs to scale or change independently. It avoids premature complexity and keeps the option open.

Expect Winston to challenge a services proposal with one question: what specific problem does this boundary solve that a modular monolith would not? If the answer is "flexibility" or "scalability" without evidence, the monolith is probably the right start.

---

## The Architect and Technical Debt

Technical debt is an architectural concern that shows up in the code. The developer's role is execution: build stories cleanly, flag unexpected debt when it blocks progress, respect the boundaries the architecture sets. The architect's role is strategy:

**Know where the debt lives.** Keep a map of the significant debt, the risk each item carries, and the conditions under which it must be addressed. The spine's deferred decisions hold the deliberate deferrals. An agent-readiness assessment finds the places where the codebase confuses agents, which are usually the places where it confuses people too.

**Mark the dangerous areas.** High-risk areas get a line in `AGENTS.md` (Chapter 9): "Do not change the transitions in `AccountStatus`; raise a ticket instead." Agents then approach them with the right caution, and changes there surface for review.

**Plan the way out.** For debt on a path to remediation, record the target state and the migration approach, in a migration plan when the move is risky. That keeps different developers from inventing different migrations in different parts of the codebase.

**Admit deliberate debt in writing.** When time pressure forces a shortcut — "we build it the wrong way now and fix it next quarter" — record the decision with its consequences and give the fix a ticket. Unrecorded deliberate debt is the most expensive kind, because nobody remembers it was deliberate.
