# Chapter 14: Security with BMad — Workflows, Reviews, and the Security-First Mindset

Security is not a phase — it is a quality dimension that touches every phase. Six security-relevant BMad workflows map across the development lifecycle. This chapter explains how to use them together for defence in depth, and how a security incident's lessons can be permanently encoded into the development process.

## Security as a First-Class Concern

Security is not a feature to be added at the end of a sprint. It is a quality dimension — like performance and reliability — that must be considered at every phase of the development lifecycle. A system that works correctly but is trivially exploitable has not been built well.

BMad addresses security at multiple levels and at multiple phases. Some workflows exist specifically to catch security problems in code. Others assess security requirements during planning. Others stress-test architecture and configuration decisions before they are implemented. Together they form a layered security practice that is proportionate to the project's risk profile.

This chapter maps all the security-relevant workflows across BMad modules, explains when to use each, and provides a recommended approach for a focused security pass on an existing codebase or a new feature.

---

## Security Across the BMad Phases

Before describing individual workflows, it helps to understand where security concerns surface in the BMad lifecycle:

| Phase | Security concern | BMad response |
|---|---|---|
| **Phase 2 — Planning** | Missing security requirements in the PRD | PRD Validate checks for NFRs including security constraints |
| **Phase 3 — Solutioning** | Insecure architecture decisions | Architecture review; NFR assessment (TEA) |
| **Phase 4 — Implementation** | Vulnerable code, missing validation, OWASP issues | Code review, edge case hunter, adversarial review |
| **Phase 4 — Testing** | Untested security boundaries | QA automation with security scenarios; TEA test automation |
| **Any phase** | Unreviewed configuration or deployment files | Adversarial general review |

BMad does not offer a single dedicated "security agent." Instead, security capability is distributed across six workflows in three modules — BMM core, BMM QA, and TEA — each approaching the problem from a different angle. Used together, they provide defence-in-depth for the quality of your codebase.

---

## The Six Security-Relevant Workflows

### 1. Code Review — `bmad-code-review`

**Module:** BMM | **Agent:** Amelia (Developer)

The standard code review skill in BMad is not a superficial style check. It runs a structured multi-layer adversarial review that explicitly targets security vulnerabilities alongside correctness and architecture compliance. The review applies three distinct lenses:

- **Blind Hunter** — reviews the code without access to the story or requirements, finding what the implementation does that was never asked for and finding what it should do that it doesn't
- **Edge Case Hunter** — walks every branching path and boundary condition, targeting the gaps that real attackers exploit: off-by-one errors, null pointer paths, and input handling failures
- **Acceptance Auditor** — validates each acceptance criterion against the implementation, which catches authorization bypasses disguised as missing feature implementations

Security findings are categorised by severity. The review specifically flags:

- Injection vulnerabilities (SQL, LDAP, command injection)
- Missing input validation and sanitization
- Improper authentication and session handling
- Insecure direct object references
- Missing or incorrect authorization checks
- OWASP Top 10 issues present in the changed code

**When to run:** After every story implementation as part of the standard build cycle. For security-sensitive stories (authentication, payment, data access), run before marking the story done — not as an afterthought.

**Example — catching an authorization bypass:**

```
bmad-code-review

Blind Hunter finding: The GET /users/{id}/profile endpoint returns 
profile data for any authenticated user, regardless of whether {id} 
matches the authenticated user's identity. An authenticated user can 
retrieve any other user's profile by enumerating IDs.

Severity: HIGH — Insecure Direct Object Reference (OWASP A01:2021)
File: UserProfileResource.java, line 47
Fix: Add authorization check: authenticated user must own the 
 requested profile, or have an explicit admin role.
```

---

### 2. Edge Case Hunter — `bmad-review-edge-case-hunter`

**Module:** Core (available at any time, no agent required)

The Edge Case Hunter is a method-driven rather than attitude-driven review. Where the Code Review's adversarial stance looks at the code with hostility, the Edge Case Hunter applies systematic exhaustion — walking every branching path and every boundary condition to catalogue what happens at the edges.

This orthogonal approach catches a different class of security vulnerability than the code review: the subtle logic errors that don't look like security bugs but become exploitable under the right conditions.

**Security-relevant edge cases it finds:**

- **Off-by-one errors in access control logic:** A pagination boundary that exposes the first record of the next page to the wrong user
- **Null and empty input handling:** What happens when an authorisation header is present but empty? When a JWT claim is null vs missing?
- **Integer overflow in permission bitmasks:** Flag-based permission systems where arithmetic overflow grants unintended access
- **Concurrent access paths:** Race conditions in session creation or token invalidation
- **Type coercion in security comparisons:** Language-specific quirks where `"0" == false` or similar produce unexpected authorization results

**When to run:** On critical service methods — authentication handlers, authorization logic, data access layers, input parsing. Run it independently from the code review, in a fresh chat session, to get a perspective that isn't anchored in the reviewer's prior reading of the code.

**Example invocation for a Quarkus auth service:**

```
bmad-review-edge-case-hunter

> Target: RefreshTokenService.rotate() method
> Focus on: token validation logic, expiry checking, and rotation 
 atomicity under concurrent requests
```

---

### 3. Adversarial Review (General) — `bmad-review-adversarial-general`

**Module:** Core (available at any time, no agent required)

The Adversarial General review is the broadest security tool in BMad's core. It applies a cynical, critical mindset to *any artefact* — not just code. Configuration files, architecture documents, API designs, deployment manifests, and infrastructure-as-code are all valid inputs.

This is the workflow to reach for when you want to stress-test something that is not a code implementation:

- **API security design:** Does the API surface expose more than necessary? Are there endpoints that don't require authentication that should? Is the error response format leaking stack traces or internal paths?
- **`architecture.md` security review:** Do the decisions recorded in the architecture document create security obligations that are not fulfilled anywhere in the implementation? Does the authentication design have gaps between what was intended and what was specified?
- **Deployment and configuration files:** Kubernetes manifests with overly permissive RBAC, Docker configurations with exposed ports, environment variable files with hardcoded secrets, Flyway migration scripts that grant excessive database privileges
- **OpenAPI specifications:** Endpoint definitions that are missing security schemes, response definitions that include sensitive fields unnecessarily

**When to run:** After architecture is complete and before implementation begins, to catch security design flaws at the cheapest moment. Again after each sprint to check configuration changes introduced during implementation.

**Example — reviewing a Quarkus application.yaml:**

```
bmad-review-adversarial-general

> Artifact: src/main/resources/application.yaml
> Context: Quarkus REST API with Keycloak OIDC, PostgreSQL, Vault 
 for secrets management. Review for security misconfigurations.

Findings:
1. [HIGH] quarkus.datasource.password is set directly in 
 application.yaml. Should reference Vault: ${vault.kv.secret.db-pass}
2. [MEDIUM] quarkus.http.cors.origins=* is overly permissive for 
 a production API. Restrict to known frontend origins.
3. [LOW] quarkus.log.level=DEBUG in the production profile will 
 log sensitive request data. Set to INFO or WARN for production.
```

---

### 4. NFR Assessment — `bmad-tea-nfr-assess`

**Module:** TEA | **Agent:** Murat (Master Test Architect)

The NFR Assessment workflow — covered in depth in Chapter 14 (Testing) — produces a structured analysis of non-functional requirements including security, performance, and reliability. From a security perspective, it is the workflow that answers the strategic question: *what security requirements does this system have, and are they adequately specified and testable?*

Murat reads the PRD and architecture document and produces a security NFR assessment covering:

- **Authentication and authorization:** Are the mechanisms specified? Are all endpoints and data access paths covered? Are privilege escalation paths identified and mitigated?
- **Data protection:** Is sensitive data identified? Is encryption at rest and in transit specified? Are data retention and deletion requirements documented?
- **Attack surface analysis:** What is the external surface of the system? What entry points exist? Are each of them explicitly secured?
- **Compliance obligations:** Does the PRD's context imply regulatory obligations (GDPR data residency, PCI-DSS cardholder data, HIPAA PHI) that are not yet reflected in the architecture?
- **Security testing requirements:** For each security NFR, what automated tests are required to validate it? What monitoring is required to detect violations in production?

**When to run:** During Phase 3 Solutioning, after the architecture document is complete but before epics and stories are created. Security NFR gaps found here become stories. The same gaps found during implementation become technical debt.

---

### 5. TEA Test Automation with Security Scenarios — `bmad-tea-automate`

**Module:** TEA | **Agent:** Murat (Master Test Architect)

When Murat generates automated tests from the test design plan, he applies a security lens to the test scenarios. This means the generated test suite explicitly covers the security boundaries of the system — not just the happy path.

Security-focused test scenarios Murat generates:

- **Authorization boundary tests:** What happens when an authenticated user without the required role attempts a privileged operation? The correct response is HTTP 403, not HTTP 500 or HTTP 200.
- **Input sanitization tests:** What happens when a malicious payload is submitted? SQL injection strings, XSS payloads, path traversal sequences, oversized inputs. The correct response is a clean HTTP 400 with an RFC 7807 error body — not a database error or a stack trace.
- **Authentication edge cases:** Expired tokens, revoked tokens, tokens with tampered claims, requests with no Authorization header, requests with a malformed Authorization header.
- **Rate limiting and brute-force protection:** For authentication endpoints, are repeated failed attempts handled gracefully and logged appropriately?

**When to run:** As part of the TEA test automation pass after each epic, alongside functional coverage. Security test scenarios should be part of the standard test suite — not a separate pass that happens before release.

---

### 6. QA Test Automation — `bmad-qa-generate-e2e-tests`

**Module:** BMM | **Agent:** Amelia (Developer) via `QA` trigger

The built-in QA workflow generates API and E2E tests that can include security-focused scenarios when the feature being tested has a security dimension. For authentication features, data access endpoints, and admin functionality, Amelia generates tests that exercise the 401 and 403 response paths alongside the 200 happy path.

This is the lighter-weight alternative to Murat's full security test suite — appropriate for features where security is a consideration but not the primary concern, and when the overhead of a full TEA test design pass is not warranted.

**Security scenarios the QA workflow generates by default for secured endpoints:**

```java
@Test
void getProfile_withNoAuthorizationHeader_returns401() {
 given()
.when().get("/users/{id}/profile", testUser.id)
.then().statusCode(401);
}

@Test
void getProfile_withOtherUsersId_returns403() {
 given()
.auth().oauth2(otherUserToken)
.when().get("/users/{id}/profile", testUser.id)
.then().statusCode(403);
}

@Test
void getProfile_withSqlInjectionInId_returns400() {
 given()
.auth().oauth2(validToken)
.when().get("/users/{id}/profile", "1' OR '1'='1")
.then().statusCode(400);
}
```

---

## The Recommended Security Pass

For a focused security review of an existing codebase or a completed feature set, the following sequence applies the six workflows in the order that produces the highest value per session:

**Step 1 — Adversarial General on API code and configuration**

Start broad. Run `bmad-review-adversarial-general` against your API entry points and configuration files. This surfaces architectural and configuration-level issues — the class of problem that no amount of method-level code review will find.

```
bmad-review-adversarial-general
> Artifacts: src/main/resources/application.yaml, 
 kubernetes/deployment.yaml,
 src/main/java/com/example/api/
> Context: [brief description of the system and its security requirements]
```

**Step 2 — Edge Case Hunter on critical service methods**

Narrow the focus to the security-critical logic paths. Run `bmad-review-edge-case-hunter` on authentication handlers, authorization logic, and data access methods. Each method gets its own fresh session for clean context.

```
bmad-review-edge-case-hunter
> Target: AuthResource.java, RefreshTokenService.java, UserService.java
> Focus: authorization checks, token validation, input boundary conditions
```

**Step 3 — NFR Assessment for structured security analysis**

If TEA is installed, run `bmad-tea-nfr-assess` to get a structured security assessment against the PRD and architecture. This step produces the gap analysis — what security requirements are specified vs. what is implemented and tested.

**Step 4 — Code Review on recent changes**

Run `bmad-code-review` on all recent diffs or the full implementation of the current epic. The adversarial review lenses will catch OWASP Top 10 issues and authorization gaps at the method level.

**Operational notes for security reviews:**

- > **Security review rule:** Use a fresh chat for every security workflow. An adversarial review run in a session that already has implementation context is anchored to that context and will find fewer issues. Independent session, independent findings.

**Always use a fresh chat session for each workflow.** Security reviews that share a long conversation context with implementation sessions carry the assumptions of the implementation. Clean context produces more adversarial findings.

- **Consider using an independent LLM instance for validation workflows.** If your IDE supports multiple model configurations, running security reviews with a different model than the one used for implementation provides a independent perspective — the reviewer has no priors about the implementation choices.
- **Treat HIGH severity findings as blocking.** A HIGH finding from any of these workflows should be resolved before the story is marked done or the epic is closed, not logged as technical debt.

---

## Security and the Project Context File

One of the most effective ways to make security a consistent concern across all implementation sessions is to encode security requirements directly in `project-context.md`. When security patterns are documented as project conventions — not just as one-time review findings — the developer agent applies them automatically in every story.

Security conventions worth encoding for a Quarkus/Angular stack:

```markdown
## Security Conventions

### Authentication
- All REST endpoints require @RolesAllowed or @PermitAll — no unannotated endpoints
- JWT validation uses the quarkus-oidc extension — never validate tokens manually
- Token claims are accessed via SecurityIdentity — never parsed from the raw JWT string

### Input Validation
- All request body fields use Bean Validation annotations (@NotNull, @Size, @Pattern)
- User-supplied IDs are validated against the authenticated principal before use
- Error responses follow RFC 7807 — never expose stack traces or internal paths

### Data Access
- All database queries use Panache parameterized methods — never string concatenation
- Sensitive fields (passwords, tokens, PII) are never logged at any log level
- Audit events are written for all data modifications on user and financial entities

### Authorization
- Resource ownership is always verified: authenticated user must own or have 
 explicit permission for the requested resource
- Admin operations require both the admin role AND a specific admin scope claim
```

With these conventions in the project context, the developer agent applies them without being reminded in each story, and the code review agent checks compliance against them as an additional validation layer.



## Building a Security Culture Through BMad

Security culture is one of the hardest things to establish in a development team. The tools are available. The knowledge is available. The challenge is consistency — security reviews that happen sometimes, on some code, chosen by whoever happens to be reviewing at the time, produce inconsistent protection. Vulnerabilities fall through the gaps between reviews.

BMad addresses security culture not through mandates but through process integration. When security review is a workflow step — invoked the same way every other review step is invoked, producing structured output that gates story completion — it becomes a default rather than an afterthought. The developer does not have to remember to think about security; the workflow includes it.

The key insight is that security workflows in BMad do not require security expertise from the developer. The adversarial review and edge case hunter apply structured analysis that surfaces security-relevant issues without requiring the reviewer to hold a mental model of every possible vulnerability class. The developer's job is to invoke the workflow and address the findings. The workflow's job is to find the problems.

This does not replace dedicated security expertise — penetration testing, threat modelling, compliance auditing — but it does mean that basic security hygiene is applied consistently to every story, in every sprint, without exception.

## The OWASP Top 10 in the BMad Context

The code review's adversarial analysis explicitly targets OWASP Top 10 vulnerabilities. Understanding which of these are most commonly caught by each BMad security workflow helps you know which workflow to prioritise for which type of code.

**A01: Broken Access Control** is most commonly caught by the Adversarial General review, which reads the API surface and identifies endpoints that are accessible without proper authorization. The Edge Case Hunter catches the subtler forms — authorization checks that pass for expected inputs but can be bypassed with edge case inputs.

**A02: Cryptographic Failures** is most commonly caught by the Adversarial General review applied to configuration files and architecture documents, which identifies weak algorithm choices and key management problems before they are implemented.

**A03: Injection** (SQL, LDAP, command injection) is most commonly caught by the Code Review's adversarial analysis, which specifically looks for string concatenation in database queries and unsafe input handling in method parameters.

**A05: Security Misconfiguration** is the primary target of the Adversarial General review applied to deployment configuration files — Kubernetes manifests, Docker configurations, application YAML files.

**A07: Identification and Authentication Failures** is most commonly caught by the Edge Case Hunter applied to authentication and session handling code — the boundary conditions around token validation, session expiry, and concurrent session handling.

**A09: Security Logging and Monitoring Failures** is the least well-covered by BMad's automated workflows and requires deliberate attention in the PRD's NFR section and the architecture document.

## Integrating Security Testing with TEA

The most complete security testing integration comes from combining BMad's core security review workflows with TEA's NFR assessment and test automation capabilities.

The integration works in phases:

**Phase 2 (Planning):** The NFR Assessment (`bmad-tea-nfr-assess`) evaluates the PRD's security requirements for completeness. It produces a structured security NFR report that identifies which security requirements are testable, which require human assessment, and which are not yet specified with sufficient precision. The output feeds back into the PRD as updated requirements before architecture begins.

**Phase 3 (Architecture):** The architecture document's security sections are reviewed with `bmad-review-adversarial-general` to evaluate whether the proposed architecture satisfies the security NFRs from the PRD. This catches architectural-level security gaps — missing authentication patterns, insecure data flow designs, overly permissive service-to-service communication — before stories are written.

**Phase 4 (Implementation):** The TEA `automate` workflow generates security-focused test scenarios for each story, including authorization boundary tests, input sanitization tests, and authentication edge cases. These tests are part of the story's acceptance criteria — the story is not done until the security tests pass.

**Before release:** TEA's CI quality gate configuration (`bmad-tea-ci`) includes security test execution in the release gate — the set of tests that must pass before a deployment is permitted. This ensures that security coverage is validated before every release, not just during development.

## The Security Incident Learning Loop

When a security incident occurs — a vulnerability is discovered, an unauthorized access is detected, a penetration test finding surfaces — BMad provides a structured mechanism for incorporating the lesson into the development process.

The `bmad-investigate` forensic investigation workflow is designed for exactly this use case. Given a description of the incident and access to the relevant code, it produces a structured investigation report that includes:

- Root cause analysis: where the vulnerability originated
- Discovery gap analysis: which review steps should have caught this and did not
- Process improvement recommendations: specific additions to the project context file, agent overrides, or workflow configuration that would prevent recurrence

The output of the investigation feeds directly back into the project context file — adding new security conventions, updating the adversarial review focus areas, or adding to the NFR assessment checklist. The incident becomes a permanent improvement to the development process rather than a one-time response.

This learning loop is why teams that have been using BMad for multiple projects tend to have more complete security coverage over time — each incident or near-miss improves the process, and the process improvement persists across all future stories and all future projects.
