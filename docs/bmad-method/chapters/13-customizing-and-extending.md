# Chapter 13: Customizing and Extending BMad

BMad's defaults work for most teams most of the time, but every organisation has conventions, tooling integrations, and domain-specific knowledge that the framework cannot anticipate. The full customization hierarchy is laid out here — from the project context file through TOML agent overrides to custom modules built with BMad Builder — with concrete examples for the most valuable patterns.

## Why Customization Matters

BMad ships with sensible defaults — conventions that work for most teams most of the time. But every organization has its own technology standards, coding conventions, security requirements, tooling integrations, and domain-specific knowledge. A framework that cannot adapt to these realities would eventually become friction rather than leverage.

BMad's customization model is built on a single design principle: **your customizations must survive every framework update**. All overrides live in `_bmad/custom/` — a folder that the installer never touches during updates. You customize once, and the framework evolves around you without wiping your work.

There are three distinct surfaces for customization, each with its own scope:

| Surface | Location | Scope |
|---|---|---|
| **Project context** | `_bmad-output/project-context.md` | Conventions applied to all agent sessions for this project |
| **Agent/workflow overrides** | `_bmad/custom/*.toml` | Behavior of specific agents or workflows, team-wide or personal |
| **Central configuration** | `_bmad/custom/config.toml` / `config.user.toml` | Agent roster, install settings, global conventions |

---

## The Project Context File

The most important customization in any BMad project is the `project-context.md` file. As described in Chapter 4, this file acts as the project's constitution — a set of conventions that every agent reads and applies automatically in every session, without being reminded.

**Command:** `bmad-generate-project-context`

This command inspects your existing codebase and the `architecture.md` document to generate a project context file that reflects your actual conventions rather than defaults you have to specify manually. For brownfield projects, it is an essential first step (see Chapter 10).

**What to put in the project context:**

The file should contain the things that an agent would get wrong if it did not know them — not a general documentation page, not a style guide. High-value entries include:

- Technology stack and versions, with critical extension choices (e.g., Quarkus RESTEasy Reactive, not Classic)
- Package and module naming conventions
- Framework-specific idioms that differ from the framework's defaults (e.g., Panache active record over repository pattern)
- Security conventions that must be applied universally (see the example in Chapter 13)
- Test naming patterns and what needs integration tests vs. unit tests
- API response and error format conventions
- Things that must *not* change — stable APIs, contractual commitments, regulatory boundaries

**What not to put in it:**

Keep the project context lean. Every line is loaded in every session for the entire life of the project. A 500-word project context costs half the tokens of a 1,000-word one — multiplied across every session. Document what agents would get wrong; leave out what they would get right.

---

## Customizing Agents with TOML Overrides

BMad v6 introduces a TOML-based customization system for agents and workflows. Every agent and every workflow in BMM, Core, CIS, GDS, and TEA can be customized through override files stored in `_bmad/custom/`. These files survive all framework updates.

### The `bmad-customize` Skill

Rather than hand-authoring TOML directly, use the guided authoring skill:

> **Technical note:** The TOML customization system is resolved by a Python script (`_bmad/scripts/resolve_customization.py`) that BMad ships with every installation. BMad is standardising on `uv run` to execute this script — `uv` provisions the correct Python version automatically, so you do not need to manage Python separately. If you do not have `uv` installed, a plain `python3` (3.11 or later) also works. The script uses only the standard library `tomllib` module, so nothing needs to be `pip install`-ed.

```
bmad-customize
```

This skill walks you through picking the target (which agent or workflow), choosing the right customization surface, authoring the override file, and verifying that the merge landed correctly. For most customization tasks, you describe your intent in plain language and the skill produces the correct TOML.

### What Can Be Customized

> **Important:** All customizations must live in `_bmad/custom/`. The installer never modifies this folder during updates. Customizations outside this folder — edits to files in `_bmad/` directly — will be overwritten by framework updates.

Agent overrides live in `_bmad/custom/bmad-agent-{role}.toml`. They accept the following fields:

**Scalars** (replace the default value):

- `icon` — the emoji or symbol shown when the agent speaks
- `role` — the agent's job title as it introduces itself
- `identity` — the agent's self-description
- `communication_style` — how the agent phrases responses

**Append-only arrays** (extend the default, not replace):

- `principles` — additional rules the agent always follows
- `persistent_facts` — facts the agent always remembers about this project or organization
- `activation_steps_prepend` — steps run before the agent greets you
- `activation_steps_append` — steps run after the greeting

**Menu customization** (merge by trigger code):

- New menu items with custom trigger codes
- Custom workflows accessible from an agent's menu

> **Caution:** `agent.name` and `agent.title` are read-only. They exist in `customize.toml` as source-of-truth identity metadata, but the agent's SKILL.md does not read them at runtime — they are effectively hardcoded. Putting `name = "Bob"` in an override file has no effect. If you genuinely need a differently-named agent, copy the skill folder, rename it, and ship it as a custom skill — or add the agent to the central config roster (covered later in this chapter).

Scalar overrides (icon, role, identity, communication_style) win — so specify only the fields you want to change, and every field you omit is inherited from the layer below. Principles and persistent facts are appended — so you never lose the defaults, only extend them.

### A Concrete Example — Customizing Amelia for Your Stack

This override tells the Developer agent (Amelia) to always use Context7 for library documentation lookups and to search Linear when a story isn't found in the local epics list — two team-wide conventions that apply across every workflow she dispatches:

```toml
# _bmad/custom/bmad-agent-dev.toml
[agent]
persistent_facts = [
 "For any library documentation lookup (Quarkus, Angular, etc.), call the Context7 MCP tool before relying on training-data knowledge. Up-to-date docs trump memorized APIs.",
 "When a story reference is not found in the local epics folder, search Linear via the Linear MCP tool using the story ID or title before asking the user to clarify."
]
```

Two sentences. Applied to every workflow Amelia dispatches — `dev-story`, `quick-dev`, `create-story`, `code-review` — with no per-workflow duplication and no source file edits. This is the highest-impact customization pattern: shape an agent, and every workflow it owns inherits the behavior.

### Workflow-Level Overrides

Workflows (skills that drive multi-step processes like `bmad-product-brief`) share the same override mechanism as agents — the same three-layer model, the same merge rules — but their customizable surface lives under `[workflow]` instead of `[agent]`. A workflow override is scoped to a single workflow: it does not affect the agent that dispatches it when running other workflows.

Workflow overrides are useful when a rule should apply only in a specific context:

```toml
# _bmad/custom/bmad-product-brief.toml
[workflow]
persistent_facts = [
 "Always include a 'Regulatory Review' section when the domain involves healthcare, finance, or children's data."
]
```

This adds the regulatory review requirement only when Mary is running the product brief workflow — not during brainstorming, research, or any other session.

---

## Expanding BMad for Your Organization — Six Recipes

The official documentation defines six composable patterns for enterprise-level customization. These can be applied independently or combined.

**Recipe 1 — Shape an agent across every workflow it dispatches**

The highest-impact pattern. Customizing an agent affects all workflows it owns. Use for tool integrations, org-wide conventions, and external system integrations that should apply universally.

*Example:* Amelia always uses Context7 for docs and Linear for story lookup.

**Recipe 2 — Inject persistent facts into a workflow**

Add domain-specific knowledge or org-specific rules that a workflow should always remember. Use when a rule applies only during a specific activity, not universally.

*Example:* The product brief workflow always includes a regulatory review section for healthcare domains.

**Recipe 3 — Publish outputs automatically on workflow completion**

Configure a workflow's `on_complete` hook to push its output to an external system — Confluence, Jira, Notion, a shared S3 bucket — without manual copy-paste.

*Example:* When `bmad-prd` completes, the PRD is automatically published to the team's Confluence space.

**Recipe 4 — Swap in custom output templates**

Replace a workflow's default output template with an organization-specific one. Use when your team's document standards differ from BMad's defaults.

*Example:* The architecture document uses your organization's standard template with required sections for compliance certification.

**Recipe 5 — Configure the central agent roster and install settings**

Edit `_bmad/custom/config.toml` to control the agent roster that Party Mode and other multi-agent workflows use, pin module versions, and enforce team-wide install settings.

*Example:* Override install settings so every developer on the team gets the same module configuration regardless of what they answer during the interactive installer.

**Recipe 6 — Advanced integration patterns**

Configure on-demand knowledge sources, MCP tool integrations, and external system handoffs at the workflow level. These patterns appear wherever a workflow's `customize.toml` exposes them.

*Example:* The architecture workflow loads your organization's internal API catalogue from an MCP server before generating the architecture document, ensuring all internal services are referenced correctly.

All six recipes compose. A realistic enterprise override for a regulated domain might combine persistent facts (Recipe 2), Confluence publishing (Recipe 3), a compliance template (Recipe 4), and a pinned agent roster (Recipe 5) — each in its appropriate file, all applying in parallel.

---

## Building Custom Modules with BMad Builder

The BMad Builder (BMB) module is the framework for creating entirely new agents, workflows, and modules that follow BMad's architecture. This is how the official modules — TEA, BMGD, CIS — were built. It is also how organizations can encode specialized processes as reusable, shareable BMad modules.

Use BMad Builder when your customization needs go beyond what TOML overrides can express — when you need entirely new agents with new personas and new workflow logic, or when you want to package your organizational conventions into a module that can be installed across multiple projects and teams.

**Documentation:** `bmad-builder-docs.bmad-method.org/`

Common use cases:

- A compliance module that adds a GDPR review agent and a data processing agreement workflow
- A DevOps module that adds a release engineer agent with deployment, monitoring, and rollback workflows
- A domain-specific module that encodes your industry's architecture patterns and regulatory requirements as first-class BMad agents
- An internal tooling module that integrates with your organization's specific issue tracker, documentation system, and CI/CD platform

Custom modules install alongside official modules and integrate with `bmad-help`, Party Mode, and all other cross-cutting framework features automatically.

---

## Managing Large Documents

For projects where individual documents (PRDs, architecture documents, GDDs) grow very large, BMad provides two mechanisms to keep context window usage manageable.

**The `bmad-distillator`** (preferred) performs lossless LLM-optimized compression on a document — converting prose to dense bullet format while preserving all information. Compression ratios of 3:1 to 4:1 are typical. The distilled version is what agents load in sessions; the original is preserved for human reading.

**Document sharding** (`bmad-shard-doc`) splits a large markdown document into organized section files based on level-2 headings, with an auto-generated `index.md`. Each workflow then loads only the section relevant to its current task rather than the full document.

> **Deprecation note:** Sharding is officially no longer recommended. The official docs state that improved context handling will soon make it unnecessary. Prefer `bmad-distillator`; treat sharding as a legacy escape hatch only.

See Chapter 20 for the full token management guide, including when to reach for each of these tools.



## Two Customization Surfaces

BMad's customization is organised into two distinct surfaces, and understanding the difference is the key to choosing the right tool for each change.

**Per-skill customization** controls the deep behaviour of a single agent or workflow — its persona, its menu items, its persistent facts, its activation hooks. Each customizable skill ships a `customize.toml` file that defines its complete customization surface.

**Central configuration** controls cross-cutting state — the install answers and the agent roster that shared skills like `bmad-party-mode`, `bmad-retrospective`, and `bmad-advanced-elicitation` consume. This lives in `config.toml` files at the project root.

These are separate systems with separate override files. A change to how the PM agent greets you is per-skill. A change to rebrand the PM agent across the whole roster is central config.

### The Per-Skill Three-Layer Model

Per-skill customization resolves through three layers, from highest priority to lowest:

```text
Priority 1 (wins): _bmad/custom/{skill-name}.user.toml   (personal, gitignored)
Priority 2:        _bmad/custom/{skill-name}.toml         (team/org, committed)
Priority 3 (base): the skill's own customize.toml         (shipped defaults)
```

**The shipped `customize.toml`** defines every field you can override for that skill. You never edit it — it is overwritten on every update. Instead, you create sparse override files in `_bmad/custom/` containing only the fields you want to change.

> **Warning:** Override files must be *sparse* — include only the fields you are changing. Copying the entire `customize.toml` into an override file is actively harmful: the next framework update ships new defaults, but your full copy locks in the old values, silently drifting you out of sync with every release. Trim every override down to just the deltas.

**Team overrides** (`{skill-name}.toml`) are committed to git and apply to everyone. **Personal overrides** (`{skill-name}.user.toml`) are gitignored and apply only to the individual developer. The `_bmad/custom/` folder starts empty — files appear only when someone actively customizes.

### The Central-Config Four-Layer Model

Central configuration resolves through four layers:

```text
Priority 1 (wins): _bmad/custom/config.user.toml   (personal overrides, gitignored)
Priority 2:        _bmad/custom/config.toml         (team overrides, committed)
Priority 3:        _bmad/config.user.toml           (installer-written, user scope)
Priority 4 (base): _bmad/config.toml                (installer-written, team scope)
```

The two installer-written files (`_bmad/config.toml` and `_bmad/config.user.toml`) are **regenerated on every install** — treat them as read-only outputs. To change an install answer durably, either re-run the installer or shadow the value in `_bmad/custom/config.toml`. The two files under `_bmad/custom/` are never touched by the installer — they are the correct surface for custom agents, roster overrides, and team-enforced settings.

### When to Use Which Surface

| Need | Surface |
|---|---|
| Add MCP tool calls to every dev workflow | Per-skill: `_bmad/custom/bmad-agent-dev.toml` `persistent_facts` |
| Add a menu item to an agent | Per-skill: `_bmad/custom/bmad-agent-{role}.toml` `[[agent.menu]]` |
| Swap a workflow's output template | Per-skill: `_bmad/custom/{workflow}.toml` scalar override |
| Rebrand an agent's public descriptor | Central: `_bmad/custom/config.toml` `[agents.<code>]` |
| Add a custom or fictional agent to the roster | Central: `_bmad/custom/config.*.toml` new `[agents.<code>]` |
| Pin team-enforced install settings | Central: `_bmad/custom/config.toml` `[modules.<code>]` |

Note that neither surface is the same thing as the **project context file** (`project-context.md`). The two customization surfaces configure *how* agents behave; the project context configures *what* agents know about your specific project. The project context is a Markdown document loaded as context, not a TOML override — it is covered in its own section in Chapter 4.

## Writing Effective Agent Overrides

The most impactful type of team override is `persistent_facts` — facts that an agent should always remember about your organization's environment. Here are patterns that consistently provide high value:

**External tool integrations:**
```toml
[agent]
persistent_facts = [
 "For any Quarkus extension question, use the Context7 MCP tool to fetch current documentation before answering. Quarkus extension APIs change frequently.",
 "When referencing Angular version-specific features, use Context7 to verify the feature exists in Angular 17+.",
 "All stories reference Linear tickets. When a story ID is mentioned, search Linear via MCP to get the current ticket status and any comments."
]
```

**Organizational constraints:**
```toml
[agent]
persistent_facts = [
 "All code must run on Java 21 LTS only. Do not suggest preview features or features from later Java versions.",
 "The production environment uses Kubernetes 1.29 on AWS EKS. AWS-specific services (RDS, S3, SQS) are available. GCP and Azure services are not.",
 "All database changes require a Flyway migration script. No schema changes may be applied manually or via Hibernate auto-DDL."
]
```

**Security requirements:**
```toml
[agent]
persistent_facts = [
 "This system processes GDPR-regulated personal data. Any code that stores, transmits, or processes personal data must be flagged for privacy review in the code review.",
 "All secret values must be retrieved from Vault at runtime. Hard-coded secrets in any file (including test files and configuration) are a blocking code review finding."
]
```

Notice that each fact is actionable — it tells the agent what to *do* differently, not just what to *know*. A fact that says "we use Quarkus" is less useful than a fact that says "for Quarkus questions, use Context7."

## Building a Team Onboarding Module

One of the most valuable applications of BMad Builder is creating an organization-specific onboarding module — a set of agents and workflows designed to bring new team members up to speed with your specific development environment.

A typical team onboarding module includes:

**The Repository Tour agent:** A guided walkthrough of the repository structure, explaining the purpose of each major directory, the key files, and the conventions in use. This agent reads the actual repository structure and generates explanations specific to what it finds, rather than providing generic descriptions.

**The "Why did we do this?" agent:** An agent that accepts a code file or architectural component and explains the decisions behind its current state, drawing on the `architecture.md` decision sections and the project context file. This directly addresses the most common new-developer question.

**The Environment Setup workflow:** A step-by-step guided setup process that installs required tools, configures IDE settings, sets up required credentials and access, and validates that the development environment is correctly configured.

**The First Contribution workflow:** A guided process for making a developer's first contribution to the project — from identifying an appropriate starter story through submission and review — with extra scaffolding and explanation at each step.

Building this as a BMad module means it is installable with a single command (`npx bmad-method install --custom-source...`) and integrates seamlessly with `bmad-help`, which becomes aware of the onboarding workflows immediately after installation.

## Module Distribution and the Marketplace

The BMad ecosystem supports community module distribution, which allows teams to share modules they have built with the broader community and to install community-built modules into their projects.

The official module registry is accessible through the installer. Community modules appear alongside official modules in the installer's module selection prompt, with clear labelling to distinguish community contributions from official BMad modules.

For organizations that want to share modules within their company but not publicly, the installer supports private module sources via the `--custom-source` flag:

```bash
npx bmad-method install --custom-source https://github.com/your-org/your-bmad-modules
```

This command installs modules from a private GitHub repository (or any npm-compatible registry), allowing internal sharing without public distribution.

For public sharing, community modules are curated in the official **`bmad-plugins-marketplace`** GitHub repository. Modules accepted into the marketplace appear in the installer's module selection prompt alongside the official modules, clearly labelled as community contributions, and are pinned to approved commits — so a marketplace module cannot silently change underneath you between installs. Combined with team overrides, this enables organizations to maintain a consistent BMad configuration across all projects and teams.

The practical implication: if your organization has developed a compliance review module, a DevOps deployment workflow, or domain-specific agents, those can be shared internally as a private module and updated centrally — without requiring each project to manually synchronize configuration changes.
