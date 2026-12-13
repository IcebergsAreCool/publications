# Chapter 2: GitHub Copilot in 2026 — From Autocomplete to Agent Platform

GitHub Copilot launched in 2021 as inline completions. Five years later it is best understood not as one product but as **a platform with several surfaces**, all built on the instructions, agents, skills, MCP, and hooks from Chapter 1. The most common source of confusion in teams adopting it is no longer which chat mode to pick. It's **where an agent session runs** — on a developer's machine, where someone watches it, or in the cloud, where nobody does. This chapter explains what's actually different underneath each surface, not just what button you click to reach it.

## 2.1 The surfaces

```mermaid
flowchart LR
    subgraph LOCAL["On your machine (you watch it work)"]
        IDE["IDEs<br/>completions, chat,<br/>agent mode, plan"]
        COPCLI["Copilot CLI<br/>agent in the terminal"]
        APP["GitHub Copilot app<br/>parallel agent sessions"]
    end
    subgraph CLOUD["On GitHub (in the background)"]
        CITC["Copilot in the cloud<br/>chat + cloud agent:<br/>task → branch → PR"]
        REVIEW["Copilot code review"]
        AUTO["Automations and<br/>agentic workflows"]
    end
    subgraph INT["Integrations"]
        MOBILE["GitHub Mobile"]
        CHATOPS["Slack, Teams, Jira,<br/>Linear, Azure Boards"]
    end

    IDE -.same files.- COPCLI
    COPCLI -.built on.- APP
    IDE -->|delegate| CITC
    COPCLI -->|copilot --cloud| CITC
    APP -->|cloud session| CITC
    INT --> CITC
    CITC --> REVIEW
    AUTO --> CITC
```

**Inline completions** are the original product: ghost text as you type, plus next edit suggestions, driven by the file's local context and a lightweight index of the repository. There's nothing to *build* here — no agent, skill, or tool applies — but repository instructions are ambient context, so a well-written `copilot-instructions.md` can shape even these suggestions.

**Copilot in IDEs** — VS Code, Visual Studio, JetBrains IDEs, Eclipse, Xcode — adds chat and **agent mode**. In agent mode, Copilot plans a task, decides which files to touch, runs terminal commands, watches for compile and test failures, and iterates, all inside your IDE where you can interrupt or steer at any point. Mechanically, it's the agentic loop from Section 1.1, running synchronously, with your editor as the observation surface a human is (implicitly) watching. That "implicitly watching" property does real safety work: most developers notice within seconds if the agent starts editing a file it has no business touching. VS Code adds plan mode, parallel sessions in an Agents window, a choice of agent harnesses, and agents that run in Dev Containers or on remote machines. Feature coverage varies by IDE; VS Code leads, and JetBrains, Eclipse, and Xcode have several features in preview.

**Copilot CLI** brings the same kind of agent to the terminal. It reads the same custom agent, skill, and hook files described in Part II, plus personal ones under `~/.copilot/`, so an agent your team defines once in `.github/agents/` works whether a developer invokes it from VS Code or from a terminal on a remote box. It ships built-in agents (`explore`, `task`, `general-purpose`, `code-review`, `research`, `rubber-duck`, `security-review`), runs subagents with `/fleet`, plans with `/plan`, and can run in **autopilot** without asking between steps. It asks for permission before running tools, which a developer can loosen — up to `--allow-all` (also `--yolo`) — and administrators can forbid that bypass (Chapter 18.9). It's also where **local sandboxing** (`/sandbox enable`) lives, and where `copilot --cloud` starts a session in a cloud sandbox instead of on your machine.

**The GitHub Copilot app** is a desktop application built on Copilot CLI, for directing several agents at once. Each session gets its own Git worktree and branch; you choose per session whether it's **Interactive**, **Plan** (the agent plans, you approve), or **Autopilot**; and you can run any session locally, in a local sandbox, or in a cloud sandbox. It adds projects that coordinate work across repositories, saved automations, and canvases where people and agents work on a shared artifact.

**Copilot in the cloud** is the asynchronous surface on GitHub.com and GitHub Mobile. Since October 2026 it combines chat and delegated agent work in one session: you ask questions about a repository, then ask Copilot to change it, and the **cloud agent** works independently in a GitHub-hosted environment — cloning the repository, making changes, running your build and tests, checking its own work — and returns a branch or a pull request. You are not watching it work. This is the surface Part IV's case study leans on most, and it carries the most structural safety machinery: an ephemeral environment, a network firewall, hooks, and a pull request gate that preserves human approval however autonomous the middle of the process becomes. Part III covers it in depth.

**Copilot code review** reviews pull requests, including the ones the cloud agent opens. It gathers context from the whole repository, can use skills and read-only MCP tools, comes in **Lite**, **Balanced** (the default), and **Max** effort levels, and can hand its suggestions to the cloud agent to apply. Be precise about what it is: a genuinely useful second pass that makes human review faster and better informed. By default its reviews don't count toward required approvals; a setting called **Copilot approvals** can change that, and Chapter 12.7 explains why most teams shouldn't.

**Automations and agentic workflows** start cloud agent work on a schedule or an event, with no person starting each run (Chapter 11). **Integrations** — GitHub Mobile, Slack, Microsoft Teams, Jira, Linear, Azure Boards, Raycast — are ways to start and follow cloud sessions from where people already work. And **third-party coding agents** (Anthropic Claude and OpenAI Codex) and partner **agent apps** can be assigned work alongside Copilot (Chapter 10.4).

The first edition also covered GitHub Spark. It's no longer documented as part of Copilot, so this edition leaves it out.

## 2.2 The decision that matters: local session or cloud session

Every other choice in this book — which agent to define, which skill to write, which hook to add — comes back to where the session runs.

| | Local session (IDE agent mode, Copilot CLI, Copilot app) | Cloud session (cloud sandbox or Actions) |
|---|---|---|
| **Runs** | On your machine, in real time | In a GitHub-hosted environment, in the background |
| **You** | Watch, steer, approve tool calls, interrupt | Delegate; steer if you check in; review the result later |
| **Trigger** | A prompt | An issue, a prompt on GitHub or in a client, an `@copilot` mention, an automation |
| **Best for** | Exploratory work, active pairing, ambiguous tasks | Well-scoped tasks: bug fixes, tests, small refactors, a specified feature |
| **Output** | Edits in your working tree | A branch and a pull request, validated and checked |
| **Consumes** | AI credits | AI credits **and** compute (sandbox or Actions minutes) |
| **Human-in-the-loop safety** | Continuous — you notice deviation within seconds | None during the run — safety must be structural (Part III) |
| **Isolation** | Your machine, unless local sandboxing is on (it's off by default) | An isolated, ephemeral environment, destroyed afterwards |
| **Credential exposure** | Whatever your own session can reach | Only what the environment is explicitly given |
| **If the task is vague** | You notice immediately and redirect | It spends time and credits on the wrong interpretation before you see the PR |
| **Rollback** | Undo in your editor, or discard the working tree | Close the PR; nothing has touched a protected branch |

AI credits replaced premium requests as Copilot's unit of usage, so older material that talks about premium requests is describing the same idea.

A practical architect's rule of thumb: **work locally when you're actively building and want to steer; delegate to the cloud when the task is well-scoped enough to write as a clear issue.** Don't hand the cloud agent "improve performance across the codebase" — it has no stopping condition, and because nobody is watching, nobody catches that it's gone off the rails until credits and compute have been spent and a large diff needs to be discarded. Do hand it "add null-checks and a unit test for `ClaimValidator.validate()`; see issue #482 for the edge cases" — a task explicit enough that an autonomous run has little room to misinterpret.

One more distinction to internalize: a local agent's reach is bounded by *what your machine and session can reach*. If your laptop can connect to production systems, so, in principle, can an agent running on it — unless you turn on local sandboxing, which restricts the filesystem, network, and credentials its commands can use. A cloud session starts from nothing and is granted access explicitly, through setup steps, Agents secrets, and MCP configuration (Chapter 9 and Chapter 6). That makes the cloud agent, by default, *more* restricted than a developer's own machine, not less — provided nobody hands it broad credentials. Keep it that way; Chapter 18 covers how teams accidentally undo this default.

The line between the two is blurrier than it used to be. A local CLI session in autopilot runs unattended on your machine, with your credentials — the worst of both columns unless it's sandboxed. A cloud sandbox session can be steered from your IDE as if it were local. When this book says "local" or "cloud," it means where the session's commands execute and with what access, not which window you typed into.

## 2.3 Where each customization plugs in

Not every surface reads every customization. This trips people up constantly, so here is the map as of December 2026.

| Customization | IDE (VS Code) | Copilot CLI | Cloud agent | Code review |
|---|---|---|---|---|
| `.github/copilot-instructions.md` | ✅ | ✅ | ✅ | ✅ |
| `.github/instructions/**/*.instructions.md` | ✅ | ✅ | ✅ | ✅ |
| `AGENTS.md` (also `CLAUDE.md`, `GEMINI.md`) | ✅ `AGENTS.md` | ✅ | ✅ | ✅ (also `REVIEW.md`) |
| Organization instructions | — | — | ✅ | ✅ |
| Custom agents (`.github/agents/*.agent.md`) | ✅ | ✅ | ✅ (selectable per task) | — |
| Skills (`.github/skills/*/SKILL.md`) | ✅ | ✅ | ✅ | ✅ (read from the PR branch) |
| Hooks (`.github/hooks/*.json`) | Preview | ✅ | ✅ (subset of events) | — |
| MCP servers | `mcp.json` | Personal and project config | Repository settings, agent profiles | Repository settings, read-only tools |

The GitHub Copilot app is built on Copilot CLI and supports repository hooks, hooks from plugins, global instructions, MCP servers, and skills; check its documentation for the rest.

Code review not reading custom agents isn't an oversight. Reviewing a fixed diff and producing comments is a different task shape from "adopt a persona and pursue a goal," so there's no natural place for a persona with tools to plug in. It does read skills, because "how do we review a Flyway migration in this repository" is exactly the on-demand procedural knowledge skills carry — and it reads them, along with instructions, from the pull request's branch, which Chapter 12.7 explains matters for security.

Two more rows are worth knowing even though this book uses them less: **prompt files** (`.github/prompts/*.prompt.md`), reusable prompt templates you invoke by hand in IDEs, and **plugins**, which bundle skills, agents, hooks, and MCP configuration for installation as one unit (Chapter 9.6).

We'll build one of each of the main building blocks for a real feature in Part IV. First, Part II explains each row of that table in depth; Part III covers the cloud environment they run in; and Chapter 18 revisits every row from the angle of "what could go wrong here, and what's the corresponding control."
