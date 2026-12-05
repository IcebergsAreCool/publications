# 14 — Operations

!!! abstract "In short"
    - Watch quality, cost, and the effect on users, not only uptime. Tag every
      signal with the channel and the use case.
    - Watch how often the application rejects, replaces, or holds the model's
      answers. A sudden change is often the first sign that the model's
      behavior has changed.
    - Record metadata, not full prompts and answers, unless you have a
      documented reason.
    - Pin model versions, release every change gradually, and keep a tested
      way back.
    - Launch is the start, not the end. Name the people who own the feature
      afterwards.

A feature is ready for production when there is a plan for what comes after
launch: changes in behavior, failing services, growing usage, and ordinary
maintenance. AI features need owners in operations, like every other part of
the application.

## Monitor the right signals

Tag every signal with the channel (REST, MCP, CLI) and the use case. The
driving adapter sets these tags, and the core passes them on. Then track:

- **service health**: availability, response time, errors, and timeouts,
- **usage and cost**: tokens or other model usage, spending, and rate-limit
  events,
- **how the application handles model output**: how often validation rejects
  it, how often the fallback is used, how often results go to review, and how
  often reviewers change or reject them (Chapter 13),
- **task outcomes**: signals specific to the task, and
- **user feedback**, where it can be collected responsibly.

The handling rates deserve special attention. A model's behavior can change
without any change to your code, for example when a provider updates a model
behind the same name. A sudden shift in how often answers are rejected,
replaced, or sent to review is often the first sign. Alert on it, as you
would on a rise in errors.

Do not treat the amount of AI output, or how much people engage with it, as a
measure of benefit. Read every metric against task success and potential
harm.

## Protect observability data

Record metadata and outcome categories rather than full prompts and answers.
If you need content for debugging or evaluation, write down why. Limit who can
see it and how long it is kept, remove sensitive data, and follow the consent
and policy rules that apply.

Use correlation IDs to connect the events that belong to one request, without
showing private content in dashboards or routine logs.

## Manage change

Keep track of the versions of models, prompts, search indexes, schemas, and
policies. Evaluate every change before rollout. Roll it out gradually where
you can: to a small share of traffic first (a *canary*), in stages, or behind
a feature flag. Test your procedures for rolling back and for switching the
feature off.

Pin the model version in the configuration, so that a provider's update
reaches users only when you decide (Chapter 10). Watch for announcements of
new versions and retirements, and plan each switch as a release. Review
provider terms, prices, and data handling regularly, too. Keep a plan for
falling back to, or moving to, another model, in proportion to how critical
the feature is. With the model behind a port, that
plan is concrete: a second adapter, evaluated against the same test set, that
you can select in configuration. Protocol libraries such as the MCP SDK are
upgraded in their adapters, without touching the core.

## Plan capacity and cost

Set quotas and budgets per client and per user. Agent traffic through MCP can
arrive in bursts, and each tool call may start a model call. Estimate spending
at expected and at peak usage, and alert on unusual growth. Limit input sizes
and request rates, cache only where it is safe, and cap retries. Decide what
response time is acceptable, and how the feature behaves when the system is
overloaded.

Chapter 08 shows where these controls belong in the hexagon, including
budgets reserved before work starts, behavior breakers, and kill switches.

## Assign ongoing ownership

Name the team responsible for quality, incidents, data refresh, access
changes, and user support. Schedule regular reviews of evaluation results and
of the assumptions behind operations. Launch is not the end of the work.
