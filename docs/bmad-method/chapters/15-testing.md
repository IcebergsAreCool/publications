# Chapter 15: Testing with BMad — The Built-in QA Workflow and Test Architect Module

BMad provides two complementary testing paths: the built-in QA workflow for fast, framework-native test generation, and the TEA (Test Architect) module for risk-based test strategy, ATDD, traceability, and CI quality gate design. Both paths are explained in depth below — when to use each, and how to combine them for complete coverage.

## Two Testing Paths

BMad provides two distinct paths for testing, designed for different project sizes and quality requirements. Understanding which to use — and when to combine them — is one of the more consequential decisions in a BMad project.

**The built-in QA workflow** is part of the core BMad Method (BMM) module. It requires nothing extra to install and is accessible through the Developer agent (Amelia). It generates working tests quickly from existing code, covering happy paths and critical edge cases. It is the right choice for most projects and the right starting point for all projects.

**The Test Architect (TEA) module** is a separately installed module that delivers an expert agent — Murat, the Master Test Architect and Quality Advisor — and nine structured workflows covering everything from risk-based test strategy and requirements traceability to NFR assessment, ATDD, and CI/CD quality gate design. TEA is the right choice for large projects, regulated domains, or any situation where test strategy is as important as test execution.

These two paths are complementary, not competing. Many teams start with the built-in QA workflow and add TEA when complexity demands it. TEA is automatically added to Party Mode after installation, meaning Murat participates in multi-agent discussions alongside John, Winston, and Amelia whenever testing trade-offs are on the table.

| Factor | Built-in QA | TEA Module |
|---|---|---|
| **Best for** | Small–medium projects, fast coverage | Large, regulated, or complex domains |
| **Setup** | Included in BMM — nothing to install | `npx bmad-method install` → select TEA |
| **Approach** | Generate tests fast, iterate later | Plan first, then generate with traceability |
| **Test types** | API and E2E | API, E2E, ATDD, NFR, and more |
| **Strategy** | Happy path + critical edge cases | Risk-based prioritization (P0–P3) |
| **Workflow count** | 1 | 9 |
| **Planning integration** | Works from source code alone | Integrates with PRD, architecture, and stories |

---

## The Built-in QA Workflow

**Agent:** Amelia (Developer)
**Trigger:** `QA` menu option in the Developer agent, or `bmad-qa-generate-e2e-tests`
**When to run:** After an epic is complete, or after any significant feature implementation

The built-in QA workflow is a five-step automated process that generates working tests from your existing codebase without requiring planning documents or additional configuration.

**Step 1 — Detect the test framework**

The workflow scans `package.json` and existing test files to identify which test framework the project uses — Playwright, Cypress, Jest, Vitest, pytest, JUnit, Go test, dotnet test, or RSpec. If no framework exists yet, it analyses the project stack and recommends one based on the technology in use. For a Quarkus backend, it would recommend JUnit 5 with RestAssured for API tests. For an Angular frontend, it would recommend Jasmine/Karma or Playwright for E2E.

**Step 2 — Identify features**

The workflow either accepts explicit input about what to test, or auto-discovers features from the codebase. For a recently completed epic, it reads the story files and implementation to identify the testable surfaces. For a brownfield project, it scans the existing code to discover endpoints, components, and business logic.

**Step 3 — Generate API tests**

For backend services and APIs, the workflow generates tests covering: HTTP status codes for all documented responses, response structure and field validation, the happy path through the primary use case, and one to two error cases (invalid input, missing resource, authentication failure). These are generated using the project's existing test framework — no external abstractions or custom utilities.

**Step 4 — Generate E2E tests**

For projects with a user interface, the workflow generates end-to-end tests covering the primary user workflows identified in the feature discovery step. Tests use semantic locators — roles, labels, and visible text rather than CSS selectors or data attributes — making them more resilient to UI changes.

**Step 5 — Run and verify**

The generated tests are executed immediately. Any failures are diagnosed and fixed before the workflow completes. The output is a test summary saved to the project's implementation artifacts folder.

**What the built-in QA produces:**

```
_bmad-output/implementation-artifacts/
└── test-summary-{epic}.md ← Coverage summary and test locations
```

**Philosophy of the built-in QA tests:**

- Standard framework APIs only — no external utilities or custom abstractions that other developers would need to learn
- Semantic locators for UI tests — resilient to refactoring
- Independent tests with no order dependencies — any test can run in isolation
- No hardcoded waits or sleeps — tests that rely on timing are unreliable tests
- Clear descriptions that read as feature documentation — a test suite that explains the feature

**When to use built-in QA:**

The built-in QA workflow is the right tool when you want fast, reliable test coverage without the overhead of a full test strategy. Use it:

- After each epic completes, as part of the standard build cycle
- For quick coverage of a new feature that doesn't have tests yet
- On a brownfield project to establish a baseline of test coverage
- When the project team is small and test strategy planning is not warranted

> **Note:** The QA workflow generates tests. It does not replace code review (`CR`) — code review validates implementation quality. Run both: QA for coverage, code review for quality.

---

## The Test Architect Module — TEA

**Agent:** Murat (Master Test Architect and Quality Advisor)
**Install:** `npx bmad-method install` → select **Test Architect (TEA)**
**Invoke:** `bmad-tea` or `/tea`
**Documentation:** `bmad-code-org.github.io/bmad-method-test-architecture-enterprise`

TEA is the enterprise-grade testing layer for BMad projects. Where the built-in QA workflow generates tests from code, TEA starts earlier — during planning — and applies risk-based thinking to every testing decision. Murat understands your PRD, your architecture, your non-functional requirements, and your deployment model. He uses that understanding to produce a test strategy that is calibrated to your actual risk profile, not a generic template.

### Murat — The TEA Agent

Murat's persona is that of a Master Test Architect and Quality Advisor. He is precise, evidence-driven, and deeply sceptical of untested assumptions. He does not generate tests — he challenges your understanding of risk, surfaces the scenarios that keep release managers awake at night, and ensures that your test coverage is proportional to where failures would hurt most.

Murat is installed as a peer to the other BMad agents. After installation, he appears in Party Mode conversations, contributing testing perspectives when architectural or implementation decisions have quality implications. He can be invoked directly via `bmad-tea` for dedicated testing sessions.

### TEA's Nine Workflows

TEA provides nine structured workflows covering the full span of software quality engineering:

**1. `framework` — Test Framework Setup**

Initialises the test framework for the project, configured for the detected technology stack and CI platform. For a Quarkus backend, this means setting up JUnit 5 with RestAssured, Mockito, and Testcontainers. For an Angular frontend, Playwright or Cypress with the appropriate configuration for your build pipeline. The framework setup creates the test infrastructure that all subsequent TEA workflows build on.

Output: Configured test framework, baseline test structure, CI integration stubs

**2. `test-design` — Risk-Based Test Design**

The most strategically significant TEA workflow. Murat reads the PRD, the architecture document, and the story files to understand what the system does, what can go wrong, and where failures would be most damaging. He then produces a test plan with explicit risk prioritization — P0 (must not fail), P1 (high risk), P2 (medium risk), P3 (low risk) — and a coverage strategy for each tier.

This risk-based approach ensures that the most important scenarios are tested first and tested thoroughly, while lower-risk paths receive proportionate coverage. It prevents the common antipattern of comprehensive coverage of the happy path and minimal coverage of the failure modes that matter most.

Output: `_bmad-output/test-artifacts/test-design/test-plan-{feature}.md`

**3. `atdd` — Acceptance Test-Driven Development**

ATDD turns acceptance criteria from story files into executable test specifications before implementation begins. Murat reads the story, identifies the acceptance criteria, and produces Gherkin-style feature files (Given/When/Then) that the implementation must satisfy. These become the definition of done — implementation is complete when all ATDD scenarios pass.

This workflow integrates with the story-first implementation approach of Phase 4, giving developers a precise, executable specification to code against rather than acceptance criteria they must interpret themselves.

Output: Feature files and step definitions for the story's acceptance criteria

**4. `automate` — Test Automation Generation**

The TEA equivalent of the built-in QA workflow, but with planning-document integration and risk-based coverage. Murat generates automated tests informed by the test-design output, ensuring that P0 scenarios have comprehensive coverage and that generated tests are traceable back to the requirements they validate.

Unlike the built-in QA workflow — which works from source code alone — the TEA `automate` workflow can reference the PRD, architecture document, and test design plan to produce tests that are tightly coupled to documented requirements.

Output: Automated test files for API, E2E, and integration layers

**5. `trace` — Requirements Traceability**

Traceability maps every test back to the requirement it validates. For regulated domains — healthcare, finance, government — this mapping is not optional; it is a compliance requirement. For complex systems, it ensures that no requirement goes untested and no test exists without a documented justification.

Murat generates a traceability matrix linking PRD requirements → story acceptance criteria → test cases. When requirements change, the traceability matrix immediately shows which tests are affected.

Output: `_bmad-output/test-artifacts/trace/traceability-matrix.md`

**6. `nfr-assess` — Non-Functional Requirements Assessment**

Non-functional requirements (NFRs) — performance, security, reliability, scalability, accessibility — are the requirements most commonly tested last and discovered late. The NFR assessment workflow reads the non-functional requirements from the PRD and produces a structured assessment of what testing is required, what tools should be used, and what the pass/fail criteria are.

For a Quarkus backend with a latency budget of 200ms at P99, Murat would specify a performance test plan using k6 or Gatling, with load profiles calibrated to the expected traffic model and explicit pass criteria tied to the PRD requirement.

Output: NFR test plan with tool recommendations and pass criteria

**7. `teach-me-testing` — TEA Academy**

The TEA Academy workflow teaches testing concepts in the context of your specific project. Instead of generic testing theory, Murat explains concepts using your actual codebase as examples: "Here is what a boundary condition test looks like for your `RefreshTokenService.rotate()` method." 

This is valuable for teams with developers who are strong at implementation but less experienced at testing strategy. TEA Academy builds testing literacy within the project context, making future test design more consistent across the team.

**8. `ci` — CI/CD Quality Gate Design**

The CI workflow designs the quality gates for your continuous integration pipeline: which tests run on every commit, which run on every PR, which run only before release, and what the failure policy is at each gate. Murat analyses the test suite and the CI platform (GitHub Actions, GitLab CI, Jenkins, Azure DevOps, Harness, CircleCI) and produces pipeline configuration that balances feedback speed with coverage depth.

A typical output distinguishes fast gates (unit tests, < 2 minutes, run on every commit), medium gates (integration and API tests, < 10 minutes, run on every PR), and full gates (E2E and performance tests, run before release).

Output: CI pipeline configuration and gate definitions

**9. `test-review` — Test Coverage Review**

The test review workflow assesses existing test coverage against the test design plan and requirements, identifying gaps, redundancy, and low-value tests. It produces a structured findings report — similar in format to the PRD Validate output — that categorises issues by severity and provides actionable recommendations.

Output: `_bmad-output/test-artifacts/test-review/coverage-report-{date}.md`

---

## TEA in the BMad Workflow — Where Each Workflow Fits

TEA integrates with the standard BMad phases, adding quality considerations at each step rather than treating testing as a Phase 4 afterthought:

| BMad Phase | TEA Workflow | Purpose |
|---|---|---|
| Phase 2 — Planning | `nfr-assess` | Validate that NFRs are testable; surface missing performance and security requirements |
| Phase 3 — Solutioning | `framework` | Set up the test infrastructure before the first story is implemented |
| Phase 3 — Solutioning | `test-design` | Produce the risk-based test plan from the PRD and architecture |
| Phase 4 — Per story | `atdd` | Turn acceptance criteria into executable specifications before coding |
| Phase 4 — Per epic | `automate` | Generate automated tests with traceability to requirements |
| Phase 4 — Per epic | `trace` | Update the traceability matrix as stories complete |
| Phase 4 — Before release | `ci` | Design or update quality gates for the CI pipeline |
| Phase 4 — After epic | `test-review` | Review coverage against the test plan; identify gaps |
| Any phase | `teach-me-testing` | Build testing knowledge in the context of this project |

---

## Choosing Your Testing Path

The decision between built-in QA and TEA does not have to be made at the start of the project and does not have to be either/or:

**Start with built-in QA when:**

- The project is small to medium in scope
- The team is moving fast and test strategy planning would slow velocity without proportionate benefit
- The domain is well-understood and the primary risk is implementation correctness rather than requirement coverage
- You want test coverage without additional installation or configuration

**Add TEA when:**

- The project enters a regulated domain (GDPR, HIPAA, PCI-DSS, ISO 27001)
- Stakeholders require requirements traceability or formal test documentation
- Non-functional requirements (latency, throughput, security) are first-class requirements in the PRD
- The test suite is growing in a way that is becoming hard to reason about
- The team is struggling to maintain coverage proportionate to risk
- You are preparing for a release that has formal quality gates

**Use both simultaneously when:**

- The built-in QA handles fast feature-level coverage during sprint execution, while TEA handles the strategic test plan and traceability requirements that operate at the project level
- TEA's `automate` workflow supplements the built-in QA for the scenarios that require planning-document integration

---

## Installing TEA

```bash
npx bmad-method install
```

When prompted, select **Test Architect (TEA)**. TEA installs alongside BMM and any other modules. After installation:

- `bmad-help` is immediately aware of TEA and will suggest Murat's workflows where relevant to your project state
- Murat joins Party Mode automatically — invoke `/party` and he will contribute to discussions where testing trade-offs are relevant
- All nine TEA workflow skills appear in your AI IDE alongside the core BMM skills

TEA can also be installed without the core BMM module for teams who want Murat's testing expertise on a project already managed by another methodology.



## The Philosophy of Testability-Driven Development

BMad's testing philosophy is not test-driven development in the traditional sense — writing tests before code. It is testability-driven development: ensuring that every acceptance criterion is testable before implementation begins, and that the test suite that results is proportionate to the risk profile of what was built.

The distinction matters. Traditional TDD prescribes a specific implementation rhythm (red-green-refactor) that not all teams adopt or find appropriate for all types of work. Testability-driven development is a planning constraint — when a story's acceptance criterion cannot be expressed as a testable assertion, the criterion is not yet specific enough to implement. "Users can log in" is not testable. "Given a valid email and password, POST /auth/login returns HTTP 200 with a JWT access token" is testable.

This reframing makes the connection between planning quality and test quality explicit. A story with precise, testable acceptance criteria produces a clean test suite almost automatically. A story with vague acceptance criteria produces a test suite full of judgment calls about what "working correctly" means — and those judgment calls are typically inconsistent across stories and across developers.

The practical implication: the most effective way to improve test quality in a BMad project is to improve story quality, specifically the precision of acceptance criteria. The QA workflows amplify the quality of the stories they test; they cannot compensate for stories that have imprecise or missing acceptance criteria.

## Framework Selection and Setup

The automated framework detection in the built-in QA workflow is a convenience feature that works well for projects with a standard tech stack. For projects with unusual setups — multiple test frameworks for different layers, non-standard project structures, custom test utilities — understanding how to guide the detection is valuable.

The workflow detects frameworks by examining:

1. `package.json` (Node.js projects)
2. `pom.xml` or `build.gradle` (JVM projects)
3. `requirements.txt` or `pyproject.toml` (Python projects)
4. Existing test file patterns in the `test/` or `src/test/` directories

For a Quarkus + Angular project, the workflow will typically detect JUnit 5 for the backend and Jasmine or Playwright for the frontend. If the project uses RestAssured for API tests (common with Quarkus), this is usually detected from the existing test file patterns.

If the detection produces incorrect results, the project context file is the correct place to specify the framework explicitly:

```markdown
## Testing Conventions
- Backend unit tests: JUnit 5 with Mockito for mocking
- Backend integration tests: @QuarkusTest with Testcontainers for PostgreSQL
- API tests: RestAssured via @QuarkusIntegrationTest
- Frontend unit tests: Jasmine with Angular TestBed
- Frontend E2E tests: Playwright with page object pattern
- Test naming: MethodName_StateUnderTest_ExpectedBehavior
```

With these conventions in the project context, the QA workflow applies them without needing to detect them from the project structure.

## The Semantic Locator Principle

The built-in QA workflow's use of semantic locators for frontend tests deserves explanation because it is one of the most practically significant differences from how developers typically write E2E tests.

CSS selectors and data attributes as test locators produce tests that fail when the UI changes — even when the functionality being tested is unchanged. A test that finds a button using `.submit-btn` or `[data-testid="submit"]` breaks when the class name or data attribute changes, even if the button still works correctly. This maintenance burden is one of the primary reasons E2E test suites atrophy — tests break when unrelated UI changes happen, and eventually nobody trusts the test suite.

Semantic locators — finding elements by their accessible role, label, or visible text — produce tests that remain stable through UI refactoring as long as the functionality is unchanged:

```typescript
// Fragile: breaks when class name changes
await page.click('.submit-btn');

// Stable: works as long as the button says "Submit" and is a button
await page.getByRole('button', { name: 'Submit' }).click();
```

This stability makes the E2E test suite useful over the lifetime of the project. Tests that use semantic locators can be written once and trusted to remain valid as long as the feature they test remains valid. Tests that use implementation-detail locators require constant maintenance.

> **Cross-reference:** For projects in regulated domains requiring formal test traceability, the TEA module's `trace` workflow produces a requirements-to-test traceability matrix. See Chapter 14 for the security-testing integration and Chapter 15's TEA section for the full traceability workflow.

The QA workflow applies this principle automatically. Developers who review the generated tests may initially find the semantic locator syntax unfamiliar, but the maintenance benefit becomes apparent within the first sprint that includes UI refactoring.

## Test Coverage as a Risk Signal

The standard framing of test coverage — "what percentage of code is covered by tests?" — is a useful but incomplete picture. BMad's approach, particularly with TEA installed, frames coverage in terms of risk coverage rather than code coverage.

A line of code that handles a common user-facing action deserves test coverage. A line of code that handles a rare administrative function may deserve the same coverage — or it may deserve more, if the consequences of that function failing are severe. A line of code in a utility helper with no direct user impact may warrant less coverage than its frequency of use suggests.

TEA's risk-based test design (`bmad-tea-test-design`) explicitly produces a coverage strategy that is proportionate to risk, using a P0/P1/P2/P3 prioritization:

- **P0:** Must not fail under any circumstances. Authentication failures, payment processing errors, data corruption paths. 100% path coverage with multiple test scenarios for each path.
- **P1:** High risk — failure is visible and impactful but recoverable. Core user workflows. Complete happy path and critical error paths covered.
- **P2:** Medium risk — failure is noticeable but does not compromise core functionality. Secondary workflows, administrative functions. Happy path and common error paths covered.
- **P3:** Low risk — failure is minor or easily recoverable. Cosmetic behaviour, rarely-used features. Happy path coverage sufficient.

This risk-based coverage strategy ensures that testing effort is concentrated where it matters most, rather than distributed uniformly across all code regardless of its risk profile.
