# Chapter 8: Phase 4 — Implementation (Building Story by Story)

Phase 4 is where plans become code. Expect the most detail in the book here, because this is where most of your time will be spent. It walks through every step of the implementation cycle — sprint planning, story creation, implementation, code review, retrospective, and course correction — with complete working examples drawn from a real Quarkus/Angular authentication module.

## Overview

Phase 4 is where everything the previous phases built — the PRD, the architecture, the epics, the project context — finally converges into working software. BMad structures implementation as a tightly disciplined repeating cycle: plan a story, implement it, review it, and move to the next. Each cycle runs in its own fresh chat session.

This chapter walks through every step in that cycle in detail, with concrete examples drawn from a Quarkus/Angular application implementing a user management module.

---

## Before You Begin: The Implementation Contract

Before writing a single line of code, it is worth being explicit about what Phase 4 inherits from the phases before it. The Developer agent (Amelia) does not operate in isolation — she reads and applies a set of documents that together constitute the "implementation contract":

- **`PRD.md`** — what to build and for whom
- **`architecture.md`** — how it is built, which patterns to follow, which decisions are locked
- **`project-context.md`** — the conventions of this specific codebase (naming, injection style, test approach, etc.)
- **`sprint-status.yaml`** — which stories exist, their sequence, and their current state
- **The current story file** — the precise, bounded scope of this session's work

Every implementation session starts by loading this contract. The developer agent is not guessing. She knows the constraints, the patterns, and the expected outcome before she writes anything.

---

## Step 0 — Sprint Planning

Sprint planning happens once, at the start of Phase 4, before the first story is implemented. Its purpose is to initialize the tracking structure that will govern all implementation work from that point forward.

**Command:** `bmad-sprint-planning`
**Agent:** Amelia (Developer)
**Output:** `_bmad-output/implementation-artifacts/sprint-status.yaml`

Sprint planning reads the epic files produced in Phase 3 and produces a structured YAML file that lists every epic and every story within it, each with a status (`pending`, `in-progress`, or `done`) and metadata like story ID, title, and which epic it belongs to.

**Example sprint-status.yaml (excerpt):**

```yaml
project: "User Management Module"
last_updated: "2026-05-14"

epics:
 - id: E01
 title: "User Authentication"
 status: in-progress
 stories:
 - id: E01-S01
 title: "POST /auth/login endpoint with JWT response"
 status: done
 - id: E01-S02
 title: "POST /auth/refresh endpoint"
 status: in-progress
 - id: E01-S03
 title: "POST /auth/logout and token invalidation"
 status: pending
 - id: E01-S04
 title: "Angular login page and auth guard"
 status: pending

 - id: E02
 title: "User Profile Management"
 status: pending
 stories:
 - id: E02-S01
 title: "GET /users/{id} profile endpoint"
 status: pending
 - id: E02-S02
 title: "PUT /users/{id} update profile"
 status: pending
 - id: E02-S03
 title: "Angular profile edit component"
 status: pending
```

This file is updated at the end of every story cycle — manually or by the developer agent — and becomes the shared source of truth for project progress. A product manager can read it at any time to understand exactly where the project stands. A developer picking up work after a break knows exactly which story to start next.

> **Who runs sprint planning?** You invoke it once, at the start of Phase 4. Open a fresh chat, invoke the developer agent, and run `bmad-sprint-planning`. The agent reads all epic files from `_bmad-output/planning-artifacts/epics/` and generates the YAML. Review it, confirm the story sequencing makes sense, and you are ready to build.

---

## Step 1 — Create Story

Each story begins with a story preparation step. The epic files produced in Phase 3 contain stories described at a planning level — clear enough to understand scope, but not detailed enough to implement directly. The `bmad-create-story` workflow bridges that gap.

**Command:** `bmad-create-story`
**Agent:** Amelia (Developer)
**Input:** The target story ID (e.g., `E01-S02`) and the relevant epic file
**Output:** `_bmad-output/implementation-artifacts/story-E01-S02.md`

What does story creation do? The developer agent reads the epic, reads the architecture document to understand the relevant technical decisions, reads the project context to understand the conventions, and then produces a complete story file that a developer (human or AI) can implement without ambiguity.

**Example: Story file for E01-S02 — POST /auth/refresh endpoint**

```markdown
# Story E01-S02: POST /auth/refresh endpoint

## Context
Part of Epic E01: User Authentication.
Depends on: E01-S01 (login endpoint and JWT infrastructure) — DONE.

## Goal
Implement the token refresh endpoint that accepts a valid refresh token
and returns a new access token, allowing sessions to persist beyond the
access token expiry window.

## Technical Context (from architecture.md)
- JWT access tokens expire in 15 minutes (see *Token Expiry* section in `architecture.md`)
- Refresh tokens are stored in the `refresh_tokens` table with expiry (7 days)
- Use Quarkus RESTEasy Reactive for all endpoints (see *Technology Stack* section)
- Token signing uses RS256 with keys from Vault (see *JWT Signing Decision* section)
- Security context propagated via @RolesAllowed and JWT extension

## Acceptance Criteria
- [ ] POST /auth/refresh accepts { "refreshToken": "<token>" } in request body
- [ ] Returns { "accessToken": "<new_jwt>", "expiresIn": 900 } on success
- [ ] Returns HTTP 401 with Problem Details body if refresh token is expired
- [ ] Returns HTTP 401 with Problem Details body if refresh token is not found
- [ ] Returns HTTP 401 with Problem Details body if refresh token has been revoked
- [ ] Marks the old refresh token as used (one-time use, rotation strategy)
- [ ] Issues a new refresh token alongside the new access token
- [ ] Unit tests cover all acceptance criteria branches
- [ ] Integration test verifies full refresh flow end to end

## Implementation Notes
- RefreshTokenEntity already exists (created in E01-S01) — do not recreate
- Use RefreshTokenService.rotate() for token rotation logic
- Error responses must follow RFC 7807 Problem Details (see project-context.md)
- New endpoint goes in AuthResource.java alongside the existing /auth/login

## Out of Scope
- Rate limiting on the refresh endpoint (tracked as technical debt TD-003)
- Refresh token revocation admin UI (Epic E04)
```

Notice what this story file contains that a typical Jira ticket does not:

- Explicit dependency tracking (which previous story this relies on)
- Direct references to the architecture decisions that constrain the implementation
- Specific class names and files to modify (not invent)
- Detailed acceptance criteria including error cases
- Clear out-of-scope statements to prevent scope creep
- References to the project context for cross-cutting concerns like error format

Precision at this level makes implementation fast and review straightforward. The developer agent does not have to interpret anything. The story is a complete specification.

> **Tip:** Review the generated story file before starting implementation. Add any context the agent missed — integration-specific edge cases, infrastructure quirks, business rules not captured in the PRD. The five minutes you spend refining the story saves thirty minutes of rework during implementation.

---

## Step 2 — Implement Story

With the story file prepared, implementation begins. This is the step where code is written.

**Command:** `bmad-dev-story`
**Agent:** Amelia (Developer)
**Input:** The story file (`story-E01-S02.md`), architecture document, project context
**Output:** Working code, tests, updated sprint status

Open a **fresh chat**. This is non-negotiable. Load the developer agent and invoke `bmad-dev-story`. The agent will:

1. Read the story file to understand the precise scope
2. Read the architecture document for relevant technical decisions
3. Read the project context for conventions and patterns
4. Read the relevant existing code files for context
5. Implement the changes, test by test and method by method
6. Validate each acceptance criterion is met before marking the story done

**What implementation looks like in practice:**

For story E01-S02, Amelia would work through the implementation in a sequence roughly like this:

*First, the endpoint method in `AuthResource.java`:*

```java
@POST
@Path("/refresh")
@Consumes(MediaType.APPLICATION_JSON)
@Produces(MediaType.APPLICATION_JSON)
public Uni<Response> refresh(@Valid RefreshTokenRequest request) {
 return refreshTokenService.rotate(request.refreshToken())
.map(tokens -> Response.ok(
 new TokenResponse(tokens.accessToken(), 900)).build())
.onFailure(RefreshTokenExpiredException.class)
.recoverWithItem(e -> problemDetails(401, "token_expired",
 "The refresh token has expired"))
.onFailure(RefreshTokenNotFoundException.class)
.recoverWithItem(e -> problemDetails(401, "token_not_found",
 "The refresh token was not found"))
.onFailure(RefreshTokenRevokedException.class)
.recoverWithItem(e -> problemDetails(401, "token_revoked",
 "The refresh token has been revoked"));
}
```

*Then the rotation logic in `RefreshTokenService.java`:*

```java
public Uni<TokenPair> rotate(String rawRefreshToken) {
 return refreshTokenRepository.findByToken(rawRefreshToken)
.onItem().ifNull().failWith(RefreshTokenNotFoundException::new)
.flatMap(entity -> {
 if (entity.isExpired()) return Uni.createFrom()
.failure(new RefreshTokenExpiredException());
 if (entity.isRevoked()) return Uni.createFrom()
.failure(new RefreshTokenRevokedException());
 return refreshTokenRepository.revoke(entity.id)
.flatMap(v -> issueNewTokenPair(entity.userId));
 });
}
```

*Then the unit tests in `AuthResourceTest.java`:*

```java
@Test
void refresh_withValidToken_returnsNewAccessToken() {
 var refreshToken = tokenHelper.createValidRefreshToken(testUser.id);
 given()
.contentType(ContentType.JSON)
.body(new RefreshTokenRequest(refreshToken))
.when()
.post("/auth/refresh")
.then()
.statusCode(200)
.body("accessToken", notNullValue())
.body("expiresIn", equalTo(900));
}

@Test
void refresh_withExpiredToken_returns401WithProblemDetails() {
 var expiredToken = tokenHelper.createExpiredRefreshToken(testUser.id);
 given()
.contentType(ContentType.JSON)
.body(new RefreshTokenRequest(expiredToken))
.when()
.post("/auth/refresh")
.then()
.statusCode(401)
.body("type", equalTo("token_expired"));
}
```

The developer agent writes code that is consistent with the project's existing patterns because the project context told her to use Reactive Uni types, RESTEasy Reactive annotations, the `problemDetails()` helper method, and the existing repository abstraction. She did not invent a new pattern. She applied the established one.

After implementation is complete, the agent updates `sprint-status.yaml` to mark E01-S02 as `done` and E01-S03 as the next `in-progress` story.

---

## Step 3 — Code Review

Code review is strongly recommended after every story. It is the quality gate that catches errors the implementation step missed — logic mistakes, missed edge cases, convention violations, or acceptance criteria that are technically implemented but behaviorally wrong.

**Command:** `bmad-code-review`
**Agent:** Amelia (Developer)
**Input:** The implemented story file and the code changes
**Output:** Approval or a structured list of requested changes

Open a **fresh chat** for code review. The review examines the implementation against three reference points:

1. **The story** — are all acceptance criteria met? Are there edge cases specified in the story that the implementation misses?
2. **The architecture document** — does the implementation follow the established patterns and respect the decisions recorded in `architecture.md`?
3. **The project context** — does the code follow the project's naming conventions, injection style, error handling approach, test patterns?

**Example code review output:**

```
Code Review: E01-S02 — POST /auth/refresh

STATUS: CHANGES REQUESTED

✅ Acceptance Criteria
 - POST /auth/refresh accepts refresh token request: PASS
 - Returns 200 with new access token on success: PASS
 - Returns 401 on expired token: PASS
 - Returns 401 on not-found token: PASS
 - Returns 401 on revoked token: PASS
 - Token rotation (one-time use): PASS
 - Issues new refresh token alongside access token: FAIL ⚠️
 - Unit tests cover all branches: PASS
 - Integration test covers full flow: MISSING ⚠️

❌ Issues Found

Issue 1 — Missing new refresh token in response [BLOCKER]
 The story requires issuing a new refresh token alongside the new access
 token (rotation strategy). The current response only returns accessToken
 and expiresIn. The new refresh token must also be returned in the response
 body so the client can store it for the next refresh cycle.
 File: AuthResource.java, line 34
 Fix: Add refreshToken field to TokenResponse record.

Issue 2 — Missing integration test [REQUIRED]
 Acceptance criterion specifies an integration test for the full refresh
 flow. Only unit tests are present. Add an integration test using
 @QuarkusIntegrationTest that exercises the complete path from HTTP
 request through token rotation to database update.

Issue 3 — Magic number 900 [MINOR]
 The value 900 (access token expiry in seconds) is hardcoded in the
 response. This should reference the configuration property
 app.security.jwt.access-token-expiry-seconds to stay consistent
 with how the login endpoint handles the same value.
 File: AuthResource.java, line 36

NEXT STEP: Address Issue 1 and Issue 2, then re-submit for review.
Issue 3 can be addressed alongside or tracked as a minor cleanup task.
```

This review is precise and actionable. Issue 1 is a genuine functional bug — the story required returning a new refresh token, and the implementation missed it. Issue 2 is a missing test that was explicitly specified. Issue 3 is a minor quality issue that the review helpfully flags without blocking progress.

After addressing the issues, the developer runs `bmad-code-review` again (fresh chat) to confirm the changes resolve the review findings. When the review returns `APPROVED`, the story is complete.

---

## Step 4 — Epic Retrospective

After all stories in an epic are complete, the team runs a retrospective on that epic before moving to the next one. This is where the BMad workflow learns and improves.

**Command:** `bmad-retrospective`
**Agent:** Amelia (Developer)
**Input:** The completed sprint status, story files, and review outputs for the epic
**Output:** A retrospective document with structured learnings

The retrospective is not a postmortem. It does not assign blame. It is a structured reflection on three questions:

- What went well in this epic?
- What was harder than expected?
- What should change for the next epic?

**Example retrospective output for Epic E01 — User Authentication:**

```
Epic Retrospective: E01 — User Authentication
Completed: 4 stories, 2 code review cycles, 0 blocker escalations

WHAT WENT WELL
- Architecture decisions from Phase 3 proved accurate — no mid-sprint
 architectural surprises. The Vault integration for JWT key management
 worked exactly as specified in the JWT Signing Decision section of `architecture.md`.
- The project context file prevented all naming convention errors.
 Zero convention violations in the final review pass.
- Story preparation (bmad-create-story) was thorough — most stories
 required no clarification during implementation.

WHAT WAS HARDER THAN EXPECTED
- Token rotation logic was more complex than the story estimated.
 E01-S02 took 1.5x the expected time due to the one-time-use
 enforcement requiring a database transaction that wasn't pre-planned.
- Integration tests for security flows required additional test
 infrastructure setup not covered in the project context.

WHAT SHOULD CHANGE FOR EPIC E02
- Add a "test infrastructure setup" story at the start of any epic
 that introduces new integration test patterns. Don't assume it
 is already in place.
- Update project-context.md to document the @QuarkusIntegrationTest
 setup pattern so Amelia knows it exists in future stories.
- Story acceptance criteria should explicitly state whether an
 integration test is required, not just "unit tests."
 Update the epic template.

TECHNICAL DEBT LOGGED
- TD-003: Rate limiting on /auth/refresh — deferred, track for Epic E05
- TD-004: Refresh token cleanup job (expired tokens) — no story yet,
 add to backlog
```

The retrospective's most important output is the update to `project-context.md`. The discovery that `@QuarkusIntegrationTest` setup was not documented gets added immediately — so the same problem doesn't happen in Epic E02. Through this cycle, the project context grows from a starting point into a comprehensive, battle-tested guide over the project's lifetime.

---

## The Rule That Makes Everything Work: Fresh Chats

> **The non-negotiable rule:** Every workflow step — sprint planning, story creation, implementation, code review, retrospective — runs in its own fresh chat session. This rule has no exceptions. A review run in the same chat as implementation will miss findings that an independent session would catch.

Every step in the implementation cycle — sprint planning, story creation, story implementation, code review, retrospective — runs in its own fresh chat. This rule is so important it deserves explicit explanation.

AI language models have a context window — a maximum amount of text they can hold in active attention at one time. A long conversation fills that window with things that are no longer relevant: earlier drafts, superseded ideas, file contents that have been updated since they were read. As the window fills, the model's ability to reason precisely degrades. It starts making subtle mistakes: applying a pattern it saw earlier but that doesn't apply here, missing a detail because the relevant text has scrolled too far back to be weighted properly.

Fresh chats solve this by ensuring each workflow session starts with a clean, focused context. The continuity between sessions is provided not by conversation history but by documents — the story file, the architecture document, the project context, the sprint status YAML. These are the durable, structured records that carry information forward.

Think of it this way: the documents are the memory. The chat is the session. A new session with the right documents loaded is always more reliable than an old session with accumulated noise.

A common mistake is to implement a story and immediately try to run the code review in the same chat. The review will be less rigorous because the implementation context dominates the window. Start a fresh chat, load the reviewer, and let the review happen in clean context. The fifteen seconds it takes to open a new chat is always worth it.

---

## Mid-Sprint Course Correction

Real projects do not stay perfectly on plan. A stakeholder changes a requirement mid-sprint. A developer discovers an architectural constraint that wasn't anticipated. An external dependency changes its API. These are not failures — they are the normal reality of software development. BMad handles them explicitly.

**Command:** `bmad-correct-course`
**Agent:** John (Product Manager) coordinating with Winston (Architect)
**Input:** A description of the change and the current planning documents
**Output:** Updated PRD, updated architecture (if needed), re-evaluated stories

The correct-course workflow is not a panic button. It is a structured conversation about what changed and what that means for the plan. It asks:

- What is the change? (new requirement, discovered constraint, pivot)
- Which existing stories are affected?
- Does the architecture need to change, or only the stories?
- Which stories are already done and need to be revisited?
- What new stories, if any, need to be created?

**Example scenario:**

Halfway through Epic E01, the security team announces that the company's Keycloak instance will be available three weeks earlier than planned, and the authentication system must integrate with it via OIDC rather than maintaining its own JWT infrastructure.

This is a significant change. The `bmad-correct-course` workflow handles it:

```
bmad-correct-course

> Change description: Security team has confirmed Keycloak OIDC integration
> is now available. Per the JWT Signing Decision section of architecture.md,
> we planned to migrate to Keycloak after launch. The security team is
> requesting we integrate now, before go-live.
>
> Current state:
> - E01-S01 (login endpoint): DONE — implements standalone JWT
> - E01-S02 (refresh endpoint): DONE — implements standalone JWT rotation
> - E01-S03 (logout): PENDING
> - E01-S04 (Angular auth guard): PENDING
```

The workflow output would include:

- An updated JWT Signing Decision section in `architecture.md` reflecting the decision to integrate with Keycloak now rather than post-launch
- Revised stories E01-S03 and E01-S04 updated to reference Keycloak OIDC flows instead of the standalone JWT approach
- Two new stories added: one for migrating the login endpoint to delegate to Keycloak, one for migrating the refresh endpoint
- A note on the already-completed stories (E01-S01, E01-S02) flagging that they will need to be revised once the Keycloak stories are done
- An updated `sprint-status.yaml` reflecting the new story set

The key point is that this change is handled *coherently* — the PRD, the architecture, and the stories all stay aligned. Nothing is changed in isolation. The `bmad-correct-course` workflow ensures that a change in one place propagates consistently to all the documents that depend on it.

---

## Tracking Progress

Throughout Phase 4, the sprint status file is the source of truth for project progress. It can be read directly, but you can also ask for a summary at any time:

**Command:** `bmad-sprint-status`
**Agent:** Amelia (Developer)

This produces a human-readable summary of the current sprint state, suitable for sharing with a product manager or stakeholder:

```
Sprint Status — User Management Module
As of: 2026-05-14

OVERALL: 6 of 14 stories complete (43%)

Epic E01 — User Authentication: 3/4 complete ✅ (1 in progress)
 ✅ E01-S01: Login endpoint with JWT
 ✅ E01-S02: Refresh endpoint
 🔄 E01-S03: Logout and token invalidation (in progress)
 ⏳ E01-S04: Angular login page and auth guard

Epic E02 — User Profile Management: 0/3 complete ⏳
 ⏳ E02-S01: GET /users/{id} profile endpoint
 ⏳ E02-S02: PUT /users/{id} update profile
 ⏳ E02-S03: Angular profile edit component

BLOCKERS: None
DEFERRED DEBT: TD-003 (rate limiting), TD-004 (token cleanup job)
NEXT UP: Complete E01-S03, then E01-S04, then start E02
```

---

## The Full Implementation Loop at a Glance

| Step | Command | Fresh Chat? | Output |
|---|---|---|---|
| Sprint planning (once) | `bmad-sprint-planning` | ✅ Yes | `sprint-status.yaml` |
| Prepare story | `bmad-create-story` | ✅ Yes | `story-{id}.md` |
| Implement story | `bmad-dev-story` | ✅ Yes | Code + tests |
| Review implementation | `bmad-code-review` | ✅ Yes | Approval or change requests |
| Address review feedback | `bmad-dev-story` (revisions) | ✅ Yes | Updated code |
| Re-review (if needed) | `bmad-code-review` | ✅ Yes | Approval |
| Update sprint status | Manual or agent | — | Updated `sprint-status.yaml` |
| Epic retrospective (per epic) | `bmad-retrospective` | ✅ Yes | Lessons + updated project context |
| Course correction (as needed) | `bmad-correct-course` | ✅ Yes | Updated plan documents |



## The Implementation Mindset

Phase 4 is where abstract plans become concrete software. But it is worth pausing to note what changes — and what does not — when implementation begins.

What changes is the type of work: from planning, design, and decision-making to execution, coding, and verification. The conversations shift from "what should we build?" and "how should we build it?" to "build this, exactly as specified, with these conventions, to these acceptance criteria."

What does not change is the requirement for precision. A story file that is vague produces implementation that is vague — code that kind-of works, tests that kind-of cover the behaviour, acceptance criteria that kind-of pass. The quality of Phase 4 output is directly proportional to the quality of Phase 3 preparation. The quality correlation is not a caveat — it is the central value proposition of the BMad Method.

Teams that use BMad well treat Phase 4 as a validation of Phase 3, not as where all the real work happens. If implementation is consistently slower than estimated, consistently requires more course corrections than expected, or consistently produces code review findings about architectural misalignment — the root cause is almost always in Phase 3, not Phase 4.

## Story Sizing and Sprint Velocity

One of the most common implementation planning mistakes is story sizing — estimating how long a story will take based on its apparent complexity rather than its actual scope.

In BMad, story scope is defined precisely by the acceptance criteria and out-of-scope statements in the story file. A story with five acceptance criteria is not necessarily five times as long as a story with one, because the criteria may all be variations on the same implementation pattern. Conversely, a story with one acceptance criterion that touches authentication middleware may take longer than a story with ten criteria that all extend a simple CRUD pattern.

A more reliable sizing heuristic: estimate the number of distinct decision points in the story. Each decision point — a new method to write, a new edge case to handle, a new test to construct — adds roughly the same marginal effort regardless of whether it is the first or the tenth in the story. Count the decision points in the acceptance criteria, and size the story accordingly.

For a Quarkus/Angular stack, typical story sizes:

- **Small (2–4 hours):** A new REST endpoint that follows an established pattern, a new Angular component that mirrors an existing one, a bug fix with a clear root cause
- **Medium (4–8 hours):** A new service method with complex business logic, an Angular feature with multiple component states, an integration with a new external service
- **Large (8–12 hours):** A new entity with full CRUD, a complex workflow spanning multiple services, an Angular feature with async state management

Stories that estimate above 12 hours in a single session should generally be split. Not because they are too hard — but because a session that runs for 12 hours accumulates context window noise that degrades the quality of the later parts of the implementation. Splitting produces two clean sessions, each with fresh context and consistent quality throughout.

## The Developer Agent's Consistency Advantage

The single most important property of Amelia (the Developer agent) is not intelligence — it is consistency. She applies the same conventions, follows the same patterns, and produces the same quality of implementation in story 50 as she did in story 1. Human developers, however skilled, do not have this property. Consistency degrades under time pressure, under context-switching, under the accumulation of project fatigue.

This consistency has a compounding effect on codebase quality. A codebase where every story was implemented against the same project context file is a codebase with coherent patterns — patterns that a new developer can learn once and apply everywhere. A codebase where each developer applied their own interpretation of the conventions is a codebase full of subtle inconsistencies that slow everyone down.

The project context file is what produces this consistency. The quality of the project context file is the primary determinant of the quality of the implementation. A rich, precise project context file produces rich, precise implementations. A sparse project context file produces implementations that fill in the gaps with plausible defaults — which are never as good as the team's considered conventions.

## Parallelising Implementation

On teams with multiple developers, Phase 4 can be parallelised across epics. Epic E01 (User Authentication) and Epic E02 (User Profile Management) can be implemented simultaneously by different developers if their dependencies permit it.

BMad's sprint status file makes parallel implementation trackable. Each developer updates the status of their stories independently. The sprint status file records both the in-progress state and which developer is working on which story, preventing two developers from starting the same story simultaneously.

The constraint on parallelism is story dependencies. If E02-S01 (GET /users/{id} profile endpoint) depends on an entity created by E01-S03 (user entity with authentication fields), E02-S01 cannot begin until E01-S03 is complete. The story file's dependency section makes these constraints explicit, and the sprint planning workflow sequences stories to respect them.

For maximum safe parallelism, plan sprint sequences that identify the stories with no dependencies on other in-progress stories — these are the stories that can be safely started immediately by any available developer.

## Quality Indicators to Monitor During Implementation

Phase 4 produces measurable signals about the health of the planning that preceded it. Monitoring these signals lets teams identify problems early and address root causes rather than symptoms.

**Code review finding rate:** If every story produces multiple code review findings, the acceptance criteria are either underspecified (the developer did not know what was expected) or the project context is incomplete (the developer did not know what conventions to apply). A healthy project should have most stories pass code review with zero or one minor findings.

**Course correction frequency:** If `bmad-correct-course` is invoked multiple times per epic, the PRD requirements were not stable enough when architecture began. Each course correction late in Phase 4 costs multiples of what it would have cost to address in Phase 2.

**Retrospective insight quality:** Retrospectives that consistently identify the same category of problem (acceptance criteria too vague, test requirements unclear, dependency tracking inadequate) indicate a systematic gap in story creation or epic planning. The retrospective feedback loop exists to fix these gaps — if the same gap appears in three consecutive retrospective reports, the fix was not applied.

**Sprint closure rate:** Sprints that consistently end with several stories in a "done but needs revision" state indicate that the definition of done is being applied inconsistently. In BMad, a story is done when all acceptance criteria are met and code review has approved it. "Done but needs revision" is not a valid state.
