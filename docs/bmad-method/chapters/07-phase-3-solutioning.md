# Chapter 7: Phase 3 — Solutioning (Deciding How to Build It)

Phase 3 is where technical decisions get made explicit — before any code is written. The architecture document Winston produces in this phase becomes the technical constitution that every subsequent story implements against. Running an effective architecture session, using decision sections as institutional memory, creating technically-informed stories, and gating the transition to Phase 4 with the Implementation Readiness Check — each is covered in turn.

## What Solutioning Is and Why It Exists

Phase 3 is where the what (defined in the PRD) becomes the how. It is where technical decisions are made explicit, architectural patterns are chosen and documented, and requirements are broken into the implementable units that Phase 4 will execute.

The name "Solutioning" is deliberate. This phase is not "architecture" — it includes both the technical design and the work breakdown. Those two activities belong in the same phase because they are deeply interdependent: the quality of the stories depends entirely on how well the architecture is understood when they are written. Stories created before architecture must use abstract terms; stories created after architecture can reference actual components, concrete APIs, and specific data models.

This sequencing — stories after architecture — is a V6 improvement that distinguishes BMad from earlier practices where stories were often written concurrently with or before architectural decisions. The improvement is substantial in practice: developers implementing technically-informed stories make fewer architectural improvisation decisions, which means fewer deviations from the design and less rework.

---

## The Cost Curve of Architectural Decisions

One of the most important empirical observations in software engineering is that the cost of changing a decision grows exponentially with time. An architectural choice made incorrectly during design and caught before a single line of code is written costs an hour to fix. The same mistake caught during implementation — after services have been built around the incorrect assumption — costs a sprint. Caught in production, after users have integrated with the wrong contract, after data has been stored in the wrong schema — it can cost months.

This cost curve is the entire justification for Phase 3. Its purpose is to front-load architectural decision-making to the cheapest possible point: before implementation begins. The Architect agent (Winston) does not just record the decisions you make — he actively works to ensure that the important decisions are made during Phase 3 rather than discovered during Phase 4.

Winston challenges decisions, asks about trade-offs, and raises edge cases. When you propose a technical direction, he asks: what happens at scale? What happens when this dependency is unavailable? What are the alternatives, and why is this approach better? These questions are not obstacles — they are the mechanism by which incorrect assumptions are caught before they become expensive.

---

## Creating the Architecture Document

**Command:** `bmad-create-architecture`
**Agent:** Winston (Architect)
**Output:** `architecture.md` — a living document that captures all technical decisions as embedded sections

The architecture document is the technical contract of the project. It specifies what will be built, at the level of precision required for a developer to implement any story without having to make architectural decisions themselves.

**What the architecture document captures:**

*Technology stack* — Every technology choice is recorded with its rationale. Not "we chose PostgreSQL" but "we chose PostgreSQL over MongoDB because our data has strong relational integrity requirements (see *Database Decisions* section) and the team has existing PostgreSQL expertise that would be lost with a NoSQL migration."

*Service and component boundaries* — Where does one service end and another begin? What is the responsibility of each component? What does each component expose and what does it consume? These boundaries, once established, define the shape of the implementation work.

*Data models* — The key entities, their attributes, and their relationships. Not necessarily a complete schema, but enough to make implementation decisions consistently across all stories.

*API design patterns* — How are endpoints structured? What conventions govern request and response formats? What is the error response format? How is versioning handled? Consistent API design is a product quality issue, not just a technical one — inconsistent APIs are harder to use and harder to document.

*Security and authentication approach* — How are users authenticated? How is authorisation enforced? Where are security boundaries? These decisions must be made once, explicitly, and applied consistently — not made story by story.

*Scalability and performance considerations* — What are the performance constraints from the PRD, and how does the architecture address them? Where are the likely bottlenecks, and how will they be handled?

*Deployment and infrastructure* — Where does the system run? What is the deployment model? What infrastructure components are required?

---

## Architecture Decisions in Depth

Architectural decisions are one of the most valuable things BMad captures — and they deserve more than a passing mention.

In BMad, all significant decisions live **inside `architecture.md` as dedicated sections**, not as separate files. This is a deliberate choice: the architecture document is treated as a **living document** that grows and evolves alongside the project. When a decision is revisited or superseded, the relevant section is updated in place, keeping the full picture coherent and in one place rather than scattered across numbered files.

A decision section captures four things:

- **Context:** Why was this decision necessary? What requirements, constraints, or circumstances made it unavoidable?
- **Decision:** What was decided?
- **Alternatives considered:** What other options were evaluated? Why were they rejected?
- **Consequences:** What are the positive and negative consequences? What does this decision make easier? What does it make harder?

The power of capturing this reasoning is not in the decision itself — it is in the *why*. Decisions are visible in the code. The reasoning behind them is not. Two years after a decision section is written, when requirements change and a developer asks "can we change this?", the section answers three questions: why was this done this way, what would change if we changed it, and what alternatives exist that were already evaluated.

Without this, the reasoning evaporates with the people who held it. With it, it becomes institutional memory that persists regardless of team turnover.

**A concrete decision section example:**

```markdown
## Decision: RS256 for JWT Signing

**Context:**
The authentication system requires JWT tokens. We must choose between
symmetric (HS256) and asymmetric (RS256) signing. The PRD requires that
the notification service validate tokens independently without sharing
secrets with the auth service.

**Decision:**
Use RS256 (asymmetric) signing. The auth service holds the private key
for signing. All other services receive only the public key for validation.

**Alternatives considered:**
- HS256 (symmetric): Simpler to implement, but requires the shared secret
 to be distributed to all validating services — a security risk that
 violates the principle of least privilege.
- Opaque tokens with introspection: Would require a network call to the
 auth service for every token validation, adding latency and a dependency
 that would become a single point of failure.

**Consequences:**
+ Services can validate tokens independently without calling the auth service
+ The private key is held in a single location, simplifying rotation
+ The public key can be distributed safely via a JWKS endpoint
- RS256 operations are slightly slower than HS256 (negligible at expected scale)
- Key rotation requires coordinating public key distribution to all services
```

This section, embedded in `architecture.md`, will be read by every developer who touches authentication, by security auditors, and by architects evaluating change requests months from now. Each reading saves time and prevents mistakes — and when the Keycloak migration happens, this section is updated to reflect the new decision rather than a new file being created alongside the old one.

---

## Creating Epics and Stories

After the architecture document is complete, the PM agent (John) breaks the PRD into epics and stories. This sequencing is critical — technically-informed stories are more precise, more implementable, and require fewer mid-story clarifications than stories created before architecture.

**Command:** `bmad-create-epics-and-stories`
**Agent:** John (Product Manager)
**Output:** Epic files in `_bmad-output/planning-artifacts/epics/`

**Epics** are large, coherent units of work that deliver meaningful business value. "User Authentication," "Payment Integration," "Reporting Dashboard," "Admin Console" are all epics. An epic is the unit at which a product manager tracks progress and a stakeholder understands what is being built. It is also the unit at which retrospectives are conducted.

A well-formed epic has:

- A clear name that describes the business capability it delivers
- A defined scope that a product manager can explain to a stakeholder in one sentence
- A set of stories that, when all complete, fully deliver the epic's capability
- Clear dependencies on other epics (which must be completed first)

**Stories** are the atomic units of implementation — individual, bounded, testable pieces of work. A well-formed story can be implemented in a single focused session (typically half a day to two days of focused work) and produces a testable increment of the epic's capability.

The INVEST criteria, adapted for BMad's context:

- **Independent:** The story can be started without depending on an unfinished story. Dependencies are explicitly identified, not assumed.
- **Valuable:** The story delivers something meaningful — not pure technical scaffolding that produces no visible behaviour. If a story produces something a stakeholder can verify, it is valuable.
- **Estimable:** The story is specific enough that a developer can estimate its complexity. Vague stories cannot be estimated.
- **Small:** The story is bounded enough to be completed in a single session without unexpected scope expansion.
- **Testable:** The story has acceptance criteria that are verifiable. "The feature works correctly" is not testable. "Given a valid refresh token, POST /auth/refresh returns a new access token within 200ms with HTTP 200" is testable.

When John creates stories after architecture, each story references specific components from the architecture document — specific services, specific APIs, specific data models. This precision is what makes the story self-contained and implementable without requiring the developer to make architectural decisions.

---

> **Don't skip this:** The Implementation Readiness Check (`bmad-check-implementation-readiness`) is the highest-leverage hour in Phase 3. A FAIL result found here costs an hour to fix. The same problem discovered mid-sprint costs days.

## The Implementation Readiness Check

Before Phase 4 begins, BMad provides a formal gate check that validates cohesion across all planning documents.

**Command:** `bmad-check-implementation-readiness`
**Agent:** Winston (Architect)
**Output:** PASS / CONCERNS / FAIL with detailed findings

The readiness check validates:

- **PRD coverage:** Is every PRD requirement addressed by at least one story? Are there requirements with no corresponding implementation plan?
- **Architecture consistency:** Do any stories reference components or patterns that contradict the architecture document? Are there stories that implicitly require architectural decisions that haven't been made?
- **Story completeness:** Are all stories specific enough to implement? Do they have clear acceptance criteria? Are dependencies correctly identified?
- **Cross-story coherence:** Are there stories that, if implemented as written, would produce conflicting behaviour? Are interface contracts between stories consistent?

A PASS means the planning is coherent and implementation can begin with confidence. CONCERNS means implementation can begin but specific issues should be addressed early. FAIL means the planning has gaps that will cause problems in implementation and should be resolved before coding starts.

The readiness check is optional, but strongly recommended, particularly for projects above Quick Flow complexity. The cost of running it — typically an hour — is far less than the cost of discovering a planning gap mid-sprint.



## The Architect's Toolkit in Phase 3

Phase 3 is where architectural thinking produces its most concentrated value. Winston (the Architect agent) brings a specific set of tools to each architecture session, and understanding them helps you get more out of the process.

**Constraint propagation:** Winston reads the PRD's NFR requirements and traces their implications through every layer of the architecture. A P99 latency requirement of 200ms implies synchronous API endpoints. A synchronous endpoint calling an external service implies circuit breakers and timeouts. Circuit breakers imply fallback logic. Fallback logic implies different data consistency guarantees. Winston surfaces this chain before implementation begins, not after the first load test.

**Interface-first design:** Service and component boundaries are defined by their interfaces — what they accept and what they return — before their internals are specified. This allows parallel implementation without coupling and makes contract testing straightforward. Winston produces interface definitions (API contracts, service interfaces, event schemas) as first-class outputs of the architecture session.

**Failure mode analysis:** For each architectural decision, Winston asks: what breaks first? What happens when this external service is unavailable? What happens when this database query takes 10× its expected time? What happens when the message queue fills up? The answers shape retry strategies, circuit breaker thresholds, graceful degradation patterns, and monitoring requirements.

**Technology selection justification:** Every technology choice in the architecture document includes the alternatives that were considered. This prevents the most common failure mode of post-hoc rationalisation — the architecture document that says "we chose X because it's better" without specifying better than what, or better for whom, or at what trade-off.

## Solutioning for Teams vs. Solo Developers

The Solutioning phase looks different depending on whether you are working alone or in a team.

**For solo developers**, the value of Phase 3 is primarily in externalising decisions. When you are the architect, the product manager, and the developer, it is easy to keep decisions in your head — but decisions kept in your head are invisible to future you, and future you will ask "why did I do this?" just as often as a new team member would. Writing the architecture document forces the decisions out of your head and into a persistent record. The exercise of explaining to Winston why you made a particular choice often surfaces better alternatives — the act of articulation is itself a quality check.

**For teams**, Phase 3 serves a coordination function as well as a design function. The architecture document is the shared technical contract that all developers work from. Without it, each developer independently interprets the PRD and makes different architectural decisions — producing a codebase that is internally inconsistent even when each individual component is technically correct. With it, each developer implements against the same contract, and the codebase has coherent patterns throughout.

**For distributed teams**, the architecture document is particularly critical because the informal coordination that happens in a co-located team — the architect walking over to a developer's desk to clarify a boundary — does not happen naturally. The architecture document substitutes for that informal coordination, and its completeness needs to be higher than it would be for a co-located team.

## From Architecture to Stories: The Translation

The transition from architecture to epics and stories is the most technically consequential step in Phase 3. Stories that are written by someone who deeply understands the architecture are qualitatively different from stories written before architectural decisions are made.

**Architecturally naive stories** describe features in terms of user-visible behaviour without specifying the technical implementation. "Users can reset their password" is a complete user story in the traditional sense. It is an incomplete implementation specification. The developer who receives it must independently decide: which endpoint, which service, which token strategy, which email library, which retry policy, which error format.

**Architecturally informed stories** — produced after the architecture document is complete — specify all of those decisions because the architecture document has already made them. The story says: "implement `POST /auth/password-reset` endpoint in `AuthResource.java`, calling `PasswordResetService.initiateReset()` via CDI injection, generating a 32-byte random token stored in `password_reset_tokens` table with 24-hour expiry, sending email via `NotificationService.sendPasswordReset()`, returning HTTP 202 on success and RFC 7807 error body on validation failure." Every element of that specification comes directly from the architecture document.

The productivity improvement from architecturally informed stories is measurable: fewer mid-story clarifications, fewer implementation decisions that need to be revisited, fewer code review findings about convention violations. The investment in Phase 3 pays dividends in every subsequent story.

## Architecture Debt and How to Avoid It

Technical debt is usually discussed in terms of code quality — the shortcuts and workarounds that accumulate in implementation and make the codebase harder to change. Architecture debt is less often discussed but more expensive: the architectural decisions that were not made explicitly, resulting in an implicit architecture that nobody designed and nobody fully understands.

Architecture debt typically accumulates in three ways in projects without Phase 3:

**Default architecture:** Developers make architectural decisions by choosing the most familiar approach, the approach their last project used, or the approach they read about recently. These decisions are not wrong — they are often reasonable — but they are independent. One developer uses the repository pattern. Another uses active record. A third uses raw SQL. The codebase is now three architectures in one.

**Emergent architecture:** The architecture that emerges from a series of implementation decisions is rarely the architecture anyone would have designed. It reflects the order in which features were implemented, the availability of third-party libraries at the time, and the individual preferences of the developers involved. It is coherent to nobody.

**Deferred architecture:** Architectural decisions are explicitly deferred — "we'll figure that out when we need it" — until the codebase is large enough that making the right decision requires a rewrite rather than a refactor.

BMad's Phase 3 prevents all three forms of architecture debt by requiring architectural decisions to be made explicitly, recorded permanently, and applied consistently before implementation begins. The architecture document is not documentation about an architecture that emerged. It is the specification of an architecture that is about to be built.
