# 13 — User experience and oversight

Users need to understand what the AI feature can do, where its information
comes from, and what to do when the result is uncertain or wrong. Good
oversight is a designed workflow, not a disclaimer.

## Make capability and limits clear

Explain when AI is being used and whether the output is generated, retrieved,
or reviewed. Set expectations about likely errors. Avoid interfaces that
present uncertain output as authoritative fact.

Show useful provenance when available, such as links to source documents or
the time information was retrieved. Do not show citations that have not been
verified to support the answer.

## Support user agency

Let users correct, dismiss, regenerate, or escalate results where appropriate.
Preserve the ability to complete the task without AI when feasible. Make it
clear before an AI suggestion triggers an external or consequential action.

Design for accessible interaction, different levels of AI familiarity, and
users who cannot or do not want to provide certain information.

## Oversight that holds in every channel

Users increasingly reach the application through an AI assistant rather than
your own interface. Oversight that exists only in the UI disappears in that
channel. Put review requirements in the use case result (for example a
`needs_human_review` flag) and in the core's rules for consequential actions,
so that the web UI, the REST API, and the MCP server all carry them
(Chapters 04 and 05). Each adapter then decides only how to *present* the
requirement to its audience.

## Human in the loop: when, where, and how

A *human in the loop* is a person who must decide before the application
goes on: approve, correct, or reject what the AI proposed. That person is a
control, and a costly one: they add latency and staff time, and they fail
quietly when overloaded. Add a human where they reduce a real risk that an
automated check cannot, and design the step so that they can actually do the
job.

### Three levels of oversight

Not every AI result needs a person in front of it. Choose a level for each
action, not for the application as a whole:

| Level | What the person does | Use it when |
| --- | --- | --- |
| **In the loop** | Approves before the effect happens | The effect is hard to undo, has a high impact on someone, or policy requires it |
| **On the loop** | Monitors, reviews a sample afterwards, can stop or undo | Effects are reversible, volume is high, and a short-lived error is tolerable |
| **Out of the loop** | Sees aggregate signals and audit records | Impact is low, quality is well evaluated, and undoing is cheap |

One use case can use several levels. In the triage example, a confident
triage of a normal-priority ticket is saved at once and sampled later (on the
loop). A low-confidence or high-priority one waits for a person (in the
loop).

### When to put a person in the loop

The clearest case for a review gate is an effect that is **irreversible or
costly to undo**: money moves, a message reaches a customer, data is deleted,
or access is granted. A second case is a decision that **significantly
affects a person**, such as eligibility, employment, credit, health, legal
standing, or access to services. Such decisions can also carry legal
requirements, for example the GDPR's rules on decisions based solely on
automated processing (Article 22) and the EU AI Act's human oversight
requirements for high-risk systems (Article 14). Confirm what applies with
qualified reviewers (Chapter 12).

A person also belongs in the loop when the **result is uncertain**. That is
the case when confidence is low, when validation had to repair the output,
when retrieval found no supporting source, or when the input falls outside
what the evaluation covered, such as a new language, product, or category.
Be careful with confidence, though: model confidence scores are often poorly
calibrated. Before you use one as a threshold, check it against your
evaluation set (Chapter 11) by asking how many of the results above the
threshold were actually correct.

Two further triggers come from the rest of the application. When a
per-action, aggregate, or velocity **limit is exceeded**, the request routes
to approval rather than failing (Chapter 08). And when **an agent initiated a
consequential action**, the core can require human confirmation that it
would not require from a person working in the UI (Chapter 06).

Just as important is knowing when *not* to add a person. If a deterministic
check would catch the same error, use the check. If the reviewer cannot judge
better than the model — for lack of context, expertise, or time — the review
adds nothing. And if the volume would turn review into rubber-stamping, the
gate adds latency and false assurance while approving everything.

If most results need review, the AI is not yet saving work. Revisit the
use case and its stop condition (Chapter 02).

Start strict and relax with evidence. Begin with review on more cases than
you think necessary, and measure how often reviewers agree with the model
for each kind of case. Lower the gate where agreement is high and stable.
Record that as a decision with an accountable owner, not as a configuration
tweak.

### Where the gate belongs

Put the gate **in the core, directly before the side effect**. The result of
a model call can be shown to a person without review, as long as it is
marked as AI output. Acting on it needs the gate. In practice the gate sits
between *propose* and *confirm* (Chapter 05):

```mermaid
flowchart LR
    REQ[Request from<br/>UI, REST, or MCP] --> UC[Use case]
    UC --> M[Model adapter:<br/>proposal]
    M --> V[Validation<br/>in the domain]
    V --> RP{Review<br/>policy}
    RP -- none / after --> C[Commit effect]
    RP -- before --> Q[(Review queue:<br/>pending item)]
    Q --> R[Reviewer in a<br/>human channel]
    R -- approve / edit --> C
    R -- reject / expire --> X[No effect,<br/>requester told]
    C --> A[(Audit log)]
    X --> A
```

Each part of this flow has a fixed home in the hexagon. The **rule** that
decides whether review is needed is domain logic: a `ReviewPolicy`,
configured by the people accountable for the risk. The **waiting state**
belongs to the application: a `ReviewQueue` port stores pending items, so
that approval does not depend on anyone watching in real time (Chapter 08).
The **presentation** is the adapters' job — an inbox in the web UI, a status
resource in REST, or a flag and a status in an MCP tool result.

The gate does **not** belong only in the prompt ("ask the user before…"), in
a skill, in MCP tool annotations, or in a confirmation dialog in your own UI.
These are useful, but another channel bypasses each of them.

The decision itself must arrive through a **human channel**: the UI, or REST
with an authenticated person as the actor. An agent can propose, but it
cannot approve its own proposal.

Keep two kinds of human decision apart. A **confirmation** comes from the
person who made the request: "yes, do this". The propose/confirm flow in
Chapter 05 checks that the confirming user is the requesting user. A host's
confirmation prompt or an MCP elicitation also reaches this person, so it can
add a low-stakes "are you sure?" on top of the core's check. An
**approval**, by contrast, comes from a *different* person with the
authority to decide, such as a reviewer or a supervisor. Limits that route to
`NeedsApproval` (Chapter 08) and the review gate in this chapter are
approvals, and the requester must never approve their own request.

### How to build the gate

The review policy returns a level and the reasons for it. The reasons are
shown to the reviewer and recorded in the audit log:

```python
# domain/review_policy.py
from dataclasses import dataclass
from enum import Enum
from typing import Callable

from triage.domain.ticket import Triage


class Review(Enum):
    NONE = "none"        # out of the loop: audit only
    AFTER = "after"      # on the loop: act now, a person checks later
    BEFORE = "before"    # in the loop: hold the effect until a person decides


@dataclass(frozen=True)
class ReviewDecision:
    level: Review
    reasons: tuple[str, ...]


class ReviewPolicy:
    def __init__(self, min_confidence: float, sample_rate: float,
                 draw: Callable[[], float]) -> None:
        self._min_confidence, self._sample_rate = min_confidence, sample_rate
        self._draw = draw                  # injected, so tests are deterministic

    def decide(self, triage: Triage, confidence: float) -> ReviewDecision:
        reasons = []
        if confidence < self._min_confidence:
            reasons.append(f"confidence {confidence:.2f} below threshold")
        if triage.priority in ("high", "urgent"):
            reasons.append(f"{triage.priority} priority")
        if reasons:
            return ReviewDecision(Review.BEFORE, tuple(reasons))
        if self._draw() < self._sample_rate:
            return ReviewDecision(Review.AFTER, ("random quality sample",))
        return ReviewDecision(Review.NONE, ())
```

The `TriageTicket` use case from Chapter 04 saved a flagged triage and relied
on clients to honor the flag. With the gate, it consults the review policy
after validation and before saving, and holds the result when a person must
decide first:

```python
# application/triage_ticket.py (excerpt)
        proposal = self._model.propose(ticket)              # untrusted
        triage = self._policy.accept(proposal)              # validated
        review = self._review_policy.decide(triage, proposal.confidence)

        if review.level is Review.BEFORE:
            item = self._reviews.open(ticket.id, triage, review.reasons,
                                      requested_by=actor, blocking=True)
            self._audit.record(actor, "ticket.review_requested", str(ticket.id),
                               {"review_id": item.id, "reasons": review.reasons})
            return TriageResult(str(ticket.id), triage.category, triage.priority,
                                triage.summary, needs_human_review=True,
                                review_id=item.id)

        self._tickets.save_triage(ticket.id, triage)
        if review.level is Review.AFTER:
            self._reviews.open(ticket.id, triage, review.reasons,
                               requested_by=actor, blocking=False)
        ...
```

The pending items live behind a port:

```python
# application/ports.py
class ReviewQueue(Protocol):
    def open(self, subject: TicketId, triage: Triage, reasons: tuple[str, ...],
             requested_by: Actor, blocking: bool) -> ReviewItem:
        """Store a review item with a due time set by policy."""
    def get(self, review_id: str) -> ReviewItem | None: ...
    def close(self, review_id: str, decided_by: Actor, decision: Decision,
              note: str, final: Triage | None = None) -> ReviewOutcome: ...
```

A separate use case records the decision. It applies the same validation to
an edited result as to a model proposal, and it enforces who may decide:

```python
# application/decide_review.py
class DecideReview:
    def __call__(self, actor: Actor, cmd: DecideReviewCommand) -> ReviewOutcome:
        item = self._reviews.get(cmd.review_id)
        if item is None or item.closed:
            raise ReviewNotFound(cmd.review_id)
        if actor.client_id not in self._review_clients:  # human-facing clients only
            raise NotAuthorized("review", cmd.review_id)
        if not self._permissions.has_right(actor, "ticket.review", item.ref):
            raise NotAuthorized("review", cmd.review_id)
        if actor.user_id == item.requested_by.user_id:   # no self-approval
            raise NotAuthorized("review", cmd.review_id)

        if cmd.decision is Decision.REJECT:
            outcome = self._reviews.close(item.id, actor, Decision.REJECT, cmd.note)
        else:
            triage = (self._policy.accept(cmd.edited) if cmd.edited
                      else item.triage)
            self._tickets.save_triage(item.subject, triage)
            outcome = self._reviews.close(item.id, actor, cmd.decision, cmd.note,
                                          final=triage)

        self._audit.record(actor, "ticket.review_decided", str(item.subject),
                           {"decision": cmd.decision.value,
                            "edited": cmd.edited is not None,
                            "reasons": item.reasons})
        return outcome
```

Because both use cases live in the core, the core tests from Chapter 09
cover the important rules without any adapter: low confidence routes to
review, nobody approves their own request, an agent client cannot decide,
and an edited result that breaks validation is refused.

### Decide what happens when nobody answers

Every blocking review item needs a **due time** and a **default outcome**,
agreed in advance and never "approve". For triage, an unreviewed ticket stays
in the general queue marked "not triaged". For a refund, the proposal
expires, nothing is paid, and the requester is told. When the due time is
near, escalate to a named backup reviewer. Count expiries: they show that the
review capacity does not match the volume.

### Show the pending review in every channel

The core result is the same everywhere. Each adapter presents it in its own
way:

| Channel | How a pending review appears |
| --- | --- |
| Web UI | A clear "awaiting review" state for the requester, and a reviewer inbox with reasons and due times |
| REST | `needs_human_review: true` and a `review_id`; `GET /reviews/{id}` returns the status and, once decided, the outcome |
| MCP | The same fields in the structured tool result, with a description that tells the agent not to act on the result; for a task (Chapter 08) the task stays open until the review is decided |

Tell agents in the tool description and the skill (Chapter 07) how to treat a
pending review: report it to the user, do not retry the call to get a
different answer, and check the status later.

### Make the reviewer's job possible

A gate is only as good as the decision made at it, and reviewers can only
decide well with the right context. Show them the input, the sources the
model used, the proposed result, and the reasons for review, and show a diff
when the result changes existing data. Give them real choices, too: approve,
edit, reject, and escalate are all needed. A gate that only offers "approve"
will be used that way.

Reviewers are human, and two human tendencies need active countermeasures.
The first is **automation bias**: people tend to accept a suggestion that is
already in front of them. For a sample of items, ask reviewers for their own
answer before showing the model's, and compare the two. The second is
**fatigue**. Set a volume per reviewer that leaves room for real judgment;
when the time spent per item drops close to zero, the review has become a
rubber stamp.

Finally, define authority. Write down who may decide which kinds of item,
what response time is expected, and who is the backup.

### Learn from the decisions

Record every decision with its reasons, edits, reviewer, model and prompt
version, and time to decide. Watch the review rate, the override rate for
each review reason, agreement with the model, and expiries. With consent and
within the data rules (Chapter 03), feed corrected cases into the evaluation
set (Chapter 11). Treat review data as a signal for improvement, not as a
substitute for formal evaluation: reviewers see only the cases that the
policy routed to them.

## Observe real-world impact

Measure task success and user-reported problems after launch. Look for
patterns across user groups and contexts, and investigate unexpected
disparities. Provide a clear channel to report errors or harm and ensure
reports reach an accountable owner.
