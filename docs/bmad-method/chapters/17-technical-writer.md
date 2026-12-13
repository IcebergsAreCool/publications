# Chapter 17: Paige the Technical Writer — Documentation as a First-Class Concern

Documentation fails for structural reasons that goodwill cannot fix: it is written too late, by people with the wrong expertise, against no quality standard, and with no mechanism for detecting drift from reality. Paige exists to address all four failure modes simultaneously. Every one of Paige's capabilities is covered — from project documentation and diagram generation to documentation validation and standards enforcement.

## Why Documentation Has a Dedicated Agent

Most development frameworks treat documentation as an afterthought — something you write when the feature is done, if you write it at all. BMad takes the opposite position. Documentation is a deliverable, not a byproduct. It is how knowledge about a system survives beyond the people who built it, how new team members get up to speed without asking the same questions repeatedly, and how future developers understand not just *what* the code does but *why* it was built the way it was.

Paige, the Technical Writer agent, is BMad's answer to this challenge. She is not a word processor that reformats your notes. She is a domain-expert collaborator who produces, validates, and maintains technical documentation at the same level of quality and structure that the other BMad agents apply to requirements, architecture, and code.

**Invoke Paige with:** `bmad-agent-tech-writer`

Paige's menu trigger system is conversational rather than workflow-driven — most of her tasks take a description alongside the trigger code, letting you give her the context she needs in one step.

---

## Paige's Six Capabilities

Paige's menu provides six triggers, each addressing a distinct documentation task:

| Trigger | Task | What to provide |
|---|---|---|
| `DP` | Document the project | *(no arguments — scans project automatically)* |
| `WD` | Write a document | Description of the document to write |
| `US` | Update standards | Preferences or conventions to add to standards |
| `MG` | Generate a Mermaid diagram | Diagram description and type |
| `VD` | Validate a document | Document to validate and focus areas |
| `EC` | Explain a concept | Concept name to explain |

---

## DP — Document Project

The Document Project trigger is the most foundational task in Paige's toolkit, and the most important one for a brownfield project. It scans your entire codebase and produces structured documentation in your `docs/` folder that captures the actual current state of the system — not what it was supposed to be, but what it is.

**Invoke:**
```
bmad-tech-writer
> DP
```

*(This is the same workflow as `bmad-document-project`, accessible here through Paige's menu.)*

**What gets produced in `docs/`:**

- `index.md` — master documentation index with links to all sections
- Business intent and rationale — why the system exists and what problems it solves
- Business rules — constraints and logic embedded in the code
- Architecture overview — the layers, components, and their relationships
- API surface — endpoints, contracts, and integration points
- Data model — key entities and their relationships
- Test approach — what is tested and how
- Known technical debt — issues documented for future attention

This documentation becomes the foundation that every subsequent BMad agent reads when working on the project. Winston reads it to understand existing architecture before proposing changes. Amelia reads it to understand conventions before implementing a story. John reads it to understand the current system when writing requirements for new features.

**Keeping it current:** Paige's documentation is a living artifact. It should be re-run whenever a significant part of the system changes — after a refactor, after a major new epic is complete, or whenever agents start making decisions that suggest they have outdated context about the system.

---

## WD — Write Document

The Write Document trigger is Paige's most flexible capability. You describe what you need, and she produces it — drawing on the project's existing documentation, architecture, and codebase for accuracy.

**Invoke:**
```
bmad-tech-writer
> WD Write a deployment guide for our Quarkus service on Kubernetes
```

```
bmad-tech-writer
> WD Write an API reference for the /users endpoints including 
 all request/response schemas and error codes
```

```
bmad-tech-writer
> WD Write a developer onboarding guide for a new backend 
 engineer joining the team
```

Paige applies professional technical writing standards: clear structure, appropriate heading hierarchy, consistent terminology, and content calibrated to the specified audience. She does not pad or speculate — if a fact is not verifiable from the project context, she flags it rather than inventing it.

**Document types Paige writes well:**

- **Deployment and operations guides** — step-by-step runbooks for deploying, configuring, and operating the system
- **API references** — endpoint documentation with request/response schemas, authentication requirements, and error codes
- **Developer onboarding guides** — how to set up a local development environment, how the codebase is organised, what conventions to follow
- **Architecture decision summaries** — human-readable explanations of the decision sections in `architecture.md` for stakeholders who don't read raw technical documents
- **Feature documentation** — user-facing explanations of how features work
- **Release notes** — structured summaries of changes in a release
- **Integration guides** — how to connect to or integrate with the system from the outside

**Example output — Quarkus deployment guide excerpt:**

```markdown
# Deployment Guide — User Management Service

## Prerequisites
- Kubernetes 1.27+ cluster with Helm 3
- Keycloak instance accessible from the cluster (see *JWT Signing Decision* in `architecture.md`)
- PostgreSQL 15 database provisioned (managed or self-hosted)
- Vault instance for JWT key management (see *JWT Signing Decision* in `architecture.md`)

## Configuration

### Environment Variables
| Variable | Description | Example |
|---|---|---|
| `DB_URL` | JDBC URL for PostgreSQL | `jdbc:postgresql://db:5432/userdb` |
| `OIDC_AUTH_SERVER_URL` | Keycloak realm URL | `https://auth.example.com/realms/myapp` |
| `VAULT_URL` | HashiCorp Vault address | `https://vault.internal:8200` |

## Deployment Steps

1. Add the Helm repository:
 `helm repo add myapp https://charts.example.com`

2. Create the namespace:
 `kubectl create namespace user-service`
...
```

---

## US — Update Standards

The Update Standards trigger lets you extend the project's documentation conventions — the rules Paige applies to all documentation she writes. This is how you encode house style, terminology preferences, or structural conventions that should be consistent across all documents.

**Invoke:**
```
bmad-tech-writer
> US Always use "user" not "customer" in API documentation. 
 Use RFC 7807 Problem Details format when documenting error responses.
 All code examples should use our internal package names, not generic placeholders.
```

Standards updates are stored in the project's documentation guidelines and applied automatically in future `WD` and `VD` tasks. Think of it as updating Paige's internal style guide for your project — the equivalent of updating `project-context.md` for the developer agent, but for documentation rather than code.

**Common things to standardise:**

- Terminology (which words to use consistently, which to avoid)
- Heading structure for specific document types
- Code example conventions (language, format, annotation style)
- Error documentation format
- Audience assumptions (expert, intermediate, beginner)
- Links and cross-reference style

---

## MG — Generate Mermaid Diagram

The Mermaid Generate trigger produces architecture, flow, and sequence diagrams in Mermaid syntax — a text-based diagram format that renders directly in GitHub, GitLab, Notion, and most documentation tools without needing image files.

**Invoke:**
```
bmad-tech-writer
> MG Create a sequence diagram showing the authentication flow from 
 Angular login page through Keycloak to the Quarkus backend
```

```
bmad-tech-writer
> MG Create a component diagram showing the module structure 
 of the Angular frontend
```

```
bmad-tech-writer
> MG Create a flowchart for the order processing state machine: 
 draft → submitted → approved → fulfilled → completed
```

Paige generates valid Mermaid syntax that you can paste directly into your documentation or commit to a `.mmd` file. She reads the existing architecture document and codebase for accuracy — the diagram describes the system that exists, not a generalised guess.

**Diagram types Paige generates:**

| Type | Use case | Mermaid keyword |
|---|---|---|
| Sequence diagram | API call flows, authentication flows, integration sequences | `sequenceDiagram` |
| Flowchart | Decision logic, state machines, process flows | `flowchart` |
| Class diagram | Data model, entity relationships, class hierarchies | `classDiagram` |
| Entity relationship diagram | Database schema | `erDiagram` |
| Component diagram | Architecture overview, module dependencies | `graph` |
| State diagram | Lifecycle states (order, ticket, session) | `stateDiagram-v2` |

**Example output — authentication sequence:**

```mermaid
sequenceDiagram
 actor User
 participant Angular as Angular Frontend
 participant Keycloak
 participant Quarkus as Quarkus Backend

 User->>Angular: Click Login
 Angular->>Keycloak: Redirect to /auth (OIDC)
 Keycloak->>User: Display login form
 User->>Keycloak: Submit credentials
 Keycloak->>Angular: Redirect with auth code
 Angular->>Keycloak: Exchange code for tokens
 Keycloak->>Angular: Access token + refresh token
 Angular->>Quarkus: API request with Bearer token
 Quarkus->>Keycloak: Validate token (JWKS)
 Keycloak->>Quarkus: Token valid
 Quarkus->>Angular: API response
```

This diagram can be embedded directly in the architecture document, the API reference, or the developer onboarding guide — and because it is text, it lives in version control alongside the code it describes.

---

## VD — Validate Document

The Validate Document trigger runs a critical review of an existing document and produces a structured findings report. Paige checks for accuracy, completeness, clarity, and consistency with the project's current state.

**Invoke:**
```
bmad-tech-writer
> VD Check architecture.md for accuracy against the current codebase. 
 Focus on whether the described patterns match what is implemented.
```

```
bmad-tech-writer
> VD Review the API reference for /auth endpoints. 
 Verify all response codes are documented and match the implementation.
```

```
bmad-tech-writer
> VD Validate the developer onboarding guide for a new joiner. 
 Check that all steps are still accurate and nothing is missing.
```

**What Paige looks for in validation:**

- **Accuracy against source** — Does the document describe what the code does, or what it used to do?
- **Completeness** — Are there undocumented endpoints, parameters, error codes, or behaviours?
- **Internal consistency** — Does the document contradict itself or use inconsistent terminology?
- **Standards compliance** — Does the document follow the project's documentation standards (as set by `US`)?
- **Audience fit** — Is the level of detail and assumed knowledge appropriate for the intended reader?
- **Broken references** — Do all internal links and cross-references resolve to something that still exists?

Validation is most valuable after implementation sprints — running `VD` on the architecture document after completing an epic ensures the documentation stays in sync with what was built, catching the drift that accumulates when developers change code without updating the docs.

---

## EC — Explain Concept

The Explain Concept trigger produces a clear, accurate explanation of a technical or domain concept, calibrated to an appropriate level of detail. This is Paige at her most educational — turning jargon into comprehension.

**Invoke:**
```
bmad-tech-writer
> EC Explain how Quarkus CDI dependency injection works and how 
 it differs from Spring's approach
```

```
bmad-tech-writer
> EC Explain the OIDC authorization code flow and how it applies 
 to our Keycloak integration
```

```
bmad-tech-writer
> EC Explain how architectural decisions are documented in our architecture.md
 and why we use decision sections rather than separate files
```

Paige contextualises her explanations to the project when relevant. An explanation of OIDC is anchored in how *this specific system* uses Keycloak, not just a generic OAuth tutorial. An explanation of CDI includes the specific patterns from the project context, not just textbook examples.

**When EC is useful:**

- **Onboarding new team members** — Generate explanations of the concepts they will encounter daily
- **Stakeholder communication** — Produce a plain-language explanation of a technical decision for a non-technical audience
- **PRD and story context** — Add brief concept explanations to planning documents when requirements reference domain-specific terminology that developers may not know
- **Decision section rationale** — Expand a decision section in `architecture.md` with a fuller explanation of the technology choices for future readers

---

## Where Paige Fits in the BMad Workflow

Paige is relevant at every phase of a project, but her contributions are most concentrated at specific moments:

| Phase / Moment | Paige's Role |
|---|---|
| **Brownfield onboarding** | `DP` — Document the existing project before any new work begins |
| **Phase 3 — After architecture** | `WD` — Write architecture documentation in prose; `MG` — generate diagrams for the architecture document |
| **Phase 3 — Decision review** | `EC` — Expand decision sections in `architecture.md` with fuller explanations of the technology choices |
| **Phase 4 — After each epic** | `VD` — Validate that architecture and API docs still match what was built |
| **Phase 4 — After implementation** | `WD` — Write deployment guide, API reference, release notes |
| **Any phase** | `MG` — Generate or update diagrams whenever the system structure changes |
| **Ongoing** | `US` — Refine documentation standards as conventions evolve |
| **New team member joins** | `WD` — Write or refresh the developer onboarding guide |

## The Documentation Debt Problem — and How Paige Prevents It

Every project accumulates documentation debt. It starts with a README that's accurate in week one and increasingly unreliable by month six. It grows with every refactor that doesn't update the architecture doc, every new endpoint that doesn't make it into the API reference, every decision that gets made verbally and never written down.

Documentation debt is invisible until it isn't. The moment it becomes visible is when a new developer spends a day trying to understand a system behaviour that could have been explained in a paragraph, or when an incident is mishandled because the runbook describes a deployment process that changed three sprints ago.

Paige prevents this through two mechanisms. First, regular `VD` runs after each epic keep documentation honest — drift is caught within a sprint rather than accumulating for months. Second, the `DP` workflow produces documentation that is anchored in the code rather than in memory, meaning it cannot be made outdated by refactoring without the refactoring also being visible.

The general discipline is simple: treat Paige's outputs like test results. If `VD` returns findings, fix them before the next epic begins. Keep the documentation green the same way you keep the test suite green.

---

## Paige and the Project Context

Like all BMad agents, Paige reads and respects `project-context.md`. For documentation work, the relevant entries are:

- Terminology preferences (use "user" not "customer"; "endpoint" not "route")
- Audience assumptions for different document types
- Documentation structure conventions (e.g., every API endpoint doc must include an example request and response)
- Which diagrams are maintained and in which format

You can add documentation-specific conventions to the project context at any time, or use Paige's own `US` trigger to maintain a separate documentation standards file. Both approaches ensure consistency across every document Paige produces — and across every developer who writes documentation manually.



## Why Documentation Fails and How Paige Fixes It

Documentation fails for predictable reasons that have nothing to do with the intelligence or goodwill of the people involved. Understanding the failure modes makes it clear why Paige's integration into the BMad workflow addresses them structurally rather than culturally.

**Failure mode 1: Documentation is written after the fact.** When documentation is written after implementation, the writer is reconstructing their mental model of how the system works from the code and their memory. This reconstruction is imperfect — the decisions that seemed obvious during implementation are not obvious six months later, and the reasons for non-obvious choices are often forgotten. Paige's integration in the brownfield path (`DP` — Document Project) and in the retrospective path (`VD` — Validate Document) produces documentation while knowledge is fresh and while the architecture document still accurately describes what exists.

**Failure mode 2: Documentation drifts from reality.** Code changes; documentation does not. The gap between the two grows with every sprint. The Validate Document workflow (`VD`) runs periodically to detect and report drift — flagging sections of documentation that describe behaviour the code no longer exhibits, and sections of code that have no corresponding documentation. Without this periodic validation, drift is only noticed when it causes confusion or an incident.

**Failure mode 3: Documentation is written by people with the wrong expertise.** Developers who understand the code often cannot write documentation that non-technical stakeholders can use. Technical writers who can produce clear prose often do not understand the system well enough to write accurately. Paige occupies the intersection: she understands the code (by reading the architecture document and project context), the architecture decisions (from `architecture.md`), and the documentation standards (from the `US` trigger). She can produce accurate, clear documentation that neither a pure developer nor a pure writer could produce alone.

**Failure mode 4: Documentation has no quality gate.** Code has code review. Architecture has the readiness check. Documentation typically has nothing — it is written, committed, and never formally reviewed for accuracy or completeness. The Validate Document workflow provides this quality gate, producing structured findings that can be addressed before documentation is published.

## The Documentation Debt Problem

Documentation debt accumulates in the same way technical debt does, and it is addressed the same way: deliberately, incrementally, before it becomes a crisis.

A project that ships documentation debt — documentation that is incomplete, inaccurate, or missing — imposes costs on every developer who joins the project after the fact, every stakeholder who tries to understand what was built, and every external integrator who needs to understand the API. These costs are often invisible because they are distributed — each developer who spends an extra hour understanding an undocumented system does not attribute that hour to "documentation debt," but it is nonetheless a cost of that debt.

The preventive approach — running `VD` after each epic to validate documentation against the current state of the code — is dramatically cheaper than the remediation approach — dedicating a sprint to documentation cleanup when the debt has become blocking. But the preventive approach requires making documentation review a non-optional part of the sprint workflow, which requires organisational commitment.

Teams that use BMad consistently report that Paige's integration makes this commitment easier to maintain: the cognitive overhead of documentation is far lower when an agent handles the generation and validation, leaving the developer's role as reviewer and corrector rather than author.

## Mermaid Diagrams: The Complete Palette

Paige's Mermaid generation capability covers six diagram types, each suited to different aspects of system documentation. Understanding when to use each type prevents the common mistake of using sequence diagrams for everything:

**Sequence diagrams** (`sequenceDiagram`) model time-ordered message exchanges between components. They are the right choice for: API call flows, authentication sequences, event-driven message flows, and any scenario where the order of interactions is the point of the diagram. They are the wrong choice for: showing which components exist in the system, showing data relationships, or showing decision trees.

**Flowcharts** (`flowchart`) model decision logic, process flows, and state transitions. They are the right choice for: business rules, error handling logic, request routing, and conditional workflows. They are the wrong choice for: showing component relationships or message timing.

**Class diagrams** (`classDiagram`) model data structures and their relationships. They are the right choice for: domain models, API schema relationships, and any scenario where the data structure is the point of the diagram. They are the wrong choice for: showing how components communicate.

**State diagrams** (`stateDiagram`) model entity lifecycle — the states an entity passes through and the transitions between them. They are the right choice for: order state machines, user onboarding flows, document approval workflows, and any entity that has a defined lifecycle. They are the wrong choice for: showing data structure or component communication.

**Entity-Relationship diagrams** (`erDiagram`) model database schemas. They are the right choice for: documenting the database schema and explaining the relationships between tables. They are the wrong choice for: anything outside the database layer.

**Component diagrams** (using `graph` or `C4` syntax) model system structure at the component level. They are the right choice for: showing which services exist, which depend on which, and how the system decomposes. They are the wrong choice for: showing message timing or data structures.

A complete system documentation set typically includes at least one diagram of each relevant type: a component diagram showing the system structure, sequence diagrams for the key workflows, an ER diagram for the data model, and state diagrams for the key entity lifecycles.

## Documentation Standards as Institutional Memory

> **Tip:** The `US` trigger is the most underused capability in Paige's toolkit. Every time the team agrees on a new documentation convention — a new required section, a new terminology definition, a new audience calibration — encode it with `US`. It persists across all future documentation sessions automatically.

The `US` (Update Standards) trigger deserves more attention than it typically receives. It allows teams to encode documentation standards — the conventions for how documentation should be written, structured, and formatted in this specific project — into Paige's operating model.

Documentation standards that are worth encoding:

**Terminology standards:** If your product uses domain-specific terms that have specific meanings different from everyday usage ("account" might mean a customer account, a financial account, or an IAM account depending on context), the documentation standards should define each term and its correct usage. Paige will apply these definitions consistently across all generated documentation.

**Audience calibration:** The standards can specify who the primary audience for each type of documentation is — API documentation is for external integrators, deployment guides are for DevOps engineers, architecture documents are for developers. Paige adjusts her language and level of technical detail based on the specified audience.

**Template requirements:** If your organisation has required sections for certain document types — a security considerations section in all architecture documents, a prerequisites section in all deployment guides — these can be encoded in the standards so Paige includes them by default.

**Review and approval workflow:** The standards can document the review process for each documentation type — who reviews deployment guides, who approves API documentation before publication. This does not automate the review process, but it ensures that documentation includes the correct routing information and that Paige's `VD` validation checks for the presence of required approval metadata.

Over time, the documentation standards file becomes the institutional memory of how this project communicates about itself. New team members who read the standards file understand not just what the documentation says but why it is structured the way it is.
