# Chapter 11: Automations and Agentic Workflows

Every way of starting a session in Chapter 8 shares one property: a person decides, in the moment, to start a specific task. This chapter removes that person. **Automations** start cloud agent sessions on a schedule, in response to repository events, or from an API call. **GitHub Agentic Workflows** do something similar as Markdown files that run as GitHub Actions workflows. Both are a real escalation in autonomy beyond anything else in this book, and both are designed around that fact.

## 11.1 Three ways to run agents unattended

| | **Automations** | **GitHub Agentic Workflows** | **Copilot CLI in a workflow** |
|---|---|---|---|
| Defined in | Repository settings (Agents tab, Copilot app, VS Code) | A Markdown file in the repository, compiled to a workflow | An ordinary Actions workflow you write |
| Versioned in Git and reviewed in pull requests | No | Yes | Yes |
| Agent | Copilot cloud agent | Copilot by default; also Claude, Codex, or Gemini | Copilot CLI |
| How write access is limited | Tools you select per automation | Read-only token; writes only through declared *safe outputs* | Whatever the workflow's token allows |
| Repositories | Private and internal only | Any with Actions enabled | Any with Actions enabled |

Automations are the quickest to set up and the most integrated with the cloud agent. Agentic workflows are the choice when you want the automation itself to be code: reviewed, versioned, and auditable through Git. Running Copilot CLI inside a workflow is the lowest-level option, useful for a scripted step in an existing pipeline; GitHub recommends authenticating it with the workflow's `GITHUB_TOKEN` rather than a personal access token, so no long-lived credential is stored.

## 11.2 Anatomy of an automation

An automation has:

- A **name**.
- A **type** — personal or shared (Section 11.3) — which you can't change later.
- A **prompt** describing the task.
- **Triggers**: on a schedule (hourly, daily, weekly), when an issue is created, when a pull request is opened or synchronized, when an issue's status changes, and always through the API, which can pass extra context into the prompt. Event triggers take filters, such as a search query or the files a pull request changes.
- **Tools** — what the automation may do (Section 11.4).
- Optionally, a **model** and **reasoning level**, and **AI credit limits** (Section 11.6).

Each run starts a normal cloud agent session, with the repository's instructions, skills, firewall rules, and Agents secrets. Any user with write access can create automations, which are available on Pro, Pro+, Max, Business, and Enterprise plans, in private and internal repositories, when the organization allows both the cloud agent and automations.

Some examples from GitHub's documentation: try to reproduce a bug when an issue is opened; attach screenshots of UI changes when a pull request is ready for review; start investigating when a monitoring tool reports an incident through the API.

One property matters for governance from the start: **automations are not stored in Git.** They aren't versioned with your code or changed through pull requests. A teammate with write access can change an automation's prompt or tools without anyone reviewing it. The runs are visible — every session an automation starts, personal or shared, can be seen by everyone with read access, including its prompt and log — but the configuration isn't under the controls your code is.

## 11.3 Personal and shared automations

| | Personal | Shared |
|---|---|---|
| Who can see the automation | Only you | Everyone with read access |
| Who can edit it | Only you | Everyone with write access |
| Who can see its runs | Everyone with read access | Everyone with read access |
| Whose identity acts on GitHub | **Yours** | **Copilot's** |
| Who pays for AI credits | You | The organization (or user) that owns the repository |

Identity drives the review guarantees. A **personal** automation acts as you, so — as with any pull request you create — you can't approve its pull requests. A **shared** automation acts as Copilot, and when the repository requires at least one approval, a pull request it creates **needs one additional approval by default**. Administrators can remove that extra requirement in rulesets, but not in branch protection rules.

Shared automations belong to the repository, so they keep running after their creator leaves. That's the point of them, and it's also why their tools deserve the review that their configuration doesn't get automatically. For a shared automation to run in an organization's repository, the organization must allow cloud agent usage billed to the organization.

The first edition said work was always attributed to the automation's creator. That's now true only of personal automations.

## 11.4 Tools are the security boundary

**Selecting tools is the main way you control what an automation can do**, and GitHub says so directly. There are two kinds:

- **GitHub tools** act in the single repository the automation belongs to: push changes, open a pull request, label or comment on issues, react, read discussions, and so on. The **Configured tools can change** option narrows them further: **Only this issue** limits writes to the issue or pull request that triggered the run, plus anything the run itself creates. **Anything in this repository** doesn't.
- **MCP tools** come from the repository's MCP configuration, and you pick which of each server's tools an automation may use. **They are not limited to the repository.** An MCP tool can reach whatever its server's credentials allow, which may include other repositories and external systems. "Only this issue" doesn't constrain them.

The **Suggest tools** button proposes tools based on your prompt. Treat its suggestion as a draft: the right tool list is the smallest one with which the task can still succeed.

This is the same least-privilege principle as a custom agent's `tools` list (Chapter 4.3), applied where it matters most. An event-triggered automation's prompt includes content written by whoever triggered the event — an issue body, a pull request description. If that content contains an instruction, the automation's tools decide how much harm it can do. An automation that can only add labels and post a comment on the triggering issue has a categorically smaller blast radius than one that can also edit code, push commits, and call an MCP server with database access, however cleverly the issue is worded.

Three more protections apply by default:

- **Events from users without write access are ignored.** An automation triggered by "any new issue" doesn't let anyone who can open an issue trigger an agent run against your code. You can opt in to those events; do so only for automations whose tools can't do damage, such as labeling.
- **Workflows still need approval.** As with every cloud agent pull request, Actions workflows don't run on an automation's pull request until someone with write access approves them. This breaks a chain that's easy to miss: an issue opened by one automation triggering a second automation, whose pull request triggers a privileged workflow, without a person ever entering the loop.
- **Runs are transparent.** Everyone with read access can see every run.

## 11.5 Rationale, confidence, and approvals — and what they are not

When an automation triages **issues** — applying labels, setting fields and issue types, assigning, closing — it can record a **rationale** for each change, rate its **confidence** as high, medium, or low, and hold lower-confidence changes as **suggestions** for a person to accept or decline. The repository's **automation level** sets the threshold:

| Automation level | What applies automatically |
|---|---|
| **Full control** | Nothing; every change is held for review |
| **Cautious** (default) | Only high-confidence changes |
| **Balanced** | Routine, clear-cut changes |
| **Full automation** | Everything, unless the agent flags a change as uncertain |

A prompt can also ask the automation to suggest rather than apply, regardless of confidence. Suggestions appear in a panel on the issue, where you accept or decline them individually or all at once.

This feature is in public preview, and the first edition overstated it. Two corrections:

1. **It covers issue changes only** — labels, fields, issue type, closing, and assignees. It does not apply to opening pull requests or pushing code.
2. **It is not a security control.** In GitHub's words: "Approvals are a workflow convenience, not a security control. They don't enforce a server-side boundary, so an agent with permission to change issues can apply changes directly instead of proposing them, including through the REST and GraphQL APIs. Use repository and agent permissions, not approvals, to control what an automation is allowed to do."

That's a precise statement of a principle this book keeps returning to: a control that depends on the model choosing to use it is a convenience, not a boundary. Confidence ratings reduce the number of triage decisions a person has to look at. Tool selection, repository permissions, and branch protection decide what an automation *can* do.

## 11.6 Cost limits and self-improving groups

Each run costs AI credits and compute. Personal automations bill their creator; shared ones bill the repository owner. Optional **AI credit limits** keep a misbehaving automation from becoming an expensive one:

- **Per run** — stops a run when it reaches the limit (minimum 30 credits).
- **Daily, weekly, monthly** — prevent *new* runs once reached, without stopping one in progress.

Set a per-run limit on every event-triggered automation. An issue-triggered automation with no per-run cap is a cost exposure controlled by whoever can open issues — even if only people with write access can trigger it.

Automations can also **propose improvements** to their own prompts, tools, and triggers, or to those of other automations in the same **group**. Groups share persistent storage for results, decisions, and feedback, so an evaluator automation can look at the outcomes of a worker automation and propose changes. Proposals arrive as notifications, and a person applies or dismisses them.

Read those proposals the way you'd read a pull request that changes a workflow's permissions, because that's what they can be. A proposal to add a tool is a proposal to widen what an unattended agent may do. It deserves the same scrutiny as the original tool selection — arguably more, since the agent proposing it may have been reading untrusted content when it came up with the idea.

## 11.7 GitHub Agentic Workflows: automation as code

**GitHub Agentic Workflows** take a different approach: the automation is a Markdown file in the repository. YAML frontmatter declares triggers, permissions, network access, tools, and the outputs the agent may produce; the Markdown body is the natural-language task. The `gh aw` extension for the GitHub CLI compiles the file into a `.lock.yml` Actions workflow, and you commit both to the default branch.

```markdown
---
on: daily

permissions:
  contents: read
  issues: read
  pull-requests: read
  actions: read
  copilot-requests: write

network: defaults

tools:
  github:
    toolsets: [default]

safe-outputs:
  create-issue:
---

# Daily test-health report

Look at the workflow runs on `main` from the last 24 hours. Identify tests
that failed and then passed on a re-run without a code change, and tests
that failed in more than one run.

Create one issue that lists each flaky or failing test with links to the
runs, the error message, and the module it belongs to (`backend` or
`frontend`). If nothing failed, don't create an issue.
```

The security model is the reason to prefer this over an automation for anything that writes:

- **Read-only by default.** The agent runs with read-only repository permissions unless you grant more.
- **Safe outputs.** The agent itself can't write. It *proposes* outputs — an issue, a comment, a pull request — and only the kinds declared under `safe-outputs` are carried out, by a separate job.
- **Secrets stay outside the agent.** Credentials needed for writes live in those downstream jobs, not in the agent's environment.
- **Threat detection** scans proposed outputs for suspicious content before anything is applied.
- **Firewalled execution** and **role-based access** to who can trigger or change the workflow.
- **Reviewed like code.** The prompt, tools, permissions, and outputs are in a file that goes through pull requests and CODEOWNERS.

Agentic workflows can use Copilot (the default) or another engine — Claude, Codex, or Gemini — each with its own authentication secret. Inference is measured in AI credits (`1 AIC = $0.01`); `max-ai-credits` in the frontmatter caps a single run, with a default of 1,000. `gh aw logs` and `gh aw audit RUN-ID` show what runs cost.

The design is worth studying even if you only use automations. Separating "the agent reasons with read-only access" from "a deterministic job performs a declared write" is the same pattern as an MCP server that exposes only read-only tools, applied to the agent's outputs instead of its inputs.

## 11.8 Where unattended agents fit in a rollout

Automations and agentic workflows come late in this part on purpose. Everything about tool scoping, credential handling, and assuming the model can be fooled — Part II, this part, and Chapter 18 — is a prerequisite for running agents nobody starts, not something to retrofit once one is running. Treat them as the last stage of the rollout in Chapter 19.1: a team should have real experience with sessions a person started, reviewed, and merged before configuring anything that starts sessions on its own.

When you do start, start with the shape that fails safely: a scheduled report that creates an issue, or a triage automation that can only label and comment on the triggering issue, with a per-run credit limit. Add write tools one at a time, with a reason each time.
