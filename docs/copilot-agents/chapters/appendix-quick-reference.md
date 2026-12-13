# Appendix: Quick Reference

## Where things live

| Building block | Location | In Git? | Used when |
|---|---|---|---|
| Repository instructions | `.github/copilot-instructions.md` | Yes | Every request in the repository |
| Path-specific instructions | `.github/instructions/**/*.instructions.md` | Yes | A file matches `applyTo`; `excludeAgent` keeps it from code review or the cloud agent |
| Agent instructions | `AGENTS.md` (nearest one wins), or `CLAUDE.md` / `GEMINI.md` at the root | Yes | Agent sessions and code review |
| Organization instructions | Organization Copilot settings | No | GitHub website and code review |
| Personal instructions | Personal Copilot settings; `.copilot/copilot-instructions.md` in dotfiles for cloud sandboxes | No | That user only |
| Custom agent (repository) | `.github/agents/NAME.agent.md` | Yes | Selected by a person, or chosen from its `description` unless `disable-model-invocation: true` |
| Custom agent (organization, enterprise) | `agents/NAME.agent.md` in `.github` or `.github-private` | Yes, in that repository | Same; a repository file with the same name wins |
| Custom agent (personal) | `~/.copilot/agents/`; `.copilot/agents/` in dotfiles | No | That user only |
| Skill (project) | `.github/skills/NAME/SKILL.md`, also `.claude/skills/` or `.agents/skills/` | Yes | Its `description` matches the task |
| Skill (personal) | `~/.copilot/skills/` or `~/.agents/skills/`; `.copilot/skills/` in dotfiles | No | That user only |
| Hooks | `.github/hooks/*.json` | Yes, default branch | Every matching event in a session |
| Setup steps | `.github/workflows/copilot-setup-steps.yml` | Yes, default branch | Actions sessions and code review |
| MCP servers (cloud) | Repository settings → Copilot → MCP servers | No | Cloud agent, automations, code review |
| MCP servers (one agent) | `mcp-servers` in an `.agent.md` profile | Yes | Sessions with that agent (cloud agent, CLI) |
| MCP servers (VS Code) | `.vscode/mcp.json` or user configuration | Optional | Local VS Code sessions |
| Plugins for cloud sessions | `.github/copilot/settings.json` | Yes | Cloud sessions |
| Agents secrets and variables | Repository or organization settings | No | Cloud sessions; `COPILOT_MCP_` names reach MCP servers only |
| Firewall | Settings → Copilot → Internet access | No | Cloud agent and code review |
| Automations | Copilot automations settings | No | Their trigger fires |
| Agentic workflows | `.github/workflows/NAME.md` plus compiled `NAME.lock.yml` | Yes, default branch | Their trigger fires |
| Managed settings | `managed-settings.json` in `.github-private`, or device management | Yes / No | Local clients of licensed users |

## Agent profile fields

| Field | Purpose | Notes |
|---|---|---|
| `description` | Routing and the picker | Required |
| `name` | Display name | Defaults to the file name |
| `tools` | Least-privilege allowlist | **Omitted = all tools.** Aliases `read`, `search`, `edit`, `execute`, `agent`, `web`, `todo`; MCP tools as `server/tool` or `server/*` |
| `target` | `vscode` or `github-copilot` | Both by default |
| `disable-model-invocation` | Only a person can select the agent | Use for agents with `edit` or `execute` |
| `user-invocable` | `false` hides the agent from the picker | Only other agents can call it |
| `model` | Model for the agent | IDEs and CLI only; ignored on GitHub |
| `handoffs` | Buttons to the next agent | VS Code Local harness only; object syntax |
| `mcp-servers` | MCP servers for this agent | Cloud agent and CLI; secrets as `${{ secrets.COPILOT_MCP_NAME }}` |
| `metadata` | Annotations | Free-form |

## Hook essentials

```json
{
  "version": 1,
  "hooks": {
    "preToolUse": [
      { "type": "command", "matcher": "bash",
        "bash": ".github/hooks/scripts/guard-shell.sh", "timeoutSec": 10 }
    ],
    "agentStop": [
      { "type": "command",
        "bash": ".github/hooks/scripts/require-green-build.sh", "timeoutSec": 600 }
    ]
  }
}
```

- `preToolUse` answers `{"permissionDecision": "allow" | "deny" | "ask", "permissionDecisionReason": "…"}`. In the cloud, `ask` means deny and no answer means allow.
- `agentStop` answers `{"decision": "block", "reason": "…"}` to send the agent back; check `stop_hook_active` to avoid loops.
- Command hooks **fail closed** on errors and exit code 2, **fail open** on timeouts. HTTP hooks fail open.
- Cloud: Linux and `bash` only, working directory `/workspace`, ephemeral filesystem, firewalled network, configuration from the default branch.

## Commands worth knowing

| Command | What it does |
|---|---|
| `gh skill search`, `gh skill preview` | Find a skill and read it before installing |
| `gh skill install OWNER/REPO NAME --pin REF` | Install a skill at a fixed version |
| `gh skill update` | Check installed skills for upstream changes and update them |
| `gh skill publish --dry-run` | Check a skill before publishing it |
| `gh aw compile` | Compile an agentic workflow to its `.lock.yml` |
| `/sandbox enable`, `/sandbox policy` | Turn on local sandboxing in Copilot CLI; show what it allows |
| `/permissions assisted` | Use assisted permissions in a CLI session |

## Surface cheat sheet

- Exploring, ambiguous, want to watch → **a local agent session** (IDE, CLI, or the Copilot app).
- Unclear task, want to agree on an approach first → **research, plan, and iterate** on GitHub.
- Well-scoped, written as a clear issue, walk away → **assign it to the cloud agent**.
- Recurring, event- or schedule-driven → **an automation**, or an **agentic workflow** when its definition should live in Git.
- Reviewing a diff → **Copilot code review**, with a `code-review` skill for your checklist.
- A pull request blocked by a flaky check or a conflict → **Agent Merge**.

## Security cheat sheet

- Assume the model's reasoning can be manipulated by anything it reads (issues, files, MCP results, web content, configuration on a pull request's branch) — design controls that hold up even when it is.
- Write `tools` explicitly in every agent profile; an omitted list grants everything. Review every grant like an access-control change, because it is one.
- Use hooks for what must not be left to judgment: an allowlist for shell commands, and a definition of done before the agent stops. Keep them local and fast.
- Audit every skill's full `SKILL.md` body and `scripts/` folder before merging; install third-party skills pinned. `allowed-tools` pre-approves tools, it doesn't restrict them — and in the cloud everything is pre-granted anyway.
- Scope every MCP credential to least privilege; ask "what's the worst outcome if this agent is fully compromised and this credential is all it has" before wiring up any server. Prefer an agent profile's `mcp-servers` when only one role needs the server.
- Keep the cloud agent's firewall enabled; treat allowlist extensions and firewall disablement as reviewed, logged exceptions. Remember it doesn't cover MCP servers or setup steps.
- Keep credentials the agent must never hold in Actions secrets; give the agent Agents secrets only, `COPILOT_MCP_` for anything an MCP server needs.
- Put agent configuration under CODEOWNERS and a ruleset: required code owner review, stale approvals dismissed, approval of the most recent push required.
- Keep review-role agents structurally read-only, and keep Copilot approvals off where Copilot writes code.
- Disable unconditional approval (`--yolo`) in managed settings; use local sandboxing for local sessions.
- Never merge an agent's pull request without human review — nothing in this book's automation should be read as license to remove that gate.
