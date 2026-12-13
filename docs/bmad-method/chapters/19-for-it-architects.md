# Chapter 19: BMad for IT Architects

*This chapter speaks specifically to IT architects — those responsible for technical decisions, system design, ensuring what gets built will work at scale, and that decisions made today do not become tomorrow's technical debt.*

It covers the architect's role across all four phases, how to use Winston (the Architect agent) as a structured thinking partner, the living architecture document model, and the Quarkus-specific decisions that benefit most from explicit documentation.

## The Architect's Place in BMad

Of all the roles in a software team, the architect's role is most transformed by BMad — not because it changes what architects do, but because it changes *when* they do it and *how* their decisions propagate.

In a traditional workflow, the architect is often reactive: reviewing PRs, answering Slack questions, and trying to steer a codebase whose trajectory was set without their input. BMad makes the architect proactive by design. Phase 3 (Solutioning) is the architect's phase — it is where decisions are made, documented, and locked in before a single line of implementation code is written. By the time Amelia begins implementing stories, every decision she needs has already been made and is available in `architecture.md`.

This sequencing is not just organisational tidiness. It is the mechanism that prevents the most expensive class of software engineering mistake: architectural decisions made implicitly during implementation, discovered late, and unwound at enormous cost.

## Your Primary Agent: Winston

Invoke with `bmad-agent-architect`.

**Winston is strong at:**

- Structuring architecture documents systematically — ensuring no dimension is left vague
- Documenting decision sections with complete context: what was decided, why, what alternatives were rejected, what the consequences are
- Identifying cross-cutting concerns — security, observability, scalability, reliability — that individual stories tend to miss
- Validating that stories are technically coherent with the architecture before implementation begins
- Running the Implementation Readiness Check

**Winston needs your expertise for:**

- Domain-specific constraints not visible in the codebase (regulatory requirements, organisational standards, infrastructure commitments)
- Long-term strategic considerations — where the system needs to be in three years, not just what the current PRD requires
- Trade-offs that depend on your team's actual skills, not textbook best practices
- Institutional knowledge about what has been tried before and why it failed

The best results come from treating Winston as a structured thinking partner, not an oracle. Bring the domain knowledge; let him impose structure and challenge reasoning.

## How Architects Engage Across Phases

**Phase 1 — Analysis:** Use Technical Research (`bmad-technical-research`) to validate architectural assumptions before they become requirements. What are the real production performance characteristics of the approach you are considering? Technical research in Phase 1 prevents architectural surprises in Phase 3.

**Phase 2 — Planning:** Ensure the PRD captures the NFRs that will drive your decisions. Push back on requirements stated without measurable criteria. "Fast" is not a requirement. "Search results returned within 200ms at the 99th percentile under 500 concurrent users" is a requirement you can architect against.

Key NFR dimensions to verify are present in every PRD:

- Latency and throughput targets (with percentile specifications, not averages)
- Security and authentication requirements (specific frameworks, compliance obligations)
- Scalability model (horizontal vs. vertical, stateless vs. stateful, multi-region)
- Availability and DR requirements (RTO, RPO, uptime targets)
- Data retention, residency, and deletion requirements (GDPR, HIPAA implications)
- Integration constraints (existing systems, third-party APIs, internal service contracts)

**Phase 3 — Solutioning:** This is where you live. Run `bmad-create-architecture` after the PRD is finalized and validated. Read the PRD in full before starting. Every PRD requirement should map to an explicit architectural decision.

**Phase 4 — Implementation:** Oversight and course correction, not daily involvement. Monitor story files for decisions that drift from the architecture. Run the Implementation Readiness Check at the start of each epic. When `correct-course` is triggered, evaluate the architectural implications before the change propagates to stories.

## Architecture for Java/Quarkus and Angular Stacks

**Quarkus Backend Decision Areas:**

| Decision Area | Questions to Resolve in architecture.md |
|---|---|
| REST layer | RESTEasy Reactive vs. Classic? Uni/Multi reactive types or blocking? |
| ORM / persistence | Hibernate ORM with Panache (active record or repository)? Hibernate Reactive? |
| Authentication | Quarkus OIDC extension? JWT with SmallRye? Keycloak integration pattern? |
| Configuration | MicroProfile Config profiles? Vault integration for secrets? |
| Build / deployment | JVM mode or native compilation (GraalVM)? Container image strategy? |
| Observability | MicroProfile Metrics? OpenTelemetry tracing? Structured logging format? |
| Database migrations | Flyway or Liquibase? Migration ownership (app or DBA)? |
| Testing | QuarkusTest vs. QuarkusIntegrationTest? Testcontainers for dependencies? |

**Angular Frontend Decision Areas:**

| Decision Area | Questions to Resolve in architecture.md |
|---|---|
| State management | NgRx (full store)? NgRx ComponentStore (local)? Angular Signals? Services? |
| Module architecture | Feature modules with lazy loading? Standalone components (Angular 17+)? |
| API communication | HttpClient service wrappers? OpenAPI generated clients? |
| Authentication | OIDC client library? Token storage strategy? |
| Component patterns | Smart vs. presentational split? Container/presenter pattern? |
| Testing | Jasmine/Karma (unit)? Playwright or Cypress (E2E)? |

Each of these becomes a dedicated decision section in `architecture.md`. Winston produces them systematically as you work through the architecture session — your job is to provide the context that makes each decision correct for your specific situation, not just generally reasonable.

## The Living Architecture Document in Practice

**At project start:** Winston creates the initial `architecture.md` from the PRD. Foundational decisions — stack, service boundaries, data models, security architecture — are established here. Relatively stable, not immutable.

**During each epic:** New patterns that emerge during implementation are documented as new decision sections. If a story requires an approach not anticipated in the initial session, that approach is documented and added to the project context before the next story begins.

**When `correct-course` is triggered:** Relevant decision sections are updated to reflect the changed direction. The old reasoning is preserved as a note — understanding why a decision changed is often as valuable as understanding the current state.

**At project close:** The architecture document is the most complete record of the technical decisions that shaped the system. Review and validate it against the actual codebase before handoff to a new team or maintenance phase.

**What makes a strong decision section:**

1. *What was decided?* — One or two sentences.
2. *Why?* — Specific requirements or constraints. Not "it seemed better" but "the PRD requires P99 latency under 200ms, and benchmarks showed reactive endpoints achieving 40% lower tail latency than blocking under the expected load profile."
3. *What alternatives were rejected?* — Options considered and why ruled out. An alternative rejected without documented reasoning will be re-evaluated — often expensively — when a new team member arrives.
4. *Consequences?* — Both benefits and costs. What does this make easier? What does it make harder? What technical debt does it accept?

## Implementation Readiness — The Architect's Gate

```
bmad-architect
> IR
```

Run at the end of Phase 3, after epics and stories are created, before the first sprint begins. Winston validates:

- Every PRD requirement is addressed by at least one story
- Stories do not implicitly require architectural decisions that haven't been made
- Interface contracts between stories are consistent
- Security requirements appear explicitly in relevant stories' acceptance criteria
- NFR requirements are reflected in stories, not just in the architecture document

A FAIL result means implementation will produce surprises. Those surprises, discovered mid-sprint, cost at least 3–5× what they would have cost to resolve during Phase 3.

## Architecture Review During Implementation

Architects do not disappear after Phase 3. In Phase 4:

**Adversarial review for critical paths:** When stories touch security boundaries, cross-service interfaces, or performance-critical paths, run `bmad-review-adversarial-general` against the implementation as an architectural quality gate — separate from Amelia's standard code review.

**Story validation:** Before each epic begins, review the story files for architectural coherence. Do they respect service boundaries? Do they introduce patterns not in the project context?

**`correct-course` evaluation:** When developers trigger `correct-course`, evaluate the architectural implication before the change propagates to stories. Some changes are isolated. Others invalidate decision sections and require `architecture.md` to be updated first.

## Architecture for Brownfield Projects

Bringing BMad to an existing codebase means the architect's Phase 3 task is reconstruction, not creation. The architecture document needs to describe what exists, make implicit decisions explicit, and identify gaps future development will need to address. The key architectural contribution is documenting retrospective decision sections — capturing the reasoning behind decisions made in the past and reflected in the existing code, even if no formal decision was ever recorded.

See Chapter 10 for the full brownfield approach.

## The Architect's Communication Responsibilities

Architecture is not just design — it is communication. An architecture document that only Winston and the lead developer can interpret is not an effective architecture document. The architect's responsibility extends to ensuring that every decision section can be read and understood by a junior developer implementing their first story, a product manager asking "why can't we just add this feature?", a new architect taking over mid-project, and a security auditor reviewing the system years from now.

This audience diversity shapes how decision sections should be written. Technical precision is necessary but not sufficient. What distinguishes a useful decision section from a technically complete but opaque one is context: the business constraint that drove the decision, the failure mode that made the alternative dangerous, the simplification that made the approach practical.

> **Architecture review test:** Before Phase 4 begins, ask of each decision section: "Could a developer who has never worked on this system make the right implementation choice by reading this?" If the answer is no, the section needs more context — not more technical detail.

When reviewing the architecture document before Phase 4 begins, ask: "Could a developer who has never worked on this system make the right implementation choice by reading each decision section?" If the answer is no for any section, that section needs more context, not more technical detail.

## Architecture Patterns for Quarkus-Specific Decisions

Teams building Quarkus applications face a set of recurring architectural decisions that benefit from explicit documentation in `architecture.md`. The most consequential and most frequently underdocumented:

**Reactive vs. blocking endpoints:** Quarkus supports both RESTEasy Reactive (returning `Uni<T>`) and RESTEasy Classic (blocking). Mixing them creates complexity and potential thread model bugs. The architecture document must specify which model the project uses and why — and make clear the choice applies uniformly.

**Panache active record vs. repository pattern:** Both are valid in Quarkus. Active record is simpler; the repository pattern is more testable in isolation. The architecture document must specify the choice and the rationale, because both appear in Quarkus tutorials and a developer who picks the wrong one creates inconsistency that is difficult to unify later.

**Test profiles:** `@QuarkusTest` (JVM mode, fast) vs. `@QuarkusIntegrationTest` (tests the packaged application) serve different purposes. The architecture document must specify which tests use which annotation and why — because the choice affects what the tests verify.

Each of these decisions, once made and documented, propagates correctly through every story. Without the documentation, each developer makes the choice independently and the codebase accumulates inconsistency across epics.

One of the most important and least discussed aspects of the architect's role in a BMad project is the role of explainer. The architecture document is the technical constitution of the project — but a constitution nobody understands is a constitution nobody follows.

Each decision section in `architecture.md` should be written as if explaining it to a skilled developer who has not been part of the decision. The audience is not the architect's peers — it is the developer who will implement the third story in Epic E05, nine months after the architecture was created, who has never heard the conversation that led to the RS256/HS256 decision.

This audience constraint shapes how decision sections should be written:

**Avoid acronyms without expansion:** "We chose OIDC over SAML for the SSO integration" is meaningless to a developer who has not worked with enterprise SSO. "We chose OIDC (OpenID Connect) over SAML for the SSO integration because OIDC is JSON-based and integrates naturally with our existing JWT infrastructure, while SAML is XML-based and would have required significant additional parsing and validation code" explains the reasoning in terms a developer can follow.

**Include the implementation implications:** A decision section that records a decision but not how it affects the code is half a decision section. "We use the strangler fig pattern for the monolith extraction" should be followed by "this means new functionality is always implemented as standalone services, and existing monolith code is migrated to services when it needs to change — the monolith is never extended directly."

**Flag the boundaries:** What would trigger a revisit of this decision? "This decision is predicated on maintaining a single-tenant deployment model. If multi-tenancy becomes a requirement, this decision should be revisited because the shared schema approach it relies on becomes significantly more complex in a multi-tenant context."

## Architecture Quality Gates

The Implementation Readiness Check is the primary formal gate, but architects should maintain additional quality gates throughout Phase 4.

**Epic start review:** Before each epic begins, review the story files for that epic for architectural consistency. Stories that reference components which haven't been created yet, or that make assumptions about API contracts that haven't been finalised, need to be corrected before implementation begins — not during.

**Mid-epic spot checks:** For epics with significant architectural complexity, review one or two implemented stories mid-epic. If the implementations are deviating from the architecture in unexpected ways, catching the pattern at story 3 is much cheaper than catching it at story 10.

**Architecture drift detection:** Periodically (at the end of each epic, or more frequently on fast-moving projects) run `bmad-review-adversarial-general` against the implementation with explicit focus on architectural compliance. The review prompt:

```
bmad-review-adversarial-general
> Review the implementation for architectural drift from architecture.md.
> Focus on: service boundary violations, pattern inconsistencies,
> security architecture deviations, and any implicit architectural
> decisions that should be documented in architecture.md.
```

Findings from this review either become `bmad-correct-course` inputs (if they represent intentional deviations that need to be recorded) or immediate fix stories (if they represent accidental deviations that need to be corrected).

## Microservices vs. Monolith: An Architectural Decision Guide

One of the most consequential architectural decisions teams face is the service decomposition question. The BMad architecture session surfaces this question early, when it is cheap to decide correctly.

The decision framework for service decomposition:

**Start with the data.** Where are the natural data ownership boundaries? A service that "owns" its data — meaning no other service writes to that data directly — is a natural decomposition candidate. A service that shares data tables with other services is not.

**Follow the team structure.** Conway's Law is real: the architecture tends to mirror the communication structure of the team. A two-person team building a monolith and a ten-person team building microservices are both making reasonable architectural choices for their organisational contexts.

**Consider the operational overhead.** Each service is a deployment, a monitoring target, a logging domain, a failure mode, and a network roundtrip. Teams without DevOps maturity should not add microservices complexity before they have mastered monolith operations.

**The strangler fig as a default path.** For new projects with growth ambitions, the strangler fig pattern — start monolith, extract services when they need to scale or evolve independently — is almost always the right default. It avoids the premature complexity of microservices while preserving the option to extract when there is evidence that extraction is warranted.

Winston (the Architect agent) will challenge any microservices proposal with the question: "What specific problem does this service boundary solve that a modular monolith would not?" If the answer is "flexibility" or "scalability" without specific evidence, the monolith is probably the right starting point.

## The Architect and Technical Debt

Technical debt is an architectural concern that manifests in the code. The architect's role in managing it is different from the developer's role.

The developer's role is execution: implement stories cleanly, flag unexpected debt when it blocks progress, and respect the debt boundary documentation in the project context.

The architect's role is strategy: maintain a map of where the significant debt lives, assess the risk that each debt item poses, and plan the migration path. In BMad terms, this means:

**Debt cataloguing:** The `architecture.md` document should include a Technical Debt section that records known significant debt items, their risk level, and the conditions under which they should be addressed. This is not the same as a backlog item — it is a risk register.

**Debt boundary documentation:** High-risk debt areas should be clearly marked in the project context file (see the example in Chapter 9). This ensures that developers approach these areas with appropriate caution and that changes to high-risk areas are flagged for architect review.

**Migration path planning:** For debt that is on a remediation path, the architecture document should record the target state and the migration strategy. This prevents different developers from implementing different migration approaches in different parts of the codebase.

**Debt admission:** When time pressure forces a deliberate debt choice — "we will implement this the wrong way now and fix it in Q3" — the debt must be recorded explicitly. `bmad-correct-course` has a debt admission mode that records the deliberate deviation and links it to the remediation story. Unrecorded deliberate debt is the most expensive kind.
