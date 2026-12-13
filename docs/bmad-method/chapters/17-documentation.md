# Chapter 17: Documentation — Writing, Reviewing, and Maintaining Docs After Paige

Documentation fails for structural reasons that goodwill cannot fix. It is written too late, by people with the wrong expertise, against no quality standard, and with nothing that notices when it drifts from reality. The first edition answered with Paige, the Technical Writer agent. Version 7 has no technical writer. This chapter explains what replaced her, how to write, review, and maintain documentation with the tools that exist now, and why version 7 deliberately documents less for agents than version 6 did.

## What Happened to Paige

Paige (`bmad-agent-tech-writer`) was retired in BMad v6.11, in August 2026. The changelog announced that her replacement would join later as an optional installable agent. As of v7.2.1, that agent has not shipped; it is not among the official modules.

Her capabilities did not vanish. Version 7 spreads them across tools that every module already uses:

| Paige's trigger (first edition) | What does the job in version 7 |
|---|---|
| `DP` — Document the project | No upfront documentation pass. `bmad-project-context` writes the short `AGENTS.md` block agents need; `bmad-walkthrough` and `bmad-deep-recon` help people learn the code (Chapter 9) |
| `WD` — Write a document | `bmad-facilitate` with a shipped template, or a template you write for your own document types |
| `US` — Update standards | `doc_standards` in `bmad-facilitate`, and the style guide and reader type of `bmad-review`'s editorial lenses |
| `MG` — Generate a Mermaid diagram | Templates name the diagram each section needs; `bmad-facilitate` draws them; Clio's `VISUAL` for explainer graphics |
| `VD` — Validate a document | `bmad-facilitate` Validate mode (read-only); `bmad-review` with the structure and prose lenses; Winston's read-only architecture validation |
| `EC` — Explain a concept | `bmad-walkthrough` for a change; `bmad-deep-recon` for a cited answer about code or a topic; the BMad Agent for questions about BMad itself |

Two more tools cover problems Paige never handled: `bmad-shard-pro` makes long documents cheap and reliable for agents to read, and `bmad-ingest` turns transcripts and threads into cited notes.

---

## Why Documentation Still Fails

The four failure modes from the first edition have not changed, and they are still the best way to see what each tool is for.

**Failure mode 1: Documentation is written after the fact.** When documentation is written after implementation, the writer reconstructs the system from code and memory. The decisions that seemed obvious during implementation are not obvious six months later, and the reasons behind unusual choices are lost.

Version 7's answer is that much of what used to be written afterwards is now written *during* the work, because the work needs it. The ticket is the spec. Winston's decision records keep the options and consequences of each choice. The build plan records what was built and how it was verified. The retrospective records what the epic taught. The reasoning survives because it was written down before the code existed.

**Failure mode 2: Documentation drifts from reality.** Code changes and documentation does not. For documentation that agents read, version 7 has real drift detection. `bmad-project-context` refreshes and audits the `AGENTS.md` block against the code, and `bmad-shard-pro` can check sharded documents in CI. For documentation that people read, there is no automatic drift detector. The defense is a habit: validate the affected documents when an epic closes (see the maintenance section below).

**Failure mode 3: Documentation is written by people with the wrong expertise.** Developers who understand the code often cannot write for people who do not. Writers who produce clear prose often do not understand the system. Facilitated documents solve this by splitting the work. The person who knows the system answers the questions, and the template supplies the structure, the standard, and the questions a good technical writer would ask.

**Failure mode 4: Documentation has no quality gate.** Code has review. Documentation is usually written, committed, and never reviewed for structure or clarity. The editorial lenses of `bmad-review` give documentation the same kind of independent review that code gets.

---

## Less Documentation for Agents, on Purpose

The biggest change is the one that surprises version 6 users most. Paige's `DP` trigger scanned the codebase and wrote a full set of documentation in `docs/` before any new work began. Version 7 drops that pass on purpose.

The reasoning is in the docs on project context (Chapter 9). Agents read source code more accurately than they read paraphrases of it, and summaries drift with every commit. A generated overview of the module layout is out of date within a week, and an agent that trusts it writes the wrong code. What an agent needs is short: the commands and their caveats, the conventions that differ from the defaults, policy the code cannot express, and the pitfalls earlier agents fell into. `bmad-project-context` writes exactly that between the `<!-- bmad:context -->` markers in `AGENTS.md`, and nothing else.

That leaves documentation where it belongs: **for people**. Onboarding guides, API references for integrators, runbooks for on-call operators, release notes, architecture explanations for new team members. These are the documents this chapter is about.

---

## Writing Documents with `bmad-facilitate`

Every document in BMad — PRDs, architecture spines, security reviews, Clio's talks, Nadia's board packs — is written by the same engine: `bmad-facilitate`. A **template** tells the engine what the document is for, how to coach it, what to ask, which sections it has, and when it is done. The engine does the rest: it interviews you in one of three modes (freeform, step-by-step, or fast), drafts in the background, tags assumptions, and reviews the draft before it closes it (Chapter 5).

Many documents a software team needs already have a shipped template, mostly Winston's:

| Document | Template | Who coaches it |
|---|---|---|
| Decision record (ADR) | `decision-record` | Winston |
| Public API, webhook, or partner contract | `api-design` | Winston |
| Migration plan | `migration-plan` | Winston |
| Production readiness review | `production-readiness` | Winston |
| Security review | `security-review` | Winston (Chapter 14) |
| Incident postmortem, with an optional customer notice | `postmortem` | Winston (Chapter 14) |
| Codebase audit for AI coding agents | `agent-readiness` | Winston (Chapter 9) |
| Talk, deck, case study | `talk-script`, `presentation`, `story` | Clio (Chapter 16) |

The `api-design` template is the one integrators care about most: it covers public APIs, webhooks, and partner integrations with versioning and error rules. It is not for the seams between stories inside one epic, which belong in Winston's epic architecture.

### A Template for Your Own Document Types

For a document type that no shipped template covers — a deployment guide, a runbook, a developer onboarding guide — write a template once and every later document of that type follows it. The fastest way is to ask:

```text
bmad-facilitate, make a template for runbooks: step-by-step instructions for one alert or recurring task.
```

The engine coaches you through the template's structure and saves it in `_bmad/custom/facilitate-templates/`. No registration step is needed. A runbook template written by hand looks like this:

```markdown
---
title: ""
template: runbook
version: 1.0.0
description: "Step-by-step instructions for one alert or recurring task."
facilitation_order: [when-to-use, severity, steps, rollback, escalation]
status: draft
created: ""
updated: ""
---

<!-- purpose: Let an on-call operator handle one alert or task without help. -->

<!-- stance: Walk the procedure as the operator would and ask what they check after each step. -->

<!-- inputs: The alert or task, the access it needs, the exact commands. Only the user knows the failures they have seen. -->

<!-- writing:
  - Numbered steps, one action each, with its expected result.
  - Commands copied exactly.
-->

<!-- done when: Someone new to the system can follow it alone and knows when to escalate. -->

# {title}

## When to use
<!-- The alert, symptom or schedule that starts this runbook. -->

## Severity
<!-- The user must pick exactly one of: sev1, sev2, sev3. -->

## Steps
<!-- Numbered actions with expected results. When a step says "check the dashboard", ask which one and what a good reading is. diagram: flowchart -->

## Rollback
<!-- include when: a step changes production. How to undo each change. -->

## Escalation
<!-- optional. Who to call and when. -->
```

The comments are instructions to the coach and never appear in the finished document. Three of them do most of the work. The *stance* makes the engine walk the procedure the way an operator would. The *inputs* list the facts it must ask for in every mode. The *done when* line is the test that ends the questioning. The section comment on "Steps" shows the habit of a good technical writer: when a step says "check the dashboard", ask *which* dashboard and what a good reading looks like.

With the template in place, writing the runbook for the user management service's "Keycloak admin API unreachable" alert is a short interview. The result follows the same structure as every other runbook the team owns. To make a template available to the whole organization, put it in a template library that every repository points to, or ship it in a module with Toolsmith (Chapter 13).

### Diagrams

Templates name the diagram a section needs with a `diagram:` hint, and the engine draws it in Mermaid or as an SVG beside the document. The supported Mermaid types include `flowchart`, `sequence`, `state`, `timeline`, `gantt`, `er`, `mindmap`, `quadrant`, `journey`, and `pie`. The engine also replaces prose flows, timelines, and comparisons with tables or diagrams on its own, depending on the `visuals` setting.

The advice from the first edition still holds, because it is about diagrams, not about Paige. Choose the diagram by what the reader needs to see:

- **Sequence diagrams** show time-ordered messages between components: API call flows, the password-reset exchange between the portal, the service, and Keycloak. They are the wrong choice for showing which components exist.
- **Flowcharts** show decision logic and process flows: business rules, error handling, request routing, runbook steps.
- **State diagrams** show an entity's lifecycle: the transitions of `AccountStatus`, an approval workflow.
- **ER diagrams** show the database schema and nothing outside it.
- **Component views** — a flowchart of services and their dependencies — show how the system decomposes. Winston's architecture templates ask for them where they matter.

A useful documentation set has a component view of the system, sequence diagrams for the key flows, an ER diagram of the data model, and state diagrams for the entities with a lifecycle. Do not draw sequence diagrams for everything.

---

## Reviewing Documents

### The Editorial Lenses

`bmad-review` has two lenses for documents: **structure** and **prose**. Run them on any document — a README, a runbook, a design document from outside BMad:

```text
/bmad-review docs/onboarding.md — structure and prose lenses
```

The **structure** lens first states its reading of the document in one sentence: "this document exists to help [audience] accomplish [goal]". That way you can correct a wrong premise before acting on the findings. It then picks the structure model that matches the document's purpose and checks the document against it:

| Model | For |
|---|---|
| Tutorial or guide (linear) | Tutorials, how-to articles, walkthroughs |
| Reference | API docs, glossaries, configuration references, cheat sheets |
| Explanation | Deep dives, architecture overviews, conceptual guides |
| Prompt or task definition | Skills, workflows, prompts, agent definitions |
| Strategic context (pyramid) | PRDs, research reports, proposals, decision records |

It proposes cuts, merges, reordering, and tightening, while preserving the meaning. The **prose** lens runs after it, on top of its findings, as a clinical copy-editor. It first notes the intentional stylistic choices to preserve, then fixes only what impedes comprehension, with the smallest fix that achieves clarity. It never rewrites for taste.

Two settings calibrate both lenses:

- **Reader type.** `humans`, the default, keeps what helps people understand: diagrams, overviews before details, examples, summaries, a warm tone for new users. `llm` optimizes for precision and lack of ambiguity instead, for documents an agent will execute.
- **Style guide.** The default is the Microsoft Writing Style Guide. Name another in the request or set it for the team. When the style guide is ASD-STE100 (Simplified Technical English), the lenses enforce its rules: active voice with an explicit subject, one idea per sentence, and short sentences in procedures.

When facilitating a document in a thorough run, `bmad-facilitate` runs the same two lenses during its finalize step, so documents written in BMad get this review without anyone asking.

### Validating a Document

`bmad-facilitate` has a **Validate** mode that audits an existing document read-only. It reads the document and its companions, matches the template the document names, and runs its structural checks: open markers and placeholders left behind, missing sections, a contents list out of line with the headings. When the document names no template, the engine picks the closest one by purpose and uses it as a quality bar. If none is close, it falls back to the document's own headings.

For architecture documents, Winston validates read-only as well, and can update an existing architecture document when the system has moved on.

---

## Documentation Standards as Institutional Memory

The first edition called Paige's `US` trigger the most underused capability in her toolkit. In version 7, the same job is done by `doc_standards` in `bmad-facilitate`. It points the engine at your organization's writing guide, or adds specific rules, on top of the structure and prose passes of thorough runs. Ask `bmad-customize` in plain language:

```text
/bmad-customize For the whole team on bmad-facilitate: add docs/writing-guide.md
to doc_standards, require ISO 8601 dates (YYYY-MM-DD), and use "user", never
"customer", for people with an account.
```

Standards worth encoding:

- **Terminology.** When a word means different things in different places — "account" as a customer account, a Keycloak account, or a cloud account — define each term and its correct use. Every facilitated document applies the definitions.
- **Audience.** Who reads each type of document: API references for external integrators, runbooks for on-call operators, architecture explanations for developers. The reader type and the template's *purpose* line carry this into each document.
- **Required sections.** A "Security considerations" section in every design document, prerequisites in every deployment guide. These belong in a template extension rather than in the writing guide, so the engine asks for them. A team can also extend a shipped template, as Chapter 13 shows with the PRD.

Over time, the writing guide, the templates, and their extensions become the institutional memory of how the project communicates. A new team member who reads them learns not only what the documentation says but why it is shaped the way it is.

---

## Long Documents and Raw Material

### `bmad-shard-pro` for Long Documents

Agents struggle with very long documents. They miss details, read only the beginning, and burn tokens. `bmad-shard-pro` measures a document, and past about 50 KB (roughly 8,000 words) it recommends one of three outcomes and waits for your approval:

| Outcome | What happens | Fits when |
|---|---|---|
| **Leave it** | Nothing changes | Under about 50 KB, or it must stay one file and already has an accurate contents list |
| **Split** | Cut word for word into small, clearly named files, with an index in a main file | It is long and will be kept and edited over time — the default for long project documents |
| **Contents list** | The file stays intact and gains a section list with line ranges near the top | It must stay a single file, or it is a fixed reference nobody edits |

The skill never rewrites your prose. For a split, a script divides the text, verifies that joining the shards reproduces the original byte for byte, and archives the original in `.source/`. Other skills point at the main file and open only the shards they need. Any agent can edit a shard without running the skill again, because the main file's instructions explain the rules. A check command can run in CI or a pre-commit hook and fails when an index map or a shard's frontmatter falls out of sync.

Keep a document whole, with a contents list, when an external tool expects one file, when people read it straight through, or when it is a fixed reference such as a vendor manual or a signed contract.

### `bmad-ingest` for Transcripts and Threads

Transcripts, chat exports, and raw meeting notes are not documents to shard. `bmad-ingest` turns them into concise notes in which every claim links back to its place in the original, without inventing facts. Core Tools ships templates for meetings, threads, voice memos, long documents, and one-on-ones. The Method module adds standups, retrospectives, sprint reviews, discovery workshops, and user interviews. Use it on the architecture review call before Winston updates the spine, or on the stakeholder thread before John revises the PRD. The decisions then reach the documents with their sources attached.

---

## Explaining the System to People

Paige's `EC` trigger explained concepts in the context of the project. In version 7, three tools share the job:

- **`bmad-walkthrough`** explains a change. It reads the plan, spec, and commit messages first, so it can say why the change exists, then walks through the code one block at a time, grouped by concern. Its *Draw* move renders a class, sequence, or state diagram of only what the linked code does (Chapter 8). The docs also recommend it for onboarding onto unfamiliar code.
- **`bmad-deep-recon`** runs research on an outside topic or on your own repository. Codebase analyses cite lines and commits, so "How does token refresh work in this service, and where is it configured?" gets an answer that points at the files.
- **The BMad Agent** (`bmad`) answers questions about BMad itself: which skill to run next, how the ticket tree works, what changed in an update.

For a lasting explanation — the architecture overview a new developer reads in their first week — write a facilitated document from the explanation model, and have the structure lens check that it reads as an explanation, not as a reference.

---

## Where Documentation Fits in the Four Activities

| Activity | Documentation work | Tool |
|---|---|---|
| **Clarify** | Turn interviews, workshops, and threads into cited notes | `bmad-ingest` |
| **Plan** | Decision records, API contracts, migration plans as part of the architecture | Winston's templates |
| **Plan** | Make long imported specifications usable for agents | `bmad-shard-pro` |
| **Build and verify** | Keep `AGENTS.md` true when an agent makes a mistake worth recording | `bmad-project-context` (Record) |
| **Learn and adjust** | Validate the architecture, API, and runbook documents the epic touched | `bmad-facilitate` Validate, Winston, `bmad-review` |
| **Learn and adjust** | Write release notes, case studies, and talks about what was built | `bmad-facilitate`, Clio |
| **Any time** | Onboarding guides, runbooks, references from the team's own templates | `bmad-facilitate` with custom templates |

---

## Keeping Documentation Honest

Every project accumulates documentation debt. It starts with a README that is accurate in the first week and unreliable by the sixth month. It grows with every refactoring that does not touch the architecture document and every new endpoint missing from the API reference. It stays invisible until a new developer spends a day on behavior a paragraph could have explained, or until an incident goes wrong because the runbook describes a deployment process that changed months ago.

Debt that builds up slowly is paid down cheaply in small steps, before it becomes a crisis. In practice:

1. **Write the agent context and let the tools keep it true.** Run `bmad-project-context` with Refresh after meaningful changes and Audit when the block feels stale. Add the shard check to CI for sharded documents.
2. **Validate what each epic touched.** When an epic closes, list the human-facing documents its changes affect: the API contract, the runbooks, the onboarding guide. Validate them, and ask Winston to check the architecture documents against what was built. A finding is a small ticket for Sofia, not a note for later.
3. **Treat findings like test failures.** If a validation or an editorial review returns findings, fix them before the next epic starts. Keep the documentation green the way you keep the test suite green.
4. **Make the template do the remembering.** Every lesson about how a document type should look goes into its template or the writing guide, so the next document of that type starts better.

The cost of this habit is low. The engine does the drafting and the checking, and people answer questions and review. The cost of skipping it is spread out and invisible — an extra hour here, a confused integrator there — until it is not.
