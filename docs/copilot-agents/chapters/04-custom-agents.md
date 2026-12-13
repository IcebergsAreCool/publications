# Chapter 4: Custom Agents — Building Named Specialists

## 4.1 What a custom agent is, and what problem it actually solves

A custom agent (previously called a "custom chat mode") is a Markdown file with YAML frontmatter — an **agent profile** — that defines a persona: a description, a restricted toolset, optionally MCP servers and a model, and a prompt. Unlike instructions, an agent is **explicitly chosen**: from the agent picker in an IDE or the Copilot app, with `/agent` or `--agent` in Copilot CLI, from the agent menu when you assign an issue or start a cloud task — or by another agent that delegates part of its work to it as a subagent (Section 4.4).

It's worth being explicit about the problem custom agents solve, because without that framing they look like a convenience feature (save yourself retyping a persona prompt) when they're really a **privilege-separation** feature. Before custom agents existed, a team wanting a "security reviewer" persona would type a long prompt into chat each time, describing the role and — crucially — *asking* the model not to make edits. That's a request, not a constraint; a sufficiently unusual input, or a long conversation that drifts the model's attention, can result in the "reviewer" making an edit anyway, because nothing prevented it. A custom agent with `tools: [read, search]` and no `edit` in the list cannot make an edit, regardless of what any input — including a maliciously crafted one — asks it to do. This is the difference between a policy and a control, and it's the single most important thing to understand about why agents exist as a distinct concept from "a good prompt."

That guarantee has one sharp edge, and it's the first thing to check in any agent profile: **if `tools` is omitted, the agent gets every available tool**, including every tool of every configured MCP server. Only an explicit list restricts it; `tools: []` gives it none.

## 4.2 Where agents live, and which one wins

| Level | Location | Shared with |
|---|---|---|
| Repository | `.github/agents/NAME.agent.md` | Everyone working in the repository |
| Organization | `agents/NAME.agent.md` in the organization's `.github` or `.github-private` repository | Every repository in the organization |
| Enterprise | `agents/NAME.agent.md` in the enterprise's designated `.github-private` repository | Every organization in the enterprise |
| Personal (Copilot CLI) | `~/.copilot/agents/NAME.agent.md` | Only you |
| Personal (cloud sandboxes) | `.copilot/agents/` in your dotfiles repository (Chapter 9.3) | Only you |

The **file name**, minus `.agent.md` or `.md`, is the agent's identity across levels, and **the lowest level wins**: a repository agent overrides an organization agent of the same name, which overrides an enterprise agent. That's useful — a repository can specialize a shared `security-reviewer` for its own stack — and it's a risk worth naming. A repository can shadow an organization's carefully scoped agent with a same-named file that has broader tools, and anyone selecting `security-reviewer` from the picker gets the repository's version without any visible sign of the difference. Personal agents with the same name as a team agent are the same problem on a smaller scale: a confusing debugging session at best, and at worst a broader tool grant active in a session where everyone assumes the narrow one.

Two rules follow. Keep agent names unique across levels unless you mean to override. And put `.github/agents/` under CODEOWNERS (Chapter 18.8), so that an override — or any change to an agent's tools — is reviewed by the people who own the agent it replaces.

## 4.3 Anatomy of an `.agent.md` file, field by field

```markdown
---
name: quarkus-architect
description: >-
  Senior Quarkus/Java architect. Use for designing new REST resources,
  reviewing package structure, and deciding where new domain logic belongs.
  Does not write frontend code.
tools: [read, search, edit]
---

# Role

You are a senior Java architect specializing in Quarkus, working inside a
hexagonal-architecture codebase (see `.github/copilot-instructions.md` for
the full layering rules).

# Responsibilities

1. When asked to add a capability, first state which layer(s) it touches
   (domain / application / adapter) before writing any code.
2. Prefer immutable domain objects (Java records) unless mutability is
   explicitly required.
3. Flag any request that would put persistence annotations on a domain
   class — that's an adapter's job.
4. When unsure between two designs, present both briefly with a
   recommendation, rather than silently picking one.

# Out of scope

Do not edit anything under `frontend/`. If a task requires frontend
changes, say so and suggest the `angular-frontend` agent instead.
```

What each field controls:

- **`description`** is the only required field, and it does double duty. A human reads it in the agent picker, and Copilot matches tasks against it when deciding, on its own, whether to use an agent. A vague description ("A helpful backend assistant") produces unreliable routing; a specific one, with explicit inclusions and exclusions ("Use for X, Y, Z. Does not write frontend code."), routes reliably. This mirrors the advice for skill descriptions in Chapter 5.3, for the same reason.
- **`name`** is the display name. It's optional; without it, the file name is used.
- **`tools`** is the least-privilege allowlist, and the field that does the actual security work. Everything after the frontmatter is a prompt — advisory and, in an adversarial context, arguable. The `tools` list is the set of capabilities the runtime permits, independent of what any prompt (the agent's own, or one injected through content it reads) claims. Chapter 18.2 returns to this at length. The values are **tool aliases** (below) or **MCP tool names** in the form `server/tool`, or `server/*` for all of a server's tools — for example `github/get_issue` or `claims-db-readonly/query`. Unrecognized names are silently ignored, which lets one profile name tools for several products, and also means a typo quietly removes a tool rather than failing.
- **`model`** selects a model — but only where the profile runs in an IDE or Copilot CLI. **On GitHub, a cloud session's model is chosen when the session starts** (Chapter 8.7), and the profile's `model` doesn't apply. The first edition pinned every agent to a model; this edition doesn't, because a pin that applies in one environment and silently not in another is a false sense of control. If a role really needs a particular model locally, VS Code accepts a list of acceptable models in preference order.
- **`target`** limits a profile to `vscode` or `github-copilot`. By default it applies to both.
- **`disable-model-invocation: true`** stops Copilot from using the agent automatically based on the task; a person has to select it. **`user-invocable: false`** does the opposite: the agent is hidden from the picker and only other agents can call it. (Both replace the retired `infer` field.)
- **`mcp-servers`** declares MCP servers for this agent only, in YAML. It's used by the cloud agent and Copilot CLI, not by IDEs. Section 4.5 and Chapter 16 cover when to use it.
- **`metadata`** holds arbitrary name-value annotations, such as an owning team.
- **The body** is the prompt, up to 30,000 characters: role framing, responsibilities, and an explicit **out of scope** section. That last piece is easy to skip and valuable in practice: an agent told what *not* to do is less likely to overreach because a request could technically be read broadly.

The tool aliases are shared across Copilot's environments and accept common names from other tools:

| Alias | Also accepted | What it allows | In the cloud agent |
|---|---|---|---|
| `read` | `Read`, `NotebookRead` | Read files | ✅ |
| `search` | `Grep`, `Glob` | Search files and contents | ✅ |
| `edit` | `Edit`, `MultiEdit`, `Write`, `NotebookEdit` | Create and change files | ✅ |
| `execute` | `shell`, `Bash`, `powershell` | Run shell commands | ✅ |
| `agent` | `custom-agent`, `Task` | Invoke another custom agent | ✅ |
| `web` | `WebSearch`, `WebFetch` | Fetch URLs, search the web | Not available |
| `todo` | `TodoWrite` | Manage a task list | Not available |

Two MCP servers are available to the cloud agent out of the box and can be referenced the same way: `github/*` (read-only tools, with a token scoped to the repository) and `playwright/*` (browser automation, limited to localhost).

## 4.4 Chaining agents: handoffs and subagents

A `Plan → Implement → Review` pipeline is the natural shape for an agent team, and there are two mechanisms for building one. They behave differently, and the difference matters for security.

**Handoffs** are a VS Code feature. After an agent's response, handoff buttons offer to switch to the next agent with the conversation's context and a pre-filled prompt:

```markdown
---
name: feature-planner
description: Turns a feature request into a short design doc before any code is written.
tools: [read, search]
handoffs:
  - label: Implement backend
    agent: quarkus-architect
    prompt: Implement the backend part of the plan above.
    send: false
  - label: Implement frontend
    agent: angular-frontend
    prompt: Implement the frontend part of the plan above.
    send: false
---
# Role
Produce a design doc: affected layers, new endpoints and DTOs, data model
changes, and a test plan. Do not write implementation code.
```

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant Plan as feature-planner
    participant Impl as quarkus-architect
    participant Rev as security-reviewer

    Dev->>Plan: "Add refund endpoint for claims"
    Plan-->>Dev: Design doc + handoff buttons
    Dev->>Impl: Click "Implement backend"
    Impl-->>Dev: Working code + tests
    Dev->>Rev: Select security-reviewer
    Rev-->>Dev: Findings (read-only, no edits)
```

With `send: false`, the handoff is a *suggestion*: the developer reviews the pre-filled prompt and sends it. That keeps a human decision point between stages, exactly at the boundary where an agent with narrow, safe tools (`feature-planner`, read-only) hands off to one with broader ones (`quarkus-architect`, with `edit`). Each stage keeps only the tools its job requires, instead of one agent holding the union of all three roles' access.

Handoffs have a narrow home: **they work only in VS Code's Local agent harness.** The cloud agent on GitHub.com ignores the `handoffs` field, and so does the Copilot harness. The first edition's `handoffs: [quarkus-architect, angular-frontend]` shorthand was never the right syntax, and its picture of handoffs running inside a cloud session was wrong.

**Subagents** work everywhere. An agent whose `tools` include `agent` can delegate a task to another custom agent, which runs in its own context window with **its own tool list** and returns a result. Copilot CLI goes further, with built-in agents (`explore`, `research`, `code-review`, `security-review`, and others) that the main agent can call, `/fleet` to run several in parallel, and `include-custom-instructions: true` in a profile when a subagent should follow the repository's instructions (by default it doesn't). VS Code's Local harness can restrict which agents a coordinator may call with an `agents:` list.

The security trade-off between the two mechanisms is the point:

| | Handoff (VS Code Local) | Subagent (everywhere) |
|---|---|---|
| Who decides to move to the next stage | A person, by clicking | The calling agent |
| Tool scoping per stage | ✅ Each agent's own `tools` | ✅ Each agent's own `tools` |
| Human checkpoint between stages | ✅ | ❌ |
| Works in the cloud agent | ❌ | ✅ |

Tool scoping survives in both. The human checkpoint survives only in a handoff. When a pipeline runs as subagents — or in the cloud, where there's nobody to click — the checkpoint has to come from somewhere else: hooks that check what each stage does (Chapter 7), the pull request review at the end, or splitting the work into separate sessions a person starts one after another. Part IV does the last of these.

## 4.5 MCP servers in an agent profile

An agent can bring its own MCP servers through `mcp-servers`, the YAML equivalent of the repository's MCP configuration (Chapter 6):

```markdown
---
name: claims-data-analyst
description: Answers questions about claim data using read-only SQL.
tools: [read, search, claims-db-readonly/query]
mcp-servers:
  claims-db-readonly:
    type: local
    command: npx
    args: ["-y", "@claims-platform/claims-db-mcp@1.4.2"]
    tools: ["query"]
    env:
      DATABASE_URL: ${{ secrets.COPILOT_MCP_CLAIMS_DB_READONLY_URL }}
---
```

Credentials come from Agents secrets prefixed `COPILOT_MCP_` (Chapter 9.4). The `stdio` type used by VS Code and Claude Code is accepted as an alias for `local`.

Two properties make this the better choice when only one agent needs a server: the server exists only when that agent runs, and its configuration lives in Git, where a pull request reviews it — unlike repository MCP settings, which don't. The counterweight is governance: an enterprise's MCP allowlist doesn't apply to servers defined in agent profiles (Chapter 6.4), so a profile with `mcp-servers` is exactly the kind of file CODEOWNERS should cover.

## 4.6 Design guidance for an architect building an agent team

Treat agent design the way you'd treat service decomposition — the analogy holds at a level of detail worth spelling out:

- **One responsibility per agent.** A `quarkus-architect` that also writes Angular components and runs deployments is a God Agent — hard to prompt well (its prompt has to cover unrelated concerns, diluting the specificity that makes any one of them effective), and hard to trust with broad tool access, because "broad enough to do everything this agent claims to do" is broader than any single well-scoped role needs. If you find yourself writing "and also" three times in an agent's responsibilities, that's usually two or three agents wearing a trenchcoat.
- **Always write `tools` explicitly.** An omitted `tools` field is a grant of everything. Make the list part of every profile, even when it's long, so that review sees what the agent can do.
- **Scope tools to the minimum the role needs, and reconsider that scope every time the role's responsibilities change.** A reviewer agent should never have `edit`. A scaffolding agent that only creates files in one directory shouldn't have `execute` — and if a later requirement genuinely needs it, that's the moment to re-examine whether it's still the same agent, and whether a hook (Chapter 7) should limit which commands it can run.
- **Write the `description` for the *router*, not for a human reader.** Copilot picks agents by matching the task against descriptions. Be concrete about triggers ("Use for X, Y, Z. Do not use for W.") rather than vague. A useful test: could a new team member, reading only the `description`, correctly guess which of your team's five agents to invoke for a given task? If not, the description needs to be more specific.
- **Use `disable-model-invocation` for agents with broad tools.** An agent that can edit and run commands should be selected by a person, not picked automatically because a task description happened to match.
- **Version and review agent definitions like the access-control artifacts they are.** A change to an agent's `tools` — especially one that adds `edit` or `execute` to a previously read-only agent — deserves the same scrutiny as a change to an IAM policy, because functionally, that's what it is.
- **Don't let personal agents accumulate broad tool access "for convenience."** A personal agent with `execute` is still standing capability that any content it later reads — a malicious file, a poisoned dependency's README, a crafted issue — could try to exploit through prompt injection. Personal agents are where teams' security assumptions erode first, because they never go through a pull request.
