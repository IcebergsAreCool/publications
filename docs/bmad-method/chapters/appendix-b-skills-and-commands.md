# Appendix B: Quick Reference — Skills and Commands

Type a skill's name in chat to run it — prefixed with `/` or `$`, or by name alone, depending on your coding tool. Commands in the terminal sections run in your shell, not in chat.

## The BMad Agent

| In chat | Purpose |
|---|---|
| `/bmad <question>` | Ask anything about BMad or your project; get a recommended next step |
| `/bmad What's next?` | Recommend the next step from your active initiative and existing documents |
| `/bmad setup` | Create or refresh `_bmad/`, confirm module settings, apply updates, offer to remove retired skills, and check for migrations |
| `/bmad status` | Check installed modules and versions |
| `bmad migrate method` | Move version 6 planning files into the version 7 ticket tree (asks for approval first) |
| `bmad migrate tea` | Move customization settings from TEA versions before 4.0 to the current keys |

The BMad Agent also adds and removes modules, gives a tour of what is installed, switches the active initiative, and runs or customizes other skills when you ask in plain language.

## Installation Commands (Terminal)

| Command | Purpose |
|---|---|
| `npx bmad-method` | Interactive install: pick modules and coding tools; always includes `core-tools` |
| `npx bmad-method install -m method,creative -t claude-code,codex -y` | Headless install for scripts and CI |
| `npx bmad-method update` | Update installed modules, then run `/bmad setup` in chat |
| `npx bmad-method status` | Check installed modules and missing dependencies |
| `npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools --skill '*'` | Install Core Tools with the Skills CLI |
| `npx skills add bmad-code-org/BMAD-METHOD/skills/method --skill '*'` | Install the BMad Method with the Skills CLI |
| `npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools#<tag> --skill '*'` | Pin a module to a release tag |
| `npx skills update` | Update Skills CLI installs, then run `/bmad setup` |
| `npx bmad-method@6 install` | Install or update the legacy version 6.12 line |

Optional modules:

| Module | Install command |
|---|---|
| Toolsmith | `npx skills add bmad-code-org/BMAD-METHOD/skills/toolsmith --skill '*'` |
| Founder | `npx skills add bmad-code-org/BMAD-METHOD/skills/founder --skill '*'` |
| Creative | `npx skills add bmad-code-org/BMAD-METHOD/skills/creative --skill '*'` |
| Test Architect (TEA) | `npx skills add bmad-code-org/bmad-method-test-architecture-enterprise --skill '*'` |
| BMad Loop | `uv tool install "bmad-loop[tui] @ git+https://github.com/bmad-code-org/bmad-loop.git"` |
| Game Dev Studio | Version 6.12 only: `npx bmad-method@6 install`, then select Game Dev Studio |

In Claude Code, the plugin route is `/plugin marketplace add bmad-code-org/bmad-plugins`, then `/plugin install bmad-core-tools@bmad` and `/plugin install bmad-method@bmad`.

## Core Tools Skills

| Skill | Purpose | Output |
|---|---|---|
| `bmad` | The BMad Agent: guidance, setup, status, updates, migrations, modules, active initiative | Guidance, or the result of the skill or command it runs |
| `bmad-advanced-elicitation` | Challenge a draft or decision through three independent critique lenses, or named methods such as a pre-mortem or red team | A numbered revision list, revised passages, and a findings report |
| `bmad-review` | Review a diff, branch, file, or document through lenses: adversarial, edge case, verification gap, structure, prose | Triaged findings in one shape; zero findings is valid |
| `bmad-customize` | Turn plain-English customization requests into files under `_bmad/custom/` and verify the merged result | Override, rule, settings, or template-extension files |
| `bmad-brainstorming` | Facilitated divergent ideation with structured techniques | `brainstorm.html` and an optional `brainstorm-<topic>.md` |
| `bmad-deep-recon` | Decision-grade research on external topics or your own repository | A cited `research-<topic>.md`, an optional HTML briefing |
| `bmad-forge-idea` | Stress-test an early idea one question at a time until you act on it or drop it | `forge-report.html` and `forge-<slug>.md` |
| `bmad-facilitate` | Coach, update, and validate documents from template libraries | `<id>-<slug>.md` in its own run folder, optional HTML |
| `bmad-party-mode` | Several agents or personas in one discussion: `session`, `subagent`, or `agent-team` mode | The discussion, optional memory, an optional HTML keepsake |
| `bmad-shard-pro` | Make long documents fast for agents: keep intact, add a contents table, or split losslessly | An index file and verified shards, or a contents table in place |
| `bmad-ingest` | Turn transcripts, threads, voice memos, and long documents into cited notes | The original in `raw/`, the cited note beside it |

## BMad Method Workflow Skills

| Skill | Purpose | Output |
|---|---|---|
| `bmad-project-context` | Set up, adopt, refresh, record pitfalls in, or audit `AGENTS.md` | A reviewed block between `<!-- bmad:context -->` markers in `AGENTS.md` |
| `bmad-build` | Build a change or ticket interactively: plan, implement, verify, review | A build plan with its status, the code and tests, a local commit |
| `bmad-build-auto` | Run one unattended build for an orchestrator or loop | The same as `bmad-build`, with deferred findings in the plan |
| `bmad-code-review` | Review changes with independent parallel reviewers and triage the findings | Dated findings under `## Code Review` in the plan, or a handoff report |
| `bmad-walkthrough` | Guide a human review of a commit, pull request, file, or directory, one chunk at a time | A review narrative and an append-only walkthrough log |
| `bmad-qa-generate-e2e-tests` | Generate API and end-to-end tests for features that already work | Test files in the project's own framework |
| `bmad-retrospective` | Judge a finished epic against its evidence | `epic-<slug>-retrospective.md` with a verdict and action items |

## Building: Routes, Statuses, and Review Depth

| Item | Values |
|---|---|
| **Routes** | **one-shot** for small, simple changes (about 100 lines in up to five files, no approval stop); **full** for everything else, with Checkpoint 1 |
| **Checkpoint 1** | A summary, a risk score, and a link to the plan; approve and continue, approve and stop for a fresh chat, or review the plan first |
| **Plan statuses** | `draft`, `ready-for-dev`, `in-progress`, `blocked` (unattended only), `in-review`, `built`; then `done` or `dropped`, set only through Sofia or directed automation |
| **Review depth** (`bmad-build`) | `none`, `quick` (default), `thorough`, `auto` |
| **Triage outcomes** | **patch** (one clear fix), **defer** (a real bug that existed before this change), **decision needed** (several reasonable fixes); noise is dismissed with a reason |
| **Retrospective verdicts** | `accepted`, `accepted-with-open-items`, `rejected` |

## Skills by Activity

| Activity | Agents and skills |
|---|---|
| **Clarify** | Mary, `bmad-brainstorming`, `bmad-deep-recon`, `bmad-forge-idea`, `bmad-ingest`, and the `brief`, `prfaq`, `opportunity`, and `business-case` templates |
| **Plan** | John (PRDs), Sally (UX), Winston (architecture), Sofia (tickets), through `bmad-facilitate` templates and Sofia's menu |
| **Build and verify** | Amelia, `bmad-build`, `bmad-build-auto`, `bmad-code-review`, `bmad-walkthrough`, `bmad-qa-generate-e2e-tests` |
| **Learn and adjust** | `bmad-retrospective`, then Sofia to close the epic or replan; `bmad-project-context` and `bmad-customize` for lessons |
| **Any time** | `bmad`, `bmad-party-mode`, `bmad-advanced-elicitation`, `bmad-review`, `bmad-shard-pro` |

## Optional Module Skills

| Skill | Module | Purpose |
|---|---|---|
| `bmad-tea` | TEA | Murat and his menu, including the `GATE` release shortcut |
| `bmad-tea-framework` | TEA | Set up a test framework, a CI pipeline, or both (`TF`, `CI`) |
| `bmad-tea-test-design` | TEA | Plan risks, coverage, and NFR evidence (`TD`) |
| `bmad-tea-automate` | TEA | Acceptance scaffolds before coding (red mode, `AT`) or broader coverage of existing code (`TA`) |
| `bmad-tea-test-review` | TEA | Audit and score test quality (`RV`) |
| `bmad-tea-nfr` | TEA | Audit the evidence for non-functional requirements (`NR`) |
| `bmad-tea-trace` | TEA | Map requirements to tests and decide a release gate (`TR`) |
| `bmad-tea-teach-me-testing` | TEA | Learn testing in seven sessions (`TMT`) |
| `bmad-tea-evaluate` | TEA | Build and score a behavioural evaluation of a skill, agent, or AI feature (`EV`) |
| `bmad-creative-agent-director` | Creative | Clio, her templates, and her studio rooms |
| `bmad-founder-agent-advisor` | Founder | Nadia, the business record, and the Pitch Room |
| `bmad-toolsmith` | Toolsmith | Smithy: build, review, migrate, and package skills, agents, and modules |
| `bmad-eval` | Toolsmith | Evaluate skills with baselines, variants, quality rubrics, and trigger benchmarks |

## Key Files and Folders

| Path | What it holds |
|---|---|
| `_bmad/` | Runtime configuration and helper scripts, created by `/bmad setup` |
| `_bmad/custom/` | Team and personal customizations; survives updates. `.user.toml` files are personal |
| `_bmad-output/` | Planning documents and tickets, inside the active initiative folder |
| `_bmad-output/initiative-<slug>/initiative-<slug>.md` | The initiative's envelope |
| `.../tickets/tickets.toml` | The ordered entries of an initiative or an epic |
| `.../tickets/epic-<slug>/epic-<slug>.md` | An epic's envelope |
| `.../story-<slug>.md`, `bug-<slug>.md`, `spike-<slug>.md` | A ticket; the ticket is the spec |
| `.../story-<slug>-plan.md` | A ticket's build plan, which owns its live status |
| `plan-<slug>.md` | The build plan of a change without a ticket |
| `deferred-work.md` | Findings set aside by interactive builds and reviews |
| `AGENTS.md` | Repository conventions and pitfalls, maintained by `bmad-project-context` |

## Retired Version 6 Skills and Their Replacements

`/bmad setup` offers to delete retired skills that are still installed, and moves `_bmad/custom/` files for renamed skills to their new names. A retired name is never reused.

| Version 6 skill | Version 7 replacement |
|---|---|
| `bmad-help` | `bmad`, the BMad Agent (renamed) |
| `bmad-quick-dev`, `bmad-quick-spec`, `bmad-quick-flow` | `bmad-build` (`bmad-quick-dev` renamed) |
| `bmad-dev-auto` | `bmad-build-auto` (renamed) |
| `bmad-checkpoint-preview` | `bmad-walkthrough` (renamed) |
| `bmad-ticket` | `bmad-agent-po`, Sofia (renamed) |
| `bmad-init` | `/bmad setup` |
| `bmad-product-brief`, `bmad-create-product-brief`, `bmad-prfaq` | Mary, with the `brief` and `prfaq` templates through `bmad-facilitate` |
| `bmad-market-research`, `bmad-domain-research`, `bmad-technical-research` | `bmad-deep-recon` |
| `bmad-prd`, `bmad-create-prd`, `bmad-edit-prd`, `bmad-validate-prd` | John, with the `prd`, `prd-epic`, and `prd-program` templates |
| `bmad-ux`, `bmad-create-ux-design` | Sally, with the `ux-system`, `ux-epic`, and `ux-quick` templates |
| `bmad-architecture`, `bmad-create-architecture` | Winston, with the `arch-spine` and `arch-epic` templates |
| `bmad-create-epics-and-stories`, `bmad-create-story`, `bmad-spec` | Sofia: slicing, epic inception, and ticket refinement |
| `bmad-sprint-planning`, `bmad-sprint-status` | The ticket tree; ask Sofia "what's next?" |
| `bmad-check-implementation-readiness` | Sofia's validation and epic inception checks, with Winston's `production-readiness` before launch (Chapter 7) |
| `bmad-dev-story` | `bmad-build` |
| `bmad-correct-course` | Sofia: "this changed, what now" |
| `bmad-document-project`, `bmad-generate-project-context` | `bmad-project-context`, plus `bmad-walkthrough` and `bmad-deep-recon` for understanding code (Chapter 9) |
| `bmad-investigate` | Removed; see Chapter 18 for debugging with bug tickets, spikes, `bmad-deep-recon`, and postmortems |
| `bmad-distillator`, `bmad-index-docs`, `bmad-shard-doc` | `bmad-shard-pro` |
| `bmad-review-adversarial-general`, `bmad-review-edge-case-hunter`, `bmad-review-verification-gap` | The lenses of `bmad-review` |
| `bmad-editorial-review`, `bmad-editorial-review-prose`, `bmad-editorial-review-structure` | The `structure` and `prose` lenses of `bmad-review` |
| `bmad-agent-sm`, `bmad-agent-qa`, `bmad-agent-quick-flow-solo-dev`, `bmad-agent-tech-writer` | See "Retired Agents" in Appendix A |
| Creative Intelligence Suite (`bmad-cis-*`) | The Creative module and Clio (Chapter 16) |
| BMad Builder (`bmad-agent-builder`, `bmad-workflow-builder`, `bmad-module-builder`) | The Toolsmith module and Smithy (Chapter 13) |
| `bmad-eval-runner` | `bmad-eval` (renamed) |
| `bmad-testarch-*` (TEA before 3.0) | `bmad-tea-*` (Chapter 15) |
| Story Automator (a separate version 6 module) | For unattended builds: `bmad-build-auto` and BMad Loop (Chapter 11) |
| Web bundles | Removed; BMad runs inside skill-capable coding tools |
