# Chapter 9: Brownfield Projects — Bringing BMad to Existing Codebases

The majority of real development happens on codebases that already exist. Bringing BMad to a project that was started without it means recovering the context that lives in the code, making implicit decisions explicit, and establishing the planning foundation that lets the full workflow apply to new work.

## What Is a Brownfield Project?

In software development, a *greenfield* project starts from scratch — a blank repository, a fresh schema, no legacy to contend with. A *brownfield* project is everything else: an existing codebase with history, decisions, conventions, and technical debt already baked in. This includes enterprise systems built years ago, applications migrated from one team to another, monoliths being incrementally modernized, and any project where code exists before BMad arrives.

The vast majority of real-world development happens in brownfield territory. A method that only works for new projects is a method that works for a small minority of the work that gets done. BMad is explicitly designed for both — and this chapter is about how to use it on the projects that already exist.

## The Core Challenge: Context That Was Never Written Down

On a greenfield project, BMad builds context from scratch — the PRD, the architecture document, the project context file are all created in sequence, each one informing the next. The AI agents always have complete, structured context to work from.

On a brownfield project, the context exists — but it lives in the code, in people's heads, in old Confluence pages that may be outdated, in the memory of developers who may no longer be on the team. The challenge is not creating context from nothing; it is *recovering* context from what already exists and encoding it into the format BMad agents can use.

This recovery process is the heart of the brownfield approach.

## Step 1: Install BMad into the Existing Project

Installation works the same way regardless of whether the project is new or established:

```bash
npx bmad-method install
```

Run this from your project root. The installer creates `_bmad/` and `_bmad-output/` alongside your existing code. Nothing in your existing codebase is modified. BMad coexists cleanly with whatever is already there.

When selecting modules during installation, choose **BMad Method** at a minimum. If you're working on a Java/Quarkus + Angular stack, the Test Architect (TEA) module is also worth adding.

## Step 2: Document the Project — Recovering What Exists

The single most important step for a brownfield project is running the Document Project workflow. This is what tells BMad's agents what they are working with.

**How to invoke:** Load the Analyst agent (`bmad-agent-analyst`) and use the `DP` trigger, or invoke the workflow directly:

```
bmad-document-project
```

This workflow — run by the Analyst agent (Mary) — scans your codebase and produces documentation that captures the actual current state of the system:

- The technology stack and versions in use
- The module and package structure
- The main entities, services, and their relationships
- The existing API surface (endpoints, contracts)
- The test approach and coverage patterns
- Business rules embedded in the code
- Known technical debt or outstanding issues

The output is stored in your `docs/` folder and becomes the foundation that all subsequent BMad work builds on. Think of it as the archaeology phase: before you can extend a building, you need to know what the foundations look like and where the load-bearing walls are.

> **Important:** The Document Project workflow is not a one-time operation. It should be re-run whenever the codebase undergoes significant structural changes — after a major refactor, after a dependency upgrade, or when onboarding to a part of the system that hasn't been documented yet.

## Step 3: Generate the Project Context File

With the project documented, the next step is generating the project context file — the "constitution" that tells all BMad agents how to write code that fits this specific codebase.

**Command:** `bmad-generate-project-context`

This command analyzes your codebase and the documentation produced in Step 2 to identify and encode:

| Category | What Gets Captured |
|---|---|
| **Technology stack** | Languages, frameworks, versions, build tools |
| **Code organization** | Package structure, module boundaries, layer conventions |
| **Naming conventions** | Class names, method names, file names, database column names |
| **Framework patterns** | How your stack's idioms are used (e.g., Quarkus injection style, Angular component structure) |
| **Testing conventions** | Test framework, naming patterns, what gets tested where |
| **API patterns** | Error handling, response structure, versioning approach |
| **Security patterns** | Authentication mechanisms, authorization approach |

The output is `_bmad-output/project-context.md`. Review it carefully after generation — the tool is good at pattern recognition, but it cannot know things that are only in people's heads. Fill in the gaps manually. Common additions include:

- Business rules that are enforced by convention rather than by code
- Constraints from the infrastructure environment (cloud provider, deployment model)
- Things that should *not* be changed (stable APIs, contractual commitments, regulatory boundaries)
- Technology decisions that look inconsistent but are intentional

Once created, every BMad agent — in every subsequent chat session — automatically loads this file and applies its rules. You will not need to re-explain your conventions.

**For a Quarkus + Angular stack, your project context should explicitly cover:**

```
## Technology Stack
- Java 21, Quarkus 3.x (RESTEasy Reactive, Hibernate ORM with Panache)
- Angular 17+, TypeScript strict mode, NgRx for state management
- PostgreSQL, Flyway for migrations
- Keycloak / OIDC for authentication

## Critical Implementation Rules
- All REST endpoints use @Path on class, HTTP method annotations on methods
- Use @Inject (not constructor injection) for CDI beans
- Panache active record pattern for entities — do NOT use repository pattern
- Angular components follow feature-module structure with lazy loading
- All API calls go through the HttpClient wrapper in core/services/api.service.ts
- Error responses follow RFC 7807 Problem Details format
- Database migrations are additive only — no DROP or ALTER COLUMN without review
```

## Step 4: Create or Reconstruct the Architecture Document

On a greenfield project, the architecture document is created prospectively — Winston the Architect produces it before any code is written. On a brownfield project, you may need to reconstruct it retrospectively — describing the architecture that already exists, making implicit decisions explicit, and identifying where the current architecture deviates from what might be ideal.

**Command:** `bmad-create-architecture` (use the "document existing" intent)

When invoking the Architect agent (Winston) for a brownfield project, be explicit about the context:

```
bmad-create-architecture
> Intent: Document the existing architecture of this Quarkus/Angular application.
> Reference the project documentation in docs/ and the project context file.
> Identify and document as decision sections all significant architectural decisions
> that are already in place — even if they were never formally documented.
> Treat architecture.md as a living document that captures current reality.
```

Winston will produce an architecture document covering:

- The overall system structure (modular monolith, layered architecture, etc.)
- Service and component boundaries
- Data model overview and key entities
- API design patterns in use
- Security architecture (authentication, authorization flow)
- Integration points with external systems
- Observability approach

Crucially, he will also document **retrospective decision sections** in `architecture.md` — capturing decisions that were made in the past and are reflected in the code, even if no formal decision was ever recorded at the time. These sections answer the question "why is it done this way?" for the next developer who reads the code and wonders.

A brownfield architecture document might include retrospective decision sections like:

- *Quarkus chosen over Spring Boot for native compilation support* — even if this decision was made three years ago
- *Monolithic deployment retained to reduce operational complexity* — explaining why services were not split out
- *Flyway used for schema migration over Liquibase* — capturing the reasoning even if nobody remembers making it

These decision sections are now the institutional memory of the architecture. They stop being "why did we do this?" conversations and become documented decisions embedded in the living `architecture.md` that future work can reference.

## Step 5: Create a Retroactive PRD (When Needed)

Not every brownfield engagement needs a full PRD. If you are adding a discrete new feature to an existing system, a new PRD for that feature is appropriate and proceeds exactly as described in Chapter 6.

However, if the goal is to bring the full BMad workflow to bear on an existing product — to have a coherent requirements document that reflects what the system does today — a retroactive PRD is worth creating.

**Command:** `bmad-prd` (Create intent, referencing existing documentation)

Instruct the PM agent (John) to use the project documentation produced in Step 2 as source material:

```
bmad-prd
> Intent: Create a PRD for the existing system.
> Source material: docs/ folder, architecture.md
> Goal: Document what the system currently does and what its known gaps are,
> so future development has a requirements baseline to work from.
```

The retroactive PRD serves two purposes. First, it creates the baseline from which future development can be planned with the full BMad workflow. Second, it often surfaces implicit requirements — things the system does that nobody ever formally specified, and things the system should do that nobody has written down yet.

## Step 6: Choose Your Planning Track for New Work

Once the foundation documents are in place, new development on the brownfield project follows the same BMad tracks as any other project:

| Scope of New Work | Recommended Track |
|---|---|
| Bug fix or small isolated change | Quick Flow (`bmad-quick-dev`) |
| New feature with clear scope, no architectural impact | Quick Flow or BMad Method depending on size |
| New feature requiring architectural decisions | Full BMad Method (PRD update → Architecture update → Epics and Stories) |
| Major refactor or modernization initiative | Full BMad Method with Enterprise rigor |

The key difference from greenfield is that the PRD Update and Architecture Update intents become your primary entry points, rather than Create. You are extending existing documents, not starting fresh.

For updating an existing PRD:
```
bmad-prd
> Intent: Update — add requirements for the new payment integration feature.
```

For updating an existing architecture:
```
bmad-create-architecture
> Intent: Extend the existing architecture to include the payment integration.
> Update architecture.md to add decision sections for payment-specific decisions.
> Preserve all existing decision sections and keep architecture.md as the single source of truth.
```

## Handling Technical Debt in the Brownfield Context

BMad does not ignore technical debt — it makes it visible. During the documentation and architecture reconstruction phases, technical debt will surface: inconsistent patterns, outdated dependencies, features that were implemented as workarounds and never properly designed.

The right approach is to document it without immediately committing to fix it. Add a section to the architecture document or project context noting known debt items. Then, when new work touches those areas, the developer agent (Amelia) has the information she needs to decide: is this story an opportunity to pay down the debt, or is consistency with the existing pattern more important right now?

Never let BMad agents silently work around debt by re-implementing it. Make the debt explicit — in the project context, in story notes, in retrospective learnings — so that every decision is a conscious one.

## Working with Incomplete or Outdated Documentation

Many brownfield projects have existing documentation that is partially correct, outdated, or inconsistent with the code. BMad handles this through a simple principle: **the code is the truth; documentation is the interpretation**.

When the Document Project workflow runs, it reads the code directly. It does not trust existing documentation unless it can verify it against the codebase. This means the documentation it produces is grounded in reality — it describes what the code does, not what someone once intended it to do.

When you have existing documentation (Confluence, Notion, README files, old architecture diagrams), treat it as input to the process rather than the output. Feed it to the Analyst agent with explicit instructions:

```
bmad-analyst
> I have existing Confluence documentation for this project (attached).
> Cross-reference it against the codebase and identify:
> 1. What is still accurate
> 2. What is outdated or incorrect
> 3. What exists in the code but is not documented
```

The result is a documentation set you can trust — and that BMad agents can rely on for consistent, accurate decisions.

## The Brownfield Onboarding Checklist

Use this checklist when onboarding any existing project to BMad:

| Step | Command | Output | Required? |
|---|---|---|---|
| Install BMad | `npx bmad-method install` | `_bmad/`, `_bmad-output/` | ✅ Always |
| Document the project | `bmad-agent-analyst` → `DP` trigger (or `bmad-document-project`) | `docs/` folder | ✅ Strongly recommended |
| Generate project context | `bmad-generate-project-context` | `project-context.md` | ✅ Always |
| Reconstruct architecture | `bmad-create-architecture` | `architecture.md` with decision sections | ✅ For medium/large projects |
| Create retroactive PRD | `bmad-prd` (Create intent) | `PRD.md` | ⚠️ For full-product engagement |
| Clean up stale artifacts | Manual / `bmad-help` | — | ⚠️ If old planning files exist |
| Start new work | `bmad-prd` (Update) or `bmad-quick-dev` | Stories or spec | ✅ For every new feature |

## What Not to Do

A few common mistakes when onboarding brownfield projects to BMad:

> **Warning:** The most common brownfield mistake is skipping the Document Project workflow to save time. Without it, agents have no grounded understanding of the existing system and will fill gaps with plausible but incorrect assumptions. The documentation step is not overhead — it is the foundation.

**Don't skip Step 2.** The temptation is to go straight to generating the project context or writing stories. But without the Document Project workflow (`bmad-document-project`), agents have no grounded understanding of what the system does. They will make up plausible-sounding context, which is worse than having no context at all.

**Don't force greenfield conventions onto a brownfield codebase.** If the project uses a specific naming convention, a specific error-handling pattern, or a specific module structure — even if it's not what you would choose from scratch — encode that in the project context. Consistency within the codebase is more important than alignment with general best practices, especially in the early phases of BMad adoption.

**Don't try to document everything at once.** On a large legacy system, the Document Project workflow will produce a lot of output. It is not necessary to make it perfect before starting work. Start with the modules most relevant to the work you are about to do, and expand the documentation coverage over time.

**Don't assume the AI knows your legacy patterns.** Even with a strong project context file, the agent may encounter patterns in old code that were not documented. When this happens, don't let the agent guess — stop, document the pattern explicitly in the project context, and then proceed. This is how the project context grows into a comprehensive guide over time.



## The Archaeology of Understanding

Bringing BMad to an existing codebase is fundamentally an archaeological exercise before it is a development exercise. You are excavating the decisions, patterns, and knowledge that are embedded in the code but were never written down.

Like any archaeological excavation, it requires patience and a commitment to accuracy over speed. The temptation — particularly on a team under time pressure — is to skip the documentation phase, generate a quick project context, and start writing stories. Teams that do this consistently report that the agents make poor decisions, that stories require constant clarification, and that the implementation is inconsistent. The time saved in the documentation phase is lost many times over in the implementation phase.

The documentation phase is not overhead. It is the foundation. Without it, BMad's agents are operating with a distorted or incomplete picture of the codebase they are working in. With it, they operate with the same understanding that a senior developer who has been on the project for a year would have.

## Upgrading from BMad v4

A special brownfield case: projects that used BMad v4 or earlier. The installer detects the legacy `.bmad-method` folder and offers a documented migration path — existing planning artefacts are migrated into the v6 structure under `_bmad-output/planning-artifacts/`, and the legacy folder is retired. If you are picking up an older BMad project, run the installer first and let the upgrade flow handle the restructuring before applying any of the brownfield workflows below.

## Incremental Adoption vs. Big Bang Adoption

There are two strategies for introducing BMad to an existing team and codebase: incremental adoption, which phases in the BMad workflow component by component, and big bang adoption, which introduces the full workflow simultaneously.

**Incremental adoption** is safer and more resilient for most teams. A typical incremental sequence:

*Month 1:* Install BMad, generate the project context file, use Quick Flow for new work. This gives the team experience with BMad's operational model (fresh chats, context documents, spec files) without requiring the full phase structure.

*Month 2:* Introduce story files and the dev-story/code-review cycle for all new epics. The stories replace vague tickets with precise specifications. The code review cycle begins accumulating quality feedback.

*Month 3:* Introduce retrospectives and project context updates. The feedback loop begins improving the project context file based on implementation experience.

*Month 4+:* Introduce PRD updates and architecture updates for significant new features. The full planning cycle is now in use for features that warrant it.

**Big bang adoption** works best when there is a clean break — a new major feature starting from scratch, a new team taking over a project, or a relaunch with updated requirements. In these cases, the cost of the full Phase 1–3 process is justified by the clean start it provides.

## Handling Multiple Code Styles and Patterns

A common brownfield challenge is a codebase that has accumulated multiple conventions over time. The project started with constructor injection, then moved to field injection, then moved back to constructor injection when the team changed. The early services use one error handling approach; the later ones use a different approach. The Angular components in one feature use NgRx; the components in another use a simple service-based state approach.

These inconsistencies are a fact of brownfield life. The question for the project context file is: which convention should new code follow? The answer is usually the most recent, most deliberate convention — the one the current team would choose if starting fresh. But not always: sometimes the earlier convention is better and the team reverted to it for a reason.

The project context should be explicit about this:

```markdown
## Known Inconsistencies and Conventions to Follow

The codebase contains both constructor injection and field injection patterns.
New code should use CONSTRUCTOR INJECTION only. The field injection in older
services will be migrated incrementally.

The codebase contains both a custom error response format (in modules v1-v3)
and RFC 7807 Problem Details (in modules v4+). New code should use RFC 7807.
Do not add to the custom format.

The Angular state management is inconsistent: older features use component-local
state, newer features use NgRx. New features should use NgRx ComponentStore for
local state and NgRx Store for shared state.
```

This explicit documentation of inconsistencies prevents the agent from normalising the wrong convention. Without it, the agent may see both patterns in the code and choose the more common one — which may be the older, deprecated one.

## Dealing with Undocumented Business Logic

One of the most significant risks in brownfield development is undocumented business logic — code that implements business rules that are not written down anywhere but that the business absolutely depends on. These rules have typically been in the code for years, nobody fully understands all of them, and changing them inadvertently would cause serious business problems.

BMad addresses this risk through a combination of documentation and explicit acknowledgement:

**Documentation:** The Document Project workflow (`bmad-document-project`) does its best to identify and document business rules embedded in the code. For complex conditional logic, it generates structured descriptions of what the logic does. For calculations, it extracts the formulas. For validation rules, it lists the constraints.

**Explicit acknowledgement:** The project context file should include a section explicitly flagging areas of the code that contain undocumented business logic:

```markdown
## High-Risk Areas — Handle with Extreme Care

### Pricing Calculation (PricingService.calculateOrderTotal)
This method contains complex pricing logic including volume discounts,
regional tax rules, promotional code interactions, and legacy customer
special pricing. The logic has never been fully documented. DO NOT
MODIFY without explicit sign-off from the business owner and a complete
regression test pass. Any story touching PricingService must include
the project lead in the code review.

### Account State Machine (AccountEntity.transition)
The account status transitions contain business rules that were negotiated
with the legal team in 2023. The allowed transitions are hard-coded and
must not change without legal review. See docs/account-state-machine.md
for the allowed transitions.
```

These warnings appear in every implementation session for the life of the project. They prevent accidental modification of logic that should only be changed with explicit business approval.
