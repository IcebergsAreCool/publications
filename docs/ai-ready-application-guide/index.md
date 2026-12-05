# Build an AI-ready application

This guide is for teams who want to add AI to a real product, and keep it
useful, safe, and affordable once real people and AI agents start using it.

Being *AI-ready* is not about picking a model or switching on a feature. It
means that people, other software, and AI agents can all use what the
application offers, and that it can use AI for some of its steps. And it
means doing both within the application's real constraints: what users need,
which data it may use, how safe and reliable it must be, what it may cost, and
who looks after it once it is live.

The guide applies whether you use hosted models, self-hosted models,
retrieval, classifiers, agents, or a mix of these.

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](ai-ready-application-guide.pdf){ .md-button .md-button--primary }

</div>

## The idea in one picture

The guide makes one central argument: **build the application as a hexagon,
with a core of business logic surrounded by adapters.** This style is known
as *hexagonal architecture*, or *ports and adapters*.

```mermaid
flowchart LR
    subgraph In["Ways in"]
        UI[Web app]
        API[REST API]
        AG[AI agent<br/>via MCP]
    end
    subgraph Core["Core: business rules,<br/>permissions, validation"]
        UC[Use cases]
    end
    subgraph Out["Things the core uses"]
        DB[(Database)]
        LLM[AI model]
        IDX[Search index]
    end
    UI --> UC
    API --> UC
    AG --> UC
    UC --> DB
    UC --> LLM
    UC --> IDX
```

Two pressures make this the right shape for AI applications.

**The model is the part most likely to change.** Providers, prices, and model
versions change faster than anything else in the system. In a hexagon, the
model plugs into the core from the outside, behind an interface the
application owns. Replacing it touches one small piece of code.

**The number of ways in keeps growing.** The same feature is wanted in the web
app, through a REST API, in batch jobs, and now by AI agents using the
[Model Context Protocol](https://modelcontextprotocol.io) (MCP). In a hexagon,
each of these is a thin translation layer over the same core. A business rule
is written once and holds on every path.

The result is that ordinary, deterministic code stays in charge of
permissions, rules, and validation. The AI only ever *proposes*.

## The running example

Most chapters follow one feature: **AI-assisted ticket triage** in a customer
support application. When a ticket arrives, a model suggests a category, a
priority, and a short summary. Support staff use the feature in the web app.
Partners reach it through a REST API, and AI assistants reach it through MCP.
Suggestions that are uncertain or high-priority wait for a person to check
them.

## Who should read what

The chapters build on each other, but you do not need all of them at once.

| If you are… | Start with |
| --- | --- |
| Deciding whether and what to build | Part I (chapters 01–03), then chapter 13 |
| Designing or building the application | Part II (chapters 04–07), then chapter 09 |
| Responsible for security or compliance | Chapters 06, 08, and 12 |
| Running the application in production | Chapters 08, 13, and 14 |
| Reviewing an application that already exists | The [delivery checklist](chapters/15-delivery-checklist.md), then the chapters behind any gaps |

Every chapter opens with a short summary, so you can decide quickly whether
to read on. Unfamiliar terms are explained in the [glossary](glossary.md).

<div class="web-only" markdown>

You can also hover over an abbreviation such as MCP or IdP to see what it
stands for.

</div>

## What is in the guide

### Part I: Decide what to build

- [01 — Foundations](chapters/01-foundations.md): what an application must
  provide once agents call it and models work inside it, and when AI is the
  wrong tool.
- [02 — Use case and value](chapters/02-use-case-and-value.md): how to turn a
  vague idea into operations with clear callers, contracts, and measurable
  success.
- [03 — Data readiness](chapters/03-data-readiness.md): where the data of
  each operation goes, and what the application must record about its
  decisions.

### Part II: Build the core and its doors

- [04 — Hexagonal architecture](chapters/04-hexagonal-architecture.md): the
  core, ports, and adapters, built step by step for ticket triage.
- [05 — One core, two doors: REST and MCP](chapters/05-rest-and-mcp-adapters.md):
  how to serve the same use cases to ordinary clients and to AI agents.
- [06 — Access control for REST and MCP](chapters/06-access-control.md): which
  client sees which operations, and what each user may do.
- [07 — Workflows as skills over MCP](chapters/07-workflows-as-skills.md): how
  to teach agents multi-step tasks without giving them extra power.

### Part III: Prepare for agents

- [08 — Agent-scale traffic](chapters/08-agent-scale-traffic.md): limits,
  budgets, and off switches for callers that never get tired.
- [09 — Testing REST and MCP servers](chapters/09-testing-rest-and-mcp.md):
  what to test at each level, and with which tools.

### Part IV: Quality, safety, and operations

- [10 — Models and interaction](chapters/10-models-and-interaction.md): how
  the application works with a model whose answers vary and change.
- [11 — Evaluation](chapters/11-evaluation.md): how to turn "the demo looks
  good" into evidence about the feature, not just the model.
- [12 — Security and governance](chapters/12-security-and-governance.md): the
  common attacks on REST and MCP, and where each defense belongs.
- [13 — User experience and oversight](chapters/13-user-experience-and-oversight.md):
  when a person must decide, and how to make that review real.
- [14 — Operations](chapters/14-operations.md): monitoring, change, cost, and
  ownership after launch.

### Reference

- [15 — Delivery checklist](chapters/15-delivery-checklist.md): the whole
  guide as a checklist for design reviews and releases.
- [16 — Hexagonal versus Entity-Control-Boundary](chapters/16-hexagonal-vs-ecb.md):
  for readers who know ECB, why the hexagon is the better foundation.
- [Glossary](glossary.md): the terms used in this guide, in plain words.

## Three rules to remember

1. Start with the user's problem, not with the model.
2. Use the simplest technique that is good enough and safe enough.
3. Let ordinary, deterministic code decide everything that must be exact:
   permissions, business rules, and anything involving money or legal
   effect.

## Keep the guide current

AI capabilities, protocols such as MCP, provider terms, and regulations
change. Treat this guide as an engineering baseline, not as legal advice or a
replacement for your organization's policies. Give someone the job of
reviewing the design and its assumptions as the application evolves.
