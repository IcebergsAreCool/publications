# Chapter 18: BMad for Developers

*This chapter speaks specifically to developers — the people who implement stories, run code reviews, work within the build cycle, and ultimately produce the software that BMad's planning phases exist to enable.*

It covers the complete developer experience inside BMad: the daily implementation rhythm, how to read and use the context documents that make each session precise, the fresh chat rule that keeps quality consistent, course correction when plans change, and the retrospective habit that makes the project context file more valuable with every sprint.

## The Developer's Experience in BMad

From a developer's perspective, BMad transforms the most frustrating part of software development: the gap between "what was asked for" and "what I need to know to build it." Traditional tickets leave too much unsaid. BMad stories leave almost nothing unsaid.

By the time a story reaches you in Phase 4, it has passed through three layers of structured thinking — analysis, planning, and solutioning — and has been informed by the PRD, the architecture document, and the project context file. You are not interpreting a vague requirement. You are implementing a precisely bounded unit of work with complete context already assembled.

BMad does not remove developer judgment. It means it removes the wrong kind of cognitive load — the background anxiety of "am I building the right thing?" — so you can focus entirely on the craft of building it well.

---

## Your Primary Agent: Amelia

The Developer agent (Amelia) is your main counterpart in Phase 4. She is invoked with `bmad-agent-dev` and has a menu of triggers covering everything in the implementation cycle:

| Trigger | Workflow | Purpose |
|---|---|---|
| `DS` | `dev-story` | Implement a story end-to-end |
| `QD` | `quick-dev` | Quick Flow for small, well-understood changes |
| `CS` | `create-story` | Prepare a story file for implementation |
| `CR` | `code-review` | Multi-layer adversarial code review |
| `SP` | `sprint-planning` | Initialize sprint tracking |
| `ER` | `bmad-retrospective` | Retrospective after an epic completes |
| `QA` | `qa-generate-e2e-tests` | Generate API and E2E tests for implemented features |
| `IN` | `forensic-investigation` | Deep diagnostic investigation of stubborn or unclear failures |

Amelia's quality depends directly on the context she receives. The more complete the story file, the architecture document, and the project context — the more precisely she implements. For every story session, the documents are the briefing; the chat session is the execution.

---

## What a Developer Day Looks Like in BMad

A typical implementation day in a BMad project has a clear, repeatable rhythm. There is no ambiguity about what to work on next and no need to parse a vague ticket.

**1. Check sprint status**

Open `sprint-status.yaml` directly, or ask Amelia for a summary. The file gives you an unambiguous view of what is pending, in progress, or done — and what the dependency sequence is. Pick the next pending story whose dependencies are all complete.

**2. Open a fresh chat — always**

Every workflow starts in a clean session. No exceptions. See the section below on why this matters.

**3. Prepare the story (if not already prepared)**

```
bmad-agent-dev
> CS
```

If the story file already exists — prepared by John during Phase 3 — skip this. If you are working from an epic that still needs story-level detail, `create-story` expands it into a complete implementation-ready file with acceptance criteria, technical context, and architecture references. Spend five minutes reviewing the story file before starting implementation. If anything is unclear, clarify it now rather than discovering the ambiguity mid-implementation.

**4. Implement the story**

```
bmad-agent-dev
> DS
```

Amelia reads the story file, architecture document, and project context. She implements the code, writes the tests, and validates each acceptance criterion. She does not stop until all criteria are met. If she encounters a decision the story did not address, she surfaces it explicitly rather than making a silent assumption — that surface moment is your cue to either provide direction or trigger `correct-course` if the decision has architectural implications.

**5. Run code review in a fresh chat**

```
bmad-agent-dev
> CR
```

Fresh chat. New perspective. The review applies three adversarial lenses against the story, the architecture, and the project context. Treat HIGH severity findings as blocking before the story is marked done. MEDIUM findings are strong recommendations. LOW findings are style and quality observations.

**6. Address findings, update sprint status, move to the next story**

Update `sprint-status.yaml` to mark the story done. The epic is complete when all its stories are done — at which point run the epic retrospective before starting the next epic.

---

## The Fresh Chat Rule — Why It Matters for Developers

The fresh chat rule is the single most important operational habit in BMad, and it matters most for developers because implementation sessions are the longest and most context-heavy in the workflow.

Here is what happens in a long chat: every message re-sends the full conversation history. A 50-turn implementation session that transitions into a code review carries thousands of tokens of intermediate drafts, abandoned approaches, and exploratory back-and-forth that the reviewer does not need. The reviewer has priors from watching the code being written. It is anchored to the developer's perspective and less likely to catch what an independent eye would see.

A fresh code review chat has none of that baggage. It reads the final code, the story file, and the architecture document. It is adversarial. It finds things the implementation chat missed because it has no priors.

**Practical rule:** One story, one implementation chat. One review, one review chat. Done.

---

## Understanding Your Context Documents

**`sprint-status.yaml`** — the project's progress tracker. Which stories are pending, in-progress, or done. Which epic they belong to. What the dependency sequence is. Read this at the start of every work session.

**The story file** (`story-{slug}.md`) — your primary implementation brief. Contains: technical context, acceptance criteria (each a testable assertion), implementation notes specifying which files to touch, the explicit scope boundary, and dependency flags. If something is unclear, clarify before starting — not after.

**`architecture.md`** — the technical constitution of the project. Which pattern to use, which naming convention applies, why a technology was chosen, what the interface contract between components is. Read the relevant decision section before implementing anything that touches an architecture boundary. Never implement a pattern that contradicts a decision section without first triggering `correct-course`.

**`project-context.md`** — the project's coding conventions. Naming patterns, injection styles, test conventions, API error formats, security rules. Amelia reads it automatically — so does the code reviewer. Your code will be checked against it.

---

## Reading Story Files Like a Professional

**Context block** — which epic, which phase, which previous stories this depends on. Dependencies are gates — do not start a story if its dependency is not done.

**Technical context block** — references the architecture sections relevant to this story. This is your map of which parts of `architecture.md` to read before writing a line of code. Do not skip this block.

**Acceptance criteria** — the definition of done. Each criterion is a testable assertion. When finished, go through every criterion one by one and verify it. If a criterion cannot be verified, flag it before marking the story done.

**Implementation notes** — specific files to create, modify, or extend. The story file names the files because the architect who created it knew which components were affected.

**Out of scope** — explicit statements of what this story does not do. This block prevents you from building the next story's features while implementing this one.

---

## Quick Flow — When to Bypass the Full Cycle

**Use Quick Flow when:** the change is small and well-understood, you can specify the complete intent in a few sentences, the change does not introduce new architectural patterns, and the expected implementation time is a few hours or less.

```
bmad-agent-dev
> QD
```

Quick dev collapses clarification, specification, implementation, and review into a single focused session. Right-sized process for right-sized work.

**Do not use Quick Flow for:** changes that introduce new patterns, features requiring PRD or epic coordination, security-critical paths, or work large enough to benefit from acceptance criteria.

When in doubt, the cost of creating a proper story file is thirty minutes. The cost of implementing the wrong thing without one is a sprint.

---

## Course Correction During Implementation

Real projects diverge from plan. When this happens, do not silently work around it:

```
bmad-agent-dev (or bmad-pm)
> CC
```

Describe the change: what was planned, what you discovered, what the options are. The workflow reconciles the change against the PRD, architecture, and outstanding stories — updating them coherently rather than leaving documents out of sync with what was built.

**Common scenarios that warrant `correct-course`:**

- A library has a behaviour difference that changes the implementation approach
- An infrastructure constraint surfaces that was not in the PRD
- A stakeholder requirement changes mid-epic after stories are already written
- A security review finding requires an architecture change

A divergence not surfaced through `correct-course` creates documentation debt that compounds over the project lifetime.

---

## Running Tests and Maintaining Coverage

After each epic — or after any significant feature implementation:

```
bmad-agent-dev
> QA
```

Tests are generated using your project's existing framework. For a Quarkus backend, JUnit 5 with RestAssured. For Angular, Jasmine or Playwright. Standard framework APIs only — no custom abstractions, no hardcoded waits, no order dependencies.

**Amelia's test quality principles:**

- Every acceptance criterion has at least one corresponding test assertion
- Error paths (4xx, 5xx, validation failures, authorization rejections) are tested alongside the happy path
- Security-relevant endpoints have authorization boundary tests: valid auth, wrong role, no auth, expired token
- Test names read as feature documentation — a failing test tells you exactly what broke

---

## Retrospectives — Learning After Each Epic

```
bmad-agent-dev
> ER
```

The retrospective produces two outputs: a retrospective document capturing lessons — and updates to `project-context.md` reflecting new conventions discovered during implementation. The project context update is what matters long-term. Every epic teaches the team something about how this codebase behaves. If those lessons land only in the retrospective document, the next epic's agent repeats the same discoveries. If they land in the project context, every subsequent session inherits them automatically.

---

## Developer Anti-Patterns to Avoid

**Anti-pattern 1: Implementing without reading the story fully.** The implementation notes and out-of-scope blocks exist for a reason. Skipping them causes scope creep and stories that fail review.

**Anti-pattern 2: Continuing implementation in the review session.** Code review and implementation require different cognitive modes. Same chat pollutes the review with implementation anchoring. Fresh chat, every time.

**Anti-pattern 3: Using Quick Flow for architectural changes.** The moment a change introduces a new pattern, it needs a story file — because the project context needs updating.

> **Warning:** Silent workarounds are the most expensive mistake in Phase 4. A five-minute `correct-course` conversation is always cheaper than the documentation debt that accumulates when implementation silently diverges from the plan.

**Anti-pattern 4: Silently working around planning gaps.** When a story is unclear, when the architecture doesn't cover a case, when a dependency is wrong — surface it. The cost of a five-minute `correct-course` conversation is vastly lower than implementing the wrong thing.

---

## BMad and Your Existing Tools

**Version control:** `_bmad-output/` is committed alongside the code. PRs include the story file that describes the change — giving reviewers full context automatically.

**Issue tracking:** BMad story files are the detailed implementation spec; your issue tracker is the higher-level planning layer. They coexist — the story file references the ticket ID, the ticket links to the story file.

**CI/CD pipelines:** Tests Amelia generates run in CI without modification. The TEA module designs quality gates distinguishing fast gates (unit tests on every commit), medium gates (integration tests on every PR), and full gates (E2E and performance before release).

**MCP integrations:** Agent overrides (Chapter 12) configure Amelia to call Context7 for library documentation, Linear for story lookup, or any MCP-connected tool — automatically, without prompting.



## Growing as a Developer Inside BMad

The BMad workflow is not just a process improvement — it is a learning environment. Developers who engage with it seriously tend to develop skills that serve them throughout their careers, regardless of whether they continue using BMad.

**Reading architecture documents:** Most developers have limited practice reading and applying formal architecture documentation. The BMad workflow requires it for every story. Over time, developers become skilled at extracting the relevant decisions from an architecture document, understanding their implications, and applying them correctly. This skill transfers directly to any project with formal architecture documentation.

**Writing precise acceptance criteria:** The story file's acceptance criteria section requires the developer to think about what "done" means before writing code. Developers who write and review many story files develop a discipline for defining completion that makes them much better at scoping their own work and estimating reliably.

**Adversarial review thinking:** The code review cycle — particularly the Edge Case Hunter and Blind Hunter review modes — builds the habit of reading code from an adversarial perspective. Developers who run many code reviews through BMad become better at reviewing their own code before submitting it, because they have internalized the questions the review will ask.

**Documentation instincts:** Working with Paige on documentation, and having documentation validated against the code, builds an instinct for what good documentation looks like and what information it needs to contain. Developers who have worked in BMad-structured projects tend to write better commit messages, better inline comments, and better README files, because the same clarity instinct applies.

## The Developer as Architecture Guardian

In Phase 4, the developer is not just an implementer — they are a guardian of the architecture. Each story is an opportunity to either reinforce or erode the architectural decisions made in Phase 3.

Reinforcement happens when the implementation applies the patterns in `architecture.md` precisely and consistently. Erosion happens when the implementation introduces a shortcut, a different pattern, or a "just this once" exception that is not recorded in the architecture document.

The most insidious architectural erosion is silent — a developer who implements something slightly differently from the architecture document, without triggering `bmad-correct-course`, because the difference seems minor. Over many stories, these minor differences accumulate into a codebase that diverges significantly from the documented architecture. The next developer to join reads `architecture.md` and finds that it describes a different system from what exists.

The cultural norm BMad requires from developers: if your implementation would deviate from the architecture document in any way — even a way that seems obviously correct — stop and either update the architecture document through `bmad-correct-course`, or get explicit confirmation that the deviation is intentional. Silent deviations are always expensive in the long run.

## Pairing BMad with Your Existing Practices

BMad is designed to coexist with your existing development practices, not replace them. Understanding how BMad maps to common practices prevents friction during adoption.

**Git workflow:** BMad has no opinion on your Git branching strategy. Feature branches, trunk-based development, Git Flow — all work. The story file and sprint status provide the implementation context regardless of branching strategy. A recommended practice: include the story ID in the branch name (`feature/E01-S02-refresh-endpoint`) and in commit messages. This connects the Git history to the BMad planning artefacts.

**Pull requests:** The BMad code review (`bmad-code-review`) is a complement to, not a replacement for, human PR review. The agent review catches technical correctness, convention violations, and acceptance criteria gaps. Human PR review catches intent alignment, team-specific context, and the kind of judgement that requires understanding the team's strategic direction. Run the agent review first; let human reviewers see the agent's findings alongside the code.

**Pair programming:** BMad is compatible with pair programming where one developer writes code while the other drives the agent. The driver can read the agent's suggestions, ask follow-up questions, and navigate the codebase. This combination — human pair + agent + story file — can be very effective for complex stories or for onboarding junior developers.

**Test-driven development:** BMad's acceptance-criteria-first story format naturally supports TDD. The acceptance criteria are the requirements; writing the tests first that would verify those criteria is a natural extension of the BMad workflow. Amelia, when invoked in the `dev-story` mode, will produce tests alongside implementation by default — but a TDD practitioner can ask her to produce the tests first, run them (expecting failure), then implement to make them pass.

## Debugging and the Forensic Investigation Workflow

Every developer eventually encounters a failure that defies simple diagnosis — a production issue with ambiguous logs, a test that fails intermittently without an obvious cause, a performance regression that doesn't correlate with any recent change. BMad provides a structured approach to these problems through the Forensic Investigation workflow.

**Command:** `bmad-agent-dev` → `IN`

The investigation workflow is a structured debugging process rather than a free-form troubleshooting session. It applies a systematic approach:

**Evidence collection:** What do we know for certain? What does the log say happened? What does the monitoring data show? What changed recently? Evidence is distinguished from hypothesis at this stage.

**Hypothesis formation:** Based on the evidence, what are the plausible explanations? Each hypothesis is stated specifically enough to be testable: "The connection pool is exhausted under load" is testable. "There's something wrong with the database" is not.

**Hypothesis ranking:** Which hypothesis explains the most evidence with the fewest assumptions? This is the most likely root cause and should be investigated first.

**Targeted investigation:** For each hypothesis (highest-ranked first), what is the smallest test that would confirm or refute it? The investigation proceeds through targeted tests until one hypothesis is confirmed.

**Root cause documentation:** The confirmed root cause, the evidence trail, and the fix are recorded in an investigation document (`investigation-{slug}.md`). This document is referenced in the story that implements the fix, and its root cause section is checked against `architecture.md` — if the root cause reveals a gap in the architecture, a decision section is added.

The value of the investigation workflow over ad-hoc debugging is that it produces a documented record of the investigation. This record is invaluable for: post-incident review, preventing the same root cause from reappearing, and onboarding developers who encounter similar issues later.
