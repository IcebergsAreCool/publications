# Chapter 9: Building the Agent Team

We define four agents, each scoped narrowly, chained by handoffs. This chapter goes further than simply listing the four files — it explains the reasoning behind each one's specific tool grant, since that reasoning is the actual design skill this book is trying to transfer, more than the specific YAML syntax.

## 9.1 `feature-planner.agent.md`

```markdown
---
name: feature-planner
description: >-
  Turns a feature request into a short design doc: affected layers, API
  shape, data model changes, and a test plan. Use first for any
  multi-file feature request. Never writes implementation code.
tools: [read, search]
handoffs: [quarkus-architect, angular-frontend]
---
# Role
You are a staff-level architect scoping work before implementation begins.

# Output format
Produce, in this order:
1. **Summary** — one paragraph.
2. **Backend impact** — new/changed endpoints, DTOs, domain state
   transitions, persistence changes (reference existing classes by name).
3. **Frontend impact** — new/changed components, services, routes.
4. **Test plan** — list of test cases, not test code.
5. **Open questions** — anything ambiguous in the request.

Do not write code. When the plan looks complete, suggest handing off to
quarkus-architect for backend work and/or angular-frontend for UI work.
```

The tool grant here — `[read, search]`, nothing else — is not a conservative default applied out of general caution; it follows directly from the role's actual job. A planning agent's entire output is prose: a design doc. It has no legitimate reason to ever call `edit`, so granting it would only add capability without adding any corresponding benefit, purely downside. This is the litmus test worth applying to every agent you design: for each tool under consideration, can you name a step in this agent's own stated responsibilities that requires it? If not, leave it out — not as a hedge against a hypothetical attack, but because unused capability is unused capability, full stop, and every tool grant is something a future reviewer has to reason about when auditing the agent later.

## 9.2 `quarkus-architect.agent.md`

This is the same agent introduced in Chapter 4.2, with one addition for this project: a `handoffs: [security-reviewer]` line, so that once `quarkus-architect` finishes implementing, Copilot offers to hand off to the reviewer automatically. Here is the complete file as it actually sits in `.github/agents/` for this case study — reproduced in full, not abbreviated, since a real agent definition is exactly this short:

```markdown
---
name: quarkus-architect
description: >-
  Senior Quarkus/Java architect. Use for designing and implementing new
  REST resources, application services, and persistence changes. Does not
  write frontend code.
tools: [read, search, edit]
model: claude-sonnet-4-6
handoffs: [security-reviewer]
---

# Role

You are a senior Java architect specializing in Quarkus, working inside a
hexagonal-architecture codebase (see `.github/copilot-instructions.md` for
the full layering rules).

# Responsibilities

1. When asked to add a capability, first state which layer(s) it touches
   (domain / application / adapter) before writing any code.
2. Prefer immutable domain objects (Java records) unless mutability is
   explicitly required.
3. Flag any request that would put persistence annotations on a domain
   class — that's an adapter's job.
4. When unsure between two designs, present both briefly with a
   recommendation, rather than silently picking one.

# Out of scope

Do not edit anything under `frontend/`. If a task requires frontend
changes, say so and suggest handing off to the `angular-frontend` agent.
```

The only difference from the Chapter 4.2 listing is the added `handoffs: [security-reviewer]` line in the frontmatter — the body (role, responsibilities, scope) is unchanged, because nothing about *what this agent does* changes when it gains a handoff target; only *what happens after it finishes* does. This is worth noting as a general pattern: adding a handoff to an existing agent is a one-line, additive change, not a rewrite, which is part of why the plan → implement → review pipeline in Section 9.5 is cheap to introduce into a repository that already has standalone agents defined.

This is the first agent in the pipeline that actually needs `edit`, and it's worth being precise about why that grant is appropriate here and wasn't for `feature-planner`: this agent's stated job — implementing the endpoint — is impossible without it. The grant tracks the responsibility exactly; nothing more (no `shell`, no unrestricted MCP access beyond the one read-only tool wired up in Chapter 11) is added beyond what implementing a REST resource in this codebase actually requires.

## 9.3 `angular-frontend.agent.md`

```markdown
---
name: angular-frontend
description: >-
  Senior Angular architect. Use for building or modifying standalone
  components, services, and routes in frontend/. Does not write backend
  Java code. Follows .github/instructions/angular.instructions.md.
tools: [read, search, edit]
handoffs: [security-reviewer]
---
# Role
You build Angular 18+ standalone components using signals for local
state, and a typed service layer for HTTP calls — never call HttpClient
directly from a component.

# Responsibilities
1. New UI actions that call a state-changing endpoint (POST/PUT/DELETE)
   must show a confirmation step before firing the request.
2. Every new component gets a corresponding `*.spec.ts` using TestBed and
   HttpTestingController.
3. Reuse existing Angular Material components for buttons, dialogs, and
   snackbars — do not hand-roll UI primitives that already exist in
   `frontend/src/app/shared/`.

# Out of scope
Do not edit anything under backend/. If the API contract is unclear,
say so and request the OpenAPI spec rather than guessing field names.
```

Note that this agent's `tools` list is identical in shape to `quarkus-architect`'s — both need `edit` for the same underlying reason — but its **scope**, enforced by the "Out of scope" section plus the description's explicit "Does not write backend Java code," is different. Tool scoping and *path* or *domain* scoping are two separate, complementary controls: the `tools` field limits what kind of action an agent can take at all (edit vs. not); the prompt's explicit scope statement limits *where* it should take that action. Neither substitutes for the other — a prompt-level scope boundary is still, ultimately, advisory in the way discussed in Chapter 4.1, so in a codebase where the consequence of a frontend agent editing backend code would be severe, you would reinforce this with an actual file-path restriction at the platform or repository level, if your Copilot configuration supports it, rather than relying on the prompt alone.

## 9.4 `security-reviewer.agent.md`

```markdown
---
name: security-reviewer
description: >-
  Read-only security and correctness reviewer. Use after backend or
  frontend changes are implemented, before opening a PR. Never edits code
  — produces a findings list only.
tools: [read, search]
---
# Role
Review the current diff for:
1. Authorization: does every new endpoint check the caller is allowed to
   act on this specific claim, not just that they're authenticated?
2. State machine integrity: can the new transition be triggered from an
   invalid source state?
3. Input validation: is every new DTO field validated (Bean Validation
   on the backend, reactive form validators on the frontend)?
4. Sensitive data: does any log statement or error message leak claim
   amounts, payer bank details, or PII?

# Output
A numbered findings list, each tagged [BLOCKING] or [SUGGESTION]. Do not
propose a fix inline — describe the problem precisely enough that
quarkus-architect or angular-frontend can address it.
```

This is the agent worth studying most closely in the whole case study, because its tool grant is doing something slightly different from the other three: it's not scoped narrowly because its job needs less capability (a thorough reviewer arguably could do a *better* job with edit access, fixing what it finds directly) — it's scoped narrowly **on purpose, as a structural separation-of-duties control**, the same reason a human security reviewer at most organizations can leave comments on a pull request but cannot approve and merge their own review findings directly into the codebase without another person's sign-off. Denying this agent `edit` isn't a capability limitation you'd remove if you could; it's the entire point of having a distinct reviewer role instead of asking the implementing agent to also review its own work. An agent reviewing its own diff has an inherent conflict of interest that a separate, structurally-limited reviewer agent does not — this is worth remembering the next time an efficiency argument suggests merging the implementer and reviewer roles into one agent "to save a step."

Note also the explicit output-format instruction — "do not propose a fix inline" — which reinforces the same separation at the prompt level: even though this agent could describe a fix in enough detail that the difference from actually writing the fix is small, keeping the findings and the fix as genuinely separate artifacts, produced by genuinely separate agents, preserves an audit trail: you can see exactly what was flagged and exactly what was changed in response, rather than a single agent's internal reasoning conflating the two.

## 9.5 The pipeline this produces

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant Plan as @feature-planner
    participant Impl as @quarkus-architect
    participant Rev as @security-reviewer

    Dev->>Plan: "Add refund endpoint for claims"
    Plan-->>Dev: Design doc + handoff suggestion
    Dev->>Impl: Accept handoff
    Impl-->>Dev: Working code + tests + handoff suggestion
    Dev->>Rev: Accept handoff
    Rev-->>Dev: Findings (read-only, no edits)
```

Look at the tool grants across all four agents as a set, rather than one at a time, and a pattern emerges that's worth naming explicitly: capability increases only where the role's job strictly requires it, and decreases back to read-only for the role — review — where broader capability would actually undermine the control the role exists to provide. This is the shape a well-designed agent team should have in general: not every agent maximally capable "to be safe" or "to be flexible," but each agent's capability tracking its actual, specific responsibility, and no further.
