# Chapter 3: Instructions — The Always-On Context Layer

Instructions are the lowest-effort, highest-leverage customization in the entire Copilot ecosystem, and the one every team should configure before touching anything else in this book. This chapter goes further than "here's the file format" — it covers how instruction resolution actually works when sources disagree, common failure patterns, and how to keep an instructions file from decaying into noise.

## 3.1 The three instruction layers, and how conflicts actually resolve

```mermaid
flowchart TD
    A["Suggestion-level<br/>inline chat comments<br/>(this conversation only)"] --> P1["Highest priority,<br/>narrowest scope"]
    B["Session-level<br/>Copilot Chat directives<br/>(this session only)"]
    C["Path-specific instructions<br/>.github/instructions/*.instructions.md<br/>(applyTo: glob)"]
    D["Repo-wide instructions<br/>.github/copilot-instructions.md<br/>AGENTS.md"] --> P2["Lowest priority,<br/>widest scope"]

    A -.overrides.-> B -.overrides.-> C -.overrides.-> D
```

When sources conflict, the more specific, more recent instruction wins — an inline "actually, use records here" beats a repo-wide "use classes for DTOs." It's worth understanding *why* this ordering makes sense rather than treating it as an arbitrary rule: each layer down the list represents more people implicitly agreeing to it. A repo-wide instruction was presumably reviewed and merged by the team; an inline chat comment is one person, in one moment, making a deliberate exception. It would be strange for the narrowest, most recent, most deliberate override to lose to the broadest, oldest, most general rule — so it doesn't.

But conflicting instructions are a smell even when the resolution mechanics work correctly. If 40% of your codebase already uses a pattern your instructions forbid, Copilot will interpolate between the two and produce inconsistent output — sometimes following the instruction, sometimes following the majority pattern it sees in nearby files, without any obvious logic to which one wins in a given suggestion. This is not a bug to route around with a stronger override; it's a signal that the instruction is aspirational rather than descriptive. Two honest fixes exist: migrate the codebase to match the stated standard (ideal, but not always immediately feasible), or explicitly name the exception in the instructions file itself — "legacy code under `com.claims.legacy` uses field injection; new code under `com.claims.core` does not" is a true statement the model can actually follow, where a blanket "never use field injection" against a codebase that's 40% field injection is not.

## 3.2 `.github/copilot-instructions.md`

This file must be **committed to the repository** — a local-only copy only helps the one developer who created it, and worse, creates a false sense of team-wide consistency: you'll see clean, standard-compliant suggestions on your machine and assume everyone does, while a new teammate without your local file gets generic output and slowly drifts the codebase away from the standard you thought was enforced. Keep it about the *codebase*, not about any one task: architecture, layering rules, naming conventions, what to never do.

```markdown
# .github/copilot-instructions.md

## Stack
- Backend: Java 21, Quarkus 3.x, Hibernate ORM with Panache, PostgreSQL.
- Frontend: Angular 18+ standalone components, RxJS, Angular Material.
- Build: Maven (backend), npm/Angular CLI (frontend).

## Architecture rules
- Backend follows a hexagonal layout: `domain`, `application`, `adapter.rest`,
  `adapter.persistence`. Domain classes must not import `jakarta.persistence.*`
  or `jakarta.ws.rs.*`.
- REST resources are thin: validate input via Bean Validation, delegate to an
  application service, map exceptions via an `ExceptionMapper`.
- Use constructor injection everywhere. Never field injection with `@Inject`
  on a field.
- Frontend: standalone components only, no NgModules for new code.
  State via signals, not NgRx, unless a feature already uses NgRx.

## Testing
- Every new REST endpoint needs a `@QuarkusTest` integration test using
  `RestAssured`, plus a focused unit test for any new domain logic.
- Angular: component tests with `TestBed` + `HttpTestingController` for any
  component that calls a service.

## Conventions to never violate
- No `System.out.println` — use the injected `Logger`.
- No `any` in TypeScript. Prefer explicit interfaces or generated OpenAPI types.
- Commit messages follow Conventional Commits (`feat:`, `fix:`, `chore:`…).

## Security-sensitive areas — extra caution
- Anything under `com.claims.payment` handles bank account and routing
  numbers. Never log a full account number; log only the last 4 digits via
  the existing `Masking.lastFour()` helper.
- Never suggest disabling `@RolesAllowed` checks "to make a test pass" —
  fix the test's authentication setup instead.
```

Notice the last section, added here and absent from a minimal version of this file: instructions are also a security control, not just a style guide. A model that has been told explicitly which classes handle sensitive data, and what the safe pattern for touching them looks like, is measurably less likely to reproduce an unsafe pattern (full account number in a log line, for instance) that it might otherwise infer from a nearby, older piece of code that predates your current standards. We revisit this technique — using instructions as a first line of defense, not just a style tool — in Chapter 13.

## 3.3 `AGENTS.md` — instructions for agentic, not conversational, use

`AGENTS.md` is a sibling file with a different purpose: it's read specifically when you delegate to an *agentic* workflow — the coding agent, or a Copilot CLI session — rather than a conversational one. Where `copilot-instructions.md` answers "what does good code look like here," `AGENTS.md` answers "how do you, an autonomous process, operate in this repository without a human watching each step." That distinction is worth dwelling on: a conversational session gets corrected turn by turn if it starts down the wrong path, so its instructions can afford to be somewhat aspirational. An agentic run has no such correction loop mid-task, so `AGENTS.md` needs to be closer to an operating procedure — concrete, testable, and explicit about stopping conditions — than a style guide needs to be.

```markdown
# AGENTS.md

## Setup
Run `./mvnw quarkus:dev` for the backend, `npm ci && npm start` for the
frontend. Do not commit `target/` or `dist/`.

## Validation before opening a PR
1. `./mvnw verify` must pass (unit + integration tests).
2. `npm run lint && npm test -- --watch=false` must pass.
3. Do not modify files under `db/migration/` for versions already released
   (anything ≤ V42__*.sql). Add a new Flyway migration instead.

## Scope discipline
Keep PRs to a single concern. If a task description implies touching more
than ~10 files, stop and open a draft PR describing the plan instead of
finishing the change.

## Secrets
Never read or print environment variables prefixed `PROD_`. Test
credentials only, from `application.properties` `%test` profile.

## Stop conditions
If validation (section above) fails after 3 attempted fixes, stop and open
the PR as a draft with the failure output included, rather than continuing
to iterate. A human should look at a repeatedly-failing build rather than
receiving a tenth automated attempt at the same fix.

## Escalation
If a task appears to require touching authentication, authorization, or
payment-processing code, complete only the parts outside those areas and
leave a clear TODO comment describing what remains — do not implement
security-sensitive logic autonomously without a human designing the
approach first.
```

The "Stop conditions" and "Escalation" sections are additions worth calling out specifically: an unattended agent with no notion of "when to give up" will keep trying, consuming Actions minutes and potentially making the diff progressively worse with each attempted fix. Giving it an explicit, low iteration count before it's instructed to surface the failure rather than keep guessing is one of the cheapest, highest-value lines you can add to this file — it converts an open-ended cost (compute, and eventually your review time on a messy diff) into a bounded one.

## 3.4 Path-specific instructions

For rules that only apply to part of the tree, use `.github/instructions/*.instructions.md` with an `applyTo` glob in the frontmatter — this keeps `copilot-instructions.md` from becoming a 300-line dumping ground, and it means a rule specific to, say, database migrations doesn't get evaluated against every single request touching an unrelated part of the codebase, which keeps both context usage and rule precision higher than one flat file could achieve.

```markdown
---
applyTo: "frontend/src/app/**/*.ts"
---
# Angular-specific instructions

- Every new feature module gets its own route file under `*.routes.ts`,
  lazy-loaded via `loadChildren`.
- HTTP calls go through a generated client in `src/app/api/` — never call
  `HttpClient` directly from a component.
```

```markdown
---
applyTo: "backend/**/db/migration/*.sql"
---
# Flyway migration instructions

- Migrations are immutable once merged to `main`. Never edit an existing
  `V*.sql` file — always add a new one with the next version number.
- Every migration that adds a NOT NULL column to an existing table must
  include a `DEFAULT` clause or a preceding backfill statement — this
  table is read by a live service during deploys and cannot go through a
  maintenance window.
- Do not include seed data for anything under `payment_methods` in a
  migration file; that data is managed exclusively through the admin
  console, not through schema migrations.
```

This second example is worth studying: it's a rule that would be actively wrong if applied globally (most of the codebase has nothing to do with backfills or maintenance windows) but is exactly right, narrowly scoped to files matching `db/migration/*.sql`. This is the pattern to reach for whenever you notice yourself writing "...but only when..." inside `copilot-instructions.md` — that's the signal a rule belongs in a path-specific file instead.

## 3.5 Keeping instructions from decaying

An instructions file that nobody maintains drifts out of sync with the codebase it describes, and a stale instruction is worse than no instruction — it actively steers the model toward a pattern the team has since abandoned. Two practical habits keep this from happening: treat changes to `copilot-instructions.md` and `AGENTS.md` as normal pull requests requiring the same review as any other code change (not a wiki edit anyone can push directly), and revisit both files whenever a significant architectural decision is made — a new layering rule, a new required test pattern, a newly-designated security-sensitive area — rather than only when someone notices Copilot suggesting something wrong.
