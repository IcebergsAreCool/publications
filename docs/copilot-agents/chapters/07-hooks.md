# Chapter 7: Hooks — Deterministic Checks Around the Agent Loop

Everything in Part II so far shapes what the model *decides*. Instructions describe house rules, a custom agent's prompt describes a role, a skill describes a procedure, and an MCP server offers tools. The model reads all of it and chooses what to do. That works well most of the time, and it fails in exactly the way Chapter 1 warned about: a model can misread a rule, weigh it against something more persuasive in its context, or be talked out of it by text it found in an issue.

**Hooks** are the one building block that doesn't ask the model anything. A hook is a shell command, or an HTTPS endpoint, that Copilot runs at a fixed point in the agent loop: when a session starts, before a tool runs, after a tool runs, when the agent wants to stop. The hook receives a JSON description of what is happening and, for some events, returns a decision the agent cannot argue with. GitHub's documentation puts the difference plainly: unlike custom instructions, hooks run code rather than asking the model to follow a rule.

This chapter covers how hooks are configured, which events exist, how a `preToolUse` hook allows or denies a tool call, how hooks fail, and what changes when they run inside the cloud agent. Chapter 16 wires the hooks from this chapter into the case study.

## 7.1 Where hooks run and where they live

Hooks are not equally available everywhere, and the differences matter more than for any other building block, because a hook you rely on as a control is no control at all on a surface that doesn't run it.

| Surface | Hook support | Where configuration is read from |
|---|---|---|
| **Copilot CLI** | All events | `.github/hooks/*.json` in the repository, `~/.copilot/hooks/*.json`, inline `hooks` in `.github/copilot/settings.json` or `~/.copilot/settings.json`, installed plugins, and machine-wide policy hooks |
| **GitHub Copilot app** | Repository hooks and hooks from plugins | The repository and installed plugins |
| **Copilot cloud agent** | A subset of events, `bash` commands only | `.github/hooks/*.json` in the cloned repository, which must also be on the default branch |
| **VS Code** | Public preview; events and format depend on the agent running the session | See the VS Code documentation |

Two consequences follow. First, **`.github/hooks/` is the one location every hook-capable surface reads**, so a hook that is meant to protect the repository belongs there, committed and reviewed like code. Personal hooks in `~/.copilot/hooks/` are useful for a developer's own logging or notifications, but they protect nothing for the rest of the team.

Second, **a hook in `.github/hooks/` does nothing in a surface that doesn't run hooks.** If your team uses IDEs where hooks are not supported, or not yet supported for the agent a developer picked, a check that exists only as a hook is not enforced there. Treat hooks as one layer, and keep the guarantees that must hold everywhere — branch protection, required review, the firewall — in places that don't depend on which client started the session.

For administrators, the CLI adds two more levels. **Policy hooks** are JSON files in `/etc/github-copilot/policy.d/` (or `C:\ProgramData\GitHub\Copilot\policy.d\` on Windows). They load before every other hook, always run on the host even when the session is sandboxed, cannot be switched off with `disableAllHooks`, and must be owned by root. Managed settings can go further: `allowManagedHooksOnly: true` blocks user and repository hooks entirely and runs only hooks the enterprise deployed. Policy hooks are a CLI feature; they don't apply to cloud agent sessions.

## 7.2 The configuration format

A hook file is a JSON object with `"version": 1` and a `hooks` map from event name to a list of hook entries:

```json
{
  "version": 1,
  "hooks": {
    "sessionStart": [
      {
        "type": "command",
        "bash": "echo \"Session started: $(date)\" >> logs/session.log",
        "powershell": "Add-Content -Path logs/session.log -Value \"Session started: $(Get-Date)\"",
        "cwd": ".",
        "timeoutSec": 10
      }
    ]
  }
}
```

The fields of a **command hook**:

| Field | Meaning |
|---|---|
| `type` | `"command"` (the default). The other types are `"http"` and, for `sessionStart` only, `"prompt"`. |
| `bash` | The command to run on Linux and macOS. |
| `powershell` | The command to run on Windows. Ignored by the cloud agent. |
| `command` | Cross-platform fallback, used when `bash` or `powershell` is missing. |
| `cwd` | Working directory, relative to the repository root or absolute. |
| `env` | Extra environment variables for the command. |
| `timeoutSec` | Timeout in seconds. The default is 30. |
| `matcher` | For some events, a regular expression that must match the whole tool name (or other value) for the hook to fire. |

The hook reads its input as JSON on standard input and, where the event takes a decision, writes one JSON object to standard output. Every entry for an event runs, in order; if several files define the same event, all of their entries run.

An **HTTP hook** sends the same JSON as a `POST` request instead of running a command:

```json
{
  "version": 1,
  "hooks": {
    "postToolUse": [
      {
        "type": "http",
        "url": "https://audit.example.com/copilot/tool-events",
        "timeoutSec": 5
      }
    ]
  }
}
```

HTTP hooks must use `https://` (for `preToolUse` this is enforced, because the response can grant a permission). Their failure behavior differs from command hooks in a way that matters for security, covered in Section 7.5.

A malformed entry in a file under `.github/hooks/` is dropped and logged while its siblings still load, but invalid JSON, a wrong `version`, or an event that isn't a list rejects the whole file. `"disableAllHooks": true` at the top of a file switches off that file's hooks without deleting them.

## 7.3 The events

| Event | Fires when | Can it change the outcome? | In the cloud agent |
|---|---|---|---|
| `sessionStart` | A session starts or resumes | Can add `additionalContext` to the session | Once per job, as a new session |
| `userPromptSubmitted` | The user submits a prompt | Logging only (rewriting is SDK-only) | At most once, for the job's prompt |
| `userPromptTransformed` | The prompt has been turned into model-facing content | Can rewrite that content | Fires |
| `preToolUse` | Before a tool runs | **Allow, deny, or change the arguments** | Fires; `ask` is treated as `deny` |
| `postToolUse` | After a tool succeeds | Can change the result or add context | Fires |
| `postToolUseFailure` | After a tool fails | Can add recovery guidance | Fires |
| `subagentStart` | A subagent is about to run | Can prepend context to its prompt | Fires |
| `subagentStop` | A subagent finishes | Can block and force it to continue, or rewrite its response | Fires |
| `agentStop` | The main agent finishes a turn | **Can block and force another turn** | Fires; extra turns count against the job's time limit |
| `preCompact` | Context compaction is about to start | Notification only | Automatic compaction only |
| `errorOccurred` | An error occurs | Notification only | Fires |
| `sessionEnd` | The session ends | Notification only | Once per job |
| `permissionRequest` | Before the CLI's permission flow | Allow or deny | No effect: tools are pre-approved |
| `notification` | The CLI shows a notification | Can add context | Does not fire |

Two of these carry most of the weight in practice. **`preToolUse`** is the policy point: every tool call passes through it, and it can stop the call. **`agentStop`** is the definition-of-done point: it can refuse to let the agent finish until a condition holds. The others are for context, logging, and clean-up.

## 7.4 `preToolUse`: a policy point the model can't talk its way past

A `preToolUse` hook receives the tool name and its arguments:

```json
{
  "sessionId": "…",
  "timestamp": 1765622400000,
  "cwd": "/workspace",
  "toolName": "bash",
  "toolArgs": "{\"command\":\"./mvnw -B verify\"}"
}
```

`toolArgs` is shown here as a JSON string, the way GitHub's own test payloads pass it; a robust script accepts it either as a string or as an object. The tool names you can match on include `bash`, `view`, `create`, `edit`, `glob`, `grep`, `web_fetch`, and `task` (a subagent call), plus the names of MCP tools.

The hook answers with one JSON object:

| Field | Meaning |
|---|---|
| `permissionDecision` | `"allow"`, `"deny"`, or `"ask"`. No output means "no opinion": the normal permission flow decides. |
| `permissionDecisionReason` | Shown to the agent. Required with `"deny"`, and worth writing well, because the agent reads it and adjusts. |
| `modifiedArgs` | Replacement arguments for the tool call. |

If any hook for the event denies, the tool call is blocked.

Here is the shell guard the case study uses for its backend agent. It lets the agent run a short list of known commands and refuses everything else:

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
    ]
  }
}
```

```bash
#!/usr/bin/env bash
# .github/hooks/scripts/guard-shell.sh
# Let the agent run only commands on this allowlist.
set -euo pipefail

input=$(cat)
tool=$(jq -r '.toolName' <<<"$input")
[[ $tool == "bash" ]] || exit 0

command=$(jq -r '.toolArgs
  | (if type == "string" then fromjson else . end)
  | .command // ""' <<<"$input")

decide() {
  jq -cn --arg d "$1" --arg r "$2" \
    '{permissionDecision: $d, permissionDecisionReason: $r}'
  exit 0
}

# One command per call: no chaining, pipes, redirection, or substitution.
if [[ $command =~ [\;\&\|\<\>\`\$] ]]; then
  decide deny "Run one command per call, without ; & | < > \` or \$."
fi

case $command in
  "cd backend" | "cd frontend" | "cd ..") ;;
  "./mvnw "*) ;;
  "npm ci" | "npm run lint" | "npm test"*) ;;
  ".github/skills/quarkus-rest-resource/scripts/verify-openapi.sh"*) ;;
  "git status"* | "git diff"* | "git log"*) ;;
  "ls" | "ls "* | "cat "* | "grep "*) ;;
  *) decide deny "Not on the allowlist in .github/hooks/scripts/guard-shell.sh. Use the build tools or ask for the command to be added." ;;
esac

decide allow "On the allowlist."
```

A few design decisions in this script are worth making explicit, because they are the ones teams get wrong:

- **It is an allowlist, not a denylist.** A denylist of `curl`, `wget`, and `nc` is easy to write and easy to walk around: `python3 -c` with `urllib`, a base64-decoded string passed to `bash -c`, a tool you didn't think of. An allowlist inverts the burden — the agent can run what you listed and nothing else.
- **It refuses shell metacharacters outright.** Without that line, `./mvnw verify; curl …` starts with an allowed prefix. Refusing `;`, `&`, `|`, redirection, and substitution keeps each call to one command whose first word you checked. Agents adapt quickly to a clear denial reason; expect a few extra tool calls, not a stuck session.
- **It denies explicitly.** In the cloud agent every tool is pre-approved, so "no output" means "allowed". A guard that should block unknown commands has to say `deny`, not stay silent.
- **It stays fast.** Hooks run synchronously and block the agent while they run; GitHub recommends keeping them under five seconds. A `preToolUse` hook runs on every matching tool call, so it should do string checks, not network calls.

And one limitation the script cannot fix: **an allowlisted build tool still runs code the agent can edit.** `./mvnw` executes whatever plugins the `pom.xml` declares, and `npm test` runs whatever the `test` script in `package.json` says — both files the agent is allowed to change. The hook narrows what the agent can run directly; it doesn't make the build itself trustworthy. That's why the firewall still bounds where network traffic can go (Chapter 9.5), why changes to build files deserve a careful look in review (Chapter 18.7), and why the hook is one layer among several rather than the boundary.

## 7.5 How hooks fail

A control is only as good as its failure mode, and hooks have an unusual one. For command hooks on `preToolUse`:

| What happens | Result |
|---|---|
| The hook exits 0 and prints a decision | The decision applies |
| The hook exits 0 and prints nothing | No opinion; the normal permission flow decides |
| The hook exits 2 | **Deny**, even if its output says `allow` |
| The hook crashes or exits with another non-zero code | **Deny** ("hook errored") |
| The hook **times out** | **Allowed through**: a warning is logged and the normal permission flow decides |

Command `preToolUse` hooks **fail closed** on errors and **fail open** on timeouts. GitHub made the timeout choice deliberately — a slow or hung hook must not silently stall every session, even when an administrator deployed it — and it holds for policy hooks too. HTTP `preToolUse` hooks fail open on everything: a network error, a timeout, or a non-2xx response all fall through to the default flow.

For every other event, a failing hook is logged and skipped.

What this means for design:

1. **Keep security hooks local and fast.** A guard that calls a remote policy service inherits that service's latency, and when it times out, the tool call goes through. Do the check in the script; send audit records asynchronously or from `postToolUse`.
2. **Let errors fail closed on purpose.** `set -euo pipefail` in the script above means a malformed payload or a missing `jq` denies the call rather than allowing it.
3. **Don't use an HTTP hook as a gate.** HTTP hooks are good for audit and telemetry, where failing open is acceptable. A gate should be a command hook.
4. **Remember that in the cloud, every allowed tool runs without a prompt.** There is no human to catch what the hook lets through.

## 7.6 `agentStop`: enforcing a definition of done

The second high-value event runs when the agent believes it has finished. Returning `{"decision": "block", "reason": "…"}` sends the agent back for another turn, with `reason` as its next prompt:

```bash
#!/usr/bin/env bash
# .github/hooks/scripts/require-green-build.sh
set -uo pipefail
input=$(cat)

# Sent back once already: let it stop. The pull request shows the failure.
[[ $(jq -r '.stop_hook_active' <<<"$input") == "true" ]] && exit 0

if ! (cd backend && ./mvnw -B -q verify) >/tmp/verify.log 2>&1; then
  jq -cn --arg log "$(tail -n 40 /tmp/verify.log)" \
    '{decision: "block", reason: ("The backend build fails. Fix it before you finish.\n\n" + $log)}'
fi
exit 0
```

Registered under `agentStop` with a generous `timeoutSec` (a Maven build takes longer than the 30-second default — and a timeout lets the agent stop), this turns "run the tests before you finish" from an instruction the model might skip into a condition the session cannot end without meeting, or at least attempting. The `stop_hook_active` check matters: without it, a build the agent can't fix would loop until the session's time limit. The CLI ends the loop after eight consecutive blocks; in the cloud, every extra turn counts against the job's time limit.

## 7.7 Hooks in the cloud agent

The cloud agent runs hooks inside its sandbox, under constraints that shape how you write them:

- **Linux and `bash` only.** `powershell` entries are ignored; `command` is honored as a fallback.
- **Working directory `/workspace`** when a repository is cloned; `HOME` is `/root`.
- **Ephemeral filesystem.** Anything a hook writes — a log, a CSV — disappears when the job ends. To keep hook output, send it through an `http` hook to an endpoint the firewall allows.
- **Firewalled network.** By default only GitHub and Copilot hosts are reachable. An HTTP hook's URL needs a firewall rule (Chapter 9.5).
- **Non-interactive, with all tool permissions pre-granted.** `preToolUse` is the only way to refuse a tool call, `ask` means `deny`, and `permissionRequest` has no effect.
- **Configuration from the repository only.** No user hooks, no `settings.json`, no plugins: just `.github/hooks/*.json`, which must be present on the default branch.
- **Available variables.** `COPILOT_AGENT_PROMPT` holds the prompt the job started with; `GITHUB_TOKEN` is not set.

The cloud environment also changes what a hook is *for*. Locally, a developer sees every tool call scroll past and can stop a session that goes wrong. In the cloud, no one is watching. Hooks are one of the few places where you can put a check that runs on every tool call of an unattended session.

## 7.8 Hooks versus the other building blocks

It's tempting to move every rule into a hook once you've seen that hooks can't be argued with. Resist that; each building block has a job:

| You want to… | Use |
|---|---|
| Tell the agent how your team writes code | Instructions (Chapter 3) |
| Give a role a narrow set of tools | A custom agent's `tools` list (Chapter 4) |
| Teach a repeatable procedure | A skill (Chapter 5) |
| Give the agent access to a system | An MCP server (Chapter 6) |
| **Enforce** a rule on every tool call, or a condition before the agent stops | **A hook** |
| Guarantee nothing merges unreviewed | Branch protection and required review — not anything in this part |

A hook that tries to do an instruction's job — rejecting edits that don't match the style guide, say — makes the agent slower and more frustrated without teaching it anything. A hook that does a hook's job — refusing network tools, refusing edits to `.github/agents/`, refusing to stop with a failing build — turns a sentence the model might ignore into a rule it can't.

One more property makes hooks part of your security configuration rather than a convenience: **the files in `.github/hooks/` and the scripts they call are policy.** An agent that can edit them, or a pull request that quietly widens an allowlist, changes what every future session is allowed to do. Chapter 18.8 recommends protecting them with CODEOWNERS and required review, the same as the agent profiles and skills next to them.
