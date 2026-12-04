# 08 — Agent-scale traffic

Chapter 01 warned that an AI agent acting for a user produces
**machine-speed traffic**. An agent makes far more calls, and makes them far
faster, than the same user clicking through an interface. One request such as
"clear the backlog" can fan out into dozens or hundreds of reads and writes
within seconds, and if the agent has misunderstood the request, its mistakes
spread just as quickly. Capacity, rate limits, quotas, idempotency, and cost
controls therefore have to be sized for agents, not for people. Risky actions
need checks that work even when nobody is watching at the moment they happen.

These risks are well documented. OWASP lists *Unbounded Consumption* as
[LLM10:2025](https://genai.owasp.org/llmrisk/llm102025-unbounded-consumption/),
and its
[Top 10 for Agentic Applications](https://genai.owasp.org/top-10-for-agentic-applications-2026/)
includes *ASI02: Tool Misuse and Exploitation* and *ASI08: Cascading
Failures*. The recommended mitigations include usage ceilings, "blast-radius
guardrails such as quotas, progress caps, circuit breakers", and throttling or
pausing when behavior looks abnormal.

This chapter shows where each of those controls belongs in a hexagonal
application. The short answer is: **put each control where the information it
needs lives.** Admission control goes in the driving adapters, because they
know who is calling. Business limits go in the core, because they are business
rules. Protection of dependencies goes in the driven adapters, because each
one knows its own dependency. The switches that stop everything go in the
composition root, where the application is wired together.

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

The table summarizes the placement. The rest of the chapter explains each
row.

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
can run many parallel sessions, and a hosted assistant serves many different
users from the same few addresses. Instead, key every limit by the verified
identities from Chapter 06: the **client** (which application or agent is
calling), the **actor** (which user it acts for), and the **operation** (which
use case it calls). Aggregate limits add a **time window** to that key.

Counting requests per minute is also too crude. One operation may read a
cached status, while another triggers a model call and a database write; both
count as one request, but their cost differs by orders of magnitude. Give
each operation in the catalog a **cost weight** and meter in units instead:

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

Client profiles can then express their limits as units per window and as a
maximum number of concurrent calls:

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

Admission control rejects excess work early and cheaply, before it reaches
the core. The usual tool is a **token bucket** per client and actor pair. It
allows short bursts while capping the sustained rate, and a second bucket per
client caps the total across all of that client's users. Alongside the rate,
limit **concurrency** per client and actor. Without a concurrency limit, an
agent that fires 50 simultaneous `triage_ticket` calls starts 50 model calls
at once; with one, the excess calls queue or fail fast.

Agents and people should not compete for the same capacity. Give human-facing
requests a **reserved pool** that agent and batch traffic cannot draw from,
and prioritize interactive work in any shared queue, so that a busy agent
never makes the web UI slow. Finally, cap the **size of inputs** — payloads,
list lengths, page sizes — so that one call cannot carry the work of a
thousand.

All of these counters must be shared across instances, in a central store,
and updated atomically. Otherwise parallel requests at machine speed slip
through in the gap between reading a counter and writing it back.

### Telling clients to slow down

Agents respond well to clear, machine-readable back-off signals. The core
raises errors such as `RateLimited` and `BudgetExhausted`; each driving
adapter translates them into its protocol, extending the error table from
Chapter 05:

| Outcome | REST | MCP |
| --- | --- | --- |
| Rate or concurrency limit | `429 Too Many Requests` with `Retry-After` | Tool result with `isError: true`: "Rate limit reached for `triage_ticket`. Retry after 30 seconds, or use `triage_tickets` for batches." |
| Budget exhausted | `429` (or `403` if the budget will not refill soon) with a problem type such as `/errors/budget-exhausted` | `isError: true`, stating that the user's or client's budget for this period is used up and that retrying will not help |
| Overloaded dependency | `503` with `Retry-After` | `isError: true`, suggesting retry later or handing off to a person |

On REST, consider also sending the `RateLimit-Policy` and `RateLimit` header
fields from the IETF HTTPAPI working group's
[RateLimit header fields draft](https://datatracker.ietf.org/doc/draft-ietf-httpapi-ratelimit-headers/).
They let well-behaved clients pace themselves *before* they hit the limit.
At the time of writing the draft is still an Internet-Draft, not an RFC, so
treat the format as subject to change.

On MCP, the error message is read by a model, so write it for one. Say whether
retrying makes sense, when to retry, and what to do instead. An agent that is
told "use the batch tool" makes one call instead of a hundred.

The MCP 2026-07-28 revision made requests self-contained (stateless). One
stated benefit is that gateways can route, meter, and rate-limit individual
requests without session affinity. Such gateway limits complement the
adapter's limits, but they do not replace the business limits in the core,
which the next sections describe.

## Shape the use cases for agents

The most effective way to reduce agent traffic is to give agents fewer,
bigger operations, so that they have no reason to loop.

A **batch use case** such as `triage_tickets(ticket_ids: list[str])`, limited
to 50 IDs, replaces 50 calls with one. It also helps the core: limits can be
checked for the whole batch at once, the work can run in one transaction or
job, and a single approval can cover it. For consequential bulk actions, add
a **preview** step: a proposal that returns *what would happen* — counts,
totals, and a sample — before anything changes. `propose_bulk_close` followed
by `confirm_bulk_close` is the batch form of the propose/confirm pattern from
Chapter 05.

Many loops exist only because the agent cannot ask the question it actually
has. A `count_untriaged_tickets` operation, or a filterable
`list_untriaged_tickets` with a server-enforced maximum page size, stops
agents from paging through everything just to count it. And where you can,
prefer commands that set a state over commands that change it relative to the
current one. "Set priority to `high`" can be repeated safely; "increase
priority" cannot.

Skills (Chapter 07) should steer agents toward these operations, and the error
messages above should point to them.

## The core: idempotency, blast radius, budgets, approval

### Idempotency is a use-case guarantee

At machine speed, retries are certain. Agent frameworks retry, hosts retry,
and networks retry. Every operation with `side_effects=True` must therefore
be safe to receive twice.

For consequential use cases, require agent clients to send an **idempotency
key**. REST clients send it as an `Idempotency-Key` header; MCP tools take it
as a parameter whose description tells the model to reuse the same key when
it retries the same action. The core scopes each key by actor and operation,
stores the outcome behind an `IdempotencyStore` port, and returns the stored
outcome when the same key arrives again. The key must be **reserved
atomically before the work starts**; otherwise two concurrent retries can both
pass the check and both proceed.

The same reasoning applies one layer down. Driven adapters must never retry
a side-effecting call automatically unless the downstream operation is itself
idempotent.

### Blast radius is a business rule

A cap on each individual action is not enough. An agent can take many
actions that each stay below the cap and together cause damage that no single
action could. The core therefore checks three kinds of limit before every
consequential action: a **per-action** limit, an **aggregate** limit over a
time window, and a **velocity** limit over a much shorter window.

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

Because these limits are business rules, they live in the domain and are set
by the people accountable for the risk, not by whoever happens to run the
gateway. They can also depend on the client recorded in the `Actor`, so an
agent client may get lower caps than the same user working in the UI.

The velocity limit is what catches runaway loops. An agent stuck in a loop
can issue the hour's 20 refunds in a few seconds. The aggregate limit alone
would stop it only after the damage was done; the one-minute velocity window
stops it after a handful of actions, at a pace no person works at.

Exceeding a limit leads to **approval, not failure**. `NeedsApproval` stores
the proposal for a person with the authority to approve it (Chapter 13), so
legitimate work waits instead of being lost. And as with idempotency, the
ledger reservation must be **atomic** — a conditional database update or an
atomic counter. A check followed by a separate write is a race condition at
machine speed.

### Budgets: count cost, not calls

Model usage makes the cost of a call highly variable, so the core needs a
budget per actor, client, and tenant for each period, spent through a
`BudgetLedger` port. Spending follows three rules.

First, **reserve before starting**. For a batch or job, the use case
estimates the cost — for example, 50 tickets times the estimated tokens per
triage — and reserves it up front. If the reservation fails, nothing starts,
which is far better than discovering halfway through that the money has run
out. Second, **settle afterwards**. The model adapter reports actual usage
with each proposal (tokens, model ID, price version), and the use case
settles the reservation with the real figure. Third, **fail closed**. If the
ledger is unavailable, consequential and expensive use cases stop; they never
run unmetered.

This division follows the hexagon. The core decides whether work may start;
the model adapter is the only place that knows what a call actually cost.

### Approval that does not depend on someone watching

At machine speed nobody watches in real time, so approval must be
**asynchronous and stateful** in the core. A use case that raises
`NeedsApproval` stores a pending proposal and returns "pending approval"
together with an ID. A reviewer then approves or rejects it through a human
channel, such as the UI or REST — never through the agent itself. The agent
checks the outcome later, or is notified; it never has to wait in a blocking
call.

Chapter 13 covers the rest of the approval design: who may decide, what the
reviewer sees, and what happens when nobody decides in time.

## Long-running work: tasks and jobs

Batch use cases and approvals take longer than one request. Run them as
**jobs** in the core behind a `JobQueue` port, and expose each job through the
protocol's own asynchronous pattern:

| | REST | MCP |
| --- | --- | --- |
| Start | `202 Accepted` with `Location: /jobs/{id}` and `Retry-After` | `tools/call` returns a task (Tasks extension) |
| Progress | `GET /jobs/{id}` | `tasks/get`; status `working` / `input_required` |
| Pace polling | `Retry-After` on each status response | `pollIntervalMs` in the task result |
| Cancel | `DELETE /jobs/{id}` or `POST /jobs/{id}/cancel` | `tasks/cancel` (cooperative) |
| Result | Status resource links to the result | Terminal status `completed` with result, or `failed` with an error |

The [MCP Tasks extension](https://modelcontextprotocol.io/extensions/tasks/overview)
(`io.modelcontextprotocol/tasks`) lets the server decide *per request*
whether a tool call becomes a task, though only for clients that have
declared support. Its `pollIntervalMs` value is a back-pressure tool in its
own right: when the system is busy, ask clients to poll less often.
Cancellation is cooperative, so a canceled task may still finish, and the core
must cope with a cancel that arrives after the work has been committed.

Both protocols map onto the same `Job` in the core. The job holds the budget
reservation, the blast-radius reservations, and any pending approvals, and a
cancel from either side releases whatever the job has not yet used.

## Driven adapters: protect your dependencies

Agent bursts do not stop at your application; they reach your dependencies,
such as the model provider, the search index, and partner APIs. Each driven
adapter is responsible for protecting its own dependency.

The first line of protection is a **token bucket set below the provider's
limit** and shared across instances. A margin of around 20% is a common rule
of thumb, so that the application slows itself down before the provider
starts returning `429`s. **Bulkheads** — a separate concurrency limit and
queue per dependency — keep a throttled model provider from tying up the
workers needed for database reads. **Timeouts and retry budgets with
jitter** cap the total number of retries per request and per minute, so that
retries cannot turn a slowdown into a storm.

When a dependency keeps failing, a **dependency circuit breaker** stops
calling it for a while and raises `ModelUnavailable` immediately. The core
then applies its fallback, such as a rule-based adapter or a handoff to a
person (Chapter 04). Finally, the model adapter **reports usage** — token
counts and cost — back to the core so that budgets can be settled.

## Circuit breakers on behavior, and kill switches

Limits catch the problems you predicted. Breakers and kill switches catch the
ones you did not. Together they form three layers, each with a different job.

**Limits**, described above, keep each action and each window within bounds.
**Automatic behavior breakers** watch for aggregate anomalies: a sudden rise
in writes per actor, in error rate, in spend rate, in policy rejections, or in
repeated identical calls. When a breaker trips, it suspends the affected
scope, preserves the state of in-flight jobs, and alerts an owner. Crucially,
**resuming requires a person**; a breaker that resets itself after five
minutes simply lets a runaway loop start again. **Kill switches**, finally,
let an operator stop a scope immediately, without a deploy.

The hexagon offers a natural set of scopes for both breakers and switches:

| Scope | Mechanism |
| --- | --- |
| One actor or one client | Flag consulted by the driving adapter's admission control |
| One use case, on all channels | Flag consulted at the start of the use case |
| The whole agent channel | Disable the MCP adapter, leaving the UI and REST running |
| The model | Composition root switches the model port to the rule-based adapter |
| A dependency | Driven adapter's breaker forced open |

Model the switches behind an `OperationalControls` port, so that the core can
ask "is `confirm_refund` enabled for this client?" without knowing which flag
service answers. Derive each breaker's starting threshold from normal
behavior; practitioners suggest, for example, starting at several times the
median cost of successful runs and tuning from there. Test every switch
regularly in game days, and measure how long it takes to disable each scope.

## Observe agent traffic as agent traffic

Tag every metric, log line, and audit event with the client, actor, channel,
operation, and job or task ID. With those tags in place, you can watch the
signals that reveal machine-speed problems. The most telling is **fan-out**:
the number of calls per user request or per job, alongside calls per actor
per minute. A rising retry rate, or a growing share of `429` and rate-limit
`isError` outcomes, shows clients pushing against their limits. Spend per
client and per actor against budget shows cost problems early. Policy
outcomes such as `NeedsApproval`, rejected batches, and breaker trips show
where the core is holding agents back. And repeated identical calls are
often the first sign of a loop.

MCP does not provide a reliable "agent run" identifier. Treat any trace
context the client supplies as useful but untrusted correlation, and base
enforcement on verified identities and time windows instead.

## Test with agent-shaped load

Ordinary load tests model many users working at human speed. Add tests that
model a few actors working at machine speed.

Start with **bursts and fan-out**: one actor sends 200 parallel calls, and the
test asserts that concurrency limits hold, interactive latency stays within
its target, and no more than the permitted number of model calls start. Then
simulate a **retry storm**, in which the model provider returns `429`s and
timeouts, and assert that retry budgets cap the total number of calls and that
breakers open.

Two tests check atomicity. In a **limit race**, many concurrent consequential
actions arrive just under the aggregate limit; the total must never exceed
it. In an **idempotency race**, the same key arrives concurrently through REST
and MCP; exactly one effect may occur. Finally, run **breaker and switch
drills**: trip each one and assert that the right scope stops, state is
preserved, and resuming requires a person.

The hexagon makes most of these tests cheap. They run against the core with
in-memory ledgers and a fake model adapter that can be told to slow down,
fail, or throttle.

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
