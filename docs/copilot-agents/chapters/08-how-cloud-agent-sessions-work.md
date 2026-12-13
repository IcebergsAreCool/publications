# Chapter 8: How Cloud Agent Sessions Work

This is the surface most architects have in mind when they picture "assign a ticket to AI." It gets a part of its own because it runs somewhere genuinely different from everything else in this book: not your laptop, not your terminal, but a GitHub-hosted environment that is created for a session and thrown away afterwards. Nobody watches each tool call. That one property — unattended, credentialed automation — is why this part spends as much time on environment, network, and review controls as on features.

Part III has five chapters:

- **This chapter** explains the model: what a session is, where it runs, how it starts, how you supervise it, and what it costs.
- **Chapter 9** prepares the environment the session runs in: setup steps, personal dotfiles, secrets, MCP, hooks, and the firewall.
- **Chapter 10** is about delegating work well: writing the task, planning before coding, reviewing the result, and getting it merged.
- **Chapter 11** covers automations and agentic workflows, where no person starts each run.
- **Chapter 12** lists the protections GitHub builds in, and which ones remain your job.

## 8.1 From "coding agent" to "Copilot in the cloud"

The first edition of this book called this surface the **coding agent**, which was the name when it shipped. GitHub then standardized on **Copilot cloud agent** for the capability: an agent that researches a repository, plans, edits code on a branch, runs tests, and opens a pull request, all in a GitHub-hosted environment.

On October 28, 2026, GitHub went one step further and folded chat on GitHub.com and delegated agent work into one experience called **Copilot in the cloud**. Chat and agent work now share a session: you can ask questions about a repository, then ask Copilot to change it, in the same conversation, and continue that conversation from another client. Organizations govern both with a single **Copilot in the cloud** policy instead of separate policies for chat and the agent.

This book uses three terms consistently:

- **Cloud agent** — the capability: Copilot working autonomously in a GitHub-hosted environment.
- **Cloud session** (or just *session*) — one run of it: a conversation and the work done in it, started from one client, working on one branch.
- **Copilot in the cloud** — the product experience and policy that contains both.

You'll still meet "coding agent" in older documentation, blog posts, and some UI strings. It is the same capability.

## 8.2 Client, session, and environment

GitHub's documentation separates three things that are easy to blur together:

- The **client** is where you interact with Copilot: the GitHub website, GitHub Mobile, the GitHub Copilot app, an IDE, Copilot CLI, Slack, Teams, and others.
- The **session** is the conversation and activity: your prompts, Copilot's responses, the tool calls it makes, and the changes it produces.
- The **environment** is where the agent executes its work.

The environment is the decision that matters most for an architect, because it determines which of your configuration applies. There are three:

| | **Cloud** (cloud sandbox) | **Actions** | **Remote** (custom environment) |
|---|---|---|---|
| Where it runs | An isolated, ephemeral Linux environment hosted by GitHub | A GitHub Actions job on a GitHub-hosted, larger, or self-hosted runner | A Linux machine or codespace you register, running the Copilot host `copilotd` |
| Who manages it | GitHub | GitHub, or you for self-hosted runners | You: machine, tools, updates, lifecycle |
| Continue from another client | Yes | No — GitHub website only | — |
| Repositories per session | Several, within one organization | Exactly one | — |
| Setup steps (`copilot-setup-steps.yml`) | Not supported | Supported | Not applicable: you install the tools |
| Personal dotfiles, connectors, personal MCP servers | Supported | Not supported | — |
| Session log visibility | Not shared by default | Shared with everyone who has repository access | — |
| Chat data retention | Life of the account | 28 days | — |
| Time limit | — | 59 minutes, cannot be extended | — |

Where a client lets you choose, **Cloud is the default**. You choose when the session starts and can't change it afterwards. GitHub's rule of thumb: choose **Actions** if the repository depends on something only Actions provides — setup steps (including OIDC sign-in to a cloud provider), larger or self-hosted runners, or Windows — and **Cloud** otherwise.

Some entry points don't offer a choice. **Assigning an issue to Copilot and mentioning `@copilot` on a pull request currently always run on Actions**, and so do the fixes Agent Merge makes (Chapter 10.6). Since issue assignment is the entry point the case study in Part IV uses, the Actions environment — and the setup steps that come with it — remains central to this book.

The difference between a cloud sandbox and *local* sandboxing is worth stating precisely, because the names invite confusion. A **cloud sandbox** moves the whole session off your machine. **Local sandboxing** keeps the session on your machine and restricts what its commands can read, write, and reach, using operating-system isolation (Seatbelt on macOS, bubblewrap on Linux, recent Windows 11 builds). Local sandboxing is available in Copilot CLI (`/sandbox enable`) and the GitHub Copilot app, is off by default, and is covered with the other local controls in Chapter 18.9. Settings for one never apply to the other.

## 8.3 The lifecycle of a session

```mermaid
sequenceDiagram
    participant Dev as Developer / PM
    participant GH as Issue, prompt,<br/>or automation
    participant Env as Environment<br/>(sandbox or Actions runner)
    participant Repo as Repository
    participant PR as Pull request

    Dev->>GH: Assign issue, or start a session
    GH->>Env: Create environment
    Env->>Repo: Clone, run setup steps (Actions)<br/>or copy dotfiles (Cloud)
    Env->>Repo: Read instructions, AGENTS.md,<br/>custom agents, skills, hooks, MCP config
    Env->>Env: Plan, edit, run build and tests
    Env->>Env: Validation: CodeQL, dependency<br/>check, secret scanning
    Env->>PR: Push to one branch, open or update the PR
    Dev->>PR: Review, approve workflows,<br/>request changes or merge
```

Each step deserves a closer look than the diagram conveys:

- **Trigger.** A person assigns an issue, types a prompt, mentions `@copilot`, or an automation fires. Whatever text starts the session — an issue body, a prompt, a Slack message — is the agent's specification, and Chapter 10 is about writing it well. When you assign an issue, Copilot receives the title, description, and the comments that exist *at that moment*; comments added later are not seen, so follow-ups belong on the pull request.
- **Environment boot.** Every session starts from a clean environment. No credentials linger from a previous task, and no previous mistake carries forward. The cost is that each session sets up from scratch, which is what setup steps (on Actions) and dotfiles (in a sandbox) make cheaper — Chapter 9.
- **Context assembly.** Before its first tool call, the agent reads the customization files from Part II: instructions, `AGENTS.md`, the custom agents and skills available to it, the hooks in `.github/hooks/`, and the repository's MCP configuration. It starts with the house rules, the procedures, and the available specialists already in view.
- **Plan, edit, run.** This is the agentic loop from Chapter 1.1, running unattended. The absence of a human observer is exactly why the other controls in this part exist — hooks, the firewall, the ephemeral environment, and the pull request gate at the end are the structural replacement for "a developer notices something's wrong within seconds," which a local session gets for free and a cloud session doesn't.
- **Validation.** Before finishing, the agent runs its changes through CodeQL, checks new dependencies against the GitHub Advisory Database, and runs secret scanning, then tries to fix what they find. Chapter 12.1 covers these checks; they are a quality and security pass, not a substitute for review.
- **Pull request, not commit.** The output is always a branch and a pull request, never a direct commit to a protected branch. This is the most important structural guarantee in the design: however much of the pipeline in Part IV gets automated, the merge to `main` still requires the approvals your branch protection requires of every other contributor.

Not every session ends in a pull request. A session started from a prompt can stay a conversation, or produce changes you review in the session and turn into a pull request yourself. Assigning an issue always produces one.

## 8.4 Where sessions start

Issue assignment is the most structured entry point and, for the reasons in Chapter 10.2, often the best-scoped one. It is one of many:

```mermaid
flowchart TB
    subgraph GH["On GitHub.com"]
        Home["Copilot home page<br/>and Agents tab or panel"]
        Issue["Assign an issue<br/>to Copilot"]
        Mention["@copilot on a<br/>pull request"]
        Security["Security campaign:<br/>assign an alert"]
        Failing["A failing Actions run"]
    end
    subgraph Clients["Other clients"]
        Mobile["GitHub Mobile"]
        App["GitHub Copilot app"]
        IDE["VS Code, JetBrains,<br/>Visual Studio, Eclipse"]
        CLI["Copilot CLI: copilot --cloud<br/>GitHub CLI: gh agent-task create"]
        API["REST API, GitHub MCP server,<br/>Copilot SDK"]
    end
    subgraph Tools["Chat and planning tools"]
        Chat["Slack, Microsoft Teams"]
        PM["Jira, Linear, Azure Boards"]
        Raycast["Raycast"]
    end
    Auto["Automations<br/>(Chapter 11)"]
    Home --> Session["One cloud session<br/>(one branch, at most one PR)"]
    Issue --> Session
    Mention --> Session
    Security --> Session
    Failing --> Session
    Mobile --> Session
    App --> Session
    IDE --> Session
    CLI --> Session
    API --> Session
    Chat --> Session
    PM --> Session
    Raycast --> Session
    Auto --> Session
```

A few of these change how a session starts, not just where you clicked:

- **A prompt from the Copilot home page or the Agents tab** starts a session without a formal issue. You choose the repository, the base branch, the environment, optionally a custom agent and a model, and describe the outcome you want. This is the natural home of the research, plan, and iterate workflow (Chapter 10.3), where you want a plan to steer before any code is written.
- **`@copilot` on an existing pull request** asks the agent to revise that pull request in place — "address the review comments above" — on the same branch rather than a new one. Chapter 17 uses it to route review findings back to the agent.
- **Assigning a security alert from a security campaign** hands a specific finding to the agent. The acceptance criteria are implicit in the alert rather than written out, and it's one of the more common ways a cloud session ends up touching security-sensitive code without anyone writing a bespoke task first.
- **IDE, Copilot app, CLI, and API entry points** start the same kind of session — same environment, same firewall, same repository configuration — from wherever a developer already works. In Copilot CLI, `copilot --cloud` starts an interactive session whose commands run in a cloud sandbox; `gh agent-task create` from the GitHub CLI delegates a task and `gh agent-task list` shows its progress. This matters for adoption (Chapter 19.3) more than for behavior.
- **Chat and planning integrations** — Slack, Teams, Jira, Linear, Azure Boards — let people who never open GitHub start sessions. Treat that as a governance question, not only a convenience: it widens who can trigger the agent, which makes the organization's access settings (Chapter 18.5) more important as adoption spreads. Integrations don't all offer the same features — some only request a pull request rather than the full research-and-plan flow — so check the current documentation for the one you use.

## 8.5 What bounds a session

Regardless of entry point:

- **One branch, at most one pull request per task.** A session works on one branch and can open one pull request. Iterating happens on that branch.
- **Repository scope depends on the environment.** On Actions, a session can change exactly one repository. In a cloud sandbox, a session can work across several repositories in one organization — useful for a contract change that touches a service and its client, and a reason to think about which repositories you let a single session reach.
- **Time.** An Actions session stops after 59 minutes, with no extension. A session that hits the limit mid-task simply stops rather than wrapping up gracefully. That's a second argument, beyond reviewability, for breaking large tasks into smaller ones.
- **Write access.** Without write access to a repository, your Copilot session there is read-only. Only users with write access can start the agent working on a repository.
- **Rulesets.** A ruleset or branch protection rule can stop Copilot from creating or updating pull requests. Administrators can grant Copilot a bypass for the rules that block it — a decision to make deliberately, since a bypass is exactly what branch protection exists to prevent.
- **GitHub only.** The cloud agent works on repositories hosted on GitHub.

## 8.6 Supervising sessions in flight

Once more than one or two sessions run at a time, the questions become operational: what's running, is it on track, and how do I correct it before it finishes?

- **The agents panel and the Copilot home page** list every session you started or that someone else asked Copilot to work on, from any entry point. Opening a session shows its log — the agent's reasoning and every tool call — along with token usage and duration.
- **Steering.** Type into the prompt box below a running session's log to redirect it: "use the existing `ErrorHandler` instead of writing try-catch blocks." Copilot applies the message after its current tool call. Each steering message costs AI credits, and steering isn't available for third-party agents (Chapter 10.4).
- **Continuing elsewhere.** A cloud sandbox session isn't tied to the client that started it. Start it on the web in the morning, check it on GitHub Mobile at lunch, and finish it in VS Code or with Copilot CLI in the afternoon — the files and in-progress work are in the sandbox, and a stopped session keeps a snapshot until you resume it.
- **Sharing.** Actions session logs are visible to anyone with access to the repository. Sandbox sessions are private until you share them, and recipients can view but not steer. That default difference matters when a session's log contains something sensitive, such as content from a private connector.
- **Tracing commits back.** Every commit the cloud agent makes is authored by Copilot, co-authored by the person who started the task, signed, and links to the session log. A reviewer can go from a line of code to the reasoning that produced it.
- **Local sessions, remotely.** A Copilot CLI session running on a developer's machine can be monitored and steered from GitHub with **remote control**, if the organization allows sessions to be stored in the cloud. The machine has to stay online; nothing moves to a sandbox.

## 8.7 Choosing a model

Model choice for a cloud session is made **per session**, not in configuration files. Where an entry point offers a model picker — assigning an issue, `@copilot` on a pull request, the Agents tab or panel, GitHub Mobile, Raycast, Slack, and Teams — you can pick a model and, for models that support it, a reasoning level. Elsewhere, **Auto** chooses.

This replaces advice from the first edition. A custom agent's `model` field is honored in IDEs, but on GitHub the session's model selection applies (Chapter 4.3). The underlying idea still holds, just at the session level: a routine task — adding a test, a small refactor — is a good candidate for a faster, cheaper model or a lower reasoning level, and a genuinely novel piece of design for your most capable option. Higher reasoning levels use more AI credits.

## 8.8 What a session costs

Two meters run during a cloud session, and organizations budget for them separately:

- **AI credits** for model usage: the session's work, each steering message, and code review. AI credits replaced premium requests as Copilot's usage unit; you'll still see "premium requests" in older material.
- **Compute** for the environment. Actions sessions use GitHub Actions minutes. Cloud sandboxes are metered by vCPU-seconds, memory GiB-seconds, and snapshot storage for stopped sessions. Both draw on the same monthly account allowance, separate from AI credits.

A vague task is expensive twice: the model reasons longer, and the environment runs longer. Chapter 10 is, in part, about not paying for ambiguity.
