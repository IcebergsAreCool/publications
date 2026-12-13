# Chapter 16: Wiring the Backend to the Cloud Agent

The agents and skills are in the repository. Before the cloud agent can take the backend issue, three more things have to be in place: an environment that can build this project, read-only database access for the one agent that needs it, and hooks that bound what any agent can run and refuse to let it stop on a red build. Each one is a seam between a file in the repository and a setting outside it, so this chapter is careful about which is which.

## 16.1 An environment that builds this project

Assigning an issue always runs on GitHub Actions (Chapter 8.2), so the backend session starts from `copilot-setup-steps.yml`. The project's file is the one from Chapter 9.2: Java 21 and Maven dependencies for `backend/`, Node 24 and `npm ci` for `frontend/`. One detail of this project needs more than that file. The frontend depends on `@claims-platform/*` packages from the company's internal npm registry, which `frontend/.npmrc` points to:

```ini
# frontend/.npmrc
@claims-platform:registry=https://packages.mycompany.com/npm/
//packages.mycompany.com/npm/:_authToken=${NPM_REGISTRY_READ_TOKEN}
```

The file contains no credential, only a reference to an environment variable. The value is an **Agents secret** named `NPM_REGISTRY_READ_TOKEN`: a token that can read packages from the registry and do nothing else. It has no `COPILOT_MCP_` prefix, so it's exposed to the setup steps and to the agent's shell (Chapter 9.4) — which is exactly what `npm ci` needs, and acceptable only because the token can't publish, delete, or reach anything beyond package downloads.

The **firewall** needs one entry, and where it's needed is worth tracing:

- **Setup steps run outside the firewall** (Chapter 9.5), so the `npm ci` in `copilot-setup-steps.yml` reaches the registry without a rule.
- **The agent's own commands run inside it.** If the agent re-runs `npm ci` after a lockfile change — the shell guard in Section 16.3 allows it — the registry must be on the allowlist. So must it in a **cloud sandbox**, where there are no setup steps and the agent installs dependencies itself.

The entry is a URL rule, `https://packages.mycompany.com/npm/`, rather than the domain `packages.mycompany.com`, because the same host also serves the company's Maven repository and an upload endpoint the agent has no reason to reach. Following the organization defaults from Chapter 9.5, repositories can't add custom rules of their own, so this entry goes on the organization's custom allowlist — a decision made once, by the people who own network policy, and visible in the audit log. Maven needs no entry: Maven Central is on the recommended allowlist, and the setup steps have already downloaded the backend's dependencies.

## 16.2 Database access for one agent

The refund feature doesn't strictly need the database — the persistence change is a new status value and whatever the migration needs to store it — but an agent that can check the real schema writes a correct Flyway migration on the first try instead of guessing column names. Chapter 6.2 introduced the server for that: `@claims-platform/claims-db-mcp`, pinned, with one tool, `query`, and a read-only credential.

Chapter 6.2 configured it in the **repository's MCP settings**. That makes it available to every session in the repository: the default agent, any custom agent that lists the tool, automations, and Copilot code review (which, since `query` is read-only, may use it). For this project, only one role needs the schema, so the case study defines the server in that role's **agent profile** instead (Chapter 4.5):

```yaml
tools: [read, search, edit, execute, agent, claims-db-readonly/query]
mcp-servers:
  claims-db-readonly:
    type: local
    command: npx
    args: ["-y", "@claims-platform/claims-db-mcp@1.4.2"]
    tools: ["query"]
    env:
      DATABASE_URL: ${{ secrets.COPILOT_MCP_CLAIMS_DB_READONLY_URL }}
```

Two lines do two different jobs. `mcp-servers` makes the server **exist** — and with it defined here, it starts only in sessions that use `quarkus-architect`. `claims-db-readonly/query` in `tools` **grants** the tool to this agent. The grant uses the `server/tool` form; the first edition's `mcp:claims-db-readonly` isn't a valid tool name and would have granted nothing. If you added the server to the repository's MCP settings while reading Chapter 6, remove it there, or every other session will still have it.

The profile is the better home here for three reasons:

- **Blast radius.** `security-reviewer`, `feature-planner`, `angular-frontend`, and the default agent have no database tool at all, not even one they'd have to choose to call. Adding this integration expands exactly one role's capability.
- **Review.** The server's package, version, and tool list are now in Git, where a pull request shows a change to any of them. Repository MCP settings change without a diff.
- **Credential separation stays intact.** `COPILOT_MCP_CLAIMS_DB_READONLY_URL` has the `COPILOT_MCP_` prefix, so it reaches the MCP server and never the agent's shell (Chapter 9.4). The agent can ask the server to run a `SELECT`; it can't read the connection string.

The cost is the one Chapter 4.5 named: an enterprise's MCP allowlist doesn't cover servers defined in agent profiles. That's why `.github/agents/` is under CODEOWNERS (Chapter 18.8) — the review that a settings page can't give happens on the pull request that changes the profile.

Two practical seams remain. First, the MCP server connects to `claims_dev` from inside the agent's environment, so that database must be reachable from a GitHub-hosted runner. If yours is only reachable inside your network, that's a runner decision — a larger runner with private networking, or a self-hosted runner, with the firewall consequences from Chapter 9.2 — not an MCP setting. Second, `mcp-servers` in a profile is honored by the cloud agent and Copilot CLI; VS Code reads MCP servers from its own `mcp.json`. A developer who uses `quarkus-architect` locally configures the same server there under the same name, with their own read-only credential supplied at startup instead of stored in the file.

## 16.3 Hooks for every session

The two hook scripts from Chapter 7 become one file:

```json
{
  "version": 1,
  "hooks": {
    "preToolUse": [
      {
        "type": "command",
        "matcher": "bash",
        "bash": ".github/hooks/scripts/guard-shell.sh",
        "cwd": ".",
        "timeoutSec": 10
      }
    ],
    "agentStop": [
      {
        "type": "command",
        "bash": ".github/hooks/scripts/require-green-build.sh",
        "cwd": ".",
        "timeoutSec": 600
      }
    ]
  }
}
```

Saved as `.github/hooks/guards.json` and merged to the default branch, it applies to **every** session in the repository, whichever agent is selected — hooks can't be attached to one agent in the cloud (Chapter 14.3). That's why `guard-shell.sh` allows the union of what the implementing agents need: Maven and the OpenAPI check for `quarkus-architect`, `npm ci`, `npm run lint`, and `npm test` for `angular-frontend`, plus read-only `git` and file listing for everyone. It's also why the read-only agents don't need a guard of their own: without `execute`, they never call the shell, and the hook never fires for them.

`require-green-build.sh` runs `./mvnw verify` before any session may finish, including frontend sessions. That costs a few minutes on a frontend change, and it's deliberate: a frontend change that somehow breaks the backend build is exactly the kind of surprise the hook exists to catch. The `timeoutSec` of 600 gives the build room — a hook that times out lets the agent stop (Chapter 7.5), which would quietly turn the definition of done back into a suggestion.

Notice what these two hooks change about the agent profiles from Chapter 14. `quarkus-architect` and `angular-frontend` hold `execute`, which on its own is a grant of any command. The guard narrows it to a list the platform team reviewed, and the deny reason tells the agent what to do instead. The agent's prompt still says "run the tests"; the hook makes sure that's *all* it can run, and that it can't finish without the tests passing.

## 16.4 The finished `quarkus-architect`

Here is the file as the cloud agent uses it in Chapter 17, in full, because an agent profile is an access-control artifact and a partial snippet invites someone to paste a frontmatter block that silently drops a field:

```markdown
---
name: quarkus-architect
description: >-
  Senior Quarkus/Java architect. Use for designing and implementing new
  REST resources, application services, and persistence changes in
  backend/. Does not write frontend code.
tools: [read, search, edit, execute, agent, claims-db-readonly/query]
disable-model-invocation: true
mcp-servers:
  claims-db-readonly:
    type: local
    command: npx
    args: ["-y", "@claims-platform/claims-db-mcp@1.4.2"]
    tools: ["query"]
    env:
      DATABASE_URL: ${{ secrets.COPILOT_MCP_CLAIMS_DB_READONLY_URL }}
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
5. Before writing a migration or a persistence change, check the current
   schema with the `claims-db-readonly/query` tool. Never guess column
   names or constraints.
6. Before you finish, ask the `security-reviewer` agent to review your
   diff. Address every [BLOCKING] finding with a code change and a test,
   or explain in the pull request why it doesn't apply.

# Out of scope

Do not edit anything under `frontend/`. If a task requires frontend
changes, say so in the pull request description instead.
```

Compared with Chapter 14.2, three things changed: `claims-db-readonly/query` in `tools`, the `mcp-servers` block, and responsibility 5, which tells the agent when to use the tool. The first two grant a capability; the third makes it likely the agent uses it at the right moment. All three are needed — a tool the prompt never mentions tends to go unused, and a prompt that mentions a tool the agent doesn't have produces a session that tries and fails.

## 16.5 What we deliberately didn't wire

We did not give the database tool to `feature-planner`, even though a planning agent querying the live schema might, in principle, produce a slightly more accurate design doc. The planner's job is to read the repository's own code and produce prose; a database connection — even a read-only one against a dev database — is capability beyond what that job requires, and per the litmus test from Chapter 14.1, capability without a stated need doesn't get granted, even when it might occasionally be convenient.

The same reasoning left out a few other things a realistic team might be tempted to add:

- **No write tool on the MCP server**, not even "insert test data." Tests create their own data through the application, as `AGENTS.md` requires.
- **No Actions secrets for the agent.** The deployment credentials stay where the agent can't reach them (Chapter 9.4).
- **No hook exceptions for convenience.** When the agent hits the guard — trying `curl` to check an endpoint, say — the right response is to read the deny reason in the session log and decide whether the command belongs on the list, in a reviewed pull request, not to widen the guard until the denials stop.

Each omission is a capability someone could add later with a one-line change. That's the point of keeping them visible: the next person to widen this setup should have to make a decision, in a pull request, rather than inherit one nobody made.
