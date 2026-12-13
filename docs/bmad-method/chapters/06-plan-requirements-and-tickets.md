# Chapter 6: Plan — Requirements and the Ticket Tree

Plan is where an intent becomes a specification that coding agents can build from. It answers three questions before anyone writes code: what you are building, how its separate parts will fit together, and in what order to build them. This chapter covers the first and third questions: the optional PRD that John writes when people must agree, the initiative spec that Sofia writes in every case, how she cuts it into epics, and the ticket tree where all of it lives. Chapter 7 covers the second question — UX design, shared architecture, and how an epic gets its stories.

## Why Plan Exists — and When to Skip It

Plan exists for work that is bigger than one story: a single behavior a person can check in one sitting. You cannot build a coherent system from several capabilities without a coherent description of what the system should do. When the work is a bug fix or one self-contained change, Plan adds nothing, and you go straight to `bmad-build` (Chapter 10).

| | Plan |
|---|---|
| **You start with** | A clear intent from Clarify, or material you already have: an issue, notes, a brief, a PRFAQ, or an existing PRD |
| **You produce** | The initiative spec and its breakdown into buildable pieces, plus a PRD, UX design, and shared architecture when the work needs them |
| **It is done when** | Your next epic's stories are planned and you have approved them |
| **Skip it when** | The work is one story or one bug fix |
| **What comes next** | Building the first story that is ready (Chapter 8) |

The biggest change from earlier versions of BMad is where the center of gravity sits. Version 6 treated the PRD as the central document of every project; architecture, epics, and stories all sat downstream of it, and the planning phase was required. In version 7, the PRD is optional. What every later step reads is **Sofia's spec** — the initiative file at the top of the ticket tree. The PRD, when there is one, is an input to that spec, never a prerequisite for it.

That shift does not lower the bar. It moves the discipline to where it matters. A two-person team that already agrees on what to build hands its notes straight to Sofia, and she tells them if the notes are too thin. A team whose stakeholders must sign off on scope writes a PRD with John first. Both end up with the same kind of spec: numbered, testable requirements that every coding session can trust.

## Four Levels of Work

You do not need a software-process background to plan with BMad. Everything uses four plain levels, chosen by the size of the work — not by team size, deadlines, or the org chart:

| Level | Plain meaning | When to use it |
|---|---|---|
| **Story** | One complete behavior a user can see working and a person can verify in one sitting | One self-contained feature or bug fix |
| **Epic** | One cohesive capability made up of a few stories; it can stand on its own or sit inside an initiative | A single capability that needs several stories |
| **Initiative** | Several related capabilities that share goals, rules, or data concepts | A full product, a major feature area, or a system redesign |
| **Program** | Several initiatives coordinated under one portfolio (optional) | Multi-initiative strategy or cross-team delivery |

Work always starts at the lowest level that holds it and moves up only when it grows. The user management service that runs through this book is an initiative: sign-in, self-service profiles, and administration are separate capabilities, but they share the same user and role concepts and the same rule that credentials never leave Keycloak. Adding a "remember me" checkbox to the login screen, on the other hand, is a story, and would never justify an initiative.

## Follow the Plan's State

You do not need to memorize a sequence. The next step always follows from what is already written in your project folder. Ask Sofia, the Product Owner, at any point:

```text
/bmad-agent-po what's next?
```

She reads the ticket tree and answers from its state:

| State | Next step |
|---|---|
| No plan yet | Sofia writes the spec from what you have |
| No plan yet, and several people must agree on the product | Optionally work out scope, trade-offs, and requirements with John first |
| Open questions or assumptions in the spec | Sofia walks through them with you |
| Not yet broken into epics | Sofia cuts the initiative into ordered epics |
| The interface matters, or epics must share technical decisions | Work with Sally and Winston, then have Sofia attach their files (Chapter 7) |
| An epic is still an outline | Sofia runs *epic inception* on it (Chapter 7) |
| A refined epic has no stories yet | Sofia plans its stories and writes their story files (Chapter 7) |
| Stories are ready | Build them, one fresh session at a time (Chapter 8) |

When new material arrives later — an updated PRD, a UX design, a decision from a steering meeting — bring it back to Sofia. She updates the spec, keeps every requirement's ID stable, and tells you which existing stories need to change.

## Choose How Much to Write

Most projects need only Sofia's spec and its epics. Add another document only when it answers a real question the work raises:

| Add | When |
|---|---|
| A PRD | Several people must agree on what the product is, several epics must stay aligned, or external integrations or service-level agreements apply |
| UX design files | The user interface is an important part of the outcome |
| Shared architecture | Two epics or two coding sessions could otherwise make incompatible technical choices, or the tech stack is still undecided |

Order matters when you add more than one. Run UX design before architecture, so the user experience guides the technical choices rather than the other way round; UX can also come earlier and feed the PRD directly. Shared architecture usually runs after Sofia has cut the initiative into epics, because Winston reads the epic boundaries to see what they share. The exception is an existing codebase you plan to keep: there, run architecture *before* slicing, so Winston records the technical decisions already living in the code (Chapter 9).

For a planning decision with real trade-offs, or to stress-test the plan before anyone writes code, run `bmad-party-mode` (Chapter 12). Several agents discuss it in one conversation, each from its own angle, so disagreements surface before building starts.

---

## The PRD: When People Must Agree

A PRD — Product Requirements Document — answers *what to build and why* without dictating how engineers should implement it. It is a written agreement between people first and an input to BMad skills second. John, the Product Manager (`bmad-agent-pm`), writes it with you. Write one when:

- Several people or teams must agree on the product
- Several epics must stay aligned with one shared definition
- External integrations or service-level agreements are involved
- Someone outside the build team must approve scope, funding, or launch

Skip it when one person makes the calls and the goal fits in a few paragraphs: hand those notes straight to Sofia.

The right kind of PRD depends on the size of the work:

| The work is | Level | Written as |
|---|---|---|
| One end-to-end user behavior | Story | A story ticket from Sofia — no PRD |
| Several stories for one capability | Epic | An epic PRD |
| Several capabilities sharing outcomes, rules, or concepts | Initiative | A concise initiative PRD with its epic map |
| Several coordinated initiatives | Program | A program PRD, or a program charter when governance is the main question |

Start at the lowest level that holds the work; John moves up a level if the scope proves larger, and offers an epic PRD instead if your "initiative" turns out to be a single capability.

### How a PRD Session Works

Ask for John by name, describe what you want to achieve, and point him at whatever you already have — the PRFAQ from Clarify, research notes, call summaries from `bmad-ingest`, or an existing PRD from Confluence or Notion. You do not need to know which document type fits. John proposes one, explains why, names close alternatives, and waits for your confirmation. If no active initiative exists yet, he offers to create one first, so the PRD and the spec Sofia writes later share the same folder.

```text
/bmad-agent-pm We need a PRD for the user management service. Read the PRFAQ in prfaq-user-management/ and the helpdesk call notes.
```

He then invites a brain dump: who the product is for, what they do with it, what must be true when it ships, which files he should read. In a separate reply he plays back the purpose, the readers, and the stakes he heard, so you can correct him early. Before drafting any section, he asks the few big questions whose answers ripple through the whole document — who pays for it, what it must never do.

John works in one of three modes, the same three every facilitated document in BMad uses:

- **Freeform** (the default) — you talk naturally across topics while he updates the document quietly in the background and plays back major decisions as they settle.
- **Step-by-step** — he walks through the sections in order.
- **Fast** — he asks only the high-impact questions and drafts the rest, marking every guess with an `[ASSUMPTION]` tag for you to review.

You can switch modes at any time, or tell him to finish. To change the default for yourself or the whole team, ask `bmad-customize` (Chapter 13).

### Stakes Change How Hard John Pushes

In every mode, John asks only for the judgment calls that belong to you and looks up other facts himself. How much he fills in on his own depends on the stakes he heard:

| Stakes | What changes |
|---|---|
| Hobby or personal | Short answers can fill a section; no automated review passes run |
| Internal, investor pitch, publication, or public launch | He fills gaps himself, marks each with `[ASSUMPTION]`, and pushes back harder as stakes rise |
| Regulated or contracted | He asks instead of guessing, and invents no regulation, citation, or threshold |

Read every `[ASSUMPTION]` tag carefully. A guess that only a stakeholder can confirm is a question for that stakeholder, not something to accept on their behalf. Confirm the tags one by one: a blanket "accept everything" leaves them open, and an unattended run collects any unconfirmed tags into a closing Assumptions list so nothing hides in the prose.

### Short on Purpose

Version 6 PRDs tended to grow into exhaustive catalogues of numbered functional and non-functional requirements. Version 7 PRDs are bounded by their level: roughly 2,000 words for an initiative PRD, up to 3,000 for a program PRD, and roughly 2,000 for an epic PRD — a ten- to fifteen-minute read. Detail that belongs to one epic goes one level down, into that epic's PRD when its turn comes, instead of bloating the parent.

The bound is not a style preference. A PRD is a contract between people, and people do not read forty-page contracts carefully. A short PRD gets read, argued about, and corrected; a long one gets skimmed and approved. The details still get written down — just later, closer to the code, by which time the first epics have taught you which details actually matter.

### Keep the First Version Small

Once the epic map is on the table and before scope locks in, John checks what you asked for against your team and your timeline. When the plan looks ambitious, he says so, points out what can wait and why, and argues for a smaller first version you can finish, test, and learn from. He pushes hardest when you are validating a new idea, eases off when a mandate or regulation fixes the scope, and skips the check when the plan is already lean. The final call is always yours.

### What an Initiative PRD Contains

An initiative PRD covers nine sections: problem and users; OKRs (objectives and key results); scope and non-goals; invariants; shared nouns and seams; journeys; a capabilities matrix; the epic map; and deferred decisions and risks.

The conversation does not follow that order. After your brain dump, John proposes the epics first — because the shape of the work is easier to argue about than abstract outcomes — then settles scope, OKRs, hard rules, and shared concepts, and finishes with deferred decisions and which epic goes first. Three parts of the result deserve attention:

**OKRs in three bands.** Each key result is written as *Passable* (the minimum to ship), *Good* (the target for this delivery), and *Excellent* (the stretch goal), together with how production will measure it. Any band you have not confirmed stays marked as John's proposal.

**Invariants.** Non-negotiable pass/fail rules — permissions, audit trails, legal constraints — that every epic inherits. They are kept separate from OKRs on purpose: an OKR is graded, an invariant is either kept or broken.

**The epic map.** Each entry is one cohesive capability a user can see working on its own, described in three to five lines with one verifiable outcome and the OKRs it moves. Details that belong to only one epic are parked under that epic's entry, in your own words, so nothing gets lost and nothing clutters the rest of the document.

Here is part of the PRD for the user management service, as it might look after the session:

```markdown
## Invariants
- **INV-1 — Credentials stay in Keycloak:** The service never stores, logs, or receives a user's password; Keycloak holds every credential.
- **INV-2 — Role audit:** Every change to a user's roles records who made it, when, and what changed. [ASSUMPTION: audit records kept for 12 months; compliance to confirm]

## Epic map

### E01 Sign-in and account recovery
A user signs in through Keycloak from the Angular app and resets a forgotten password without calling the helpdesk. Done when a user who forgot their password signs in again without support. Moves OKR-1.

Saved for this epic:
- Support wants the reset email in German and English.

### E02 Self-service profile
A signed-in user views and edits their own name, contact details, and language. Done when a profile change shows in every connected application within a minute. Moves OKR-2. Needs signed-in users from E01.

### E03 User administration
An administrator finds users, locks and unlocks accounts, and assigns roles under role audit (INV-2). Done when an administrator completes a role change without a database script. Moves OKR-2. Needs E01.

First: E01, because nothing else works without sign-in.
```

The PRD is ready to slice once the OKRs are agreed, the hard rules and shared concepts are settled enough that the first epic will not paint the second into a corner, every deferred decision has an owner, and the first epic is picked.

### The Epic PRD

An epic PRD is written later, when an epic's turn arrives and it still has open product questions. Ask John for "the PRD for epic E03" and point him at the parent PRD. He reads the parent, the notes saved for this epic, and the code already built, plays back what is already decided, and asks only what this epic adds — which OKRs it moves, which band it aims for, and what stays out.

Its requirements are distilled from the journeys and edge cases you walk through, written as flat, atomic EARS clauses and numbered with the epic's prefix, such as `E03-REQ-07`. It ends with a *chunky story slice map*: right-sized, end-to-end stories plus a coverage table that maps every requirement to the story that owns it. Sofia adopts that map directly when she plans the epic's stories. If the detailed work uncovers a change to a shared rule or a sibling epic, John can apply the agreed change back to the parent PRD, with your confirmation.

**EARS** — the Easy Approach to Requirements Syntax — is the sentence pattern BMad uses for every technical requirement from here on. Each requirement is one sentence with a fixed shape: `WHEN <trigger>, the <system> shall <response>`, or `IF <unwanted condition>, THEN the <system> shall <response>`, or `WHILE <state>, the <system> shall <response>`. The pattern forces each requirement to name its trigger and its observable response, which is exactly what a test needs.

### What Makes a PRD Good Enough for Architecture

A PRD can have every section filled in and still be useless to an architect. The test is specific: **could Winston settle the shared technical decisions — service boundaries, data ownership, the security approach — without inventing product answers?** If he has to guess what the product must do, the gap belongs in the PRD, not in his architecture.

That test does not mean the PRD should describe endpoints or classes; how to build it is Winston's job. It means the PRD must be precise about *behavior*, *measurement*, and *integration*:

**Behavior is precise enough when** it names the trigger, the response, and the failure cases. "Users can reset their password" is a wish. "WHEN a user requests a password reset, the service shall send a single-use link that expires after 30 minutes; IF the link has been used or has expired, THEN the service shall refuse it and offer a new one" is a requirement an architect can design for and a tester can check.

**Outcomes are precise enough when** they are measurable. "The system must be fast" is not measurable. "Sign-in completes within one second for 95% of users at 500 concurrent sign-ins" is. The three OKR bands make this explicit: if you cannot say what *Passable* looks like and how production will measure it, the outcome is not yet a requirement.

**Integrations are precise enough when** they name the system, describe the protocol, and characterize the constraints. "The service integrates with Keycloak" is insufficient. "The service delegates all authentication to Keycloak over OpenID Connect, reads roles from the realm's client roles, and keeps working in read-only mode for up to five minutes when Keycloak is unavailable" is something Winston can design around.

### Finalize, Validate, and Update

**Finalize.** Finalizing settles every assumption that blocks a decision and asks you to verify the three calls John is least confident about. Lower-priority unknowns move to open questions, each with an owner, a date by which the answer is needed, and what it blocks. John never guesses names, owners, or dates. You can pause at any point and resume in a fresh chat; the document marks which sections are still open.

**Validate.** Ask John to validate a PRD — his own or one your organization already has — and he produces a review report in the chat without touching the file, then offers to apply fixes. Validation is one of the five sign-off points described in Chapter 2: it is the natural moment for stakeholders to judge the PRD before anyone invests in design or architecture. The economics have not changed since the first edition: a gap found in the PRD costs an hour of revision; the same gap found during architecture costs a day; found while building, it costs an epic.

**Update.** When requirements change, ask John to update the PRD. The critical behavior is conflict surfacing: before editing anything, he identifies every place where the change contradicts an earlier decision — a requirement now out of scope, an invariant the change would break, an OKR no longer reachable — and presents them so they are resolved deliberately rather than discovered later as bugs. When a PRD changes after Sofia has already written the initiative, bring the updated PRD back to her (see "When Requirements Change" below).

### Other Planning Documents

The PRD is one of several documents that can feed Sofia. Most projects need none of them, or only one:

| Document | Who | Fits |
|---|---|---|
| Initiative PRD | John | Outcomes, guardrails, and the epic map for work spanning several capabilities |
| Epic PRD | John | Detailed requirements and a story slice map for one capability, when its turn arrives |
| Program PRD or charter | John | Portfolio outcomes, initiative order, and shared rules across several initiatives |
| Prototype plan | John | A personal project, or an idea to test before committing |
| Product brief | Mary | Explaining why to build a product, or pitching it, in one or two pages |
| Requirements specification | John | A regulated or contracted baseline with traceable, verifiable requirements |
| Business requirements document | Mary | What business stakeholders sign off on before a PRD, when an external party builds, a sponsor signs, or a regulator expects it |

Ask for a document by name, or describe what you are trying to decide and let John or Mary suggest the fit. All of them are templates of the same facilitation skill, `bmad-facilitate`, so all of them support creating, updating, and validating in the same way. To add your company's own questions or standards to every PRD, see Chapter 13.

---

## Sofia Writes the Initiative

Sofia, the Product Owner (`bmad-agent-po`), turns your inputs into the working spec for the whole project. She distills what your documents say into clear, testable requirements, highlights what is still undecided, and breaks the work into epics in build order. Every later planning and coding step reads her spec instead of re-reading raw notes.

### Size First

Sofia sizes new work before she creates any folders, so you never get more hierarchy than you need:

- One end-to-end behavior or bug fix stays a standalone ticket in `backlog/`.
- Several stories for a single capability become a standalone epic (`epic-<slug>/`).
- Several related capabilities become an initiative (`initiative-<slug>/`).
- Several coordinated initiatives roll up into a program (`program-<slug>/`).

She keeps work in one epic unless a separate user outcome, or a part people can use early, justifies splitting it.

### Point Her at What You Have

Tell Sofia what you want and name your inputs:

```text
/bmad-agent-po write the initiative from prd-user-management/
```

She accepts a PRD, a brief, a PRFAQ, call notes, UX designs, or a plain paragraph, and she can combine several inputs at once. If no active initiative is set, she creates the folder and records it as active.

From those inputs she writes the initiative's description, its intended outcome, the completion checks ("Done when"), its capabilities or EARS requirements, its binary invariants, and its boundaries — what is explicitly out of scope. Every capability (`CAP-N`), requirement (`E0X-REQ-xx` or `REQ-NN`), invariant (`INV-N`), and key result (`OKR-N`) keeps its upstream ID verbatim, so a requirement can be traced from the PRD through the initiative to the story that delivers it. Supporting tables, diagrams, and documents from other specialists stay beside the ticket as linked companions; she does not copy them in.

How much she asks depends on what you give her. When your input is detailed, she extracts the spec without interrogating you. When it is sparse, she names the missing pieces and walks through them with you — or, if you prefer to decide later, records each one as an open question. If the idea still needs product discovery, she recommends a fresh chat with John. For very long source documents, past about 50 KB, she suggests running `bmad-shard-pro` first, so later sessions read only the sections they need.

### Settle What She Could Not

After writing the spec, Sofia reports how many capabilities or requirements she captured, which companion documents she linked, and the result of her consistency check plus the advisory `spec_lint.py` warnings. Those checks verify that every requirement is testable and nudge the wording toward EARS and pragmatic ASD-STE100 — Simplified Technical English, a controlled-language standard from aerospace maintenance manuals — without blocking edits you make yourself.

Then she lists every assumption she had to make and every open question still unresolved. Walk through them with her and say, for each answer, whether it should update your source document, the ticket, or both. Every answer you confirm is recorded as a dated `Decision:` line in the ticket's notes, so a session months later knows why the call was made.

Read the requirement lines yourself as well. Fixing the wording now, before epics and stories branch from it, is far cheaper than correcting downstream work later. And let Sofia make the edits to the spec sections rather than editing them by hand: she keeps IDs stable and knows which stories depend on which line.

For the user management service, the result might look like this:

```markdown
## Capabilities
- CAP-1 (E01): Sign-in through Keycloak and self-service password reset.
- CAP-2 (E02): Users view and edit their own profile.
- CAP-3 (E03): Administrators manage accounts and roles with a full audit trail.

## Invariants
- INV-1: The user management service shall not store, log, or receive user passwords.
- INV-2: WHEN an administrator changes a user's roles, the service shall record who changed them, when, and what changed.

## Boundaries
- Keycloak realm configuration is a touch point owned by E01, not a separate epic.
- Single sign-on for third-party applications is out of scope for this initiative.

## Notes
- Assumption: role audit records are kept for 12 months (INV-2); compliance to confirm.
```

---

## Cut It into Epics

Once the spec is settled, ask Sofia to split it:

```text
/bmad-agent-po split this initiative into epics
```

If the initiative came from a PRD with an epic map, she adopts that map directly and shows it once for your confirmation. Otherwise she proposes the epics, their build order, and what each depends on from earlier ones; mention your own preferred breakdown if you have one. Once you approve, she saves the ordered list in `tickets/tickets.toml`, creates an outline file for each epic — description, outcome, boundaries, known completion checks, marked `refined: false` — and runs `tickets.py trace` to verify that every capability and OKR traces cleanly to an epic.

```toml
[[epic]]
id = 1
slug = "epic-sign-in-and-recovery"
title = "Sign-in and account recovery"
description = "Users sign in through Keycloak and reset a forgotten password without help."
covers = ["CAP-1"]

[[epic]]
id = 2
slug = "epic-self-service-profile"
title = "Self-service profile"
description = "Signed-in users view and edit their own profile."
covers = ["CAP-2"]
after = [{ epic = 1, needs = "signed-in users with a Keycloak identity" }]
```

### What Makes a Good Epic

Each epic should be one cohesive capability that a user can see working on its own. The test is simple: if describing an epic takes an "and" joining two independent behaviors, it is two epics.

External systems that your work only configures or calls do not get their own epics. In the user management service, Keycloak is configured, not built; Sofia lists it as a touch point in the initiative's boundaries, with the epic that owns the integration. The same goes for the mail server that sends reset links.

Epics stay thin on purpose. Detailed epic requirements wait until that epic's turn arrives: an epic with open product questions gets an epic PRD from John, and a straightforward one is refined directly by Sofia (Chapter 7). This is BMad's version of progressive context — the second epic is planned with everything the first one taught you, instead of being frozen in a plan written before anyone wrote code.

### Shared Decisions Across Epics

After creating the epics, Sofia highlights any visual experience or technical decision that spans several of them — a design system, an API contract, a data format, shared state rules. She offers fresh chats with Sally for UI-heavy initiatives that have no UX design yet, and with Winston to settle shared technical decisions (both in Chapter 7). If you decline shared architecture, she turns each shared decision into an explicit task in the opening epic that later epics wait on. Either way, the decision gets made once, in one place. Every slicing choice and every recommendation you declined is logged as a dated decision in the initiative's notes.

---

## The Ticket Tree

Everything Sofia writes lives in one folder structure, the **ticket tree**. `bmad-build`, `bmad-build-auto`, `bmad-code-review`, and `bmad-retrospective` all read from it. For the user management service, once the first epic has its stories, it looks like this:

```text
_bmad-output/
└── initiative-user-management/
    ├── initiative-user-management.md          # Sofia's spec for the whole initiative
    ├── prfaq-user-management/                 # Mary's PRFAQ from Clarify
    ├── prd-user-management/                   # John's initiative PRD
    ├── ux-system-user-management/             # Sally's DESIGN.md and EXPERIENCE.md
    ├── arch-spine-user-management/            # Winston's shared architecture
    └── tickets/
        ├── tickets.toml                       # epics in build order
        ├── epic-sign-in-and-recovery/
        │   ├── epic-sign-in-and-recovery.md   # the epic's spec
        │   └── tickets/
        │       ├── tickets.toml               # stories in build order
        │       ├── story-reset-forgotten-password.md       # refined story file
        │       └── story-reset-forgotten-password-plan.md  # build plan and status
        ├── epic-self-service-profile/
        └── epic-user-administration/
```

Every container — program, initiative, or epic — keeps its own spec file (`<type>-<slug>.md`), its companion document folders, and later its retrospective at the top of its folder, and its breakdown inside a `tickets/` subfolder. Stories, bugs, and spikes that belong to no epic live in a `backlog/` folder beside the containers.

### What a Ticket File Holds

Each container file is the specification at its level:

| Section | Holds |
|---|---|
| Description, Outcome, OKRs | What the work is, what changes, and the measurable key results |
| Capabilities / Requirements | `CAP-N` capabilities on initiatives, or atomic EARS requirements on epics, each citing its source |
| Invariants / Constraints | Non-negotiable pass/fail rules that all child work must obey |
| Done when | Three to six observable completion checks, evaluated at closure and at the retrospective |
| Boundaries | Explicit non-goals, and adjacent systems the work only touches |
| References | Companion documents downstream skills read beside the ticket, such as UX files and the architecture |
| Notes | `Assumption:`, `Open question:`, dated `Decision:`, and `Dropped:` lines |

Only Sofia writes the requirement and invariant sections. The frontmatter lists `sources:` — the upstream documents she distilled, which only she re-reads during updates — and `companions:`, the downstream specs every coding session reads beside the ticket.

The leaves of the tree are individual **story**, **bug**, and **spike** files. A bug adds a reproduction, a cause hypothesis, and a severity from `P0` to `P3`. A spike — a time-boxed investigation — adds its approach and a `Verify:` criterion, and is marked `hitl` (human in the loop) by default, because its result is a decision a person must make. Chapter 7 shows what a refined story file contains.

### Entries, Dependencies, and Human Work

Inside an epic, `tickets.toml` lists its stories, spikes, and bugs in build order. Each entry has a permanent integer ID, referenced from outside as `<epic id>.<entry id>` — story `1.2` is entry 2 in epic 1. The keys you will meet most often:

| Key | Meaning |
|---|---|
| `covers` | The epic requirement IDs this entry delivers, verbatim |
| `after` | Real prerequisites: a sibling entry, an entry in another epic such as `"1.3"`, or a whole epic |
| `hitl` | `true` when a person performs part of the work |
| `risk` | `low`, `medium`, or `high` business impact if the change is wrong |
| `unknown` | An unresolved question that blocks the entry until it is answered and removed |
| `refine` | Set by default, so Sofia details the entry into an approved story file before anyone builds it |
| `plan_checkpoint`, `done_checkpoint` | Ask an orchestrator to pause for a human before or after the build (Chapter 11) |

Estimation is gone. Version 7 orders the backlog by dependency and value, not by estimated effort, and Sofia never proposes an estimate. If you give her one because your organization insists, she records it in the optional `estimate` key and carries it along.

### Status

On the default repository store, a ticket's live status sits in its build plan file, written by the build skills:

| Status | Written by | Meaning |
|---|---|---|
| (no plan yet) | — | `planned` if only an entry exists; `backlog` once the story file exists |
| `draft`, `ready-for-dev` | Build, as it plans | The build plan is being written or is ready |
| `in-progress` | Build | Implementation is running |
| `blocked` | `bmad-build-auto` when it halts | With a `blocked_reason` |
| `in-review`, `built` | Build | `built` is the last status any build writes |
| `done` | Sofia, when you tell her | A person has checked the result |
| `dropped` | Sofia, on your confirmation | With a dated `Dropped:` note; the ID is never reused |

The line between `built` and `done` is deliberate. No agent declares its own work finished; a person does, by telling Sofia. A story at `built` still satisfies the `after` dependencies of later stories, so work can continue while the check is pending.

Ask Sofia "what's next?" and she groups the open tickets into four lists: **Blocked** (a prerequisite is unfinished or dropped, or an unknown is unresolved), **In progress**, **Ready to refine** (entries still waiting for an approved story file), and **Ready to start**.

Behind all of this sits `tickets.py`, a Python helper installed at `_bmad/method/scripts/tickets.py`. Sofia and the build skills call it automatically; you rarely need to. When you are curious, `tickets.py next`, `status`, and `trace` print the ready lists, the full status with dependency warnings, and the requirement coverage as JSON.

---

## Where the Tree Lives

By default the tree lives in `_bmad-output/` inside your project, and that needs no setup at all.

When one project spans several repositories — say the Quarkus service, the Angular front end, and the Keycloak configuration each live in their own repository — install BMad in the parent workspace folder that holds all of them and put the store there too. Plan from the workspace folder, so one session can see the whole plan and every repository. Giving the store its own `git init` keeps planning history out of each code repository's commit log. When you build, start each coding session inside the repository the story belongs to: `bmad-build` runs Git in the folder where the session starts, and walks up the parent folders to find `_bmad/` and the shared store automatically.

You switch between initiatives, programs, and standalone epics in plain language:

```text
/bmad switch active initiative to initiative-user-management
```

The active initiative is a personal setting and is not committed to the team's repository, so two people can work on different initiatives in the same workspace.

### Connecting an Issue Tracker

Out of the box, tickets live as markdown files in the store. To publish them to the tracker your team already uses, ask Sofia:

```text
/bmad-agent-po set up the ticket store
```

| Choice | What it means |
|---|---|
| Repo | The default: markdown files in the store, no external account needed |
| GitHub Issues | Tickets publish as issues, with sub-issues and blocked-by links |
| Jira | Tickets publish as Jira issues |
| Linear | Tickets publish as Linear issues |
| Notion | Tickets publish as rows in a Notion database |
| Trello | Tickets publish as cards |

For other trackers, Sofia can walk you through a custom configuration. Setup checks authentication, offers to create the labels or fields it needs, and verifies the connection with a test ticket.

Even with a tracker connected, the markdown files remain the working source for every BMad skill; the tracker gives the team visibility. There are no webhooks yet: the tracker and the files sync when you run Sofia, not silently in the background. Before building a story, ask her to start it — `/bmad-agent-po start story 1.2` — so she publishes it if needed and moves its card to *In Progress*. Card state is mirrored separately from the build plan's status, so dragging a card on a board can never trick a build session into skipping its planning. The repository store is the default and the most thoroughly tested path; the tracker integrations are newer.

If you are coming from version 6, with its `planning-artifacts/` folder, `epics.md`, and `sprint-status.yaml`, ask the BMad Agent to run `bmad migrate method`. It inspects your files, shows a migration plan for your approval, and moves everything into the ticket tree. Chapter 23 covers the upgrade.

---

## Planning Inside an Organization

A solo builder or a small team that already agrees needs little of what follows. When stakeholders who did not shape the idea must approve it, when several engineers will build epics in parallel, or when a regulator expects written evidence, planning documents become contracts between people first and inputs to BMad second.

**The PRD is what the organization owns.** John writes, validates, and updates it, and nothing downstream claims to redefine what the product is. Sally's UX files, Winston's architecture, and Sofia's initiative all derive from it. If a story needs a product answer the PRD does not give, the answer goes into the PRD first, and Sofia is re-run afterward. If the PRD and a ticket ever disagree, Sofia flags the contradiction for you to resolve.

**Keep the tools you have.** An existing PRD in Confluence or Notion can be John's input directly — ask him to validate it, or to build a structured PRD from it with `[ASSUMPTION]` tags. Jira or Linear stays where the team plans and reports. The one habit that changes is where edits happen: when a reviewer comments on a story, apply the change at its source — the PRD for product scope, the shared architecture for cross-epic technical rules, the epic only for changes that belong to that epic alone — and then re-run the downstream skills.

**Each document has one owner.**

| Role | Runs | Owns |
|---|---|---|
| Product manager | Mary for Clarify; John for PRDs | The PRD and its update cycle |
| Designer | Sally | `DESIGN.md`, `EXPERIENCE.md`, brand kits, mockups |
| Tech lead or architect | Winston | Shared architecture and decision records |
| Engineer (per epic) | Sofia, `bmad-build` per story, `bmad-retrospective` | That epic's stories, build plans, and retrospective verdict |
| Delivery lead or product owner | Sofia | The ticket tree, dependencies, and status rollups |

These are roles, not headcount; one person can wear several hats. What matters is that each document has one owner and one agent that updates it. Place your organization's sign-offs on the five checkpoints from Chapter 2 — PRFAQ verdict, PRD validation, shared architecture review, story breakdown approval, retrospective verdict — rather than inventing parallel approval steps. Each one produces a written artifact you can attach to a ticket, a pull request, or a governance record.

With one PRD, one shared architecture, and one ticket folder per epic, several engineers can build different epics in parallel. The shared architecture prevents collisions by settling API style, state ownership, and shared schemas before coding starts. When work spans several initiatives, a `program-<slug>/` folder holds them; point the BMad Agent at the program to see progress rolled up across all of them, or at one child initiative to build it.

### When Requirements Change

Requirements will change during delivery. Route every change through the same chain that created the plan:

1. Ask John to update the PRD. He highlights conflicts with earlier decisions before editing.
2. Tell Sofia what changed. She maps the epics, stories, and linked documents it touches, and you decide the scope.
3. If the UX design or architecture no longer holds, she lists fresh chats in order — Sally, then Winston — with a ready-to-paste brief for each, and waits for their updates.
4. Sofia then updates the affected requirements with their IDs kept stable, re-slices the unstarted stories in each affected epic, and lists which stories are now stale. Finished stories and their build history stay as they are.

Without a PRD, start at step 2. Chapter 8 covers changes that surface while an epic is being built.

---

## The Plan Checklist

Version 6 had a formal Phase 2 checklist and an Implementation Readiness Check. Version 7 has neither as a separate step; the checks are built into John's finalization, Sofia's consistency check, and `tickets.py trace`. It is still worth knowing what "planned enough to start" looks like before you move on to Chapter 7:

| Checkpoint | What to verify |
|---|---|
| Size chosen | The work sits at the lowest level that holds it — story, epic, initiative, or program |
| PRD finalized (if any) | No `[ASSUMPTION]` tag blocks a decision; every open question has an owner and a date |
| PRD validated (if any) | The validation report was reviewed and its findings fixed or explicitly deferred |
| Spec settled | Sofia's consistency check passes; you have read every requirement line; assumptions are confirmed or recorded as open questions |
| Measurable outcomes | Every OKR has bands and a measurement, not adjectives |
| Integrations named | Every external system is a touch point in the boundaries, with an owning epic |
| Epics cut | Epics are in build order, each one cohesive capability, and `tickets.py trace` shows every capability covered |
| Shared decisions placed | Cross-epic UX and technical decisions are either with Sally and Winston or recorded as explicit tasks in the opening epic |
| Tracker (if used) | Connected and verified with a test ticket |

When in doubt, ask Sofia "what's next?" — the answer is the readiness check.

## The Document Flow: Why Strong Plans Produce Strong Systems

The output of Plan is not a pile of documents. It is a chain, and each link multiplies the quality of the next.

A **strong PRD** tells Sofia and Winston what the system must do, which outcomes matter, which rules can never be broken, and what it must integrate with. Winston's architecture is then informed by requirements rather than guesses.

A **strong spec** turns that agreement into numbered, testable requirements with stable IDs. Every later document — the architecture, the epic, the story — can cite those IDs, and `tickets.py trace` can prove that nothing fell through the gaps.

A **strong architecture**, built on that spec, lets Sofia write stories that name real components: not "implement password reset," but a story whose requirements reference the reset endpoint, the token store, and the notification service the architecture defined (Chapter 7).

**Strong stories** give `bmad-build` a goal it can finish in one session and a set of checks it can verify itself (Chapter 8).

Weak links still get filled in — by somebody's best judgment at the next step. Winston's judgment is often good, and so is Amelia's, but neither is the same as a product manager's knowledge of the users or a stakeholder's understanding of the business constraints. What version 7 changes is how gaps travel. Instead of being filled silently downstream, they are sent back to their source: John's `[ASSUMPTION]` tags, Sofia's open questions, the contradictions she flags between documents, the conflicts John surfaces on update. And because later epics stay thin until their turn, a gap discovered in the first epic can still change the plan for the second.
