# Chapter 6: Phase 2 — Planning (Defining What to Build)

Phase 2 is where requirements become a formal contract between the business and the development team. The PRD it produces is the most important document in any BMad project — every downstream phase builds on it. PRD creation, validation, and updating are covered in detail, along with what makes a requirement architecturally sufficient and how the UX design fits into the planning phase.

## The Planning Phase and Why It Is Not Optional

Phase 2 is required for the BMad Method and Enterprise tracks. This is not an arbitrary rule — it reflects a hard lesson from software development experience: you cannot build a coherent system without a coherent specification of what the system should do.

The planning phase's primary output is the Product Requirements Document. Everything else in a BMad project — the architecture, the epics, the stories, the implementation — is downstream of the PRD. A sharp PRD produces sharp architecture, which produces well-scoped stories, which produce clean implementations. A vague PRD produces a chain of guesswork that compounds at each phase until the final product does not match anyone's expectations.

The PM agent (John) exists specifically to prevent vague PRDs. His job is not to write requirements for you — it is to make it hard for you to produce bad ones.

---

## The Product Requirements Document

The PRD is the central document of a BMad project. It answers two fundamental questions: *What should we build?* and *For whom?*

These sound simple. They are not. "What should we build?" requires understanding users well enough to know what they need — not what they say they want, not what the product manager thinks would be cool, but what will solve a real problem in their real context. "For whom?" requires being specific enough that the answer shapes decisions — not "enterprise customers" but "compliance officers at financial institutions with 200–2,000 employees who need to produce audit-ready reports without relying on the IT department."

The PRD captures:

- **User goals** — what users are trying to accomplish, expressed in terms of outcomes rather than features
- **Functional requirements** — what the system must do, at a level of specificity sufficient for architecture decisions
- **Non-functional requirements** — performance budgets, security constraints, scalability targets, accessibility requirements, compliance obligations
- **Constraints** — technical constraints (existing systems it must integrate with), business constraints (timeline, budget, team size), regulatory constraints (data residency, compliance frameworks)
- **Success criteria** — how you will know the product has succeeded, expressed in measurable terms where possible
- **Out of scope** — explicit statements of what will not be built, to prevent scope creep and misaligned expectations

The `.memlog.md` produced alongside `PRD.md` captures every significant decision made during PRD creation — the options considered, the reasoning behind the choice, and any deferred decisions that will need to be revisited. This memory log is valuable both as institutional memory and as audit trail.

**Command:** `bmad-prd`
**Output:** `PRD.md`, `addendum.md`, `.memlog.md`

---

> **Quality test:** Before moving to Phase 3, ask: could Winston design the system's service boundaries, data model, and security approach solely from what is written in the PRD? If any of those three dimensions requires an assumption not in the document, the PRD is not ready.

## What Makes a PRD Good Enough for Architecture

One of the most common Phase 2 failures is a PRD that is technically complete — it has all the right sections filled in — but is not good enough to make architectural decisions from. A PRD can be structurally complete and practically insufficient.

The test for architectural sufficiency is specific: could Winston (the Architect) design the system's service boundaries, data model, and security approach solely from what is written in the PRD? If any of those three dimensions requires an assumption not in the document, the PRD is not ready for Phase 3.

**Functional requirements are architecturally sufficient when** they specify behaviour at the API level (what endpoints exist, what they accept, what they return) rather than at the UI level (what the user clicks). "Users can reset their password" is a UI-level requirement. "The system must expose a password reset flow that accepts an email address, validates it against the user database, sends a time-limited reset link, and validates the token before allowing password update" is an architectural requirement.

**Non-functional requirements are architecturally sufficient when** they are measurable. "The system must be fast" is not measurable. "API responses must return within 200ms at the 99th percentile under 500 concurrent users" is. "The system must be secure" is not measurable. "All endpoints must require JWT authentication; the token must be validated against the JWKS endpoint on every request; failed authentication must return HTTP 401 with an RFC 7807 body" is.

**Integration requirements are architecturally sufficient when** they name the specific systems, describe the protocols, and characterise the constraints. "The system integrates with Salesforce" is insufficient. "The system synchronises contact records with Salesforce CRM via REST API v52.0, bidirectionally, with a maximum sync latency of 30 seconds, and must handle the case where the Salesforce API is temporarily unavailable without data loss" is architecturally sufficient.

When the PRD falls short on these dimensions, the Validate intent surfaces the gaps explicitly before architecture begins.

---

## The Three PRD Intents

The `bmad-prd` skill is a single command with three distinct intents. State your intent when invoking it, or the agent will ask:

**Create — Starting from Scratch**

The Create intent initiates a full coached discovery session. John guides you through the discovery process with structured questions, pushing back on vague answers, surfacing implicit assumptions, and ensuring every dimension of the product is explicitly addressed before the PRD is considered complete.

The discovery process typically covers: who the primary and secondary user types are, what they are currently doing to solve the problem, what a successful outcome looks like for each user type, what the minimum viable feature set is vs. the full vision, what the system must integrate with, what performance and security requirements apply, and what "done" means in measurable terms.

You emerge from a Create session with a PRD you can stand behind — not one you feel vaguely uncomfortable about but accepted because the session was running long.

**Update — Reconciling Change**

The Update intent accepts an existing PRD and a change signal — a new stakeholder requirement, a pivot in direction, a discovered constraint, a decision to descope a feature — and reconciles the change against the existing document.

The critical behaviour of the Update intent is conflict surfacing. Before applying any change, John identifies all the places in the existing PRD where the change creates a conflict or inconsistency. A requirement that was previously in scope may now be out of scope. A constraint that was assumed may now be violated by the change. A success criterion may no longer be achievable given the new direction.

These conflicts are presented explicitly so they can be resolved intentionally — not swept under the rug or ignored until they surface as bugs or architecture problems in Phase 3.

**Validate — Quality Gate**

The Validate intent accepts a finished PRD and critiques it against a structured checklist of requirements quality criteria. The output is a `validation-report.html` and `validation-report.md` with findings categorized by severity.

The checklist covers: completeness (are all dimensions of the product addressed?), precision (are requirements specific enough to make architecture decisions?), testability (are success criteria measurable?), consistency (are there internal contradictions?), scope clarity (is the boundary between in-scope and out-of-scope unambiguous?), and feasibility (do the requirements imply anything technically impossible?).

Using Validate before moving to Phase 3 is strongly recommended. The cost of a gap found in the PRD by the Validate workflow is an hour of revision. The cost of the same gap found during architecture is a day of rework. Found during implementation, it is a sprint.

---

## UX Design: Specifying the Interface Before Building It

If your project has a user interface, the UX Designer agent (Sally) can create a UX specification as an additional Phase 2 output. This is optional but strongly recommended for any product with customer-facing UI.

The UX spec is not a design file — it is a written specification that captures user flows, interaction patterns, component states, and design principles. It answers questions like: what happens when the user first lands on the page, what is the happy path through the most critical workflow, what states does each key component need to handle, and what are the accessibility and responsive design requirements.

**Why this matters:** Without a UX spec, interface decisions get made implicitly by the first developer who implements each screen. Those decisions reflect technical convenience and personal preference, not user research and design intent. They are expensive to reverse once users have seen them. A UX spec — even a lightweight written one — ensures that interface decisions are made deliberately and can be reviewed by stakeholders before a line of frontend code is written.

**Command:** `bmad-ux`
**Output:** `ux-spec.md`

The UX spec feeds into Phase 3 alongside the PRD. Winston (the Architect) reads it when designing the component architecture and API contracts, ensuring the technical design supports the intended user experience rather than constraining it.

---

## The Phase 2 Completion Checklist

Before moving to Phase 3, verify that Phase 2 is complete:

| Checkpoint | What to Verify |
|---|---|
| PRD created | `PRD.md` exists in `_bmad-output/planning-artifacts/` |
| PRD validated | Validation report has been reviewed; HIGH/MEDIUM findings addressed or explicitly deferred in `.memlog.md` |
| User types defined | At least one primary user type described with enough specificity to make design decisions |
| NFRs measurable | Performance, security, and scalability requirements are stated with measurable criteria, not adjectives |
| Integration constraints captured | All systems the product must integrate with are named and characterised |
| Out of scope explicit | At least one explicit "not in scope for this release" statement is present |
| UX spec (if applicable) | Created and reviewed by someone who represents the user perspective |
| `.memlog.md` reviewed | Deferred decisions are acknowledged and their impact on later phases is understood |

This checklist is a practical minimum. `bmad-help` will also assess Phase 2 readiness when asked, and the Implementation Readiness Check (Phase 3) will catch gaps that slipped through.

---

## The Document Flow: Why Strong Plans Produce Strong Systems

The output of Phase 2 is not just a requirements document — it is the foundation on which every subsequent phase builds. Understanding this cascade is important for understanding why the planning investment pays off.

A **strong PRD** tells Winston (the Architect) exactly what the system must do, what performance it must achieve, what it must integrate with, and what the security and compliance requirements are. He can make architectural decisions that are informed by requirements rather than guesses.

A **weak PRD** leaves gaps. Winston fills those gaps with his best judgement. His judgement is often good — but it is not the same as the product manager's informed knowledge of user needs, and it is not the same as the stakeholder's understanding of business constraints. Gaps in requirements become gaps in architecture.

A **strong architecture** (produced from a strong PRD) tells John (PM agent) the exact components, APIs, and data models that will be built. When he creates epics and stories, they are technically informed — each story references real components, not abstract concepts.

A **weak architecture** leaves technical ambiguity in the stories. Amelia (Developer) fills those gaps with her best judgement during implementation. Sometimes she is right. Sometimes she builds the wrong thing and it has to be rebuilt.

The cascade from strong PRD → strong architecture → strong stories → clean implementation is the central value proposition of BMad's four-phase structure. Each strong phase multiplies the effect of the next. Each weak phase multiplies the cost of the next.

---



## The Product Requirements Document

The PRD is the central document of a BMad project. It answers two fundamental questions: *What should we build?* and *For whom?*

These sound simple. They are not. "What should we build?" requires understanding users well enough to know what they need — not what they say they want, not what the product manager thinks would be cool, but what will solve a real problem in their real context. "For whom?" requires being specific enough that the answer shapes decisions — not "enterprise customers" but "compliance officers at financial institutions with 200–2,000 employees who need to produce audit-ready reports without relying on the IT department."

The PRD captures:

- **User goals** — what users are trying to accomplish, expressed in terms of outcomes rather than features
- **Functional requirements** — what the system must do, at a level of specificity sufficient for architecture decisions
- **Non-functional requirements** — performance budgets, security constraints, scalability targets, accessibility requirements, compliance obligations
- **Constraints** — technical constraints (existing systems it must integrate with), business constraints (timeline, budget, team size), regulatory constraints (data residency, compliance frameworks)
- **Success criteria** — how you will know the product has succeeded, expressed in measurable terms where possible
- **Out of scope** — explicit statements of what will not be built, to prevent scope creep and misaligned expectations

The `.memlog.md` produced alongside `PRD.md` captures every significant decision made during PRD creation — the options considered, the reasoning behind the choice, and any deferred decisions that will need to be revisited. This memory log is valuable both as institutional memory and as audit trail.

**Command:** `bmad-prd`
**Output:** `PRD.md`, `addendum.md`, `.memlog.md`

---

## The Three PRD Intents

The `bmad-prd` skill is a single command with three distinct intents. State your intent when invoking it, or the agent will ask:

**Create — Starting from Scratch**

The Create intent initiates a full coached discovery session. John guides you through the discovery process with structured questions, pushing back on vague answers, surfacing implicit assumptions, and ensuring every dimension of the product is explicitly addressed before the PRD is considered complete.

The discovery process typically covers: who the primary and secondary user types are, what they are currently doing to solve the problem, what a successful outcome looks like for each user type, what the minimum viable feature set is vs. the full vision, what the system must integrate with, what performance and security requirements apply, and what "done" means in measurable terms.

You emerge from a Create session with a PRD you can stand behind — not one you feel vaguely uncomfortable about but accepted because the session was running long.

**Update — Reconciling Change**

The Update intent accepts an existing PRD and a change signal — a new stakeholder requirement, a pivot in direction, a discovered constraint, a decision to descope a feature — and reconciles the change against the existing document.

The critical behaviour of the Update intent is conflict surfacing. Before applying any change, John identifies all the places in the existing PRD where the change creates a conflict or inconsistency. A requirement that was previously in scope may now be out of scope. A constraint that was assumed may now be violated by the change. A success criterion may no longer be achievable given the new direction.

These conflicts are presented explicitly so they can be resolved intentionally — not swept under the rug or ignored until they surface as bugs or architecture problems in Phase 3.

**Validate — Quality Gate**

The Validate intent accepts a finished PRD and critiques it against a structured checklist of requirements quality criteria. The output is a `validation-report.html` and `validation-report.md` with findings categorized by severity.

The checklist covers: completeness (are all dimensions of the product addressed?), precision (are requirements specific enough to make architecture decisions?), testability (are success criteria measurable?), consistency (are there internal contradictions?), scope clarity (is the boundary between in-scope and out-of-scope unambiguous?), and feasibility (do the requirements imply anything technically impossible?).

Using Validate before moving to Phase 3 is strongly recommended. The cost of a gap found in the PRD by the Validate workflow is an hour of revision. The cost of the same gap found during architecture is a day of rework. Found during implementation, it is a sprint.

---

## UX Design: Specifying the Interface Before Building It

If your project has a user interface, the UX Designer agent (Sally) can create a UX specification as an additional Phase 2 output. This is optional but strongly recommended for any product with customer-facing UI.

The UX spec is not a design file — it is a written specification that captures user flows, interaction patterns, component states, and design principles. It answers questions like: what happens when the user first lands on the page, what is the happy path through the most critical workflow, what states does each key component need to handle, and what are the accessibility and responsive design requirements.

**Why this matters:** Without a UX spec, interface decisions get made implicitly by the first developer who implements each screen. Those decisions reflect technical convenience and personal preference, not user research and design intent. They are expensive to reverse once users have seen them. A UX spec — even a lightweight written one — ensures that interface decisions are made deliberately and can be reviewed by stakeholders before a line of frontend code is written.

**Command:** `bmad-ux`
**Output:** `ux-spec.md`

The UX spec feeds into Phase 3 alongside the PRD. Winston (the Architect) reads it when designing the component architecture and API contracts, ensuring the technical design supports the intended user experience rather than constraining it.

---

## The Document Flow: Why Strong Plans Produce Strong Systems

The output of Phase 2 is not just a requirements document — it is the foundation on which every subsequent phase builds. Understanding this cascade is important for understanding why the planning investment pays off.

A **strong PRD** tells Winston (the Architect) exactly what the system must do, what performance it must achieve, what it must integrate with, and what the security and compliance requirements are. He can make architectural decisions that are informed by requirements rather than guesses.

A **weak PRD** leaves gaps. Winston fills those gaps with his best judgement. His judgement is often good — but it is not the same as the product manager's informed knowledge of user needs, and it is not the same as the stakeholder's understanding of business constraints. Gaps in requirements become gaps in architecture.

A **strong architecture** (produced from a strong PRD) tells John (PM agent) the exact components, APIs, and data models that will be built. When he creates epics and stories, they are technically informed — each story references real components, not abstract concepts.

A **weak architecture** leaves technical ambiguity in the stories. Amelia (Developer) fills those gaps with her best judgement during implementation. Sometimes she is right. Sometimes she builds the wrong thing and it has to be rebuilt.

The cascade from strong PRD → strong architecture → strong stories → clean implementation is the central value proposition of BMad's four-phase structure. Each strong phase multiplies the effect of the next. Each weak phase multiplies the cost of the next.
