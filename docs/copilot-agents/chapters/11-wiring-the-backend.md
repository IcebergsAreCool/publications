# Chapter 11: Wiring the Backend to the Coding Agent

For this feature, the coding agent needs no external system beyond the repository itself — but a realistic version of this codebase would want a read-only MCP server against the claims schema, so the agent can confirm column names and constraints instead of guessing. We configure it once at the repository level (Chapter 6), and it becomes available to every agent and skill automatically — no per-agent wiring required, since MCP tools sit alongside the built-in `read`/`edit`/`shell` tools in the same toolset an agent's `tools:` field can reference.

```markdown
---
name: quarkus-architect
description: >-
  Senior Quarkus/Java architect. Use for designing and implementing new
  REST resources, application services, and persistence changes. Does not
  write frontend code.
tools: [read, search, edit, mcp:claims-db-readonly]
model: claude-sonnet-4-6
handoffs: [security-reviewer]
---

# Role
# ...(rest of the file unchanged from Chapter 9.2)...
```

The only line that actually changed from the Chapter 9.2 version is inside `tools:` — `mcp:claims-db-readonly` appended to the existing `[read, search, edit]` list. Everything else (`description`, `model`, `handoffs`, and the entire body) is reproduced here only to make clear this is an edit to the *existing* file, not a replacement of it — copying just the `tools:` line into a new frontmatter block, the way a quick diff-style snippet might, would silently drop the `description`, `model`, and `handoffs` fields the moment someone pasted it in literally. Adding `mcp:claims-db-readonly` to this agent's `tools` list, and nothing else, is what actually grants it access — defining the MCP server at the repo level makes it *available*, but each agent still opts in explicitly, which keeps, say, the `angular-frontend` agent from ever touching the database layer even by accident. It's worth spelling out why this two-step model (server defined at repo level, tool granted per-agent) is the correct default to reach for rather than an inconvenience to work around: it means adding a new, powerful MCP server to the repository doesn't silently expand every existing agent's capabilities the moment it's configured. `security-reviewer`, `feature-planner`, and `angular-frontend` all continue to have zero access to `claims-db-readonly` after this change, exactly as they did before it — the blast radius of adding this one integration is contained to the single agent whose job actually needs it, which is the same "narrowest grant that satisfies the actual need" principle from Chapter 6.2's discussion of the MCP server's own database credential, applied one layer up, at the agent-to-tool boundary rather than the tool-to-database boundary.

It's also worth noting what we deliberately did *not* do: we did not grant `mcp:claims-db-readonly` to `feature-planner`, even though a planning agent querying the live schema might, in principle, produce a slightly more accurate design doc. The planner's job is to read the repository's own code and produce prose; a database connection — even a read-only one against a dev database — is capability beyond what that job actually requires, and per the litmus test from Chapter 9.1, capability without a corresponding, stated need doesn't get granted, even when it might occasionally be marginally convenient.
