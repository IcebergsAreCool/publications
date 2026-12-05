# 08 — Agent-scale traffic

!!! abstract "In short"
    - Agents call faster and more often than people, and their mistakes
      spread just as fast. Size every limit for agents.
    - Put each control where the information it needs lives: rate limits in
      the adapters, business limits and budgets in the core, protection of
      outside services in the driven adapters.
    - Limit not just each action, but also the total per hour and the pace
      per minute. Exceeding a limit sends the work to a person for approval.
    - Give agents batch operations so they do not loop, and keep switches
      that can stop any part of the system without a deploy.

Chapter 01 warned that AI agents produce **machine-speed traffic**. One
request such as "clear the backlog" can turn into hundreds of reads and
writes within seconds. If the agent misunderstood the request, its mistakes
spread just as fast. So capacity, rate limits, quotas, and cost controls must
be sized for agents, not for people. And risky actions need checks that work
even when nobody is watching.

This chapter shows where each of these controls belongs in a hexagonal
application. The short answer: **put each control where the information it
needs lives.**

- *Admission control*, which turns away excess requests, goes in the driving
  adapters, because they know who is calling.
- *Business limits* go in the core, because they are business rules.
- *Protection of outside services* goes in the driven adapters, because each
  adapter knows its own service.
- *Switches that stop everything* go in the composition root, where the
  application is wired together.

!!! note "Background"
    These risks are well documented. OWASP lists *Unbounded Consumption* as
    [LLM10:2025](https://genai.owasp.org/llmrisk/llm102025-unbounded-consumption/),
    and its
    [Top 10 for Agentic Applications](https://genai.owasp.org/top-10-for-agentic-applications-2026/)
    includes *ASI02: Tool Misuse and Exploitation* and *ASI08: Cascading
    Failures*. The recommended defenses include usage ceilings,
    "blast-radius guardrails such as quotas, progress caps, circuit
    breakers", and slowing down or pausing when behavior looks abnormal.

## Where each control lives

```mermaid
flowchart LR
    subgraph DA[Driving adapters]
        RL[Admission control:<br/>rate, concurrency,<br/>size limits per client]
    end
    subgraph Core
        IDEM[Idempotency,<br/>repeat guard]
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

The table summarizes where each control goes. The rest of the chapter
explains each row.

| Control | Location | Why there |
| --- | --- | --- |
| Rate and concurrency limits per client, actor, and operation | Driving adapter (or gateway in front of it) | Cheapest place to reject; knows the client profile (Chapter 06) |
| Signaling back-off (`429`, `Retry-After`, tool errors) | Driving adapter | Protocol-specific translation |
| Idempotency | Core, with a store behind a port | A use-case guarantee that holds for every channel |
| Repeat guard: the same request from the same user only once per window | Core policy, with a store behind a port | Whether a repeat is a mistake is a business rule |
| Per-action and aggregate limits ("blast radius") | Core policy | These are business rules: how much may change, how fast, by whom |
| Cost budgets | Core, with a ledger behind a port | Spend is a business decision. The model adapter reports usage |
| Human approval above thresholds | Core (held proposal, approved by another person, Chapter 13) | Must hold whatever the client or channel |
| Provider limits, bulkheads, retries, dependency breakers | Driven adapters | Each knows its dependency's limits and failure modes |
| Kill switches | Composition root and feature flags, consulted by adapters and core | Operational, must work without a deploy |

## Key everything by identity, not by connection

Limits per IP address or per connection do not work for agents. One agent can
run many sessions in parallel, and a hosted assistant serves many different
users from the same few addresses. Instead, count against the verified
identities from Chapter 06:

- the **client**: which application or agent is calling,
- the **actor**: which user it acts for, and
- the **operation**: which use case it calls.

Limits on totals add a **time window**, such as "per hour".

Counting requests per minute is also too crude. One operation may read a
cached status, while another starts a model call and writes to the database.
Both count as one request, but one may cost a thousand times more than the
other. So give each operation in the catalog a **cost weight**, and count in
units instead of requests:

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

Admission control turns away excess work early and cheaply, before it
reaches the core. Four measures work together.

**Limit the rate.** The usual tool is a *token bucket* for each pair of
client and user. Picture a bucket that refills with tokens at a steady rate;
each call takes tokens out, and when the bucket is empty, calls are refused.
Short bursts are fine, but the sustained rate is capped. A second bucket per
client caps the total across all of that client's users.

**Limit concurrency.** Also cap how many calls each client and user may have
running at the same time. Without this, an agent that fires 50
`triage_ticket` calls at once starts 50 model calls at once. With it, the
extra calls wait in a queue or fail fast.

**Reserve capacity for people.** Agents and people should not compete for the
same capacity. Give requests from people a reserved pool that agent and batch
traffic cannot use, and put interactive work first in any shared queue. A
busy agent should never make the web UI slow.

**Limit input size.** Cap payload sizes, list lengths, and page sizes, so that
one call cannot carry the work of a thousand.

All these counters must be shared by every instance of the application, kept
in a central store, and updated *atomically*, in one indivisible step.
Otherwise parallel requests at machine speed slip through in the gap between
reading a counter and writing it back.

!!! tip "Let an API gateway take the first hit"
    You do not have to build all of this protection into the application
    yourself. An API gateway in front of the REST API and the MCP endpoint,
    often together with a web application firewall or your cloud provider's
    protection against denial-of-service attacks, can take over the generic
    part for both channels:

    - absorb floods of traffic before they reach your servers,
    - terminate TLS, check `Origin` and `Host`, and reject requests that are
      too large, malformed, or lack a valid token,
    - block known bad addresses and bots, and
    - apply coarse rate limits and quotas per client.

    Cheap attacks then stay cheap: the application never spends a worker on
    a request the gateway could have turned away.

    For REST, this is the familiar setup. Each operation has its own method
    and path, so the gateway can set limits per route, and many gateways
    already identify the calling client (Chapter 06).

    MCP needs more care. All tool calls arrive at the same URL, so a plain
    HTTP gateway sees only `POST /mcp`. To limit individual tools, it must
    look inside the request body for the tool name, or be a gateway built
    for MCP. On the plus side, the MCP revision of 2026-07-28 made each
    request self-contained, so that it no longer depends on an earlier
    session. A gateway can therefore route, count, and rate-limit
    individual requests without sending them all to the same server.

    Gateway limits add to the adapters' limits; they do not replace them.
    The gateway usually does not know the cost weight of each operation,
    and it cannot know the business limits and budgets in the core, which
    the rest of this chapter describes. Chapter 12 places the gateway as the
    first layer of its defense in depth.

### Telling clients to slow down

Agents respond well to clear signals that tell them to back off. The core
raises errors such as `RateLimited` and `BudgetExhausted`, and each driving
adapter translates them into its protocol. This extends the error table from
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

## Shape the use cases for agents

The most effective way to reduce agent traffic is to give agents fewer,
bigger operations, so that they have no reason to loop.

A **batch use case** such as `triage_tickets(ticket_ids: list[str])`, limited
to 50 IDs, replaces 50 calls with one. It helps the core too. Limits can be
checked for the whole batch at once, the work can run as one transaction or
job, and one approval can cover all of it.

For consequential bulk actions, add a **preview** step: a proposal that shows
*what would happen*, such as counts, totals, and a sample, before anything
changes. `propose_bulk_close` followed by `confirm_bulk_close` is the batch
form of the propose-and-confirm pattern from Chapter 05.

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
key** (Chapter 05). REST clients send it as an `Idempotency-Key` header. MCP
tools take it as a parameter, whose description tells the model to reuse the
same key when it retries the same action. The core stores each key, per actor
and operation, together with the outcome, behind an `IdempotencyStore` port.
When the same key arrives again, it returns the stored outcome.

The key must be **reserved atomically before the work starts**. Otherwise two
retries that arrive at the same moment can both pass the check, and both go
ahead.

The same reasoning applies one layer down. Driven adapters must never retry
a side-effecting call automatically unless the downstream operation is itself
idempotent.

### Blast radius is a business rule

*Blast radius* means how much damage one actor can do. A cap on each single
action is not enough to limit it. An agent can take many actions that each
stay under the cap, and together cause damage that no single action could. So
the core checks three kinds of limit before every consequential action:

| Limit | Example | Catches |
| --- | --- | --- |
| **Per action** | No refund above 200 | One large mistake |
| **Aggregate**, over a time window | At most 20 refunds, or 1,000 in total, per hour | Many small mistakes that add up |
| **Velocity**, over a short window | At most 3 refunds per minute | A runaway loop, early |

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

Because these limits are business rules, they live in the domain. They are
set by the people accountable for the risk, not by whoever happens to run the
gateway. They can also depend on the client recorded in the `Actor`, so an
agent may get lower limits than the same user working in the UI.

The velocity limit is the one that catches runaway loops. An agent stuck in a
loop can issue the hour's 20 refunds in a few seconds. The aggregate limit
alone would stop it only after the damage was done. The one-minute velocity
limit stops it after a handful of actions, at a pace no person works at.

Exceeding a limit leads to **approval, not failure**. `NeedsApproval` stores
the proposal for a person with the authority to approve it (Chapter 13), so
legitimate work waits instead of being lost.

As with idempotency, the reservation in the ledger must be **atomic**, for
example a conditional database update or an atomic counter. A check followed
by a separate write lets parallel requests slip through.

### Refuse identical repeats within a time window

The limits above count actions, whatever they contain. A simpler rule looks
at the content instead: **the same request from the same user is accepted
only once within a short period.**

Take a system that creates tickets. It can refuse a second ticket from the
same user with exactly the same text within five minutes. The first request
opens the ticket, and any identical request in the next five minutes is
refused. After five minutes the clock resets and the same text is accepted
again, because by then a repeat is more likely to be intended.

This catches a failure that is typical for agents. A model that missed the
result of its first call, or lost track of what it has already done, sends
the same request again, and then again. Idempotency keys do not help here,
because the agent picks a new key for each attempt: from its point of view,
every call is a new action. The velocity limit catches such a loop only after
several actions. A repeat guard stops it at the first repeat.

The rule extends to every operation. For operations with side effects, it
prevents duplicates. For expensive reads, such as a search or a summary that
calls a model, it stops an agent from asking the same question over and over;
there, returning the earlier result is often friendlier than a refusal. The
core builds a *fingerprint* from the user, the operation, and the input, and
claims it for the operation's time window behind a `RepeatGuard` port:

```python
# domain/repeat_guard.py
def fingerprint(actor: Actor, operation: str, payload: dict) -> str:
    """Same user, same operation, same input: same fingerprint."""
    fields = {k: v for k, v in payload.items() if k != "idempotency_key"}
    canonical = json.dumps(fields, sort_keys=True, separators=(",", ":"))
    return sha256(f"{actor.tenant}|{actor.user_id}|{operation}|{canonical}"
                  .encode()).hexdigest()
```

```python
# application/ports.py
class RepeatGuard(Protocol):
    def try_claim(self, fingerprint: str, window: timedelta) -> bool:
        """Atomically record the fingerprint until the window ends if, and
        only if, it is not recorded already. Return False for a repeat."""

    def release(self, fingerprint: str) -> None:
        """Forget the fingerprint, for example because the use case failed."""
```

Like the ledger, the claim must be atomic, for example an insert under a
unique key, or a key-value store's "set if absent, with expiry" command. Two
identical requests that arrive at the same moment must not both get through.

A few details decide whether the guard helps or gets in the way:

- **Check the idempotency key first.** A genuine retry with the same key
  should get the stored outcome, not a refusal. And leave the key out of the
  fingerprint, as above, or every request looks new.
- **Release the claim when the use case fails.** Otherwise a legitimate
  second attempt is refused for the rest of the window.
- **Set the window per operation.** Five minutes suits ticket creation; a
  refund of the same amount on the same order may deserve a day. Operations
  that set a state, such as "set priority to `high`", need no guard, because
  repeating them changes nothing. Like the blast-radius limits, these windows
  are business rules, set by the people who own the operation.
- **Decide what counts as "the same".** Exact text is the safe default.
  Normalizing, for example trimming whitespace, catches more repeats, but go
  no further than the business agrees that two requests mean the same thing.

Unlike the other limits, a repeat is **refused, not held for approval**,
because the first request has already done the work. Tell the agent so, and
point it to the result: "An identical ticket was opened 2 minutes ago as
T-1042. Do not open it again; add a comment to T-1042 if something is
missing." On REST, return `409 Conflict` with a problem type such as
`/errors/duplicate-request` and a link to the existing resource. Count these
refusals, too. Many of them from one actor are a strong sign of a loop, and a
good input for the behavior breakers later in this chapter.

### Budgets: count cost, not calls

Model calls make the cost of a request vary widely. So the core keeps a
budget for each actor, client, and tenant for each period, spent through a
`BudgetLedger` port. Spending follows three rules:

1. **Reserve before starting.** For a batch or job, the use case estimates the
   cost, for example 50 tickets times the expected tokens per triage, and
   reserves it up front. If the reservation fails, nothing starts. That is
   far better than finding out halfway through that the money has run out.
2. **Settle afterwards.** The model adapter reports the actual usage with
   each proposal (tokens, model ID, price version), and the use case settles
   the reservation with the real figure.
3. **Fail closed.** If the ledger is unavailable, consequential and expensive
   use cases stop. They never run without being counted.

This division follows the hexagon. The core decides whether work may start;
the model adapter is the only place that knows what a call actually cost.

### Approval that does not depend on someone watching

At machine speed nobody watches in real time. So approval must not depend on
someone answering at once. A use case that raises `NeedsApproval` stores a
pending proposal and returns "pending approval" together with an ID. A
reviewer later approves or rejects it through a channel for people, such as
the UI or REST, and never through the agent itself. The agent checks the
outcome later, or is notified. It never has to sit waiting for an answer.

Chapter 13 covers the rest of the approval design: who may decide, what the
reviewer sees, and what happens when nobody decides in time.

## Long-running work: tasks and jobs

Batch use cases and approvals take longer than one request. Run them as
**jobs** in the core behind a `JobQueue` port, and expose each job through the
protocol's own asynchronous pattern. Chapter 05 compares the two patterns in
detail; in short:

| | REST | MCP |
| --- | --- | --- |
| Start | `202 Accepted` with `Location: /jobs/{id}` and `Retry-After` | `tools/call` returns a task (Tasks extension) |
| Progress | `GET /jobs/{id}` | `tasks/get`; status `working` / `input_required` |
| Pace polling | `Retry-After` on each status response | `pollIntervalMs` in the task result |
| Cancel | `DELETE /jobs/{id}` or `POST /jobs/{id}/cancel` | `tasks/cancel` (cooperative) |
| Result | Status resource links to the result | Terminal status `completed` with result, or `failed` with an error |

The [MCP Tasks extension](https://modelcontextprotocol.io/extensions/tasks/overview)
(`io.modelcontextprotocol/tasks`) lets the server decide *for each request*
whether a tool call becomes a task, but only for clients that have said they
support tasks. Its `pollIntervalMs` value is a useful brake: when the system
is busy, ask clients to check back less often. Cancellation depends on the
server's cooperation, so a canceled task may still finish. The core must cope
with a cancel that arrives after the work is already done.

Both protocols map onto the same `Job` in the core. The job holds the budget
reservation, the blast-radius reservations, and any pending approvals. A
cancel from either side releases whatever the job has not yet used.

## Driven adapters: protect your dependencies

Bursts of agent traffic do not stop at your application. They reach the
services it depends on, such as the model provider, the search index, and
partner APIs. Each driven adapter protects its own service:

- **Stay below the provider's limit.** Use a token bucket, shared by all
  instances, set somewhat below the provider's own rate limit; about 20% below
  is a common rule of thumb. The application then slows itself down before the
  provider starts refusing requests with `429`.
- **Keep failures in their compartment.** Give each dependency its own
  concurrency limit and queue, a pattern called a *bulkhead*. A slow model
  provider then cannot tie up the workers needed for database reads.
- **Limit retries.** Use timeouts, and cap the total number of retries per
  request and per minute, with random delays between them (*jitter*).
  Otherwise retries turn a slowdown into a storm.
- **Stop calling a failing service.** When a dependency keeps failing, a
  *circuit breaker* stops calling it for a while and raises `ModelUnavailable`
  at once. The core then uses its fallback, such as a rule-based adapter or a
  handoff to a person (Chapter 04).
- **Report usage.** The model adapter reports token counts and cost back to
  the core, so that budgets can be settled.

## Circuit breakers on behavior, and kill switches

Limits catch the problems you predicted. Breakers and kill switches catch the
ones you did not. Together they form three layers, each with its own job.

**Limits**, described above, keep each action and each time window within
bounds.

**Behavior breakers** watch for unusual patterns across many calls: a sudden
rise in writes per actor, in errors, in spending, in policy rejections, or in
identical calls repeated over and over. When a breaker trips, it suspends the
affected part of the system, keeps the state of jobs in progress, and alerts
an owner. Crucially, **only a person can resume**. A breaker that resets
itself after five minutes simply lets a runaway loop start again.

**Kill switches** let an operator stop part of the system immediately,
without deploying code.

The hexagon offers a natural set of scopes for both breakers and switches,
from narrow to broad:

| Scope | Mechanism |
| --- | --- |
| One actor or one client | Flag consulted by the driving adapter's admission control |
| One use case, on all channels | Flag consulted at the start of the use case |
| The whole agent channel | Disable the MCP adapter, leaving the UI and REST running |
| The model | Composition root switches the model port to the rule-based adapter |
| A dependency | Driven adapter's breaker forced open |

Put the switches behind an `OperationalControls` port, so that the core can
ask "is `confirm_refund` enabled for this client?" without knowing which
feature-flag service answers. Base each breaker's starting threshold on
normal behavior. Practitioners suggest, for example, starting at several
times the typical cost of a successful run and adjusting from there. Test
every switch regularly in practice drills, and measure how long it takes to
switch off each scope.

## Observe agent traffic as agent traffic

Tag every metric, log line, and audit event with the client, the actor, the
channel, the operation, and the job or task ID. With those tags, you can watch
the signals that reveal problems at machine speed:

| Signal | What it tells you |
| --- | --- |
| **Fan-out**: calls per user request or per job, and calls per actor per minute | The most telling sign of an agent doing far more than intended |
| Retry rate, and the share of `429` and rate-limit errors | Clients pushing against their limits |
| Spending per client and per actor, against budget | Cost problems, early |
| `NeedsApproval`, rejected batches, and breaker trips | Where the core is holding agents back |
| Identical calls repeated over and over | Often the first sign of a loop |

MCP does not provide a reliable ID for "one run of an agent". Treat any trace
information the client sends as useful for linking events, but untrusted.
Base enforcement on verified identities and time windows instead.

## Test with agent-shaped load

Ordinary load tests simulate many users working at human speed. Add tests
that simulate a few actors working at machine speed:

1. **Bursts and fan-out.** One actor sends 200 calls in parallel. Check that
   concurrency limits hold, that the web UI stays fast, and that no more than
   the permitted number of model calls start.
2. **Retry storm.** The model provider returns `429`s and timeouts. Check that
   retry limits cap the total number of calls and that circuit breakers open.
3. **Limit race.** Many consequential actions arrive at the same moment, just
   under the aggregate limit. The total must never go over it.
4. **Idempotency race.** The same key arrives at the same moment through REST
   and MCP. Exactly one effect may happen.
5. **Breaker and switch drills.** Trip each breaker and switch. Check that
   the right scope stops, that state is kept, and that only a person can
   resume.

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
- [ ] Identical repeats from the same user within an operation's window are
  refused, with a pointer to the earlier result.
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
