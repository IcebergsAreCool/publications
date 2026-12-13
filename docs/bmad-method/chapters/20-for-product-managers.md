# Chapter 20: BMad for Product Managers and Business Stakeholders

*This chapter speaks to those who define what should be built — product managers, business analysts, product owners, and other non-technical stakeholders accountable for product outcomes.*

It explains why the product manager's output is the primary quality multiplier in a BMad project, how to work effectively with John (the PM agent) through every phase from PRD creation to retrospectives, and how BMad's planning artefacts become powerful tools for stakeholder communication and scope management.

## Your Role Is the Most Critical in BMad

Product managers are often tempted to see BMad as a developer tool — something that happens after requirements are written. This is a fundamental misunderstanding that undermines the value of every subsequent phase.

BMad's central thesis is that quality downstream is determined by quality upstream. The PRD determines the quality of the architecture. The architecture determines the quality of the stories. The stories determine the quality of the implementation. By the time a developer writes code, the quality ceiling has already been set — and it was set in Phase 2, by the PRD you produced.

This means the product manager's role in BMad is not to write a ticket and hand it off. It is to engage deeply in structured discovery that produces requirements precise enough to drive consistent architectural decisions and implementable stories.

## Working with John — The PM Agent

John is the requirements agent. He is not a template filler. He is a structured interrogator who will not accept vague answers.

**Invoke:** `bmad-agent-pm`

| Trigger | Workflow | When to Use |
|---|---|---|
| `CP` | `create-prd` | Start a new PRD from scratch |
| `VP` | `validate-prd` | Quality-check a finished PRD before architecture |
| `EP` | `edit-prd` | Update the PRD when requirements change |
| `CE` | `create-epics-and-stories` | Break the PRD into implementable units after architecture |
| `IR` | `implementation-readiness` | Gate check before implementation begins |
| `CC` | `correct-course` | Reconcile a mid-project change against the plan |

## The PRD Discovery Session — What to Expect

When you invoke `bmad-prd` with the Create intent, John begins a structured discovery session — a conversation with an agent configured to push back on insufficient answers.

**User and market understanding:**

- Who exactly are the primary users? (Not "enterprises" — "compliance officers at financial institutions with 200–2,000 employees who produce quarterly audit reports without IT assistance")
- What do they currently do to solve this problem, and why is that inadequate?
- What would the system need to do for them to call it a success after 90 days?

**Scope and prioritisation:**

- What are the absolute must-haves for the first release?
- What is explicitly deferred to a future release?
- What would you cut if time ran out and you had to ship with 70% of the features?

**Constraints:**

- What systems must this integrate with, and what are their constraints?
- What are the data residency, privacy, or regulatory requirements?
- What is the performance expectation — and how will you measure it?
- What is the timeline, and what drives it?

**Risks:**

- What assumptions is this product built on that have not yet been validated?
- What happens to the business if this project fails?
- What technical or organisational dependencies are outside your control?

These questions, if left unanswered, produce the gaps that cascade into architectural mistakes, scope-creep stories, and implementations that don't match intent.

## Validating the PRD Before Architecture

```
bmad-pm
> VP
```

John reviews the PRD and produces a findings report (`validation-report.html` and `.md`) categorised by severity. **Review every HIGH and MEDIUM finding before allowing Phase 3 to begin.** A gap found here costs an hour of revision. The same gap found during architecture costs a day. Found during implementation, it costs a sprint.

Do not treat the validation report as a pass/fail gate. Treat it as a reading list. Work through every finding, decide whether it requires a PRD change or a documented assumption, and make that decision explicit in the `.memlog.md` before proceeding.

## Creating Epics and Stories — The PM's Phase 3 Contribution

After Winston produces the architecture document, John creates the epic and story breakdown. This runs after architecture by design — stories written after architecture reference actual components, actual API endpoints, actual data models.

```
bmad-pm
> CE
```

**Review epics asking:**

- Does this epic correspond to a business capability a stakeholder would recognise?
- Is the epic boundary clear — could a developer know unambiguously whether a change belongs here?
- Are the acceptance criteria testable from a business perspective?
- Does the full set of stories, when complete, deliver the epic's stated capability?

**Review stories asking:**

- Is this story appropriately sized — implementable in one focused session?
- Does it have a clear definition of done?
- Are dependencies captured correctly?

Your review of epics and stories is the last opportunity to catch misalignments before implementation begins.

## Course Correction — Managing Change Mid-Project

Requirements change. Business context shifts. Stakeholders discover that what they asked for is not what they needed.

```
bmad-pm
> CC
```

The correct-course workflow reconciles a change against all existing planning documents: PRD, architecture, and outstanding stories. It surfaces conflicts explicitly — showing which existing requirements are invalidated, which stories are affected, what new stories are required.

**As a product manager, this requires you to:**

1. State the change precisely: what changed, why, what the new direction is
2. Review the conflict analysis: which requirements and stories are no longer valid?
3. Make explicit decisions about deferred work: dropped, moved to a future release, or tracked as debt?
4. Approve the updated story set before implementation continues

Do not allow informal scope changes — verbal agreements in a meeting, Slack messages, PR comments that introduce new behaviour — without running them through `correct-course`. Informal changes create the documentation debt that makes codebases unmaintainable.

## Reading Technical Documents Without Being Technical

**In `architecture.md`:**

- Read the decision sections. For each, ask: does the rationale reference a specific PRD requirement? If a decision section says "we chose X because it's simpler" — that's not a business-grounded reason. Push for the PRD requirement that drove it.
- Look for assumptions. Are they consistent with the PRD? Are they validated?
- Check for deferred concerns. Are deferrals consistent with your release plan?

**In the epic and story breakdown:**

- Each epic should correspond to a capability you can name for a non-technical stakeholder.
- Acceptance criteria should be verifiable by a business stakeholder, not just by running tests. "The login form submits with a valid email and password and redirects to the dashboard" is business-readable. "The JWT token is correctly validated against the JWKS endpoint" is not.

## Tracking Progress During Implementation

```
bmad-agent-dev
> bmad-sprint-status
```

This produces a human-readable summary showing which epics are complete, in progress, or pending — along with the story-level breakdown within each in-progress epic. "Done" in BMad means all acceptance criteria are met and code review has passed — not "done but needs testing" or "done pending review."

When progress stalls or deviates, invoke `correct-course` rather than informally directing developers to change what they are building. The course correction workflow ensures the change is propagated coherently across all planning documents.

## The PM's Role in Retrospectives

The retrospective document contains lessons with direct product implications:

- Epics that took significantly longer than expected may indicate story breakdown was too coarse, or acceptance criteria were ambiguous — correctable in future epic planning
- Patterns of `correct-course` triggers within a single epic often indicate insufficient PRD specification in that area
- Developer notes about unclear acceptance criteria are direct feedback about PRD quality

The retrospective is not a developer-only artefact. It is a feedback loop from implementation back to planning. Product managers who engage with it produce better PRDs over time.

---


## The Product Manager as Quality Multiplier

In a BMad project, the product manager's output quality is the primary determinant of the entire project's quality ceiling. This is not an exaggeration — it follows directly from the cascade architecture of BMad's phases. The architecture is only as strong as the requirements it is built on. The stories are only as clear as the architecture they are derived from. The code is only as correct as the stories it implements.

A product manager who produces precise, testable, measurable requirements with clear scope boundaries creates the conditions for every downstream activity to succeed. A product manager who produces vague, aspirational, unmeasurable requirements creates the conditions for every downstream activity to fail — not dramatically, but insidiously, in the form of accumulated misalignments that surface as scope disputes, architectural revisions, and post-launch disappointment.

Understanding this multiplier effect changes how a product manager should approach their work in BMad. The PRD is not an administrative deliverable to be produced quickly so development can begin. The PRD is the highest-leverage contribution the product manager makes to the project. Time invested in making requirements precise is time that multiplies across every story, every architecture decision, and every line of code.

## The Language of Measurable Requirements

One of the most transformative skills a product manager can develop for BMad work is the ability to express requirements in measurable terms. This skill is not natural — it runs counter to the instinct to write requirements broadly, leaving room for implementation creativity.

The test for measurability is simple: could a developer write a passing automated test for this requirement without asking any clarifying questions? If not, the requirement is not yet measurable.

**Transforming requirements into measurable form:**

| Aspirational (not measurable) | Measurable |
|---|---|
| "The system should be fast" | "API responses must return within 200ms at P99 under 500 concurrent users" |
| "Users should have a good login experience" | "The login flow should complete in fewer than 3 user interactions from the landing page" |
| "The system must be secure" | "All endpoints require JWT authentication; unauthenticated requests return HTTP 401 with RFC 7807 body" |
| "The dashboard should show key metrics" | "The dashboard must display: total active users, revenue last 30 days, and pending orders — each refreshed at most every 60 seconds" |
| "The system should handle errors gracefully" | "All 4xx and 5xx responses follow RFC 7807 Problem Details format with type, title, status, and detail fields" |

This transformation is not just precision for its own sake. Each measurable requirement becomes a testable acceptance criterion. Each testable acceptance criterion is a story element. Each story element is a unit of work that can be implemented and verified. The chain from measurable requirement to verified code is unbroken.

## Stakeholder Management with BMad Artefacts

The planning artefacts that BMad produces — product brief, PRD, architecture document, sprint status — are powerful stakeholder communication tools, used correctly.

**The product brief** is the document to share when a stakeholder asks "what are we building?" It is short (one to two pages), non-technical, and focused on business value. Send it before the PRD exists; update it when the direction changes significantly.

**The PRD validation report** is the document to share when a stakeholder asks "are we building the right thing?" A clean validation report, with all HIGH and MEDIUM findings addressed, is evidence that the requirements have been rigorously reviewed. Share the findings list (not just the overall status) to demonstrate that the review was substantive.

**The sprint status file** is the document to share when a stakeholder asks "where are we?" The `bmad-sprint-status` command produces a plain-English summary that is readable by any stakeholder without technical background. Schedule a recurring review of this summary — even if just weekly — so stakeholders have a consistent, reliable view of progress without requiring a standup meeting.

**The retrospective document** is the document to share when a stakeholder asks "what are we learning?" Retrospective learnings that reveal product-level insights — "users of this feature need X, which we didn't specify" — are valuable for stakeholder conversations about product direction adjustments.

## Managing Scope in a BMad Project

Scope management in a BMad project is more structured than in most development processes, and understanding the structure makes it more effective.

**Scope is defined at four levels:**

1. The PRD defines the scope of the product
2. Each epic defines the scope of a capability
3. Each story defines the scope of an implementation unit
4. Each story's "Out of Scope" section defines what the story explicitly defers

**Scope additions** at any level must be handled at that level. A new user need that was not in the PRD requires a PRD update (`bmad-prd` → Update intent) before it becomes stories. A new API endpoint that was not in an epic requires an epic update before it becomes a story. A scope addition that bypasses these levels — going directly to "add a story for X" — creates a PRD that no longer accurately describes what was built.

**Scope reduction** — deciding to defer something — must also be handled explicitly. When time pressure forces a descoping decision, the decision must be recorded in the PRD (in the "Out of Scope" section), in the relevant epic, and in any stories that were previously created for the descoped work. Silently dropping planned scope without updating the planning documents creates documentation debt that misleads future developers about what was intended.

**The correct-course workflow** is the mechanism for all mid-project scope changes, regardless of direction. It ensures the change is propagated coherently through all affected planning documents. Using it for scope changes — even small ones — is not bureaucracy; it is the practice that keeps the planning documents trustworthy as the project evolves.

## Building a Product Roadmap with BMad

BMad's planning artefacts compose naturally into a product roadmap. The product brief provides the vision. The PRD provides the detailed requirements for the current release. The epic structure provides the release-level breakdown. And the sprint status provides the current delivery state.

A roadmap built on BMad artefacts has properties that most roadmaps lack:

**Traceability:** Every roadmap item traces back to a PRD requirement, which traces back to a user need. When a roadmap item is challenged ("why are we building this?"), the answer is in the PRD and the product brief.

**Measurability:** Because PRD requirements are measurable, roadmap completion criteria are measurable. "Payment integration complete" does not mean complete in theory — it means all acceptance criteria in Epic E04 are passing.

**Honest uncertainty:** > **Tip for stakeholder updates:** Run `bmad-sprint-status` and paste the output directly into your status email or standup notes. It is already formatted for non-technical readers and reflects the actual state of the sprint — not an optimistic interpretation of it.

The sprint status file makes progress visible in real time. A roadmap built on BMad status is not optimistic — it reflects where the project is. When a product manager presents a roadmap to leadership, the sprint status file supports it with verifiable evidence.

**Living documentation:** The roadmap updates as the project progresses. Each retrospective reveals what was learned, which informs the next release's scope. The roadmap does not become stale because it is grounded in artefacts that are continuously updated.
