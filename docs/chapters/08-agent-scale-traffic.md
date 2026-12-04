# 08 — Agent-scale traffic

Chapter 01 warned that an AI agent acting for a user produces
**machine-speed traffic**:

- An agent makes far more calls, much faster, than the same user clicking
  through an interface.
- One request such as "clear the backlog" can fan out into dozens or hundreds
  of reads and writes within seconds, and mistakes spread just as fast.
- Capacity, rate limits, quotas, idempotency, and cost controls must be sized
  for agent traffic, not human traffic.
- Risky actions need checks that do not depend on someone noticing in time.

These risks are well documented. OWASP lists *Unbounded Consumption* as
[LLM10:2025](https://genai.owasp.org/llmrisk/llm102025-unbounded-consumption/).
Its [Top 10 for Agentic Applications](https://genai.owasp.org/top-10-for-agentic-applications-2026/)
includes *ASI02: Tool Misuse and Exploitation* and *ASI08: Cascading Failures*.
Their mitigations include usage ceilings, "blast-radius guardrails such as
quotas, progress caps, circuit breakers", and throttling or pausing on
anomalies.

This chapter shows where each of those controls belongs in a hexagonal
application. The short answer: **put each control where the information it
needs lives.** Admission control goes in the driving adapters. Business limits
go in the core. Protection of dependencies goes in the driven adapters. The
switches go in the composition root.

## Where each control lives

```mermaid
flowchart LR
    subgraph DA[Driving adapters]
        RL[Admission control:<br/>rate, concurrency,<br/>size limits per client]
    end
    subgraph Core
        IDEM[Idempotency]
        BR[Blast-radius policy:<br/>per-action and aggregate caps]
        BUD[Budgets]
        APP[Approval of<br/>held proposals]
    end
    subgraph DR[Driven adapters]
        BH[Bulkheads, token buckets,<br/>retry budgets, breakers<br/>per dependency]
    end
    KS[Kill switches<br/>composition root / flags]
    RL --> IDEM --> BR --> BUD --> APP --> BH
    KS -.-> RL
    KS -.-> BR
    KS -.-> BH
```

| Control | Location | Why there |
| --- | --- | --- |
| Rate and concurrency limits per client, actor, and operation | Driving adapter (or gateway in front of it) | Cheapest place to reject; knows the client profile (Chapter 06) |
| Signaling back-off (`429`, `Retry-After`, tool errors) | Driving adapter | Protocol-specific translation |
| Idempotency | Core, with a store behind a port | A use-case guarantee that holds for every channel |
| Per-action and aggregate limits ("blast radius") | Core policy | These are business rules: how much may change, how fast, by whom |
| Cost budgets | Core, with a ledger behind a port | Spend is a business decision. The model adapter reports usage |
| Human approval above thresholds | Core (held proposal, approved by another person, Chapter 13) | Must hold whatever the client or channel |
| Provider limits, bulkheads, retries, dependency breakers | Driven adapters | Each knows its dependency's limits and failure modes |
| Kill switches | Composition root and feature flags, consulted by adapters and core | Operational, must work without a deploy |

## Key everything by identity, not by connection

Limits keyed by IP address or connection do not work for agents. One agent
can run many parallel sessions, and a hosted assistant serves many users from
the same addresses. Key limits by the verified identities from Chapter 06:

- **client** (which application or agent),
- **actor** (which user it acts for),
- **operation** (which use case), and
- for aggregate limits, a **time window**.

Requests per minute is a weak unit when one operation reads a cached
status and another triggers a model call and a database write. Give each
operation in the catalog a **cost weight** and meter in units:

```python
@dataclass(frozen=True)
class Operation:
    name: str
    invoke: Callable[[UseCases, Actor, dict], object]
    required_scopes: frozenset[str]
    cost_units: int = 1            # get_ticket_status = 1, triage_ticket = 20
    side_effects: bool = False     # drives idempotency and approval rules
    rest: RestBinding | None = None
    mcp: McpBinding | None = None
```

Client profiles then express limits in units per window and in concurrent
calls:

```yaml
support-copilot:
  operations: [list_untriaged_tickets, triage_ticket, draft_reply, request_review]
  limits:
    units_per_minute: 2000
    burst_units: 400
    max_concurrent_calls: 8

partner-agent-globex:
  operations: [get_ticket_status, open_ticket]
  limits:
    units_per_minute: 300
    burst_units: 60
    max_concurrent_calls: 2
```

## Driving adapters: admission control

Admission control rejects work early and cheaply, before it reaches the
core.

- **Token buckets per (client, actor)** allow short bursts and cap the
  sustained rate. A token bucket per client on top caps the total across all
  of that client's users.
- **Concurrency limits per (client, actor)** stop fan-out from parallel tool
  calls. A burst of 50 simultaneous `triage_ticket` calls queues or fails
  fast instead of starting 50 model calls.
- **Reserved capacity for interactive traffic.** Human-facing requests and
  agent or batch requests draw from separate pools. Agents cannot starve the
  web UI. Prioritize interactive work in shared queues.
- **Input limits.** Cap payload sizes, list lengths, and page sizes, so that
  one call cannot carry the work of a thousand.

The counters must be shared across instances (in a central store) and
updated atomically. Otherwise parallel requests at machine speed slip through
between read and write.

### Telling clients to slow down

Agents adapt well to clear, machine-readable back-off signals. Translate the
core's `RateLimited` and `BudgetExhausted` errors per protocol (extending the
error table in Chapter 05):

| Outcome | REST | MCP |
| --- | --- | --- |
| Rate or concurrency limit | `429 Too Many Requests` with `Retry-After` | Tool result with `isError: true`: "Rate limit reached for `triage_ticket`. Retry after 30 seconds, or use `triage_tickets` for batches." |
| Budget exhausted | `429` (or `403` if the budget will not refill soon) with a problem type such as `/errors/budget-exhausted` | `isError: true`, stating that the user's or client's budget for this period is used up and that retrying will not help |
| Overloaded dependency | `503` with `Retry-After` | `isError: true`, suggesting retry later or handing off to a person |

On REST, consider also sending the `RateLimit-Policy` and `RateLimit` header
fields defined in the IETF HTTPAPI working group's
[RateLimit header fields draft](https://datatracker.ietf.org/doc/draft-ietf-httpapi-ratelimit-headers/).
They let well-behaved clients pace themselves *before* they hit the limit.
At the time of writing it is still an Internet-Draft, not an RFC, so treat
the format as subject to change.

On MCP, write the message for a model reader. Say whether retrying makes
sense, when, and what to do instead. An agent that is told "use the batch
tool" makes one call instead of a hundred.

The MCP 2026-07-28 revision made requests self-contained (stateless). One
stated benefit is that gateways can route, meter, and rate-limit individual
requests without session affinity. Gateway limits complement the
adapter's limits. They do not replace the core's business limits below.

## Shape the use cases for agents

The most effective way to reduce agent traffic is to give agents fewer,
bigger operations.

- **Batch use cases.** `triage_tickets(ticket_ids: list[str])` (at most 50)
  replaces 50 calls with one. The core can then check limits for the whole
  batch at once, run it in one transaction or job, and request a single
  approval.
- **Previews.** For consequential bulk actions, make the first step a
  proposal that returns *what would happen*: counts, totals, and a sample.
  `propose_bulk_close` → `confirm_bulk_close` is the batch form of the
  propose/confirm pattern from Chapter 05.
- **Queries that answer the question.** A `count_untriaged_tickets` or a
  filterable `list_untriaged_tickets` with a server-enforced maximum page size
  stops agents from paging through everything to count it.
- **Naturally idempotent commands.** "Set priority to `high`" can be repeated
  safely. "Increase priority" cannot. Prefer commands that set a state.

Skills (Chapter 07) should direct agents to these operations, and
the error messages above should point to them.

## The core: idempotency, blast radius, budgets, approval

### Idempotency is a use-case guarantee

At machine speed, retries are certain: agent frameworks retry, hosts retry,
networks retry. For every operation with `side_effects=True`:

- **Require an idempotency key** from agent clients for consequential use
  cases. REST clients send it as an `Idempotency-Key` header. MCP tools take
  it as a parameter whose description tells the model to reuse the same key
  when retrying the same action.
- **Scope keys** by actor and operation, store the outcome behind an
  `IdempotencyStore` port, and return the stored outcome on repeat.
- **Reserve the key atomically before doing the work**, so two concurrent
  retries cannot both proceed.

Driven adapters must never automatically retry a side-effecting call unless
the downstream operation is itself idempotent.

### Blast radius is a business rule

A per-action cap alone is not enough. An agent can make many actions that
each stay below it and together cause damage no single action could. The
core therefore checks **per-action**, **aggregate**, and **velocity** limits
before every consequential action:

```python
# domain/blast_radius.py
@dataclass(frozen=True)
class Limits:
    per_action_max: Decimal        # e.g. refund ≤ 200
    window: timedelta              # e.g. 1 hour
    window_max_count: int          # e.g. ≤ 20 refunds
    window_max_amount: Decimal     # e.g. ≤ 1,000 in total
    velocity_window: timedelta     # e.g. 1 minute
    velocity_max_count: int        # e.g. ≤ 3 refunds


class BlastRadiusPolicy:
    def __init__(self, limits_for: Callable[[Actor, str], Limits]) -> None:
        self._limits_for = limits_for   # may differ for agent vs. human clients

    def admit(self, actor: Actor, kind: str, amount: Decimal,
              ledger: "ActionLedger") -> None:
        limits = self._limits_for(actor, kind)
        if amount > limits.per_action_max:
            raise NeedsApproval(kind, reason="above per-action limit")
        breached = ledger.try_reserve(actor, kind, amount, limits)  # atomic
        if breached == "velocity":
            raise NeedsApproval(kind, reason="too many actions in a short time")
        if breached == "aggregate":
            raise NeedsApproval(kind, reason="aggregate limit for this period")
```

```python
# application/ports.py
class ActionLedger(Protocol):
    def try_reserve(self, actor: Actor, kind: str, amount: Decimal,
                    limits: Limits) -> Literal["aggregate", "velocity"] | None:
        """Atomically add the action to the actor's totals for both windows
        if, and only if, the result stays within all limits. Otherwise reserve
        nothing and return the limit that would be breached."""
```

Notes on this design:

- The limits are **business rules**, so they live in the domain and are
  configured by people accountable for the risk, not by whoever runs the
  gateway.
- **Velocity catches runaway loops early.** An agent stuck in a loop can
  issue the hour's 20 refunds in a few seconds. The aggregate limit alone
  would stop it only after the damage is done; the short velocity window
  stops it after a handful of actions, at a pace no person works at.
- Limits can depend on the **client** (`client_id`) in the `Actor`. An agent
  client may get lower caps than the same user working in the UI.
- Exceeding a limit leads to **approval, not failure**. `NeedsApproval`
  stores the proposal for a person with the authority to approve it
  (Chapter 13), so legitimate work waits rather than being lost.
- The ledger reservation must be **atomic** (a conditional database update or
  an atomic counter). A check followed by a separate write is a race at machine
  speed.

### Budgets: count cost, not calls

Model usage makes cost per call highly variable. Give each actor, client,
and tenant a budget per period. Spend it through a `BudgetLedger` port:

1. **Reserve before starting.** For a batch or job, the use case estimates
   the cost (for example 50 tickets × estimated tokens per triage) and
   reserves it up front. If the reservation fails, nothing starts. This is
   better than discovering halfway that the budget has run out.
2. **Settle afterwards.** The model adapter reports actual usage with each
   proposal (tokens, model ID, price version). The use case settles the
   reservation with the real figure.
3. **Fail closed.** If the ledger is unavailable, consequential and expensive
   use cases stop. They do not run unmetered.

The core decides whether work may start. The model adapter is the only place
that knows what a call actually cost.

### Approval that does not depend on someone watching

At machine speed nobody is watching in real time. Make approval
**asynchronous and stateful** in the core:

- A use case that raises `NeedsApproval` stores a pending proposal and returns
  "pending approval" with an ID.
- A reviewer approves or rejects it through a human channel: the UI, or REST.
  The agent is not that channel.
- The agent checks the outcome later, or is notified. It never needs to wait
  in a blocking call.

Chapter 13 covers the rest of the approval design: who may decide, what the
reviewer sees, and what happens when nobody decides in time.

## Long-running work: tasks and jobs

Batch use cases and approvals take longer than one request. Run them as
**jobs** in the core behind a `JobQueue` port, and expose the job through each
protocol's asynchronous pattern:

| | REST | MCP |
| --- | --- | --- |
| Start | `202 Accepted` with `Location: /jobs/{id}` and `Retry-After` | `tools/call` returns a task (Tasks extension) |
| Progress | `GET /jobs/{id}` | `tasks/get`; status `working` / `input_required` |
| Pace polling | `Retry-After` on each status response | `pollIntervalMs` in the task result |
| Cancel | `DELETE /jobs/{id}` or `POST /jobs/{id}/cancel` | `tasks/cancel` (cooperative) |
| Result | Status resource links to the result | Terminal status `completed` with result, or `failed` with an error |

The [MCP Tasks extension](https://modelcontextprotocol.io/extensions/tasks/overview)
(`io.modelcontextprotocol/tasks`) lets the server decide *per request*
whether a tool call becomes a task, but only for clients that have declared
support. Its `pollIntervalMs` value is a back-pressure tool in its own right:
when the system is busy, ask clients to poll less often. Cancellation is
cooperative, so a canceled task can still finish. The core must handle a
cancel that arrives after the work is committed.

Both protocols map onto the same `Job` in the core. The job holds the
budget reservation, the blast-radius reservations, and any pending approvals.
A cancel from either side releases whatever the job has not yet used.

## Driven adapters: protect your dependencies

Agent bursts reach your dependencies, such as the model provider, search
index, and partner APIs. Each driven adapter protects its own dependency:

- **Token bucket below the provider's limit**, shared across instances. A
  margin of around 20% is a common rule of thumb. This way the application
  slows itself down before the provider starts returning `429`s.
- **Bulkheads.** Use a separate concurrency limit and queue per dependency,
  so that a throttled model provider does not tie up the workers needed for
  database reads.
- **Timeouts and retry budgets with jitter.** Cap total retries per request
  and per minute, so retries cannot turn a slowdown into a storm.
- **Dependency circuit breakers.** After repeated failures, stop calling
  for a period and raise `ModelUnavailable` immediately. The core then
  applies its fallback, such as a rule-based adapter or human handoff
  (Chapter 04).
- **Usage reporting.** Return token counts and cost data to the core for
  budget settlement.

## Circuit breakers on behavior, and kill switches

Limits catch what you predicted. Breakers and kill switches catch what you
did not. Use three layers with different jobs:

1. **Limits** (above) keep each action and each window within bounds.
2. **Automatic behavior breakers** trip on aggregate anomalies, such as a
   sudden rise in writes per actor, error rate, spend rate, policy rejections,
   or repeated identical calls. When one trips, it suspends the affected
   scope, keeps the state of in-flight jobs, and alerts an owner.
   **Resuming requires a person.** A breaker that resets itself after five
   minutes lets a runaway loop resume.
3. **Kill switches** let an operator stop a scope immediately, without a
   deploy.

The hexagon offers natural granularity for both breakers and switches:

| Scope | Mechanism |
| --- | --- |
| One actor or one client | Flag consulted by the driving adapter's admission control |
| One use case, on all channels | Flag consulted at the start of the use case |
| The whole agent channel | Disable the MCP adapter, leaving the UI and REST running |
| The model | Composition root switches the model port to the rule-based adapter |
| A dependency | Driven adapter's breaker forced open |

Model the switches behind an `OperationalControls` port, so that the core can
ask "is `confirm_refund` enabled for this client?" without knowing which flag
service answers. Set a starting threshold for each breaker from normal
behavior. For example, practitioners suggest starting at several times the
median cost of successful runs, then tuning from there. Test every switch
regularly in game days, and measure time-to-disable.

## Observe agent traffic as agent traffic

Tag every metric, log line, and audit event with client, actor, channel,
operation, and job or task ID. Then watch the signals that reveal
machine-speed problems:

- calls per actor per minute, and **fan-out** (calls per user request or per
  job),
- retry rate and the share of `429` / `isError` rate-limit outcomes,
- spend per client and per actor against budget,
- policy outcomes: `NeedsApproval`, rejected batches, breaker trips,
- repeated identical calls, which often indicate a loop.

MCP does not give you a reliable "agent run" identifier. Treat any
client-supplied trace context as useful but untrusted correlation, and rely
on verified identities and time windows for enforcement.

## Test with agent-shaped load

Ordinary load tests model many users at human speed. Add tests that model a
few actors at machine speed:

- **Bursts and fan-out.** One actor sends 200 parallel calls. Assert that
  concurrency limits hold, interactive latency stays within its target, and
  no more than the permitted number of model calls start.
- **Retry storms.** The model provider returns `429` and timeouts. Assert
  that retry budgets cap total calls and that breakers open.
- **Limit races.** Many concurrent consequential actions just under the
  aggregate limit. Assert that the total never exceeds it, which proves the
  reservations are atomic.
- **Idempotency under concurrency.** The same key is sent concurrently from
  REST and MCP. Assert that exactly one effect occurs.
- **Breaker and switch drills.** Trip each breaker and switch. Assert that the
  right scope stops, state is preserved, and resuming requires a person.

The hexagon makes most of these cheap: run the core with in-memory ledgers
and a fake model adapter that can be told to slow down, fail, or throttle.

## Checklist

- [ ] Limits are keyed by verified client, actor, and operation, metered in
  cost units, and stored atomically across instances.
- [ ] Interactive traffic has reserved capacity that agent traffic cannot
  consume.
- [ ] Back-off is signalled clearly: `429` / `Retry-After` on REST, and
  actionable tool errors on MCP.
- [ ] Agents have batch, preview, and counting operations, so they need not
  loop over single-item calls.
- [ ] Consequential use cases require idempotency keys, reserved atomically.
- [ ] Per-action, aggregate, and velocity limits live in core policy;
  exceeding them leads to approval, not silent failure.
- [ ] Budgets are reserved before work starts, settled with actual usage, and
  fail closed.
- [ ] Long-running work runs as core jobs, exposed as REST `202` + status
  resource and as MCP tasks.
- [ ] Driven adapters have provider-aware rate limits, bulkheads, retry
  budgets, and breakers.
- [ ] Behavior breakers require a person to resume; kill switches exist per
  actor, client, use case, channel, and model, and are drilled.
- [ ] Agent-shaped load tests run before release.
