# Appendix: Quick Reference

| Concept | File location | Committed? | Loaded when |
|---|---|---|---|
| Repo instructions | `.github/copilot-instructions.md` | Yes | Always |
| Agentic operating rules | `AGENTS.md` | Yes | Agentic runs (coding agent, CLI) |
| Path-specific instructions | `.github/instructions/*.instructions.md` | Yes | Path matches `applyTo` |
| Custom agent (team) | `.github/agents/*.agent.md` | Yes | Explicitly invoked or assigned |
| Custom agent (personal) | `~/.copilot/agents/*.agent.md` | No | Explicitly invoked, that user only |
| Agent Skill (team) | `.github/skills/**/SKILL.md` | Yes | Description matches current task |
| Agent Skill (personal) | `~/.copilot/skills/**/SKILL.md` | No | Description matches, that user only |
| MCP server config | Repo MCP settings / `copilot-setup-steps.yml` | Yes | Referenced by an agent's `tools:` list |
| Sandbox setup | `.github/workflows/copilot-setup-steps.yml` | Yes | Every coding agent / code review run |

**Surface cheat sheet**

- Exploring, ambiguous, want to watch → **Agent mode** (IDE or CLI).
- Well-scoped, written as a clear issue, walk away → **Coding agent**.
- Reviewing a diff → **Copilot code review**.
- Greenfield prototype from a sentence → **GitHub Spark**.

**Security cheat sheet**

- Assume the model's reasoning can be manipulated by anything it reads (issues, files, MCP results, web content) — design controls that hold up even when it is.
- Grant `tools` per agent based only on what the role's stated job requires; review every grant like an access-control change, because it is one.
- Audit every skill's full `SKILL.md` body and `scripts/` folder before merging, especially anything requesting `allowed-tools: [shell]`; only pre-approve shell for skills your team wrote or fully reviewed.
- Scope every MCP credential to least privilege; ask "what's the worst outcome if this agent is fully compromised and this credential is all it has" before wiring up any server.
- Keep the coding agent's firewall enabled by default; treat allowlist extensions and firewall disablement as reviewed, logged exceptions.
- Remember the firewall doesn't cover MCP servers or `copilot-setup-steps.yml` — review those files with that gap in mind.
- Keep review-role agents structurally read-only, without exception, to preserve separation of duties.
- Never merge a coding-agent PR without human review — nothing in this book's automation should be read as license to remove that gate.
