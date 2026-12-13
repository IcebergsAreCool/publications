# Chapter 12: The Full Run — Issue to Merged PR

Here is the complete loop, tying every piece from this part together.

```mermaid
flowchart TD
    Issue["GitHub Issue:<br/>'Add refund endpoint,<br/>see AC in description'"] --> Assign["Assigned to Copilot<br/>coding agent"]
    Assign --> Sandbox["Sandbox boots via<br/>copilot-setup-steps.yml"]
    Sandbox --> Plan["feature-planner agent<br/>produces design doc"]
    Plan --> Backend["quarkus-architect agent<br/>+ quarkus-rest-resource skill<br/>+ claims-db-readonly MCP"]
    Plan --> Frontend["angular-frontend agent<br/>+ angular-feature-component skill"]
    Backend --> Review["security-reviewer agent<br/>(read-only findings)"]
    Frontend --> Review
    Review -->|BLOCKING findings| Backend
    Review -->|BLOCKING findings| Frontend
    Review -->|clean| Build["mvnw verify && npm test<br/>(from AGENTS.md)"]
    Build --> SelfReview["Copilot code review<br/>self-review of diff"]
    SelfReview --> PR["Pull Request opened"]
    PR --> Human["Human review & merge"]
```

1. A product manager or engineer files the issue from Chapter 7.4 and assigns it to Copilot.
2. The cloud sandbox boots, runs `copilot-setup-steps.yml`, and reads `AGENTS.md`, `copilot-instructions.md`, and the agent/skill/MCP configuration in `.github/`.
3. `feature-planner` produces the design doc and hands off to both implementation agents.
4. `quarkus-architect` implements the endpoint, loading the `quarkus-rest-resource` skill automatically and querying the schema via the read-only MCP tool where needed.
5. `angular-frontend` implements the UI, loading `angular-feature-component`.
6. `security-reviewer` inspects the combined diff. Because it has no `edit` tool, a BLOCKING finding routes back to the responsible implementation agent rather than being silently patched by the reviewer itself — the same separation of duties you'd want from a human reviewer.
7. Once clean, `AGENTS.md`'s validation steps (`mvnw verify`, `npm test`) run.
8. Copilot code review performs a final self-review pass on the diff before the PR opens.
9. The PR lands in your normal human review queue — nothing in this pipeline merges without a person approving it, because branch protection rules apply to the coding agent exactly as they apply to any other contributor.

Step 6 deserves one more pass, because it's where this whole design either pays off or reveals a gap. Suppose `security-reviewer` flags: "[BLOCKING] `ClaimsResource.refund()` checks that the claim status is PAID but does not check that the authenticated caller is the claim's owner or has an admin role — any authenticated user can refund any claim." This is exactly the class of bug the state machine diagram in Chapter 8.2 was drawn to make visible, and exactly the class of finding a reviewer with `edit` access might have been tempted to "just fix quickly" rather than routing back through a proper implementation pass with its own test coverage. Because the review agent structurally cannot make that fix itself, the finding routes back to `quarkus-architect`, which addresses it as a first-class part of the implementation — adding the missing authorization check *and* a test case that specifically exercises "a different user attempts to refund someone else's claim, expect 403" — rather than a silent, untested patch bolted on during review. The pipeline's shape doesn't just catch the bug; it forces the fix through the same quality bar (implementation agent, its skill, its test conventions) as the original code.

This is the pattern to generalize from: **instructions set the floor, agents divide the labor, skills carry the procedural knowledge, MCP extends the reach, and the coding agent supplies the runtime** — with a human approval gate at the end that never moves, no matter how much of the middle gets automated, and with a review role that stays structurally separate from implementation for exactly the same reason that separation exists in human-run engineering organizations.
