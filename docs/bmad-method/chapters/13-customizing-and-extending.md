# Chapter 13: Customizing and Extending BMad

BMad's defaults work for most teams most of the time, but every organization has conventions, tools, and domain knowledge that a framework cannot anticipate. This chapter covers the whole customization surface — agent behavior, workflow settings, cross-skill rules, document templates, and central configuration — and then the step beyond customization: building your own skills, agents, and modules with Toolsmith.

## Why Customization Matters

Every organization has its own technology standards, coding conventions, security requirements, tool integrations, and domain vocabulary. A framework that cannot adapt to them eventually becomes friction rather than leverage.

BMad's customization model rests on one design principle: **your customizations must survive every update.** All of them live under `_bmad/custom/`, beside BMad's defaults, and you never edit an installed skill file. Updates replace the skills; they never touch your folder. You customize once, and the framework evolves around you.

A second principle follows from the first: **override files stay sparse.** You write only the settings you intentionally change. Copying a skill's whole default configuration into your folder would freeze its old defaults and shut out every improvement that ships later.

## Start in Plain English

You do not need to know which file owns a setting, or write TOML by hand. Describe what you want to the `bmad-customize` skill — or to the BMad Agent, which routes such requests to it:

```text
/bmad-customize For the whole team: bmad-build always reviews thoroughly, and checks our API compatibility rules in docs/api-compatibility.md whenever it changes an endpoint.
```

```text
/bmad-customize Add a Data protection section to every PRD, for the whole team.
```

```text
Hey BMad, make Mary always include a one-line risk summary when she writes a brief — just for me.
```

`bmad-customize` inspects the installed skill's own options rather than guessing, chooses the right override file or template, shows you the proposed change before writing anything, and verifies afterward that the merged configuration contains your edit. To see what can be changed on a particular agent or skill, ask: "What can I customize on Winston?"

## What You Can Customize

| What you want to change | Examples |
|---|---|
| **An agent's behavior** | Role focus, communication style, principles, standing facts, startup steps, custom shortcuts |
| **A workflow's settings** | `bmad-build` review depth, a completion step after every run, `bmad-facilitate` defaults |
| **Rules across many skills** | Standing context or completion steps for every skill whose name matches a pattern |
| **Central and module settings** | Output folder, external sources and destinations, module settings |
| **A document's structure or look** | A required PRD section, a default facilitation mode, HTML view preferences |
| **Discussion casts** | Custom personas and saved parties (Chapter 12) |

### Team or Personal

Every customization applies either to the whole team or to you alone. Team overrides live in committed files — `_bmad/custom/<skill>.toml`, `_bmad/custom/facilitate-templates/` — so everyone who pulls the repository inherits them. Personal overrides live in gitignored files — `_bmad/custom/<skill>.user.toml`, `_bmad/custom/config.user.toml` — and layer on top of the team's defaults: your tone, your extra template libraries, your writing voice guide.

When `bmad-customize` writes an override, tell it which scope you mean. To undo a customization, ask it to remove the change, or delete the file.

---

## Customizing Agents

Each named agent has a fixed name and domain, so "ask Winston" always means the same thing. Everything else about how an agent works can be adjusted:

- Its role focus, communication style, principles, or icon
- **Persistent facts** — standing context, inline or from files, loaded in every session with that agent
- Startup steps that run before or after the agent greets you
- Custom shortcuts that launch one of your own skills or a saved prompt — a `COMPLIANCE` shortcut on John, say

A change to an agent applies whenever that agent is active; a change to a workflow applies only to that workflow. If you are not sure which fits, ask `bmad-customize`; it explains the trade-off and recommends the cleaner one.

### Writing Effective Persistent Facts

The most valuable team overrides are persistent facts: what an agent should always remember about your environment. For a Quarkus and Angular shop, `bmad-customize` might write this to `_bmad/custom/bmad-agent-dev.toml`:

```toml
[agent]
persistent_facts = [
  "For any Quarkus extension question, fetch current documentation through the Context7 MCP tool before answering; extension APIs change between releases.",
  "When a ticket reference is missing from the local ticket tree, search Linear through the Linear MCP tool before asking the user.",
  "Production runs on Kubernetes on AWS EKS. AWS services (RDS, S3, SQS) are available; GCP and Azure services are not.",
  "All secrets come from Vault at runtime. A hard-coded secret in any file, including tests and configuration, is a blocking review finding.",
  "This system processes personal data under the GDPR. Flag any code that stores, transmits, or logs personal data for privacy review.",
]
```

Notice that every fact is actionable: it tells the agent what to *do* differently, not merely what to *know*. "We use Quarkus" changes nothing; the agent can see that. "For Quarkus questions, fetch current documentation first" changes behavior.

### Agent Facts, `AGENTS.md`, or Rules?

Three places can hold a standing instruction, and choosing the right one keeps each of them small:

| Put it in | When the instruction | Example |
|---|---|---|
| **`AGENTS.md`** (via `bmad-project-context`) | Is about this repository and applies to any coding agent, BMad or not | "Run integration tests with `./mvnw verify -Pit`" |
| **An agent's persistent facts** | Is about how one BMad agent should work, across repositories | "Amelia looks up library docs through Context7 first" |
| **A workflow override** | Applies to one skill's runs | "`bmad-build` reviews thoroughly" |
| **A cross-skill rule** | Applies to every skill matching a pattern | "Every `bmad-*` skill reads `docs/api-standards.md`" |

Repository facts belong in `AGENTS.md` because every coding tool loads it, including the plain chat sessions BMad never sees. Facts about *your organization's* tools and policies belong on the agents, because they hold across every repository the team works in.

## Customizing Workflows

Workflow skills expose their own settings beside the standing context, startup steps, and completion hooks every workflow shares. A few that teams change most often:

- **`bmad-build`** — the default review depth, the default route, the review lenses, a completion step after every build.
- **`bmad-code-review`** — non-interactive mode for CI, read-only handoff mode, extra lenses.
- **`bmad-agent-po`** — when stories publish to the tracker, the team's own slicing conventions.
- **`bmad-facilitate`** — the default mode for every document, editorial standards, external sources and handoffs.

For example, raising the team's default review depth and adding a security lens to the thorough review produces a small file at `_bmad/custom/bmad-build.toml`:

```toml
[workflow]
review = "thorough"

[[workflow.thorough_lenses]]
id = "security"
name = "Security Reviewer"
instruction = """
Review the diff for injection, broken access control, secrets in code or logs,
and personal data written to logs. Cite file and line for every finding.
"""
```

The lenses are a keyed list: an entry with a new `id` is added beside the four shipped lenses, and an entry reusing a shipped `id` replaces that lens. That is how every keyed list in BMad merges, and it is why overrides can stay sparse.

### Rules Across Many Skills

When an instruction applies to many skills, a **cross-skill rule** in `_bmad/custom/rules.toml` targets them by name pattern instead of repeating it in every file:

```toml
[[rules]]
id = "team-workflow-standards"
match = "bmad-*"

[rules.workflow]
persistent_facts = ["file:{project-root}/docs/api-standards.md"]
on_complete = "Append a one-line outcome summary to {project-root}/docs/run-log.md"

[[rules]]
id = "agent-date-format"
match = "bmad-agent-*"

[rules.agent]
persistent_facts = ["Always format dates as ISO 8601 (YYYY-MM-DD)."]
```

A key that a matched skill does not declare is skipped cleanly, so one rule can safely target skills with different options. Personal rules use the same format in `_bmad/custom/rules.user.toml`. Write file paths from `{project-root}`, so the instruction works from any subdirectory.

---

## Customizing Documents: Facilitation Templates

Every structured document — Mary's briefs and PRFAQs, John's PRDs, Sally's UX designs, Winston's architecture, and Nadia's and Clio's documents in the Founder and Creative modules — is produced by one shared engine, `bmad-facilitate`, working from one markdown template per document type. To change how an agent coaches a document, you change its template, never a skill.

### A Template Is Coaching Instructions

A template's headings give the document its shape. Its HTML comments tell the agent how to coach the conversation:

| Comment | What it controls |
|---|---|
| `purpose`, `stance` | What the document is for, and how the coach behaves — "a challenge, not a write-up" |
| `inputs` | Facts only the user knows, so the coach asks instead of guessing |
| `writing`, `done when` | Writing rules, and the test that ends questioning |
| Section comments | Where the section goes, what to ask, when to push back, whether it is required |

Readers never see the comments. They have a conversation, and the comments shape every question and every review check.

### Three Ways to Change a Document

| You want | Approach | Do updates to the original still arrive? |
|---|---|---|
| The shipped document plus your rules | **Extension:** a file with `extends: prd` holding only your additions | Yes |
| The same document rebuilt for everyone in the project | **Replacement:** a copy keeping the id (`template: prd`) | No |
| A separate document beside the original | **New template:** its own id, such as `template: prd-billing` | No |

Start with an extension. Copy only when your changes outgrow one, because a copy stops receiving improvements.

Suppose the company behind the user management service wants every PRD to cover data protection, and every key result to use a metric someone actually tracks. Ask `bmad-customize`, and it previews an extension like this before saving it to `_bmad/custom/facilitate-templates/prd-acme.md`:

```markdown
---
extends: prd
---

## Data protection
<!-- After Scope and non-goals. Ask which personal data the product stores, why, for how long, and who may see it. Ask who the data protection officer is for this launch. Push back on "we'll check with legal later": a PRD without retention answers is not ready. -->

## OKRs
<!-- Adds to the template's OKRs. Every key result uses a metric from `docs/metrics-catalog.md` and names the owner it lists; read the catalog before asking. A metric the catalog lacks becomes an open question for its owner, never an invented definition. -->
```

The first comment introduces a new, required section and places it. The second reuses an existing heading and begins with "Adds to," which keeps John's own coaching and adds the company's rule; "Replaces the template's OKRs" would use the company rule alone. Commit the file, and every PRD the team writes from then on includes both.

When a rule seems to be ignored, ask `bmad-customize` to **show the merged template**. It prints the base template combined with every matching extension, exactly as the next run will read it. Whatever is not in the merged template never reaches the coach.

### Settings for Every Document

Some settings apply across all facilitated documents and are set on `bmad-facilitate` rather than in a template: the default mode (`freeform`, `step-by-step`, or `fast`), editorial standards such as a voice-and-tone guide, where to look up external context during a session, where to publish finished documents, visuals, HTML view defaults, and a personal voice guide. A project-wide brand for HTML output is set once during `bmad setup`, through the `design_system` setting.

Templates are searched in order — your project's `_bmad/custom/facilitate-templates/`, any extra libraries you configure (a shared folder or a Git repository), libraries passed by the invoking agent, and finally each module's shipped templates — and for each template id, the first match wins.

---

## Configuration: How the Layers Work

You rarely need to read these files, but knowing how they layer explains why a setting does or does not take effect.

### Central Configuration

Project-wide settings — the output folder, module setup answers, shared integrations — merge across four layers, the higher winning:

```text
1 (wins)  _bmad/custom/config.user.toml    personal overrides, gitignored
2         _bmad/custom/config.toml         team overrides, committed
3         _bmad/config.toml                setup-owned project defaults, committed
4 (base)  each module's shipped defaults
```

`bmad setup` writes layer 3; `bmad-customize` writes layers 1 and 2 and never edits `_bmad/config.toml`. Settings you will meet:

| Setting | Scope | Controls |
|---|---|---|
| `core.output_folder` | Team | Where initiatives, epics, `backlog/`, and documents live (default `_bmad-output`) |
| `core.active_initiative` | Personal | The initiative, standalone epic, or child initiative you are working in |
| `modules.method.repo_topology` | Team | `monorepo` or `polyrepo` |
| `modules.core-tools.design_system` | Team | Brand guide or token files for HTML output |
| `core.standalone` | Team or personal | Ignore any outer workspace `_bmad/` and use only this repository's |

In a multi-repository workspace, a repository can inherit an outer workspace's `_bmad/` as well. The repository's layers then stack above the workspace's — seven layers in all, with personal overrides at the top — so a team can set defaults once for the workspace and still override per repository. `core.standalone = true` switches the inheritance off.

### Per-Skill Overrides

Each customizable skill ships its defaults in a `customize.toml` inside its installed folder. Your overrides merge on top in five layers:

```text
1 (wins)  _bmad/custom/<skill>.user.toml   personal skill overrides
2         _bmad/custom/rules.user.toml     personal cross-skill rules
3         _bmad/custom/<skill>.toml        team skill overrides
4         _bmad/custom/rules.toml          team cross-skill rules
5 (base)  <skill>/customize.toml           shipped defaults
```

Values merge by shape:

| Value | Merge behavior |
|---|---|
| Scalar — text, number, boolean | The higher layer replaces the lower |
| Table | Merges key by key |
| List of tables with a `code` or `id` | Matching entries replace in place; new entries append |
| Any other list | Appends: defaults, then team, then personal |

Two boundaries apply. An override cannot delete an item from a base list; to silence a keyed shortcut, override it by its code with a no-op instruction. And an agent's name and title stay fixed; a new named persona belongs in a custom agent skill or a party cast.

### Knowledge Sources and Artifact Destinations

Version 7 is introducing central declarations for external integrations, split by direction. **Knowledge sources** say where existing context lives — a Confluence space, a Notion workspace, a sibling repository — so skills can read it. **Artifact destinations** say where finished documents should be published. Local files always remain the source of truth; destinations are one-way copies, and each defaults to asking before it writes anything. At the time of writing, the schema is in place and bundled skills are adopting it gradually; until they do, publishing is configured on `bmad-facilitate` directly, as in the recipes below.

---

## Team Recipes

When you roll BMad out to a team, each of these is one request to `bmad-customize`, saved under `_bmad/custom/` and inherited on the next `git pull`.

**Standardize tools for all development work.** Put the rule on Amelia, and every workflow she runs follows it: "For the whole team on Amelia: always look up library documentation through our Context7 tool before relying on memory."

**Load an organization-wide guide for every document.** Put it on `bmad-facilitate`: "Load `docs/enterprise/publishing-conventions.md` as standing context on every document run."

**Require a section in one document type.** An extension, as shown above: "Every product brief needs a Compliance section after Scope, with the owner, target release, and security review status."

**Publish finished documents.** A completion rule on `bmad-facilitate`: "After finalizing a document, publish it to Confluence space PRODUCT under Planning with our Atlassian tool, share the link, and ask whether to open a Jira epic. If the tool fails, print the local path."

**Apply your brand.** Point `design_system` at your brand guide during `bmad setup`; every HTML view inherits it.

**Share a discussion cast.** Ask party mode to create and save a team party, such as a launch review board (Chapter 12).

**Pin shared settings.** Put the team's output folder in `_bmad/custom/config.toml`, and keep personal settings such as the active initiative out of committed files.

**Add editorial standards.** Add your voice-and-tone guide to `bmad-facilitate`'s document standards, with specific rules such as ISO 8601 dates, on top of its own structure and prose review.

---

## Extending BMad with Toolsmith

Customization adjusts what BMad already does. When you need something BMad does not do at all — a release-notes generator, a contract reviewer, an onboarding companion — you build it. **Toolsmith** is the module for that. It replaces version 6's BMad Builder, and it is optional:

```bash
npx skills add bmad-code-org/BMAD-METHOD/skills/toolsmith --skill '*'
```

Then run `bmad setup toolsmith`. It installs **Smithy** (`bmad-toolsmith`), who builds skills, agents, templates, and modules through conversation, and **`bmad-eval`**, which measures whether they work.

A skill is a folder with a `SKILL.md` file: your coding tool reads its short description to decide when to load it, then follows its instructions. Everything Smithy builds uses the open Agent Skills format, so it works across compatible tools — and the Founder and Creative modules are built on exactly the same structure.

### What Smithy Builds

| Shape | What you get | Fits when |
|---|---|---|
| Plain skill | A `SKILL.md` with optional reference files loaded only when needed | One job, done well, on request — most needs, including multi-step workflows |
| Agent with capabilities | A named persona with several related jobs | Someone works with it across many turns |
| Memory agent | An agent with a persistent memory folder | Session thirty should behave meaningfully differently from session one |
| Script-backed utility | A thin `SKILL.md` around tested Python scripts | Most of the work has one deterministic right answer |
| Document template | A template run by `bmad-facilitate` | A person talks through a topic and produces a structured document |

You do not choose the shape up front. Describe the job, and Smithy proposes one. Every build follows the same five stages: **discovery** (he asks only for what is missing), an **execution plan** you approve before anything is written, the **build** (tried on a real example when you have one), a **review** with automated checks and review lenses, and a **hand-off** with validation and an offer to test that the skill loads on the right prompts. He coaches by default; tell him you are in a hurry, and he confirms one plan and lists his judgment calls at the end.

```text
/bmad-toolsmith Build a skill that turns merged pull requests since the last tag into customer-facing release notes.
```

If you are not sure how to describe the job, Smithy can read your recent session logs, find the requests you keep making and the corrections you keep giving, and propose a skill that already contains those lessons. He also works on existing skills — editing, reviewing, converting a prompt written for another tool, or bringing a version 6 BMad Builder module forward to the current format.

### Modules and Distribution

A **module** is a set of related skills plus a small record — a `bmod.toml` manifest — that tells the BMad Agent how to set them up, recommend them, and check them for updates. Registering a skill as a module gives you setup questions asked once and shared by every member, recommendations from the BMad Agent, update checks against the source repository, declared dependencies, clean handling of renamed or retired skills, and a roster that puts your agents into party mode.

Distribution needs no publishing portal. Ask Smithy to package your skills, push them to a Git repository with the skill folders under `skills/`, and anyone can install them:

```bash
npx skills add your-org/bmad-modules/skills/onboarding --skill '*'
```

Any Git URL works, including private repositories your team can reach, local folders, pinned tags (`owner/repo#v1.2.0`), and branches. The BMad Agent checks the module's source for newer releases, the same way it checks the official modules. Public repositories installed through the Skills CLI also appear on skills.sh.

### Measuring Whether a Skill Works

`bmad-eval` runs a skill through your own coding tool in a clean, temporary workspace and reports what came back. It has five modes:

| Mode | Question it answers |
|---|---|
| Baseline | Does the skill beat the bare model on the same input? |
| Variant | Does a section earn its place, or does a stripped or earlier version do as well? |
| Quality | Does the output meet each case's rubric? |
| Trigger | Does the description load the skill when it should, and stay quiet otherwise? |
| Matrix | With every installed skill staged together, does each prompt load the intended one? |

The baseline mode carries an uncomfortable but valuable rule: if the bare model matches your skill on real inputs, retire the skill rather than patching it. Base models improve with every release, so re-running baselines from time to time keeps your catalog lean. Three runs per case is the minimum for a settled result, and rubric checks should be falsifiable — "`release-notes.md` exists" passes on an empty file; "`release-notes.md` names the three merged features" verifies something. Note that evals run unattended with permission prompts turned off, and are not sandboxed unless your runner command wraps the coding tool in a sandbox.

### Example: A Team Onboarding Module

One of the most useful things to build is an onboarding module for your own development environment. For the team behind the user management service, it might hold:

- **A "why is it like this?" agent** that takes a file or component and explains the decisions behind it, reading the architecture spine, the decision records, and the Git history — the question new developers ask most.
- **An environment setup workflow** that installs the required tools, checks access to Keycloak, Vault, and the container registry, and validates that the local environment can run the integration tests.
- **A first-contribution workflow** that finds a suitable small change in the backlog, walks the new developer through building it with `bmad-build`, and explains each step along the way.

Packaged as a module in an internal Git repository, it installs with one command, the BMad Agent recommends it to anyone who asks how to get started, and updates reach every project from one place.

## Managing Large Documents

Long documents — a large PRD, an imported legacy specification, a vendor manual — are slow and unreliable for agents to read whole. `bmad-shard-pro` handles them without rewriting a word: past about 50 KB, it recommends either splitting the document losslessly into small, clearly named files with an index, or adding a contents list with line ranges when it must stay one file. Chapter 17 covers it in more detail.
