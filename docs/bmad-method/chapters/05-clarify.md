# Chapter 5: Clarify — From Idea to Intent

Clarify is where you decide what to build — and whether to build it at all — before you decide how. It is entirely optional, but skipping it without understanding what it costs is a different decision from skipping it knowingly. This chapter covers the Clarify toolset — turning raw notes into clean input, brainstorming, the idea forge, research, the PRFAQ, prototypes, and the decision documents Mary writes — along with when to use each, how to combine them, and the situations where skipping Clarify entirely is the right call.

## Why Clarify Exists

Clarify is the only activity in BMad that never creates engineering tickets. You can install BMad, open a chat, ask John for a PRD, and start writing requirements immediately. Nothing stops you. If the intent is already clear and agreed — a sharp issue, an existing PRD, a settled paragraph — that is exactly what you should do.

But doing so when the intent is *not* clear means your requirements are built on assumptions. You assume you know the market. You assume you understand the problem domain. You assume the technology you have in mind is the right choice. You assume users will care about the solution you're planning to build. Some of those assumptions will be right. Some will be subtly wrong. And the cost of a wrong assumption in a PRD is not just the assumption itself — it is everything built on top of it. A misunderstood user need in the requirements produces a misaligned design, which produces a wasted story.

Clarify exists to test your assumptions before they become requirements. Its tools are not about producing deliverables for their own sake — they are about finding out what you don't know before it costs you. It answers two questions: *why build it, and is it worth the effort?* It is done when you can state three things: what must be true when the work is finished, what must not change, and what stays out of scope. That statement — the **intent** — is what you hand on to planning. Sometimes the honest outcome is a reasoned decision not to build at all.

The tools in Clarify attack the problem from different angles. They work independently, in any order, and none of them is mandatory. The usual starting point is Mary, the Business Analyst (`bmad-agent-analyst`): talk through your rough idea with her, and she brainstorms options, researches, pressure-tests assumptions, or drafts a decision document with you. Every skill she uses can also run on its own.

```text
/bmad-agent-analyst I want to add self-service password reset to our user management service. Help me work out whether it is worth building and what it must cover.
```

---

## Turn Raw Input into Notes

Most ideas do not arrive as clean statements. They arrive as a call recording, a chat thread, an email chain, a voice memo, or a forty-page document from another department. Planning skills work best on settled conclusions, not on raw transcripts of how people argued their way there.

**What it is:** `bmad-ingest` distills raw material into a structured note that later sessions can read cleanly. Every item cites where it came from — a timestamp, a section, or a speaker and date. Owners and deadlines are recorded only when they were stated explicitly. Contradictions it cannot resolve go into a dedicated "Unclear in the source" section instead of being silently smoothed over.

**Command:** `bmad-ingest`
**Output:** A cited note in your output folder; the original is archived untouched beside it

The skill picks a fitting structure — a meeting summary, a thread, a voice memo, a one-on-one, or a long document — and explains its choice. With BMad Method installed it also knows standups, retrospectives, sprint reviews, discovery workshops, and user interviews. When several sources cover the same topic, ask for one combined note so that conflicting accounts sit side by side.

The value is not the summary itself; any model can summarise. The value is that the "unclear in the source" section shows you the questions nobody answered — which are exactly the assumptions Clarify exists to surface.

---

## Brainstorming

**What it is:** A facilitated creative session using proven ideation techniques. Mary — or the `bmad-brainstorming` skill directly — acts as a structured thinking coach, drawing ideas out of you through exercises designed to push past the obvious and into useful territory.

You choose how actively the skill participates:

- **Facilitator** — all ideas come from you; the skill only structures and provokes.
- **Creative Partner** — it trades ideas back and forth with you.
- **Ideate for me** — it generates batches of ideas for you to judge.

The default stance matters. AI-generated ideas reflect the average of what the AI has seen before. Human-generated ideas, drawn out by structured facilitation, reflect your specific domain knowledge, your users' real problems, and your team's unique insights. Facilitator mode is the purest expression of that principle; the other modes exist for the moments when you are genuinely stuck.

**What it produces:** Not a feature list. Not a roadmap. Clarity — about the problem, the users, the constraints, the direction. Sessions converge on finalists, and the outputs capture the ideas and the reasoning, which become the raw material for everything that follows.

**When to use it:**

- Your problem domain is clear but you haven't converged on a solution direction
- You have a concept but want to explore alternatives before committing
- The team is stuck or lacks creative momentum
- You want to pressure-test an existing idea against alternatives you haven't considered

**Command:** `bmad-brainstorming`
**Output:** `brainstorm.html` (an interactive keepsake) and an optional `brainstorm-<topic>.md` that later planning skills read directly

**How a session works:** The skill asks what you want to brainstorm about and what you want from it, then applies techniques from a library of about a hundred — classics such as SCAMPER, Reverse Brainstorming, Six Thinking Hats, Five Whys, Mind Mapping, and Starbursting, alongside constraint-based, perspective-shifting, and deliberately absurd ones. Collaborative techniques such as "Yes, and..." build on ideas rather than evaluating them prematurely. You can switch techniques at any time. The goal is quantity and diversity before quality and selection. The most useful ideas typically emerge after the obvious ones have been exhausted.

---

## Forge Idea — Pressure-Testing Before Committing

**What it is:** A challenge session that pressure-tests one idea until it either hardens into something worth building or breaks down cheaply — before any planning investment is made. Where brainstorming expands the idea space, Forge Idea collapses it: it puts the concept through pointed questions designed to find the fatal flaws, the unexamined assumptions, and the gaps in the value proposition.

The metaphor is metallurgical: you apply heat to find out what survives. Ideas that survive the forge are stronger for it. Ideas that don't survive would have failed later, at much greater cost.

**When to use it:** You have a concept you believe in but have not subjected to hard scrutiny. You want to know whether the idea is worth a full PRFAQ or whether it collapses under basic questioning. You are about to invest significant planning time and want a quick, honest reality check first.

**Command:** `bmad-forge-idea`
**Output:** `forge-report.html` (a keepsake of the session) and `forge-<slug>.md` for downstream skills

Give it a one- or two-sentence summary. It asks what you want from the session — clarify the idea, test its viability, or strengthen it — and whether it changes an existing product. Then it probes one question at a time, using contrasting personas. Say "attack this," "defend this," or "switch roles" whenever you want a tougher angle. Every session keeps a running record of the options you rejected and ends with a clear verdict: **Hardened**, **Killed**, or **Clarified**. An idea that dies cheaply leaves a record of exactly why, so the same weak concept does not resurface unexamined.

The forge asks the questions that comfortable conversations avoid: What is the single most important thing this product must do? What happens if it does only that? Who specifically loses the most if this product doesn't exist? Why does it not exist already? What would have to be true for this to fail even if everything goes right?

**Where it fits in a typical sequence:**

```text
Brainstorming → Forge Idea → PRFAQ or Brief → PRD
  (expand)     (stress-test)  (defend/record) (formalise)
```

Use the forge when the gap between "this feels like a good idea" and "I'm confident enough to write a PRFAQ" is too large to bridge directly.

---

## Research

**What it is:** Decision-grade research with every claim sourced and dated. Ask Mary to research, or invoke `bmad-deep-recon` directly. Version 7 folds the separate market, domain, and technical research workflows of earlier versions into this one skill, which investigates whichever angles the decision needs — market, domain, technical, competitive, user voice, and literature — in parallel.

The most important habit is to give it a *decision*, not a topic. "Research authentication" produces a survey. "Help us choose between Keycloak and a managed identity provider for a service that must run on-premises" produces an answer: option comparisons close with a primary pick, a runner-up, and the strongest argument against the pick.

**Market research** examines the competitive landscape and user reality. Are there existing solutions to the problem you're trying to solve? What do users love and hate about them? Where is the market heading? Market research prevents the most expensive mistake in product development: building something that already exists and building it worse.

**Domain research** builds subject-matter expertise. If you're entering a field you don't know well — healthcare, finance, logistics, legal — it surfaces the terminology, regulations, industry-specific constraints, and incumbent expectations that will shape your product. A product built without domain understanding typically fails not because the technology is wrong but because it doesn't fit the way the domain works.

**Technical research** evaluates feasibility and options. Is the technology you're planning to use mature enough for your use case? What are the real trade-offs between the approaches you're considering? Not every technology that sounds plausible is production-ready at the scale and in the context you're planning.

**Codebase research** is new in version 7, and for teams working on existing systems it may be the most valuable of all. Point `bmad-deep-recon` at your own repository and it researches the code and its Git history, returning a strictly factual account — how the code works at a given commit and how it got there — with a file, line, or commit cited for every claim. It deliberately makes no recommendations. Its sub-researchers receive only factual questions, never your feature goal, because an investigator who knows what you want to build tends to describe how the code ought to work rather than how it actually behaves.

**When to use it:**

- You're entering an unfamiliar market or domain
- Your concept depends on technical capabilities you haven't personally used at scale
- You suspect competitors exist but haven't mapped the landscape
- You need to validate regulatory or compliance constraints before committing to an approach
- You need to know how an existing part of your codebase really works before you plan a change to it

**Command:** `bmad-deep-recon`
**Output:** A cited `research-<topic>.md`, with an optional HTML briefing

You can run the research directly after approving a question plan, have the skill draft a structured prompt for an external deep-research tool, or hand it an existing report to process into the same cited format. The findings become the evidence base that makes requirements defensible rather than speculative.

---

## Product Brief and Other Decision Documents

**What it is:** A guided session with Mary that produces a concise summary of your product concept — vision, target users, core problem, and initial boundaries — in one or two pages.

The product brief is the gentler path into planning. It is appropriate when you already have conviction about your direction: you know the customer, you understand the problem, and you have a clear sense of what you want to build. The brief organises and sharpens that thinking into a structured format that John reads when he writes the PRD, reducing re-explanation and keeping the two documents aligned.

**What it captures:**

- The product vision — the one or two sentence articulation of what the product is and what it does
- The target users — described precisely enough to be useful (not "enterprises" but "mid-market SaaS companies with 50–500 employees managing customer relationships")
- The core problem — what users cannot solve adequately today
- The boundaries — what is in and what is explicitly out
- Key assumptions — the beliefs the product is built on that have not yet been validated

**Command:** `bmad-agent-analyst`, asking for a brief
**Output:** The brief, saved in its own folder under `_bmad-output/` (inside the active initiative, when there is one)

Like every structured document in version 7, the brief is coached through `bmad-facilitate`, the shared facilitation engine. You choose the pace: `freeform` (the default — you talk naturally while the document fills in the background), `step-by-step` (section by section), or `fast` (Mary drafts everything, marks her guesses as `[ASSUMPTION]`, and you correct). The same engine can render a self-contained HTML view of the finished document to share with stakeholders.

The brief is not the only decision document Mary writes. When stakeholders need a specific decision before product planning starts, ask her for the shape that fits:

| Document | What it settles |
|---|---|
| **Product brief** | The product vision, target users, core problem, and initial boundaries, when you already believe in the idea |
| **Opportunity assessment** | Whether a customer problem is real and large enough to pursue, before committing to any solution |
| **Business case** | The financial and operational justification — costs, expected return, risks — for a funding decision |
| **Strategy narrative** | The leadership-level direction, bets, and trade-offs across a product line or organization |
| **Program charter** | The mandate, governance, shared guardrails, and ownership for a program of several initiatives |
| **Business requirements document** | Formal requirements for sign-off, when an outside team, a partner, or a regulated domain needs documented business approval |

---

> **Warning:** A product brief organises existing confidence. A PRFAQ stress-tests it. If you are uncertain whether your product concept is sound, the PRFAQ is the right tool — not the brief. The brief produces a cleaner document; the PRFAQ produces harder questions.

## PRFAQ — Working Backwards

**What it is:** Amazon's Working Backwards method, run by Mary as an interactive challenge. You write the press release announcing your finished product before a single line of code exists, then answer the hardest questions customers and stakeholders would ask.

**Why it's here:** The PRFAQ is the rigorous path into planning. It forces customer-first clarity by making you defend every claim. If you can't write a compelling press release, the product isn't ready. If your FAQ answers reveal gaps, those are gaps you'd discover much later — and much more expensively — during implementation.

The key insight behind Working Backwards is that it inverts the typical development order. Most teams start from a technology or a solution and reason forward to what the customer might want. Working Backwards starts from the customer experience and reasons backwards to what needs to be built. The discipline of writing the press release *before any design decisions are made* prevents the most common product failure: building something technically impressive that nobody wanted.

**The four parts of a PRFAQ:**

*The press release* — a one-page announcement written as if the product already exists and is being launched today: the headline, who it is for, what it does, what problem it solves that couldn't be solved before, and why the solution works. Every weak answer is a signal that the concept is not yet ready for requirements, because you cannot yet articulate it clearly enough to defend it.

*The customer FAQ* — the hard questions a skeptical buyer or a frustrated existing customer would ask. What are the limitations? What does it not do? Why should I trust this? What is the migration path from my current solution?

*The internal FAQ* — the questions your own organization would ask: feasibility, viability, resourcing, and risk.

*The verdict* — a narrative judgment on what holds up, what still needs work before writing a PRD, and what could sink the concept, alongside what it would take to fix each gap.

Mary's stance shifts with each part, moving from editor to skeptical customer to executive review panel. Every gap in your answers is a risk you would otherwise discover during implementation, launch, or — worst of all — after launch.

**When to use it:** You are about to commit meaningful budget or engineering time. You started with a solution before validating the customer problem. You want the discipline of reasoning from the customer outwards. You are building something novel where assumptions are high-risk.

**Command:** `bmad-agent-analyst`, asking for a PRFAQ
**Output:** The PRFAQ with its verdict, plus an HTML page view of the press release

The PRFAQ and the brief serve the same purpose — grounding the PRD in a clear product concept — but at different levels of rigour. When both exist, the PRFAQ typically becomes the primary input for the PRD, because it contains more scrutinised and defensible thinking. In organizations, the PRFAQ verdict is also the first of BMad's five natural sign-off points: it decides whether the concept is strong enough to fund a PRD.

---

## Prototypes and Experiments

Some questions cannot be answered by writing. Whether users actually want the thing, whether it can be built, where the hidden effort lies — sometimes the cheapest way to find out is to put a working sketch in front of real people.

A throwaway prototype needs no formal workflow; ask your coding tool directly when you just want to try something fast. When you want a structured run with a recorded outcome, ask John, the Product Manager, for a **prototype plan** — it can hand the build to `bmad-build-auto` and ends by asking you to keep the code, throw it away, or drop the idea — or for an **experiment card** with pass and fail thresholds agreed before you run it. Mary designs the same kind of focused experiment when you want to test one risky assumption.

Make the keep-or-discard choice deliberately. Throwing away prototype code while handing its lessons to Sofia is often the cleanest path. Keeping the code turns it into an existing codebase that needs normal planning and tests (Chapter 9).

---

## Choosing Your Clarify Tools

The right combination depends on how much you know and how much risk you are carrying into planning:

| Situation | Recommended tool |
|---|---|
| A recording, transcript, thread, or pile of notes | `bmad-ingest` |
| Vague idea, not sure where to start | Mary, or `bmad-brainstorming` |
| Have a concept but want a quick reality check | `bmad-forge-idea` |
| A decision with real trade-offs you want argued from several angles | `bmad-party-mode` (Chapter 12) |
| Entering an unfamiliar market or domain | Mary, or `bmad-deep-recon` |
| Concept depends on unvalidated technology | `bmad-deep-recon` with a technical decision |
| Need to know how existing code really works | `bmad-deep-recon` on your repository |
| Clear concept, just need to document it efficiently | A product brief from Mary |
| Want your concept stress-tested before funding it | A PRFAQ from Mary |
| Need hands-on proof that users want it or that it can be built | A prototype plan or experiment card from John |
| Unsure what drives your users before locking scope | Sally, the UX Designer (Chapter 7) |
| A startup idea and the business around it | Nadia, in the Founder module (Chapter 20) |
| Starting a new project with complete confidence | Skip Clarify, go straight to planning |

The last row is not a trap. If you know the domain, have validated the need, and understand the competitive landscape, going straight to planning is the right choice. Clarify exists to build confidence and surface risk — if you already have confidence and have already assessed the risk, the activity has already done its job. And if the idea turns out to be a single self-contained change, you may not need planning either: hand it straight to `bmad-build` (Chapter 10).

What is never right is skipping Clarify *without realising* you are carrying unvalidated assumptions into the plan. The BMad Agent will recommend the smallest route that fits what you tell it — but it cannot know what you don't know. This is the one place in the BMad workflow where human judgment about risk must lead.

## The Cost of Skipping Clarify

Skipping Clarify is easy to justify on the grounds of speed. Writing a brief or running a PRFAQ takes hours that could be spent coding. For a team under time pressure, this trade-off looks obvious.

The problem with this reasoning is that it assumes the hours spent clarifying are lost rather than invested. An hour of brainstorming that surfaces three alternative approaches, one of which is demonstrably better than the team's initial direction, does not cost an hour — it saves the days or weeks that the inferior approach would have wasted. An hour spent on a PRFAQ that reveals a critical assumption about user behaviour does not cost an hour — it prevents the epic spent building for the wrong user.

The cost of skipping Clarify is not zero. It is deferred. The assumptions that were not examined become gaps in the PRD. The gaps in the PRD become misalignments in the design. The misalignments become mid-epic replanning. The replanning becomes delayed deliveries and accumulated technical debt. The compounding logic is merciless.

The right question is not "can we afford to spend time on clarifying?" but "can we afford not to?"

## Advanced Elicitation

Beyond the core Clarify tools, BMad includes **advanced elicitation** (`bmad-advanced-elicitation`) — an independent second-pass critique you can run on any draft, decision, or section, in any activity. It is for the moments when the standard questions have been answered but you suspect deeper assumptions are unexamined, or when a draft feels thin and you do not want to settle for the model's first answer.

Version 7 rebuilt it to work in a single turn. You name the target — "advanced elicitation on the scope section" — and the skill names the likely weak spots, then runs three independent critique lenses in parallel, each with fresh eyes: the strongest lens for the weakness it found, an unexpected wildcard, and either an open reconsideration (for a single decision) or a second critique lens (for a document). It returns one numbered list of proposed revisions, tagged by lens, together with the revised passages and the full findings. You accept all, cherry-pick by number, rerun, or reject.

The library holds 48 methods in six directions: what is *wrong*, what is *missing*, what the *premise* assumes, how it looks from the *other side*, how it plays out in the *future*, and how to *simplify*. You can ask for specific ones:

**Pre-mortem:** Assume the project failed a year from now. Why? Working backwards from an imagined failure surfaces risks that forward planning glosses over.

**Inversion:** Instead of asking "how do we succeed?" ask "how could we definitely fail?" Some failure modes reveal assumptions that the current plan implicitly makes but has not acknowledged.

**First principles and assumption audit:** Strip a requirement back to what is actually known, and list every assumption it rests on, sorted by evidence quality and impact if wrong. High-impact, low-evidence assumptions are the risks to validate before planning goes further.

**Red team, steelman, and stakeholder lens:** Attack the proposal as an adversary would, argue the strongest version of the option you rejected, or read the draft as a specific stakeholder — the security officer, the support team, the customer — would.

**Socratic questioning and subtraction:** Ask why each requirement matters until it connects to a fundamental user or business need, and ask what the plan would lose if a part were removed. Often a stated requirement turns out to be one proposed solution, not the actual need.

Teams can set default methods for their drafts through `bmad-customize`, so that, for example, every PRD gets a pre-mortem.

## When Clarify Reveals the Wrong Direction

One of the most valuable but uncomfortable outcomes of Clarify is discovering that the product concept needs significant revision before a PRD can be written. The PRFAQ is particularly likely to surface this: if the press release cannot be made compelling without three caveats and four sentences of context, the product concept may not be ready for development.

A concept that needs revision is not a failure of clarifying — it is its success. Discovering the wrong direction here costs hours. Discovering it while building costs epics. Discovering it in production costs customers.

When Clarify reveals that the direction needs revision, the appropriate response depends on the severity:

**Minor revision:** Update the brief or PRFAQ and move on to planning. The analysis has surfaced the gap and the revised concept addresses it.

**Significant revision:** Return to brainstorming or the forge with the new understanding. The PRFAQ was not wasted — it generated the insight that drove the revision. A new PRFAQ on the revised concept will be more robust.

**Fundamental rethinking:** The product concept has a structural problem that requires revisiting the original problem statement. This is rare but real. The appropriate response is to step back to the problem level — what problem were we trying to solve? — rather than continuing to refine a solution that solves the wrong problem.

The difficulty of Clarify is proportional to how much it needs to surface. An easy session with no significant surprises typically means the team already had strong validated knowledge. A difficult one with multiple surprises typically means the team was carrying significant unvalidated assumptions — and is now much better positioned to build the right thing.

## Research Depth and When It Matters

Research varies in appropriate depth depending on the team's existing knowledge.

For market research, depth matters most when the team is entering a new market or building for users they have not previously served. In a familiar market with well-understood user needs, research confirms rather than discovers — and a shallow pass may be sufficient. In an unfamiliar market, shallow research is actively dangerous: a false sense of confidence based on surface-level knowledge is worse than acknowledged ignorance.

Domain research depth matters most for regulated industries (healthcare, finance, legal, government) and for domains where terminology has specific technical meanings that differ from everyday usage. A healthcare product built without domain research will use everyday definitions of clinical terms that have precise regulatory meanings. The resulting product will be technically correct but practically unusable by clinicians.

Technical research depth matters most when the product depends on technology the team has not used in production at the required scale. A team that has deployed Quarkus with Keycloak in a pilot project does not need deep technical research on that stack. A team that has read about Quarkus but not deployed it in production does. The research question is not "does this technology exist?" but "does it work at our scale, with our constraints, in our deployment model?"

A practical rule: if anyone on the team can confidently answer the question "what are the three most common failure modes of this approach, and how do we mitigate them?", the research depth may be sufficient. If nobody can, it is not.

## Hand On a Clear Intent

Whatever Clarify produced, the next skill reads whatever you give it — so give it your settled conclusions, not a raw folder of notes. A clear intent states what must be true when the work is finished, what must stay unchanged, and what is out of scope, concisely enough that another person could plan from it without guessing.

Two utility skills help tighten documents before you hand them on. If a draft feels thin or unchallenged, run `bmad-advanced-elicitation` on it. If a reference document or legacy specification exceeds roughly 50,000 characters, run `bmad-shard-pro`: it either adds a navigable, line-numbered table of contents or splits the document losslessly into shards with a map, so later sessions read only the sections they need.

Then move on to planning (Chapter 6) — or, if the idea turned out to be one self-contained change, straight to `bmad-build` (Chapter 10).
