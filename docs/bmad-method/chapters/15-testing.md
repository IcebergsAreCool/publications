# Chapter 15: Testing with BMad — Tests in Every Build, the QA Skill, and the Test Architect

Testing in BMad happens on three levels. Every build writes and runs unit tests as part of the change. `bmad-qa-generate-e2e-tests` adds API and end-to-end tests to features that already work. The optional Test Architect module, TEA, adds risk-based test strategy, acceptance tests before coding, traceability, and release gates. This chapter explains each level, when to use it, and how to combine them, starting where good tests actually start: in the ticket.

## Three Levels of Testing

Choosing how much testing machinery a project needs is one of the more consequential decisions in a BMad project. The three levels are not alternatives but layers, and most projects use the first two from day one:

| Level | What it is | Where it comes from | When it runs |
|---|---|---|---|
| **Tests in the build** | Unit tests written with the change; the existing suite kept green | `bmad-build` (Amelia) | Every build session |
| **API and end-to-end tests** | Tests that exercise finished features the way a user or client does | `bmad-qa-generate-e2e-tests`, part of the Method module | After a story or a feature works |
| **Test architecture** | Risk-based test design, acceptance tests before coding, deeper suites with fixtures, test review, traceability, NFR evidence audits, release gates, evaluations of AI behavior | TEA module, with Murat | When the stakes, the suite size, or the compliance requirements call for it |

The docs give a clear starting recommendation: most projects should start with `bmad-qa-generate-e2e-tests`. Add TEA when the suite grows large enough to need structured fixtures, deeper test planning, or release quality gates.

---

## Tests Start in the Ticket

BMad's testing philosophy is not test-driven development in the traditional sense of writing tests before code, although TEA supports that too. It is closer to *testability-driven* development: every requirement must be testable before anyone builds it, and the test suite that results should match the risk of what was built.

Version 7 makes this concrete. Story requirements are written in EARS syntax: one atomic rule per line, starting with *when*, *while*, *if … then*, or a plain *shall*. Each comes with a verification check, and `spec_lint.py` checks the syntax. The password-reset story from Chapter 7 shows the shape:

| Requirement | Condition | Expected result | Verification |
|---|---|---|---|
| E01-REQ-04 | Known address submitted | Keycloak sends an update-password email | Integration test against Keycloak dev service |
| E01-REQ-05 | Unknown address submitted | Same confirmation page, no email sent | Angular component test and API test |
| E01-REQ-06 | Link opened after 31 minutes | Link refused; "request a new link" shown | End-to-end test |

"Users can reset their password" is not testable. "WHEN a user submits an unknown email address, the reset form shall show the same confirmation as for a known address" is. When a requirement cannot be written that way, it is not specific enough to build, and the right fix is in planning, not in the test.

This makes the link between planning quality and test quality explicit. A story with precise, traceable requirements produces a clean test suite almost automatically. Every test skill in BMad reads the ticket's `REQ`, `INV`, and `OKR` IDs and tags its tests with them. A story with vague requirements produces tests full of judgment calls about what "working" means, and those calls differ between stories and between sessions. The test skills amplify the quality of the stories they test. They cannot make up for stories that lack it.

---

## Tests Inside Every Build

`bmad-build` writes unit tests alongside the feature and makes sure the existing tests keep passing (Chapter 8). The build plan carries a verification section: the commands that prove the change works. The build runs them, and a failing command counts as unfinished work. When the plan's frozen intent contains an input/output and edge-case matrix, the build also checks that every row of that matrix is covered by at least one test.

Three details matter for testing:

- **The size of a build session excludes tests.** One build session aims at one goal of about 500 changed lines, *tests excluded*. A well-tested change is not penalized for its tests.
- **The review looks for missing tests.** In a thorough review, the **Verification Gap Reviewer** finds changed behavior that could break later without any test catching it. A new authorization check without a test that proves a stranger gets `403` is reported as a gap even when the code is correct.
- **A walkthrough is not a test.** `bmad-walkthrough` helps a person understand and inspect a change. It complements tests; it does not replace them.

What the build does not do is write a broad API or end-to-end suite for every story. That is the job of the next level.

---

## The Built-in QA Skill — `bmad-qa-generate-e2e-tests`

**Module:** Method (nothing extra to install)
**Invoke:** `/bmad-qa-generate-e2e-tests`, or ask Amelia for tests
**When to run:** After a story or a feature works, in a fresh chat

The QA skill adds API and end-to-end tests to behavior that already works, so that an agent or a person can change the code later and know it still works. It generates tests and nothing else. It does not review the implementation, and it changes product code only where the harness needs it to reach an element, such as a test id. It lists any such change in its report.

```text
/bmad-qa-generate-e2e-tests
```

```text
/bmad-qa-generate-e2e-tests Create API and E2E tests for the password reset flow.
```

### What a Run Does

The skill works in five phases:

**Phase 1 — Scope.** It finds the feature to cover from your prompt or the conversation. If that names nothing, it offers the stories waiting for review in the ticket tree. Failing that, it uses what the current branch changed, and only then asks. For a ticket, it reads the epic and the story in full and trusts them. It turns the requirements, invariants, OKR measurement checks, and verification lines into scenarios. Each scenario is one sentence a product person would recognize, tagged with its traced ID. It marks the scenarios that existing tests already cover, presents the list, and **waits for your confirmation** before writing anything.

For story 1.2, the list might read:

```text
1. A user submits a known address and receives an update-password email. (E01-REQ-04)
2. A user submits an unknown address and sees the same confirmation; no email is sent. (E01-REQ-05)
3. A user opens a reset link after 31 minutes and is offered a new request. (E01-REQ-06)
4. A completed reset records a reset-completed event. (E01-REQ-07) — already covered by ResetTelemetryIT
```

**Phase 2 — Learn the harness.** It reads how the project already tests end to end. That covers the runner and its configuration, where tests live and how they are named, how the app starts for a test run, how tests authenticate, and the CI job that runs them. It then runs the existing suite once. A suite that fails on the current code is a finding for the report, not something the skill fixes. If no harness exists, setting one up is its own change: the skill proposes a runner and a layout and waits for your approval before adding a dependency.

**Phase 3 — Write the tests.** One test per scenario, named for the scenario. Each test:

- exercises the behavior the way a user or client does — through the UI with locators by role, label, or text, or through the public API, never through internals;
- asserts the visible outcome, not implementation details;
- waits on a condition, never on a duration;
- creates the data it needs and leaves nothing behind, so it passes alone and in any order;
- fails for one reason, so the failure names the broken behavior.

The skill stays with the framework's standard API and the project's existing helpers. It does not build a fixture layer, a page-object hierarchy, or a utility module for the tests it adds.

**Phase 4 — Run them twice.** For each failure, it decides which of three things is wrong. A wrong test (locator, setup, expectation) gets fixed. A wrong harness (app not started, data missing) gets fixed in the setup. If the application is wrong, the test found a bug: the skill keeps the test as written, marks it as an expected failure with the bug as the reason, and reports it. It never weakens an assertion to make a test pass and never changes product code to make it pass. A test that passes once and fails once is flaky; the skill finds the cause instead of adding retries.

**Phase 5 — Report.** In chat it lists each scenario with its traced ID and test file, each scenario left uncovered and why, the bugs found, any product code touched for the harness, and the command that runs the new tests. It writes no summary file: the tests and their commit are the record. It also never writes to a ticket file and never changes a ticket's status.

### The Semantic Locator Principle

The rule to find UI elements by role, label, or text deserves explanation. It is one of the most practically significant differences from the way developers often write end-to-end tests.

CSS selectors and test-only attributes produce tests that fail when the markup changes, even when the feature still works. A test that finds a button by `.submit-btn` breaks when someone renames the class. That maintenance burden is one of the main reasons end-to-end suites decay. Tests break for unrelated reasons, nobody trusts them, and eventually nobody runs them.

Semantic locators find elements the way a user does, so they survive refactoring as long as the behavior is unchanged:

```typescript
// E01-REQ-05: the same confirmation for an unknown address
test('unknown address shows the same confirmation', async ({ page }) => {
  await page.goto('/reset-password');
  await page.getByLabel('Email address').fill('nobody@example.com');
  await page.getByRole('button', { name: 'Send reset link' }).click();

  await expect(
    page.getByText('If an account exists for this address, we have sent a link.')
  ).toBeVisible();
});
```

```typescript
// Fragile: breaks when the class name changes
await page.click('.submit-btn');

// Stable: works as long as there is a button labeled "Send reset link"
await page.getByRole('button', { name: 'Send reset link' }).click();
```

There is a second benefit. A test that can only find elements by role and label fails when the form has no accessible label, so the suite checks basic accessibility for free.

### When to Use the QA Skill

- After a story is built, for the API and end-to-end tests its verification section calls for. You do not have to wait for the whole epic.
- For quick coverage of an existing feature that has no tests yet.
- On a brownfield project, to put a safety net under the code you are about to change (Chapter 9).
- Whenever the team is small and a full test strategy would cost more than it saves.

A common flow is to build with `bmad-build`, optionally walk through the change with `bmad-walkthrough`, then generate API or end-to-end coverage here. When the whole epic is finished, `bmad-retrospective` does a separate check: it evaluates the epic as a whole against its spec rather than only running tests.

---

## The Test Architect Module — TEA

**Agent:** Murat, Master Test Architect and Quality Advisor
**Install:** `npx skills add bmad-code-org/bmad-method-test-architecture-enterprise`, then `bmad setup tea`
**Invoke:** `/bmad-tea` for Murat and his menu, or any of the eight skills directly
**Documentation:** `bmad-code-org.github.io/bmad-method-test-architecture-enterprise`

TEA is the test engineering layer for BMad projects. The QA skill starts from code that already works. TEA starts earlier, with risk, and carries testing through to the release decision. Murat is precise, works from evidence, and is skeptical of untested assumptions. He makes sure that your coverage matches where failures would hurt most.

TEA is maintained as a separate module with its own version line. At the time of writing it is at version 4.10, and the 4.x line requires BMad v7 core (`bmad` 7.0.2 or later). It also works on its own, without the Method module: the TEA docs call that *TEA Solo*.

### Installing TEA

```bash
npx skills add bmad-code-org/bmad-method-test-architecture-enterprise
```

Then, in your coding tool's chat:

```text
bmad setup tea
```

Setup writes TEA's recommended defaults for test stack detection, integrations, and the output folder to `[modules.tea]` in `_bmad/config.toml` without asking questions. Ask the BMad Agent, or edit the file, to change them. TEA writes its own documents under `_bmad-output/test-artifacts/` by default, in fixed folders per skill: `test-design/`, `atdd/`, `automate/`, `test-review/`, `nfr/`, `trace/`, and so on. A file produced once per epic or release carries that scope in its name, such as `trace/traceability-matrix-epic-1.md`. If you change BMad's output folder, update TEA's `test_artifacts` setting to match; it does not follow automatically.

If you used TEA with BMad v6, two renames matter. TEA 3.0 renamed the direct commands from `bmad-testarch-*` to `bmad-tea-*`. TEA 4.0 moved customization keys, and `bmad migrate tea` moves existing settings. The old `atdd` and `ci` workflows no longer exist as separate skills: ATDD is now Automate's *red mode*, and CI setup is part of Framework.

### TEA's Eight Skills

| Skill | Command | Menu | Use it to |
|---|---|---|---|
| Framework | `/bmad-tea-framework` | `TF` (`CI` for CI scope) | Set up a test framework, a CI pipeline, or both |
| Test Design | `/bmad-tea-test-design` | `TD` | Plan risks, coverage, and NFR evidence |
| Automate | `/bmad-tea-automate` | `TA` (`AT` for red mode) | Write acceptance scaffolds before coding, or expand coverage of existing code |
| Test Review | `/bmad-tea-test-review` | `RV` | Audit test quality and score the findings |
| NFR | `/bmad-tea-nfr` | `NR` | Audit the evidence for non-functional requirements |
| Trace | `/bmad-tea-trace` | `TR` | Map requirements to tests and decide a release gate |
| Teach Me Testing | `/bmad-tea-teach-me-testing` | `TMT` | Learn testing in seven sessions |
| Evaluate | `/bmad-tea-evaluate` | `EV` | Build and score a behavioral evaluation of a skill, agent, or AI feature |

In Codex, replace the leading `/` with `$`. Each skill runs directly in a fresh session, or you load Murat with `/bmad-tea` and use the menu codes.

**Framework** sets up the test infrastructure for the detected stack: a `tests/` folder with fixtures and helpers, the runner configuration, sample tests, and a `tests/README.md`. With CI in scope, it also writes a pipeline (GitHub Actions by default) with parallel runs, burn-in loops, and quality gates, plus `docs/ci.md` and a `docs/ci-secrets-checklist.md` of the secrets the pipeline needs. Ask for framework, CI, or both. In an interactive session, if the scope is unclear, it asks once whether you want CI too.

**Test Design** has two modes. At *system level*, run once after the architecture is settled, it reviews the architecture for testability and records the thresholds and planned evidence for non-functional requirements. It writes two documents: one for architects and developers (`test-design-architecture.md`) and one for QA (`test-design-qa.md`). At *epic level*, run once per epic, it writes `test-design-epic-N.md`: the epic's risks scored by probability and impact, P0–P3 priorities, the coverage plan, and NFR planning when it applies.

**Automate** has two modes. *Red mode* writes acceptance test scaffolds before implementation, deliberately skipped so the builder can activate them, plus a checklist. *Expand mode*, the default, adds coverage to existing code. Both modes run the tests they generate and repair test problems — selectors, timing, data, network, setup — for up to three rounds. Real product defects stay as findings with their assertions intact. Compared with the QA skill, Automate brings what the QA skill deliberately leaves out: reusable fixtures, data factories, and broader test levels.

**Test Review** audits test quality on a 0–100 scale with a grade from A to F. Four workers look at determinism, isolation, maintainability, and performance, and each violation cites a fixed criterion that sets its severity. The recommendation follows mechanical rules: `Block` when any finding is critical, `Request Changes` for high findings or a score below 70, `Approve with Comments` for remaining medium or low findings, and `Approve` otherwise.

**NFR** audits the evidence for non-functional requirements — security, performance, reliability, maintainability, and any custom categories — against the thresholds set in the PRD, the architecture, or the test design. It rates each category as PASS, CONCERNS, or FAIL. The boundary is clear: Test Design plans the thresholds and evidence *before* implementation; NFR audits the evidence *after* it exists.

**Trace** works in two phases. Phase 1 maps every requirement to its tests and classifies the coverage as FULL, PARTIAL, or NONE. Phase 2 makes the gate decision — PASS, CONCERNS, or FAIL — with these rules:

- P0 coverage must be 100%.
- P1 coverage of 90% or more passes; 80–90% gives CONCERNS; below 80% fails.
- Overall coverage must be at least 80%.

Waivers that people file are validated and reported separately, so an accepted risk never disappears into a green result. Phase 2 also writes a machine-readable summary for CI.

**Teach Me Testing**, the TEA Academy, teaches testing in seven sessions with quizzes and saved progress, from a quick start through risk-based testing, fixtures, test design, ATDD, and traceability to advanced patterns. Examples adapt to your role. It suits teams whose developers are strong at implementation but less experienced at test strategy.

**Evaluate** builds and scores behavioral evaluations of a skill, an agent, a workflow, an MCP tool server, an HTTP API, or an AI feature. It names the gaps and produces a CI plan that Framework can turn into pipeline jobs. If your user management service ever gains an AI assistant for administrators, this is the skill that tests its behavior rather than its code paths.

Murat's menu also has a **GATE** shortcut for release preparation. It finds out which evidence exists and leads you through an optional final test review, an optional NFR audit, and the trace gate decision.

TEA also publishes an npm package with command-line tools for CI: `tea-test-review`, `tea-trace`, `tea-framework`, `tea-evaluate`, and `tea-teach`. With these, the review verdict and the coverage gate can run in a pipeline without a chat session.

---

## Risk-Based Testing

The usual question about coverage — what percentage of the code do tests reach? — is useful but incomplete. TEA frames coverage as *risk* coverage. Each risk gets two scores from 1 to 3: **probability** (how likely is it to fail?) and **impact** (how bad is it if it does?). Their product, from 1 to 9, sets the priority and the depth of testing:

| Priority | Risk score | Typical scope | Target coverage | Test levels |
|---|---|---|---|---|
| **P0** | 6–9 | Critical revenue, security, data integrity, or compliance consequence with no safe workaround | 100% | End-to-end and API |
| **P1** | 4–6 | Core user journeys, complex logic, integration points | 90% | API and selective end-to-end |
| **P2** | 2–4 | Secondary features, administration, reporting | 50% | API happy path |
| **P3** | 1–2 | Rarely used, nice to have, cosmetic | 20% (smoke test) | End-to-end smoke test |

For the sign-in and recovery epic, the epic-level test design might score the reset story like this:

| Risk | Probability | Impact | Score | Priority |
|---|---|---|---|---|
| The reset form reveals whether an account exists (E01-REQ-05) | 2 | 3 | 6 | P0 |
| An expired reset link is still accepted (E01-REQ-06) | 2 | 3 | 6 | P0 |
| A known address receives no email (E01-REQ-04) | 2 | 2 | 4 | P1 |
| The reset-completed event is not recorded (E01-REQ-07) | 2 | 1 | 2 | P2 |

The scoring concentrates testing where it matters. The two security scenarios get full coverage at both API and end-to-end level, and the trace gate will not pass without them. The telemetry event gets a happy-path API test. Without the scoring, the same effort tends to spread evenly, and the happy path ends up better tested than the failure modes that matter most.

---

## Acceptance Tests Before Coding — ATDD with `bmad-build`

Automate's red mode writes failing acceptance tests from a story before implementation starts. With `bmad-build`, there are two ways to use it.

**For one story**, set the build to the full route and stop at the plan checkpoint:

1. Run `bmad-build` on the story. At Checkpoint 1, choose **Approve and stop**.
2. Run `/bmad-tea-automate` in red mode for the story (`1.2`).
3. Add the test files from the ATDD checklist to the plan's code map, add a task to unskip each test and confirm it fails before coding, and add the test command to the plan's verification section.
4. Resume `bmad-build` to implement the story and make the tests pass.

**For every story**, customize the build's implementation handoff. In `_bmad/custom/bmad-build.toml`, or `_bmad/custom/bmad-build-auto.toml` for unattended builds, set `route = "full"` under `[workflow]`. Copy `implementation_handoff` from the installed skill's `customize.toml` into the same table, and put the red-mode instructions in front of it:

```toml
[workflow]
route = "full"

implementation_handoff = """
If {plan_file} names a ticket, do this before dispatch:

1. Pass the ticket to bmad-tea-automate in red mode on create and resume.
   Reuse scaffolds and regenerate any removed in review. If red mode halts
   in bmad-build-auto, halt with status blocked and use its message as
   the blocking condition.
2. Add test files to Code Map and their command to Verification.
3. Add a task to unskip each test, confirm it fails for the missing
   behavior, then make it pass.

Leave the frozen intent unchanged.

... the default handoff copied from the installed customize.toml ...
"""
```

`bmad-customize` can write this for you if you ask in plain English. Two details are worth knowing. Red mode halts by default when a criterion cannot be tested. Set `unusable_criteria = "skip-and-report"` under `[workflow.red]` in `_bmad/custom/bmad-tea-automate.toml` to generate tests for the rest and record each skipped criterion with the reason. And every scaffold must be activated before verification, because skipped tests count as missing.

---

## TEA Across the Four Activities

TEA's own documentation still describes its lifecycle in the phases of BMad version 6. Mapped to the four activities of version 7, the skills fit like this:

| Activity | TEA skill | Purpose |
|---|---|---|
| **Plan** (brownfield) | `trace`, Phase 1 | Record a baseline of existing coverage before planning |
| **Plan**, after the architecture spine | `test-design`, system level | Testability review; NFR thresholds and planned evidence |
| **Plan**, before the first story | `framework`, with CI | Test infrastructure and pipeline, shaped by the evidence the test design needs |
| **Build and verify**, at epic inception | `test-design`, epic level | Risk scores, P0–P3 priorities, coverage plan for this epic |
| **Build and verify**, per story | `automate`, red mode (optional) | Failing acceptance tests before `bmad-build` implements the story |
| **Build and verify**, per story | `automate`, expand mode | Deeper coverage after the story is built |
| **Build and verify**, per story | `test-review` (optional), then `trace` | Test quality audit; refreshed coverage matrix |
| **Before release** | `nfr`, `test-review`, `trace` Phase 2 (`GATE`) | Evidence audit and the PASS, CONCERNS, or FAIL decision |
| **Any time** | `teach-me-testing`, `evaluate` | Learning; behavioral evaluations of skills, agents, and AI features |

Run system-level test design *before* Framework, so the evidence the tests must produce can shape the infrastructure.

### Five Ways to Adopt TEA

The TEA docs describe five engagement models:

1. **No TEA** — keep your existing testing approach when it already works.
2. **TEA Solo** — TEA skills without BMad Method planning, for teams on another process: test design, Automate, optional test review, trace.
3. **TEA Lite** — Framework, an optional test design, and Automate to add tests to existing features. You give up the red phase, planning depth, and the gate. A 30-minute tutorial covers it.
4. **TEA Integrated, greenfield** — the full table above.
5. **TEA Integrated, brownfield** — the same, plus a coverage baseline before planning and a test design focused on regression hotspots.

---

## Choosing Your Testing Path

The choice does not have to be made at the start of the project, and it is not either-or.

**Stay with the build's tests and the QA skill when:**

- the project is small or medium in scope;
- the domain is well understood and the main risk is implementation correctness;
- the team moves fast and a test strategy would cost more than it saves.

**Add TEA when:**

- the project enters a regulated domain (GDPR, HIPAA, PCI-DSS, ISO 27001);
- stakeholders require traceability from requirements to tests, or formal test documentation;
- non-functional requirements such as latency, throughput, and security are first-class requirements in the PRD;
- the suite is growing in a way that is getting hard to reason about;
- releases need a formal quality gate.

**Use both when:** the QA skill gives fast, story-level coverage during building, while TEA owns the risk plan, the deeper suites, traceability, and the gate at epic and release level.

---

## Test Conventions in `AGENTS.md`

The first edition put a long *Testing Conventions* section into `project-context.md`. In version 7, the QA skill learns the harness by reading the project. It reads the runner configuration, the existing tests, how the app starts, and the CI job. So most of that section is no longer needed. What still belongs in the `AGENTS.md` block (Chapter 9) is what an agent would otherwise get wrong:

```markdown
## Commands
- Run backend tests with `./mvnw verify -Pit`; `./mvnw test` skips the Keycloak integration tests.
- Integration tests start Keycloak through Quarkus Dev Services; Docker must be running.
- Run end-to-end tests with `npm run e2e` in `web/`; it starts the backend with the `e2e` profile.

## Conventions
- API tests use `@QuarkusIntegrationTest` with RestAssured, not `@QuarkusTest`; they must run against the packaged app.
- End-to-end tests sign in through `loginAs(role)` in `web/e2e/support/auth.ts`; never script the Keycloak login page.
```

Notice what is missing: "use JUnit 5", "use Playwright", a naming scheme the existing tests already follow. An agent sees all of that by looking. The lines that remain are caveats and choices that differ from the defaults.

---

## Coverage as a Risk Signal

Coverage numbers are a signal, not a goal. Code that handles a common user action deserves tests. Code that handles a rare administrative action may deserve more, if its failure would be severe: think of the role change audited under `INV-2`. A utility helper with no direct user impact may need less than its frequency of use suggests.

BMad's tools give you three better signals than a percentage:

- **Verification gaps** in code review show changed behavior that no test protects.
- **Trace coverage by priority** shows whether the P0 and P1 scenarios have tests, which is what a release depends on.
- **Test review scores** show whether the tests you have are trustworthy: deterministic, isolated, and fast enough that people keep running them.

A suite with 70% line coverage that covers every P0 scenario with reliable tests is in better shape than one with 90% line coverage and a flaky login test. Put testing effort where failure would hurt, and let the risk scores, not the coverage report, decide what "enough" means.
