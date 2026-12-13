# Chapter 12: Party Mode — Your Whole Team in One Room

Some decisions benefit from multiple expert perspectives simultaneously — the architect's structural view, the developer's implementation reality, the product manager's user focus all in the same conversation. Party Mode assembles the most relevant agents for each question, produces real disagreement when perspectives differ, and synthesises decisions that are better than any single agent would produce alone.

## What Is Party Mode?

Party Mode brings multiple agent personas into a single conversation. Consulting agents one at a time is slow: a session with Winston for the architecture question, a separate session with John to check the PRD implications, a third with Amelia for the implementation impact. Party Mode assembles all the relevant agents into one ongoing conversation instead.

The workflow loads all installed agent personalities and selects 2–3 most relevant per message based on your topic. Agents take turns contributing, with natural cross-talk and disagreements. The conversation continues as long as you want — exit with `goodbye`, `end party`, or `quit`.

**Command:** `bmad-party-mode`

## Why Party Mode Exists

The most valuable decisions in software development are rarely simple enough to have a single correct answer. They involve genuine trade-offs between competing concerns — speed vs. correctness, simplicity vs. flexibility, user experience vs. implementation cost. These trade-offs are best explored through the tension between multiple expert perspectives, not through the certainty of a single one.

In a human team, this happens naturally: the architect argues for one approach, the developer pushes back on implementation complexity, the product manager asks what the user experiences, and the UX designer points out that the proposed solution requires users to understand something they won't understand. The decision that emerges from that conversation is better than any individual would have made alone.

Party Mode creates this dynamic artificially but effectively. When you bring a decision to Party Mode, you get responses from the perspectives most relevant to your question — and those perspectives may disagree. The disagreement is the point. It forces the consideration of angles you might not have thought of, and it surfaces the assumptions embedded in your question.

## When to Use Party Mode

Party Mode is valuable for decisions that involve genuine trade-offs — situations where you want multiple expert perspectives before committing to a direction.

**Big architectural decisions:** "Should we build this as a monolith or microservices? What are the trade-offs for our specific situation?"

**Brainstorming sessions:** "How do we make onboarding feel engaging instead of tedious? What approaches have worked in similar products?"

**Post-mortems:** "Our authentication service had three outages last sprint. What went wrong and what should we change?"

**Sprint retrospectives:** "What worked well, what didn't, and what should we do differently next time?"

**Technology choices:** "We're evaluating three different state management approaches for our Angular frontend. Which fits our architecture and team skill level best?"

**Risk assessment:** "We're about to implement a payment integration. What could go wrong, and how should we mitigate the top risks?"

**Design reviews:** "Here's the current UX spec for the checkout flow. What are the concerns from a developer, architect, and user perspective?"

## What Party Mode Is Not

Party Mode is a collaborative discussion tool, not an implementation tool. The agents in Party Mode contribute perspectives and challenge reasoning. They do not write code, produce architecture documents, or create story files. After a Party Mode session surfaces the right decision, you exit Party Mode and invoke the relevant workflow in a dedicated fresh session.

Party Mode also does not replace individual agents for structured workflows. If you need a PRD created, use `bmad-agent-pm`. If you need architecture documented, use `bmad-agent-architect`. Party Mode is for the conversations that precede those structured workflows — the discussions where you are still figuring out what direction to take.

## A Party Mode Example

Here is a sample Party Mode exchange around a technical decision:

*You:* "Monolith or microservices for our MVP?"

*Architect (Winston):* "Start with a monolith. Microservices add operational complexity — service discovery, network latency, distributed tracing, independent deployments — that you don't need at this scale. You can always extract services later."

*PM (John):* "Agree from a product perspective. Time to market matters more than theoretical scalability at this stage. We should be optimizing for learning speed, not infrastructure elegance."

*Developer (Amelia):* "Monolith, but with clean module boundaries from the start. If we architect the modules well internally, extracting services later is straightforward. If we don't, we'll have a distributed monolith problem either way."

*You:* "What about if we suddenly need to scale one specific component — say, the notification service?"

*Architect (Winston):* "That's exactly the kind of specific scaling need that justifies extracting a single service. You don't have to go all-microservices. Start monolith, extract the one service that needs it, and keep the rest together. This is the strangler fig pattern."

*You:* "Amelia, does that work in practice? Can you extract a Quarkus module to a separate service without a full rewrite?"

*Developer (Amelia):* "Yes, if the module boundary is clean. The key is making sure the notification module doesn't have hidden dependencies on shared state. If it communicates only through well-defined interfaces — a service layer, an event bus, or a REST API contract — extraction is a deployment change, not a code rewrite. The architecture document should capture this boundary explicitly so future developers know it's designed to be extractable."

The value of Party Mode is clear here: diverse perspectives, real disagreement when it's warranted, and synthesis that leads to better decisions than any single agent would produce alone. Notice also how the conversation naturally surfaced an action item — document the notification module boundary in `architecture.md` as an explicit extractable boundary.

## Party Mode and the TEA Module

When the Test Architect (TEA) module is installed, Murat joins Party Mode automatically. This is useful for discussions about architectural decisions that have testing implications — a new event-driven architecture introduces new integration testing challenges, a new data storage approach requires different test strategies.

Bringing Murat into Party Mode discussions about major technical decisions ensures that testing considerations are raised before the decision is locked in, not after the first implementation fails its first automated test run.

## Effective Party Mode Habits

**Ask questions that have real trade-offs.** Party Mode works best when there is no single correct answer. Questions with obvious answers ("should we write tests?") don't benefit from multiple perspectives. Questions with genuine trade-offs ("should our tests be coarser integration tests or finer unit tests given our architecture?") do.

**Let disagreements develop.** When agents disagree, ask follow-up questions that deepen the disagreement rather than immediately seeking consensus. The most valuable insight often comes from understanding *why* two expert perspectives differ on the same question.

> **Tip:** The most productive Party Mode sessions are time-boxed. Set a 30-minute limit before starting. When the timer expires, make the decision with the information you have. Party Mode that runs without a time limit tends to explore rather than decide.

**Exit with a decision.** Party Mode is a decision-support tool, not a decision-avoidance tool. When the conversation has surfaced the trade-offs and the relevant perspectives have been heard, make the decision and exit. Then take that decision to the appropriate workflow.

**Use it for retrospectives.** One of the highest-value Party Mode uses is the epic retrospective — when you want the developer's perspective on what went well technically, the architect's perspective on whether the architecture held up, and the PM's perspective on whether the stories were well-specified. The multi-perspective retrospective surfaces improvements that a single-agent retrospective would miss.



## Party Mode in Practice: Three Scenarios

Abstract descriptions of Party Mode are less useful than concrete examples of the problems it solves. Here are three realistic scenarios where Party Mode produces demonstrably better outcomes than consulting agents individually.

### Scenario 1: The Performance Requirement Debate

The PRD specifies that search results must return within 200ms at P99 under 500 concurrent users. During Phase 3 architecture, Winston has proposed an approach that satisfies the requirement using a full-text search implementation. During a Party Mode session before finalising the architecture, a follow-up question reveals a problem nobody had considered:

*You:* "The PRD says 200ms P99 under 500 concurrent users. Our search index will be updated in real time as new items are added. Does that constraint change our approach?"

*Winston:* "Yes, significantly. Real-time index updates under load introduce write amplification that can degrade read performance. The approach I proposed assumes a batch-updated index. If updates are real-time, we need either a different index architecture or a different consistency model."

*PM (John):* "Can I ask a product question here? Why do we need real-time search index updates? What user experience breaks if there's a 30-second delay before new items appear in search?"

*You:* "...actually, I'm not sure. The requirement came from the original brief."

*Winston:* "If a 30-second delay is acceptable, the batch approach is dramatically simpler and more reliable. This seems like a PRD assumption worth validating before we commit to a real-time index architecture."

The Party Mode session surfaced a product assumption that would have led to unnecessary architectural complexity. The outcome was a clarification question to the stakeholder, an updated PRD, and a simpler architecture. No individual agent would have surfaced this — it required the combination of architectural knowledge and product management perspective in a single conversation.

### Scenario 2: The Sprint Retrospective

After completing Epic E02 (User Profile Management), the team runs a retrospective in Party Mode rather than with a single agent:

*Developer (Amelia):* "Story E02-S03 took twice as long as estimated. The Angular component had more states than the story specified — loading, error, empty, populated, and a partial-load state for when the profile image is slow. The story only mentioned loading and populated."

*UX Designer (Sally):* "The UX spec covered all five states, but they weren't in the story's acceptance criteria. The spec and the stories weren't aligned."

*PM (John):* "So the gap was in the story creation process, not in the PRD or UX spec. When I created the stories in Phase 3, I didn't fully translate the UX spec's state requirements into acceptance criteria."

*Winston:* "This is a pattern I'd recommend addressing in the project context. We should add a rule: any story that involves an Angular component with data fetching must explicitly list all loading states in the acceptance criteria."

This retrospective identified the gap, traced it to its source, and produced a specific actionable improvement — update the project context. A single-agent retrospective might have identified the gap but would have been less likely to trace it accurately to the story creation step.

### Scenario 3: The Architecture Review

Before implementing a payment integration in Epic E04, the team brings the architecture proposal to Party Mode for review:

*You:* "We're planning to call the payment API directly from the REST endpoint — synchronously, within the request lifecycle. The payment API is our payment processor's REST API."

*Winston:* "Direct synchronous payment calls in the request lifecycle create several risks: the user's request hangs if the payment API is slow, a timeout leaves the payment in an ambiguous state, and retry logic becomes complex because of idempotency constraints."

*Amelia:* "From an implementation perspective, the error handling becomes very complex. We'd need to handle every partial failure case — payment initiated but not confirmed, payment confirmed but not recorded locally, network drop mid-request."

*PM (John):* "What does the user experience look like if we make this asynchronous? The user submits payment, gets a 'processing' screen, and then gets a confirmation?"

*Winston:* "Yes. The payment is queued, processed asynchronously with proper retry logic, and the user is notified via the notification service when it completes. This is the standard pattern for financial transactions."

*Amelia:* "This is significantly simpler to implement correctly. The asynchronous path isolates the complex error handling to the payment worker, and the REST endpoint just queues the request."

The architecture review surfaced a significant implementation risk before any code was written and produced a better architectural approach. The synchronous approach, if implemented, would have produced unreliable payment handling that would have been expensive to fix after the fact.

## Party Mode Across the Project Lifecycle

Party Mode is valuable at different points in the project for different reasons:

**During Phase 1:** Use Party Mode with Carson (CIS) and Victor (CIS) to explore product directions from both creative and strategic perspectives simultaneously. The tension between Carson's generative "yes, and..." approach and Victor's strategic filtering produces better-defined product concepts than either alone.

**During Phase 2-3 transitions:** Use Party Mode to pressure-test the architecture before committing. Bring the architecture draft to Winston, John, and Amelia and ask "what concerns do you have?" Each perspective identifies different categories of problems.

**During implementation:** Use Party Mode sparingly — most implementation decisions belong in dedicated story sessions. Reserve Party Mode for decisions that require multiple perspectives, such as a surprising discovery that changes the implementation approach for an entire epic.

**After each epic:** Use Party Mode for retrospectives. The developer's technical perspective, the architect's structural perspective, and the PM's product perspective produce retrospective insights that no single-agent retrospective would generate.

**Before major releases:** Use Party Mode to simulate the questions that stakeholders, security reviewers, and users might ask about the system. Each agent role asks different questions — and the combination surfaces concerns before they become post-launch problems.
