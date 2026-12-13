# Chapter 7: Plan — UX, Architecture, and Stories

Chapter 6 settled what to build and in what order. This chapter covers the remaining planning question — how separately built parts will fit together — and the step that turns the next epic into buildable stories. Sally writes down the shared user experience, Winston writes down the shared technical decisions, Sofia attaches both to the plan, and then, just before an epic is built, she runs *epic inception* to slice it into stories. Together these replace what earlier versions called Solutioning, including its separate Implementation Readiness Check.

## Why Shared Decisions Exist

One of the most reliable observations in software engineering is that the cost of changing a decision grows steeply with time. A design choice made wrongly and caught before any code exists costs an hour to fix. The same mistake caught while building — after stories have been implemented around the wrong assumption — costs an epic. Caught in production, after users have integrated with the wrong contract and data sits in the wrong schema, it can cost months.

With AI coding agents, there is a second reason. Every build session starts fresh. When several epics, or several sessions within an epic, build against the same system without shared guardrails, each makes a reasonable local choice — and the choices collide: REST in one place and GraphQL in another, `snake_case` meeting `camelCase`, session cookies in one service and bearer tokens in the next. No individual session did anything wrong. Nobody told them what the others had decided.

Sally and Winston exist to write those shared choices down once, so every session reads them. Most small changes need neither:

| Work | UX and architecture |
|---|---|
| A clear, local change following established patterns | Usually unnecessary |
| Several related components with known constraints | Optional, depending on coordination risk |
| Several epics sharing screens, contracts, or system boundaries | Keeps independent builds consistent |
| A regulated, high-risk, or enterprise initiative | Follow your governance; architecture is normally required |

Neither changes how `bmad-build` works. Each build session still delivers one story; it simply reads the same UX and architecture files as every other session, so separately built parts fit together. Both agents also work standalone, whenever you want design or architecture help without an initiative or a ticket tree.

## When to Run Them and in What Order

At both the initiative and the epic level, run UX design before architecture, so the user experience shapes the technical choices. Architecture normally runs after Sofia has cut the initiative into epics, because Winston reads the epic boundaries to see what they share. UX can run right after slicing, or earlier to inform the PRD.

BMad does not lock you into one sequence. Swap the order when a hard technical constraint determines what the interface can do. And on an existing codebase you plan to keep, run architecture *before* Sofia slices, so Winston records the technical decisions already living in the code (Chapter 9).

You do not have to remember when to call them. Sofia prompts you at the right moments:

- **After slicing an initiative**, she offers a fresh chat with Sally for a UI initiative without UX files, and with Winston when no shared architecture exists yet.
- **Before slicing an epic into stories**, she offers Sally if the epic introduces screens or flows not yet covered, and Winston if it introduces non-trivial API contracts, schemas, migrations, or state flows.

You can decline either offer when there is no open design or technical question. Sofia records your choice in the ticket's notes, so the next person to wonder "why is there no architecture for this?" finds the answer.

---

## Designing the Experience with Sally

Without a written UX design, interface decisions are made implicitly by whichever session first builds each screen. Those decisions reflect what was technically convenient, not what users need, and they are expensive to reverse once users have seen them. A coding agent is particularly prone to this: asked to "add a password reset form," it will produce a perfectly reasonable form that matches nothing else in the product.

Work with Sally, the UX Designer (`bmad-agent-ux-designer`), whenever the interface matters to the outcome; skip her for pure backend changes or internal scripts with no user-facing surface. She captures your vision rather than imposing a house style, and records it in two peer documents:

- **`DESIGN.md`** — how the product *looks*: visual tokens, typography, spacing, components.
- **`EXPERIENCE.md`** — how it *behaves*: structure and navigation, loading and empty states, error handling, interactions, accessibility, and the key flows.

If a visual mockup ever conflicts with the written spec, the document wins. When you already have a design system — say, the company's Angular Material theme — `DESIGN.md` references its tokens and records only your additions, and `EXPERIENCE.md` covers only what behaves differently. A third file, **`BRAND.md`**, holds brand identity when Sally helps you build one.

Sally matches the depth of the work to what you need:

| UX work | What Sally covers |
|---|---|
| Quick single-flow UX | A fast, lightweight spec and wireframe for a small tool or a single screen |
| Full product and epic UX | Screen states, edge cases, interactive color themes, visual direction explorations, wireframes, and interactive HTML key-screen mockups |
| Brand identity and websites | Positioning, palettes with contrast checks, typography pairings, scalable SVG logos, an interactive HTML brand book, landing-page blueprints |
| Motivation maps and UI audits | Mapping what drives and blocks users before designing screens, or auditing an existing app for usability, responsiveness, and accessibility |
| Design-tool handoffs | Two-way work with Google Stitch, Claude Design, Figma, Penpot, or v0: sharp briefs out, exported tokens and frames folded back into `DESIGN.md` and `EXPERIENCE.md` |

At the initiative level, Sally writes the **UX system** (`ux-system-<slug>/`): the shared tokens, navigation, component and state patterns, the accessibility floor, and the flows that cross epics. At the epic level, she writes an **epic UX design** (`ux-epic-<slug>/`) that inherits the system read-only and defines that epic's screens, flows, states, microcopy, and mockups, with stable section anchors that Sofia and the build sessions can cite.

For the user management service, Sally's epic UX for sign-in and account recovery might record the reset flow's states in `EXPERIENCE.md`: the request form; "check your email," shown whether or not the address exists, so the page cannot be used to discover accounts; the link expired; and the new password accepted. That one decision about the confirmation message is a security property as much as a UX one — and once it is written down, no build session will "helpfully" report that an address is unknown.

During `bmad setup`, you can point the `design_system` setting at any `DESIGN.md`, brand guide, CSS token file, or folder of design files, so every future UX run and every visual page BMad generates inherits your brand automatically. When design decisions change later, ask Sally to update the files rather than editing tickets by hand.

---

## Settling Shared Technical Decisions with Winston

Winston, the System Architect (`bmad-agent-architect`), writes the shared architecture: a short document that records only the calls two builders could make incompatibly.

### The Filter That Keeps It Short

Version 6 architecture documents tried to capture every technical decision at a level where a developer could implement any story without making one. Version 7 applies a strict filter instead. A decision belongs in the shared architecture only when all three are true:

1. If two people built separate parts independently, they could pick incompatible approaches.
2. The choice is not obvious.
3. It involves a real trade-off.

Everything else is left to the coding sessions, and the document says so explicitly. Each recorded call gets a stable decision ID that epics and stories can cite.

The filter is what makes the document useful. A forty-page architecture is skimmed by people and half-read by agents; a short one that holds only the load-bearing decisions is read in full by every session. The details that the filter rejects are not lost — they are decided later, closer to the code, in an epic's technical design or in a build session's own plan.

### Coaching by Default

You do not need an architecture background. For each major call — application style, tech stack or starter template, data ownership, service boundaries, hosting, AI and agent guardrails — Winston lays out the realistic options, explains what each costs, states which way he leans and why, and lets you decide. He favors boring, dependable technology over fashion. On a new project, he recommends a current, well-supported starter, verifying versions on the web before pinning them. On an existing codebase, he reads the code first and ratifies the conventions already working in production instead of rewriting them, deciding only what your new work adds or changes.

The questions are the same ones a good architect has always asked — what happens at scale, what happens when this dependency is unavailable, what are the alternatives and why is this one better — and they are not obstacles. They are the mechanism by which wrong assumptions are caught while they are still cheap.

### The Architecture Spine

For an initiative, Winston writes the **architecture spine** (`arch-spine-<slug>/`). It is a terse build substrate, scaled to the stakes: a small standalone app may need only its paradigm, a few decisions, its conventions, and its stack; a multi-epic platform earns more. Its sections:

- **Context and inherited invariants** — links to the initiative and PRD, citing the OKRs with their numeric bounds and the invariants by ID.
- **Coupling radar** — a sweep of every "saved for this epic" note in the PRD, extracting the patterns that cut across epics: shared events, the auth and session model, queues, caching, audit.
- **Design paradigm and boundaries** — layers or services, which module owns which core entity, the auth and audit backbone, and the telemetry that will prove the OKRs, with a dependency diagram.
- **AI and probabilistic boundaries** — when the system uses an LLM, retrieval, or agents: deterministic code stays in charge of auth, money, and state; fallbacks for outages and low confidence; evaluation gates and spending caps.
- **Invariants and decisions** — the numbered `AD-n` decisions.
- **Consistency conventions** — naming, ID and date formats, error envelopes, logging, configuration.
- **Stack** — verified current versions.
- **Structural seed and operations** — deployment, environments, backups, scaling, service-level rails, cost envelope, a minimal directory scaffold, and an entity diagram with names and relationships only.
- **Contract index** — pointers to the contracts several epics share, owned inside the epics' own technical designs.
- **Capability map** — which epic lives in which module, governed by which decisions.
- **Explicitly deferred decisions** — what waits for an epic's technical design, which epic owns it, and what triggers revisiting it.

Every decision follows the same compact shape. For the user management service:

```markdown
### AD-1 — Keycloak owns identity
- **Binds:** all
- **Prevents:** a second user store drifting from Keycloak; passwords reaching the service (INV-1)
- **Rule:** The service shall read identities and roles from Keycloak over OpenID Connect and shall store only profile data keyed by the Keycloak user ID.
- **Why:** One source of truth for credentials; Keycloak already handles reset tokens and lockout.

### AD-2 — Native executable in production
- **Binds:** all
- **Prevents:** slow scale-out during sign-in peaks
- **Rule:** The Quarkus service shall ship to production as a native executable; development and tests run in JVM mode.
- **Why:** New pods must serve traffic within two seconds (OKR-3 Passable). See decision record.
```

*Binds* names the epics a decision governs. *Prevents* names the collision it exists to stop — the clearest test of whether it belongs at all. *Rule* is one testable sentence. Before settling a decision, Winston checks it against the numeric *Passable* and *Good* bounds of the OKRs and against every invariant, so no architectural choice quietly makes a target unreachable. Decision IDs stay stable for the life of the project: a changed decision is amended in place, and a retired ID is never reused, so a story citing `AD-2` always means the same thing.

### Decision Records

The spine says *what* was decided in one line. When a call deserves its full reasoning — and the important ones do — Winston writes a separate **decision record**, the BMad name for an ADR (architecture decision record). This reverses the advice of the first edition, which kept every decision as a section inside one living `architecture.md`. Version 7 keeps the spine terse for the agents that read it in every session, and keeps the reasoning in a record that people read when they need it.

A decision record holds the status, the context, the decision drivers, the options considered, the decision, its consequences, how compliance will be confirmed, and links. For the native build:

```markdown
# Native executable for the user management service

## Status
Accepted, 2026-12-10. Implements AD-2.

## Context
The service runs on Kubernetes and scales out during sign-in peaks at the start
of each working day. OKR-3 requires new pods to serve traffic within two seconds
(Passable) or one second (Good).

## Decision drivers
- Start-up time under autoscaling (OKR-3)
- Memory per pod
- Build time and library compatibility

## Options considered
- **JVM mode:** fastest builds and full library compatibility; start-up of
  several seconds misses OKR-3 Passable.
- **Native executable:** start-up well under a second and lower memory;
  builds take minutes, and some libraries need extra configuration.
- **Keep extra replicas warm:** no build change, but pays for idle pods all day
  and still fails on unexpected peaks.

## Decision
Build a native executable for production. Develop and test in JVM mode.

## Consequences
+ New pods are ready well inside the OKR-3 Good bound
+ Lower memory per pod reduces cluster cost
- CI native builds take several minutes
- Every new library must be checked for native compatibility

## Confirmation
The CI pipeline fails if the native executable takes longer than one second
to report ready.

## Links
- arch-spine-user-management.md, AD-2
```

The value is not the decision itself — that is visible in the code. It is the *why*. Two years later, when someone asks "can we drop the native build to speed up CI?", the record answers three questions at once: why it was done this way, what would break if it changed, and which alternatives were already evaluated. Without it, the reasoning leaves with the people who held it.

### Epic Technical Designs

The spine deliberately stops short of table columns, field lists, and endpoint payloads. Those belong in an **epic technical design** (`arch-epic`), which Winston writes when an epic's turn arrives and it introduces non-trivial contracts. It is designed against the live code that earlier epics have already shipped: the story seam contracts (what one story hands the next), data schemas and migrations, component and state flows, and any local decisions, numbered above the highest `AD-n` already used so no ID is ever allocated twice. Shared contracts can be written as a `contract.yaml` that the spine's contract index points to. It does not list files or tasks per story — `bmad-build` plans those against the actual code at build time.

### Winston's Other Work

Shared architecture is the most common job, but Winston coaches twelve kinds of technical document:

| Technical work | What it covers |
|---|---|
| Architecture spine, epic design, enterprise architecture | Shared decisions for an initiative, one epic against live code, or several coupled initiatives |
| Solution design | A technical RFC for a review board, partner, or client |
| API design | Public API, webhook, or partner contracts with versioning and error rules |
| Technology evaluation | Weighted build-versus-buy or vendor comparison, with total cost of ownership |
| Migration plan | Data, platform, or API migrations with parity proof and rollback gates |
| Decision record | One technical choice, its rejected alternatives, and its trade-offs |
| Production readiness | Service-level objectives, capacity, recovery, and a go/no-go verdict before launch |
| Postmortem | A blameless incident timeline, contributing factors, and actions |
| Security review | A review against the OWASP Top 10, STRIDE, or a custom threat catalog (Chapter 14) |
| Agent readiness | An audit of what slows AI coding agents down in an existing codebase (Chapter 9) |

He can also update an existing architecture document when the system evolves, or validate one read-only to find gaps without editing it.

### The Architect's Habits

The templates encode four habits that good architects have always practised, and it helps to recognize them when Winston asks a question that seems premature:

**Constraint propagation.** Winston traces the OKR bounds and invariants through every layer. A one-second start-up bound implies a native build. A native build implies checking every library for compatibility. That chain surfaces in planning, not after the first load test.

**Interface first.** Boundaries are defined by what crosses them — the contract index, the story seam contracts, `contract.yaml` — before their internals are specified. That is what lets two epics, or two engineers, build in parallel.

**Failure modes.** For each boundary, he asks what breaks first. What happens when Keycloak is unavailable? When the mail server queues for ten minutes? When the model behind an AI feature returns nonsense? The answers become fallbacks, timeouts, and service-level rails in the spine.

**Justified choices.** Every load-bearing choice comes with the alternatives it beat. "We chose X because it's better" is not a justification until it says better than what, for whom, and at what cost.

---

## Attaching the Files to the Plan

A UX design or a shared architecture helps coding sessions only when they know to read it. When Sally or Winston finishes, ask Sofia to adopt their files:

```text
/bmad-agent-po adopt the design and architecture
```

Sofia links the files into the initiative's or epic's references and makes sure every affected story cites them. Build sessions then load the visual tokens, screen states, and technical contracts beside the story automatically. Winston reminds you of this step when his document finishes.

Either specialist can also run for a single epic when the initiative-level work left details open. Epic-level files live inside that epic's folder; Winston inherits the initiative's decisions and records only what the epic adds, and Sally covers only the screens and flows that epic introduces.

> **Three ways this goes wrong:** deciding API conventions "as you go," documenting every minor implementation detail, and writing the architecture once and never updating it. Record only the decisions that cross boundaries — and when one changes mid-flight, update it with Sally or Winston and tell Sofia (Chapter 8).

---

## Epic Inception: Planning the Next Epic's Stories

**Epic inception** is the just-in-time planning pass right before you build an epic. It turns the epic's thin outline into a refined spec, any epic-specific UX or technical design it needs, and a few complete stories that coding agents can build and a person can verify. Run it only on the epic you will build next. Later epics stay as outlines until their turn, so what the first epic teaches you can still reshape them.

Run it when the initiative is split into epics and you are ready to start one, when an epic's stories have not been planned yet, or when a change mid-flight has made them stale.

### Step 1: Refine the Epic

Name the epic you want to prepare:

```text
/bmad-agent-po refine the sign-in and account recovery epic
```

Sofia reads the epic outline and the initiative requirements it covers. If the epic still has open product questions — how a flow behaves, a business rule, how success is measured — she stops and recommends a fresh chat with John for an epic PRD inside the epic's folder. She never runs John inside her own chat; each specialist gets a clean session. When everything is settled, or when you tell her to proceed without an epic PRD, she derives the epic's requirements directly from the initiative and the notes saved for this epic.

Before slicing, she checks whether the epic needs design or technical alignment, and offers a fresh chat with Sally for screens and flows without an epic UX design, or with Winston for contracts, schemas, migrations, or state flows without an epic technical design. For open technical or domain questions, `bmad-deep-recon` can research them first. Every finished document lands in the epic's folder. Once the epic's requirements are settled with no blocking questions, Sofia marks the epic refined.

### Step 2: Plan the Stories

```text
/bmad-agent-po plan the sign-in and account recovery epic's stories
```

If John wrote an epic PRD with a story slice map, Sofia adopts its boundaries and coverage and shows the list once for your confirmation. Otherwise she drafts the whole epic, brings you any unknowns that must be settled first, and presents each story with what it delivers, how you will verify it, which requirements it covers, and which earlier stories it waits on.

Before asking for your approval, fresh check agents verify three things: that every requirement is covered by some story, that the dependencies have no cycles, and that no shared setup or handoff prerequisite is missing. Adjust sizes, order, and dependencies until the plan looks right; the checks run again on every change. Approving this breakdown is the fourth of the five sign-off points from Chapter 2.

Once you approve, Sofia writes the ordered list into the epic's `tickets/tickets.toml`, linking the UX and architecture files. By default she then writes a full **refined story file** for every story in the epic and asks you to approve them. If you prefer to keep later stories light until you reach them, tell her to detail only the next one now.

### What Makes a Good Story

The first edition taught the INVEST criteria for stories. Version 7 keeps their spirit and changes their shape. A story is **one complete user capability a person can see working end to end and verify in one sitting** — and stories are intentionally chunky. Most epics hold one to three of them, not a long list of tiny tasks.

- **Implementation steps are not tickets.** Migrations, endpoints, views, and tests belong in the build session's own plan. A build session handles one goal of roughly 500 changed lines, not counting tests; if a story takes more than one session, the next session continues from the same plan.
- **Every story is verifiable on its own.** Sofia merges slices that cannot be checked independently, and splits a story rather than leaving placeholders to be wired up later.
- **Setup, tests, rollout.** Initial setup belongs in the first story that needs it, tests go in every story, and production rollout belongs in the final story.
- **Risk first.** The first story proves the riskiest end-to-end path early. Inside a large story, `bmad-build` often starts with a thin vertical slice across every layer and expands from there — sequencing that lives in the build plan, not in extra tickets.
- **No cleanup stories.** Work deferred during builds does not become a story; the retrospective at the end of the epic collects it (Chapter 8).

Mapped against INVEST: *Independent* becomes explicit `after` dependencies, checked for cycles. *Valuable* becomes "a person can see it working." *Estimable* is gone, along with estimation. *Small* becomes "verifiable in one sitting." *Testable* becomes EARS requirements with a verification table.

### The Refined Story File

A refined story file (`tickets/story-<slug>.md`) is what a build session reads first and trusts. For the user management service:

```markdown
---
id: 2
type: story
title: "A user resets a forgotten password"
parent: epic-sign-in-and-recovery
covers: [E01-REQ-04, E01-REQ-05, E01-REQ-06]
okrs: [OKR-1]
invariants: [INV-1]
context:
  - _bmad-output/initiative-user-management/tickets/epic-sign-in-and-recovery/ux-epic-sign-in-and-recovery/EXPERIENCE.md
  - _bmad-output/initiative-user-management/arch-spine-user-management/arch-spine-user-management.md
after: [1]
refined: true
hitl: false
risk: high
---

# A user resets a forgotten password

## Description

A user who forgot their password requests a reset from the sign-in page and
sets a new password through Keycloak, without calling the helpdesk.

## Requirements

- **E01-REQ-04 — Reset request:** WHEN a user submits an email address on the reset form, the service shall ask Keycloak to send that account an update-password email.
- **E01-REQ-05 — No account discovery:** WHEN a user submits an unknown email address, the reset form shall show the same confirmation as for a known address.
- **E01-REQ-06 — Expired link:** IF a user opens a reset link older than 30 minutes, THEN Keycloak shall refuse it and the app shall offer a new request.
- **E01-REQ-07 (OKR-1) — Reset telemetry:** WHEN a reset completes, the service shall record a reset-completed event.

## Invariants & Boundaries

- Binding invariants: `INV-1` (credentials stay in Keycloak), `AD-1` (Keycloak owns identity)
- Must not change: the sign-in flow delivered by story 1.1.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-04 | Known address submitted | Keycloak sends an update-password email | Integration test against Keycloak dev service |
| E01-REQ-05 | Unknown address submitted | Same confirmation page, no email sent | Angular component test and API test |
| E01-REQ-06 | Link opened after 31 minutes | Link refused; "request a new link" shown | End-to-end test |

Verify: Request a reset for a test account, follow the email link, set a new password, and sign in with it.

## References

- parent — epic-sign-in-and-recovery.md, section Requirements
- design — ux-epic-sign-in-and-recovery/EXPERIENCE.md#password-reset
- architecture — arch-spine-user-management.md (AD-1)
```

Each requirement is a flat, atomic EARS clause: one `shall`, active voice, a named subject, at most about 25 words, no vague qualifiers, and `IF … THEN` lines for the failure paths. Each cites its parent requirement ID verbatim, so `tickets.py trace` can follow it back to the PRD. The verification table pairs every requirement with an input, an observable output, and a check method, and the `Verify:` line gives one end-to-end check that someone who did not build the story can run.

Notice what the story does *not* contain. The first edition's ideal story named the resource class, the service method, the token table, and the HTTP status codes. Version 7 deliberately keeps file and task lists out of the story: the build session plans those against the actual code when it starts, which is the moment it knows the code best. What makes the story architecturally informed is no longer a list of class names but its links — to the decisions it must obey (`AD-1`), the invariant it must keep (`INV-1`), and the exact `EXPERIENCE.md` section it implements. The build session that reads it cannot invent a second user store or reveal whether an address exists, because both are ruled out in writing.

A story file whose behavior is wrong is still the most expensive document in the tree to get wrong, which is why Sofia asks for your approval (`refined: true`) before any build picks it up. Read the requirement lines and the verification table yourself. If a story's scope changes later, or you left later stories light, ask her to refine or refresh one before building it:

```text
/bmad-agent-po refine story 1.3
```

### Step 3: Decide Who Builds What

Build the risky and foundational stories interactively with `bmad-build`, so you can guide the patterns that later stories will follow. Stories whose behavior and contracts are already settled can run unattended with `bmad-build-auto`, where nobody answers questions mid-run (Chapter 11).

- Tell Sofia when a story includes real-world human steps — requesting a Keycloak realm from the platform team, configuring the production mail relay — so she marks it `hitl` and unattended runs skip it.
- If you plan to run stories unattended, Sofia asks whether any of them should pause for your approval before coding starts, or after it finishes before the next one begins. She proposes a pre-coding pause on the risky ones.

Before starting an unattended run, have her review the set with you:

```text
/bmad-agent-po review the stories
```

---

## What Replaced the Implementation Readiness Check

Version 6 ended Solutioning with `bmad-check-implementation-readiness`: one gate, run once for the whole project, returning PASS, CONCERNS, or FAIL. Version 7 removes the separate gate and builds each of its checks into the step where the problem would arise:

| Version 6 readiness check | Where it happens in version 7 |
|---|---|
| Every PRD requirement covered by a story | Sofia's coverage check at slicing and epic inception; `tickets.py trace` from PRD to story |
| Stories consistent with the architecture | Stories cite `AD-n` decisions and contracts; Winston checks every decision against OKR bounds and invariants |
| Stories specific enough to implement | Refined story files with EARS requirements and a verification table, approved by you |
| Stories coherent with each other | Fresh check agents for cycles and missing prerequisites; the `unpinned_after`, `undeclared_after`, and `order_conflict` flags in `tickets.py status` |

The checks did not disappear; they moved closer to the work and run more often. The old gate checked a whole project's plan once, at a moment when most of it was weeks from being built. The new checks run for the next epic only, against a plan that is days from being built and informed by everything the previous epics taught you.

## Teams, Solo Developers, and Distributed Teams

The value of shared design and architecture changes with the shape of the team.

**For solo developers**, the value is mainly in getting decisions out of your head. When you are the architect, the product manager, and the developer, decisions kept in your head are invisible to future you — and to every fresh build session, which knows nothing you did not write down. Explaining a choice to Winston often surfaces a better alternative; articulation is itself a quality check. Keep the spine small, but keep it.

**For teams**, the shared architecture is also a coordination contract. Without it, each engineer — and each engineer's agent — interprets the requirements independently and makes different technical decisions, producing a codebase that is internally inconsistent even when each part is correct. With it, several engineers can build different epics in parallel against the same rules.

**For distributed teams**, it matters most of all. The informal coordination of a shared office — the architect walking over to clarify a boundary — does not happen across time zones. The spine and the decision records substitute for it, which is why it pays to record the decisions that cross boundaries a little more completely than a co-located team would.

## Architecture Debt and How to Avoid It

Technical debt is usually discussed in terms of code quality. Architecture debt is discussed less often but costs more: the decisions that were never made explicitly, resulting in an architecture that nobody designed and nobody fully understands. It accumulates in three ways:

**Default architecture.** Each builder picks the most familiar approach — the one from their last project, or the one the model saw most often in training. Each choice is reasonable; together they are three architectures in one codebase. Winston's filter targets exactly these decisions: the ones two builders could make incompatibly.

**Emergent architecture.** The structure that emerges from a series of local implementation decisions reflects the order in which features happened to be built. It is coherent to nobody. The spine's boundaries and conventions give each session a shape to build into instead.

**Deferred architecture.** Decisions are put off — "we'll figure that out when we need it" — until making them requires a rewrite rather than a refactor. Version 7 does defer decisions, deliberately: the spine's *Explicitly deferred decisions* section names each one, the epic that owns it, and the trigger to revisit it. The difference between debt and a plan is whether the deferral is written down.

None of this requires a large document. It requires that the few decisions that matter are made explicitly, recorded where every session reads them, and kept up to date when they change.
