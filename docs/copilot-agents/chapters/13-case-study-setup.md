# Chapter 13: Case Study Setup

Everything in Part II is abstract until you wire it together. This part builds one small, realistic feature — **refunding an insurance claim** — in a Quarkus backend and Angular frontend, using a small team of custom agents, three skills, an MCP server, two hooks, and the cloud agent, from a GitHub issue to a merged pull request. Where Part II explained each building block in isolation and Part III explained the environment they run in, this part is deliberately about the *seams* between them — the decisions an architect actually has to make when instructions, agents, skills, and MCP all have to cooperate on the same real piece of work, and where a security assumption made in one file quietly depends on a configuration choice made in another.

## 13.1 The repository

```
claims-platform/
├── AGENTS.md
├── .github/
│   ├── CODEOWNERS
│   ├── copilot-instructions.md
│   ├── instructions/
│   │   └── angular.instructions.md
│   ├── agents/
│   │   ├── feature-planner.agent.md
│   │   ├── quarkus-architect.agent.md
│   │   ├── angular-frontend.agent.md
│   │   └── security-reviewer.agent.md
│   ├── skills/
│   │   ├── quarkus-rest-resource/
│   │   │   ├── SKILL.md
│   │   │   ├── templates/
│   │   │   │   ├── Resource.java.tmpl
│   │   │   │   └── ResourceTest.java.tmpl
│   │   │   └── scripts/
│   │   │       └── verify-openapi.sh
│   │   ├── angular-feature-component/
│   │   │   ├── SKILL.md
│   │   │   └── templates/
│   │   │       └── confirm-action.component.ts.tmpl
│   │   └── code-review/
│   │       └── SKILL.md
│   ├── hooks/
│   │   ├── guards.json
│   │   └── scripts/
│   │       ├── guard-shell.sh
│   │       └── require-green-build.sh
│   └── workflows/
│       └── copilot-setup-steps.yml
├── backend/                    # Quarkus, Java 21, Maven
└── frontend/                   # Angular, standalone components
    └── .npmrc                  # @claims-platform scope → internal registry
```

`copilot-instructions.md` and `AGENTS.md` are the ones written out in full in Chapter 3 — we won't repeat them here, but it's worth pointing out how this layout maps back to the file-location table in the Appendix: every building block from Part II is represented in this one repository, and none of them exist in isolation. The agents reach the skills implicitly, through description matching; the skills follow the layering rules in the instructions; the hooks check what every agent does, whichever is selected; and the whole tree is governed by the branch protection and review process described in Chapter 8.3's final step, which nothing in this directory listing can bypass.

Three things that matter just as much aren't in the tree, because they're settings rather than files (Chapter 9.1): the Agents secret holding the read-only database URL, the firewall configuration, and the branch protection on `main` — a required approving review, review from code owners, and stale approvals dismissed on new pushes. Copilot approvals are off.

It's also worth noting what's deliberately *absent*: no credential of any kind in the repository, no MCP server with a write credential or a production connection, no skill that pre-approves `shell`, and no agent without an explicit `tools` list — which, since an omitted list grants everything (Chapter 4.1), is the same as saying no agent with unrestricted tool access "just in case." Every file in this tree reflects a deliberate scoping decision, discussed as it's introduced across the next four chapters. This is not an accident of a simple example; it's the pattern this book is trying to teach by demonstration, not just by the security chapter's prose.

`CODEOWNERS` is the file that holds the rest in place. It sends every change under `.github/agents/`, `.github/skills/`, `.github/hooks/`, `.github/instructions/`, `copilot-instructions.md`, `AGENTS.md`, and `copilot-setup-steps.yml` to the platform team for review, so that the configuration that decides what agents may do can't be changed — by a person or by an agent's own pull request — without the people who own it seeing it (Chapter 18.8).

## 13.2 The target feature

A claim currently moves `SUBMITTED → APPROVED → PAID`. We're adding a refund path: `PAID → REFUND_REQUESTED → REFUNDED`, exposed via a new REST endpoint and a small Angular UI to trigger it from the claim detail page.

```mermaid
stateDiagram-v2
    [*] --> SUBMITTED
    SUBMITTED --> APPROVED
    APPROVED --> PAID
    PAID --> REFUND_REQUESTED : POST /claims/{id}/refund
    REFUND_REQUESTED --> REFUNDED : refund processed
    REFUNDED --> [*]
```

This state machine is deliberately the centerpiece of the case study, not an incidental detail, because it's also the feature's primary security surface: the most consequential class of bug this feature could introduce is not a missing null check, it's an incorrectly-guarded state transition — a refund triggered from a state it shouldn't be reachable from, or triggered twice, or triggered by a caller who doesn't own the claim. Every agent and skill built across the next four chapters is shaped, in part, around defending this state machine correctly, and the `security-reviewer` agent in Chapter 14.4 is written with exactly this diagram in mind when it checks for "state machine integrity."

## 13.3 Why this feature, specifically

It would be easy to demonstrate custom agents and skills with a toy feature — adding a `GET` endpoint that returns a static string — but that wouldn't exercise the parts of this ecosystem that actually matter to an architect: a task that touches both backend and frontend, involves a state transition with real business consequences (money moving), requires a genuine test plan rather than a trivial one, and has an obvious, specific security requirement (only the right caller, on the right claim, in the right state, should be able to trigger it). Choosing a feature with real stakes is what makes the security-reviewer agent's findings in Chapter 17 meaningful rather than performative — in a toy example, a security review agent has nothing real to find.

## 13.4 Two issues, not one

The feature touches the backend and the frontend, and the first edition handed both to a single cloud session that planned, implemented both halves, and reviewed itself. This edition splits it, for three reasons that all come from Part III:

- **Reviewability.** A backend change with its tests and a frontend change with its tests are two pull requests a reviewer can each hold in their head. One combined pull request is harder to review well, and review is the control that never moves.
- **Bounded sessions.** Issue assignment runs on Actions, where a session stops after 59 minutes (Chapter 8.5). Two small sessions finish; one large one may not.
- **Matching agents to work.** Each issue is assigned with the custom agent that fits it — `quarkus-architect` for the backend, `angular-frontend` for the UI — so each session runs with exactly one role's tools.

The backend issue is the one from Chapter 10.2. The frontend issue follows once the endpoint is merged, and refers to the endpoint's OpenAPI contract instead of guessing field names.

