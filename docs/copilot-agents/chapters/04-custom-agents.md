# Chapter 4: Custom Agents — Building Named Specialists

## 4.1 What a custom agent is, and what problem it actually solves

A custom agent (previously called a "custom chat mode") is a Markdown file with YAML frontmatter that defines a persona: a name, a description, a restricted toolset, optionally a specific model, and a system prompt. Unlike instructions, an agent is **explicitly invoked** — either by name (`@security-reviewer` in chat, or `@debugger`), by selecting it from the agent picker, or by assignment when delegating to the coding agent.

It's worth being explicit about the problem custom agents solve, because without that framing they can look like a convenience feature (save yourself retyping a persona prompt) when they're really a **privilege-separation** feature. Before custom agents existed, a team wanting a "security reviewer" persona would type a long prompt into chat each time, describing the role and — crucially — *asking* the model not to make edits. That's a request, not a constraint; a sufficiently unusual input, or a sufficiently long conversation that drifts the model's attention, can result in the "reviewer" making an edit anyway, because nothing actually prevented it. A custom agent with `tools: [read, search]` and no `edit` in the list cannot make an edit, full stop, regardless of what any input — including a maliciously crafted one — asks it to do. This is the difference between a policy and a control, and it's the single most important thing to understand about why agents exist as a distinct concept from "a good prompt."

Agents live in two places:

- **Repository-scoped**: `.github/agents/*.agent.md` — checked into git, shared with the whole team, subject to the same PR review as any other file in `.github/`.
- **Personal**: `~/.copilot/agents/*.agent.md` — follows you across repos, not shared with anyone else, and therefore appropriate for personal productivity agents but not for anything a team is meant to rely on consistently.

Keep names unique across both locations; a repo agent and a personal agent sharing a name is a confusing debugging session waiting to happen — worse, it's a subtle risk if your personal agent has broader tool access than the team's repo-scoped one of the same name, since it may be unclear at a glance which definition is actually active in a given session.

## 4.2 Anatomy of an `.agent.md` file, field by field

```markdown
---
name: quarkus-architect
description: >-
  Senior Quarkus/Java architect. Use for designing new REST resources,
  reviewing package structure, and deciding where new domain logic belongs.
  Does not write frontend code.
tools: [read, search, edit]
model: claude-sonnet-4-6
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
changes, say so and suggest handing off to the `angular-frontend` agent.
```

Walking through each frontmatter field and what it actually controls:

- **`name`** is the identifier used for invocation (`@quarkus-architect`) and for handoff targets (Section 4.3). It must be unique within its scope (repo or personal).
- **`description`** does double duty: it's shown to a human browsing the agent picker, and — more importantly for how agents actually get used in practice — it's what any orchestrating logic (including another agent's `handoffs` suggestion, or the coding agent deciding which agent to run for an assigned issue) matches against. A vague description ("A helpful backend assistant") produces unreliable routing; a specific one, with explicit inclusions and exclusions ("Use for X, Y, Z. Does not write frontend code."), routes reliably. This mirrors the advice given for skill descriptions in Chapter 5.3, and for the same underlying reason.
- **`tools`** is the least-privilege allowlist, and the field that does the actual security work in this file. Everything after the frontmatter is a prompt — advisory, and in an adversarial context, arguable. The `tools` list is not advisory; it's the actual set of capabilities the runtime will permit for this session, independent of what any prompt (the agent's own, or an injected one from untrusted content the agent later reads) tries to claim. We return to this distinction at length in Chapter 13.2.
- **`model`** lets you pin a specific model for this persona — useful when a role genuinely benefits from a particular model's strengths (a security-reviewer agent might be pinned to whichever available model your team has found most reliable at catching subtle authorization bugs, even if it's not the fastest or cheapest option used elsewhere), or, conversely, when you want a fast, cheap model for a narrow, well-defined scaffolding task where raw capability matters less than latency.
- **The body** (everything after the closing `---`) is the system prompt: role framing, responsibilities, and — as shown here — an explicit **out of scope** section. This last piece is easy to skip but valuable in practice: an agent told what it should *not* do, in addition to what it should, is less likely to overreach into adjacent territory just because a request technically could be interpreted broadly.

## 4.3 Handoffs: chaining agents into a workflow

Agents can define **handoffs** — after one agent finishes, a handoff button appears offering to transition to the next agent with pre-filled context. This is how you build a `Plan → Implement → Review` pipeline without manually re-explaining context at each step, and — just as importantly — without losing the tool-scoping boundary between stages. A single agent that both plans and implements and reviews would need the union of all three roles' tool access; a handoff chain lets each stage keep the narrowest toolset its job actually requires, and the human driving the session decides, at each handoff, whether to actually proceed to the next stage or stop.

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant Plan as @feature-planner
    participant Impl as @quarkus-architect
    participant Rev as @security-reviewer

    Dev->>Plan: "Add refund endpoint for claims"
    Plan-->>Dev: Design doc + handoff suggestion
    Dev->>Impl: Accept handoff
    Impl-->>Dev: Working code + tests + handoff suggestion
    Dev->>Rev: Accept handoff
    Rev-->>Dev: Findings (read-only, no edits)
```

```markdown
---
name: feature-planner
description: Turns a feature request into a short design doc before any code is written.
tools: [read, search]
handoffs: [quarkus-architect, angular-frontend]
---
# Role
Produce a design doc: affected layers, new endpoints/DTOs, data model
changes, and a test plan. Do not write implementation code. When the plan
is approved, hand off to quarkus-architect (backend) and/or
angular-frontend (frontend) as appropriate.
```

Note that a handoff is a *suggestion* presented to the human, not an automatic transfer of control — the developer still clicks to accept it. This is a meaningful design choice: it keeps a human decision point between every stage of an otherwise-automatable pipeline, which matters most exactly at the boundary where an agent with narrow, safe tools (`feature-planner`, read-only) is about to hand off to one with broader ones (`quarkus-architect`, with `edit`). In the fully-automated version of this pipeline used by the coding agent (Chapter 7 and Chapter 12), that human checkpoint is replaced by the coding agent's own orchestration logic — which is precisely why the coding agent's other structural controls (firewall, sandboxing, mandatory PR review) matter more there than they do in an IDE session with a human clicking "accept" at every stage.

## 4.4 Design guidance for an architect building an agent team

Treat agent design the way you'd treat service decomposition — the analogy holds at a level of detail worth spelling out:

- **One responsibility per agent.** A `quarkus-architect` that also tries to write Angular components and run deployments is a God Agent — hard to prompt well (its system prompt has to cover unrelated concerns, diluting the specificity that makes any one of them effective), and hard to trust with broad tool access, because "broad enough to do everything this agent claims to do" is, almost by definition, broader than any single well-scoped role needs. If you find yourself writing "and also" three times in an agent's responsibilities list, that's usually two or three agents wearing a trenchcoat.
- **Scope tools to the minimum the role needs, and reconsider that scope every time the role's responsibilities change.** A reviewer agent should never have `edit`. A scaffolding agent that only ever creates new files in one directory shouldn't have unrestricted shell access — and if a later requirement genuinely needs it to, that's the moment to re-examine whether it's still the same agent or has quietly grown into two.
- **Write the `description` for the *router*, not for a human reader.** Copilot (and any orchestrating agent) picks which agent to suggest based on matching the task against agent descriptions — be concrete about triggers ("Use for X, Y, Z. Do not use for W.") rather than vague ("A helpful backend assistant."). A useful test: could a new team member, reading only the `description` field and nothing else, correctly guess which of your team's five agents to invoke for a given task? If not, the description needs to be more specific, not the team's onboarding documentation more thorough.
- **Version and review agent definitions like the access-control artifacts they are.** A change to an agent's `tools` list — especially one that adds `edit` or `shell` to a previously read-only agent — deserves the same scrutiny as a change to an IAM policy, because functionally, that's what it is.
- **Don't let personal agents (`~/.copilot/agents/`) accumulate broad tool access "for convenience."** It's tempting to give your own personal agents wide latitude since only you use them, but a personal agent with `shell` access is still a piece of standing capability that any content it later reads — a malicious file, a poisoned dependency's README, a crafted issue — could potentially attempt to exploit via prompt injection. Personal convenience agents are exactly where teams' security assumptions quietly erode first, because they don't go through repo-level PR review at all.
