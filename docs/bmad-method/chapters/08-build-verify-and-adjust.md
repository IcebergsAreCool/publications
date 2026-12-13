# Chapter 8: Build, Verify, and Adjust — Story by Story

This is where plans become code, and where most of your time with BMad will be spent. The chapter covers the last two activities: **Build and verify**, which turns one story at a time into reviewed, committed code, and **Learn and adjust**, which judges a finished epic as a whole, routes changes back to the right document, and turns lessons into rules for the next epic. The examples come from the first epic of the user management service: sign-in and account recovery, built with Quarkus, Angular, and Keycloak.

## Overview

Every change, whether a planned story or a one-line request, follows the same loop:

| | Build and verify |
|---|---|
| **You start with** | A ready story from the ticket tree, or one change a person can verify end to end |
| **You produce** | Updated code and tests, a local Git commit, and a build plan recording the run and its status |
| **It is done when** | You check the result and mark the story done; the build itself stops at `built` |
| **Skip it when** | The edit is tiny and low risk: ask your coding tool directly |
| **What comes next** | The next ready story, or Learn and adjust when an epic finishes |

```mermaid
flowchart LR
    S[Ready story] --> B[bmad-build:<br/>plan, implement,<br/>self-review, commit]
    B --> BU[Status: built]
    BU --> V{Verify}
    V -->|optional| CR[bmad-code-review]
    V -->|optional| W[bmad-walkthrough]
    V -->|optional| T[bmad-qa-generate-e2e-tests]
    V --> D[You tell Sofia:<br/>mark done]
    D --> N{Epic finished?}
    N -->|no| S
    N -->|yes| R[bmad-retrospective]
    R --> C[Sofia closes the epic]
```

### What a Build Session Reads

Before writing a single line of code, it is worth being explicit about what a build inherits from planning. `bmad-build` does not operate in isolation. When it builds a ticket, it reads:

- **The refined story file** — the precise, bounded scope of this session's work, its EARS requirements, and its verification table
- **The epic file** — the requirements and invariants the story belongs to
- **The linked UX files** — `DESIGN.md`, `EXPERIENCE.md`, and mockups, when the story cites them
- **The linked architecture** — the spine's `AD-n` decisions, the epic's technical design, and any `contract.yaml`
- **The build plans of earlier stories in the same epic** — what they decided and left behind
- **`AGENTS.md`** — the conventions of this specific codebase, which coding tools load automatically

That bundle replaces version 6's list of `PRD.md`, `architecture.md`, `project-context.md`, `sprint-status.yaml`, and the story file. The build is not guessing. It knows the constraints, the patterns, and the expected outcome before it writes anything — which is why the quality of a build can never exceed the quality of the documents it reads.

### Start with Amelia, or Pick a Skill

You do not need to memorize separate commands. Start a chat with Amelia, the Developer (`bmad-agent-dev`), and tell her in plain language what you want to build, review, test, or walk through; she picks the right skill and hands it the right files. If you already know the step you want, invoke its skill directly in a fresh chat:

| You want | Skill |
|---|---|
| Build a story or a direct change interactively | `bmad-build` |
| An independent multi-lens review of a story, pull request, or branch | `bmad-code-review` |
| To understand a change block by block, or see it run | `bmad-walkthrough` |
| API and end-to-end tests for finished features | `bmad-qa-generate-e2e-tests` |
| To run ready stories unattended | `bmad-build-auto` (Chapter 11) |
| To judge a finished epic | `bmad-retrospective` |

---

## Building One Story

### Before You Start

Open a **fresh chat** in your coding tool and make sure your Git working tree is clean — no uncommitted edits left over from earlier work — so the new commit holds only this story's changes. Then name the story:

```text
/bmad-build 1.2
```

You can name a ticket by its reference (`1.2` for entry 2 in epic 1), its file path, or its title. If your current branch name contains a ticket reference, such as `story/1.2-password-reset`, `bmad-build` detects it automatically. With no argument and no branch match, it first offers to resume any unfinished build plan, then picks the next ready story from your active initiative. When you name a story directly, it builds that story even if an earlier one has not finished — ask Sofia "what's next?" first if you are unsure what is ready.

You can also give `bmad-build` any change without a ticket: a sentence, an issue link, or a file. Chapter 10 covers that route for small changes.

### Step 1: Clarify the Target and Investigate

The first step resolves what you are building, checks that the working tree is clean and the branch sensible, and checks whether your request actually packs several independent goals. If it does, `bmad-build` offers to split them and logs the extras to `deferred-work.md`, so the session stays focused on one goal. It does not interview you up front.

It then investigates the repository silently, using subagents for deep searches where your tool supports them, so the main chat stays lean. It reads everything listed above. Whenever something looks ambiguous, it searches the docs and the code before asking you. It also scores the change's **risk** — `low`, `medium`, or `high`, by the business impact if it were wrong — starting from the risk Sofia recorded on the story.

### Step 2: Route and Plan

After investigating, `bmad-build` picks the lightest safe route:

| Route | When | What it does |
|---|---|---|
| **One-shot** | 100 changed lines or fewer, in up to five simple files | Writes a compact plan and implements in the same session, without a separate approval stop |
| **Full** | Larger than 100 lines, or more than five non-mechanical files | Writes a full plan with a code map, design notes, and acceptance criteria, then stops for approval |

Almost every story in an epic takes the full route. You can force either route in your request, or pin a default with `bmad-customize`.

On the full route, if investigation left genuine gaps that only a person can answer, `bmad-build` presents them as numbered questions with concrete options. Then you reach **Checkpoint 1**: a summary with the risk score and a link to the plan file, and three choices:

- **Approve and continue** — lock the intent and implement in this session.
- **Approve and stop** — save the approved plan at `ready-for-dev` and implement in a fresh chat with clean context.
- **Review plan** — have a separate reviewer check the plan and discuss revisions with you first.

You can also open the plan file in your editor and change it, or ask for changes in the chat, before approving. This is the cheapest moment in the whole loop to catch a mistake. Fixing a weak plan takes seconds; fixing the code built from it takes much longer.

For story 1.2 of the user management service, the exchange might look like this:

> **`bmad-build`:** Investigated story 1.2 (a user resets a forgotten password) and drafted the plan. One question the epic does not answer: when a *locked* account requests a reset, should Keycloak send the email, or should the form tell the user to contact support?
>
> **You:** Send the email; unlocking stays an administrator's job in epic 3.
>
> **`bmad-build`:** Updated the plan, risk high. Approve and continue, approve and stop for a fresh chat, or review the plan first?
>
> **You:** Approve and continue.

### Step 3: Implement and Review Itself

Once the plan is approved, `bmad-build` implements the change, runs the verification checks and tests, and launches independent review subagents on the diff. On the full route, implementation itself runs in a clean subagent that reads only the plan and its linked UX and architecture files — so the code is written from the approved plan, not from the meandering conversation that produced it.

Review triages its findings instead of dumping raw noise:

- Issues caused by this change are fixed immediately.
- Real issues that already existed and are unrelated to the goal go to `deferred-work.md`.
- If review uncovers a flaw in the plan or a missing requirement, `bmad-build` loops back to fix the plan or clarify the intent, rather than patching symptoms in the diff.

The default review depth inside a build is **quick**: one context-free reviewer reading the plan, the project rules, and the diff. For high-risk stories — and password reset is one — ask for a **thorough** review in your request. When everything passes, `bmad-build` creates a clean local commit with a conventional commit message and sets the plan's status to `built`. It never pushes without your permission.

### Step 4: Inspect the Result

The run ends with a summary of what changed, how it was verified, and what to do next: open a pull request, walk through the change, or start the next story. If anything looks off, say so in the same chat before you push. If a commit causes unexpected problems later, `git revert HEAD` undoes it cleanly; then start a fresh chat and run `bmad-build` again with a revised approach.

### The Build Plan

Every build writes a plan file beside the epic's `tickets.toml` — `story-reset-forgotten-password-plan.md` for our story — or, for a change without a ticket, a `plan-<slug>.md` in the active initiative folder. The plan holds the investigation results, the decisions made at Checkpoint 1, the verification notes, any review blocks, and the story's live status:

| Status | Meaning |
|---|---|
| `draft` | Plan drafted, waiting on open questions or approval |
| `ready-for-dev` | Plan approved, ready for implementation in this or a fresh chat |
| `in-progress` | Code and tests are being written |
| `in-review` | Self-review and triage are underway |
| `built` | Implemented, reviewed, and committed locally; waiting for your acceptance |

Its frontmatter also records the `baseline_revision` — the commit the build started from, which code review and the retrospective use to find exactly this story's changes — along with the route and the risk. Because the status lives in the plan, you can stop at any point and resume in a fresh chat. If a story needs more than one session, the next session continues from the same plan rather than splitting the ticket.

Keep the plan files in your store. They are the evidence the retrospective reads at the end of the epic.

## Why Builds Stop at `built`

A build never marks its own story done. `built` is the last status any build writes; acceptance stays your call:

```text
/bmad-agent-po mark story 1.2 done
```

This is a deliberate line. An agent that grades its own work has every incentive to pass it, and "the tests pass" is not the same as "the feature does what the user needed." The person who marks a story done has looked at it — run it, read the walkthrough, or at least read the summary and the verification table.

The line does not slow the work down. A story at `built` already satisfies the `after` dependencies of later stories, so building continues while acceptance is pending. Several stories can sit at `built` and be marked done together.

## The Rule That Makes Everything Work: Fresh Chats

> **The non-negotiable rule:** every build, every standalone review, every walkthrough, and every retrospective runs in its own fresh chat. A review run in the same chat as the implementation will miss findings that an independent session would catch.

Language models have a context window — a limit on how much text they can hold in active attention. A long conversation fills it with things that are no longer relevant: earlier drafts, superseded ideas, file contents that have since changed. As it fills, reasoning degrades in subtle ways: a pattern seen earlier gets applied where it does not fit, a detail gets missed because it has scrolled too far back to carry weight.

Fresh chats ensure each session starts with a clean, focused context. Continuity between sessions comes not from conversation history but from documents — the story file, the architecture, `AGENTS.md`, the build plan. **The documents are the memory; the chat is the session.** A new session with the right documents loaded is always more reliable than an old session with accumulated noise.

Version 7 builds this rule into the skills themselves. The full route implements in a clean subagent that sees only the plan. The quick reviewer is context-free by design. The thorough review's lenses run in parallel, independently, each without the others' conclusions. Your part is simply to open a new chat for each new step. The fifteen seconds it takes is always worth it.

---

## Verify: Code Review

Ten seconds of your attention costs more than ten minutes of model compute, and a bug that reaches production costs far more than one caught now. Code an agent has just written can and should be reviewed by independent reviewers before any person inspects it.

Every `bmad-build` already includes a review and triage stage. If you suspect more issues remain, hand `bmad-build` the story's plan while it is still at `built`, and it runs another review pass. Stop running passes once findings narrow to exotic edge cases. If a third pass still finds serious problems, the real issue sits upstream — in a weak design or unclear requirements — and another pass will not fix it.

### Running `bmad-code-review`

To review anything outside a single build — a pull request, a colleague's branch, a commit range, or a file — use `bmad-code-review` in a fresh chat:

```text
/bmad-code-review story 1.2
```

```text
/bmad-code-review Review https://github.com/acme/user-management/pull/42
```

Pass along whatever explains what the change is supposed to do: the ticket, the plan, the pull request description. Review quality depends heavily on knowing the intent; without it, reviewers can only check the diff against itself. With no target named, the skill lists the stories awaiting review and lets you pick. When you pick a ticket, it diffs every commit since that build's baseline and verifies the implementation and the tests against the story's traced `REQ`, `INV`, and `OKR` IDs. Without a plan it runs in **no-plan mode**: reviewers still find real bugs in the diff, but triage flags every ambiguous fix as a decision for you instead of guessing.

### What a Review Does

All active **lenses** review the same diff independently and in parallel. When every lens has reported, triage inspects each finding on its own merits:

- It verifies the claimed failure at the exact location, reading code outside the diff to confirm the bug actually happens.
- It assigns a severity — `low`, `medium`, or `high` — from the verified impact.
- It dismisses noise, false positives, and unsupported claims, recording the reason rather than dropping them silently.
- It routes each confirmed finding to **patch** (one clear fix), **defer** (a real bug that existed before this change), or **decision needed** (several reasonable fixes; triage lays out the options and recommends one).

Bugs introduced by the current change are never deferred. Findings land in the chat and, when reviewing with a plan, under a dated `## Code Review` block in that plan; every deferred finding goes to `deferred-work.md`. Code review never changes a ticket's status — marking a story done remains your decision.

### Choosing the Depth

| Depth | What it runs |
|---|---|
| `quick` (default inside `bmad-build` and `bmad-build-auto`) | One context-free reviewer against the plan, the project rules, and the diff; faster and much cheaper |
| `thorough` (default in `bmad-code-review`) | Four independent lenses in parallel: **Blind Hunter**, **Edge Case Hunter**, **Verification Gap Reviewer**, and **Intent Alignment Auditor**; slower, tuned to catch subtle bugs and missing coverage |

A practical team workflow uses quick review during local iteration, bumps to thorough for high-risk stories, and runs `bmad-code-review` on thorough before merging every pull request. Thorough review is slow on purpose: it is designed around the assumption that a production bug costs far more than extra compute. It also slows down when `AGENTS.md` is bloated or source files are huge, and when your coding tool cannot run subagents in parallel — if a review that usually takes minutes suddenly drags or misses obvious bugs, check that subagents are still launching.

### Reviews in CI

To review every pull request automatically, run `bmad-code-review` non-interactively — tell it not to ask questions, or make that permanent with `bmad-customize`. It then applies clear patches itself and puts open decisions at the top of its report. If your review bot must stay read-only, add `no-code` to the invocation: instead of editing code, it produces a clean handoff block that a developer or coding agent can fix from directly. You can add team-specific lenses, such as a security or accessibility reviewer, or route a lens to a different model; Chapter 13 shows how.

To review a document, a ticket, or a plan instead of code, use `bmad-review` from Core Tools: it reports findings through the lenses you name and leaves the fixes to you.

## Verify: Walk Through the Change

Automated review finds bugs. It does not make *you* understand the code you are about to ship. `bmad-walkthrough` is a guided human review: it reads a change together with its plan, spec, and commit messages, organizes it into a narrative grouped by concern — intent, broad strokes, logical slices, then peripheral edits — and walks you through one block at a time. A block finishes only when you say so. The narrative and an append-only review log live in a `walkthrough-<slug>/` folder.

On any block you can ask a question, request an edit, or pick one of seven moves:

| Move | What it does |
|---|---|
| **Second opinion** | Sends a question to a fresh subagent with no bias from the conversation |
| **Formal review** | Runs `bmad-code-review` on the riskiest block |
| **Test** | Runs the automated checks it can and guides you through manual ones, logging what was verified |
| **Drive** | Starts the application and tells you what to try yourself |
| **Demo** | Exercises the change itself and shows you screenshots or transcripts |
| **Draw** | Renders a class, sequence, or state diagram of what the code actually does, highlighting what changed |
| **Wrap-up** | Closes the session and records your review summary |

Use it after a build when you want to understand the code before opening a pull request, when reviewing a pull request that spans more than a handful of files, or when onboarding onto code someone else wrote. It does not score findings or give a verdict; it gives you understanding and control.

## Verify: Add Tests

`bmad-build` writes unit tests alongside every feature and keeps the existing tests passing. For dedicated API and end-to-end coverage on top of finished work, run `bmad-qa-generate-e2e-tests` in a fresh chat:

```text
/bmad-qa-generate-e2e-tests Create API and end-to-end tests for the password reset flow.
```

It follows the test framework your repository already uses, and proposes one if none exists. It proposes one-sentence scenarios, tagged with the story's `REQ`, `INV`, and `OKR` IDs, and waits for your confirmation; then it writes one test per scenario, each managing its own data, and runs the new tests twice to make sure they are not flaky. If a new test catches a real bug, it reports the bug and keeps the failing test rather than weakening the assertion. For deeper suites with reusable fixtures, risk-based test design, traceability audits, and release gates, the optional Test Architect module adds more (Chapter 15).

## Branches and Pull Requests

`bmad-build` commits locally on your current branch and never pushes without permission, so it fits whatever branching habits your team has:

| Strategy | How it works |
|---|---|
| One branch per epic (most common) | Create `epic/sign-in-and-recovery`, build its stories in order on it, and open one pull request after the retrospective |
| One branch per story | For larger stories or teams that prefer small pull requests: branch per story, such as `story/1.2-password-reset`, and open a pull request after each build |
| Parallel epics with worktrees | When two engineers or two agents build independent epics at the same time, use separate Git worktrees, one branch each, so every session keeps a clean working tree |

### Building in Parallel

With one shared architecture and one ticket folder per epic, several engineers can build different epics at the same time — epic 2 (self-service profile) alongside epic 3 (user administration), for example, once epic 1 has delivered sign-in. The constraint is the dependency graph: a story cannot start before the stories its `after` names have reached `built`. Sofia's "what's next?" lists exactly the stories that are ready to start, which are the ones any available engineer can safely pick up. The build plan can also record an assignee, so two people do not pick up the same story.

---

## Learn and Adjust

Every story has passed its own isolated review. Learn and adjust evaluates what no single story review can: the epic as a whole. It also handles the two other moments when the plan meets reality — a requirement that changes while you build, and findings that were deferred along the way.

| You have | Use |
|---|---|
| An epic whose stories are all built, done, or dropped | `bmad-retrospective`, then Sofia closes the epic |
| A requirement that changed while you were building | Sofia: "this changed, what now" |
| A change that breaks the PRD, the UX design, or the shared architecture | The owning agent first — John, Sally, or Winston — then Sofia |
| Deferred findings from builds | Review `deferred-work.md` with Sofia before the next epic |
| The same agent mistake in two stories or reviews | `bmad-project-context`, to record a rule in `AGENTS.md` |

### Finishing an Epic: the Retrospective

An epic ships as a sequence of stories, each built and reviewed in isolation. Isolated reviews catch local bugs; cross-story problems slip through. Several sessions each add helper code to the same module until it grows unwieldy. Two stories solve similar problems with conflicting patterns. The combined behavior drifts slightly from what the epic set out to do. The retrospective closes that gap while the diff is fresh.

Run it once every ticket in the epic is finished — `built`, `done`, or `dropped`. Stories left at `built` count; the report notes which ones you have not yet marked done. Mark several done at once if you have checked them:

```text
/bmad-agent-po mark stories 1.1, 1.2, and 1.3 done
```

Then, in a fresh chat:

```text
/bmad-retrospective 1
```

The retrospective does not rely on anyone's memory of how the epic went. It reads the evidence: the epic's spec and story list, every story file and build plan, the Git history with each story's exact commits, and the previous epic's retrospective. Before it starts, it invites you to share any going-in concerns — a story that felt rushed — and looks there closely. Then it checks:

- **Aggregate defects** — architecture drift, duplicated helpers, oversized modules, inconsistent patterns that no single story's diff exposed.
- **The whole-epic diff** — passed to `bmad-review`, with particular attention to the seams between stories, where no single session saw both sides.
- **Spec reconciliation** — `tickets.py trace`, and the shipped code and tests checked against every traced requirement, invariant, and OKR measurement, to find dropped requirements, broken invariants, or drifted behavior.
- **End-to-end behavior** — when the epic changed runtime behavior, it exercises the changed flows end to end, because passing unit tests do not prove the live system works together.
- **Follow-through** — whether the action items from the previous retrospective actually landed.

Every finding must cite concrete evidence — a file and line, a commit, a log entry. Claims without evidence are dropped.

The result is `epic-<slug>-retrospective.md` in the epic's folder, with an evidence inventory, findings, proposed action items, and a **verdict**:

| Verdict | Meaning |
|---|---|
| `accepted` | Every completion check passed |
| `accepted-with-open-items` | The checks passed, with follow-ups worth filing |
| `rejected` | A ticket is unfinished or a completion check failed; this is the default in either case unless you explicitly override it |

For the sign-in epic, it might report:

> **`bmad-retrospective`:** Verdict is `accepted-with-open-items`. All four completion checks passed. Open items: stories 1.1 and 1.2 each added their own wrapper around the Keycloak admin client; the reset email exists only in English, although the PRD saved a note for this epic asking for German too. Proposed actions: consolidate the two wrappers; add a German email template.

The retrospective proposes; you decide. It never edits the spec, the story files, or ticket statuses, and it never files tickets. Take fix-now items straight into `bmad-build`, ask Sofia to file follow-up stories or backlog bugs, and bring spec reconciliations to her as a change. It may also propose **architecture decision records** for significant technical choices that were made during implementation rather than in planning; only the ones you approve are written. To discuss the findings with several agents, ask it to "discuss it as a team" and it starts party mode grounded in the verified findings (Chapter 12). In automation, it runs headless and produces an evidence-only report and verdict.

A `rejected` verdict lists what blocks acceptance: finish the remaining story, fix with `bmad-build`, or reconcile a changed requirement with Sofia. Then run the retrospective again. It loads the existing report, reconciles it with the new commits, and resumes where it left off.

### Closing the Epic

Once you have decided what to do with the action items, ask Sofia to close the epic:

```text
/bmad-agent-po close the sign-in and account recovery epic
```

She runs a closure check against the epic's requirements and completion criteria and waits for your confirmation. If you ask her to close an epic without a retrospective, she offers to run one first. When every epic in the initiative is finished, close the initiative the same way. Closing every child never closes the parent automatically; Sofia checks the parent against its own outcome and asks you to confirm.

Then plan the next epic — epic inception, Chapter 7 — with everything this one taught you.

### A Change Mid-Flight

Requirements change while code is being built. That is not a failure of planning; it is what happens when people see working software. What matters is that the change flows through the same documents that created the plan, instead of being patched into whichever story happens to be in progress.

Tell Sofia what changed and where the decision came from:

```text
/bmad-agent-po this changed, what now: security wants reset links to expire after 15 minutes, not 30
```

She reads the affected spec and its history, its stories, the linked PRD, UX, and architecture, and the work already completed. She explains whether the underlying requirement changed or only how it is delivered, names the builds to pause and the documents that no longer hold, and proposes options: adjust the remaining stories, add a follow-up story, roll back built code, or cut scope. You make the call. Then:

- **Requirement IDs stay stable.** She updates requirements in place and tells you which stories are now stale.
- **Finished stories are never silently rewritten.** They remain the historical record; a new story carries the change. If story 1.2 was built with a 30-minute window, it stays that way, and a new story shortens it.
- **Dropped work keeps its reason.** Work that no longer belongs is marked `dropped` with a dated note, and its dependents are unblocked.
- **Upstream documents come first.** When the change invalidates the PRD, the UX design, or the shared architecture, Sofia stops and lists the fresh chats you need, in order — John, then Sally, then Winston — with a brief for each. She never edits their files herself, and finishes the replan once their updates land.

Every adjustment is logged as a dated decision in the touched tickets. Version 6 had a dedicated `correct-course` workflow for this; in version 7 it is simply one of the things Sofia does.

### Deferred Findings

Builds stay focused on one goal, so real issues spotted outside the current story are set aside rather than allowed to derail the session. Interactive builds and code reviews append them to `deferred-work.md` in the active initiative folder; unattended builds record them in each story's plan, and Amelia collects them into her summary when a batch finishes.

Nothing turns deferred items into tickets automatically. Before planning the next epic, review `deferred-work.md` with Sofia so that every item either becomes a story or a backlog bug, or is deliberately dropped with a recorded reason. A deferred list that only grows is a backlog nobody owns.

### Turning Lessons into Team Rules

A retrospective is most valuable when recurring mistakes stop recurring. When the same pitfall shows up twice — in two stories, or two reviews — feed it back into the project's standing rules:

- Run `bmad-project-context` to record the convention, build command, codebase quirk, or concrete agent mistake in `AGENTS.md`, so every future build and review session reads it automatically. For the user management service, that might be "Use `KeycloakAdminGateway` for every call to the Keycloak admin API; do not create another client."
- Use `bmad-customize` to add a custom review lens, change a default review depth, or add a team-specific planning check for Sofia, John, Sally, or Winston (Chapter 13).

Two minutes spent recording a lesson after an epic prevents the same fix in the next one.

---

## The Full Loop at a Glance

| Step | Skill | Fresh chat? | Output |
|---|---|---|---|
| Refine the epic and plan its stories (once per epic) | `bmad-agent-po` | Yes | Refined epic, `tickets.toml`, story files |
| Build a story | `bmad-build` | Yes | Plan, code, tests, local commit; status `built` |
| Extra review (optional) | `bmad-code-review` | Yes | Findings in the plan; deferred items in `deferred-work.md` |
| Walkthrough (optional) | `bmad-walkthrough` | Yes | Narrative and review log in `walkthrough-<slug>/` |
| API and end-to-end tests (optional) | `bmad-qa-generate-e2e-tests` | Yes | New test files |
| Accept the story | Sofia: "mark story done" | — | Status `done` |
| Judge the finished epic | `bmad-retrospective` | Yes | `epic-<slug>-retrospective.md` with a verdict |
| Close the epic | Sofia: "close the epic" | — | Closed epic |
| Handle a change (as needed) | Sofia: "this changed, what now" | Yes | Updated spec and stories, dated decisions |
| Record a lesson (as needed) | `bmad-project-context` | Yes | Updated `AGENTS.md` |

## The Implementation Mindset

Building is where abstract plans become concrete software, and it is worth noting what changes when it begins — and what does not.

What changes is the type of work: from deciding what and how to build, to executing, verifying, and accepting. The conversations shift from "what should we build?" to "build this, as specified, to these checks."

What does not change is the need for precision. A vague story produces vague code — code that kind-of works, tests that kind-of cover the behavior, checks that kind-of pass. The quality of a build is bounded by the quality of the planning behind it.

Teams that use BMad well treat building as a validation of their planning, not as where all the real work happens. If builds keep stopping at Checkpoint 1 with questions the story should have answered, if reviews keep finding the same kind of problem, if mid-flight changes keep arriving — the root cause is almost always in planning, not in the build.

## Sizing Without Estimates

Version 7 removed estimation, and with it the habit of sizing stories in hours or points. What remains is a simpler question: does this fit?

A **build session** handles one goal: roughly 500 changed lines, not counting tests, in a handful of files. A **story** is one capability a person can verify in one sitting; it usually fits one session and may continue across several from the same plan. The one-shot route covers changes of up to about 100 lines in at most five simple files.

The number of acceptance checks is a poor guide to size. A story with five checks may be five variations of one pattern; a story with one check that touches authentication may be the hardest in the epic. A better heuristic is the number of distinct *decisions* the story requires — each new edge case, each new contract, each new state. When a request turns out to contain two independent goals, `bmad-build` offers to split the second one out, which is the right answer: two clean sessions with fresh context beat one long session whose later half is built in a cluttered window.

## The Consistency Advantage

The most important property of a coding agent working inside BMad is not intelligence — it is consistency. It applies the same conventions and the same patterns in story 50 as in story 1. Human developers, however skilled, do not: consistency degrades under time pressure, context switching, and project fatigue.

That consistency compounds. A codebase where every story was built against the same `AGENTS.md`, the same architecture spine, and the same UX rules has coherent patterns that a new developer can learn once and apply everywhere.

It also has a precondition: the rules have to be written down. `AGENTS.md` and the spine are what produce the consistency; where they are silent, the agent fills the gaps with plausible defaults, which are never as good as the team's considered conventions. The answer is not a longer `AGENTS.md` — a bloated one slows every session and every review — but a precise one, kept lean by `bmad-project-context` and sharpened by every retrospective.

## Quality Indicators to Watch

Building produces measurable signals about the health of the planning that preceded it. Watching them lets you fix causes rather than symptoms.

**Review findings per story.** If most stories produce several findings, either the stories are underspecified — the build did not know what was expected — or `AGENTS.md` is incomplete — it did not know which conventions to apply. A healthy project has most stories pass review with zero or one minor finding.

**Questions at Checkpoint 1.** A build that keeps asking product questions is reporting gaps in the story files. Bring them to Sofia, not just to the current session.

**Mid-flight changes per epic.** If "this changed, what now" happens several times per epic, the requirements were not stable enough when the epic was refined. Each late change costs a multiple of what it would have cost in planning.

**Retrospective verdicts.** A `rejected` verdict, or the same category of open item in three consecutive retrospectives, means the lesson was not applied. The feedback loop exists to close those gaps.

**Stories waiting at `built`.** Stories that pile up at `built` without being marked done mean acceptance has become the bottleneck. That is a signal to look at how much each story asks a person to verify, not a reason to let agents mark their own work done.

**The deferred list.** A `deferred-work.md` that only grows is a backlog nobody owns. Review it before every epic.
