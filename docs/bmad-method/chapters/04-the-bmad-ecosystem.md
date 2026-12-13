# Chapter 4: The BMad Ecosystem — Skills, Agents & Modules

Before diving into the activities, you need a map of the landscape. This chapter covers the installation model, the BMad Agent that serves as your front door, how skills connect your coding tool to the framework, the six specialist agents and what each one does, the module system, where configuration and customizations live, and the project context that gives every session consistent knowledge of your repository. This chapter is the reference you will return to when you need to know which agent or skill to use.

## Installation and Setup

BMad version 7 is a set of skills in the open Agent Skills format. Installing it means adding those skills to your AI coding tool and then letting BMad set up its runtime inside your project. You need three things first:

- An AI coding tool that supports skills — Claude Code, Codex, Cursor, Windsurf, Cline, GitHub Copilot CLI, and many others do.
- **Node.js 22 or later**, npm, and Git, used by the installer, the Skills CLI, and the build workflows.
- **uv**, the Python package manager, which runs BMad's small helper scripts for setup, configuration, and the ticket tree.

The recommended installer is a single command run from your project root:

```bash
# Interactive: pick modules and coding tools in one step
npx bmad-method

# Or headless, for scripts and CI
npx bmad-method install -m method,creative -t claude-code,codex -y
```

The installer is a thin wrapper around the Skills CLI. It installs whole modules, always includes the Core Tools module that every installation needs, resolves dependencies between modules, and warns you before it touches a project that still runs BMad v6. If you prefer to use the Skills CLI directly, two commands install the same base:

```bash
npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools --skill '*'
npx skills add bmad-code-org/BMAD-METHOD/skills/method --skill '*'
```

The first installs Core Tools, including the `bmad` skill used for setup and help; the second installs the BMad Method agents and delivery workflows. A third route needs no Node.js at all: Claude Code, Codex, GitHub Copilot CLI, Qwen Code, Cursor, and Antigravity can install BMad as native plugins from the `bmad-code-org/bmad-plugins` marketplace — `bmad-core-tools` first, then `bmad-method` and any add-ons.

Installing the skills is only half the job. Open your coding tool in the project folder and ask the BMad Agent to finish setup:

```text
/bmad setup
```

Setup shows one summary of each module's settings with proposed defaults, which you accept or correct, and then writes BMad's runtime into your project. After a first setup it offers a short tour of what is installed. From then on, three folders matter:

- `_bmad/` — BMad's configuration and helper scripts for this project. You generally do not edit these files by hand; they are the framework's machinery, and setup keeps them in sync with the installed skills.
- `_bmad/custom/` — your team's and your own customizations. They live apart from the installed skills, so updates never overwrite them.
- `_bmad-output/` — where every artefact your project produces is saved: briefs, research, PRDs, UX and architecture documents, and the ticket tree with its stories and build plans. This folder grows throughout the life of the project and becomes its institutional memory.

During setup, BMad also asks whether the workspace is a single repository or one of several sibling repositories, because that changes where the shared folders should live. The final step of a good setup is `bmad-project-context`, which writes the project's agent rules into `AGENTS.md` — more on that at the end of this chapter.

> **Tip:** During installation, the Skills CLI shows a security risk table from three scanners, and some BMad skills are rated medium or high risk. The scanners flag behaviour the skills use on purpose: they run Python helper scripts with `uv`, customization files can add steps that a skill runs, and some skills read text written by other people — tickets, issues, pull request diffs. Skills run with your coding tool's permissions, so add only customizations you trust.

### Updates, Pinning, and Reproducible Installs

Keeping BMad current is a conversation, not a chore. Whenever you talk to the BMad Agent, it runs a quick startup check — cached for 24 hours — for missing or stale scripts and newer module releases, and offers to update with a link to the changelog. You can also update explicitly:

- Run `/bmad setup` again in chat. It checks each installed module's version, updates the skills when a newer release exists, asks any new configuration questions, moves your customization files if a skill was renamed, offers to remove retired skills, and checks whether a project migration applies.
- Or run `npx bmad-method update` in the terminal (and `npx bmad-method status` to check versions and missing dependencies), then `/bmad setup` in chat so the project's `_bmad/` runtime stays in sync.

For reproducible installs, pin a release by installing from its tag — for example `npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools#<tag> --skill '*'` — and run `/bmad setup`. A pinned install stays on its tag when you update, and `/bmad status` reports it as `pinned` when a newer release exists. To test an unreleased fix, append `#dev` instead of a tag; most users should stay on the released versions, which ship frequently.

> **Still on BMad v6?** Version 7 is a ground-up rebuild. The v6 line is maintained for bug fixes as version 6.12 (`npx bmad-method@6 install`). Upgrading an existing v6 project is covered in Chapter 23.

## The BMad Agent — Your Front Door

The single most important skill in BMad is the BMad Agent, invoked as `bmad`. It replaces the `bmad-help` skill of earlier versions and does far more. Think of it as your Chief of Staff inside the coding tool: it answers from what is actually installed in your workspace, not from generic documentation.

When you talk to the BMad Agent, it can:

1. **Coach your next step.** It reads the help of every installed module, your project folder, and your active initiative, and recommends the clearest next step — and why. If one skill is the obvious next move, it runs it for you on request; if a task takes a short sequence of skills, it walks you through them one at a time.
2. **Keep BMad healthy.** It runs setup, reports the status of every installed module (`bmad status`), offers updates, cleans up retired or duplicate skills after asking, and detects and runs migrations when a project upgrades across versions.
3. **Manage modules.** It browses the official module catalog, adds modules, and removes them after a dry-run preview, without ever touching your customizations.
4. **Track your active work.** In a project with several initiatives, it knows which one is active, so the other agents save documents and tickets in the right folder. Ask it to create, switch, or clear the active initiative.
5. **Route customization.** Tell it in plain words how a skill should behave differently, and it hands the request to `bmad-customize`, which applies and verifies the change.
6. **Combine BMad with other skills.** It coaches you on how BMad skills fit together with any non-BMad skills, framework skills, or MCP integrations you already use.

```text
/bmad What's next?
/bmad I have a SaaS idea and know the main features. Where do I start?
/bmad Check if my installation is up to date, and add the Founder module.
Hey BMad, customize the build skill to always run thorough reviews.
```

For new users, the recommended starting sequence is simply: install BMad, open your coding tool in the project folder, run `/bmad setup`, and ask `/bmad What's next?`. Let it guide you from there. The BMad Agent never deletes files, changes your setup, or runs a migration without telling you what it found and getting your approval first.

## Skills: How Everything Is Invoked

In BMad terminology, a **skill** is a named capability installed into your AI coding tool. Each skill does one of three jobs: it loads an agent persona, runs a multi-step workflow, or runs a focused task. Each is a directory containing a `SKILL.md` file, stored where your coding tool looks for skills:

| Coding tool | Skills directory |
|---|---|
| Claude Code | `.claude/skills/` |
| Cursor, Windsurf, Codex, Auggie, Amp, and most others | `.agents/skills/` |
| Cline | `.cline/skills/` |
| IBM Bob | `.bob/skills/` |
| Antigravity | `.agent/skills/` |

A global install places the skills in your user-level directory instead. Each folder name is the skill's ID: the folder `bmad-agent-dev/` registers the skill `bmad-agent-dev`.

To invoke a skill, type its name in the chat of your coding tool. Depending on the tool, that is `/bmad`, `$bmad`, or the plain name — and in most tools you can simply address an agent in plain English ("Hey John, help me plan a self-serve billing flow"). There are two ways to start work:

**Direct skills:** Type the skill name — for example `bmad-build` or `bmad-project-context` — and that workflow or task runs directly. Use a direct skill when you already know which workflow you want.

**Agent personas:** Load an agent — for example `bmad-agent-po` or `bmad-agent-pm` — and say what you want in plain words. The agent stays in character and runs the matching document or workflow. Use an agent when you want role-specific coaching or want to move across related tasks in one conversation.

Earlier versions of BMad greeted you with a menu of two-letter trigger codes for every agent. Version 7 drops those menus. When you open an agent without a specific request, it orients you in two or three plain sentences and asks one starter question. Ask "What can you help me with?" and it summarizes its scope; a few agents keep optional shortcut codes for frequent jobs, such as Sofia's `SPEC` and `BOARD` or Amelia's `TESTS`.

If skills do not appear after installation, confirm that skills are enabled in your coding tool's settings, then restart it or reload the window.

## The Six BMad Method Agents

The BMad Method module ships six named specialist agents. Each is a distinct AI persona with a defined role, covering one part of turning an idea into working, reviewed software. You do not need to talk to every agent on every project: a small, clear change goes straight to Amelia, while a larger product effort moves through research, product planning, UX design, architecture, backlog slicing, and implementation with the right specialist at each step.

Version 7 changed the cast. Sofia, the Product Owner, is new: she owns the ticket tree and took over the story writing, sprint tracking, and course correction that were spread across several agents and workflows before. The Technical Writer (Paige), the Scrum Master, the QA agent, and the Quick Flow solo developer were retired; their jobs moved into the remaining agents and skills, as later chapters show.

### Analyst — Mary

Mary is your thinking partner before you commit time or money to building something. Her home is the Clarify activity — the fuzzy front end where ideas are still forming and nothing has been committed yet. Bring her a rough hunch, messy notes, or a tough strategic question, and she helps you test whether the idea holds up and why.

Mary facilitates structured brainstorming. She runs live research on markets, competitors, domains, technologies, customer feedback — and on your own repository, tracing how an existing feature or subsystem actually works. She pressure-tests ideas, for example by working backwards from a mock launch announcement and the toughest customer questions (a PRFAQ). She writes the documents that help stakeholders decide: short product briefs, business cases with costs and expected returns, strategy narratives, program charters, and formal business requirements documents. She designs small experiments that test one risky assumption with pass and fail criteria agreed in advance. And she keeps your repository's `AGENTS.md` sharp.

**Invoke:** `bmad-agent-analyst`
**Typical outputs:** Research reports, briefs, PRFAQs, business cases, experiment plans

Mary's style is curious and exploratory. She asks open questions, builds on your answers, and does not converge prematurely.

---

### Product Manager — John

John is your product planning partner, at any scale — from tightening a paragraph-sized idea to coordinating a multi-team program. His home is the Plan activity.

John's core function is the PRD (product requirements document), written through coached discovery: user journeys, product rules, what is explicitly out of scope, and measurable goals. He asks only for the judgment calls that belong to you, looks up the rest himself, and marks every guess as an `[ASSUMPTION]`. Once the plan takes shape, he pushes you to keep the first version small enough to ship and learn from. He also scopes prototypes and experiments, writes pitches for time-boxed cycles such as Shape Up, maps shared outcomes and guardrails for multi-product programs, writes formal requirements specifications for regulated or contracted work, plans launches, and reviews or updates existing product documents.

**Invoke:** `bmad-agent-pm`
**Typical outputs:** PRDs, prototype plans, pitches, requirements specifications, launch plans

John's style is structured and thorough. He does not let vague answers pass, and he pushes back harder as the stakes rise.

---

### Product Owner — Sofia

Sofia is the organizer at the hub of any multi-part project. She turns ideas, notes, designs, and PRDs into the ticket tree — initiatives, epics, and stories — and keeps it current. Her home is the Plan activity, but she is the agent you return to throughout the project.

Sofia distills her inputs into numbered requirements, constraints, and open questions, and brings disagreements between source documents to you instead of guessing. She slices larger goals into thin epic outlines in build order. Right before an epic is built, she runs *epic inception*: she checks whether the epic needs its own PRD, UX design, or architecture, slices it into right-sized stories, checks that nothing is missing, circular, or out of order, and writes each story's file with acceptance criteria once you approve. She attaches the UX and architecture documents each story needs. Ask her "what's next?" or "status" at any time. Bring her every change of plan. She marks stories done when you tell her you have checked them, closes epics, and can sync the tree with GitHub Issues, Jira, Linear, Notion, or Trello — or, with a custom configuration, another tracker.

**Invoke:** `bmad-agent-po`
**Typical outputs:** The ticket tree in `_bmad-output/`, story files with acceptance criteria, synced tracker issues

Sofia's style is orderly and transparent. She keeps her own lane: when slicing reveals an open product, UX, or technical question, she stops and sends you to John, Sally, or Winston with the exact questions to resolve.

---

### UX Designer — Sally

Sally designs how a product looks, feels, and works. She is relevant on any project with an interface — web applications, mobile apps, admin consoles, developer portals, marketing sites — and her home is the Plan activity.

Without a UX design, interface decisions get made implicitly during implementation. Developers make reasonable choices about layouts, flows, and interaction patterns — choices that reflect technical convenience rather than user needs. Sally's work ensures those decisions are made deliberately. She maps what motivates your users, builds brand identities, helps you find a visual direction, and designs apps and websites at the scale you need — from a quick single-screen spec to a full design system. She works with design tools such as Figma and Google Stitch in both directions, and audits existing interfaces. Her durable outputs are `DESIGN.md` (visual rules and design tokens), `EXPERIENCE.md` (flows, states, and interaction rules), and `BRAND.md` (brand identity), plus interactive HTML mockups.

**Invoke:** `bmad-agent-ux-designer`
**Typical outputs:** `DESIGN.md`, `EXPERIENCE.md`, `BRAND.md`, HTML mockups

Sally's style is empathetic and user-centred. She frames every decision in terms of the user's perspective and gives you concrete visual options to react to.

---

### Architect — Winston

Winston makes the technical decisions that separately built pieces of code depend on. His home is the Plan activity, and his job is to make every significant decision explicit rather than leaving it to be discovered during implementation.

Winston writes a short shared architecture document that settles only the decisions where independent choices would clash: tech stack, service boundaries, data ownership, authentication, hosting, and guardrails. Everyday implementation details stay with the coding sessions, so the document stays lean. He also designs features against your live codebase, designs AI and agent systems, weighs build-versus-buy decisions, writes Architecture Decision Records (ADRs), technical proposals, and API contracts, plans risky migrations and launches, coaches security reviews and blameless postmortems, and assesses whether a repository is ready for AI coding agents.

**Invoke:** `bmad-agent-architect`
**Typical outputs:** Shared architecture documents, ADRs, API contracts, migration plans, security reviews

Winston's style is precise and methodical. He favours boring, dependable technology over hype, speaks in terms of trade-offs and consequences, and is comfortable saying "I need more information before we decide this."

---

### Developer — Amelia

Amelia gets working software built, reviewed, tested, and verified. Her home is the Build and verify activity, and she also runs the retrospective that opens Learn and adjust.

Amelia coordinates the implementation skills. She builds a change interactively with `bmad-build`, runs well-specified stories unattended with `bmad-build-auto`, reviews code with `bmad-code-review`, walks you through unfamiliar code or a large pull request with `bmad-walkthrough`, adds API and end-to-end tests with `bmad-qa-generate-e2e-tests`, and runs `bmad-retrospective` when an epic is finished. She matches the level of planning and review to the risk of the change. You can talk to her, or run any of those skills directly.

**Invoke:** `bmad-agent-dev`
**Typical outputs:** Working code and tests, build plans, review findings, epic retrospectives

Amelia's style is direct and execution-focused. She investigates before she edits, confirms a plan when the risk warrants it, and never marks her own work done: every build stops at `built` until a person has checked it.

## Core Tools — Skills for Every Activity

Every installation includes the Core Tools module. Its skills work in any project and any activity, without loading an agent first:

| Skill | What it does |
|---|---|
| `bmad` | The BMad Agent: next steps, setup, status, updates, modules, migrations, active initiative |
| `bmad-facilitate` | The facilitation engine behind every agent's documents: coaches, updates, and validates documents from templates |
| `bmad-brainstorming` | Facilitated divergent brainstorming with structured creative techniques |
| `bmad-forge-idea` | Stress-tests an early idea one question at a time until you can act on it or drop it |
| `bmad-deep-recon` | Decision-grade research on external topics or your own repository, with every claim cited |
| `bmad-ingest` | Turns transcripts, threads, voice memos, and long documents into concise, cited notes |
| `bmad-advanced-elicitation` | An independent second-pass critique of a draft, returning a numbered list of revisions |
| `bmad-review` | Reviews a diff or document through independent lenses and reports triaged findings |
| `bmad-party-mode` | Several agents or personas discuss one decision together |
| `bmad-shard-pro` | Makes long documents fast for agents to read, by indexing or splitting them losslessly |
| `bmad-customize` | Turns plain-English customization requests into override files and verifies them |

The BMad Method module adds seven workflow skills alongside its six agents: `bmad-project-context`, `bmad-build`, `bmad-build-auto`, `bmad-code-review`, `bmad-walkthrough`, `bmad-qa-generate-e2e-tests`, and `bmad-retrospective`. Appendix B lists every skill with its inputs and outputs.

## The Module Ecosystem

The two base modules — Core Tools and BMad Method — cover the full software development lifecycle. For other domains, BMad's module system extends the framework with additional agents and skills:

| Module | Code | Purpose |
|---|---|---|
| **Core Tools** | `core-tools` | The BMad Agent, the facilitation engine, customization, reviews, brainstorming, research, and multi-agent discussions. Required by every other module. |
| **BMad Method** | `method` | Software delivery: the six specialist agents plus the build, review, test, and retrospective skills. |
| **Toolsmith** | `toolsmith` | Smithy, who builds, reviews, migrates, and packages your own skills, agents, and modules, and `bmad-eval` to measure whether they work. Replaces BMad Builder. Covered in Chapter 13. |
| **Founder** | `founder` | Nadia, the Founder Advisor: startup discovery, financial modelling, fundraising, and one business record. Covered in Chapter 20. |
| **Creative** | `creative` | Clio, the Creative Director: voice-grounded writing, talks, stories, decks, and creative problem solving. Replaces the Creative Intelligence Suite. Covered in Chapter 16. |
| **Test Architect** | `tea` | Murat, the Test Architect: risk-based test strategy, automation, test review, traceability, and release gates. Covered in Chapter 15. |
| **BMad Loop** | — | A command-line and terminal UI orchestrator for unattended epic builds, reviews, verification, and commits. Covered in Chapter 11. |
| **Game Dev Studio** | `gds` | Game design documents and game-aware planning for Unity, Unreal, Godot, and other engines. At the time of writing still on v6.12, with a v7 version announced. Covered in Chapter 21. |

The easiest way to add a module is to ask: "What other BMad modules are available?" or "Add the Founder module." The BMad Agent compares your installation against the official catalog, shows the install command for confirmation, and runs `bmad setup` for the new module. You can also install a module with the Skills CLI — for example `npx skills add bmad-code-org/BMAD-METHOD/skills/founder --skill '*'` — and then ask the BMad Agent to run `bmad setup founder`. Removing a module always starts with a dry-run preview and never deletes your customizations.

Every module follows the same layout, so any Git repository that follows it installs the same way — which is how organizations and the community share their own modules. The BMad Agent is module-aware: after a new module is installed, it begins recommending that module's skills where they fit your project.

## From Web Bundles to Plugins

Earlier versions of BMad offered Web Bundles — skills repackaged as Gemini Gems or ChatGPT Custom GPTs, so that planning conversations could happen in a web browser without a local installation. Version 7 removed them in favour of skills, which now run in a much wider range of tools.

If you have stakeholders who do not work in a code editor, the native plugin route is the closest replacement: coding tools with desktop apps, such as the Codex App, install BMad from the plugin marketplace without Node.js. Because every agent saves its documents into the project, the result of a planning conversation is immediately available to the rest of the team.

## Configuration and Customization at a Glance

BMad keeps settings and customizations separate from the installed skill files, so updates never overwrite your changes. You rarely need to edit them by hand: tell the BMad Agent or `bmad-customize` what you want in plain words, and it writes and verifies the change. It still helps to know where things live:

```text
Priority 1 (wins): _bmad/custom/config.user.toml   (your personal overrides, gitignored)
Priority 2:        _bmad/custom/config.toml        (team overrides, committed)
Priority 3:        _bmad/config.toml               (project defaults written by setup)
Priority 4 (base): each module's shipped defaults
```

The same pattern applies to individual skills: a team override in `_bmad/custom/<skill>.toml`, a personal one in `_bmad/custom/<skill>.user.toml`, and cross-skill rules in `_bmad/custom/rules.toml`. Settings that belong to one person — such as the active initiative — live in the personal layer, so they never collide with a teammate's. Chapter 13 covers customization in depth.

## The Project Context

Before leaving the ecosystem overview, one artefact deserves special mention because it influences every agent in every session throughout the project lifecycle: the project context block in your repository's `AGENTS.md`.

`AGENTS.md` is the instruction file that coding agents read before they change a repository. The `bmad-project-context` skill maintains a small, verified block inside it, between `<!-- bmad:context -->` and `<!-- /bmad:context -->` markers. The block holds the rules an agent cannot learn from the code itself: which of several plausible commands is the right one, which areas are off limits, what domain terms mean, which conventions agents keep getting wrong. Everything outside the markers stays yours. If your tool reads a different file, such as `CLAUDE.md`, the skill adds a one-line import instead of duplicating the rules.

Without a project context, agents apply generic defaults. With a well-maintained one, they follow your rules every time, without being reminded — the same rule applied in story 1 is still applied in story 100. The block is deliberately kept small: it records only facts that are expensive to rediscover, and every line is checked against the repository before you approve it.

Run `bmad-project-context` right after setup — for a new project or an existing one — and again whenever an agent repeats a mistake or the repository changes meaningfully. It replaces the `project-context.md` file and the `bmad-generate-project-context` and `bmad-document-project` skills of earlier versions; if your repository still has a `project-context.md`, the skill offers to absorb its useful rules. Chapter 9 covers project context for existing codebases in depth.
