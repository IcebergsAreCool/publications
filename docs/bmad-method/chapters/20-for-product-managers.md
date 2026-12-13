# Chapter 20: BMad for Product Managers and Business Stakeholders

*This chapter is written for the people who decide what should be built — product managers, business analysts, product owners, and other stakeholders accountable for product outcomes — and for founders who run the business side of a venture.*

It explains why the product manager's output is the biggest quality multiplier in a BMad project. It shows how to work with Mary, John, and Sofia from the first idea to the retrospective, and how BMad's planning documents become tools for stakeholder communication and scope management. It closes with the Founder module and its agent Nadia, for the business questions that sit outside software delivery.

## Your Role Is the Most Critical in BMad

Product managers are often tempted to see BMad as a developer tool, something that happens after the requirements are written. That misunderstanding undermines everything that follows.

BMad's central idea is that quality downstream is set by quality upstream. The PRD shapes the architecture. The architecture and the PRD shape the epics and stories. The stories shape the code. By the time an agent writes code, the ceiling on quality has already been set — by the outcomes, guardrails, and scope you agreed.

Version 7 sharpens this. Its agents do not invent product answers. When a document is unclear, John tags the gap as an assumption, Sofia brings conflicting sources back to you instead of choosing between them, and the build skills ask instead of guessing. A vague plan does not become a confident implementation; it becomes a list of questions. That is better than silent guessing, but it means the precision has to come from you.

So the product manager's job in BMad is not to write a ticket and hand it off. It is to take part in structured discovery that produces outcomes precise enough to design against and requirements precise enough to build and verify.

---

## The Product Team: Mary, John, and Sofia

Three agents share the product side. Knowing which one to ask saves time:

| Question | Agent | Typical documents |
|---|---|---|
| Is this problem worth solving? Does the market agree? | **Mary**, the Analyst (`bmad-agent-analyst`) | Opportunity assessment, product brief, PRFAQ, business case, business requirements, cited research |
| What exactly should we build, and how will we know it worked? | **John**, the Product Manager (`bmad-agent-pm`) | PRD, epic PRD, program PRD, formal requirements specification, Shape Up pitch, prototype plan, experiment, launch plan |
| What do we build next, in what order, and what changed? | **Sofia**, the Product Owner (`bmad-agent-po`) | Initiative, epic, and story tickets; status; replanning after a change; tracker sync |

Mary works before a direction is chosen (Chapter 5). John turns a direction into outcomes, guardrails, and an epic map (Chapter 6). Sofia turns the plan into tickets, keeps them current, and tells you what is ready (Chapters 6 and 7). None of them writes another's documents: when Sofia needs a product decision, she sends you to John with the exact question.

---

## Working with John — The PM Agent

John is not a template filler. He is a structured interviewer who does not accept vague answers, and he adapts to the size of the work:

- **A small idea** gets a tightened goal, edge cases, and a crisp statement of success before it goes to Amelia.
- **A prototype or experiment** gets a lightweight plan with pass and fail thresholds set *before* it runs.
- **A feature or product** gets a PRD: journeys, product rules, what is out of scope, and measurable goals. John pushes you to keep the first version small enough to ship and learn from.
- **A time-boxed cycle** gets a Shape Up pitch: the problem, the appetite, a rough solution, and the traps to avoid.
- **A program** of several initiatives gets shared outcomes, guardrails, and a rollout order.
- **Regulated or contracted work** gets a formal requirements specification with strict traceability; a finished release gets a launch plan.

```text
/bmad-agent-pm I want to add self-serve team billing to our app. Help me work through what the first version should cover.
```

He can also take an existing document — a wiki export, a draft spec — and revise it, or review it read-only:

```text
Hey John, review this draft product spec read-only and flag missing edge cases or scope gaps.
```

### The PRD Session — What to Expect

The initiative PRD covers, in order: problem and users, journeys, scope and non-goals, OKRs, invariants, shared nouns and seams, a capabilities matrix, an epic map, and deferred decisions and risks (Chapter 6). John asks the questions a demanding product lead would ask. Expect these, and prepare answers:

**Users and problem:**

- Who exactly are the primary users? Not "enterprises", but "compliance officers at financial institutions with 200–2,000 employees who produce quarterly audit reports without IT help".
- What do they do today, and why is that not good enough?
- What would make them call it a success after 90 days?

**Scope:**

- What must the first release include? What is explicitly deferred?
- If time ran out at 70% of the features, what would you cut?

**Outcomes:**

- Each key result in three bands: *Passable* (the minimum to ship), *Good* (the target), and *Excellent* (the stretch), and how production will measure it.

**Guardrails:**

- What must always or never hold, whoever builds the next epic? Those become invariants.
- What are the data residency, privacy, and regulatory requirements?
- What systems must this integrate with, and what are their limits?

**Risks:**

- Which assumptions behind the product are still unvalidated?
- What happens to the business if the project fails?
- Which dependencies are outside your control?

Unanswered, these questions become the gaps that turn into architectural mistakes, scope-creep stories, and features that miss the intent. John marks every answer he had to guess with `[ASSUMPTION]`, and finalizing asks you to settle each one that blocks a decision.

### Validating the PRD

Ask John to validate a PRD — his own or one your organization already has — and he writes a review report in the chat without touching the file, then offers to apply fixes. Treat the report as a reading list, not a pass-or-fail grade. Work through every finding and decide, explicitly, whether it needs a change to the PRD or a recorded assumption. A gap found here costs an hour; found in the architecture, a day; found while building, an epic.

---

## From PRD to Tickets — Working with Sofia

Once the PRD settles, Sofia writes the initiative and cuts it into epic outlines in build order (Chapter 6). She deliberately does *not* write every story up front. Right before an epic is built, she runs **epic inception**. She checks whether the epic needs its own PRD from John or designs from Sally and Winston, slices it into stories, checks that nothing is missing, circular, or out of order, and writes the stories for your approval (Chapter 7).

That changes when you review. Instead of approving a full backlog once, you review each epic's stories just before they are built, when everything earlier epics taught you is known.

**Review epics by asking:**

- Does this epic match a capability a stakeholder would recognize by name?
- Is its boundary clear — could someone tell whether a change belongs here?
- Does the set of stories, once built, deliver the epic's stated capability?

**Review stories by asking:**

- Is this one complete capability that a person can verify end to end?
- Are the requirements readable and testable from a business point of view?
- Are the prerequisites right?

Your approval of the stories is the last cheap moment to catch a misunderstanding before code exists.

---

## Managing Change Mid-Project

Requirements change. Business context shifts. Stakeholders discover that what they asked for is not what they need. In version 7, every change goes through Sofia:

```text
/bmad-agent-po Users should be able to export CSV reports too. What in our current plan needs to change?
```

She reads the affected tickets, the documents above them, and the work already finished. She explains whether the requirement changed or only its delivery, names the work to pause, and proposes options: adjust the remaining stories, add a follow-up story, roll back built work, or cut scope. When the change reaches the PRD, she sends you to John first.

**As a product manager, your part is to:**

1. State the change precisely: what changed, why, and the new direction.
2. Review the impact: which requirements and stories no longer hold?
3. Decide deferred work explicitly: dropped, moved to a later release, or recorded as debt.
4. Approve the updated stories before building continues.

Do not let informal scope changes in. A verbal agreement in a meeting, a chat message, a pull request comment that adds behavior — each one creates a gap between what the documents say and what was built. That gap misleads every later reader, people and agents alike.

---

## Reading Technical Documents Without Being Technical

**In Winston's architecture spine:**

- Read the `AD-n` decisions. Each has *Binds*, *Prevents*, *Rule*, and *Why*. Ask whether the *Why* cites an OKR or an invariant. "We chose X because it's simpler" is not a business reason; ask which requirement drove it.
- Read *Explicitly deferred decisions*. Is each deferral consistent with your release plan?
- Look for assumptions. Are they consistent with the PRD? Has anyone validated them?

**In the epics and stories:**

- Each epic should name a capability you could explain to a non-technical stakeholder.
- Each requirement is one EARS sentence a business stakeholder can check. "WHEN a user submits an unknown email address, the reset form shall show the same confirmation as for a known address" is business-readable. A requirement about token validation against a key endpoint is not, and belongs in the technical design, not the story.
- The verification table says how each requirement will be proven. If you cannot imagine the check, the requirement is not yet precise enough.

---

## Tracking Progress During Implementation

Ask Sofia "status" or "what's next?" She reads the ticket tree and tells you what is waiting on a decision, what is ready, what is in progress, and what is blocked, with the reason. If your team works in GitHub Issues, Jira, Linear, Notion, or Trello, Sofia keeps the tickets there in sync, and your usual board keeps working.

Two words matter when you read status:

- **`built`** means the build is finished: the change is implemented, its verification commands passed, and its review findings were triaged.
- **`done`** means a person looked at it and accepted it. No agent sets `done`.

When progress stalls or drifts, go through Sofia rather than directing developers informally. The change then reaches every document it affects.

---

## Planning Without Story Points

Version 7 removed estimation. The backlog is ordered by dependency and value, not by estimated effort, and Sofia never proposes an estimate. If your organization insists on one, she records the number you give her in the ticket's optional `estimate` field, and nothing else changes.

What replaces estimates is size discipline. A build session is one goal, about 500 changed lines. A story is one complete capability a person can verify end to end. An epic is one cohesive capability of a few stories (Chapter 8). When every unit has a known shape, the count of remaining stories and the rate at which epics close are better forecasts than point totals ever were. They are also harder to argue with, because they count finished, verified work.

---

## The PM's Role in Retrospectives

When an epic's last story is built, `bmad-retrospective` checks the epic as a whole against its spec. It ends with a verdict: accepted, accepted with open items, or rejected. The report has direct product implications:

- **Requirements the code does not meet**, or meets differently from what was intended, are feedback on how precisely they were written.
- **Repeated replanning within one epic** usually means the PRD was thin in that area.
- **Open items accepted with the epic** are product decisions, and they are yours.

The retrospective is not a developer document. It is the feedback loop from building back to planning, and product managers who read it write better PRDs over time.

---

## The Product Manager as Quality Multiplier

In a BMad project, the quality of the product manager's output sets the ceiling for the whole project. It follows from the way the documents build on each other. The architecture is only as strong as the outcomes and guardrails it is designed against. The stories are only as clear as the PRD and the decisions they derive from. The code is only as correct as the stories it implements.

Precise, measurable outcomes with clear boundaries create the conditions for everything downstream to succeed. Vague, aspirational ones create the conditions for it to fail — not dramatically, but slowly, as misalignments that surface as scope disputes, architecture revisions, and disappointment after launch.

The PRD is therefore not paperwork to finish quickly so building can start. It is the highest-leverage thing a product manager contributes. Time spent making it precise is multiplied across every decision, every story, and every line of code.

---

## The Language of Measurable Requirements

The most valuable skill a product manager can develop for BMad work is stating requirements in measurable terms. It runs against the instinct to write broadly and leave room for creativity.

The test is simple: could a developer write a passing automated test for this requirement without asking a single question? If not, it is not yet measurable.

| Aspirational (not measurable) | Measurable |
|---|---|
| "The system should be fast" | "Sign-in completes within one second for 95% of users at 500 concurrent sign-ins" |
| "Users should have a good reset experience" | "A user who forgot their password signs in again within three minutes, without contacting support" |
| "The system must be secure" | "IF a request has no valid token, THEN the service shall respond with 401 and a problem-details body" |
| "Admins should see key information" | "The user list shows status, roles, and last sign-in for each user, refreshed at least every 60 seconds" |
| "Errors should be handled gracefully" | "WHEN a request fails, the service shall return a problem-details body with type, title, status, and detail" |

Version 7 gives each kind its home. Outcomes become OKRs with three bands and a measurement. Guardrails that hold everywhere become invariants. Behavior becomes EARS requirements in the epic and its stories. Every measurable requirement becomes a verification row, every verification row becomes a test, and the chain from intent to verified code is unbroken.

---

## Stakeholder Management with BMad Documents

BMad's planning documents are strong communication tools when you use them for the right question:

**"What are we building?"** Share the product brief or the PRFAQ from Mary: short, non-technical, about value. Several templates, the brief and the PRFAQ among them, also produce a self-contained HTML page that reads well outside a repository.

**"Are we building the right thing?"** Share the PRD's outcomes and non-goals, and John's validation report with its findings and how each was resolved. A list of findings fixed is better evidence of rigor than a green status.

**"Where are we?"** Ask Sofia for status and paste it into your update. With a tracker connected, point stakeholders at the board.

**"What are we learning?"** Share the retrospective's product findings — "users of this feature need X, which we did not specify" — as input to the next planning conversation.

**"Can we launch?"** John's launch plan coordinates the release across teams; Winston's production readiness review gives a Go, Conditional Go, or No-Go verdict.

**"Why should we fund this?"** Mary's business case, or a presentation built with Clio (Chapter 16).

---

## Managing Scope in a BMad Project

Scope in a BMad project has a clear structure, and knowing it makes scope management easier:

1. **The program or initiative** defines what the effort is for, through its PRD's outcomes and non-goals.
2. **Each epic** defines one capability.
3. **Each story** defines one verifiable piece of it.
4. **Each story's invariants and boundaries** say what it explicitly does not do.

**Scope additions** belong at the level where they arise. A new user need that is not in the PRD goes to John first. A new behavior inside an epic goes to Sofia as a requirement change. A request that skips the levels — "just add a story for X" — produces a PRD that no longer describes what was built.

**Scope reductions** are decisions too. When you defer something, it is recorded: the PRD's non-goals change, and the tickets for the deferred work are marked `dropped` with a dated reason. Their IDs are never reused, so nothing that once referred to them is silently redirected. Quietly dropping planned scope misleads every later reader about what was intended.

Every mid-project scope change, in either direction, goes through Sofia's replanning. Using it even for small changes is not bureaucracy. It is what keeps the documents trustworthy while the project evolves.

---

## Building a Product Roadmap with BMad

BMad's ticket tree composes naturally into a roadmap. A **program** groups several initiatives under shared outcomes and a rollout order. Each **initiative** has a PRD with OKRs and an epic map. Each **epic** is a capability in build order. The ticket status shows where delivery stands.

A roadmap built on these has properties most roadmaps lack:

- **Traceability.** Every item traces to a capability in a PRD, and from there to a user need. When someone asks "why are we building this?", the answer is written down.
- **Measurability.** Because outcomes have bands and measurements, completion is measurable. "Self-service profile done" means the epic's requirements are verified and its retrospective accepted it, not that someone feels it is finished.
- **Honesty.** Status comes from the ticket tree, not from optimism. A roadmap presented to leadership is backed by evidence anyone can check.
- **Learning.** Each retrospective feeds the next epic's inception and the next initiative's PRD, so the roadmap stays grounded instead of going stale.

---

## For Founders and Business Stakeholders: The Founder Module

Not every business question is about software. Testing whether an idea has real demand, working out runway, raising money, hiring the first employee, preparing a board meeting — these belong to the **Founder** module and its agent, **Nadia, the Founder Advisor** (`bmad-founder-agent-advisor`).

You do not need a software repository to use it. Install it in any business or notes folder:

```bash
npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools --skill '*'
npx skills add bmad-code-org/BMAD-METHOD/skills/founder --skill '*'
```

Then run `bmad setup`. It asks where to keep your business record — `company/` by default.

### One Business Record

Nadia keeps your real company facts in one folder, so every pitch deck, investor update, and model quotes the same numbers:

| Files | What they hold |
|---|---|
| `company.md` and `founder.md` | Company profile, stage, dated metrics, runway, active asks; your goals, strengths, and constraints as a founder |
| `people/` | One file per investor, customer, partner, or advisor, with where the relationship stands and the next step |
| `insights.md` and `objections.md` | Counted evidence from customer interviews; the hardest questions investors and buyers ask, with your best answers |
| `numbers/` | The cap table (`cap-table.json`) and dated monthly operating models |
| `decisions/`, `data-room.md`, `check-ins/`, `raw/` | Dated decisions with reversal criteria, a diligence checklist, weekly check-ins, untouched source files |

When a metric or an investor's status changes in conversation, Nadia updates the file before moving on. Because the record holds fundraising details and personal information, decide deliberately whether to commit it to version control.

### What Nadia Does

- **Tests demand.** A startup diagnostic with direct, office-hours-style questions, customer interview scripts grounded in past behavior rather than polite compliments, an ideal customer profile, and validation experiments with the pass mark agreed up front.
- **Gets the numbers right — by script.** Runway, unit economics, bottom-up market size, dilution from SAFEs and priced rounds, and monthly operating models are calculated by a bundled script, never estimated in prose. Settled figures are written back to the record with their date.
- **Runs fundraising.** A fundraising plan, the pitch deck, proposals, accelerator applications, an investor pipeline, plain-language readings of SAFEs and term sheets with the questions to take to your lawyer, and a data room audit before diligence.
- **Runs the company.** Co-founder agreements before the lawyers, first-hire decisions with a scorecard and a cost check, 90-day plans, launch plans, investor updates, and board packs.
- **Helps with hard calls.** Big decisions — quitting a job, raising or bootstrapping, pivoting — are written down with kill criteria and a review date. Difficult conversations can be rehearsed with Nadia playing the other side.

Nadia coaches 17 templates, from `startup-diagnostic` and `lean-canvas` through `pricing`, `fundraising-plan`, and `pitch-deck` to `investor-update` and `board-pack`. Each produces a self-contained HTML page at the end.

### The Pitch Room

For pressure before the real thing, open **The Pitch Room**. You state your ask and give a two-minute pitch to five investor personas grounded in your real company record. One checks the numbers in the first minute, one is a former operator who presses on execution, one looks for a market large enough to matter, one digs into the founder's conviction, and one is a quiet skeptic hunting the one unchecked number. They interrupt and debate each other, and each ends with a specific offer or a one-sentence pass. Nadia hosts without bidding, debriefs afterwards, and saves the hardest questions to `objections.md`, so the next pitch is sharper. The room runs on party mode (Chapter 12).

### Where Founder Ends and the Method Begins

The boundaries are clear. Nadia handles the business. Software product planning and building belong to the Method: Mary for product discovery and market research inside a product effort, John for the PRD, Sofia for the tickets. Talks, stories, and creative writing belong to Clio (Chapter 16). A founder building a product uses both: Nadia to decide whether the business holds up, and the Method team to build what the evidence says customers will pay for.
