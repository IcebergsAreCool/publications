# Chapter 8: Case Study Setup

Everything in Part II is abstract until you wire it together. This part builds one small, realistic feature — **refunding an insurance claim** — in a Quarkus backend and Angular frontend, using a small team of custom agents, two skills, and the coding agent, from a GitHub issue to a merged pull request. Where Part II explained each building block in isolation, this part is deliberately about the *seams* between them — the decisions an architect actually has to make when instructions, agents, skills, and MCP all have to cooperate on the same real piece of work, and where a security assumption made in one file quietly depends on a configuration choice made in another.

## 8.1 The repository

```
claims-platform/
├── AGENTS.md
├── .github/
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
│   │   └── angular-feature-component/
│   │       ├── SKILL.md
│   │       └── templates/
│   │           └── confirm-action.component.ts.tmpl
│   └── workflows/
│       └── copilot-setup-steps.yml
├── backend/         # Quarkus, Java 21, Maven
└── frontend/         # Angular 18, standalone components
```

`copilot-instructions.md` and `AGENTS.md` are the ones written out in full in Chapter 3 — we won't repeat them here, but it's worth pointing out how this layout maps back to the file-location table in the Appendix: every one of the five extension points from Part II is represented in this one repository, and none of them exist in isolation — the agents reference the skills implicitly (via description matching), the skills reference the instructions implicitly (by following the same layering rules), and the whole tree is governed by the branch protection and review process described in Chapter 7.1's final step, which nothing in this directory listing can bypass.

It's also worth noting what's deliberately *absent* from this layout: there is no MCP configuration checked in with production credentials, no skill with `allowed-tools: [shell]` that wasn't written and reviewed by this team, and no agent with unrestricted tool access "just in case." Every file in this tree reflects a specific, deliberate scoping decision, discussed as it's introduced across the next four chapters — this is not an accident of a simple example; it's the pattern this book is trying to teach by demonstration, not just by the security chapter's prose.

## 8.2 The target feature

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

This state machine is deliberately the centerpiece of the case study, not an incidental detail, because it's also the feature's primary security surface: the most consequential class of bug this feature could introduce is not a missing null check, it's an incorrectly-guarded state transition — a refund triggered from a state it shouldn't be reachable from, or triggered twice, or triggered by a caller who doesn't own the claim. Every agent and skill built across the next four chapters is shaped, in part, around defending this state machine correctly, and the `security-reviewer` agent in Chapter 9.4 is written with exactly this diagram in mind when it checks for "state machine integrity."

## 8.3 Why this feature, specifically

It would be easy to demonstrate custom agents and skills with a toy feature — adding a `GET` endpoint that returns a static string — but that wouldn't exercise the parts of this ecosystem that actually matter to an architect: a task that touches both backend and frontend, involves a state transition with real business consequences (money moving), requires a genuine test plan rather than a trivial one, and has an obvious, specific security requirement (only the right caller, on the right claim, in the right state, should be able to trigger it). Choosing a feature with real stakes is what makes the security-reviewer agent's findings in Chapter 12 meaningful rather than performative — in a toy example, a security review agent has nothing real to find.
