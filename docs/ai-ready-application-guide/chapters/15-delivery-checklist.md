# 15 — Delivery checklist

!!! abstract "How to use this checklist"
    - Go through it at the design review, and again before a production
      release.
    - How much evidence each item needs depends on the feature's possible
      impact and on your organization's requirements.
    - An unchecked item is not automatically a blocker. But it needs an owner
      and a clear decision: fix it, accept the risk, or rule it out of scope.
    - Each section names the chapters that explain its items.

## Product and scope

A feature whose problem was never pinned down cannot be rescued later. These
items confirm that the team knows which operations it is building, for which
callers, and when it would stop (Chapters 01 and 02).

- [ ] The user, task, expected benefit, and non-goals are documented.
- [ ] Each capability is described as an operation: callers, input, result,
  effect, outcomes, rules, and limits.
- [ ] Rules that only a screen or a controller enforced have been moved into
  the operations.
- [ ] It is decided which callers get which operation; agents get them in
  steps (read, prepare, act).
- [ ] Baseline measures, acceptance criteria, and stop conditions are defined.
- [ ] Simpler non-AI approaches have been considered.
- [ ] Known limitations and affected users are identified.

## Architecture

The architecture decides how expensive every later change will be. These items
check that the hexagon is really in place: a core that knows nothing about
frameworks or models, adapters that only translate, and access control that
works the same on every door (Chapters 04 to 07).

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

Agents call faster and more often than people, and their mistakes spread just
as quickly. These items check that limits, budgets, and switches are sized for
that (Chapter 08).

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

With two doors to the same core, the main risk is that they drift apart. These
items check that the test suite covers each layer once and proves that both
doors behave alike (Chapter 09).

- [ ] Core, adapter, parity, contract, and end-to-end tests exist for both
  REST and MCP as described in Chapter 09, and run at the right pipeline
  stage.
- [ ] OpenAPI and MCP tool lists are snapshotted and fuzzed; breaking changes
  fail the build.
- [ ] The access-control matrix passes on both doors.

## Data and controls

These items cover the data the feature uses and the controls that keep it from
acting outside its authority (Chapters 03, 04, and 06).

- [ ] Callers and outside services reach data only through operations;
  agents receive only the fields their task needs.
- [ ] Data ownership, permitted use, retention, and provider handling are
  understood.
- [ ] Proposed and accepted values, review status, and their origin are
  stored, with an owner and a retention period.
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

An AI-ready application has more untrusted parties than a classic web
application, including the model's own output. These items check the defenses
against the common attacks on REST and MCP (Chapter 12).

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

A good demo is not evidence. These items check that quality and safety have
been measured against agreed thresholds, on realistic and adversarial cases,
and that the application handles the model's bad and inconsistent answers
safely (Chapters 10 and 11).

- [ ] Every kind of model answer has a defined outcome in the application:
  unavailable, refused, unparseable, against the rules, or uncertain.
- [ ] Accepted answers are stored and reused; the model is called again only
  when it gave no usable answer.
- [ ] A representative evaluation set and review rubric exist.
- [ ] Quality, safety, and task success meet agreed thresholds.
- [ ] Evaluation runs each example several times and records what the
  application did with each answer: accepted, rejected, replaced, or
  reviewed.
- [ ] Edge cases, adversarial inputs, permissions, and failure paths are
  evaluated.
- [ ] Regression results are recorded for every model version, prompt, and
  relevant setting.
- [ ] User correction, escalation, and reporting paths are usable.

## Human oversight

Where a person reviews AI output, the review must actually hold, in every
channel, and must be a real decision rather than a rubber stamp. These items
check both (Chapter 13).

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

Launch is the start of operation, not the end of the project. These items
check that someone owns the feature afterwards and can see, change, and stop
it (Chapter 14).

- [ ] Owners for product, data, risk, security, and operations are named.
- [ ] Cost, latency, reliability, and quality signals are monitored.
- [ ] The model version is pinned, and the rates at which answers are
  rejected, replaced, or sent to review are monitored and alerted on.
- [ ] Logs and traces follow privacy and retention requirements.
- [ ] Rollback, disablement, and incident procedures are ready.
- [ ] A staged release and post-launch review are planned.

## Decision

Write down the release decision, together with:

- the evidence it is based on,
- the risks that remain, and the limitations you accepted, and
- the people accountable for approving it.

Revisit the decision whenever the use case, the data, the model, the
provider, or the way the feature is operated changes significantly.
