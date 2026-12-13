# Chapter 1: The AI Coding Agent Ecosystem

Before 2025, "using AI to code" meant one thing: autocomplete. You typed, a model suggested the next few tokens, you pressed Tab. Everything since has been an attempt to give that same model **agency** — the ability to plan, use tools, take multiple steps, and finish a task without a human approving every keystroke.

That shift produced a new vocabulary. It's genuinely confusing at first because five vendors (GitHub, Anthropic, OpenAI, Cursor, Google) each shipped a slightly different version of the same six ideas, under different names, on different timelines. This chapter defines the concepts in vendor-neutral terms, in more depth than a quick glossary would give you, because every design decision in Part II and every architectural choice in Part IV traces back to getting this mental model right. Chapter 2 then maps it onto GitHub Copilot specifically.

## 1.1 From completion to agency: what actually changed

It's worth spending a moment on *why* the industry moved from completion to agency, because the reasons explain the shape of the tooling that resulted.

A pure completion model has one job: given the text before the cursor, predict the most plausible continuation. It has no memory of what it did five seconds ago beyond what's still visible in the prompt, no ability to check whether its suggestion actually compiles, and no way to correct course if it guessed wrong — the human is the entire feedback loop. This is fast and low-risk, but it caps out quickly: it can finish a line, sometimes a function, rarely a feature.

An **agentic loop** changes the shape of that interaction into something closer to how a human developer actually works:

```mermaid
flowchart LR
    Plan["1. Plan<br/>(break the goal into steps)"] --> Act["2. Act<br/>(call a tool: edit a file,<br/>run a command, query an API)"]
    Act --> Observe["3. Observe<br/>(read the tool's result:<br/>test output, compiler error,<br/>file contents)"]
    Observe --> Decide{"Goal met?"}
    Decide -- No --> Plan
    Decide -- Yes --> Done["4. Done<br/>(summarize, open PR,<br/>hand back to human)"]
```

Every "agent" in this book — whether it's Copilot's agent mode in your IDE or its cloud agent — is, mechanically, a loop like this one, running until the model decides the goal is met, it hits an iteration limit, or a human intervenes. The building blocks in the rest of this chapter are best understood as **the different ways you can shape what happens inside that loop**: what context is visible at each turn, which tools are callable, what checks run around each step, and where the loop physically executes.

## 1.2 The six building blocks

```mermaid
flowchart TB
    subgraph ctx["Always-on Context"]
        INSTR["Instructions<br/>(house rules, style, architecture)"]
    end
    subgraph pers["Invoked Personas"]
        AGENT["Agents<br/>(named specialists with a<br/>scoped toolset and prompt)"]
    end
    subgraph know["On-demand Knowledge"]
        SKILL["Skills<br/>(procedures, scripts,<br/>templates — loaded when relevant)"]
    end
    subgraph act["Execution"]
        TOOLS["Tools & Scripts<br/>(shell, file edit, test runner,<br/>custom CLI scripts)"]
        MCP["MCP Servers<br/>(external systems: DBs, ticket<br/>trackers, internal APIs)"]
    end
    subgraph ctl["Deterministic Control"]
        HOOK["Hooks<br/>(commands that run at fixed<br/>points: allow, deny, log)"]
    end
    subgraph run["Runtime"]
        SYNC["Synchronous runtime<br/>(IDE chat / CLI session)"]
        ASYNC["Asynchronous runtime<br/>(cloud sandbox, CI-style)"]
    end

    INSTR --> AGENT
    AGENT --> SKILL
    AGENT --> TOOLS
    AGENT --> MCP
    SKILL --> TOOLS
    HOOK -.guards.-> TOOLS
    HOOK -.guards.-> MCP
    AGENT --> SYNC
    AGENT --> ASYNC
```

Let's take each of these in more depth than a one-line definition allows, because the distinctions between them are precisely where teams get the design wrong.

**Instructions** are passive, always-on context: coding standards, architectural conventions, "we use constructor injection, never field injection." They are injected into *every* request regardless of what the user asked, which is both their strength and their limitation. The strength: you never have to remember to mention them — a brand-new contributor's very first prompt in the repo is already shaped by them. The limitation: because they're always present, they consume context budget on every single turn, and if they grow too long or too specific, they start crowding out the actual task at hand, or worse, start contradicting each other. Think of instructions as the employee handbook: essential, but nobody wants a 400-page one, and the parts that matter most are the parts that are genuinely general — true on page 1 and true on page 400.

**Agents** are named, invocable personas. An agent bundles a system prompt, a restricted toolset, and often a specific model choice, into something you can address directly — `@security-reviewer`, `@quarkus-architect`. Unlike instructions, an agent is *opt-in*: you (or an orchestrating agent) explicitly select it, and once selected, that agent's prompt and tool restrictions govern the session until you switch. This opt-in property is what makes agents useful for **role separation**: a reviewer agent that structurally cannot edit files is a meaningfully different guarantee than "an agent that has been asked, in its prompt, not to edit files" — prompts can be argued with by cleverly crafted input; tool restrictions cannot. Think of an agent as a specific employee with a job title and an access badge that physically doesn't open certain doors, not just a name tag that says "please don't go in there."

**Skills** are on-demand procedural knowledge: a folder containing a `SKILL.md` description plus optional scripts, templates, and reference docs. Skills are not loaded automatically into context the way instructions are; the agent scans available skill *descriptions* — lightweight, cheap to keep in view — and decides which ones are relevant to the current task, then loads only that skill's full content, a mechanism usually called **progressive disclosure**. This two-tier loading is the entire reason skills scale where a giant instructions file doesn't: you can have a hundred skills registered in a repository and the context cost of the 99 that aren't relevant to the current task is just their one-line descriptions, not their full bodies. Think of a skill as a runbook or playbook sitting in a shared drive: nobody memorizes it, but everyone knows how to find and follow it when the situation calls for it, and — critically — the org can keep adding runbooks without every existing runbook getting harder to find.

**Tools, Scripts, and MCP servers** are how an agent actually *does* things — edit a file, run `mvn test`, call an internal REST API, query Postgres. Some tools are built into the platform (file edit, shell, web search). Others are supplied by **MCP (Model Context Protocol)** servers, an open, vendor-neutral protocol for exposing a system's capabilities as tools an agent can call. A script bundled inside a skill (e.g., a `validate.sh`) is the simplest possible "tool": deterministic code the agent runs instead of reasoning its way through a task freehand — and this distinction matters more than it looks. A model reasoning its way through "check whether this port is free" character-by-character is slower, more expensive, and more error-prone than the same model running `lsof -i :8080` and reading the output. Wherever a task has a deterministic, scriptable answer, a tool or script beats a paragraph of reasoning every time; skills exist partly to package that judgment call once so every future invocation benefits from it.

**Hooks** are the one building block the model doesn't read. A hook is a command — a shell script, usually — that the platform runs at a fixed point in the loop: before a tool call, after it, when the session starts, when the agent wants to stop. It receives a structured description of what's about to happen and, at some of those points, returns a decision: allow this shell command, deny that one, don't stop until the build is green. Everything else in this list *shapes what the model decides*; hooks *check what it does*, in code it can't argue with. That makes them the natural home for rules that must hold even when the model has been misled, and a poor home for anything that's really a style preference. Think of a hook as the pre-commit check or the CI gate: it doesn't teach anyone anything, it just refuses to let certain things through.

**Runtime** is where the agent actually executes: synchronously, inside your editor or terminal, watching every step and able to interrupt; or asynchronously, in a GitHub-hosted cloud sandbox or an Actions runner, started from an issue, a prompt, or a scheduled trigger and reports back with a finished pull request, more like a CI job than a chat session. The runtime choice has consequences beyond convenience: a synchronous session has a human in the loop at every step, which is a de facto safety control — a person notices immediately if the agent starts editing the wrong file. An asynchronous run has no such continuous observer; its safety controls have to be structural (tool scoping, hooks, firewalls, sandboxing) rather than relying on a human catching a mistake in real time. We return to this distinction repeatedly in the security discussion in Chapter 18.

## 1.3 Why this decomposition matters

The instinct when you first meet "AI agents" is to cram everything into one giant system prompt: the coding standards, the persona, the task-specific procedure, and the safety rules, all in one block of text handed to a general-purpose chat session. That fails for the same reason a 4,000-line God class fails: it's impossible to reason about, impossible to reuse, every change risks breaking something unrelated, and — specific to this domain — it's impossible to apply *different trust levels* to different parts of it. You cannot give "the coding standards part" fewer privileges than "the persona part" if they're the same undifferentiated blob of text handed to a session with one flat toolset.

The instructions/agents/skills/tools/hooks split is, functionally, **separation of concerns applied to prompting, with the added benefit of separation of privilege**:

| Concept | Scope | Loaded | Analogy | Typical trust level |
|---|---|---|---|---|
| Instructions | Whole repo or path | Always | Coding standards doc | Trusted (repo maintainers) |
| Agent | One session, until switched | On selection | A team member's role | Trusted, but tool-scoped per role |
| Skill | One task | On relevance match | A runbook / SOP | Varies — audit before letting it run scripts |
| Tool / MCP | One action | On invocation | An API client library | Scoped to least privilege, per credential |
| Hook | Every matching event | Always; run by the platform, not read by the model | A CI gate or pre-commit check | Policy — reviewed like code |

An architect designing this system for a team should treat it exactly like designing a package structure: instructions are your `application.properties` — global, boring, load-bearing, and reviewed by whoever owns the repo. Agents are your service classes — one responsibility each, callable by name. Skills are your utility library — reusable, tested, versioned, and subject to the same "who wrote this and did I read it" scrutiny you'd apply to any third-party dependency. MCP servers are your integration layer — talking to systems outside the repo's walls, and therefore the layer where credential scope matters most. Hooks are your filters and interceptors — small, deterministic, and the last thing a request passes before it executes.

## 1.4 Open standards emerging around this stack

As of 2026 the `SKILL.md` format — YAML frontmatter (`name`, `description`, optional `allowed-tools`) followed by markdown instructions, with an optional folder of scripts and references — has become a **de facto open standard**, published at agentskills.io and read, unmodified, by Claude Code, Claude Desktop, the Claude API, Claude Cowork, OpenAI's Codex CLI, Cursor, Google Antigravity, and GitHub Copilot. If your organization builds a skill once, it now runs across most of the major coding agents without rewriting it — a genuinely useful convergence, and the reason this book treats skills as a portable asset rather than a Copilot-only feature. It also means a skill written carelessly, or a skill copied from an untrusted source, carries its risk across every one of those tools too — portability cuts both ways, and we'll come back to this in Chapter 18.

MCP has undergone the same convergence: it started as an Anthropic protocol and is now the common way essentially every agentic coding tool, including Copilot, connects to Jira, Postgres, internal wikis, and design systems. The protocol itself defines a handshake for capability discovery (what tools does this server expose, with what input schema) and invocation (call this tool with these arguments, get this result) — it does *not*, by itself, define authorization policy. Whether a given agent is allowed to call a given MCP tool is a decision made entirely by the platform hosting the agent (Copilot, in our case) and by however the MCP server itself is configured to authenticate. That gap between "the protocol lets you call it" and "you should be allowed to call it" is one of the more common places security assumptions go wrong, and we cover it in depth in Chapter 6 and again in Chapter 18.

Custom agent *definition files*, by contrast, remain less standardized — Copilot's `.agent.md`, Claude Code's subagent format, and Cursor's rules are structurally similar (frontmatter + prompt) but not identical. Expect convergence here too, but don't rely on it yet; if you're building a library of agents you intend to reuse across tools, keep the prose instructions portable (plain markdown, no tool-specific syntax) even while the frontmatter format stays tool-specific.

Hooks show early signs of the same convergence. Copilot's hook files use their own JSON format, but Copilot CLI also reads Claude Code-style hook configuration from `.claude/settings.json` and accepts its event names and matchers — so a team that already guards Claude Code sessions with hooks can often reuse them. Copilot also reads skills from `.claude/skills/` and `.agents/skills/`, not only `.github/skills/`. Portability is becoming a property of the whole stack, not just of `SKILL.md`.

## 1.5 A short history, so the naming makes sense later

It helps to know roughly how we got here, because a lot of the naming in the ecosystem is a fossil record of earlier, narrower ideas that got generalized.

- **2021–2023**: Completion-only tooling (GitHub Copilot's original inline suggestions, and equivalents). No agency, no tools beyond "predict the next tokens."
- **2023–2024**: Chat interfaces bolted onto completion tools. Still mostly Q&A; "Edit" modes appear, letting a model propose a diff to a file you name explicitly, but still no autonomous multi-step behavior.
- **2024–2025**: Agent mode arrives — models get tool access (file edit, shell, test runners) and a loop that lets them iterate without a human approving every micro-step. This is the point where "agent" starts meaning something distinct from "chatbot."
- **Late 2025**: The Agent Skills format is published as an open standard, generalizing what had been ad hoc "custom instructions for a specific task" into a portable, discoverable package.
- **2026**: Cloud-hosted, asynchronous agents (GitHub's cloud agent among them) mature into a reviewable, CI-integrated part of the normal software delivery pipeline, rather than a novelty. Hooks give teams deterministic checks around the agent loop, and on October 28, 2026, GitHub merges chat and delegated agent work on GitHub.com into one experience, **Copilot in the cloud**, with GitHub-hosted cloud sandboxes as the default environment.

Keeping this timeline in mind explains why, for instance, GitHub's asynchronous agent has had several names in a few years: Copilot Workspace (an earlier technical preview), Copilot coding agent, Copilot cloud agent, and now part of Copilot in the cloud. The product kept being rebuilt as the underlying agentic capability matured. This edition uses **cloud agent** for the capability, as GitHub's documentation does, and Chapter 8.1 sorts out the rest of the vocabulary.
