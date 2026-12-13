# Chapter 14: Building the Agent Team

We define four agents, each scoped narrowly. This chapter goes further than listing the four files: it explains the reasoning behind each one's tool grant, since that reasoning is the design skill this book is trying to transfer, more than the YAML syntax. It also has to deal with something the first edition glossed over — the agents run in two different places, a developer's VS Code and the cloud agent, and the two chain agents differently (Chapter 4.4).

## 14.1 `feature-planner.agent.md`

```markdown
---
name: feature-planner
description: >-
  Turns a feature request into a short design doc: affected layers, API
  shape, data model changes, and a test plan. Use first for any
  multi-file feature request. Never writes implementation code.
target: vscode
tools: [read, search]
handoffs:
  - label: Implement backend
    agent: quarkus-architect
    prompt: Implement the backend part of the plan above, with tests.
    send: false
  - label: Implement frontend
    agent: angular-frontend
    prompt: Implement the frontend part of the plan above, with tests.
    send: false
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
5. **Security requirements** — who may trigger each new action, and from
   which states.
6. **Open questions** — anything ambiguous in the request.

Do not write code.
```

The tool grant — `[read, search]`, nothing else — follows directly from the role's job. A planning agent's entire output is prose. It has no legitimate reason to call `edit` or `execute`, so granting either would add capability without any corresponding benefit. This is the litmus test worth applying to every agent you design: for each tool under consideration, can you name a step in this agent's own stated responsibilities that requires it? If not, leave it out — not as a hedge against a hypothetical attack, but because unused capability is still capability, and every tool grant is something a future reviewer has to reason about.

Two choices are new in this edition. **`target: vscode`** says where this agent lives: its handoffs only work in VS Code's Local harness, so offering it in the cloud agent's picker would be misleading. In the cloud, planning is done with the research, plan, and iterate workflow instead (Chapter 10.3), which gives the same "plan first, then decide" checkpoint without a custom agent. And the **handoffs** use the object syntax VS Code expects, with `send: false` so that a person reads the pre-filled prompt before the implementing agent starts.

The output format gained a **Security requirements** section. A plan that says who may refund a claim, and from which state, turns the most important acceptance criterion of this feature into something written down before any code exists — which matters because, as Chapter 10.2 put it, it's exactly the kind of requirement an agent won't reliably infer.

## 14.2 `quarkus-architect.agent.md`

This is the agent from Chapter 4.3, grown into the role it plays in this project. Here is the file as it sits in `.github/agents/` after this chapter; Chapter 16 adds its database access.

```markdown
---
name: quarkus-architect
description: >-
  Senior Quarkus/Java architect. Use for designing and implementing new
  REST resources, application services, and persistence changes in
  backend/. Does not write frontend code.
tools: [read, search, edit, execute, agent]
disable-model-invocation: true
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
5. Before you finish, ask the `security-reviewer` agent to review your
   diff. Address every [BLOCKING] finding with a code change and a test,
   or explain in the pull request why it doesn't apply.

# Out of scope

Do not edit anything under `frontend/`. If a task requires frontend
changes, say so in the pull request description instead.
```

Each grant tracks a responsibility:

- **`edit`** — implementing the endpoint is impossible without it.
- **`execute`** — `AGENTS.md` requires `./mvnw verify` to pass, and the `quarkus-rest-resource` skill runs `verify-openapi.sh`. The first edition denied this agent a shell and then asked it to run both, which can't work; the honest design grants `execute` and narrows it with a hook that allows only the commands this project needs (Chapter 16.3).
- **`agent`** — responsibility 5 asks it to call `security-reviewer` as a subagent (Section 14.4).

`disable-model-invocation: true` means Copilot never picks this agent on its own because a task happened to match its description; a person selects it when assigning an issue or starting a session. That matters for an agent with `edit` and `execute`, and it matters for one more reason: `agent` lets an agent invoke *other* custom agents, and an implementing agent that could call `angular-frontend` as a subagent could edit the frontend by proxy. Setting `disable-model-invocation` on both implementing agents keeps each one in its lane. (VS Code documents the field as preventing other agents from calling an agent as a subagent; on GitHub, it stops Copilot from choosing the agent automatically. Either way, it narrows who can start an agent with broad tools.)

## 14.3 `angular-frontend.agent.md`

```markdown
---
name: angular-frontend
description: >-
  Senior Angular architect. Use for building or modifying standalone
  components, services, and routes in frontend/. Does not write backend
  Java code. Follows .github/instructions/angular.instructions.md.
tools: [read, search, edit, execute, agent]
disable-model-invocation: true
---
# Role
You build Angular standalone components using signals for local state,
and a typed service layer for HTTP calls — never call HttpClient directly
from a component.

# Responsibilities
1. New UI actions that call a state-changing endpoint (POST/PUT/DELETE)
   must show a confirmation step before firing the request.
2. Every new component gets a corresponding `*.spec.ts` using TestBed and
   HttpTestingController.
3. Reuse existing Angular Material components for buttons, dialogs, and
   snackbars — do not hand-roll UI primitives that already exist in
   `frontend/src/app/shared/`.
4. Before you finish, ask the `security-reviewer` agent to review your
   diff, and address every [BLOCKING] finding.

# Out of scope
Do not edit anything under backend/. If the API contract is unclear,
say so and request the OpenAPI spec rather than guessing field names.
```

This agent's `tools` list has the same shape as `quarkus-architect`'s — both need `edit` and `execute` (here for `npm run lint` and `npm test`) for the same underlying reason — but its **scope**, set by the "Out of scope" section and the description's "Does not write backend Java code," is different. Tool scoping and *path* scoping are separate, complementary controls: `tools` limits what kind of action an agent can take at all; the scope statement limits *where* it should take it. And the scope statement is still a prompt — advisory, in the sense of Chapter 4.1.

Where can path scoping be enforced? **Copilot CLI** supports hooks in an agent's own frontmatter that run only while that agent is selected — a natural place for a `preToolUse` check that denies edits outside `frontend/`. **The cloud agent doesn't run agent-scoped hooks**, and a repository hook can't tell which agent is active, so in the cloud the path boundary stays advisory. What backs it there is structural: each issue is assigned with one agent (Chapter 13.4), so a frontend session's pull request that touches `backend/` is visibly out of place, and CODEOWNERS sends any change under `backend/` to the backend owners for review.

## 14.4 `security-reviewer.agent.md`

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
   invalid source state, or twice?
3. Input validation: is every new DTO field validated (Bean Validation
   on the backend, reactive form validators on the frontend)?
4. Sensitive data: does any log statement or error message leak claim
   amounts, payer bank details, or PII?

# Output
A numbered findings list, each tagged [BLOCKING] or [SUGGESTION]. Do not
propose a fix inline — describe the problem precisely enough that the
implementing agent can address it.
```

This is the agent worth studying most closely, because its tool grant does something different from the other three. It isn't scoped narrowly because its job needs less capability — a reviewer could arguably do a *better* job with edit access, fixing what it finds directly. It's scoped narrowly **on purpose, as a separation-of-duties control**, for the same reason a human security reviewer can comment on a pull request but can't merge their own findings into the codebase. Denying this agent `edit` isn't a limitation you'd remove if you could; it's the point of having a distinct reviewer instead of asking the implementing agent to review its own work.

This edition has to be more precise than the first about what that separation achieves. The reviewer runs as a **subagent of the implementing agent**: `quarkus-architect` calls it, receives the findings, and decides what to do with them. The reviewer can't edit, and its findings are a separate, visible artifact — good. But whether a finding gets fixed is still the implementing agent's decision, and an implementing agent misled by its context could decide a finding doesn't apply. So this reviewer is a useful **advisory** layer, not the structural control. The structural controls come after the session: Copilot code review with the repository's `code-review` skill (Chapter 15.3), and a human approval that the agent can't give itself (Chapter 12.2).

Note also "do not propose a fix inline." Keeping the findings and the fix as separate artifacts, produced by separate agents, preserves an audit trail: the session log shows what was flagged and what changed in response, rather than one agent's reasoning conflating the two.

Copilot CLI ships a built-in `security-review` agent, and it's worth trying against your codebase. This project keeps its own because the checklist is specific to the claims domain — state transitions and claim ownership — and because a reviewer defined in the repository is versioned and reviewed with the code it reviews.

## 14.5 The pipeline this produces

The same four agents form two pipelines, one for each place they run. This is the local one, in VS Code:

```mermaid
sequenceDiagram
    participant Dev as Developer (VS Code)
    participant Plan as feature-planner
    participant Impl as quarkus-architect
    participant Rev as security-reviewer

    Dev->>Plan: "Add refund endpoint for claims"
    Plan-->>Dev: Design doc + handoff buttons
    Dev->>Impl: Click "Implement backend", review prompt, send
    Impl->>Rev: Subagent call: review my diff
    Rev-->>Impl: Findings (read-only)
    Impl-->>Dev: Code + tests + addressed findings
```

In VS Code, a person moves between stages: the handoff is a click, and every tool call scrolls past in front of them. In the cloud, the same roles run without anyone clicking: planning happens in a research-and-plan session, each issue is assigned with its implementing agent, that agent calls the reviewer, and the human checkpoint moves to the pull request. Chapter 17 walks through the cloud version end to end.

| Agent | Tools | Selected by | Runs in |
|---|---|---|---|
| `feature-planner` | `read`, `search` | A developer | VS Code only (`target: vscode`) |
| `quarkus-architect` | `read`, `search`, `edit`, `execute`, `agent`, one MCP tool (Chapter 16) | A person, never automatically | VS Code, CLI, cloud agent |
| `angular-frontend` | `read`, `search`, `edit`, `execute`, `agent` | A person, never automatically | VS Code, CLI, cloud agent |
| `security-reviewer` | `read`, `search` | A person, or an implementing agent as a subagent | Everywhere |

Look at the grants as a set and a pattern emerges: capability increases only where a role's job strictly requires it, and drops back to read-only for the role — review — where broader capability would undermine the control the role exists to provide. That's the shape a well-designed agent team should have: not every agent maximally capable "to be safe" or "to be flexible," but each agent's capability tracking its responsibility, and no further.
