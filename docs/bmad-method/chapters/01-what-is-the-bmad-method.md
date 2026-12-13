# Chapter 1: What Is the BMad Method?

What exactly is BMad, and why does it work differently from asking an AI to write code? This chapter answers that foundational question, covering the framework's philosophy, its four activities, the ticket tree that carries your decisions from one session to the next, and what a real project looks like when you follow it from start to finish. If you read only one chapter before installing BMad, this is it.

## The Full Name

For a long time, the project's own README introduced **BMad** as **Build More, Architect Dreams** — the title of this book. The current documentation simply calls it BMad, but the expansion still describes what it is for. BMad is an AI-driven development framework — a structured system for taking a software idea all the way from initial concept to working, production-ready code, using specialized AI agents at each step of the journey.

The BMad Method is 100% free and open source under the MIT license, maintained by the BMad Code organization on GitHub. At the time of writing it has more than 56,000 stars and contributions from hundreds of developers worldwide, which makes it one of the most widely adopted AI development frameworks in the open-source community. It is not a product you pay for. There are no paywalled workflows, paid skill packs, or gated community. It is a framework anyone can install, use, extend, and share.

Since version 7, BMad is built on the open **Agent Skills** format. Everything BMad adds to your AI coding tool — Claude Code, Codex, Cursor, and many others — is a *skill*: a named command you invoke in the chat of your coding tool. Because skills are an open format, BMad works alongside any other skills you use, with no lock-in.

## The Context Problem in Software Development

Software development has a fundamental information problem. The person who knows what needs to be built — the product manager, the business stakeholder, the customer — is rarely the same person who builds it. The person who builds it must translate intent into code through a chain of artifacts: requirements documents, architecture diagrams, tickets, conversations. Each step in that chain is an opportunity for meaning to be lost or distorted.

AI makes this problem worse before it makes it better. Ask a capable AI model to "build me a user management system," and it will produce something. It will compile. It may even run. But it will reflect the AI's generalised expectations about user management systems, not your specific requirements — your security model, your data constraints, your team's conventions, your users' actual needs. The gap between what was intended and what was produced is often invisible until it is expensive.

The BMad Method is a direct response to this problem. It is built around a single conviction: *the quality of AI-generated software is proportional to the quality and structure of the context provided to the AI*. Everything in BMad — the activities, the agents, the documents, the tickets — exists to build that context correctly and to keep it in one place.

## What Problem Does It Solve?

Consider how a typical software project goes wrong, even with talented people involved:

A product manager writes a feature request in Jira. The description is clear enough in her head — she knows the business context, the user research, the constraints. But translating that knowledge into a ticket loses 60% of it. The developer reads the ticket, fills in the gaps with reasonable assumptions, and starts coding. Those assumptions are plausible, but they are not the same as the intent.

Three days into implementation, the developer discovers that the feature depends on an architectural pattern that was never decided. She improvises. Two sprints later, an architect reviews the PR and realizes the improvisation has created a technical debt problem that will take a sprint to resolve. A stakeholder sees the demo and says "that's not what I meant." The sprint ends with half the work in a state of "done but needs revision."

This pattern is depressingly common. It is not caused by bad people or bad intentions. It is caused by structural failures:

- **Requirements without completeness** — The ticket captured what the feature should do, but not for whom, not within what constraints, not against what success criteria.
- **Architecture without decisions** — Key technical choices were never made explicit, so developers made them implicitly and inconsistently.
- **Work without boundaries** — Stories were too vague to implement cleanly and too large to complete without discovering surprises mid-flight.
- **Context without continuity** — Each session with an AI tool started from scratch, with no memory of previous decisions.

BMad addresses all four of these structural failures simultaneously. Requirements are captured through a disciplined discovery process. Architecture decisions are made explicit and recorded. Work is broken into precisely bounded stories with written acceptance criteria. And context accumulates in tickets and documents that persist across every session — so the next session reads what was decided instead of guessing.

## A Framework, Not a Tool

It is important to understand what BMad is and what it is not. BMad is not software that generates your application for you. It is not a code completion plugin. It is a **methodology** — a structured process — implemented as a set of skills: specialist agent personas, workflows, document templates, and small helper scripts that run inside the AI coding tool you already use.

You still make every important decision. You still own the product vision, the architecture judgements, the implementation quality. What BMad provides is the structure that ensures those decisions happen at the right time, are made with the right information, are captured in the right format, and reach every later session that depends on them.

Think of it this way: BMad is to AI-assisted development what agile is to team-based development. Agile did not make software teams smarter. It gave them a structure — sprints, retrospectives, user stories, backlogs — that enabled their intelligence to be applied more consistently and effectively. BMad does the same for human-AI collaboration.

## What BMad Is Not

Understanding the boundaries of the framework is as important as understanding what it does:

**BMad is not a replacement for human judgment.** Every significant decision in a BMad project is made by you — the product manager, the architect, the developer. The agents investigate, facilitate, challenge, and structure the thinking. They do not replace it. A PRD produced with BMad reflects your understanding of your users and your domain, drawn out by structured coaching — not a generic document produced by an AI with no domain knowledge. Where an agent has to guess, it marks the guess as an `[ASSUMPTION]` for you to confirm.

**BMad is not a magic button.** The quality of what you get out is directly proportional to the quality of thinking you put in. A vague brief produces a vague PRD. A vague PRD produces weak requirements and a weak architecture. BMad structures the thinking process, but it cannot substitute for the thinking itself.

**BMad is not a rigid methodology you must follow exactly.** It is explicitly designed to be right-sized. A one-line fix handed straight to `bmad-build` in a few minutes and a multi-team program with formal sign-offs are both valid uses of the framework. BMad recommends the smallest route that safely fits the work, and every skill works on its own.

**BMad is not tied to any programming language, framework, or cloud provider.** The agents work with whatever stack you are using. Your repository's `AGENTS.md` file — maintained by the `bmad-project-context` skill — is where you encode the stack-specific rules the agents cannot learn from the code, and every session follows them from that point forward.

**BMad is not only for developers.** Product managers use it to write PRDs. Designers use it to define the user experience. Architects use it to record shared technical rules. Product owners use it to slice work into stories and track what is ready. Business stakeholders use it to test whether an idea is worth funding before a line of code is written. The framework spans the entire software development lifecycle, not just the implementation step.

## Right-Sized: Size and Stakes

One of BMad's most deliberate design choices is that it adapts to the work at hand. Earlier versions of BMad asked you to pick a planning track up front — Quick Flow, BMad Method, or Enterprise. Version 7 drops the tracks. Instead, two questions decide how much planning a piece of work gets:

- **Size** — how many separate capabilities the work touches, and how tightly they are coupled. This decides whether the work is a single direct build, one story, an epic, an initiative, or a program of several initiatives.
- **Stakes** — what happens if it goes wrong, from a hobby project to regulated or contracted software. This decides how much is written down, how hard the agents push back, and how many people sign off before work moves on.

The two are independent. A large hobby project can keep planning light, while a small change to a regulated system may need formal review. High risk, unclear requirements, shared technical contracts, or several stakeholders pull work into planning even when the code change looks small.

Every size is built the same way: one build per story, in a fresh session, as often as the work needs. Larger work does not switch to a different delivery process; it adds shared context around each build and repeats the same loop. The right question is still the one earlier versions of BMad asked: "How much ambiguity exists in this work, and how much structure do I need to eliminate it?"

## The Four Activities

BMad describes its work as four activities. Each answers one question, and each writes what it settles into shared artefacts that the next session reads:

```mermaid
flowchart LR
    C["Clarify<br/>Why build it, and is it worth it?"]
    P["Plan<br/>What exactly, how, and in what order?"]
    B["Build and verify<br/>Does it work as intended?"]
    L["Learn and adjust<br/>What should we change?"]
    T[("Ticket tree and<br/>shared documents")]
    C --> P --> B
    B -- next story --> B
    B --> L
    L --> P
    C -.-> T
    P -.-> T
    B -.-> T
    L -.-> T
```

**Clarify:** Explore the problem before committing to a direction. Mary, the Business Analyst, writes briefs, business cases, and PRFAQs; brainstorming, deep research, and an idea stress test build confidence before requirements are written. Clarify ends with a clear intent: what should be true, what must not change, and what is out of scope.

**Plan:** Decide what exactly to build, how, and in what order. John, the Product Manager, writes the PRD when one is needed. Sally, the UX Designer, defines how the product looks and behaves. Winston, the System Architect, settles the shared technical rules. Sofia, the Product Owner, turns all of it into numbered requirements and ordered, buildable stories.

**Build and verify:** Build it, story by story. Amelia, the Developer, and the `bmad-build` skill plan, write, review, test, and commit each story. A build always stops at `built`; a person checks the result and marks the story done.

**Learn and adjust:** Review each finished epic against what it set out to deliver, and route changes back into the plan instead of patching code. The retrospective delivers a verdict; Sofia validates and closes the epic, or replans when requirements have moved.

The most important sentence about the activities is this: **they are not a sequence.** A small fix starts at Build and verify. A rough idea starts at Clarify. A change in the middle of a project starts at Learn and adjust. You can return to any activity at any level, and most work never touches every skill. The investment still compounds — every hour spent settling a decision in Plan prevents hours of rework in Build — but you only pay for the planning the work actually needs.

## The Ticket Is the Spec

The four activities share one thing: the **ticket tree**, a folder structure inside your project where BMad stores what you decided. It has up to four levels:

| Level | What it is | Holds |
|---|---|---|
| **Program** *(optional)* | Several related initiatives sharing outcomes or cross-team rules | Its initiatives, in build order |
| **Initiative** | Several capabilities toward one outcome, such as a new product or a feature set | Its epics, in build order |
| **Epic** | One cohesive capability a person can see working by itself (it can also stand alone) | Its stories, in build order |
| **Story** | One complete capability a person can verify end to end; also a spike or a bug | Nothing below it; a build plan records its progress |

Each initiative and epic file is the single source of truth at its level. It records numbered requirements, the constraints that apply everywhere, what done looks like, what is out of scope, and links to the shared UX and architecture documents a coding session needs. Every skill that works on a ticket reads it first and trusts it, so later sessions do not have to re-read raw transcripts or long background notes. In earlier versions, the same knowledge was spread across a PRD, an `epics.md` file, story files, and a `sprint-status.yaml`; version 7 folds it into one tree that you can keep in Git or sync with GitHub Issues, Jira, Linear, Notion, or Trello.

## Where BMad Fits in the AI Development Landscape

The AI development tool market is crowded. Code completion tools, AI pair programmers, chat-based assistants, autonomous coding agents — the landscape is evolving rapidly. Understanding where BMad sits in this landscape clarifies what it is for.

Most AI coding tools operate at the **implementation layer**: they help write code faster, catch bugs sooner, or suggest completions in real time. They are excellent at tactical assistance and improve developer productivity. But they operate within whatever context already exists — they assume requirements are understood, architecture is decided, and the developer knows what to build.

BMad operates at the **planning and context layer**, and it runs *inside* those tools rather than next to them. It helps teams figure out what to build, why, how, and in what sequence — before implementation begins and throughout it. BMad does not compete with your coding agent; it is the layer that makes your coding agent more effective by giving it better context to work within.

A BMad-structured project, by the time a story reaches Build and verify, has a ticket with numbered requirements, the shared architecture and UX documents it links to, an `AGENTS.md` with the project's rules, and a story file with explicit acceptance criteria. A coding agent — or a human developer using any AI tool — is far more effective with that context than without it.

## A Day in the Life of a BMad Project

The best way to understand what BMad does is to follow a project through it from beginning to end. Here is a compressed version of what a typical small product development project looks like inside the framework: a user management service built with Quarkus, Angular, and Keycloak — the example this book returns to throughout.

**Week 1 — Clarify and Plan**

The product manager opens her coding tool and asks the BMad Agent to start a new initiative called `user-management`. From then on, every document and ticket lands in that initiative's folder. The concept is clear enough to skip brainstorming but not so battle-tested that a Working Backwards challenge seems unnecessary, so Mary writes a PRFAQ with her. The press release is awkward the first time — the headline is vague, the value proposition requires three sentences to explain. Mary pushes back. The second attempt is sharper. By the time the FAQ is complete, three assumptions have been surfaced that nobody had explicitly acknowledged.

John writes the PRD from the PRFAQ over two sessions. The first covers users, outcomes, and the functional scope. The second covers the things the first pass left implicit — performance, security, integration — and turns them into invariants the product must never break. John marks every guess as an `[ASSUMPTION]`; the product manager confirms or corrects them one by one. A validation pass flags two gaps. Both are addressed.

**Week 2 — Requirements, Architecture, and Stories**

Sally designs the login, registration, and profile screens and writes the experience and design rules the Angular front end will follow. Sofia distills the PRD and the UX documents into numbered requirements in the initiative file and slices the work into thin epics: authentication first, then profile management, then administration.

Winston writes the shared architecture. He asks about the deployment model — the PRD specified Kubernetes but not whether native compilation was required for startup time targets. The product manager confirms: startup time matters because the service auto-scales. Winston records the native compilation decision, its alternatives, and its consequences, alongside the service boundaries, data model, and security rules every epic must follow.

Sofia adopts the architecture into the plan and runs *epic inception* on the first epic: she expands its outline and writes full story files with precise, testable requirements. Because she works from the architecture, each story cites the decisions and contracts it must obey: not "implement password reset" but precise, testable requirements — when a user submits an address, the service asks Keycloak to send an update-password email; when the address is unknown, the form shows the same confirmation — linked to the decision that Keycloak owns identity and to the exact screen states in Sally's design. The later epics stay thin until their turn comes, so lessons from the first epic can still reshape them.

**Weeks 3–6 — Build and Verify, Learn and Adjust**

Each story is built in a fresh session with `bmad-build`. It reads the story, the linked architecture and UX rules, and `AGENTS.md`, writes a build plan, implements it, reviews its own work, runs the tests, and commits — then stops at `built`. The developer checks the result and tells Sofia to mark the story done. For the authentication stories, the team runs an additional thorough `bmad-code-review`, which catches a missed edge case in the token refresh flow. When a reviewer finds the agent repeating a convention mistake, `bmad-project-context` records it as a rule in `AGENTS.md` so it does not happen again.

At the end of each epic, Amelia runs the retrospective across the epic's whole change and delivers a verdict, and Sofia closes the epic. The project ships in week 6 with a codebase that a new developer can understand by reading the initiative file, the shared architecture document, `AGENTS.md`, and the ticket tree.

The outcome is not unusual. It is what consistently planned, consistently documented, consistently reviewed development looks like.

## What BMad Looks Like in Practice

For developers who learn best by seeing the actual tools before the philosophy, here is the core sequence for a new project. One command runs in the terminal; everything else is typed into the chat of your AI coding tool. Depending on the tool, you invoke a skill as `/bmad`, `$bmad`, or by its plain name.

> **Try it now:** The fastest way to learn BMad is to install it on a small side project today. Ask `/bmad What's next?` at every step — the BMad Agent reads your project folder and tells you which skill to run.

```bash
# In the terminal: install BMad into your project (Node.js 22+, Git, and uv required)
npx bmad-method
```

```text
# In the chat of your coding tool
/bmad setup                  # create _bmad/ and confirm module settings
bmad-project-context         # write the agent rules block into AGENTS.md
/bmad What's next?           # ask the BMad Agent where to start

# Clarify (optional)
/bmad-agent-analyst          # Mary: brief, PRFAQ, research, business case

# Plan
/bmad-agent-pm               # John: the PRD
/bmad-agent-ux-designer      # Sally: UX design, if there is a user interface
/bmad-agent-po               # Sofia: initiative requirements and epics
/bmad-agent-architect        # Winston: shared architecture
/bmad-agent-po               # Sofia: epic inception, stories for the next epic

# Build and verify (repeat for each story, each in a fresh chat)
bmad-build                   # plan, code, review, test, commit; stops at "built"
bmad-code-review             # optional independent review
/bmad-agent-po               # tell Sofia the story is done

# Learn and adjust (once per epic)
bmad-retrospective           # review the finished epic and give a verdict
/bmad-agent-po               # Sofia validates and closes the epic
```

Most of these steps run in a fresh chat session, and each writes files that the next one reads. The continuity is in the files, not in the conversation history. Here is the operational heart of BMad. And none of it is mandatory: a single clear change goes straight to `bmad-build` with no planning documents at all.

## Common Misconceptions

**"BMad is just a prompt collection."**

This mischaracterises what the framework does. A collection of prompts produces inconsistent results depending on how you phrase each question. BMad's skills are structured processes — sequences of steps, each producing specific artefacts, each validating what came before, backed by helper scripts that keep the ticket tree consistent. The quality comes from the structure, not from the prompts in isolation.

**"BMad only works for large projects."**

`bmad-build` takes a single clear change straight from your description to a committed, reviewed result, with no PRD, no architecture document, and no tickets. The philosophy — build context before building software — applies at every scale. The overhead scales with the size and stakes of the work; the principle does not.

**"I have to learn dozens of commands first."**

You do not. Version 7 has one front door: the BMad Agent, `bmad`. Ask it in plain words what you want to do, and it answers from the modules installed in your project, names the next step, and runs it for you on request. The specialist agents work the same way: describe what you need and they pick the right document or workflow.

**"BMad replaces the development team."**

It replaces nothing. It structures collaboration. The product manager still defines requirements. The architect still designs the system. The developer still checks and accepts every story. BMad provides the scaffolding that makes each person's work more precise and each handoff more explicit. A BMad project with a weak product manager will produce weak requirements. A BMad project with a weak architect will produce weak architecture. The framework amplifies the quality of the thinking you bring to it.

**"The AI will make decisions I don't understand."**

Every significant decision in a BMad project is either made by you (in response to an agent's coaching) or surfaced to you for resolution — as an `[ASSUMPTION]` tag in a document, an open question in a ticket, or a build that stops and reports why it cannot proceed safely. The agents facilitate and execute. They do not decide. The architecture document contains your decisions, documented. The tickets contain your requirements, refined. The code contains your conventions, applied consistently. And no story is ever marked done by an agent on its own.
