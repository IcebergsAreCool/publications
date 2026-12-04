# 15 — Delivery checklist

Use this checklist at design review and before a production release. The
appropriate evidence depends on the feature's impact and organizational
requirements; an unchecked item should have an owner and a clear disposition.

## Product and scope

- [ ] The user, task, expected benefit, and non-goals are documented.
- [ ] Baseline measures, acceptance criteria, and stop conditions are defined.
- [ ] Simpler non-AI approaches have been considered.
- [ ] Known limitations and affected users are identified.

## Architecture

- [ ] The application follows hexagonal architecture: core code imports no
  framework, protocol SDK, ORM, or model provider SDK, and this is enforced
  in CI.
- [ ] Each capability is an input port (use case) with typed command, result,
  and error outcomes.
- [ ] The model sits behind a driven port; a non-AI or fallback adapter exists.
- [ ] REST and MCP adapters call the same use cases and contain only
  translation; channel parity tests pass.
- [ ] The set of use cases exposed to agents via MCP has been reviewed.
- [ ] Clients are identified by verified credentials, and per-client
  profiles control which operations each client sees on MCP and REST.
- [ ] Users are identified through OAuth 2 / OIDC on both REST and MCP, and
  their rights are resolved in the core, intersected with the client's
  profile and delegated scopes.
- [ ] Multi-step workflows are either composite use cases (deterministic) or
  skills (judgment); no skill is relied on for correctness or safety.
- [ ] Skills are served via the MCP Skills extension with fallbacks, version
  controlled, and evaluated; a CI test checks that referenced tools exist.

## Agent-scale traffic

- [ ] Rate, concurrency, and cost limits are keyed by verified client and
  actor, with capacity reserved for interactive users.
- [ ] Per-action, aggregate, and velocity limits are enforced atomically in
  the core; exceeding them routes to approval.
- [ ] Consequential use cases require idempotency keys; agents have batch and
  preview operations.
- [ ] Budgets are reserved before work starts and fail closed.
- [ ] Behavior breakers and kill switches exist per actor, client, use case,
  channel, and model, and have been drilled.

## Testing

- [ ] Core, adapter, parity, contract, and end-to-end tests exist for both
  REST and MCP as described in Chapter 09, and run at the right pipeline
  stage.
- [ ] OpenAPI and MCP tool lists are snapshotted and fuzzed; breaking changes
  fail the build.
- [ ] The access-control matrix passes on both doors.

## Data and controls

- [ ] Data ownership, permitted use, retention, and provider handling are
  understood.
- [ ] Sensitive data is minimized and protected across requests, logs, and
  derived stores.
- [ ] Access controls are enforced before context reaches the model.
- [ ] Model output is validated before downstream use.
- [ ] Timeouts, limits, failure behavior, and fallback paths are tested.
- [ ] Authorization happens in use cases; identity never comes from request
  bodies or tool arguments.
- [ ] Consequential actions remain behind application-side authorization and
  validation, including confirmation enforced in the core.

## Attack resistance

- [ ] Trust boundaries are documented; model output, agent tool arguments,
  content, and third-party MCP servers are treated as untrusted.
- [ ] Model output is a constrained proposal validated in the core, so a fully
  injected model cannot cause an out-of-policy action.
- [ ] No use case or tool combines private data, untrusted content, and
  unconfirmed outbound communication (the lethal trifecta).
- [ ] Stored and rendered model output is plain text or allowlisted markup;
  no links or images leak data.
- [ ] Tool definitions are static, reviewed, and snapshotted; never built from
  data.
- [ ] Object-level authorization, safe query construction, and SSRF-safe
  fetching are in place on both doors.
- [ ] MCP-specific protections are in place: per-client consent for proxies,
  user-bound sessions, `Origin` and `Host` checks for local HTTP servers.
- [ ] An injection corpus and agent red-teaming have run (Chapter 12).

## Quality and safety

- [ ] A representative evaluation set and review rubric exist.
- [ ] Quality, safety, and task success meet agreed thresholds.
- [ ] Edge cases, adversarial inputs, permissions, and failure paths are
  evaluated.
- [ ] Regression results are recorded for the model, prompt, and relevant
  configuration.
- [ ] User correction, escalation, and reporting paths are usable.

## Human oversight

- [ ] Each consequential action has a chosen oversight level (in, on, or out
  of the loop), with the reasons recorded.
- [ ] Review triggers live in a domain review policy and are enforced before
  the side effect, in every channel.
- [ ] Confidence thresholds have been checked against the evaluation set.
- [ ] Approvals arrive only through a human channel; no actor approves their
  own request.
- [ ] Every blocking review has a due time, a safe default outcome, and a
  backup reviewer.
- [ ] Reviewers see the input, sources, and reasons, and can edit, reject,
  or escalate.
- [ ] Review rate, override rate, agreement, and expiries are monitored.

## Release and operations

- [ ] Owners for product, data, risk, security, and operations are named.
- [ ] Cost, latency, reliability, and quality signals are monitored.
- [ ] Logs and traces follow privacy and retention requirements.
- [ ] Rollback, disablement, and incident procedures are ready.
- [ ] A staged release and post-launch review are planned.

## Decision

Record the release decision, evidence, residual risks, accepted limitations,
and accountable approvers. Revisit the decision when the use case, data,
model, provider, or operating context changes materially.
