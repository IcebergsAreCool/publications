# 14 — Operations

Production readiness includes a plan for behavior changes, service failures,
usage growth, and ongoing maintenance. AI features require operational
ownership just like the rest of the application.

## Monitor the right signals

Tag every signal with the channel (REST, MCP, CLI) and the use case, set at
the driving adapter and propagated through the core. Track service
availability, latency, error and timeout rates, token or
inference usage, cost, and rate-limit events. Monitor task-specific quality
signals, human review and override rates (Chapter 13), and user feedback
where they can be collected responsibly.

Do not use raw output volume or user engagement as a proxy for benefit.
Interpret metrics in the context of task success and potential harm.

## Protect observability data

Prefer metadata and outcome categories over recording full prompts and
responses. If content is needed for debugging or evaluation, document the
purpose, limit access and retention, redact sensitive data, and apply the
appropriate consent and policy requirements.

Use correlation identifiers to connect application events without exposing
private content in dashboards or routine logs.

## Manage change

Track versions of models, prompts, retrieval indexes, schemas, and policies.
Evaluate changes before rollout and use canaries, staged deployment, or
feature flags where practical. Keep rollback and feature-disable procedures
tested.

Review provider terms, model availability, pricing, and data handling
periodically. Maintain a fallback or migration plan proportionate to the
feature's criticality. With the model behind a port, the migration plan is
concrete: a second adapter, evaluated against the same test set, selectable by
configuration. Upgrade protocol SDKs such as MCP in their adapters without
touching the core.

## Plan capacity and cost

Set quotas and budgets per client and per actor; agent traffic through MCP
can be bursty, and each tool call may trigger a model call. Estimate spend at
expected and peak usage, then alert on unusual growth. Apply input limits, rate limits, caching only when safe,
and bounded retries. Define acceptable latency and behavior during overload.

Chapter 08 places these controls in the hexagon, including budgets reserved
before work starts, behavior breakers, and kill switches.

## Assign ongoing ownership

Name the team responsible for quality, incidents, data refresh, access
changes, and user support. Schedule reviews of evaluation results and
operational assumptions rather than treating launch as the end of the work.
