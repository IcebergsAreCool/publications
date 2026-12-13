# Chapter 9: Brownfield Projects — Bringing BMad to Existing Codebases

Most real development happens on codebases that already exist. This chapter covers how to bring BMad to one: giving agents a small, verified set of project instructions, learning the code you are about to change, making a first small change, and then taking whichever route the next piece of work needs. It also covers what version 7 deliberately stopped doing — the large upfront documentation pass that the first edition of this book recommended.

## What Is a Brownfield Project?

In software development, a *greenfield* project starts from scratch — a blank repository, a fresh schema, nothing to contend with. A *brownfield* project is everything else: an existing codebase with history, decisions, conventions, and technical debt already baked in. That includes enterprise systems built years ago, applications handed from one team to another, monoliths being modernized piece by piece, and any project where code exists before BMad arrives.

The vast majority of real work happens in brownfield territory. A method that only works for new projects works for a small minority of what gets built. BMad is designed for both.

## The Core Challenge — and What Changed

On a brownfield project, much of the context already exists — in the code, in people's heads, in old wiki pages that may or may not still be true, in the memory of developers who have left. The first edition's answer was to *recover* that context into prose before doing anything else: run a documentation workflow that described the whole codebase, generate a project context file, reconstruct an architecture document, sometimes write a retroactive PRD. The advice was blunt: don't skip the documentation step.

Version 7 reverses most of that, for a reason that has become more true every year: **modern coding agents read source code accurately.** A prose description of code the agent can inspect itself is not context; it is a second, staler copy. It begins drifting on the next commit, it contradicts the code in places nobody notices, and it consumes part of the context window on every session. The first edition already held that *the code is the truth; documentation is the interpretation*. Version 7 takes that principle to its conclusion: if the code is the truth, do not paraphrase it.

What the code cannot tell an agent is different: why something is the way it is, what the team's policy is, which approaches were tried and rejected, which command has a catch, which file must never be touched. Those facts are expensive to rediscover, and an agent typically learns them only by making a mistake. That small set is what gets written down.

Two kinds of context follow from this, and they live in different places:

- **Implementation context** — commands, conventions, frozen paths, observed pitfalls — belongs in the code repository, in `AGENTS.md`. It can be verified against the code, changes with any commit, and is loaded in every coding session, so it must stay small.
- **Planning context** — product rationale, rejected options, domain definitions, long-term goals — belongs in an initiative or epic in `_bmad-output/`. It traces to requirements, changes over weeks rather than commits, and is read during planning, not by every coding session.

Original planning documents from when the application was first built fall into neither category for everyday work. Keep them archived for the few sessions that need them, and out of the default path for ordinary changes.

## Step 1: Install BMad

Install BMad into the repository exactly as for a new project (Chapter 4):

```bash
npx bmad-method
```

Then open your coding tool in the repository and run `/bmad setup`. Setup asks whether this is a single repository or part of a multi-repository workspace, which decides where the planning store lives (Chapter 6). If the repository already contains a BMad version 6 installation, the installer detects it and guides the upgrade; Chapter 23 covers that path.

When you are unsure where to start, ask the BMad Agent. It inspects the project and answers questions like "I have an existing Quarkus service with an Angular front end — where should I start?"

## Step 2: Give Agents a Project Context

`bmad-project-context` writes a small, verified block of agent instructions into your repository's `AGENTS.md`. It replaces two version 6 skills, `bmad-document-project` and `bmad-generate-project-context`, and works for a new project or an existing one.

Run it when agent instructions are missing, stale, or untested; when agents keep repeating the same mistake; or when you have governance, security, or style rules agents must respect. Skip it when the repository already has an `AGENTS.md`, `CLAUDE.md`, or editor rule file that your team maintains and that works. Skipping it does not break a build; agents may simply repeat a repository-specific mistake until someone records the rule. You can run it at any time, including partway through a project.

### Running It

Type the skill name in your coding tool's chat and say what you want in plain language — "set up AGENTS.md," "adopt the AGENTS.md we already have," "refresh the context," "audit our context," or "the agent keeps using the wrong test runner." The skill routes to one of five intents:

| Intent | Use it when |
|---|---|
| **Setup** | The repository has no meaningful instructions yet |
| **Adopt** | You already wrote instructions and want them preserved and improved |
| **Refresh** | The code changed since the block was last verified |
| **Record** | An agent just made a mistake worth writing down |
| **Audit** | The block feels stale or bloated |

On an existing repository it works in four steps:

1. **It reads what is already there** — `AGENTS.md`, `CLAUDE.md`, editor rule files, docs — and reports what is solid, what looks stale, and what it proposes to change. Instructions you wrote by hand are a baseline to improve, not replace: you see where every rule lands, and nothing is deleted without your sign-off. If a `project-context.md` from version 6 exists, it offers to absorb the useful rules.
2. **It asks for the rules you bring** — the ones that apply regardless of what the code currently does: governance, security and compliance rules, coding standards, frozen paths. You can point it at an org handbook, a wiki export, or a knowledge base.
3. **It verifies against the repository.** It checks every file path a rule mentions and reads your build and CI configuration, so it records only what those files do not already say — the right command when several look plausible, and the caveats. Then it asks only what a scan cannot answer: what agents keep getting wrong, what is off limits, what domain terms mean here.
4. **You approve the block.** Only then does it write the block between `<!-- bmad:context -->` and `<!-- /bmad:context -->` markers in the root `AGENTS.md`. Everything outside the markers stays untouched, now and in future runs. If your tool reads a different file, such as `CLAUDE.md`, the skill proposes a one-line `@AGENTS.md` import so rules are not duplicated. It never commits; the change waits in your working tree.

### What Earns a Line

Every candidate line faces one test: *would removing it change what an agent does?* Six kinds of fact pass it:

- **Policy the code cannot express** — frozen paths, generated files, branch and commit rules, security or compliance requirements.
- **Command caveats** — which script is the real entry point, whether integration tests need a running service, whether the full suite is slow.
- **Conventions that differ from the defaults** — an agent follows common language and framework defaults unless told otherwise.
- **Observed pitfalls** — backed by a real mistake, a maintainer's experience, recurring fixes in Git history, or an error caught in the session. A surprising scan finding becomes a question, never an unconfirmed rule.
- **Cross-component rules and required versions** — what an agent cannot see from the one file it is editing.
- **Pointers with a trigger** — where specific work belongs, and which nested file to read before editing a given area, stated as an observable trigger such as a directory path, never as "when the task is complex."

Prohibitions work best paired with the permitted alternative: "do not X; use Y instead" is easier to apply consistently than general advice. Just as important is what stays out:

| Not captured | Why |
|---|---|
| What the code already says | Agents read source more accurately than paraphrases, and summaries drift |
| Repository structure and file maps | Layouts change with every commit; agents inspect directories fresh in seconds |
| Overviews and tours | The block exists to change behavior, not to introduce the repository |
| Language and framework defaults | Models already know them |
| Mechanical style rules | Those belong in a formatter, linter, or CI check; once a check exists, the prose line goes |
| History | Git records why old code was removed; the block states present truth |
| Aspirational state | Planned changes belong in tickets; an agent that mistakes intent for reality writes broken code |

For a user management service that has grown over a few years, the block might look like this:

```markdown
<!-- bmad:context -->
## Commands
- Run backend tests with `./mvnw verify -Pit`; `./mvnw test` skips the Keycloak integration tests.
- Integration tests start Keycloak through Quarkus Dev Services; Docker must be running.
- In `web/`, run `npm run lint:strict` before committing; CI uses the strict configuration.

## Conventions
- New Java code uses constructor injection. Older services use field injection; do not copy it.
- New endpoints return RFC 7807 problem details. Modules under `legacy/` use a custom error body; do not extend it.
- New Angular features use NgRx ComponentStore for local state and NgRx Store for shared state.

## Policy
- Do not change the transitions in `AccountStatus`; they were agreed with the legal team. Raise a ticket instead.
- Never edit an applied migration under `src/main/resources/db/migration/`; add a new one.
- Files under `generated/` come from `openapi.yaml`; edit the specification, not the output.

## Pitfalls
- Call the Keycloak admin API only through `KeycloakAdminGateway`; a second admin client caused token-refresh failures.
<!-- /bmad:context -->
```

Notice what it does not say: nothing about the project's purpose, its module layout, or the fact that it uses Quarkus. An agent can see all of that. It says what an agent would otherwise get wrong. When the evidence supports fifteen lines, fifteen lines is the right deliverable.

### Keeping It Healthy

- **Refresh** after meaningful changes. The skill re-checks the caveats, finds files deleted or renamed since the last verified commit, and updates moved paths without re-asking settled questions.
- **Record** a pitfall as soon as an agent makes a real mistake — or when the retrospective finds the same mistake twice (Chapter 8).
- **Audit** when the block feels stale or bloated. The skill re-checks every claim and prunes lines that no longer change behavior; an audit ends with a block the same size or smaller.

A rule stays until the thing it guards is gone, a tool enforces it mechanically, or a maintainer explicitly retires it. An absence of recent failures is never a reason to delete a rule, because a working rule erases the evidence that it is needed.

Commit `AGENTS.md`, so the whole team shares the same instructions, versioned with the code. Packages in a monorepo can have their own `AGENTS.md`, listed as pointers in the root file — but only after you have checked that every coding tool your team uses actually loads nested files. Personal preferences that apply across all your projects belong in your coding tool's global configuration instead.

## Step 3: Learn the Code You Will Change

You do not need to understand the whole codebase before you start. You need to understand the part you are about to change — and if nobody on the team knows it, that is where to begin.

`bmad-walkthrough` (Chapter 8) works on any file or directory, not only on fresh changes. It walks you through unfamiliar code block by block, at your pace, and can draw diagrams of what the code actually does or run it so you can see:

```text
/bmad-walkthrough src/main/java/com/acme/users/account/
```

When you need a written, factual reference before planning, run `bmad-deep-recon` against the repository. It produces a cited account of how the code works — every claim tied to a line and a commit — without making recommendations, so design decisions stay with you:

```text
/bmad-deep-recon before we add self-service profile editing: how are user records created and updated today, and what depends on them?
```

Pass the resulting `research-<topic>.md` to Sofia when she writes the initiative or epic, so the tickets cite verified facts about the code. `bmad-build` reads it as evidence as well.

The same approach handles existing documentation that may or may not still be true. Treat Confluence pages, old architecture diagrams, and README files as claims to check, not as truth. Ask `bmad-deep-recon` what the code actually does in the areas they describe, and keep whichever is right — usually the code.

## Step 4: Make One Small Change First

Before any larger feature, make one small, self-contained change and watch how `bmad-build` adapts to the repository. A characterization test — one that pins down what the code does today — is an ideal first run before a larger feature modifies the same path:

```text
/bmad-build add a test that pins how an account becomes locked after repeated failed sign-ins today
```

You do not need to inventory your conventions in advance. On every run, `bmad-build` inspects the repository, notes which existing helpers to reuse and which areas not to touch, and follows the patterns it finds without asking whether to match them. If you *want* a change to break an existing pattern, say so in the request and record why in the ticket, so later sessions follow the new rule. If you dislike a pattern but have no plan to migrate it, leave it unmentioned, and the build will stay consistent with the surrounding code.

## Step 5: Take the Route the Next Change Needs

After that, the existing codebase changes nothing about how you choose a route; the sizes from Chapter 6 apply unchanged:

- **A small change** goes straight to `bmad-build` (Chapter 10).
- **One capability that needs several stories** becomes an epic. If product questions are open, John writes an epic PRD first; if they are settled, go straight to Sofia, who writes the requirements and breaks them into ordered stories. Build each with `bmad-build`, and run `bmad-retrospective` when the epic is finished.
- **Several related capabilities** become an initiative, planned as in Chapters 6 and 7.

Three things are different on existing code.

**Plan around what exists.** When a change needs a PRD, have John read the existing documentation and code before writing requirements; a PRD that ignores what the system already does guarantees rework once the build meets the real code. The first edition's *retroactive PRD* for the whole existing product is rarely worth writing now. Write requirements for the new work; the existing behavior is in the code.

**Architecture comes before slicing.** On a codebase you plan to keep, ask Winston for the shared architecture *before* Sofia cuts the work into epics. He reads the code first and ratifies the conventions already working in production, recording them as `[ADOPTED]` decisions, and decides only what the new work adds or changes. Proposed decisions that ignore what the code already does are how teams end up with duplicate components and conflicting patterns.

**Sofia checks the code too.** When she slices an epic in an existing repository, she checks the live code to see where boundaries and shared files sit. Where the code contradicts a written requirement, she flags a **source conflict** and proposes a correction for you to approve before coding starts.

UX design with Sally stays optional: run it when the change introduces or alters screens, flows, or interaction patterns, and skip it for small tweaks to screens you already like.

---

## When Agents Keep Getting Confused: Agent Readiness

Some repositories are simply hard for agents to work in. Comments contradict the code, three patterns coexist for the same job, the test suite takes forty minutes, a single file holds four thousand lines. A coding agent in such a repository is not less capable; it is misled.

Winston can run an **agent-readiness assessment**: a structured audit of what slows or misleads coding agents in a codebase. It produces an executive scorecard and examines the repository baseline, pattern consistency, documentation and comment hygiene, modularity and how well code fits in a context window, and the feedback loops and guardrails — test speed, linters, CI checks. It settles which pattern is canonical where several compete, and ends with a remediation backlog sequenced test-first, so every cleanup is protected by a test before it starts. Like a few other templates, it builds a self-contained HTML report automatically.

```text
/bmad-agent-architect run an agent-readiness check on this repository and tell us what slows coding agents down
```

The backlog it produces is ordinary work: hand the items to Sofia as stories or bugs, and build them like anything else.

## Multiple Code Styles and Patterns

A common brownfield reality is a codebase that has accumulated several conventions. It started with field injection, moved to constructor injection, and never migrated the old services. Early modules use a custom error format, later ones RFC 7807. One Angular feature uses NgRx, another plain services.

The question for every new piece of code is which convention to follow. The answer is usually the most recent, most deliberate one — the one the current team would choose today — but not always; sometimes the team reverted to an older convention for a reason. Either way, write the answer down in `AGENTS.md`, as in the example above. Without it, an agent that sees both patterns may follow the more common one, which is often the older, deprecated one.

And resist the urge to fix one file's pattern on the side. Changing one file while leaving the rest untouched creates two competing patterns with no record of which one wins. Either record the new rule and migrate deliberately — as stories, with a decision record — or stay consistent with the surrounding code.

## Technical Debt

BMad does not ignore technical debt; it makes it visible. The agent-readiness backlog, deferred findings in `deferred-work.md`, and retrospective action items all surface debt as it is found.

The right approach is to record debt without immediately committing to fix it, and then decide consciously each time new work touches it: is this story the moment to pay it down, or is consistency with the existing pattern more important right now? Never let an agent silently work around debt by re-implementing it somewhere new. Make it explicit — in `AGENTS.md` for rules, in the backlog for fixes, in the retrospective for patterns — so every decision about it is a deliberate one.

## Undocumented Business Logic

The biggest brownfield risk is business logic that exists only in code: rules the business depends on, that nobody fully understands, and that changing by accident would cause real damage. Account state transitions negotiated with a legal team. A pricing calculation with a decade of special cases.

Version 7 handles this with four tools, none of which is a large document:

- **Characterization tests** pin down what the code does today, so any change to it fails loudly. They are the first thing to build before touching such an area.
- **`bmad-deep-recon`** produces a cited, factual account of what the logic does, for the sessions that need to understand it.
- **A policy line in `AGENTS.md`** — "do not change the transitions in `AccountStatus`; raise a ticket instead" — is loaded in every session for the life of the project.
- **Story boundaries** carry a "Must not change" line for adjacent behavior, so a story working near the logic knows exactly where its edge is.

## Adopting BMad Incrementally

You do not need an upfront documentation pass before engineers start shipping, and you do not need to adopt everything at once. A typical incremental path:

**First weeks.** Install BMad, create a small verified `AGENTS.md` block, and run bounded changes through `bmad-build`. The team learns the operating model — fresh chats, plans, Checkpoint 1, review and triage — on real work, without any planning overhead.

**First epic.** Take the next multi-story change through Sofia: refined story files, one build per story, a retrospective at the end, and lessons recorded in `AGENTS.md`.

**First initiative.** When work spans several capabilities, add a PRD with John and a shared architecture with Winston, run before slicing so it ratifies what the code already does. Connect your tracker if the team plans there.

A big-bang adoption — the whole workflow at once — works best when there is a clean break anyway: a new major feature area, a new team taking over, a relaunch. Even then, start with project context and one small change.

## The Brownfield Checklist

| Step | Skill | Output | When |
|---|---|---|---|
| Install BMad | `npx bmad-method`, then `/bmad setup` | `_bmad/` | Always |
| Project context | `bmad-project-context` | Verified block in `AGENTS.md` | Recommended; skip if working instructions exist |
| Learn the area you will change | `bmad-walkthrough`, `bmad-deep-recon` | Understanding; a cited research report | When nobody knows the code |
| First small change | `bmad-build` | A characterization test or small fix | Before the first larger feature |
| Agent readiness | Winston | Scorecard and remediation backlog | When agents keep getting confused |
| Shared architecture | Winston, before slicing | Spine with adopted conventions | For multi-epic work |
| New work | `bmad-build`, Sofia, or John | A change, an epic, or an initiative | For every new feature, sized as in Chapter 6 |

## What Not to Do

**Don't start with a documentation pass.** The first edition called skipping it the most common brownfield mistake. With current agents, the opposite is true: a large generated description of the codebase is stale on arrival and competes with the code for the agent's attention. Start with a small verified block and the code itself.

**Don't paste an overview into `AGENTS.md`.** Every line is read in every session. A tour of the repository makes the rules that matter less likely to be followed.

**Don't force greenfield conventions onto a brownfield codebase.** Consistency within the codebase is worth more than alignment with general best practice. Change a convention deliberately, with a recorded decision and a migration — or not at all.

**Don't let agents guess at legacy patterns.** When an agent meets an undocumented pattern and gets it wrong, record the rule with `bmad-project-context` right away. That is how the block earns its lines.

**Don't plan as if the code did not exist.** PRDs, architecture, and stories that ignore what the system already does produce rework the moment a build reads the real code.
