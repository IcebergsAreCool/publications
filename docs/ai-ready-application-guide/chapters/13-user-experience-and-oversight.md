# 13 — User experience and oversight

!!! abstract "In short"
    - Tell users when AI is involved, where its information comes from, and
      what to do when it is wrong.
    - Decide for each action how much human oversight it needs: a person
      approves first, checks afterwards, or only watches overall signals.
    - Put the review gate in the core, directly before the effect, so that it
      holds in the web UI, on REST, and on MCP alike.
    - A review is only worth something if the reviewer has the context, the
      time, and real choices. Measure whether it is working.

Users need to understand what an AI feature can do, where its information
comes from, and what to do when a result is uncertain or wrong. Good
oversight is a designed workflow, not a disclaimer.

## Make capability and limits clear

Say when AI is being used, and whether a result was generated, looked up, or
checked by a person. Set expectations about the kinds of mistakes it makes.
Avoid interfaces that present uncertain output as established fact.

Show where information comes from when you can, such as links to source
documents or the time it was retrieved. Do not show citations unless you have
checked that they actually support the answer.

## Support user agency

Let users correct, dismiss, regenerate, or escalate results where it makes
sense. Keep it possible to complete the task without AI where you can. Make
it clear *before* an AI suggestion triggers an action outside the
application, or one with real consequences.

Design for accessibility, for users with different levels of experience with
AI, and for users who cannot or do not want to provide certain information.

## Oversight that holds in every channel

More and more users reach the application through an AI assistant rather than
through your own interface. Oversight that exists only in your UI disappears
in that channel. So put review requirements into the use case result (for
example a `needs_human_review` flag) and into the core's rules for
consequential actions. The web UI, the REST API, and the MCP server then all
carry them (Chapters 04 and 05). Each adapter decides only how to *present*
the requirement to its audience.

## Human in the loop: when, where, and how

A *human in the loop* is a person who must decide before the application
goes on: approve, correct, or reject what the AI proposed. That person is a
control, and an expensive one. They add waiting time and staff time, and when
they are overloaded, they fail without anyone noticing. Add a person where
they reduce a real risk that an automated check cannot, and design the step
so that they can actually do the job.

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

Put a person in the loop in five situations:

1. **The effect is irreversible or costly to undo.** Money moves, a message
   reaches a customer, data is deleted, or access is granted.
2. **The decision significantly affects a person**, for example their
   eligibility, job, credit, health, legal standing, or access to services.
3. **The result is uncertain.** Confidence is low, validation had to repair
   the output, retrieval found no supporting source, or the input is outside
   what the evaluation covered, such as a new language, product, or category.
4. **A limit was exceeded.** When a per-action, aggregate, or velocity limit
   is exceeded, the request goes to approval instead of failing (Chapter 08).
5. **An agent started a consequential action.** The core can require a
   person's confirmation that it would not require from someone working in
   the UI (Chapter 06).

Decisions of the second kind can also carry legal requirements. Examples are
the GDPR's rules on decisions based solely on automated processing
(Article 22), and the EU AI Act's requirements for human oversight of
high-risk systems (Article 14). Confirm what applies with qualified reviewers
(Chapter 12).

Be careful with confidence scores that the model reports about itself. They
are often higher or lower than they should be, and they can shift with a new
model version, so the application must not take them at face value. Before
you use a score as a threshold, check it against your evaluation set
(Chapter 11): of the results above the threshold, how many were actually
correct? Check again after every model change. Where you can, prefer signals
that the application controls itself, such as output that validation had to
repair, a missing source, or a result outside the usual range.

Just as important is knowing when *not* to add a person:

- If an automatic check would catch the same error, use the check.
- If the reviewer cannot judge better than the model, for lack of context,
  expertise, or time, the review adds nothing.
- If the volume would turn review into rubber-stamping, the gate adds delay
  and false comfort while approving everything.

If most results need review, the AI is not yet saving work. Revisit the
use case and its stop condition (Chapter 02).

Start strict, and relax only with evidence. Begin by reviewing more cases than
you think necessary, and measure how often reviewers agree with the model for
each kind of case. Lower the gate where agreement is high and stable. Record
that as a decision with an accountable owner, not as a quiet configuration
change.

### Where the gate belongs

Put the gate **in the core, directly before the effect**. A model's result
may be shown to a person without review, as long as it is marked as AI
output. *Acting* on it needs the gate. In practice the gate sits between
*propose* and *confirm* (Chapter 05):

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

Each part of this flow has a fixed home in the hexagon:

| Part | What it is | Where it lives |
| --- | --- | --- |
| The **rule** that decides whether review is needed | A `ReviewPolicy`, configured by the people accountable for the risk | Domain |
| The **waiting state** | A `ReviewQueue` port that stores pending items, so that approval does not depend on anyone watching in real time (Chapter 08) | Application core |
| The **presentation** | An inbox in the web UI, a status resource in REST, or a flag and a status in an MCP tool result | Adapters |

The gate does **not** belong only in the prompt ("ask the user before…"), in
a skill, in MCP tool annotations, or in a confirmation dialog in your own UI.
These are all useful, but another channel bypasses each of them.

The decision itself must arrive through a **channel for people**: the UI, or
REST with a logged-in person as the actor. An agent can propose, but it
cannot approve its own proposal.

Keep two kinds of human decision apart:

| | Confirmation | Approval |
| --- | --- | --- |
| Who decides | The person who made the request | A *different* person with the authority to decide, such as a reviewer or a supervisor |
| What it means | "Yes, do what I asked." | "Yes, this may happen." |
| Example | The propose-and-confirm flow in Chapter 05, which checks that the confirming user is the requesting user | Limits that lead to `NeedsApproval` (Chapter 08), and the review gate in this chapter |

An AI application's own "are you sure?" prompt, and an MCP *elicitation* (a
question the server asks the user through the AI application), both reach the
requesting person. So they can add a low-stakes confirmation on top of the
core's checks. For an approval, the requester must never approve their own
request.

### How to build the gate

The code follows the running example. The review policy returns one of the
three levels from above, together with its reasons. The reasons are shown to
the reviewer and recorded in the audit log:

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

A separate use case records the reviewer's decision. It checks who may
decide, and it applies the same validation to an edited result as to a model
proposal:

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

Because both use cases live in the core, the core tests from Chapter 09 cover
the important rules without any adapter:

- low confidence leads to review,
- nobody approves their own request,
- an agent client cannot decide, and
- an edited result that breaks validation is refused.

### Decide what happens when nobody answers

Every review that blocks work needs a **due time** and a **default outcome**,
agreed in advance. The default is never "approve". For triage, an unreviewed
ticket stays in the general queue, marked "not triaged". For a refund, the
proposal expires, nothing is paid, and the requester is told. When the due
time comes close, pass the item to a named backup reviewer. Count the items
that expire: they show that there are not enough reviewers for the volume.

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

A gate is only as good as the decisions made at it, and reviewers can only
decide well with the right context. Show them the input, the sources the
model used, the proposed result, and the reasons for the review. When the
result changes existing data, show what changes. Give reviewers real choices,
too: approve, edit, reject, and escalate. A gate that only offers "approve"
will be used that way.

Reviewers are human, and two human tendencies need active countermeasures:

- **Automation bias.** People tend to accept a suggestion that is already in
  front of them. For a sample of items, ask reviewers for their own answer
  before showing the model's, and compare the two.
- **Fatigue.** Set a volume per reviewer that leaves room for real judgment.
  When the time spent per item drops close to zero, the review has become a
  rubber stamp.

Finally, define authority. Write down who may decide which kinds of item,
how quickly they are expected to respond, and who stands in for them.

### Learn from the decisions

Record every decision with its reasons, any edits, the reviewer, the model
and prompt versions, and the time it took. Then watch:

- how often items are sent to review,
- how often reviewers change or reject the result, for each review reason,
- how often reviewers agree with the model, and
- how many items expire.

With consent and within the data rules (Chapter 03), add corrected cases to
the evaluation set (Chapter 11). Treat review data as a signal for
improvement, not as a replacement for formal evaluation: reviewers only see
the cases the policy sent to them.

## Observe real-world impact

After launch, measure task success and the problems users report. Look for
patterns across groups of users and situations, and investigate differences
you did not expect. Give users a clear way to report errors or harm, and make
sure their reports reach an accountable owner.
