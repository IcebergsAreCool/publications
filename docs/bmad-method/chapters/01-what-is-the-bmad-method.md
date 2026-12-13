# Chapter 1: What Is the BMad Method?

What exactly is BMad, and why does it work differently from asking an AI to write code? This chapter answers that foundational question, covering the framework's philosophy, its four-phase structure, and what a real project looks like when you follow it from start to finish. If you read only one chapter before installing BMad, this is it.

## The Full Name

**BMad** stands for **Build More, Architect Dreams**. It is an AI-driven development framework — a structured system for taking a software idea all the way from initial concept to working, production-ready code, using specialized AI agents at each step of the journey.

The BMad Method is 100% free and open source under the MIT license, maintained by the BMad Code organization on GitHub. With over 42,000 stars and contributions from hundreds of developers worldwide, it has become one of the most widely adopted AI development frameworks in the open-source community. It is not a product you pay for. It is not a gated community. It is a framework anyone can install, use, extend, and share.

## The Context Problem in Software Development

Software development has a fundamental information problem. The person who knows what needs to be built — the product manager, the business stakeholder, the customer — is rarely the same person who builds it. The person who builds it must translate intent into code through a chain of artifacts: requirements documents, architecture diagrams, tickets, conversations. Each step in that chain is an opportunity for meaning to be lost or distorted.

AI makes this problem worse before it makes it better. Ask a capable AI model to "build me a user management system," and it will produce something. It will compile. It may even run. But it will reflect the AI's generalised expectations about user management systems, not your specific requirements — your security model, your data constraints, your team's conventions, your users' actual needs. The gap between what was intended and what was produced is often invisible until it is expensive.

The BMad Method is a direct response to this problem. It is built around a single conviction: *the quality of AI-generated software is proportional to the quality and structure of the context provided to the AI*. Everything in BMad — the phases, the agents, the documents, the workflows — exists to build that context correctly.

## What Problem Does It Solve?

Consider how a typical software project goes wrong, even with talented people involved:

A product manager writes a feature request in Jira. The description is clear enough in her head — she knows the business context, the user research, the constraints. But translating that knowledge into a ticket loses 60% of it. The developer reads the ticket, fills in the gaps with reasonable assumptions, and starts coding. Those assumptions are plausible, but they are not the same as the intent.

Three days into implementation, the developer discovers that the feature depends on an architectural pattern that was never decided. She improvises. Two sprints later, an architect reviews the PR and realizes the improvisation has created a technical debt problem that will take a sprint to resolve. A stakeholder sees the demo and says "that's not what I meant." The sprint ends with half the work in a state of "done but needs revision."

This pattern is depressingly common. It is not caused by bad people or bad intentions. It is caused by structural failures:

- **Requirements without completeness** — The ticket captured what the feature should do, but not for whom, not within what constraints, not against what success criteria.
- **Architecture without decisions** — Key technical choices were never made explicit, so developers made them implicitly and inconsistently.
- **Work without boundaries** — Stories were too vague to implement cleanly and too large to complete without discovering surprises mid-flight.
- **Context without continuity** — Each session with an AI tool started from scratch, with no memory of previous decisions.

BMad addresses all four of these structural failures simultaneously. Requirements are captured through a disciplined discovery process. Architecture decisions are made explicit and recorded. Work is broken into precisely bounded stories. And context accumulates progressively in documents that persist across every workflow session.

## A Framework, Not a Tool

It is important to understand what BMad is and what it is not. BMad is not software that generates your application for you. It is not a code completion plugin or an AI assistant you chat with. It is a **methodology** — a structured process — implemented as a set of AI agent personas, workflow definitions, and document templates.

You still make every important decision. You still own the product vision, the architecture judgements, the implementation quality. What BMad provides is the structure that ensures those decisions happen at the right time, are made with the right information, are captured in the right format, and are communicated to the right agents.

Think of it this way: BMad is to AI-assisted development what agile is to team-based development. Agile did not make software teams smarter. It gave them a structure — sprints, retrospectives, user stories, backlogs — that enabled their intelligence to be applied more consistently and effectively. BMad does the same for human-AI collaboration.

## What BMad Is Not

Understanding the boundaries of the framework is as important as understanding what it does:

**BMad is not a replacement for human judgment.** Every significant decision in a BMad workflow is made by you — the product manager, the architect, the developer. The agents facilitate, challenge, and structure the thinking. They do not replace it. A PRD produced by BMad is a PRD that reflects your understanding of your users and your domain, drawn out by structured coaching — not a generic document produced by an AI with no domain knowledge.

**BMad is not a magic button.** The quality of what you get out is directly proportional to the quality of thinking you put in. A vague product brief produces a vague PRD. A vague PRD produces a weak architecture. BMad structures the thinking process, but it cannot substitute for the thinking itself.

**BMad is not a rigid methodology you must follow exactly.** It is explicitly designed to be scale-adaptive. A two-line bug fix handled with Quick Flow in fifteen minutes and a multi-year enterprise platform handled with full enterprise rigour are both valid uses of the framework. You choose the level of structure that matches the complexity of your work.

**BMad is not tied to any programming language, framework, or cloud provider.** The agents work with whatever stack you are using. The project context file is where you encode your stack-specific conventions, and the agents apply them universally from that point forward.

**BMad is not only for developers.** Product managers use it to create requirements. Architects use it to design systems. QA engineers use it to define test strategies. Business stakeholders use it to validate product ideas before a line of code is written. The framework spans the entire software development lifecycle, not just the implementation phase.

## The Scale-Adaptive Principle

One of BMad's most deliberate design choices is that it adapts to the size and complexity of the work at hand. There are three planning tracks:

| Track | Best For | Documents Created | Rough Story Count |
|---|---|---|---|
| **Quick Flow** | Bug fixes, simple features, scripts, clear scope | Spec only | 1–15 stories |
| **BMad Method** | Products, platforms, complex features, team projects | PRD + Architecture + Stories | 10–50+ stories |
| **Enterprise** | Compliance systems, multi-tenant platforms, large teams | PRD + Architecture + Security + DevOps | 30+ stories |

The story counts are guidance, not definitions. Choosing a track is a planning decision, not an arithmetic exercise. The right question is: "How much ambiguity exists in this work, and how much structure do I need to eliminate it?"

A senior developer working alone on a well-understood feature might use Quick Flow even for 20 stories, because the domain is clear and the risk is low. A two-person team building an external-facing API might use the full BMad Method for 8 stories, because the external contract requires careful design. Context, not count, determines the right track.

## The Four Phases at a Glance

BMad structures development across four phases. Each phase produces documents that become the context for the next:

![BMad Method Workflow Map V6 — showing the four phases (Analysis, Planning, Solutioning, Implementation) with all workflows, agents, artefact flows, and the Quick Flow parallel track](../images/bmad-method-workflow-map.png)

**Phase 1 — Analysis (Optional):** Explore the problem space before committing to a direction. Use brainstorming, forge-idea, market research, domain research, technical feasibility, the product brief, or the PRFAQ to build confidence before requirements are written. The outputs here are inputs to planning, not commitments.

**Phase 2 — Planning (Required for BMad Method/Enterprise):** Define what to build and for whom. The primary output is a Product Requirements Document — the contract between the business and the development team about what will be built.

**Phase 3 — Solutioning (Required for BMad Method/Enterprise):** Decide how to build it. Technical architecture, explicit decisions captured in the living `architecture.md` document, and the breakdown of requirements into implementable epics and stories all happen here.

**Phase 4 — Implementation:** Build it, story by story. Each story is a bounded, testable unit of work with complete context. Implementation proceeds in a disciplined cycle: create story, implement, review, retrospect.

The progressive nature of these phases is not bureaucracy — it is a compounding investment. Every hour spent in planning prevents multiple hours of rework in implementation. Every architecture decision made in Phase 3 prevents days of architectural debt in Phase 4.


## Three Planning Tracks

BMad adapts to project complexity through three distinct planning tracks. Choosing the right track at the start avoids both under-planning (missing important artefacts) and over-planning (producing artefacts the project does not need).

| Track | Best For | Story Count Guidance | Documents Produced |
|---|---|---|---|
| **Quick Flow** | Bug fixes, simple features, clear scope | 1–15 stories | Tech spec only |
| **BMad Method** | Products, platforms, complex features | 10–50+ stories | PRD + Architecture + UX |
| **Enterprise** | Compliance systems, multi-tenant platforms | 30+ stories | PRD + Architecture + UX + Security + DevOps |

> **Note:** Story counts are guidance, not rules. Choose your track based on planning needs, not story arithmetic. A 5-story feature that touches authentication and payments may warrant the BMad Method track. A 40-story feature in a well-understood domain may work fine with Quick Flow for individual stories.

**Quick Flow** produces a tech spec from a brief intent description and implements it in a single workflow. No PRD, no architecture document, no sprint planning. Use it for any change that fits within the existing codebase patterns.

**BMad Method** is the core track — the one this book describes in detail across Chapters 5–8. It produces a full set of planning artefacts that remain coherent across the project lifetime.

**Enterprise** extends BMad Method with two additional artefact categories: Security documentation (threat models, compliance mappings, security architecture) and DevOps documentation (deployment architecture, runbooks, infrastructure-as-code specifications). It is designed for regulated industries and multi-tenant systems where security review and operational documentation are non-negotiable deliverables, not afterthoughts.

## Where BMad Fits in the AI Development Landscape

The AI development tool market is crowded. Code completion tools, AI pair programmers, chat-based assistants, autonomous coding agents — the landscape is evolving rapidly. Understanding where BMad sits in this landscape clarifies what it is for.

Most AI coding tools operate at the **implementation layer**: they help write code faster, catch bugs sooner, or suggest completions in real time. They are excellent at tactical assistance and improve developer productivity. But they operate within whatever context already exists — they assume requirements are understood, architecture is decided, and the developer knows what to build.

BMad operates at the **planning and context layer**: it helps teams figure out what to build, why, how, and in what sequence — before implementation begins and throughout it. BMad does not compete with code completion tools; it is the upstream layer that makes those tools more effective by giving them better context to work within.

A BMad-structured project, by the time it reaches Phase 4 implementation, has a PRD, an architecture document, a project context file, and a detailed story file for the current unit of work. A developer agent — or a human developer using any AI tool — is far more effective with that context than without it.



## A Day in the Life of a BMad Project

The best way to understand what BMad does is to follow a project through it from beginning to end. Here is a compressed version of what a typical small product development project looks like inside the framework.

**Week 1 — Discovery and Planning**

The product manager opens a chat session with Mary (the Analyst agent). The product concept is clear enough to skip brainstorming but not so battle-tested that the Working Backwards challenge seems unnecessary. Mary runs the PRFAQ workflow. The press release is awkward the first time — the headline is vague, the value proposition requires three sentences to explain. Mary pushes back. The second attempt is sharper. By the time the FAQ is complete, three assumptions have been surfaced that nobody had explicitly acknowledged.

The product brief emerges. John (the PM agent) creates the PRD over two sessions. The first session covers functional requirements and users. The second covers non-functional requirements — performance, security, integration — that the first pass had left implicit. The validation report flags two gaps. Both are addressed. The PRD is ready for architecture.

**Week 2 — Architecture and Planning**

Winston (the Architect agent) reads the PRD. He asks about the deployment model — the PRD specified Kubernetes but not whether native compilation was required for startup time targets. The product manager confirms: startup time matters because the service auto-scales. Winston writes a decision section in `architecture.md` for the native compilation choice and its consequences. He designs service boundaries, data models, and security architecture. The implementation readiness check passes.

John creates the epics and stories. Because he is working from the architecture document, each story names specific components: not "implement password reset" but "implement `POST /auth/password-reset` endpoint calling `PasswordResetService.initiateReset()` and sending email via the notification service." The stories are ready for implementation.

**Weeks 3–6 — Implementation**

Amelia (the Developer agent) works through stories in sprint order. Each session starts fresh with the story file, architecture document, and project context loaded. Code review catches a missed edge case in story 3 and a convention violation in story 5. Both are corrected before the stories are marked done. The project context is updated after the first epic's retrospective with a pattern discovered during implementation.

The project ships in week 6 with a codebase that a new developer can understand by reading three documents: `architecture.md`, `project-context.md`, and `sprint-status.yaml`.

The outcome is not unusual. It is what consistently planned, consistently documented, consistently reviewed development looks like.

## What BMad Looks Like on the Command Line

For developers who learn best by seeing the actual tools before the philosophy, here is the core command sequence for a new project:

> **Try it now:** The fastest way to learn BMad is to install it on a small side project today. Follow the command sequence in this section — you can complete Phases 1 and 2 on a simple project concept in a single afternoon.

```bash
# Install BMad into your project
npx bmad-method install

# Start with help — it inspects your project and guides you
bmad-help

# Phase 1 (optional): Explore the concept
bmad-brainstorming
bmad-product-brief

# Phase 2: Define requirements
bmad-prd # Create intent
bmad-prd # Validate intent

# Phase 3: Design the system
bmad-create-architecture
bmad-create-epics-and-stories
bmad-check-implementation-readiness

# Phase 4: Build story by story (repeat for each story)
bmad-agent-dev # CS → create story
bmad-agent-dev # DS → dev story
bmad-agent-dev # CR → code review
bmad-agent-dev # ER → retrospective (per epic)
```

Every command in that sequence runs in a fresh chat session. Every command produces a document that the next command reads. The continuity is in the files, not in the conversation history. Here is the operational heart of BMad.

## Common Misconceptions

**"BMad is just a prompt collection."**

This mischaracterises what the framework does. A collection of prompts produces inconsistent results depending on how you phrase each question. BMad's workflows are structured processes — sequences of steps, each producing specific artefacts, each validating the previous step's output. The quality comes from the structure, not from the prompts in isolation.

**"BMad only works for large projects."**

Quick Flow (`bmad-quick-dev`) is designed for a single developer implementing a small change in a few hours. The philosophy — build context before building software — applies at every scale. The overhead scales with the complexity; the principle does not.

**"BMad replaces the development team."**

It replaces nothing. It structures collaboration. The product manager still defines requirements. The architect still designs the system. The developer still implements stories. BMad provides the scaffolding that makes each person's work more precise and each handoff more explicit. A BMad project with a weak product manager will produce weak requirements. A BMad project with a weak architect will produce weak architecture. The framework amplifies the quality of the thinking you bring to it.

**"The AI will make decisions I don't understand."**

Every significant decision in a BMad project is either made by you (in response to an agent's coaching) or surfaced to you for resolution (when the workflow encounters an ambiguity it cannot safely proceed past). The agents facilitate and execute. They do not decide. The architecture document contains your decisions, documented. The PRD contains your requirements, refined. The code contains your conventions, applied consistently.
