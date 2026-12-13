# Chapter 10: Quick Flow — The Fast Track

Not every task warrants the full four-phase planning apparatus. Quick Flow is BMad's right-sized track for small, well-understood work — the bug fix, the minor feature, the isolated script. The five design principles behind Quick Flow, how to run a complete session, how to decide what belongs in Quick Flow versus a full story, and how to measure whether your usage is healthy — all of it is covered here.

## What Is Quick Flow?

Quick Flow is BMad's lightweight development track for work that doesn't need the full planning apparatus. Bug fixes, small features with clear scope, scripts, utilities, and anything a developer can implement in a single focused session belong here.

The official BMad documentation states the Quick Flow philosophy in precise terms: *"intent in, code changes out, with as few human-in-the-loop turns as possible — without sacrificing quality."* The model runs longer between checkpoints. The human returns only when the task cannot safely continue without judgment — or when it is time to review the final result.

Quick Flow does not eliminate planning. It relocates control to a small number of high-value moments: intent clarification, spec approval, and review of the final result. Everything in between — the implementation, the test generation, the inline review — runs autonomously.

**Command:** `bmad-quick-dev`
**Agent:** Amelia (Developer)
**Output:** `spec-*.md` + working code

---

## Why Quick Flow Exists

Human-in-the-loop turns are necessary and expensive. Current AI models still fail in predictable ways: they misread intent, fill gaps with confident guesses, drift into unrelated work, and generate noisy review output. At the same time, constant human intervention limits development velocity — human attention is the bottleneck.

`bmad-quick-dev` rebalances this trade-off. It trusts the model to run unsupervised for longer stretches, but only *after* the workflow has created a strong enough intent boundary to make that safe. The boundary is the spec. Once the spec is approved, the model executes against it without requiring constant check-ins.

This is different from asking an AI to implement something. When you ask an AI directly, it fills intent gaps with plausible assumptions that may or may not match what you meant. Quick Flow closes those gaps before the model runs — which is why the output quality is categorically better than a raw request would produce.

---

## The Five Design Principles of Quick Flow

The official BMad documentation describes five design principles that underpin `bmad-quick-dev`. Understanding them explains why the workflow is structured the way it is.

**1. Compress intent first**

The workflow starts by having the human and the model compress the request into one coherent goal. The input can begin as a rough expression of intent — a few phrases, a bug tracker link, output from plan mode, text copied from a chat session, or even a story number from the project's `epics.md`. Whatever the starting point, before the workflow runs autonomously the intent must become small enough, clear enough, and contradiction-free enough to execute safely.

This compression phase is where most of the quality investment happens. A well-compressed intent produces a strong spec. A strong spec produces a correct implementation. A vague intent produces a spec full of assumptions that will surface as bugs.

**2. Route to the smallest safe path**

Once the goal is clear, the workflow decides whether this is a true single-shot change or whether it needs the fuller planning path. Small, zero-blast-radius changes can go straight to implementation. Everything else goes through a spec generation phase so the model has a stronger boundary before it runs longer on its own.

The routing decision is automatic — you do not need to specify it. The workflow reads the scope of the intent and decides whether a spec is required.

**3. Run longer with less supervision**

After the routing decision, the model carries more of the work on its own. On the fuller path, the approved spec becomes the boundary the model executes against, without requiring you to review intermediate steps. This is the core value proposition of Quick Flow — not removing oversight entirely, but compressing it into the right moments.

**4. Diagnose failure at the right layer**

If the implementation is wrong because the intent was wrong, patching the code is the wrong fix. If the code is wrong because the spec was weak, patching the diff is also the wrong fix. Quick Flow is designed to diagnose where a failure entered the system and return to that layer to regenerate, rather than applying a local patch that masks the underlying problem.

When review finds issues, the workflow asks: did this problem come from intent, from spec generation, or from local implementation? Only truly local problems get patched locally. Problems that originated in the intent or spec require regeneration from that layer.

**5. Bring the human back only when needed**

After the intent interview, the human mainly returns when the workflow cannot safely continue without judgment, and at the end when it is time to review the result. The intent interview is a high-value human-in-the-loop moment — not a routine checkpoint. After that shaping, the model runs.

---

## The Quick Flow Cycle in Practice

Understanding the cycle concretely is more useful than understanding it in the abstract.

**Step 1 — State your intent**

You open a fresh chat, invoke `bmad-quick-dev`, and describe what you want to do. The input can be rough:

```
bmad-quick-dev

> Fix the bug where users with the "viewer" role can access the admin
 dashboard endpoint. It should return 403 for anyone without the 
 "admin" role.
```

Or it can be structured, referencing an epic story:

```
bmad-quick-dev

> Story E03-S04: Add rate limiting to the POST /auth/login endpoint.
 Max 5 attempts per IP per minute, HTTP 429 on breach.
```

Or it can come from any other source — a Slack message, a Jira ticket description, a conversation summary. The format does not matter. The completeness of the intent does.

**Step 2 — Intent clarification (if needed)**

If the intent has gaps or contradictions, the workflow asks targeted questions — not open-ended ones. It does not ask "what do you want?" It asks the specific question that blocks it from proceeding safely: "Should the rate limit be per IP, per user account, or both?" or "Is the 403 response format JSON with a Problem Details body, or a plain status code?"

You answer. The intent is clarified. The workflow proceeds.

**Step 3 — Spec generation and approval**

For non-trivial changes, the workflow generates a spec document (`spec-*.md`) that captures the full scope of what will be implemented:

- The precise change to be made
- Which files will be created or modified
- The acceptance criteria (each testable)
- What is explicitly out of scope
- Any architecture or project context constraints that apply

You review the spec. If it matches your intent, approve it. If it doesn't, correct it. This approval is the second and most important human checkpoint — it is the moment when you verify that the model's understanding matches yours before any code is written.

**Step 4 — Implementation**

With the spec approved, the model implements. It writes the code, generates tests, and validates against the spec's acceptance criteria — without interrupting you for routine decisions. The project context file (if present) is applied throughout, ensuring conventions are followed without reminders.

**Step 5 — Review**

When implementation is complete, the workflow presents the result for review. You evaluate the code changes against the spec. If review finds issues:

- Issues that are local implementation mistakes → patched locally
- Issues that indicate the spec was underspecified → return to spec, regenerate
- Issues that indicate the intent was misunderstood → return to intent clarification, restart

**Step 6 — Done**

When review passes, the change is complete. The spec document persists in `_bmad-output/` as a lightweight record of what was built and why.

---

## When to Use Quick Flow vs Full BMad Method

The decision is not about story count — it is about risk and scope. Ask four questions:

| Question | If YES → Quick Flow | If NO → BMad Method |
|---|---|---|
| Is the intent completely clear before you start? | ✅ | ❌ |
| Does the change fit within existing patterns (no new architecture)? | ✅ | ❌ |
| Can one developer implement and review it alone? | ✅ | ❌ |
| Will implementation take a few hours or less? | ✅ | ❌ |

If any answer is NO, use the full BMad Method — or at minimum, create a proper story file before starting.

**Use Quick Flow for:**

- Bug fixes with a clear root cause
- Small feature additions that extend existing patterns
- Configuration changes with contained blast radius
- Scripts and utilities that don't touch production code
- Refactors within a single component or module
- Test additions for already-implemented features

**Do not use Quick Flow for:**

- Changes that require a new API pattern, a new service, or a new data model
- Features requiring stakeholder alignment or PRD-level decisions
- Changes that touch security-critical paths and need formal review
- Work spanning multiple epics or requiring cross-team coordination
- Anything where "what we build" is still uncertain

> **Decision rule:** If you cannot write the complete intent in two or three sentences without hedging, the change is too complex for Quick Flow. Use a story file instead.

The test for the boundary: if you cannot write the complete intent in two or three sentences without hedging, the change is too complex for Quick Flow.

---

## Deferred Work — Staying Focused Without Losing Ideas

Quick Dev keeps each run focused on exactly one goal. Anything that surfaces during the session but sits outside the stated intent — a refactor opportunity, a related bug, a "we should also..." idea — is not implemented. It is written to **`deferred-work.md`** in the implementation artifacts directory instead.

This file is your lightweight backlog for future Quick Dev runs. The next time you invoke `bmad-quick-dev`, you can point it at an entry from `deferred-work.md` as the new intent. The discipline this enforces is exactly the discipline that keeps Quick Flow safe: one intent, one spec, one reviewable change per run. Scope creep is not suppressed — it is captured and deferred.

## What Happens at the End of a Run

When implementation and review complete, Quick Dev finishes with a defined hand-back sequence rather than just stopping:

1. **Local commit** — the change is committed locally with a conventional commit message describing what was done
2. **Push and PR offer** — the workflow offers to push the branch and create a pull request; you decide whether the change goes up immediately or stays local
3. **Recovery path** — because the change lands as a single clean commit, `git revert HEAD` is the documented one-step undo if review-after-merge finds a problem

This end-of-run behaviour makes Quick Dev runs safely disposable: every run is one atomic, conventionally-described, revertible commit.

## Quick Flow and the Project Context

Quick Flow benefits from a well-maintained `project-context.md` as much as the full BMad cycle does. When the project context is present, the workflow applies your conventions automatically — naming patterns, injection styles, error handling format, test conventions — without you having to specify them in the intent.

Without a project context, Quick Flow applies generic defaults. On a codebase with strong conventions, those defaults will often be wrong. Before using Quick Flow on any codebase for the first time, verify that the project context is accurate. On a brownfield project, run `bmad-generate-project-context` first.

---

## Quick Flow in the Game Dev Studio

The BMGD module provides a game-specific Quick Flow variant: `quick-dev` via Indie (the Game Solo Dev agent). This variant understands game-specific concerns — 60fps constraints, Unity/Unreal/Godot idioms, designer-friendly exposed variables — and applies them to small game features and mechanics without requiring the full BMGD production workflow.

For game jam scenarios, this is the primary track — the full production workflow is reserved for commercial-grade projects.

---

## Quick Flow Is Not a Shortcut

The most important thing to understand about Quick Flow is what it is not. It is not a way to skip thinking. It is not a way to avoid writing tests. It is not a way to bypass the quality standards that the full BMad cycle enforces.

Every Quick Flow session still produces a spec. Every spec has acceptance criteria. Every implementation is validated against those criteria. Every result is reviewed. The difference from the full cycle is that these activities happen inside a single session rather than across multiple phases and dedicated workflow steps.

Quick Flow is right-sized process for right-sized work. Using the full planning apparatus for a two-line bug fix is waste. Using Quick Flow for a new microservice is negligence. The discipline is knowing which is which — and not letting impatience make that decision for you.



## The Spec File as a Lightweight Contract

One of Quick Flow's underappreciated outputs is the spec file (`spec-*.md`). This file is created before implementation begins and serves as the lightweight contract for the change — the definition of scope, acceptance criteria, and out-of-scope boundaries that the implementation must satisfy.

In the full BMad Method cycle, this function is served by the story file, which is richer and more detailed. In Quick Flow, the spec file is lighter but serves the same essential purpose: it prevents the implementation session from expanding beyond its intended scope, and it gives the code review session a concrete specification to evaluate against.

The spec file persists in `_bmad-output/` alongside the implementation artefacts. This creates a lightweight audit trail — a record of what was intended and what was built, which is valuable when a future developer asks "why does this exist?" The spec file often answers that question more clearly than a commit message.

Teams that skip the spec approval step — treating Quick Flow as "just ask the AI to implement this" — are forgoing the most important quality gate in the workflow. The spec approval moment is when you verify that the model's understanding of your intent matches your actual intent. Skipping it is equivalent to approving a contractor's work order without reading it, then being surprised when the result does not match your expectations.

## The Blast Radius Concept

One of the most useful mental models for Quick Flow decision-making is blast radius: the scope of what could break if this change goes wrong.

**Zero blast radius:** A new utility function with no external callers. A configuration value that is only read by one service. A documentation update. The blast radius is essentially contained — if it is wrong, only one thing breaks.

**Small blast radius:** A bug fix in a method that is called from three places. A new endpoint that adds to an existing API surface without changing existing endpoints. A new table that is only read by new code. If this goes wrong, a small number of paths are affected.

**Large blast radius:** A change to a shared base class or utility. A change to an API endpoint with external consumers. A database schema migration on a widely-used table. A change to the authentication middleware. If this goes wrong, many things break.

Quick Flow is appropriate for zero and small blast radius changes. Large blast radius changes — even simple-seeming ones — benefit from a proper story file, an architecture review, and a formal code review cycle. The temptation to use Quick Flow for large blast radius changes because they seem conceptually simple is one of the most common Quick Flow misuse patterns.

## Quick Flow Chaining

A single Quick Flow session implements one coherent change. But sometimes a feature requires several related Quick Flow changes — a new API endpoint, a new service method it calls, a new test for each. These can be implemented as a chain of Quick Flow sessions.

The key principle for chaining: each session in the chain should produce working, reviewable code before the next session begins. Do not open a Quick Flow session for the endpoint, leave it half-implemented, and immediately open another session for the service method. Complete each change, review it, and merge it before starting the next.

This principle applies because each Quick Flow session loads fresh context from the project's files. A session that follows a completed, merged previous session has a clean codebase to work from. A session that follows an unreviewed previous session is working on top of potentially incorrect code — and any errors from the first session compound into the second.

The exception to this rule is when two changes are so tightly coupled that implementing them independently would produce a broken intermediate state. In that case, the coupling itself is a signal that the change is too large for Quick Flow and should be implemented as a proper story.

## Measuring Quick Flow Quality Over Time

Teams that use Quick Flow extensively should periodically review the patterns in their spec files and code review outputs. These patterns reveal whether Quick Flow is being used appropriately or whether scope is creeping.

**Signs that Quick Flow is working well:**

- Spec files are consistently short (one or two paragraphs)
- Code review outputs are consistently clean or have only minor findings
- Implementation sessions complete without mid-session clarifications
- The changes stay within their stated scope

**Signs that Quick Flow scope is creeping:**

- Spec files are long and reference multiple components or systems
- Code review outputs consistently have multiple findings
- Implementation sessions frequently surface decisions that were not in the spec
- The changes regularly touch more files than the spec anticipated

When these patterns appear, the team should review its Quick Flow selection criteria. The changes that are producing complex specs and review findings are probably above the Quick Flow threshold and belong in the full story workflow.
