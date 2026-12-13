# Chapter 10: Delegating Work to the Cloud Agent

The previous two chapters covered where a cloud session runs and how to prepare that place. This chapter is about the work itself: what to hand over, how to describe it, when to plan before coding, who should do it, and how the result gets from a branch to a merge. The single biggest lever an architect has over cloud agent output is not a configuration file. It's the quality of the task.

## 10.1 What to delegate, and what not to

GitHub's own guidance is a good starting point. Tasks that suit the cloud agent: fixing bugs, small user interface changes, improving test coverage, updating documentation, improving accessibility, paying down well-understood technical debt. Tasks GitHub suggests keeping for yourself:

- **Complex, broadly scoped work** — refactoring that needs knowledge across repositories, changes that depend on legacy behavior nobody wrote down, substantial business logic, large changes that need design consistency.
- **Sensitive and critical work** — production incidents, and changes touching security, personal data, or authentication.
- **Ambiguous work** — open-ended tasks where finding out what's needed *is* the work.
- **Learning tasks** — where the point is for a developer to understand the code.

Two of those deserve a comment from an architect's perspective. "Security and authentication" doesn't mean the cloud agent can never touch an endpoint with an authorization check — the case study in Part IV does exactly that. It means the review on such a change has to be done by someone who understands the security model, and the task has to state the security requirement explicitly rather than leaving the agent to infer it. And "ambiguous" tasks can often be made unambiguous with the research and planning workflow in Section 10.3, which is precisely what it's for.

## 10.2 Writing the task

A well-scoped task reads like a ticket for a competent but context-free contractor: someone smart and fast, who has never worked at your company and won't be around to ask a clarifying question tomorrow.

```markdown
## Title
Add refund endpoint to ClaimsResource

## Description
Add `POST /claims/{id}/refund` that transitions a claim from PAID to
REFUND_REQUESTED and records a `RefundEvent`. Follow the existing pattern
in `ClaimsResource.approve()` for the endpoint shape.

## Acceptance criteria
- Returns 409 if the claim status is not PAID.
- Returns 404 if the claim id does not exist.
- Returns 403 if the caller does not own the claim.
- Emits a `RefundEvent` via the existing `DomainEventPublisher`.
- Integration tests cover the happy path and all three error cases.

## Out of scope
No changes to the Angular frontend — a follow-up issue will wire up the UI.
```

GitHub describes the same structure: a clear description of the problem, complete acceptance criteria (including whether tests are expected), and directions about which files to change. The agent can search the codebase, including semantic search, so naming files is a hint rather than a requirement — but naming the *pattern to follow* (`ClaimsResource.approve()`) is one of the most effective sentences you can write.

Compare that to "improve the refund flow." The agent has no stopping condition for an open-ended goal, and you get either a sprawling diff or a shallow guess at what "improve" meant. The failure is also more expensive than it is locally. In an IDE, a vague prompt produces a vague first attempt that you correct in the next message, at negligible cost. Delegated to the cloud agent, the same prompt runs to whatever the model decides is "done," consuming AI credits and compute the whole time, and you only see the misinterpretation once the pull request is open. The cost of ambiguity is paid in one lump at the end rather than in small increments along the way.

A few mechanics change how you write for the cloud agent:

- **The issue is the prompt.** Ask yourself whether the issue body would work as a prompt. It's the specification the agent works from.
- **The agent sees the issue as it was when assigned.** Title, description, and existing comments are read at assignment; later comments are not. Put follow-ups on the pull request.
- **There's an optional prompt field at assignment.** Use it for instructions that don't belong in the issue — "follow the pattern in `approve()`," "don't change the database schema."
- **Images work.** Screenshots, sketches, and designs in the issue body or prompt are part of the task.
- **Security requirements must be explicit.** The 403 line in the example above exists because "only the claim's owner can refund it" is the kind of requirement an agent will not reliably infer, and the kind of bug that matters most (Chapter 13.2).

## 10.3 Research, plan, and iterate

Not every task should start with code. For work that's unclear, or where you want to agree on an approach first, start a session from a prompt on GitHub and use it in three phases:

1. **Research.** Ask questions about the repository: "How do claim state transitions work today, and where are they enforced?" Copilot investigates and answers. Follow up until you understand what you need to.
2. **Plan.** Ask for an implementation plan: "Plan the refund path from PAID to REFUNDED, including the endpoint, the state checks, events, and tests." Iterate on the plan until it matches your intent.
3. **Iterate.** Ask Copilot to implement the agreed plan. It works on a `copilot/` branch; review the diff in the session, ask for refinements, and click **Create pull request** when you're satisfied — or ask for a pull request in your prompt from the start.

This workflow replaces something the first edition built by hand. The case study's `feature-planner` custom agent existed to produce a plan a human could approve before implementation started. On GitHub.com, research and planning are now a first-class part of the session, so Part IV uses them for planning and keeps custom agents for the roles that need specific tools and instructions.

Research, plan, and iterate is available on GitHub.com and in the Slack and Teams integrations. The Jira, Linear, and Azure Boards integrations currently only request a pull request directly.

## 10.4 Who does the work

When you assign an issue or start a task, you can choose who works on it:

- **Copilot** — the default cloud agent, configured by everything in your repository.
- **A custom agent** — any agent profile available from the repository, organization, or enterprise (Chapter 4). Selecting `quarkus-architect` runs the session with that agent's prompt and tool list. On GitHub, a profile's `model` field doesn't apply; choose the model for the session instead (Chapter 8.7).
- **A third-party coding agent** (public preview) — currently **Anthropic Claude**, built on the Claude Agent SDK, and **OpenAI Codex**, built on the Codex SDK. You can assign them to issues or mention them on pull requests (`@AGENT_NAME`), and they're paid for by your Copilot subscription. GitHub states that they're subject to the same security protections and limitations as Copilot. Steering a running session isn't available for them.
- **An agent app** (public preview) — a GitHub App built by a partner that exposes an agent: an analytics vendor's agent, or a security scanner's. Each defines its own custom agent with its own prompt, model, tools, and MCP servers, connects back to the partner's systems, and asks you to authorize it through OAuth the first time you use it.

Third-party agents and agent apps need to be enabled by policy before anyone can use them — in your personal settings, organization policies, or the enterprise's agent controls. That's the right default. An agent app in particular is a vendor's agent, with a vendor's prompt and tools, acting in your repository on your behalf; it deserves the same evaluation you'd give any GitHub App that can write code, plus the questions specific to agents: what does it read, what does it send back to the vendor, and which tools does it have?

## 10.5 Reviewing the output

A pull request from Copilot deserves the same review as any contribution, and GitHub enforces part of that structurally:

- **If you asked Copilot to do the work, your approval doesn't count.** In a repository that requires approvals, someone else must approve the pull request. The person who delegated the task is, in effect, a co-author.
- **Workflows don't run until someone approves them.** GitHub Actions workflows aren't triggered automatically by Copilot's pushes; a person with write access clicks **Approve and run workflows** in the merge box. Workflows can be privileged and can read Actions secrets, so before approving, look at what the pull request changes — and be especially alert to changes under `.github/workflows/`. Repository administrators can switch this gate off (Chapter 9.7); the case for keeping it is that a pull request written by an agent that may have been misled is exactly the kind of code you don't want to run with your workflow's privileges unreviewed.
- **Read the session log for anything surprising.** Every commit links to the session log. When a change is unexpected, the log usually shows why — a misread requirement, a test the agent couldn't get to pass, or a firewall warning worth investigating.

To ask for changes, mention `@copilot` in a comment. Copilot pushes new commits to the same branch and keeps the pull request's title and description current. Two practical details: Copilot starts on a comment as soon as it's submitted, so batch several comments with **Start a review** rather than **Add single comment**; and Copilot only responds to comments from people with write access to the repository, so a drive-by comment on a public repository can't steer it. You can also push commits to the branch yourself.

The thumbs-up and thumbs-down buttons on Copilot's pull requests and comments are worth using. They're the feedback channel GitHub reads.

## 10.6 Getting it merged: Agent Merge

Between "approved" and "merged" there are often mechanical blockers: a flaky workflow, a lint failure on the latest base, a merge conflict after someone else's change. **Agent Merge** lets Copilot watch a pull request and fix them. In the merge box, click **Watch and fix** and choose what Copilot may do — **fix failed Actions workflows**, **resolve merge conflicts**, or both. When a selected blocker appears, Copilot starts work, records why as a timeline event, and pushes a fix. You can turn it on automatically for every pull request you create.

Things to know before relying on it:

- **It runs on Actions**, not in a cloud sandbox, with the same setup steps, instructions, and skills as other Actions sessions.
- **It requires the repository's automations policy** to be enabled, and doesn't support pull requests from forks or stacked pull requests.
- **AI credits are charged to whoever enabled it** on the pull request, which isn't necessarily the author.
- **It doesn't merge.** Agent Merge gets a pull request ready and keeps it ready; combine it with auto-merge if you want GitHub to merge once required reviews and checks pass. Neither removes the review.

That last point is worth stating plainly for an architect: a fix Agent Merge pushes after approval is new code. Whether it needs another look depends on your branch protection — "dismiss stale approvals when new commits are pushed" is the setting that decides it. For any repository where the cloud agent works, turn it on.
