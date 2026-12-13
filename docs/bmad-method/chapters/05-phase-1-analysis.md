# Chapter 5: Phase 1 — Analysis (From Idea to Foundation)

Phase 1 is where you decide what to build before you decide how to build it. It is entirely optional — but skipping it without understanding what it costs is a different decision from skipping it knowingly. All five analysis tools are covered here — brainstorming, forge idea, research, product brief, and PRFAQ — along with when to use each, how to combine them, and the situations where skipping Phase 1 entirely is the right call.

## Why Analysis Exists

Phase 1 is the only entirely optional phase in BMad. You can install BMad, open a chat session, invoke `bmad-prd`, and start writing requirements immediately. Nothing stops you.

But doing so means your requirements are built on assumptions. You assume you know the market. You assume you understand the problem domain. You assume the technology you have in mind is the right choice. You assume users will care about the solution you're planning to build. Some of those assumptions will be right. Some will be subtly wrong. And the cost of a wrong assumption in a PRD is not just the assumption itself — it is everything built on top of it. A misunderstood user need in the requirements produces a misaligned feature in the architecture produces a wasted story in implementation.

Phase 1 exists to test your assumptions before they become requirements. Its tools are not about producing deliverables for their own sake — they are about finding out what you don't know before it costs you.

The four tools available in Phase 1 attack the problem from different angles. They can be used independently, sequentially, or in combination. None of them is mandatory. All of them add value when used appropriately.

---

## Brainstorming

**What it is:** A facilitated creative session using proven ideation techniques. The Analyst agent (Mary) acts as a structured thinking coach — drawing ideas out of you through exercises designed to push past the obvious and into useful territory.

The key distinction: Mary does not generate ideas for you. She facilitates the generation of ideas from you. This is a deliberate design choice. AI-generated ideas reflect the average of what the AI has seen before. Human-generated ideas, drawn out by structured facilitation, reflect your specific domain knowledge, your users' real problems, and your team's unique insights. The output is categorically different in usefulness.

**What it produces:** Not a feature list. Not a roadmap. Clarity — about the problem, the users, the constraints, the direction. The brainstorming report captures the ideas and the reasoning, and that reasoning becomes the raw material for everything that follows.

**When to use it:**

- Your problem domain is clear but you haven't converged on a solution direction
- You have a concept but want to explore alternatives before committing
- The team is stuck or lacks creative momentum
- You want to pressure-test an existing idea against alternatives you haven't considered

**Command:** `bmad-brainstorming`
**Output:** `brainstorming-report.md`

**How a session works:** Mary asks what you want to brainstorm about, then applies a technique from her library — SCAMPER, Reverse Brainstorming, Six Thinking Hats, Five Whys, and many more — to guide you through structured ideation. She applies the "Yes, and..." methodology, building on ideas rather than evaluating them prematurely. The goal is quantity and diversity before quality and selection. The most useful ideas typically emerge after the obvious ones have been exhausted.

---

---

## Forge Idea — Pressure-Testing Before Committing

**What it is:** A structured challenge workflow that pressure-tests a product idea until it either hardens into something worth building or breaks down cheaply — before any planning investment is made. Where brainstorming expands the idea space, Forge Idea collapses it: it puts the concept through a gauntlet of pointed questions designed to find the fatal flaws, the unexamined assumptions, and the gaps in the value proposition.

The metaphor is metallurgical: you apply heat to find out what survives. Ideas that survive the forge are stronger for it. Ideas that don't survive would have failed later, at much greater cost.

**When to use it:** You have a concept you believe in but have not subjected to hard scrutiny. You want to know whether the idea is worth a full PRFAQ challenge or whether it collapses under basic questioning. You are about to invest significant planning time and want a quick, honest reality-check first.

**Command:** `bmad-forge-idea`
**Output:** `forge-report.html` (written on every run) and, for ideas that survive, `forged-idea.md`

Every forge run produces `forge-report.html` — a structured record of the challenge, the questions asked, and how the idea held up. An idea that hardens additionally distills into `forged-idea.md`, a concise concept document that feeds directly into the downstream planning skills: `bmad-spec` (for Quick Flow tech specs), `bmad-prd`, or `bmad-prfaq`. An idea that dies cheaply leaves only the report — and the report documents exactly why, so the same weak concept does not resurface unexamined.

The Forge Idea workflow asks the questions that comfortable conversations avoid: What is the single most important thing this product must do? What happens if it does only that? Who specifically loses the most if this product doesn't exist? Why does it not exist already? What would have to be true for this to fail even if everything goes right?

A concept that survives these questions is ready for the PRFAQ or product brief. A concept that breaks down on question two has saved weeks of planning effort.

**Where it fits in the analysis sequence:**

```
Brainstorming → Forge Idea → PRFAQ → Product Brief → PRD
(expand) (stress-test) (defend) (document) (formalise)
```

Forge Idea is optional, like all Phase 1 workflows. Use it when the gap between "this feels like a good idea" and "I'm confident enough to write a PRFAQ" is too large to bridge directly.


## Research

**What it is:** Three focused research workflows that investigate different dimensions of your idea from three distinct angles — market, domain, and technical. Each stands alone; you run the ones relevant to your situation.

**Market Research** examines the competitive landscape and user reality. Are there existing solutions to the problem you're trying to solve? What do users love and hate about them? Where is the market heading? What gap exists that current solutions don't fill? Market research prevents the most expensive mistake in product development: building something that already exists and building it worse.

**Domain Research** builds subject-matter expertise. If you're entering a field you don't know well — healthcare, finance, logistics, legal — domain research surfaces the terminology, regulations, industry-specific constraints, and incumbent expectations that will shape your product. A product built without domain understanding typically fails not because the technology is wrong but because it doesn't fit the way the domain works.

**Technical Research** evaluates feasibility and options. Is the technology you're planning to use mature enough for your use case? What are the real trade-offs between the approaches you're considering? Are there alternatives you haven't evaluated? Technical research is valuable when your concept depends on technical capabilities that haven't been validated — not every technology that sounds plausible is production-ready at the scale and in the context you're planning.

**When to use it:**

- You're entering an unfamiliar market or domain
- Your concept depends on technical capabilities you haven't personally used at scale
- You suspect competitors exist but haven't mapped the landscape
- You need to validate regulatory or compliance constraints before committing to an approach

**Commands:** `bmad-market-research`, `bmad-domain-research`, `bmad-technical-research`

Each of these is a separate workflow that can be run independently. Mary conducts each research session through a series of structured questions, then produces a findings document. The findings feed directly into the product brief or PRD — they become the evidence base that makes requirements defensible rather than speculative.

---

## Product Brief

**What it is:** A guided discovery session that produces a concise executive summary of your product concept — vision, target audience, value proposition, and scope — in one or two pages.

The product brief is the gentler path into planning. It is appropriate when you already have conviction about your direction: you know the customer, you understand the problem, and you have a clear sense of what you want to build. The brief organises and sharpens that thinking into a structured format that feeds directly into PRD creation, reducing the re-explanation overhead and keeping the two documents aligned.

**What it captures:**

- The product vision — the one or two sentence articulation of what the product is and what it does
- The target audience — who it is for, described precisely enough to be useful (not "enterprises" but "mid-market SaaS companies with 50–500 employees managing customer relationships")
- The value proposition — what problem it solves that users cannot solve adequately today
- The scope — what is in and what is explicitly out
- Key assumptions — the beliefs the product is built on that have not yet been validated

**When to use it:**

- Your concept is relatively clear and you want to document it efficiently before the PRD
- You're confident in the direction and don't need your assumptions aggressively challenged
- You want a lightweight artefact to share with stakeholders for early alignment

**Command:** `bmad-product-brief`
**Output:** `product-brief.md`

The product brief is designed to be readable in five minutes by any stakeholder — technical or non-technical. It is the document you share when someone asks "what are we building?" before the PRD exists. When John (the PM agent) creates the PRD, he reads the product brief and uses it to reduce re-explanation and maintain alignment.

---

> **Warning:** A product brief organises existing confidence. A PRFAQ stress-tests it. If you are uncertain whether your product concept is sound, the PRFAQ is the right tool — not the brief. The brief produces a cleaner document; the PRFAQ produces harder questions.

## PRFAQ — Working Backwards

**What it is:** Amazon's Working Backwards methodology adapted as an interactive challenge. You write the press release announcing your finished product before a single line of code exists, then answer the hardest questions customers and stakeholders would ask. The AI acts as a relentless but constructive product coach.

**Why it's here:** The PRFAQ is the rigorous path into planning. It forces customer-first clarity by making you defend every claim. If you can't write a compelling press release, the product isn't ready. If your FAQ answers reveal gaps, those are gaps you'd discover much later — and much more expensively — during implementation.

The key insight behind Working Backwards is that it inverts the typical development order. Most teams start from a technology or a solution and reason forward to what the customer might want. Working Backwards starts from the customer experience and reasons backwards to what needs to be built. The discipline of writing the press release *before any design decisions are made* prevents the most common product failure: building something technically impressive that nobody wanted.

**The two parts of a PRFAQ:**

*The Press Release* — a one-page announcement written as if the product already exists and is being launched today. It answers five questions: What is the headline? Who is this for? What does it do? What problem did it solve that couldn't be solved before? Why does this solution work? Every weak answer is a signal — the product concept is not yet ready for requirements, because you cannot yet articulate it clearly enough to defend it.

*The FAQ* — the hard questions. Not the questions you are comfortable answering, but the ones a skeptical enterprise buyer, a cautious investor, or a frustrated existing customer would ask. What are the limitations? What does it not do? Why should I trust this? What happens when X fails? What is the migration path from my current solution? Every gap in your FAQ answers is a risk you would otherwise discover during implementation, launch, or — worst of all — post-launch.

**When to use it:** You want your concept stress-tested rather than documented. You are uncertain whether users will care. You want the discipline of reasoning from the customer outwards. You are building something novel where assumptions are high-risk.

**Command:** `bmad-prfaq`
**Output:** `prfaq-{project}.md`

The PRFAQ and the product brief serve the same purpose — grounding the PRD in a clear product concept — but at different levels of rigour. The product brief organises existing confidence; the PRFAQ pressure-tests it. When both are created, the PRFAQ typically supersedes the product brief as the primary input into PRD creation, because it contains more scrutinized and defensible thinking.

---

## Choosing Your Analysis Tools

The right combination of analysis tools depends on how much you know and how much risk you are carrying into the planning phase:

| Situation | Recommended tool |
|---|---|
| Vague idea, not sure where to start | Brainstorming |
| Have a concept but want a quick reality-check | Forge Idea |
| Entering an unfamiliar market or domain | Market Research + Domain Research |
| Concept depends on unvalidated technology | Technical Research |
| Clear concept, just need to document it efficiently | Product Brief |
| Want your concept stress-tested | PRFAQ |
| Want to explore alternatives before committing | Brainstorming → Research |
| Need to validate and document | Research → Product Brief or PRFAQ (feeds directly into PRD) |
| Starting a new project with complete confidence | Skip Phase 1, go straight to PRD |

The last row is not a trap. If you know the domain, have validated the need, and understand the competitive landscape, going straight to the PRD is the right choice. Phase 1 exists to build confidence and surface risk — if you already have confidence and have already assessed the risk, the phase has already done its job.

What is never right is skipping Phase 1 *without realising* you are carrying unvalidated assumptions into the PRD. `bmad-help` will not warn you about this — it cannot know what you don't know. This is the one place in the BMad workflow where human judgment about risk must lead.



## The Cost of Skipping Analysis

Skipping Phase 1 is easy to justify on the grounds of speed. Analysis takes time. Writing a product brief or running a PRFAQ challenge takes hours that could be spent coding. For a team under time pressure, this trade-off looks obvious.

The problem with this reasoning is that it assumes the hours spent in analysis are lost rather than invested. An hour spent in brainstorming that surfaces three alternative approaches, one of which is demonstrably better than the team's initial direction, does not cost an hour — it saves the days or weeks that the inferior approach would have wasted. An hour spent in a PRFAQ challenge that reveals a critical assumption about user behaviour does not cost an hour — it prevents the sprint spent building for the wrong user.

The cost of skipping analysis is not zero. It is deferred. The assumptions that were not examined in Phase 1 become gaps in the PRD. The gaps in the PRD become misalignments in the architecture. The misalignments in the architecture become mid-sprint course corrections. The course corrections become delayed deliveries and accumulated technical debt. The compounding logic is merciless.

The right question is not "can we afford to spend time on analysis?" but "can we afford not to?"

## Advanced Elicitation in the Analysis Phase

Beyond the core analysis tools, BMad includes **Advanced Elicitation** (`bmad-advanced-elicitation`) — a structured challenge capability that appears at decision points inside workflows and can also be invoked deliberately through Mary (the Analyst agent).

The mechanics are concrete: at a decision point, the LLM suggests **five elicitation methods relevant to the current context**. You pick one, or reshuffle for five different suggestions. Named methods in the library include Pre-mortem (assume the project failed — why?), Inversion (how could we guarantee failure?), Red Team vs Blue Team (attack and defend the proposal), and Constraint Removal (what would you do with the constraint gone?). Advanced elicitation is for situations where the standard discovery questions have been answered but the team suspects deeper assumptions are unexamined.

Advanced elicitation applies structured techniques from design thinking and requirements engineering to surface tacit knowledge — the things the team knows but has not articulated. Techniques include:

**Five Whys analysis on requirements:** For each core requirement, ask why it matters. Then ask why *that* matters. After five iterations, the requirement is usually connected to a fundamental business or user need that the surface-level requirement only partially addresses. This often reveals that the stated requirement is a proposed solution, not the actual need — and that better solutions exist.

**Assumption mapping:** List every assumption the product is built on, then categorise them by evidence quality and impact if wrong. High-impact, low-evidence assumptions are the risks that should be validated before Phase 2 begins.

**Analogical thinking:** What other products or systems have solved a similar problem? What can be learned from how those solutions worked — and how they failed? This prevents the team from repeating known mistakes in adjacent domains.

**Inversion:** Instead of asking "how do we succeed?" ask "how could we definitely fail?" Brainstorm every plausible failure mode. Some of these will reveal assumptions that the current plan implicitly makes but has not acknowledged.

These techniques are available through Mary via the brainstorming workflow. They are not separate commands — they are techniques Mary applies within the facilitated session when the standard questions have been exhausted.

## When Analysis Reveals the Wrong Direction

One of the most valuable but uncomfortable outcomes of Phase 1 is discovering that the product concept needs significant revision before a PRD can be written. The PRFAQ challenge is particularly likely to surface this: if the press release cannot be made compelling without three caveats and four sentences of context, the product concept may not be ready for development.

A concept that needs revision is not a failure of analysis — it is its success. Discovering the wrong direction in Phase 1 costs hours. Discovering it in Phase 4 costs sprints. Discovering it in production costs customers.

When Phase 1 reveals that the direction needs revision, the appropriate response depends on the severity:

**Minor revision:** Update the product brief or PRFAQ and proceed to Phase 2. The analysis has surfaced the gap and the revised concept addresses it.

**Significant revision:** Return to brainstorming with the new understanding. The PRFAQ was not wasted — it generated the insight that drove the revision. A new PRFAQ on the revised concept will be more robust.

**Fundamental rethinking:** The product concept has a structural problem that requires revisiting the original problem statement. This is rare but real. The appropriate response is to step back to the problem level — what problem were we trying to solve? — rather than continuing to refine a solution that solves the wrong problem.

The difficulty of the Phase 1 discovery process is proportional to how much it needs to surface. An easy Phase 1 with no significant surprises typically means the team already had strong validated knowledge. A difficult Phase 1 with multiple surprises typically means the team was carrying significant unvalidated assumptions — and is now much better positioned to build the right thing.

## Research Depth and When It Matters

The three research workflows (Market, Domain, Technical) vary in appropriate depth depending on the team's existing knowledge.

For market research, depth matters most when the team is entering a new market or building for users they have not previously served. In a familiar market with well-understood user needs, market research confirms rather than discovers — and a shallow pass may be sufficient. In an unfamiliar market, shallow market research is actively dangerous: a false sense of confidence based on surface-level knowledge is worse than acknowledged ignorance.

Domain research depth matters most for regulated industries (healthcare, finance, legal, government) and for domains where terminology has specific technical meanings that differ from everyday usage. A healthcare product built without domain research will use everyday definitions of clinical terms that have precise regulatory meanings. The resulting product will be technically correct but practically unusable by clinicians.

Technical research depth matters most when the product depends on technology the team has not used in production at the required scale. A team that has deployed Quarkus with Keycloak in a pilot project does not need deep technical research on that stack. A team that has read about Quarkus but not deployed it in production does. The research question is not "does this technology exist?" but "does it work at our scale, with our constraints, in our deployment model?"

A practical rule: if anyone on the team can confidently answer the question "what are the three most common failure modes of this approach, and how do we mitigate them?", the research depth may be sufficient. If nobody can, it is not.
