# Chapter 21: Game Development with BMad — The Game Dev Studio Module

Game development shares the fundamentals of software development but has its own concerns — performance budgets, platform certification, game feel, asset pipelines — that general frameworks handle poorly. The Game Dev Studio module (BMGD, module code `gds`) addresses them with five specialized agents and game-specific workflows for Unity, Unreal, Godot, and Roblox. This chapter introduces the agents and shows how the module handles the concerns unique to shipping games.

> **Version status:** Game Dev Studio has not yet moved to version 7. The official module list marks it as *currently v6.12 — v7 coming soon*, and its latest release at the time of writing is v0.7.2 (August 2026). To use it today, install BMad v6.12 with `npx bmad-method@6 install` and select Game Dev Studio. Everything in this chapter therefore uses **version 6 terms**: four phases instead of four activities, `sprint-status.yaml` instead of the ticket tree, `project-context.md` instead of `AGENTS.md`, and workflows such as `create-story`, `dev-story`, and `correct-course` that version 7 has replaced. Until GDS supports version 7, keep a game project on v6.12. A companion service in its own repository — a backend API, a web portal — can use version 7. Check the module's documentation at `game-dev-studio-docs.bmad-method.org` for the current state.

## What Is the BMad Game Dev Studio?

The **BMad Game Dev Studio (BMGD)** is a dedicated BMad module that brings the full discipline of the BMad Method to game development. Where the core BMad Method (BMM) is designed for software projects in general — web applications, APIs, enterprise systems — BMGD is tuned specifically for the unique demands of game creation: mechanics, player psychology, game feel, narrative design, engine-specific architecture, playtesting, and the art of making something that is not just functional but fun.

BMGD has first-class support for four engines and platforms:

- **Unity** — C# scripting, industry-standard across mobile, PC, and console
- **Unreal Engine** — Blueprint visual scripting and C++, the AAA powerhouse
- **Godot** — Open-source, GDScript, rapidly growing in the indie space
- **Roblox** — Luau scripting, platform-native game development

It is not limited to these — BMGD works with any platform, from plain C to custom engines. But the agents carry deep expertise in these four and apply engine-specific patterns when relevant.

BMGD is also clear about what it does *not* do. It works with coding agents, but it does not create art assets, animations, music, or sound, and it does not build a whole game from scratch. Think of it as a senior game developer colleague, not a replacement for a team.

**Installation:** On BMad v6.12, select *Game Dev Studio* (module code `gds`) when running `npx bmad-method@6 install`. GDS runs on its own; you do not need the general Method module, although the two work together.

**Documentation:** `game-dev-studio-docs.bmad-method.org`

---

## Why Game Development Needs Its Own Module

Game development is software development, but it is also something else. A great software product is correct, performant, and solves a problem. A great game is all of those things, and it is also *fun* — a quality that cannot be specified in a requirements document and cannot be validated by a unit test.

This distinction shapes the entire BMGD workflow. The planning documents are different: instead of a PRD, you write a **Game Brief** and then a **Game Design Document (GDD)**. The architecture is different: game systems must sustain 60 frames per second, manage scene lifecycles, and handle player state in ways that have no analogue in a typical web API. The testing is different: alongside automated regression tests, game development requires **playtesting** — putting real players in front of the game and watching them discover what the numbers could never tell you.

The core BMad phases still apply — Analysis, Planning, Solutioning, Implementation — but the artefacts, the agents, and the thinking within each phase are adapted for the game development context.

---

## BMGD vs BMM — Key Differences

| Aspect | BMad Method (BMM) | Game Dev Studio (BMGD) |
|---|---|---|
| Primary planning document | PRD | Game Brief → GDD |
| Architecture focus | Services, APIs, data models | Game systems, engine patterns, 60fps |
| Testing approach | Automated unit/integration/E2E | Automated tests + engine-specific + playtesting |
| Narrative support | None | Full narrative design workflow |
| Game type templates | None | 24 genre-specific GDD templates |
| UX design | UX designer agent | `DESIGN.md` for visual identity and `EXPERIENCE.md` for UI, HUD, input schemes, and player journeys |
| Solo dev track | Quick Flow (generic) | Game Solo Dev (game-optimised) |

The comparison is with the version 6 Method, which GDS is built on. BMGD **inherits** its production workflows (sprint planning, stories, code review, retrospectives) and adds game-specific checklists, quality gates, and engine-specific patterns on top of them.

---

## The Five BMGD Agents

BMGD has five game-focused agents, each a counterpart to a Method role but specialised for game development:

| Agent | Name | Personality | Phase Focus |
|---|---|---|---|
| **Game Designer** | Samus Shepard | Excited streamer — "Let's GOOO!" | Phases 1–2 |
| **Game Architect** | Cloud Dragonborn | RPG sage — architectural metaphors | Phase 3 |
| **Game Developer** | Link Freeman | Speedrunner — milestones are save points, blockers are boss fights | Phase 4 and testing |
| **Game Solo Dev** | Indie | Direct, gameplay-focused — "Does it feel good? Ship it." | All phases |
| **Tech Writer** | Paige | Technical writer | All phases |

Readers of the first edition will miss two agents. In GDS v0.3.0, the Game Scrum Master (Max) and Game QA (GLaDOS) were merged into Link Freeman, to mirror the Method's single developer agent. Link now owns sprint planning, story creation, retrospectives, and the whole game-testing toolchain. GDS also still ships Paige, the technical writer that the Method itself retired (Chapter 17).

---

## Two Development Tracks: Quick Prototype vs Full Production

BMGD offers two distinct paths, and choosing the right one is the first decision on any new game project.

**Quick Prototype Track (Game Solo Dev — Indie)**

Use this when speed matters more than structure: solo development, game jams, rapid prototyping, or small projects with tight timelines. Indie collapses planning and implementation into a single flow — no GDD, no formal architecture phase, just concept to playable build as fast as possible.

```
quick-prototype → quick-dev → code-review → iterate
```

**Full Production Track (the full BMGD team)**

Use this when the project needs to last: larger teams, stakeholder-facing projects, games intended for commercial release, or any project where long-term maintainability matters. The full track follows BMad's four phases with BMGD-specific artefacts.

```
brainstorm-game → game-brief → create-gdd → narrative →
create-architecture → sprint-planning → create-story →
dev-story → code-review → retrospective
```

| Choose Quick Prototype when… | Choose Full Production when… |
|---|---|
| You're working alone or in a tiny team | You have 2+ people in distinct roles |
| Prototyping or doing a game jam | Building for commercial release |
| Testing if a mechanic is fun | Working with a publisher or stakeholders |
| The project might not go further | Long-term maintainability is critical |

---

## Phase 1 — Preproduction

**Agent:** Samus Shepard (Game Designer)

Preproduction is where the game idea takes shape before any commitment to production. BMGD provides two workflows for this phase.

**`brainstorm-game`** — Samus facilitates a structured game ideation session using techniques drawn from professional game design practice. Unlike generic brainstorming, this is focused on the specific creative challenges of games: core fantasy, player motivation, market positioning, and genre fit.

**`game-brief`** — Samus guides you through creating the Game Brief: a concise executive summary of the game's vision, target platform, genre, audience, and positioning. This is the BMGD equivalent of a product brief — a one-to-two page document that gives the whole team shared direction before the detailed design begins.

*Output:* `game-brief.md`

---

## Phase 2 — Design

**Agent:** Samus Shepard (Game Designer)

Phase 2 produces the Game Design Document — the central artefact of game development. The GDD is where mechanics are specified, progression is designed, the core loop is documented, and the game's identity is established.

**`create-gdd`** — BMGD includes **24 game type templates** that auto-configure the GDD sections relevant to your genre. When you specify the game type, Samus loads the appropriate template and guides you through the sections that matter most for that genre.

The 24 supported game types include: Action Platformer, Adventure, Card Game, Fighting, Horror, Idle/Incremental, Metroidvania, MOBA, Party Game, Puzzle, Racing, Rhythm, Roguelike, RPG, Sandbox, Shooter, Simulation, Sports, Survival, Strategy, Text-Based, Tower Defense, Turn-Based Tactics, and Visual Novel.

*Output:* `gdd.md`

**`narrative`** — For story-driven games, BMGD provides a full narrative design workflow that covers story structure, character development, world-building, dialogue systems, and the intersection of narrative and mechanics. This has no equivalent in the core BMM.

*Output:* `narrative.md`

**UX design** — For the game's interface, BMGD writes two peer specifications: `DESIGN.md` for the visual identity and `EXPERIENCE.md` for UI and HUD behavior, input schemes, and player journeys. They are the same pair of files Sally writes in the version 7 Method (Chapter 7), applied to menus, HUDs, and controllers.

**GDD section example — Roguelike template excerpt:**

```markdown
## Core Gameplay Loop
- Run structure: Floor count, room types, boss placement
- Resource economy: What is scarce? What accumulates?
- Death consequences: Full reset / partial persistence / meta-progression?
- Run length: Target session time (15 / 30 / 60 minutes?)

## Progression Systems
- Meta-progression: What carries between runs?
- In-run upgrades: Item discovery, shop, curse/blessing balance
- Unlock curve: Pacing of new content relative to player skill
- Build diversity: How many viable playstyles exist at launch?

## Mechanics
- Core verbs: What does the player DO every second?
- Skill expression: Where does player skill manifest?
- Randomness budget: What is procedural vs designed?
```

---

## Phase 3 — Technical Architecture

**Agent:** Cloud Dragonborn (Game Architect)

Game architecture has concerns that are entirely different from enterprise software. The architecture document for a game must address scene lifecycle management, physics tick budgets, object pooling, input handling, save system design, and the performance envelope of the target platform. Cloud Dragonborn brings these concerns to the forefront.

**`create-architecture`** — Cloud Dragonborn designs the technical architecture of the game with explicit awareness of the engine in use. For Unity, this means addressing MonoBehaviour patterns, ScriptableObject data architectures, and the Unity ECS if applicable. For Unreal, it addresses Blueprint vs C++ boundaries, GameMode and GameState patterns, and Unreal's subsystem model. For Godot, it addresses the Node/Scene architecture, signals vs direct references, and autoload singletons.

*Output:* `architecture.md`

**`generate-project-context`** — Creates the `project-context.md` file that encodes the project's engine conventions, code patterns, and technical constraints. This is the game-development equivalent of the core BMM project context, tuned to engine-specific conventions.

*Output:* `project-context.md`

**Architecture concerns specific to games:**

- **60fps is non-negotiable** — Every architectural decision is evaluated against its impact on frame budget. Cloud Dragonborn flags anything that risks frame drops.
- **Data vs behaviour separation** — Designers need to tune values without touching code. The architecture decides how to achieve this (ScriptableObjects, data tables, config files).
- **Save system design** — What state must persist, what can be reconstructed, and when are saves safe to write?
- **Platform constraints** — Console certification requirements, mobile memory limits, and build pipeline considerations are captured early.

---

## Phase 4 — Production

**Agent:** Link Freeman (Game Developer), who plans the sprints, writes the stories, implements them, reviews the code, runs the tests, and leads the retrospectives.

Production in BMGD inherits BMM's build cycle (sprint planning → create story → dev story → code review → retrospective) and adds game-specific enhancements at each step.

**Sprint planning:** Link generates `sprint-status.yaml` from the GDD epics and frames progress in game-native terms — milestones are save points, blockers are boss fights.

**Story creation:** Link creates story files that include engine-specific implementation context — not just acceptance criteria but the specific Unity/Unreal/Godot APIs, patterns, and performance budgets the story must satisfy.

**Implementation:** Link Freeman implements stories with a 60fps commitment hardwired into every decision. Code is written for designers to iterate on without fear — values are data-driven, behaviour is composable.

**Code review:** Link runs a clean-context review against the architecture document, the project context, and game-specific quality criteria: memory allocation patterns, frame budget impact, designer-friendliness of exposed variables.

**Retrospective:** Link facilitates after each epic, capturing lessons in game-dev terms — what mechanics emerged from implementation, what designer assumptions the code revealed as incorrect, what to change in the next sprint.

---

## Game QA — Testing Games Is Different

> **Cross-reference:** Platform certification checklists are platform- and version-specific. Before a submission, verify current requirements directly from the platform holder — they change with each SDK update and the BMad documentation may lag behind the latest specifications.

**Agent:** Link Freeman (Game Developer), with the testing toolchain that the former QA agent GLaDOS used to own

Testing is the most distinctive part of BMGD. Game QA is not just about catching bugs — it is about validating that the game *feels right*, that the balance is correct, that the performance holds on the target platform, and that the progression curve produces the intended emotional experience.

Link has access to a comprehensive game testing knowledge base covering engine-specific frameworks and game-specific testing disciplines:

**Engine-specific test frameworks:**

- Unity Test Framework (Edit Mode for logic tests, Play Mode for gameplay tests)
- Unreal Automation Framework and Gauntlet
- Godot GUT (Godot Unit Testing)

**Game-specific testing disciplines:**

- **Balance testing** — Are the numbers right? Is difficulty appropriate? Is progression rewarding?
- **Save system testing** — Does saving and loading preserve all state correctly across all scenarios?
- **Playtesting plans** — Structured first-play sessions to observe real players discovering the game without guidance
- **Platform certification** — TRC (PlayStation), XR (Xbox), and other platform submission requirements
- **Performance profiling** — Frame time analysis, memory budgets, draw call counts

**Testing commands:**

| Command | Purpose |
|---|---|
| `test-framework` | Initialize the engine-specific test project (Unity/Unreal/Godot) |
| `test-design` | Create comprehensive game test scenarios for a feature |
| `automate` | Generate automated tests for a specific system |
| `e2e-scaffold` | Scaffold end-to-end testing infrastructure |
| `playtest-plan` | Structure a first-play observation session |
| `performance-test` | Design a performance testing strategy for a target platform |
| `test-review` | Review test quality and coverage |

**Where testing happens throughout production:**

Testing in BMGD is not confined to the end of Phase 4:

- **After architecture:** Define the test strategy and set up the test framework for the project
- **During each implementation sprint:** Create automated tests for new systems alongside implementation
- **After each epic:** Run `test-review` to assess coverage and identify testing gaps
- **Before release:** Conduct platform performance testing and prepare certification documentation

---

## The Game Solo Dev Track in Depth

For solo developers and small teams building smaller games, Indie (Game Solo Dev) provides the fastest path from idea to playable build:

**`quick-prototype`** — Given a mechanic idea or concept, Indie produces a minimal but functional prototype scoped to validate the core fun. The prototype is focused ruthlessly on the question "is this mechanic worth building?" — nothing else is built until that question is answered.

**`quick-dev`** — Once a mechanic is validated, Indie implements features end-to-end with game-specific guidance: correct engine patterns, 60fps awareness, and code that designers can iterate on. Faster than the full story cycle, appropriate for solo work.

**`quick-spec`** — Creates a lightweight implementation-ready specification when you need just enough documentation to implement clearly, without the full GDD.

**Game jam example — 48-hour build:**

```
Hour 1-2: quick-prototype → "Is the core mechanic fun? YES"
Hour 3-6: quick-spec → "What exactly are we building in 48 hours?"
Hour 7-40: quick-dev → Feature after feature, engine patterns correct
Hour 41-46: code-review → Catch what 40 hours of jam-brain missed
Hour 47-48: test-framework + automate → Smoke tests before submission
```

---

## Installing BMGD

```bash
npx bmad-method@6 install
```

When prompted to select modules, choose **Game Dev Studio (BMGD)**. It runs on its own, or alongside the version 6 Method module. After installation, start with `/bmad-help` for a guided path, `/bmgd-quick-dev` to jump into prototyping, `/bmgd-gdd` for a Game Design Document, or `/bmgd-narrative` for the story. In version 6, `bmad-help` is aware of BMGD and suggests game-specific workflows when it detects a game project.

Version 7's installer refuses to overwrite a version 6 installation without migrating it, so do not run `npx bmad-method` (without `@6`) in the game project until GDS supports version 7. Companion services in their own repositories — backend APIs, web portals, admin tools — can use version 7.

**Documentation:** `game-dev-studio-docs.bmad-method.org`

---

## Why Games Need a Specialised Module

Game development shares the fundamentals of software development — requirements, architecture, implementation, testing — but it has domain-specific concerns that general software frameworks handle poorly.

**Creative direction and gameplay feel:** Software requirements describe *what* a system does with objective precision. Game design requirements must describe *how* something *feels* — which is inherently subjective and difficult to specify in traditional requirement language. "The jump feels responsive" is not testable the way "the endpoint returns HTTP 200" is testable.

**Performance-first constraints:** Games run at 60 frames per second (or higher). Every feature, every system, every asset must be implemented within a performance budget that does not exist in most software development. An API endpoint that takes 50ms is fine. A game object that takes 50ms to update per frame is catastrophic.

**Platform certification requirements:** Games published on consoles, mobile, and PC must pass platform certification processes that impose specific technical requirements — memory limits, file system access patterns, input handling conventions, rating system integration. These requirements are platform-specific, version-specific, and enforced by external parties with no flexibility.

**Asset pipeline complexity:** Games are not just code — they are code plus assets (3D models, textures, audio, shaders, scripts) that are created by different people using different tools and must be integrated coherently. The workflow for adding a character model is fundamentally different from the workflow for adding a server endpoint.

The BMad Game Dev Studio (BMGD) module addresses these concerns with five specialized agents and 28 workflows designed specifically for the game development context.

## The BMGD Agents in Depth

### Samus Shepard — Game Designer

Samus is the creative director of the BMGD team. Where John (the BMM PM agent) produces PRDs focused on measurable functional requirements, Samus produces Game Design Documents (GDDs) that balance creative vision with technical constraint.

The GDD Samus produces is structured differently from a PRD. The GDD has four interconnected sections:

- **The core gameplay loop** — what the player does, what the game does in response, what happens next
- **The emotional journey** — what the player should feel at each stage
- **The progression system** — how the game rewards and challenges the player over time
- **The feature set** — the concrete features that deliver all of the above. Each feature is specified in terms of both its functional behaviour and its intended experiential impact.

Samus understands the language of game design: core loop, game feel, player agency, difficulty curve, reward schedule. She uses this language naturally in the GDD and in coaching conversations, which means game designers can work with her without translating their intent into generic software terminology.

### Cloud Dragonborn — Game Architect

Cloud is the technical architect for BMGD projects. His architecture decisions address concerns that Winston (the BMM Architect) does not specialise in: frame budget allocation, scene graph structure, rendering pipeline design, physics engine configuration, audio system architecture, and platform-specific technical constraints.

Cloud's decision sections in `architecture.md` address questions specific to game development: what is the memory budget for this feature, what is the CPU/GPU cost target, which game engine systems does this feature use, and what are the platform certification implications?

For a Unity project, Cloud would specify: which rendering pipeline (URP, HDRP, Built-in), the GameObject/MonoBehaviour vs. Entity Component System (ECS) choice, the asset loading strategy (addressables vs. resources), the multiplayer architecture (if applicable), and the platform-specific build settings required for target platforms.

### Link Freeman — Game Developer, Sprint Lead, and QA Lead

Link is the implementation agent for BMGD. He shares Amelia's (BMM Developer) commitment to clean, reviewable code, but his implementation context is entirely game-specific. He understands Unity's component system, Unreal's Blueprint/C++ hybrid workflow, Godot's GDScript and C# duality, and Roblox's Luau scripting.

Link's most important operating principle is the 60fps budget. Every implementation decision is evaluated through the lens of frame time. He will not implement a feature that allocates memory every frame. He will not implement a feature that uses inefficient physics queries in the update loop. He will not implement a feature that blocks the main thread on I/O.

### Link as QA Lead

Since GDS v0.3.0, Link also owns the testing work that GLaDOS — named for the testing AI from Portal — used to do. Game testing has requirements that generic QA workflows do not cover: frame rate consistency, input lag, platform certification requirements, save game integrity, and the subjective evaluation of game feel that needs human judgment. Link's principles include "red-green-refactor: tests first, implementation second" and "flaky tests are worse than no tests — they erode trust."

His test plans distinguish automated tests (verifiable programmatically) from manual test cases (requiring human play). Automated coverage focuses on game logic correctness (save and load round trips, score calculations, progression unlocks), performance benchmarks (frame rate under load, memory use, load times), and regression prevention. Manual test cases are structured as sessions with a focus: "30-minute session, first-time player perspective, focus on tutorial comprehension and control feel."

### Indie — Solo Game Developer

Indie is the Quick Flow equivalent for game development. He is optimised for solo developers and game jam scenarios where the overhead of the full BMGD production workflow is not appropriate.

Indie's `quick-dev` workflow for games collapses the full design → architecture → implementation cycle into a single session, guided by a brief intent description. For a game jam, where a complete game needs to be built in 48–72 hours, Indie can help a solo developer implement features at a pace that the full BMGD workflow would not support.

Indie is not lower quality than the full BMGD workflow — he is right-sized for the context. A game jam game does not need a formal GDD. A prototype does not need platform certification planning. Indie applies the appropriate level of rigour for the scale of the work.

### The Game Designer's Party Mode

BMGD agents join Party Mode when the module is installed. A game design review session in Party Mode with Samus (design), Cloud (architecture), and Link (implementation) present simultaneously provides the same multi-perspective benefit that general Party Mode provides — but with game-specific expertise in each perspective.

Consider a Party Mode session reviewing a multiplayer feature proposal. Samus evaluates whether the feature supports the intended social dynamics. Cloud evaluates whether the network architecture can support it within the performance budget. Link evaluates whether the implementation complexity is proportionate to the feature's contribution to the core gameplay loop.

## Platform-Specific Considerations in the BMad Workflow

BMGD is aware of the platform certification requirements for the major game platforms and incorporates them into the planning and review phases.

During Phase 3 (Solutioning), Cloud explicitly addresses platform requirements in the architecture document: file system access patterns, memory limits, trophy/achievement system integration, online requirements, and age rating implications. Stories that implement platform-specific features include platform certification acceptance criteria in their story files.

During code review and testing, Link applies platform-specific review checklists alongside the general code quality review. A Nintendo Switch submission review, for example, checks: that the game handles save data correctly according to Nintendo's save data guidelines, that the input handling matches Switch controller expectations, and that the game respects the Switch's power management model.

This platform awareness prevents the most expensive game development mistake: submitting for platform certification and failing for reasons that were knowable during development. Each certification failure adds weeks to the release schedule and costs significant developer time in rework.
