# Chapter 2: GitHub Copilot in 2026 — From Autocomplete to Agent Platform

GitHub Copilot launched in 2021 as inline completions. Five years later it is best understood not as one product but as **a platform with five distinct surfaces**, all built on the same instructions/agents/skills/MCP substrate from Chapter 1. Confusing two of these surfaces — especially "agent mode" and "coding agent" — is the single most common source of confusion in every team adopting Copilot, so this chapter goes deeper than a feature list: it explains what's actually different underneath each surface, not just what button you click to reach it.

## 2.1 The five surfaces

```mermaid
flowchart LR
    subgraph IDE["Editor-integrated (synchronous)"]
        COMPLETE["Inline completions<br/>('ghost text')"]
        CHAT["Copilot Chat — Ask / Edit"]
        AGENTMODE["Agent mode<br/>(autonomous, multi-file,<br/>you watch it work)"]
    end
    subgraph CLI["Terminal"]
        COPCLI["Copilot CLI<br/>(agent mode outside the editor)"]
    end
    subgraph CLOUD["Cloud (asynchronous)"]
        CODINGAGENT["Coding agent<br/>(issue → branch → PR,<br/>runs in GitHub Actions sandbox)"]
        REVIEW["Copilot code review<br/>(reviews diffs, can hand off<br/>fixes to coding agent)"]
        SPARK["GitHub Spark<br/>(NL → prototype app)"]
    end

    COMPLETE -.shares model & context.- CHAT
    CHAT --> AGENTMODE
    AGENTMODE -.same agent/skill defs.- COPCLI
    AGENTMODE -.delegate.-> CODINGAGENT
    CODINGAGENT --> REVIEW
```

**Inline completions** are the original product: ghost text as you type, driven by the file's local context plus, increasingly, a lightweight index of the rest of the repository. There's genuinely nothing to *build* here — no agent, no skill, no tool applies — but it's worth understanding that inline completions and every other surface in this list share the same underlying model family and, in many configurations, the same repository context. A well-written `copilot-instructions.md` can subtly shape even ghost-text suggestions, not just chat and agent responses, because the instructions file is treated as ambient repository context regardless of which surface is asking.

**Copilot Chat** has three modes, selected from a dropdown in VS Code, JetBrains, or Visual Studio: **Ask** (question answering, no edits — the model reads, reasons, and replies in prose, useful for "explain this function" or "what would break if I removed this interface"), **Edit** (targeted, reviewed edits to files you explicitly name or select — you stay in control of scope, and every change appears as a diff you accept or reject file by file), and **Agent** (autonomous, multi-step, multi-file). The distinction between Edit and Agent is really a distinction in *scope of authority*: Edit mode is told exactly which files it may touch; Agent mode decides that for itself as part of planning the task, which is strictly more powerful and therefore strictly more in need of the tool-scoping and instruction discipline this book spends most of its pages on.

"Agent mode" is this third chat mode — it plans a task, decides which files to touch, runs terminal commands, watches for compile or test failures, and iterates, all inside your IDE session where you can interrupt or steer it at any point. Mechanically, this is the agentic loop from Section 1.1, running synchronously: plan, act, observe, repeat, with your IDE window as the observation surface a human is (implicitly) also watching. That "implicitly watching" property is doing real safety work — most developers notice within a few seconds if agent mode starts editing a file it has no business touching, and can hit stop. This is not available in the asynchronous surfaces below, which is precisely why they need stronger structural controls instead.

**Copilot CLI** brings the same agent-mode engine to the terminal, outside any IDE — useful for headless environments, CI debugging sessions, or engineers who live in a terminal. It reads the same custom agent and skill files described in Part II, which is a genuinely useful property: an agent or skill your team defines once in `.github/agents/` or `.github/skills/` works identically whether a developer invokes it from VS Code's chat panel or from a terminal session over SSH into a remote dev box. The CLI surface also tends to be where engineers first reach for skills with `allowed-tools: [shell]`, since terminal work is inherently shell-heavy — which makes the CLI a good place to be extra deliberate about the skill-auditing discipline in Chapter 5.5 and Chapter 13.

**Coding agent** (sometimes called "Copilot cloud agent," previously "Copilot Workspace") is the asynchronous surface: you assign it a GitHub issue, or start a task from the Agents panel on github.com, and it works independently in an ephemeral GitHub Actions-backed sandbox — cloning the repo, making changes, running your build and tests, self-reviewing its own diff — and returns a pull request. You are not watching it work. This is the surface Part III's case study leans on most heavily, and it is the surface this book means whenever it says **"cloud agent."** Because there's no human watching in real time, this surface carries the most structural safety machinery of any of the five: the sandbox itself is ephemeral and destroyed after the run, a network firewall bounds what the agent can talk to (Chapter 7.3), and every change still lands as a pull request rather than a direct commit to a protected branch, preserving the human approval gate regardless of how autonomous the middle of the process becomes.

**Copilot code review** inspects pull requests (including ones the coding agent itself opened), and can hand suggested fixes directly to the coding agent to generate a follow-up commit. It's worth being precise about what this is and isn't: it is a genuinely useful second pass that gathers fuller project context than a typical human skim of a diff, but it is not a security control and should not be treated as satisfying any compliance requirement for human code review — it's a tool that makes the human review faster and more informed, not a replacement for it.

**GitHub Spark** generates a working application prototype from a natural-language description, with a live preview. It's a fast on-ramp for greenfield ideas but isn't where teams build production Quarkus/Angular systems, so we won't return to it beyond noting that Spark-generated prototypes should go through the exact same onboarding into `copilot-instructions.md`-governed, reviewed development as any other new codebase before they're trusted with real data.

## 2.2 The decision that matters: agent mode vs. coding agent

Every other choice in this book — which agent to define, which skill to write — comes back to this one decision, so it's worth a dedicated table, expanded here with the operational and risk dimensions that the Chapter 1 version only gestured at.

| | Agent mode (IDE / CLI) | Coding agent (cloud) |
|---|---|---|
| **Runs** | In your editor/terminal session, in real time | In a GitHub Actions sandbox, in the background |
| **You** | Watch, steer, interrupt | Walk away; review the resulting PR later |
| **Trigger** | A chat prompt | An assigned issue, or a task from the Agents panel |
| **Best for** | Exploratory work, active pairing, ambiguous tasks | Well-scoped, well-described tasks: bug fixes, adding tests, small refactors, implementing a spec'd feature |
| **Output** | Live file edits in your working tree | A pull request, with tests run and a self-review already attached |
| **Consumes** | Premium requests | Premium requests **and** GitHub Actions minutes |
| **Human-in-the-loop safety** | Continuous — you notice deviation within seconds | None during the run — safety must be structural (firewall, tool scoping, sandboxing) |
| **Credential exposure** | Whatever your own IDE session has access to | Whatever the sandbox environment and MCP configuration grant it — should be scoped narrower than a developer's own laptop, not identical to it |
| **Failure mode if scope is vague** | You notice immediately and redirect it | It can burn a lot of time and Actions minutes on the wrong interpretation before you see the PR |
| **Rollback** | Undo in your editor, or discard the working tree | Close the PR; nothing has touched a protected branch |

A practical architect's rule of thumb: **use agent mode when you're actively building and want to steer; use the coding agent when the task is well-scoped enough to write as a clear issue.** Don't hand the coding agent an issue like "improve performance across the codebase" — it has no stopping condition and will produce a sprawling, unreviewable diff, and because it's running unattended, nobody will catch that it's gone off the rails until Actions minutes have already been spent and a large diff needs to be discarded. Do hand it "add null-checks and a unit test for `ClaimValidator.validate()`, see issue #482 for the exact edge cases" — a task small and explicit enough that even a fully autonomous run has little room to misinterpret it.

One more distinction worth internalizing: agent mode's tool access is bounded by *what your IDE session is already authenticated as* — if your logged-in dev environment can reach production systems, so, in principle, can agent mode running inside it. The coding agent, by contrast, runs in a sandbox that starts from nothing and is granted access explicitly, via `copilot-setup-steps.yml` and MCP configuration (Chapter 7 and Chapter 6) — which means the coding agent is, by default, *more* restricted than a developer's own machine, not less, provided you don't go out of your way to hand it broad credentials. Keep it that way; Chapter 13 covers exactly how teams accidentally undo this default.

## 2.3 Where instructions, agents, skills, and MCP plug into each surface

Not every surface reads every customization file. This trips people up constantly, so here is the authoritative map as of mid-2026, expanded with a note on *why* each gap exists rather than just listing it.

| Customization | Agent mode (IDE) | Copilot CLI | Coding agent (cloud) | Code review |
|---|---|---|---|---|
| `.github/copilot-instructions.md` | ✅ | ✅ | ✅ | ✅ |
| `AGENTS.md` | ✅ | ✅ | ✅ (primary source for agentic runs) | ✅ |
| `.github/agents/*.agent.md` (custom agents) | ✅ | ✅ | ✅ (assignable) | — |
| `.github/skills/**/SKILL.md` (Agent Skills) | ✅ (Insiders/GA rollout) | ✅ | ✅ | ✅ |
| MCP servers | ✅ | ✅ | ✅ (via `copilot-setup-steps.yml` / repo MCP config) | ✅ (configurable) |

Code review not reading custom agent definitions isn't an oversight — code review is a fundamentally different task shape (inspect a fixed diff, produce comments) than "adopt a persona and pursue a goal," so there's no natural place for a persona-with-tools to plug in; code review does, however, read skills, because "how do we review a Flyway migration in this repo" is exactly the kind of on-demand procedural knowledge skills are meant to carry.

We'll build one of each of these for a real feature in Part III. First, Part II explains each row of that table in depth — and, in Chapter 13, revisits every one of these rows specifically from the angle of "what could go wrong here, and what's the corresponding control."
