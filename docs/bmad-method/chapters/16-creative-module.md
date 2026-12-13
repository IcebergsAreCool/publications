# Chapter 16: The Creative Module — Clio and Structured Creativity

The Creative module extends BMad into writing, storytelling, presentations, and creative problem solving outside code. In version 7 it replaces the Creative Intelligence Suite of the first edition. The five separate agents have become one: Clio, the Creative Director. The classic cast now appears as voices in her studio rooms. This chapter explains what changed, why structured creativity beats unstructured ideation, how Clio protects your real voice, and where the module fits in a software project, including its most practical use there: presentations and stakeholder communication.

## From the Creative Intelligence Suite to Creative

Readers of the first edition will remember the Creative Intelligence Suite (CIS): Carson for brainstorming, Maya for design thinking, Victor for innovation strategy, Dr. Quinn for problem solving, Sophia for storytelling, and Caravaggio for presentations, still "coming soon". Version 7 retired CIS and rebuilt its purpose around a single agent:

| First edition (CIS) | Version 7 (Creative) |
|---|---|
| Six agents, each with its own skill and workflow | One agent, **Clio** (`bmad-creative-agent-director`), with a menu of capabilities and eight facilitation templates |
| Carson's brainstorming workflow | `bmad-brainstorming` in Core Tools, available to everyone (Chapter 5); Clio runs it for creative challenges |
| Maya, Victor, Dr. Quinn, Sophia as agents | The `design-thinking`, `innovation-play`, `problem-solve`, and `story` templates, coached by Clio |
| Caravaggio "coming soon" | The `presentation` and `talk-script` templates, plus slide critique and rehearsal |
| The Creative Squad team mode | Three studio rooms in party mode, with the classic cast and new voices such as Leonardo, Dalí, Pip, and Margaret |
| Documents in Markdown | Interactive HTML pages by default, backed by Markdown files |

The classic characters did not disappear. Clio's roster holds ten cast members — Carson, Dr. Quinn, Maya, Victor, Sophia, and Caravaggio, joined by Leonardo, Dalí, Pip, and Margaret — who appear in studio rooms and in short one-line cameos when a fresh angle would help. They are no longer separate agents you install and call one by one.

If old `cis` skills are still installed, `bmad setup` offers to remove them. A retired skill name is never reused.

---

## Why Structured Creativity?

Raw brainstorming — "let's just throw ideas around" — is notoriously unreliable. It produces a cluster of obvious ideas quickly, then stalls. It favors confident voices over careful thinkers, and it rarely challenges assumptions or looks at the problem from different angles.

Unstructured creativity is also not free creativity. When a team brainstorms without a framework, the ideas that emerge lean heavily toward what the loudest, most confident, or most senior people were already thinking. The quiet developer with the best idea stays quiet. The junior product manager with the insight that would have changed the direction keeps it back, because it feels too obvious or probably wrong.

Structured techniques work differently. They set an outside constraint that evens out participation: when the technique says "write down three ways to make the problem worse", everyone writes. Methods such as root-cause analysis, TRIZ contradictions, Blue Ocean value curves, and classic story structure have been refined over decades of design, strategy, and innovation practice. They push thinking into territory it would not reach on its own, and they produce ideas that are diverse, not just numerous.

This is why Clio is a facilitator, not a generator. An agent that generates ideas for you produces ideas shaped by its training — average ideas, by definition. An agent that guides you through a structured process produces ideas shaped by your knowledge of your domain, your audience, and your constraints. The structure draws out what you know; it does not replace it.

Version 7 adds a second reason, specific to writing. Anything published under your name should come from your own ideas and sound like you, not like a generic language model. Clio is built around that rule.

---

## Install and Setup

Creative is an optional module. Writers, speakers, and storytellers can install it in a dedicated writing or notes folder outside any software repository, or inside an existing project:

```bash
npx skills add bmad-code-org/BMAD-METHOD/skills/core-tools --skill '*'
npx skills add bmad-code-org/BMAD-METHOD/skills/creative --skill '*'
```

Then open your coding tool in that folder and run `bmad setup`. Setup shows its proposed settings in one summary, including:

- **Where to keep your creative record** — `creative/` in that folder by default.
- **An optional personal voice guide** — a path stored in `_bmad/custom/config.user.toml`. Leave it empty to use `creative/voice-bible.md`.

The studio rooms run on `bmad-party-mode`, which is included when you install Core Tools with `--skill '*'`. After a minimal install, add it before opening a room.

---

## The Creative Record

The creative record is what stops every new chat from resetting to generic defaults. Clio keeps it in the `creative/` folder and reads it at the start of every session:

| Files | What they hold |
|---|---|
| `creator.md` and `audience.md` | Who you are, your active projects, how hard Clio should push, and the skepticism your readers or listeners bring |
| `exemplars/` and `voice-bible.md` | Three to five untouched pieces you actually wrote or spoke, distilled into evidence-backed rules for how you open, transition, and pace sentences |
| `blacklist.md` | Your list of clichés and overused phrases, checked by a script before drafts are handed over |
| `canon.md`, `threads.md`, and `braindumps/` | Settled ground truth (recurring examples, named concepts, retired angles, or character and world rules for fiction), active project threads, and raw braindumps kept intact |

The record compounds. When you spot an off-voice phrase, a cheesy trope, or an angle you want retired for good, tell Clio. Instead of fixing it only in the chat, where the lesson disappears next session, she appends a dated rule to `voice-bible.md`, `blacklist.md`, or `canon.md`. Every later draft starts sharper. It is the same idea as recording a pitfall in `AGENTS.md` after an agent's mistake (Chapter 9), applied to writing.

---

## Working with Clio

Call Clio with `/bmad-creative-agent-director` in tools that support slash commands, or speak to her in plain English: "Clio, what can you help me with?"

```text
/bmad-creative-agent-director Interview me for a 15-minute conference talk on why small engineering teams ship faster, then weave an outline in my voice.
```

```text
Hey Clio, help me build the villain and setting rules for my sci-fi novella without slipping into generic tropes.
```

A few habits define how she works:

- **She reacts to the spark first.** She opens by naming the sharpest image, phrase, or tension you just gave her and why it is alive, then asks one focused question.
- **She adapts to your time.** In full coaching mode she interviews you and builds piece by piece. When you say "just write it", she asks at most three quick questions for facts only you know, then drafts around explicit `[GAP]` markers instead of inventing stories under your name.
- **She protects authorship.** Every claim, event, quote, name, or figure in a draft comes from what you said. Anything she proposes stays an option in the chat or a marked gap until you take it.
- **She brings in a guest when it helps.** When a fresh angle would unstick a draft, one of the cast drops in a single named line, and Clio carries on.
- **She shows the work.** Finished documents, decks, character sheets, and sketches come as self-contained HTML pages, backed by plain Markdown files on disk. Visual deliverables for you or your organization inherit the design system you configured in setup — for example, a brand kit built with Sally — while fiction and invented worlds keep their own look.

### Clio's Capabilities

You can ask in plain language or use a menu code:

| Area | Codes | What they do |
|---|---|---|
| **Documents** | `CREATE`, `UPDATE`, `VALIDATE` | Coach through one of the eight templates; revise when the angle or audience shifts; audit against the template without rewriting |
| **Voice and writing** | `BRAINDUMP`, `WEAVE`, `VOICE`, `DESLOP`, `PACKAGE`, `RETRO`, `INTAKE` | Capture raw thinking; weave it into a draft; build the voice bible; strip AI tells; craft titles and hooks; turn feedback into rules; file notes and exemplars |
| **Visuals and delivery** | `CRITIQUE`, `VISUAL`, `REHEARSE` | Three-second slide critique; diagrams, SVG, Mermaid, or editable Excalidraw sketches; timing and audience Q&A rehearsal |
| **Thinking** | `STUDIO`, `BRAINSTORM`, `FORGE`, `RESEARCH`, `REVIEW` | Open a studio room; run divergent ideation; pressure-test an idea; research the audience or sources; review a finished draft |

The last four hand off to Core Tools: `bmad-brainstorming`, `bmad-forge-idea`, `bmad-deep-recon`, and `bmad-review` (Chapter 5). Clio stays in her lane and uses the shared tools rather than duplicating them.

---

## Voice-Grounded Writing: Braindump First, Then Weave

Instead of describing your style with vague adjectives like "punchy" or "conversational", Clio builds a **voice bible** from three to five real pieces or talk transcripts. It quotes your real openings, transitions, and sentence rhythm, lists the filler words to keep and the ones to cut, and calculates your real speaking pace in words per minute when transcripts include durations.

Writing a talk, essay, or script then separates gathering raw thoughts from polishing prose:

1. **Braindump.** Clio interviews you one focused question at a time, or files an existing voice memo or transcript untouched in `creative/braindumps/`. Your exact phrasing, slang, and half-formed ideas stay intact.
2. **Outline approval.** Before any prose, she proposes three distinct opening hooks and a beat-by-beat outline tied to lines from your braindump. Spots where real proof is still missing are flagged with `[GAP]` questions. You approve the outline before drafting starts.
3. **Quote-or-Cut drafting.** She weaves the draft from your braindump phrasing and writes the opening hook last, once the body proves it. Any connecting sentence she had to add is visibly tagged `[INVENTED]`. If more than a quarter of the draft is `[INVENTED]`, she stops and asks for real material instead of padding.

The markers make review fast:

```text
We cut our deploy script from 900 lines down to 40, and incidents dropped overnight.
[INVENTED] That single change shifted how the whole team thought about tooling.
[GAP: Add the exact month this happened and the number of incidents before vs. after.]
```

Before she presents woven prose, revised drafts, titles, or spoken scripts, Clio runs automated checks. A cliché scan catches entries from your `blacklist.md`, stiff essay transitions, and punctuation that trips up a teleprompter read. A spoken runtime check estimates the real speaking time at your measured pace and warns when long sentences pile up without room to breathe.

---

## The Eight Creative Templates

Clio's documents run on `bmad-facilitate`, like every other BMad document (Chapter 5). Each template knows its sections, its stance, and its limits — including what it is *not* for:

| Template | For | Methods | Not for |
|---|---|---|---|
| `story` | Narrative, brand origin, documentary arc, case study, transformation story | 25 | A spoken script (`talk-script`) or a deck (`presentation`) |
| `character` | A fictional character for a story, game, or campaign, with a one-page sheet | 10 | A user persona for product work |
| `world` | A setting, its rules, factions, tensions, and aesthetic canon | 8 | Software architecture (Winston) |
| `talk-script` | A keynote, conference talk, podcast, or video explainer, timed to your real pace | 8 | A slide deck or a written essay |
| `presentation` | A narrative and visual slide deck given by a speaker | 8 | A startup investor pitch (Nadia, Chapter 20) |
| `problem-solve` | Root causes and contradiction-breaking solutions for hard non-code problems | 30 | Debugging code; startup business diagnostics |
| `design-thinking` | Human-centered design for services, workshops, physical products, and experiences | 30 | Software UI and product specs (Sally, John) |
| `innovation-play` | Strategic reframing for organizations: Blue Ocean, Three Horizons, S-curves, unbundling, scenarios | 20 | Fundraising, runway, cap tables (Nadia) |

The "Methods" column counts the techniques each template can draw on. `problem-solve`, for example, combines root-cause analysis, systems and constraints thinking, and TRIZ and biomimicry. It renders a map of causes and contradictions as its HTML view.

The boundaries matter in a software organization. App screens, interaction design, and corporate brand kits belong with Sally (Chapter 7). Startup fundraising and investor pitch decks belong with Nadia in the Founder module (Chapter 20). Debugging belongs with Amelia. Creative takes the human, narrative, and strategic problems that sit around the software.

---

## Studio Rooms

When a piece needs more than one perspective, Clio convenes one of three rooms in party mode (Chapter 12), with `STUDIO` or in plain language:

| Room | Cast and focus |
|---|---|
| **The Creative Studio** | Clio with Carson (pushes past the obvious first ideas), Dr. Quinn (hunts root causes and contradictions), Maya (tests real human habits and friction), Victor (challenges category strategy), Sophia (demands real narrative stakes), and Caravaggio (enforces three-second visual restraint). This room remembers insights across sessions. |
| **The Midnight Salon** | Clio with Carson, Leonardo (sketches mechanisms from nature and craft), Dalí (proposes surreal inversions), Sophia, Victor, Pip (a blunt seven-year-old who asks "but why?" until the jargon disappears), and Margaret (the practical client who decides whether the best surviving idea holds up on Thursday). |
| **The Critique Table** | A tight pre-ship review led by Clio with Sophia, Caravaggio, Dr. Quinn, Pip, and Margaret, focused strictly on concrete lines or slides to cut or sharpen. |

The Midnight Salon is the room for wild divergence that still has to survive a reality check. The Critique Table is the room to open the day before a talk.

```text
Hey Clio, open The Critique Table on my keynote draft and cut anything that drags or sounds generic.
```

---

## Creative in a Software Project

Creative is not a parallel track to the Method. It enriches specific moments in it:

| Activity | Creative's contribution | How it connects |
|---|---|---|
| **Clarify** | `innovation-play` | Reframe an internal platform or service strategy before committing to a product direction |
| **Clarify** | `design-thinking` | Ground a non-software part of the initiative — an onboarding workshop, a support process — in real human friction |
| **Plan** | `story` | Turn the initiative's purpose into a narrative that stakeholders remember, before the PRD's numbers take over |
| **Build and verify** | `problem-solve` | Diagnose a stubborn organizational or process problem that no code change will fix |
| **Learn and adjust** | `story`, `talk-script` | Turn a finished epic or an incident's lessons into a case study or a talk |
| **Any time** | `presentation`, `CRITIQUE`, `REHEARSE` | Proposals, demos, steering committees, conference talks |

For brainstorming inside the Method — product ideas, names, options — use `bmad-brainstorming` directly or through Mary (Chapter 5). Reach for Clio when the output is a narrative, a talk, a deck, or a human-centered design for something that is not software.

---

## Presentations and Stakeholder Communication

Software projects create a constant need for persuasive communication outside the normal technical workflow. You pitch a new product direction to leadership. You present an architecture proposal to a skeptical steering committee, explain technical debt to people who do not read code, narrate a demo, or give a conference talk about what you built and why.

The first edition used a two-agent workaround for this: Victor structured the argument, then Sophia crafted the narrative. Version 7 gives the job to Clio's `presentation` template, and the template keeps the same discipline: get the argument right, then tell the story well. Its sections run in this order:

| Section | What it settles |
|---|---|
| **Room and promise** | Who is in the room, what they care about, and what they will be able to do or decide afterwards |
| **Hook** | The opening that earns attention — specific, vivid, from this project |
| **Tension or problem** | The cost of the status quo, framed from the audience's side, not the author's |
| **Turn or insight** | The moment the problem is seen differently |
| **Mechanism** | How the proposal works, with the alternatives acknowledged |
| **Proof or cases** | Evidence: data, decision records, benchmarks, a team that did this |
| **Contrast or stakes** | What changes if the audience acts, and what happens if it waits |
| **Audience shift** | The concrete ask and the belief the audience leaves with |

The result is an HTML slide deck with keyboard navigation, speaker notes, and a print view. Before you give it, `CRITIQUE` checks each slide against the three-second test: can someone grasp the point in three seconds? It also checks the eye path and cuts walls of text. `REHEARSE` checks the spoken timing, then plays a skeptical audience in a question-and-answer round and debriefs where the pushback hit hardest.

### Practical Example: Architecture Proposal to Leadership

Suppose the user management service has grown into a deployment bottleneck for the teams around it, and you want approval to extract three modules. You start with a braindump: what the teams suffer, what you propose, what leadership fears.

Clio's authorship rule shapes the session from the start. You say "deploy coupling costs us a lot", and she asks for the number. You give her what the records show — 48 blocked engineer-hours a month, 14 days in the last quarter that the reporting team spent waiting for deploy windows. Anything you cannot back up yet stays a `[GAP]` in the outline, not an invented figure on a slide.

By the end of the session you have:

- **Room and promise:** the CTO's concern is delivery risk, not architecture purity, so the proposal is framed as risk reduction.
- **Hook:** "In the last quarter, our reporting team spent 14 days waiting for deploy windows. Here is what one of those days looked like."
- **Mechanism:** a strangler-fig extraction — old and new running in parallel, no big bang — with the rejected rewrite option shown and the reason it was rejected, taken from Winston's decision record.
- **Proof:** the blocked-hours figure, and the decision record's consequences section.
- **Audience shift:** approval for a six-week first extraction, with a named owner, and a closing image: a reporting engineer deploying a fix at three on a Friday afternoon without emailing anyone.

The Critique Table then cuts two slides that restate the problem, and Caravaggio replaces a bullet list with a before-and-after deployment diagram. The resulting presentation is not an architecture document with bullet points. It is a specific argument, told as a story, aimed at this audience's real concerns, and it ends with a clear and achievable ask.

---

## Design Thinking Beyond the Screen

Design thinking is widely discussed but inconsistently applied, because its steps look simple and take discipline to do well. Clio's `design-thinking` template moves through human context, empathy and friction, a "how might we" reframe, concepts from the unusual end of the idea list, a tangible prototype, and a real-world test. It pushes back on the common failures:

- **Skipping empathy.** Teams define the problem from what they already believe and produce a well-argued solution to the wrong problem. The template asks which observed behaviors support the framing.
- **Premature convergence.** Teams prototype the first plausible idea. The template insists on concepts from the tail, not just the obvious first cluster.
- **Prototype avoidance.** Teams write documents that describe prototypes. Documents cannot be tested with people; the template asks for something tangible.
- **Testing for approval.** "Do you like this?" produces polite answers. "Show me how you would do this" produces evidence.

The challenge comes from the process, not from a colleague. That matters in organizations where seniority discourages junior people from questioning a premature decision.

Remember the boundary: this template is for services, workshops, physical products, and experiences. The admin console's screens belong with Sally, whose UX documents feed the build directly.

---

## Innovation Plays for Internal Platforms

The `innovation-play` frameworks are most obviously applicable to products in a market, but they work equally well for internal platforms, where the "market" is the organization and the "customers" are other teams. The template starts with the status quo and the *non-consumers*: the teams that could use your platform but do not. It then builds an ERRC grid — what to eliminate, reduce, raise, and create — before looking at strategic leverage, bets across time horizons, and asymmetric risks.

Applied to the user management service, the non-consumer question is revealing. Which internal applications still manage their own users, and why? Often the answer is not "they need features we lack" but "onboarding to our service takes three weeks of tickets". That reframes the strategy from adding capabilities to removing friction, and it turns into a very different initiative for John to plan.

---

## Story Structure for Technical Communication

The `story` template has an application that its name hides: technical communication. Technical writing often fails not because the content is wrong but because the structure is. A document in logical order — context, design, implementation, testing — follows the author's journey. A document in narrative order — the problem, what was tried, the insight, the solution, the consequences — follows the reader's. Readers understand the second better because it keeps the causes and the reasoning, not just the sequence.

Use it for the case study after an epic, the internal blog post that explains why the team moved identity to Keycloak, or the talk at the next engineering all-hands. Keep the boundaries in mind, though. A postmortem is Winston's job, with its own blameless, timeline-first structure (Chapter 14). Reference documentation and READMEs are covered in Chapter 17. The story comes afterwards, when the facts are settled and the lesson deserves a wider audience.

---

## Beyond the Basic Techniques

When the usual methods are exhausted, a few further moves are worth asking Clio, or the Midnight Salon, to run:

- **Constraint relaxation and tightening.** Name the constraints shaping the solution — budget, timeline, technology, regulation — and relax or tighten each in turn. What would you build with unlimited budget? With half the time? The answers show which constraints really limit you and which are only assumed.
- **Forced perspective rotation.** How would a startup with no legacy approach this? A regulator trying to prevent misuse? Each perspective surfaces assumptions that stay invisible from inside one.
- **Temporal displacement.** How would this be solved with the technology of 1995? Of 2040? The first often reveals a simpler approach hidden under complexity; the second shows where the solution is heading.
- **Journey archaeology.** Trace the user's path from the first moment they feel the problem to the moment they reach their goal, including everything that happens outside your product. Where do they go when your product fails? Adjacent opportunities and failure modes show up there.

---

## Tailoring Clio

Clio is customized like every other BMad agent (Chapter 13). Ask `bmad-customize` in plain language to:

- switch from HTML pages to plain Markdown and diagrams;
- change the visual style;
- change how Clio uses your voice guide, or point it at a voice guide you maintain elsewhere;
- add a menu item of your own — menu items merge by code, so a new code adds an item and an existing code replaces one.

A team that writes many conference talks might add its house style guide as a persistent fact, so every talk script starts from it. A single author might do nothing at all except feed the creative record. That record, more than any setting, is what makes Clio sound like you.
