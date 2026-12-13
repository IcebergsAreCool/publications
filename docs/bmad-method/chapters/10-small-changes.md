# Chapter 10: Small Changes — Straight to `bmad-build`

Not every task needs a planning apparatus. The bug fix, the small feature that extends an existing pattern, the isolated script — most everyday work is one clear change that a person can verify end to end. This chapter covers how to hand such a change straight to `bmad-build` without any planning documents: the design principles that make that safe, how a run works, how to decide when a change is small enough, and how to tell whether your use of the direct route is healthy.

## From Quick Flow to One Build Skill

Version 6 had a separate track for small work, called Quick Flow, with its own skill (`bmad-quick-dev`) and its own lightweight spec file. Version 7 retires the separate track. The same skill that builds a planned story from the ticket tree — `bmad-build` — also takes a one-sentence request, an issue link, or a paragraph of notes. What used to be a choice between two workflows is now a choice about one thing only: whether to plan first.

That leaves three routes for any change:

| The change is | Route |
|---|---|
| A typo, a renamed label, a formatting tweak you are comfortable reviewing yourself | Ask your coding tool directly; `bmad-build` stays out of obvious, low-risk edits |
| One clear, self-contained goal | `bmad-build`, no planning documents |
| Several goals, shared decisions, or questions only stakeholders can settle | Plan first with Sofia (Chapters 6 and 7), then build story by story |

Most everyday fixes and small additions belong in the middle row. When you are unsure, ask the BMad Agent or Amelia; they inspect the project and tell you whether you need a plan at all.

## Why Building Without a Plan Is Safe

Human attention is the scarcest resource in AI-assisted development. Constant check-ins limit how much gets done; no check-ins at all let a model run off with a misread intent. Current models still fail in predictable ways: they misread what was asked, fill gaps with confident guesses, drift into unrelated work, and produce noisy reviews.

`bmad-build` rebalances that trade-off. It lets the model run unsupervised for longer stretches — but only after it has drawn a firm enough boundary around the intent to make that safe. For a small change, that boundary is not a PRD or a story file; it is the **build plan** the session writes for itself, checked against the code and, on the full route, approved by you.

That is the difference from simply asking an AI to implement something. A raw request leaves the gaps in the intent for the model to fill with plausible assumptions. `bmad-build` closes those gaps — by reading the code and the docs, and by asking you only what neither can answer — before it runs.

## Five Design Principles

Five principles explain why a `bmad-build` run is shaped the way it is. They are the same principles that shaped Quick Flow, now applied to every build.

**1. Compress the intent first.** The input can start rough: a few phrases, an issue link, a plan from your tool's plan mode, text copied from a chat, a ticket number. Before anything runs unattended, the intent has to become one goal — small enough, clear enough, and free of contradictions. That is why the first step checks whether your request packs several independent goals and offers to split them, saving the extras to `deferred-work.md`. A well-compressed intent produces a strong plan; a vague one produces a plan full of assumptions that surface later as bugs.

**2. Route to the smallest safe path.** Once the goal is clear, `bmad-build` decides how much process it needs. Changes of about 100 lines or fewer, in up to five simple files, take the **one-shot** route: a compact plan, then straight to implementation in the same session, with no separate approval stop. Larger changes take the **full** route, with a written plan — code map, design notes, acceptance criteria — that you approve at Checkpoint 1. The routing is automatic; you can override it in your request, or pin a default with `bmad-customize`.

**3. Run longer with less supervision.** After routing, the model carries more of the work on its own. On the full route, the approved plan becomes the boundary, and implementation runs in a clean subagent that reads only the plan and the files it links to. You are not asked to review intermediate steps. The point is not to remove oversight but to concentrate it in the moments where it pays off.

**4. Diagnose failure at the right layer.** If the code is wrong because the intent was wrong, patching the code is the wrong fix. If it is wrong because the plan was weak, patching the diff is also the wrong fix. When review finds a problem, triage asks where it entered: truly local mistakes are fixed in the diff; a flaw in the plan or a missing requirement sends the run back to fix the plan or clarify the intent. Every plan keeps its settled intent in a protected `<intent-contract>` block; review repairs may amend the code map, the tasks, and the design notes, but never the intent itself. A defect rooted in the intent goes back to you.

**5. Bring the human back only when needed.** `bmad-build` asks only for product choices it cannot read from the code — and it reads `AGENTS.md`, so it will not ask which error format to use if the convention is written down. After that, you return at Checkpoint 1 on the full route, when the run cannot safely continue without judgment, and at the end to check the result.

## A Small Change in Practice

Open a fresh chat in the repository, with a clean working tree, and describe the change:

```text
/bmad-build Users with the viewer role can open GET /admin/dashboard. It must return 403 for anyone without the admin role.
```

The input can take almost any form:

```text
/bmad-build Fix https://github.com/acme/user-management/issues/142
```

```text
/bmad-build Implement the change described in docs/notes/lockout-message.md
```

```text
The lockout message says "try again in 30 minutes", but Keycloak is
configured for 15. Probably a hard-coded string in the Angular login
component. /bmad-build
```

What follows for the dashboard bug:

1. **Clarify and investigate.** `bmad-build` confirms the goal is one goal, checks the branch, and reads the relevant resource class, the security configuration, the existing tests, and `AGENTS.md`. It scores the risk — `medium` here, because it touches authorization — and, since there is no ticket, records a one-line success signal: what will prove the change worked.
2. **Ask only what it cannot read.** The response format is not a question; `AGENTS.md` says new endpoints return RFC 7807 problem details. What it cannot know is policy: "Other admin endpoints log denied requests to the audit trail. Should this one?" You answer yes.
3. **Route.** About forty changed lines in three files: one-shot. It writes a compact plan and moves straight on.
4. **Implement, review, commit.** It writes the fix and a test that proves a viewer gets 403 and an admin gets 200, runs the suite, and launches its review. Review finds nothing caused by the change; it notices that a second, unrelated admin endpoint has the same flaw and logs it to `deferred-work.md` rather than fixing it on the side. It commits locally with a conventional commit message.
5. **Hand back.** It summarizes what changed and how it was verified, and offers to push and open a pull request if the repository has a remote.

You check the result yourself. Because the change has no ticket on a board, there is nothing to mark done afterward.

## What a Run Leaves Behind

- **One local commit** containing the change and its tests, with a conventional message. If something goes wrong after merging, `git revert HEAD` is the one-step undo — which makes each run safely disposable.
- **A build plan** — `plan-<slug>.md` in the active initiative folder, or in the output folder when no initiative is active — recording what was intended, what was verified, and what review found.
- **Entries in `deferred-work.md`** for anything worth doing that was outside the goal.

No initiative, epic, or story was created, because the change did not need one.

### The Plan as a Lightweight Contract

In the full story workflow, the story file is the contract. For a direct change, the build plan plays that role: written before implementation, it defines the scope, the acceptance criteria, and the boundaries that the implementation must satisfy and that review checks against. It stays in the output folder as a small audit trail. When a future developer asks "why does this exist?", the plan often answers more clearly than the commit message.

That is why Checkpoint 1 matters on the full route. It is the moment you verify that the model's understanding of your intent matches yours — before any code exists. Approving a plan without reading it is like approving a contractor's work order without reading it, and then being surprised by the result. Fixing a weak plan takes seconds.

## When to Build Directly and When to Plan

The decision is not about story counts; it is about scope and risk. Ask four questions:

| Question | Yes → build directly | No → plan first |
|---|---|---|
| Is the intent clear before you start? | ✓ | |
| Does the change fit existing patterns, without new architecture? | ✓ | |
| Is it one goal — roughly 500 changed lines or less, not counting tests? | ✓ | |
| Can one person verify it end to end in one sitting? | ✓ | |

If any answer is no, plan first — at minimum, ask Sofia for a standalone epic or a single backlog ticket with proper acceptance criteria.

**Build directly for:**

- Bug fixes with a clear expected behavior
- Small features that extend existing patterns
- Configuration changes with a contained blast radius
- Scripts and utilities outside the production code
- Refactoring within a single component or module
- Characterization tests and test additions for existing features

**Plan first for:**

- Changes that need a new API pattern, a new service, or a new data model
- Features that need stakeholder alignment or product decisions
- Work spanning several capabilities, or needing shared UX or technical decisions
- Anything where *what* to build is still uncertain

> **Decision rule:** if you cannot state the complete intent in two or three sentences without hedging, the change is too big to build directly.

### When It Turns Out Bigger

Sometimes a change looks small and is not. `bmad-build` notices some of these cases itself: when the request packs several goals, it offers to split them; when clarifying keeps uncovering contradictions one session cannot resolve, it says so. Stop before code is written and step up: hand the intent to Sofia for a standalone epic, or to John if the product questions need stakeholders. Nothing is lost — the investigation and any plan already written are useful input.

## Choosing the Review Depth

Every run reviews its own diff. The default depth is **quick**: one context-free reviewer against the plan, the project rules, and the diff. Adjust it to the stakes:

- For a throwaway prototype, ask for no review at all.
- For anything touching authentication, money, or data integrity — even a small change — ask for a **thorough** review, or run `bmad-code-review` afterward in a fresh chat (Chapter 8).
- To change the defaults permanently — always require a plan, always review thoroughly — tell `bmad-customize` the rule you want (Chapter 13).

Coding directly in your tool's plan mode can feel faster for the first ten minutes, because it skips independent review and triage. You pay the time back reviewing unvetted code yourself and sorting real bugs from noise. For code you intend to keep, let the loop run and save your attention for the decisions only you can make.

## Deferred Work — Staying Focused Without Losing Ideas

Each run stays focused on exactly one goal. Anything that surfaces outside it — a refactoring opportunity, a related bug, a "we should also…" idea — is not implemented. It goes to **`deferred-work.md`** in the active initiative folder instead.

That file is a lightweight backlog. Point a later `bmad-build` run at one of its entries as the new intent, or ask Sofia to turn entries into tickets. The discipline it enforces is the discipline that keeps direct builds safe: one goal, one plan, one reviewable change per run. Scope creep is not suppressed; it is captured and deferred.

## The Project Context Matters Here Most

A direct build has no story file to tell it about your conventions; it relies on the code and on `AGENTS.md`. With a good project context, the build applies your conventions — error format, injection style, test approach, the command with the catch — without you mentioning them. Without one, it follows the patterns it finds in the surrounding code, which is usually right, and falls back to common defaults where the code is inconsistent, which often is not.

Before using direct builds on a codebase for the first time, run `bmad-project-context` (Chapter 9). And when a direct build makes the same mistake twice, record the rule.

## Building Without a Plan Is Not a Shortcut

The most important thing to understand about direct builds is what they are not. They are not a way to skip thinking, to avoid writing tests, or to bypass the quality bar of the full workflow.

Every run still writes a plan. Every plan has acceptance criteria. Every implementation is verified against them and reviewed. The difference from the full workflow is that these activities happen inside one session instead of across several documents and agents.

Using the full planning apparatus for a two-line bug fix is waste. Building a new service without a plan is negligence. The discipline is knowing which is which — and not letting impatience make that call.

## The Blast Radius

One of the most useful mental models for this decision is **blast radius**: how much could break if the change goes wrong. `bmad-build`'s risk score captures the business side of the same idea.

**Contained.** A new utility with no external callers. A configuration value read by one service. A documentation update. If it is wrong, one thing breaks.

**Small.** A bug fix in a method called from three places. A new endpoint added to an API without changing existing ones. A new table read only by new code. If it goes wrong, a few paths are affected.

**Large.** A change to a shared base class or utility. A change to an endpoint with external consumers. A schema migration on a widely used table. A change to authentication middleware. If it goes wrong, many things break.

Direct builds suit contained and small blast radii. Large-radius changes — even ones that look conceptually simple — benefit from a story with explicit boundaries, an architecture check, and a thorough review. Using a direct build for a large-radius change because "it's only a few lines" is the most common misuse of this route.

## Chaining Changes

One run delivers one coherent change. Sometimes a piece of work needs several related ones — an endpoint, then a client that uses it, then a migration that cleans up the old path. These can be built as a chain of runs.

The rule for chaining: each run in the chain must produce working, reviewed, committed code before the next one starts. Every run reads the code fresh. A run that follows a finished, reviewed previous run starts from a sound codebase; a run that follows an unreviewed one builds on code that may be wrong, and the errors compound.

The exception proves the rule. When two changes are so tightly coupled that building either alone leaves a broken intermediate state, the coupling is the signal that the work is one capability with several parts — a story or an epic, not a chain of direct builds.

## Measuring Quality Over Time

Teams that build directly a lot should look at their plans and review outputs from time to time. They show whether the route is being used for what it fits.

**Signs that it is working well:**

- Most runs take the one-shot route, and full-route plans stay short
- Reviews are clean or produce only minor findings
- Runs finish without stopping for questions the requester should have answered
- Changes stay within the files and behavior their plans named

**Signs that scope is creeping:**

- Plans are long and reference several components or systems
- Reviews regularly find several issues
- Runs keep surfacing decisions nobody had made
- Changes regularly touch more files than the plan anticipated, or `bmad-build` keeps offering to split requests

When these appear, review what the team is sending to the direct route. The changes producing long plans and many findings are probably above the threshold and belong in a story.

> **Game development:** the Game Dev Studio module still runs on version 6.12 and keeps its own quick-development variant. Chapter 21 covers it.
