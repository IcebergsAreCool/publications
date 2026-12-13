# Chapter 12: Party Mode — Your Whole Team in One Room

Some decisions benefit from several expert perspectives at once: the architect's structural view, the developer's implementation reality, the product manager's focus on users, all in the same conversation. Party mode puts your agents — or any cast of personas you describe — into one room, lets them disagree in character, and leaves the decision with you. This chapter covers how to start and steer a party, how independently the personas think, the two panels BMad ships, how to build your own, and where party mode helps most across a project.

## What Is Party Mode?

`bmad-party-mode` puts your installed BMad agents into one shared conversation, in character, with you steering. Consulting agents one at a time is slow — a session with Winston for the architecture question, another with John for the product implications, a third with Amelia for the implementation impact. In a party, they answer in the same room: they agree, push back on each other, and build on earlier points.

The room is not limited to the six Method agents. Agents from every installed module join — Murat when the Test Architect module is installed, Clio with Creative, Nadia with Founder — and you can bring in personas that exist only for one conversation.

## Why Party Mode Exists

The most valuable decisions in software development rarely have a single correct answer. They involve real trade-offs between competing concerns: speed against correctness, simplicity against flexibility, user experience against implementation cost. Those trade-offs are best explored through the tension between perspectives, not through the confidence of one.

In a human team this happens naturally. The architect argues for one approach, the developer pushes back on its complexity, the product manager asks what the user experiences, the designer points out that the solution expects users to understand something they will not. The decision that emerges is better than any one of them would have made alone.

Party mode recreates that dynamic. Because each agent prioritizes a different angle, tensions surface early instead of halfway through an epic. The disagreement is the point: it forces you to consider angles you had not, and it exposes the assumptions built into your question.

## When to Use Party Mode

Party mode is for decisions with real trade-offs, and for moments when you want to know what you are missing:

- **Architectural decisions:** "Monolith or separate services for the user management MVP? What are the trade-offs in our situation?"
- **Technology choices:** "Three state management approaches for the Angular admin screens — which fits our architecture and the team?"
- **Stress-testing a plan:** "Here is the epic breakdown for user administration. What could go wrong?"
- **Brainstorming:** "How do we make the first sign-in feel welcoming instead of bureaucratic?"
- **Postmortems and retrospectives:** "Password reset emails were delayed for two hours yesterday. What went wrong, and what should change?"
- **Risk assessment:** "We are about to let administrators impersonate users for support. What are the risks, and how do we mitigate them?"

You can also open a party from inside another workflow whenever you want a second opinion — the retrospective offers one directly (Chapter 8).

## What Party Mode Is Not

Party mode is a discussion tool, not an implementation tool. The agents contribute perspectives and challenge reasoning; they do not write code, produce the architecture spine, or create story files. When a party has surfaced the right decision, leave it and run the relevant workflow in a fresh chat: Winston to record the decision, John to update the PRD, Sofia to replan.

It also does not replace a verified review. The Code Review Crew described below debates a change from five angles, but it does not verify claims against the code or produce triaged findings. For that, use `bmad-code-review`.

---

## Starting a Party

Open your coding tool's chat and describe the room you want, in plain language. `bmad-party-mode` works out whether you want to start a discussion, switch casts, or build a new party:

| What you want | Example prompt |
|---|---|
| Your installed agents | "Start party mode: should the user management service keep its own user table or rely entirely on Keycloak?" |
| A cast made up on the spot | "Party mode with a hospital IT department, a GDPR auditor, and a night-shift nurse, on our sign-in flow." |
| A built-in panel | "Run party mode with the Anti-Consensus Club on our role model." |
| Your saved rooms | "Party mode, list my saved parties." |
| A new or edited reusable cast | "Party mode, create a new party for release readiness reviews." |

If you prefer compact flags, the skill accepts those too:

| Goal | Shortcut |
|---|---|
| Start your default party | `/bmad-party-mode` |
| Pick an execution mode | `/bmad-party-mode --mode subagent` (also `session`, `agent-team`) |
| Address one prompt, summarize, and close | `/bmad-party-mode --non-interactive "review this PR"` |
| Open a saved party | `/bmad-party-mode --party code-review-crew` |
| List saved parties | `/bmad-party-mode --list-groups` |

Parties are interactive by default: the room stays open until you wrap up.

## A Party Mode Example

Here is a party around an early technical decision for the user management service:

> **You:** Monolith or separate services for the MVP?
>
> **Winston (Architect):** Start with a monolith. Separate services add operational overhead — service discovery, network latency, distributed tracing, independent deployments — you do not need at a few thousand users. You can extract later.
>
> **John (PM):** Agreed from the product side. Time to market matters more than scaling bottlenecks we have not proven. We should optimize for learning speed.
>
> **Amelia (Dev):** Monolith, but with clean module boundaries from day one. If the modules are well separated inside, extracting one later is straightforward. If they are not, we will have a distributed monolith either way.
>
> **You:** What if one part needs to scale on its own — say, the notification service that sends reset emails?
>
> **Winston:** That is exactly the kind of specific need that justifies extracting one service. You do not have to go all the way. Start with a monolith, extract the one that needs it, keep the rest together.
>
> **You:** Amelia, does that work in practice? Can we pull a Quarkus module out into its own service without a rewrite?
>
> **Amelia:** Yes, if the boundary is clean — if the notification module has no hidden dependencies on shared state and talks to the rest only through a defined interface, such as an event or a REST contract. Then extraction is a deployment change, not a rewrite. That boundary should be in the architecture so nobody erodes it.

The value is visible: different perspectives, real disagreement where it is warranted, and a synthesis better than any single agent's answer. The conversation also produced an action — record the notification boundary as a decision in the architecture spine — which you take to Winston in a fresh chat.

## How Independently the Personas Think

Every party runs in one of three modes:

| Mode | What it does | Use it when |
|---|---|---|
| `session` (default) | One model voices every persona inline | Almost always: lively discussion, brainstorming, focus groups, panels |
| `subagent` | A separate subagent answers for each persona on every substantive round | Each persona needs its own long research or deep file inspection |
| `agent-team` | Personas run as a persistent team, addressing each other directly (Claude Code only) | You want a live, hands-off roundtable |

It may seem that separate subagents would give more honest disagreement. In practice, one model voicing every persona produces the liveliest discussion: short turns, interruptions, callbacks, and characters who actually change their minds. Separate subagents are slower, cost roughly three times as many tokens, and tend to deliver long prepared statements instead of dialogue. Save `subagent` mode for sessions where each persona really must investigate different files or sources.

If your coding tool does not support the mode you asked for, the skill falls back gracefully — `agent-team` to `subagent`, then to `session`. Set a default mode with `/bmad-customize bmad-party-mode` and override it for any single run.

## Steering the Room

During any party, guide the conversation naturally:

- **Bring someone in:** "Bring in Sally to react to this flow."
- **Press one voice further:** "Winston, take that caching assumption apart."
- **Switch rooms mid-session:** "Switch to the release readiness room" swaps the cast and carries the thread over.
- **Summon anyone by name:** any saved persona can join, even if it is not part of the current group.

## The Two Built-In Panels

### The Code Review Crew

The Code Review Crew ships inactive, so it does not crowd your default room, and opens on demand with "Code Review Crew" or `--party code-review-crew`. It brings five contrasting lenses to a change:

| Member | Lens |
|---|---|
| Vex | Security: threat-models inputs and names concrete exploit paths |
| Grumbal | The adversary: assumes the code is broken and sets out to prove it |
| Boundary | Edge cases: nulls, races, oversized inputs, retries, time zones |
| Yui | The craftsman: clarity, naming, removing unnecessary complexity |
| Dana | The pragmatist: pushes back on nitpicks and separates real risks from polish |

Use it to debate a design choice in a change, or to argue about which findings from a verified review actually matter. It is a debate, not a verified review.

### The Anti-Consensus Club

A single assistant tends to agree too quickly, or to circle a question without resolving it. The Anti-Consensus Club is built for ambiguous decisions where either failure is likely. It does not vote or decide for you; it surfaces hidden assumptions, checks evidence, stops repetition, and hands the decision back:

| Member | Lens |
|---|---|
| Wildcard | Option generator: alternative problem statements, assumptions, and concrete examples |
| Level | Claim checker: what evidence exists, what is missing, and how confident the room should be |
| Killjoy | Loop stopper: halts repetition, fake disagreement, and unsupported speculation |
| Splinter | Consensus challenger: questions easy agreement and ignored trade-offs |

Open it with "Anti-Consensus Club" or `--party anti-consensus-club`.

## Building Your Own Party

Describe any personas you want, and `bmad-party-mode` saves the cast as a reusable party through `bmad-customize`. Two ingredients make custom rooms work:

- **A recognizable voice per persona.** "Skeptical CFO" is vague. "Refuses to approve any project without payback under eighteen months and asks for unit economics first" is a real voice that argues predictably.
- **A clear scene.** One or two sentences covering the setting, the tension, and who pushes hardest. Personas defined once can then be dropped into different rooms with different scenes.

| Cast shape | What it is |
|---|---|
| Themed cast | Distinct voices around a topic — well-known investors, a fictional ensemble |
| One-off personas | One or two custom voices added to your pool without creating a full group |
| Focus group from data | Hand the skill customer feedback or survey results, and it builds representative personas |
| Review panel | Critical perspectives that debate what matters most, like the Code Review Crew |
| Deliberation room | A structured panel that tests assumptions without voting, like the Anti-Consensus Club |
| Open-cast room | No fixed roster; the scene names a setting, and personas enter as the topic shifts |

For the user management service, a useful saved party might be a *compliance room*: a data protection officer who asks where every personal field is stored and for how long, a security architect who threat-models every admin feature, a support lead who asks how each change affects helpdesk tickets, and a product owner who keeps asking what the user actually gains.

Run `/bmad-customize bmad-party-mode` to pin a saved party as your default room, change the starting mode, or add house rules.

## Memory and Keepsakes

A party with **memory** keeps concise notes across sessions — group dynamics, open threads, earlier decisions — so the next conversation picks up where the last one stopped without replaying a transcript. In a remembered party, personas who joined on the fly can be saved into the roster at wrap-up. The default room of installed agents keeps memory on unless you turn it off; the built-in panels and casts made up on the spot start fresh each time unless you save them as a party and enable memory.

When a session ends, the skill offers a **keepsake**: a single self-contained HTML summary, laid out by persona, at `party-<slug>/party-<slug>.html` in your active initiative folder. It is a convenient way to share a discussion with people who were not in the room.

---

## Effective Party Mode Habits

**Ask questions with real trade-offs.** Party mode works best when there is no single correct answer. "Should we write tests?" gains nothing from several voices. "Coarse integration tests against Keycloak Dev Services, or fine-grained unit tests with a mocked admin client, given our architecture?" does.

**Let disagreements develop.** When agents disagree, ask follow-ups that deepen the disagreement instead of reaching for consensus. The most valuable insight often lies in *why* two expert perspectives differ on the same question.

> **Tip:** Time-box your parties. Set thirty minutes before you start. When the time is up, decide with what you have. A party without a limit tends to explore rather than decide.

**Leave with a decision.** Party mode supports decisions; it is not a way to avoid them. Once the trade-offs and perspectives are on the table, decide, leave, and take the decision to the right workflow.

**Ground it in evidence.** A party reasons from what is in front of it. Point it at the PRD, the spine, the retrospective's findings, or the diff, so the discussion is about your system rather than systems in general.

## Party Mode in Practice: Three Scenarios

### Scenario 1: The Performance Requirement Debate

The PRD for a product search feature says results must return within 200 milliseconds for 99% of requests at 500 concurrent users. Winston's draft spine satisfies that with a batch-updated search index. Before the architecture review, the team brings it to a party:

> **You:** The PRD also says new items must appear in search immediately. Does that change the approach?
>
> **Winston:** Significantly. Real-time index updates under load add write amplification that degrades read performance. My draft assumes batch updates. Real time needs a different index architecture or a different consistency model.
>
> **John:** Product question first. Why immediately? What breaks for the user if a new item takes thirty seconds to show up in search?
>
> **You:** …I am not sure. It came from the original brief.
>
> **Winston:** If thirty seconds is acceptable, the batch approach is much simpler and more reliable. That assumption is worth confirming before we commit to the expensive design.

The party surfaced a product assumption that would have driven unnecessary architectural complexity. The outcome was a question to the stakeholder, an update to the PRD through John, and a simpler spine. It took the combination of architectural knowledge and product thinking in one conversation.

### Scenario 2: Discussing a Retrospective

`bmad-retrospective` finishes the self-service profile epic with `accepted-with-open-items`: story 2.3 needed three review passes because the Angular profile component handled fewer states than the design required. You ask it to "discuss it as a team," and a party opens, grounded in the verified findings:

> **Amelia (Dev):** Story 2.3 named loading and populated. The component also needs error, empty, and a partial state for when the avatar loads slowly. The reviews kept finding them one at a time.
>
> **Sally (UX):** `EXPERIENCE.md` lists all five states for the profile screen. The story linked the file, but its requirements only covered two.
>
> **John (PM):** So the gap was not in the PRD or the design. It was in turning the design into story requirements.
>
> **Winston (Architect):** Then fix it where stories are written. Every story that renders a data-fetching component should name each state from `EXPERIENCE.md` as a requirement.

The discussion traced the problem to its source and produced two concrete actions: a team planning check for Sofia, added with `bmad-customize`, and an `AGENTS.md` rule, recorded with `bmad-project-context`, telling builds to implement every state the linked `EXPERIENCE.md` section lists. The retrospective found the gap; the party made it easier to see where it came from.

### Scenario 3: The Architecture Review

Before the team builds a payment feature for a different product, it brings the proposed design to a party:

> **You:** We plan to call the payment provider's API synchronously, inside the REST request.
>
> **Winston:** That creates three risks: the user's request hangs when the provider is slow, a timeout leaves the payment in an ambiguous state, and retries become dangerous without idempotency.
>
> **Amelia:** And the error handling explodes — payment initiated but not confirmed, confirmed but not recorded locally, connection dropped mid-request.
>
> **John:** What does the user see if we make it asynchronous? Submit, a "processing" screen, then a confirmation?
>
> **Winston:** Yes. The payment is queued, processed with proper retries, and the user is notified when it completes. That is the standard pattern for money.
>
> **Amelia:** Which is also much simpler to build correctly. The complexity stays in one worker; the endpoint only queues.

The party surfaced a serious risk before any code existed and produced a better approach — which Winston then recorded as a decision, with its alternatives, in a decision record.

## Party Mode Across the Project

Party mode is useful at different moments for different reasons:

**While clarifying:** Bring Mary, John, and a custom cast of your target users into one room to test a product direction from several sides before writing a PRFAQ. With the Creative module installed, Clio can join for the framing and narrative.

**While planning:** Stress-test the plan before anyone writes code. Bring the epic map or the draft spine to Winston, John, Sally, and Amelia and ask, "What concerns do you have?" Each perspective finds a different category of problem. The Anti-Consensus Club is useful when everyone agrees too quickly.

**While building:** Use it sparingly. Most implementation decisions belong in a story's own build session. Reserve parties for discoveries that change the approach for a whole epic.

**After each epic:** Let the retrospective open a party on its findings when the causes are not obvious. The developer's technical view, the architect's structural view, and the product view together trace problems to their source.

**Before major releases:** Simulate the questions stakeholders, security reviewers, and users will ask. A saved compliance room or the Code Review Crew asks different questions than the core agents do — and asking them before launch is cheaper than answering them after.
