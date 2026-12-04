# Build an AI-ready application

AI readiness is not a model choice or a feature toggle. It is the ability to
deliver useful AI capabilities within the product's real constraints: user
needs, data rights, safety, reliability, cost, latency, and ongoing operations.

This guide provides a practical path from an initial opportunity to a
production service. It applies to applications using hosted models,
self-hosted models, retrieval, classifiers, agents, or a mix of techniques.

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](ai-ready-application-guide.pdf){ .md-button .md-button--primary }

</div>

## The thesis

**Hexagonal architecture — ports and adapters — is the best architecture for
an AI-ready application.**

AI applications have two defining pressures. Their most important dependency,
the model, is also their most volatile one. And the number of ways the same
capability must be reached keeps growing: web UI, REST API, batch jobs, and
now AI agents through the Model Context Protocol (MCP). The hexagon answers
both. The model becomes a replaceable adapter behind a port the application
owns, and every entry point becomes a thin adapter over the same use cases.
Business rules, authorization, and validation live once, in the core, where
deterministic software stays in control.

Every chapter applies this thesis to its topic. Chapter 04 makes the full
argument; Chapter 05 shows how a REST API and an MCP server drive the same use
cases without duplicating a single rule. Chapter 06 layers access control
over both: which client sees which tools, and which user may do what.
Chapter 07 shows how the MCP server can also ship multi-step workflows to
agents as skills. Chapter 08 places the controls for machine-speed agent
traffic in the hexagon, and Chapter 09 shows how to test REST and MCP servers
at every level. Chapter 13 puts human review where it holds in every channel:
in the core, directly before the effect. Chapter 12 walks through the common
attacks on both doors — prompt injection, exfiltration, tool poisoning, SSRF,
and more — and shows where each defense lives in the hexagon. Chapter 16 closes the book by
comparing the hexagon with Entity-Control-Boundary and explaining why the
hexagon is the better foundation.

## How to use this guide

Read the chapters in order when starting a new capability. For an existing
application, use the [delivery checklist](chapters/15-delivery-checklist.md) to
identify gaps and then focus on the relevant chapters.

1. Establish the foundations and decide whether AI is appropriate.
2. Define the use case and measurable value.
3. Check data readiness.
4. Structure the application as a hexagon: a core of use cases, with models,
   data stores, and protocols as adapters.
5. Expose the use cases through REST and MCP adapters, control access per
   client and per user, and ship agent workflows as skills.
6. Design model interactions and evaluate them against real tasks.
7. Protect both doors against common attacks, and address governance, user
   experience, and operations.
8. Release gradually and keep monitoring outcomes.

## The core principle

Start with the user outcome, not the model. Use the least complex technique
that meets the required quality and risk thresholds. Keep conventional,
deterministic software — the hexagon's core — in control of authorization,
business rules, and other decisions that must be exact.

## Chapters

- [01 — Foundations](chapters/01-foundations.md)
- [02 — Use case and value](chapters/02-use-case-and-value.md)
- [03 — Data readiness](chapters/03-data-readiness.md)
- [04 — Hexagonal architecture](chapters/04-hexagonal-architecture.md)
- [05 — One core, two doors: REST and MCP](chapters/05-rest-and-mcp-adapters.md)
- [06 — Access control for REST and MCP](chapters/06-access-control.md)
- [07 — Workflows as skills over MCP](chapters/07-workflows-as-skills.md)
- [08 — Agent-scale traffic](chapters/08-agent-scale-traffic.md)
- [09 — Testing REST and MCP servers](chapters/09-testing-rest-and-mcp.md)
- [10 — Models and interaction](chapters/10-models-and-interaction.md)
- [11 — Evaluation](chapters/11-evaluation.md)
- [12 — Security and governance](chapters/12-security-and-governance.md)
- [13 — User experience and oversight](chapters/13-user-experience-and-oversight.md)
- [14 — Operations](chapters/14-operations.md)
- [15 — Delivery checklist](chapters/15-delivery-checklist.md)
- [16 — Hexagonal versus Entity-Control-Boundary](chapters/16-hexagonal-vs-ecb.md)

## Keep the guide current

AI capabilities, protocols such as MCP, provider terms, and applicable
regulations change. Treat this guide as an engineering baseline, not legal
advice or a substitute for your organization's policies. Assign owners to
review the design and operating assumptions as the application evolves.
