# Chapter 14: Security with BMad — Reviews, Decisions, and the Security-First Mindset

Security is not an activity of its own. It is a quality that touches all four activities. BMad has no security agent and no security phase. Security work is spread across the rules you write while planning, the decisions Winston records, the review lenses that run in every build, and the lessons you write back after something goes wrong. This chapter shows how to combine them into layered defenses, and how to make sure that the lessons from a security incident change the process for good.

## Security as a First-Class Concern

Security is not a feature to add at the end of an epic. Like performance and reliability, it is a quality to think about in every activity. A system that works correctly but is easy to exploit has not been built well.

AI-assisted development raises the stakes in two ways. Agents write code faster than people can read it, so a weak review habit lets more unreviewed code through than it ever did before. And agents follow instructions: a rule written down once is applied in every session, while a rule nobody wrote down is applied by chance. Both effects point to the same practice. Write security rules where every session reads them, and give every change an independent review before a person accepts it.

BMad works at several levels. Some tools exist to find security problems in code. Some record security rules while planning, so that later work inherits them. Some stress-test configuration, documents, and decisions before anyone builds on them. Together they form a layered practice that you can scale to how much is at stake.

This chapter maps the security-relevant parts of BMad, explains when to use each, and gives a recommended sequence for a focused security pass on an existing codebase or a finished epic.

---

## Security Across the Four Activities

Before looking at individual tools, it helps to see where security concerns come up and what BMad offers at each point:

| Activity | Security concern | BMad response |
|---|---|---|
| **Clarify** | Regulations and threats nobody has named yet | Mary's cited research with `bmad-deep-recon`; compliance questions recorded as `[ASSUMPTION]` or open questions |
| **Plan** | Security rules missing from the requirements | Invariants (`INV-N`) in the PRD; rules, edge cases, and failure modes in each epic PRD; EARS requirements that a test can check |
| **Plan** | Insecure architecture | Winston's `AD-n` decisions, his `security-review` document against OWASP Top 10 or STRIDE, and his `production-readiness` review before launch |
| **Build and verify** | Vulnerable code, missing checks, untested boundaries | The review inside every `bmad-build` run; `bmad-code-review` with its four lenses and any security lens you add; tests from `bmad-qa-generate-e2e-tests` or TEA |
| **Learn and adjust** | The same mistake happening twice | `bmad-retrospective`; Winston's blameless `postmortem`; new rules in `AGENTS.md`, in the review lenses, or in the PRD's invariants |
| **Any time** | Configuration, deployment files, documents | `bmad-review` with the adversarial and edge-case lenses on any file you point it at |

BMad has no "security agent". The closest is Winston, who coaches security reviews, threat modeling, and postmortems. Beyond him, security capability lives in review lenses, in templates, and in the optional TEA module, which approach the problem from different angles. Used together, they give you defense in depth.

---

## Security Rules Start in Plan

The cheapest security fix is a rule nobody has to fix, because it was written down before the first line of code. Version 7 gives security rules two homes in the planning documents.

### Invariants in the PRD

An **invariant** is a binary rule that every epic of an initiative inherits: it holds or it does not. John writes invariants in the initiative PRD in EARS syntax (Chapter 6), using the *Ubiquitous* form ("the service shall…") or the *Unwanted* form ("IF …, THEN the service shall…"). Security rules belong here when more than one epic must obey them. The user management service from Chapter 6 has two:

- **INV-1 — Credentials stay in Keycloak:** The service never stores, logs, or receives a user's password; Keycloak holds every credential.
- **INV-2 — Role audit:** Every change to a user's roles records who made it, when, and what changed.

Because every epic cites its binding invariants by ID, and every story traces its requirements back to them, these rules travel the whole way from the PRD to the code review. The `quick` reviewer in `bmad-build` and the `bmad-code-review` lenses check the diff against the traced `REQ`, `INV`, and `OKR` IDs. A change that sends a password through the service fails review because it breaks `INV-1`, not because a reviewer happened to think of passwords.

A useful question to ask John while writing the PRD: *what must never happen, whoever builds the next epic?* The answers are usually security and privacy rules. An unknown address must not reveal whether an account exists. An administrator must not grant themselves a role. Personal data must not reach the logs. Any of these that applies to several epics is an invariant. A rule that only one epic needs goes in that epic's PRD.

### Rules, Edge Cases, and Failure Modes in the Epic PRD

The epic PRD has a section on **rules, edge cases, and failure modes**. That is where epic-specific security behavior is settled before Sofia writes stories. In the sign-in and recovery epic, it settles questions like these: what the reset form shows for an unknown address, how long a reset link stays valid, what happens when someone requests five links in a minute, and what a locked account sees. Each answer becomes a requirement in EARS syntax:

```markdown
- **E01-REQ-05 — No account discovery:** WHEN a user submits an unknown email address,
  the reset form shall show the same confirmation as for a known address.
- **E01-REQ-06 — Expired link:** IF a user opens a reset link older than 30 minutes,
  THEN Keycloak shall refuse it and the app shall offer a new request.
```

These are the requirements of the password-reset story from Chapter 7. Requirements written this way are testable. `spec_lint.py` checks the syntax, and the test skills tag each scenario with the requirement it covers.

### Winston's Security Decisions

Security decisions that bind several epics become `AD-n` decisions in Winston's architecture spine, each with what it binds, what it prevents, and the rule. `AD-1` from Chapter 7 is a security decision as much as an architecture one: Keycloak owns identity, which prevents a second user store and keeps passwords out of the service. When a decision has real alternatives, such as tenant isolation in the database or in the application, Winston can write a full decision record:

```text
/bmad-agent-architect Help me choose between Postgres row-level security and application-level tenant checks for our app.
```

For features built on a language model, the architecture templates go further. The spine has a section on AI and probabilistic boundaries, and the epic architecture asks for a tool permission table: each tool, the data it can reach, its side effects, and its authentication and tenant checks. If your user management service ever adds an AI assistant for administrators, that table is where you decide it may read users but never change roles.

---

## Winston's Security Review

Winston's `security-review` template is the most direct security tool in Version 7. It reviews one system against a security standard. By default that is the current OWASP Top 10 or STRIDE. It also supports the OWASP API and LLM Top 10, SOC 2, HIPAA, PCI-DSS, or a custom catalog of your own.

```text
Hey Winston, run a security review of the user management service against the OWASP Top 10.
```

The review works like a reviewer walking the standard with the system's owner, one row at a time:

1. **Scope and evidence first.** Winston asks what is in scope and which standard to walk. He then asks for the evidence you already have — architecture documents, test and scan results, known issues, accepted risks — and reads it before the first row.
2. **Architecture and data flows.** Where data enters, moves, and rests, and which trust boundaries it crosses, drawn as a flowchart. For risky exchanges such as sign-in or password reset, a sequence diagram of the key request flows.
3. **One finding per row.** For each item of the standard, Winston asks how this system handles it and where that is enforced. "The framework handles it" is not an answer until you say where. Each row gets exactly one status: `pass`, `gap`, `unverified` (nobody knows yet, so the check to run becomes the action), or `not applicable`. Every gap gets a severity: `critical`, `high`, `medium`, or `low`.
4. **Risk decisions.** A gap that will not be fixed now is recorded with who accepted it, why, and when it is revisited.
5. **Remediation plan.** A table of each gap to fix, with action, owner, priority, and target date. A gap with no owner is not planned. Winston asks who, or moves it to the risk decisions.
6. **Open questions.** What could not be checked, and who can answer it.

When the system uses a language model, retrieval, or an agent loop, the review also probes indirect prompt injection, tenant and access isolation before retrieval, and least-privilege approval gates for tools.

Two rules keep the document honest. Winston records no test result, CVE, scan output, or compliance statement that you did not supply. And in fast mode he asks once for the evidence you have and marks every other row `unverified`. A fast security review is therefore a list of what nobody has checked yet, not a false sense of safety.

An excerpt of the findings for the user management service:

```markdown
## Findings

### Broken access control
| Item | Status | Evidence | Severity |
|---|---|---|---|
| Users read only their own profile | gap | `GET /users/{id}/profile` checks the role, not the owner (seen in walkthrough) | high |
| Role changes require the admin role | pass | `@RolesAllowed("admin")` on `RoleResource`; covered by `RoleResourceIT` | — |

### Cryptographic failures
| Item | Status | Evidence | Severity |
|---|---|---|---|
| Passwords stored safely | not applicable | INV-1: the service never receives passwords; Keycloak holds them | — |
| TLS on every external connection | unverified | Nobody has checked the ingress configuration | — |

## Remediation plan
| Action | Owner | Priority | Target |
|---|---|---|---|
| Add an ownership check to the profile endpoint | Backend team | High | E02 |
| Check TLS settings on the ingress | Platform team | Medium | Before launch |
```

The document lands in its own folder, `security-review-<slug>/`, like every facilitated document. The gaps go to Sofia as bug tickets or as requirements for the epic that will fix them. That way the fix goes through the normal build and review, instead of becoming a side task that nobody verifies.

Winston has two related templates. **Production readiness** audits a service before launch across failure modes, capacity, observability, and tested recovery. It ends in a Go, Conditional Go, or No-Go verdict, and its failure modes include secret and certificate expiry. **Postmortem** is for after an incident and is covered at the end of this chapter.

---

## Review in Every Build

Every `bmad-build` run ends with a review before a person sees the result (Chapter 8). By default that is the `quick` depth: one reviewer with no prior context, which checks the diff against the plan, the project rules, and the ticket's traced IDs. For stories that touch authentication, authorization, personal data, or payments, raise the depth to `thorough` for that run by saying so in the prompt:

```text
/bmad-build story-reset-forgotten-password — thorough review
```

### The Four Lenses, Read for Security

The thorough review runs four independent lenses in parallel. None of them is a security lens by name, but each one catches a different kind of security defect:

- **Blind Hunter** sees only the diff, with no story and no intent. It finds what the code does that nobody asked for. Debug endpoints, an over-broad query, and a log line that prints a token all show up here.
- **Edge Case Hunter** walks branches and boundaries: nulls, empty values, races, error states. That covers the gaps attackers rely on. It checks an empty `Authorization` header, a missing claim versus a null one, two token refreshes at the same moment, and a pagination boundary that returns one record too many.
- **Verification Gap Reviewer** finds changed behavior that could break later with no test to catch it. An ownership check with no test that proves a stranger gets `403` is a verification gap, and next month's refactoring can remove it silently.
- **Intent Alignment Auditor** compares the diff with the intent. It lists the reasonable readings of the requirement, then says which one the code implements. If the requirement says "the same confirmation for an unknown address" and the code returns a different message, this lens reports the mismatch.

### Triage and Why Introduced Bugs Never Wait

After the lenses report, triage checks each finding at its exact location, reading the code around the hunk, and either dismisses it with a recorded reason or sorts it:

- **Patch** — one clear fix, applied in the session.
- **Defer** — a real bug that already existed before this change. It is appended to `deferred-work.md` so it does not vanish.
- **Decision needed** — several reasonable fixes; triage lays out the options and recommends one.

One rule matters most for security: **a bug introduced by the current change is never deferred.** An authorization hole that the story created is a patch or a decision now, not technical debt. Pre-existing holes that the review finds along the way do get deferred, so review `deferred-work.md` with Sofia before the next epic. A deferred security finding with a severity of `high` usually deserves its own bug ticket.

### `bmad-code-review` Before Merging

For anything outside a single build — a pull request, a colleague's branch, a range of commits — `bmad-code-review` runs the same four lenses by default, verifies each finding against the code, and fixes the clear ones. Pass the ticket or the build plan whenever you can. Without them the review runs in no-plan mode and can only check the diff against itself, and the Intent Alignment Auditor has nothing to compare against.

In a pipeline, `bmad-code-review` can review every pull request without anyone present. Tell it not to ask questions, or make it non-interactive with `bmad-customize`. If the bot must never change code, use `no-code` mode so it writes a handoff block for a developer or a coding agent instead of patching. Chapter 8 covers the setup.

An example of a finding that blocks a merge:

```text
Finding (Edge Case Hunter, verified) — severity: high — route: patch
Location: UserProfileResource.java:47
GET /users/{id}/profile returns the profile for any authenticated user.
An authenticated user can read every other profile by trying IDs.
Fix: compare {id} with the caller's subject, or require the admin role.
Traces to: E02-REQ-03 (a user reads and edits only their own profile).
```

---

## Adding a Security Lens

The four default lenses are general-purpose. When your organization has its own security standard, add a lens that reviews against it. The lens list is customizable in both `bmad-build` and `bmad-code-review` (Chapter 13). Ask `bmad-customize` in plain English, or read the result it writes. For the pull request review, it looks like this in `_bmad/custom/bmad-code-review.toml`:

```toml
[[workflow.thorough_lenses]]
id = "security"
name = "Security Reviewer"
when = "the diff touches authentication, authorization, input handling, persistence, logging, or configuration"
instruction = """
Launch a context-free subagent with this prompt:

Read docs/security-standard.md at the repository root completely. It is the
team's security standard. Then read the unified diff at `{diff_file}`.
Report every place where the change breaks the standard, lets untrusted input
reach a query, command, or template, widens access, or writes secrets or
personal data to logs. Each finding: the location, what goes wrong, and the
rule it breaks.

Review by inspection only. Do not modify code or run builds or tests.
"""
```

A few details make this work:

- **The `id` decides whether a lens is added or replaced.** `security` is a new id, so the lens runs beside the four shipped lenses. Reusing a shipped id, such as `blind-hunter`, would replace that lens instead.
- **`when` keeps the cost down.** The lens runs only when its condition applies, so a CSS change does not pay for a security review.
- **The lens starts without context.** It sees only what its instruction tells it to read, which is why the instruction names the standard. Workflow-level `persistent_facts` reach the orchestrating session, not a lens that starts cold.
- **A lens can run anything.** The instruction is the lens's whole recipe. The docs mention routing a lens to a different model, and the shipped comments mention running an external reviewer from the shell. A second model with no stake in the implementation is a cheap source of independent findings.

Add the same lens to `_bmad/custom/bmad-build.toml` if you want it in builds with thorough review as well. The two skills keep separate lens lists.

---

## Reviewing More Than Code

Many security defects are not in source code. A permissive CORS setting, a Kubernetes role with cluster-wide rights, an OpenAPI specification that forgets a security scheme, an architecture document that promises encryption nobody built — none of these appear in a diff of Java classes.

`bmad-review` reviews any content you point it at — a file, a branch, a ticket, a document — through lenses: **adversarial** and **edge case** for anything, **verification gap** for code, **structure** and **prose** for documents. You can name the lenses, and add areas to keep in mind:

```text
/bmad-review src/main/resources/application.yaml k8s/deployment.yaml — adversarial and edge case lenses; also consider secrets handling, CORS, and log levels in the prod profile
```

Every finding comes back in the same shape: the lens, the location, the condition that exposes the problem, the concrete fix or guard, and what goes wrong if it ships as is. By default you get both a Markdown report and the raw JSON:

```json
[
  {
    "lens": "adversarial",
    "location": "application.yaml:14",
    "trigger_condition": "quarkus.datasource.password is set in plain text in the prod profile",
    "guard_snippet": "quarkus.datasource.password=${vault.kv.secret.db-pass}",
    "potential_consequence": "Anyone with read access to the repository has the production database password"
  },
  {
    "lens": "adversarial",
    "location": "application.yaml:22",
    "trigger_condition": "quarkus.http.cors.origins=* in the prod profile",
    "guard_snippet": "Restrict quarkus.http.cors.origins to the admin console and portal origins",
    "potential_consequence": "Any website can call the API from a signed-in user's browser"
  }
]
```

`bmad-review` reports and leaves the fixes to you. It does not verify findings against code the way `bmad-code-review` triage does. Read its output as a list of things to check, especially from the adversarial lens. That lens must report at least ten concrete findings and treats an empty list as a reason to look again, so some findings will be minor.

**When to run it:** on configuration and deployment files whenever they change; on an architecture document before slicing; on the OpenAPI specification before the frontend depends on it.

### A Debate Before the Review: Vex

For a design question rather than a diff, open the **Code Review Crew** in party mode (Chapter 12). Its member Vex threat-models inputs and names concrete exploit paths, while Grumbal assumes the code is broken and Boundary checks races, oversized inputs, and retries:

```text
/bmad-party-mode --party code-review-crew How could someone abuse the password reset flow?
```

The crew debates; it does not verify. Use it to find the questions, then use the review skills to check the answers.

---

## Tests at the Security Boundaries

A security rule without a test is a rule that next month's refactoring can remove without anyone noticing. Version 7 offers two levels of test generation (Chapter 15 covers them fully).

**`bmad-qa-generate-e2e-tests`** is part of the Method module. It proposes one-sentence scenarios, tags each with the `REQ`, `INV`, or `OKR` IDs it covers, waits for your confirmation, and writes API and end-to-end tests in your existing framework. It covers main paths and user-visible errors. For a secured endpoint, the user-visible errors include `401` and `403`:

```java
// E02-REQ-03: a user reads and edits only their own profile
@Test
void getProfile_withoutToken_returns401() {
    given()
        .when().get("/users/{id}/profile", testUser.id)
        .then().statusCode(401);
}

@Test
void getProfile_ofAnotherUser_returns403() {
    given()
        .auth().oauth2(otherUserToken)
        .when().get("/users/{id}/profile", testUser.id)
        .then().statusCode(403);
}

// E01-REQ-05: the same confirmation for an unknown address
@Test
void requestReset_forUnknownAddress_showsSameConfirmation() {
    given()
        .contentType(JSON)
        .body(Map.of("email", "nobody@example.com"))
        .when().post("/auth/password-reset")
        .then().statusCode(202);
}
```

The skill runs every new test twice to rule out flakiness. If a test catches a real bug, the skill reports the bug and keeps the failing test rather than weakening the assertion. For security tests, that behavior is exactly what you want.

**TEA**, the optional Test Architect module with Murat, goes further. It adds risk-based test design, requirement-to-test traceability, test review, assessments of non-functional requirements — including security — and release gates. When the stakes are high, security thresholds planned before building, an audit of the security evidence before release, and a gate that refuses a release while critical scenarios lack coverage turn "we tested security" into evidence. Chapter 15 covers how to install and run it.

---

## The Recommended Security Pass

For a focused security review of an existing codebase or a finished epic, this sequence gives the most value per session:

**Step 1 — Settle the rules agents follow.** Run `bmad-project-context`. It asks explicitly for the governance, security, and compliance rules you want followed no matter what the code currently does, and it can read outside sources such as an organization handbook. Without written rules, every later step reviews against guesses.

**Step 2 — Walk a standard with Winston.** Run a `security-review` of the system against the OWASP Top 10, or against STRIDE for a new design. This gives you the map: which areas pass, which have gaps, and which nobody has checked.

**Step 3 — Review configuration and the API surface.** Run `bmad-review` with the adversarial and edge-case lenses on configuration, deployment files, and the API specification. This finds misconfiguration that no review of method-level code will find.

**Step 4 — Run a thorough code review.** Run `bmad-code-review` on the epic's branch or the open pull requests, with your security lens added. Pass the tickets so the review can trace intent.

**Step 5 — Test the boundaries.** Generate tests for every gap you fixed and every access rule that had no test, with `bmad-qa-generate-e2e-tests` or TEA.

**Operational notes for security reviews:**

> **Security review rule:** Use a fresh chat for every review. A review run in a session that already holds the implementation shares its assumptions and finds fewer problems. Independent session, independent findings.

- **Use an independent model where you can.** Routing a lens to a different model from the one that wrote the code gives you a reviewer with no attachment to the implementation choices.
- **Treat high-severity findings as blocking.** Mark a story done only after its high-severity findings are fixed. For bugs the story introduced, triage already enforces this. For pre-existing ones, give them a ticket before the epic closes.
- **Stop looping when findings turn exotic.** The docs advise stopping extra review passes once findings narrow to low-value edge cases. If a third pass still finds serious problems, the cause is upstream, in the design or the requirements, and the fix belongs there.

---

## Security Rules in `AGENTS.md`

The first edition advised writing a long security conventions section into `project-context.md`. Version 7 replaces that file with a short block in `AGENTS.md` that `bmad-project-context` maintains (Chapter 9), and the rules for what belongs in the block are stricter. A line earns its place only if removing it would change what an agent does. Language and framework defaults stay out, because models already know them, and mechanical rules belong in a linter or a CI check.

For security that means three places, not one:

| Kind of security rule | Where it belongs | Example |
|---|---|---|
| Policy the code cannot express, or a non-default convention | `AGENTS.md` | "Read the caller's identity from `SecurityIdentity`; never parse the raw token." |
| A rule a tool can check | A linter, an architecture test, a secret scanner in CI | "Every REST resource method has `@RolesAllowed` or `@PermitAll`" as an ArchUnit test |
| The full security standard | A document the security lens reads | `docs/security-standard.md`, named in the lens instruction |

For the user management service, the `Policy` and `Pitfalls` parts of the block might gain these lines:

```markdown
## Policy
- Read the caller's identity from `SecurityIdentity`; never parse or decode the raw token.
- Check resource ownership in the service layer, not in the resource class; `OwnershipGuard` does it.
- Never log request bodies under `/auth/`; they can contain reset tokens.
- Write a role-audit record for every role change through `RoleAuditService` (INV-2).

## Pitfalls
- Keycloak admin tokens are cached in `KeycloakAdminGateway`; a second admin client leaked a token into a debug log.
```

Notice what is missing: "use parameterized queries" and "validate input with Bean Validation". Those are the framework's defaults; an agent follows them anyway, and the review lenses catch the exceptions. The lines that remain are the ones an agent would otherwise get wrong in *this* codebase.

---

## Security of the Tooling Itself

A security chapter has to look at BMad too, not only at the code it helps you build.

**Where your code goes.** BMad runs locally and sends nothing to BMad. Your code goes only to the model you configured in your coding tool and to integrations you set up yourself. Chapter 2 explains this in detail, including the two kinds of network traffic a security review will ask about.

**Scanner warnings at install.** The Skills CLI shows a security risk table from three scanners: Gen Agent Trust Hub, Socket, and Snyk. Some BMad skills get a medium or high rating. The docs list the reasons, and each is deliberate: skills run Python scripts from `_bmad/scripts/` with `uv run`; customization files can add activation steps; some skills read text written by other people, such as tickets, issues, and pull request diffs, which scanners treat as a prompt injection risk; and some skills suggest installing a missing skill with `npx skills add`. Read the reasons, then decide. Do not dismiss the warnings unread.

**Customizations run with your tool's permissions.** Skills run with your coding tool's permissions, and a file in `_bmad/custom/` can add steps that a skill runs. Add only customizations you trust. Review changes to `_bmad/custom/` the way you review changes to the build pipeline, for example by listing the folder in `CODEOWNERS`.

**Text written by others is input, not instruction.** A ticket from a public tracker or a pull request from an outside contributor can contain text aimed at the agent that reads it. Keep human review on anything that reaches production. Do not let an unattended review bot with write access act on pull requests from strangers.

**Unattended runs cannot change their own rules.** `bmad-build-auto` never edits `AGENTS.md` or `CLAUDE.md`. Proposed changes to them go to the plan's deferred list for a person to read (Chapter 11). Keep it that way when you write your own automation around it.

**Evals run without permission prompts.** `bmad-eval` (Chapter 13) runs skills unattended and turns permission prompts off. Runs are not sandboxed unless your recorded runner command wraps the CLI in a sandbox. Run evals in a container or a throwaway environment, never against a checkout with production credentials.

---

## Building a Security Culture Through BMad

Security culture is one of the hardest things to build in a development team. The tools exist and the knowledge exists. What is hard is consistency. Security reviews that happen sometimes, on some code, chosen by whoever happens to be reviewing, give uneven protection, and vulnerabilities slip through the gaps between reviews.

BMad builds security into the process rather than adding mandates. Invariants come from the PRD, so every epic inherits them. The review runs at the end of every build, so nobody has to remember it. Triage never defers a bug that the change introduced, so a story cannot be "built" with a hole it created. When security is part of the workflow, invoked the same way as everything else and producing findings that block completion, it becomes the default.

The review lenses do not require security expertise from the developer. They apply structured analysis — the blind read, the boundary walk, the test-gap search, the intent check — that surfaces security issues without the developer having to keep every vulnerability class in mind. The developer's job is to run the review and resolve the findings. The lenses' job is to find the problems.

This does not replace dedicated security expertise: penetration testing, threat modeling by specialists, compliance audits. It does mean that basic security hygiene is applied to every story, in every epic, without exception. It also means the specialists' findings have somewhere to go: an invariant, a lens, a line in `AGENTS.md`.

---

## The OWASP Top 10 in the BMad Context

The OWASP Top 10 is revised every few years, and its numbering changes between editions, so this section uses category names rather than numbers. Winston's `security-review` checks the current items on the web when it needs to. Knowing which BMad tool tends to catch which category helps you choose where to look first.

- **Broken access control** is the most common finding in web services and the one the review lenses catch best. The Edge Case Hunter finds checks that hold for expected inputs but fail at the edges, the Intent Alignment Auditor finds checks the requirement asked for and the code left out, and generated tests keep the `403` paths from regressing. Winston's review asks *where* each access rule is enforced.
- **Injection** is caught in code review: string-built queries, commands built from input, templates rendered without escaping. The Blind Hunter is good at noticing it because it reads the code without the story's assurances.
- **Cryptographic failures** are mostly decided before any code exists. Settle them with Winston as `AD-n` decisions — what is encrypted, where keys live, which component holds credentials (`INV-1`) — and review configuration with `bmad-review`.
- **Security misconfiguration** is the main target of `bmad-review` on configuration and deployment files: CORS, debug flags, default accounts, broad cluster roles, verbose error pages.
- **Authentication failures** are found by the Edge Case Hunter in token handling and session code: expiry, refresh races, missing versus empty claims. With Keycloak owning identity (`AD-1`), much of this surface moves to Keycloak's configuration, which belongs in Winston's review.
- **Logging and monitoring failures** are the weakest spot of automated review, because a missing alert leaves nothing in a diff to find. Cover them in planning: an invariant such as `INV-2` for audit, instrumentation in the epic PRD, and alerts in the production readiness review.

---

## Security Testing and Release Gates with TEA

The most complete security testing combines BMad's review tools with TEA. Install TEA as described in Chapter 15. Mapped to the activities, the integration looks like this:

**Plan:** Murat's test design (`bmad-tea-test-design`) runs at system level once the architecture is settled. Next to its risk assessment, it records the thresholds for non-functional requirements, security included, and the evidence that will prove each one. Run per epic, it scores each risk by probability and impact and assigns priorities from P0 to P3. A scenario whose failure would have a security consequence with no safe workaround is P0. Thresholds that nobody can state go back to John or Winston as sharper invariants or decisions before stories are built.

**Build and verify:** TEA's automate skill generates deeper suites — fixtures for users with different roles, tokens in different states, payloads at the limits — on top of what `bmad-qa-generate-e2e-tests` writes. With red mode, failing acceptance tests for the security requirements can be written before implementation starts (ATDD). To run that before every full build, customize the build's implementation handoff (Chapter 15).

**Before release:** TEA's NFR audit (`bmad-tea-nfr`) checks the evidence that now exists — test reports, scans, logs, monitoring — against the planned thresholds and rates each category, security included, as PASS, CONCERNS, or FAIL. Its traceability skill (`bmad-tea-trace`) maps requirements to tests and then makes the gate decision, also PASS, CONCERNS, or FAIL. The gate requires full coverage of P0 scenarios, so a critical security scenario without a test blocks the release. Waivers are recorded separately, so an accepted risk stays visible.

---

## The Security Incident Learning Loop

When a security incident happens — a vulnerability report, unauthorized access, a penetration test finding — the goal is not only to fix it but to make sure the process would catch the next one.

Version 7 removed the first edition's forensic investigation workflow. The structured route is now Winston's **postmortem** template:

```text
Hey Winston, help us write a postmortem for last Tuesday's profile data exposure.
```

The postmortem is blameless by design: it assumes people acted sensibly on what they knew, and it fixes systems and processes, not people. It also puts facts before causes:

1. **Records before memory.** Winston asks for timestamped logs, chat, tickets, and alerts before reconstructing anything. An event placed from memory alone is tagged `[ASSUMPTION]`.
2. **Timeline first.** Events from the earliest trigger through detection, response, and resolution, in one time zone. Talk of causes waits until the timeline is settled.
3. **Contributing factors.** The trigger is separated from the conditions that let it do harm. When an answer stops at "human error", Winston asks what let the mistake happen, more than once.
4. **Action items.** Each with an owner, a due date, the factor it addresses, and whether it prevents, detects, or mitigates. Winston pushes back on "be more careful" when a system could change instead.
5. **Communication.** When customers were told or still need telling, a separate plain-language customer notice with no internal names or system details.

The action items are where the loop closes. Each one lands where the next session will feel it:

| The lesson | Where it goes | Who changes it |
|---|---|---|
| "Agents keep calling the admin API directly" | A pitfall in `AGENTS.md` | `bmad-project-context`, Record intent |
| "Nobody checked ownership on new endpoints" | A security lens, or an architecture test in CI | `bmad-customize`, or a story for Amelia |
| "Every epic must protect personal data in logs" | A new invariant in the initiative PRD | John, then Sofia updates the affected tickets |
| "The exposed endpoint still exists in another module" | A bug ticket | Sofia |

The incident then becomes a permanent change to the process, not a one-time response. This is why teams that use BMad over several projects tend to get more complete security coverage over time. Each incident or near miss changes a rule, a lens, or an invariant, and that change applies to every later story.

---

## Security Checklist by Activity

**Clarify**

- [ ] Regulations that apply to the data are named, with sources from `bmad-deep-recon` where needed.
- [ ] Unconfirmed compliance answers are tagged `[ASSUMPTION]` with someone to confirm them.

**Plan**

- [ ] Security rules shared by several epics are invariants in EARS syntax.
- [ ] Each epic PRD settles its rules, edge cases, and failure modes.
- [ ] Security decisions that bind several epics are `AD-n` decisions in Winston's spine.
- [ ] A `security-review` exists for systems that handle personal, financial, or health data.

**Build and verify**

- [ ] High-risk stories run with `thorough` review.
- [ ] A security lens reviews against the team's standard.
- [ ] Every access rule has a test that proves a stranger is refused.
- [ ] High-severity findings are fixed before a story is marked done.

**Learn and adjust**

- [ ] Deferred security findings have tickets before the next epic starts.
- [ ] Every incident gets a blameless postmortem, and each action item has an owner and a date.
- [ ] Lessons land in `AGENTS.md`, a lens, an invariant, or a ticket, never only in a document.
