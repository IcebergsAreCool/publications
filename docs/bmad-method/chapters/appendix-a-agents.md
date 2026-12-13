# Appendix A: Quick Reference — Agents

Load any agent with its skill ID and describe what you want in plain language. Every agent can summarize its own scope when you ask what it can help with. Some agents also offer optional menu codes as shortcuts; the codes are a convenience, never a requirement.

## The BMad Agent

| Agent | Skill ID | How it helps |
|---|---|---|
| BMad, the BMad Agent | `bmad` | Advises across every installed module, recommends the next step from your project folder, runs `bmad setup`, `bmad status`, and migrations such as `bmad migrate method`, adds and removes modules, gives a tour, switches the active initiative, and routes to or runs skills on request |

Every installation includes it, as part of Core Tools. Invoke it as `/bmad`, `$bmad`, or by name, depending on your coding tool.

## BMad Method Agents

| Agent | Skill ID | Main activity | Menu codes | Core responsibilities |
|---|---|---|---|---|
| Mary, Business Analyst | `bmad-agent-analyst` | Clarify | `BRAINSTORM`, `RESEARCH`, `CONTEXT` | Explore ideas, research markets, domains, technologies, or codebases, write briefs, PRFAQs, and business cases, and set up project context |
| John, Product Manager | `bmad-agent-pm` | Plan | — | PRDs at program, initiative, and epic level, prototype plans, pitches, SRS specifications, and launch plans |
| Sofia, Product Owner | `bmad-agent-po` | Plan; Learn and adjust | `SPEC`, `TICKETS`, `REFINE`, `BOARD`, `VALIDATE`, `REPLAN`, `STORE` | Turn inputs into tickets, slice programs, initiatives, and epics into stories, track what is ready next, handle mid-flight changes, close epics, and sync with external trackers |
| Sally, UX Designer | `bmad-agent-ux-designer` | Plan | — | `DESIGN.md` and `EXPERIENCE.md`, trigger maps, brand kits, visual direction, website design, design-tool handoffs, and UX audits |
| Winston, System Architect | `bmad-agent-architect` | Plan | — | Architecture spine and epic technical designs, stack choices, build-versus-buy, migrations, security and production-readiness reviews, decision records, and postmortems |
| Amelia, Developer | `bmad-agent-dev` | Build and verify | `BUILD`, `UNATTENDED`, `REVIEW`, `WALKTHROUGH`, `TESTS`, `RETRO` | Build changes interactively or unattended, review code independently, walk through diffs, add end-to-end tests, and run epic retrospectives |

### What the Menu Codes Do

| Agent | Code | What it covers |
|---|---|---|
| Mary | `BRAINSTORM` | Guided brainstorming, through `bmad-brainstorming` |
| Mary | `RESEARCH` | Market, domain, technology, competitor, or user-voice research, or a decision matrix, through `bmad-deep-recon` |
| Mary | `CONTEXT` | Set up or refresh the repository's agent instructions, through `bmad-project-context` |
| Sofia | `SPEC` | Requirements from a PRD, brief, transcript, idea, or notes, turned into a ticket |
| Sofia | `TICKETS` | Start, write, or slice a program, initiative, or epic; refine an epic; plan or re-slice its stories |
| Sofia | `REFINE` | Write, review, or refine one ticket |
| Sofia | `BOARD` | Publish, start, move, assign, block, close, or drop tickets |
| Sofia | `VALIDATE` | Validate a ticket, a set of tickets, or a whole tree |
| Sofia | `REPLAN` | A mid-flight change: impact, stale work, re-slicing, or dropping |
| Sofia | `STORE` | Connect a tracker, or reconfigure or switch the ticket store |
| Amelia | `BUILD` | Build a story, bug fix, or change with you present; resume a build or give it another pass |
| Amelia | `UNATTENDED` | Build ready tickets with nobody watching, one run each; read and retry a blocked run |
| Amelia | `REVIEW` | Have agents review a built ticket, pull request, branch, or diff |
| Amelia | `WALKTHROUGH` | Walk through a change or unfamiliar code with you, block by block |
| Amelia | `TESTS` | API and end-to-end tests for features that already work, through `bmad-qa-generate-e2e-tests` |
| Amelia | `RETRO` | Judge a finished epic as a whole against its evidence, through `bmad-retrospective` |

### Facilitation Templates by Agent

Mary, John, Sally, and Winston also coach documents from the Method's 35 facilitation templates, through `bmad-facilitate`. Ask for a template by name or describe the document you need.

| Agent | Templates |
|---|---|
| Mary | `opportunity`, `experiment`, `prfaq`, `brief`, `business-case`, `narrative`, `charter`, `brd`, `trigger-map` (shared with Sally) |
| John | `experiment`, `prototype-plan`, `prd-program`, `prd`, `prd-epic`, `pitch`, `charter`, `srs`, `launch` |
| Sally | `trigger-map`, `brand-identity`, `design-direction`, `ux-system`, `ux-epic`, `ux-quick`, `website-design`, `ux-audit` |
| Winston | `arch-enterprise`, `arch-spine`, `arch-epic`, `solution-design`, `api-design`, `tech-evaluation`, `migration-plan`, `agent-readiness`, `production-readiness`, `decision-record`, `postmortem`, `security-review` |

## Optional Module Agents

| Agent | Module | Skill ID | How they help |
|---|---|---|---|
| Murat, Master Test Architect | Test Architect (TEA) | `bmad-tea` | Risk-based test design, test frameworks and CI, acceptance tests before coding, test review, NFR evidence audits, traceability and release gates, and evaluations of AI behaviour (Chapter 15) |
| Clio, Creative Director | Creative | `bmad-creative-agent-director` | Capture your voice, write talks, essays, and scripts, develop stories, characters, and worlds, build presentations, crack non-code problems, and run studio rooms (Chapter 16) |
| Nadia, Founder Advisor | Founder | `bmad-founder-agent-advisor` | Coach startups from idea to fundraise across seventeen business documents, run financial models, track customer evidence and investors, and host the investor Pitch Room (Chapter 20) |
| Smithy, Toolsmith | Toolsmith | `bmad-toolsmith` | Scaffold, author, review, optimize, migrate, and package BMad skills, agents, and modules (Chapter 13) |

### Clio's Cast

Clio's roster holds ten cast members who appear in her three studio rooms — the Creative Studio, the Midnight Salon, and the Critique Table — and in Party Mode:

| Cast member | Perspective |
|---|---|
| Carson | Pushes past the obvious first ideas |
| Dr. Quinn | Hunts root causes and contradictions |
| Maya | Tests real human habits and friction |
| Victor | Challenges category strategy |
| Sophia | Demands real narrative stakes |
| Caravaggio | Enforces three-second visual restraint |
| Leonardo | Sketches mechanisms from nature and craft |
| Dalí | Proposes surreal inversions |
| Pip | A blunt seven-year-old who asks "but why?" until the jargon disappears |
| Margaret | The practical client who decides whether the best surviving idea holds up in Thursday's stakeholder meeting |

## Game Dev Studio Agents (BMad v6.12 Only)

Game Dev Studio has not moved to version 7 yet; install it with `npx bmad-method@6 install` (Chapter 21).

| Agent | Role | How they help |
|---|---|---|
| Samus Shepard | Game Designer | Game brief, Game Design Document, narrative design |
| Cloud Dragonborn | Game Architect | Game architecture, engine-specific patterns for Unity, Unreal, Godot, and Roblox |
| Link Freeman | Game Developer | Implementation with a 60fps budget, sprint planning, stories, code review, retrospectives, and the full game-testing toolchain |
| Indie | Game Solo Dev | Quick prototypes, quick specs, and quick development for solo work and game jams |
| Paige | Tech Writer | Technical writing across all phases; Game Dev Studio still ships her, although the Method retired her |

## Retired Agents

These version 6 agents no longer exist in version 7. Their work moved to the agents and skills listed here.

| Version 6 agent | Where the work went |
|---|---|
| Scrum Master (`bmad-agent-sm`) | Sofia, who slices, sequences, and tracks the ticket tree |
| QA (`bmad-agent-qa`) | `bmad-qa-generate-e2e-tests` through Amelia's `TESTS`, and Murat in the TEA module |
| Quick Flow Solo Dev (`bmad-agent-quick-flow-solo-dev`) | `bmad-build`, which sizes the process to the change |
| Paige, Technical Writer (`bmad-agent-tech-writer`) | Retired in v6.11; documentation now runs through facilitation templates, `bmad-review`, and `bmad-project-context` (Chapter 17) |
| The Creative Intelligence Suite agents (Carson, Maya, Victor, Dr. Quinn, Sophia) | Clio's cast in the Creative module (Chapter 16) |
| The BMad Builder (BMB) agents | Smithy in the Toolsmith module (Chapter 13) |
