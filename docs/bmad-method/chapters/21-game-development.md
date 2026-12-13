# Chapter 21: Game Development with BMad — The Game Dev Studio Module

Game development shares the fundamentals of software development but has domain-specific concerns — performance budgets, platform certification, game feel, asset pipelines — that general frameworks handle poorly. The BMGD module (installer code `gds`) addresses these with six specialised agents and 20+ game-specific workflows for Unity, Unreal, and Godot. Each BMGD agent is introduced below, along with how the module handles the concerns unique to shipping games.

## What Is the BMad Game Dev Studio?

The **BMad Game Dev Studio (BMGD)** is a dedicated BMad module that brings the full discipline of the BMad Method to game development. Where the core BMad Method (BMM) is designed for software projects in general — web applications, APIs, enterprise systems — BMGD is tuned specifically for the unique demands of game creation: mechanics, player psychology, game feel, narrative design, engine-specific architecture, playtesting, and the art of making something that is not just functional but fun.

BMGD has first-class support for the three most widely used game engines:

- **Unity** — C# scripting, industry-standard across mobile, PC, and console
- **Unreal Engine** — Blueprint visual scripting and C++, the AAA powerhouse
- **Godot** — Open-source, GDScript, rapidly growing in the indie space

It is not limited to these — BMGD workflows work with any engine. But the agents carry deep expertise in these three and apply engine-specific patterns when relevant.

**Installation:** Select *Game Dev Studio* (module code `gds`) when running `npx bmad-method install`, or re-run the installer to add it to an existing setup.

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
| Solo dev track | Quick Flow (generic) | Game Solo Dev (game-optimised) |

BMGD **inherits** BMM's production workflows (sprint planning, stories, code review, retrospectives) and adds game-specific checklists, quality gates, and engine-specific patterns on top of them.

---

## The Six BMGD Agents

BMGD introduces six game-focused agents, each a counterpart to a BMM role but deeply specialised for game development:

| Agent | Name | Personality | Phase Focus |
|---|---|---|---|
| **Game Designer** | Samus Shepard | Excited streamer — "Let's GOOO!" | Phases 1–2 |
| **Game Architect** | Cloud Dragonborn | RPG sage — architectural metaphors | Phase 3 |
| **Game Developer** | Link Freeman | Speedrunner — direct, milestone-focused | Phase 4 |
| **Game Scrum Master** | Max | Sprints are save points, blockers are boss fights | Phase 4 |
| **Game QA** | GLaDOS | "Trust, but verify with tests" — methodical | All phases |
| **Game Solo Dev** | Indie | Direct, gameplay-focused — "Does it feel good? Ship it." | All phases |

---

## Two Development Tracks: Quick Prototype vs Full Production

BMGD offers two distinct paths, and choosing the right one is the first decision on any new game project.

**Quick Prototype Track (Game Solo Dev — Indie)**

Use this when speed matters more than structure: solo development, game jams, rapid prototyping, or small projects with tight timelines. Indie collapses planning and implementation into a single flow — no GDD, no formal architecture phase, just concept to playable build as fast as possible.

```
quick-prototype → quick-dev → code-review → iterate
```

**Full Production Track (full BMGD team)**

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

**Agents:** Max (Game Scrum Master) for planning; Link Freeman (Game Developer) for implementation; GLaDOS (Game QA) throughout.

Production in BMGD inherits BMM's build cycle (sprint planning → create story → dev story → code review → retrospective) and adds game-specific enhancements at each step.

**Sprint planning:** Max generates `sprint-status.yaml` from the GDD epics, framing progress in game-native terms — milestones are "save points," a completed sprint is a "level cleared."

**Story creation:** Max creates story files that include engine-specific implementation context — not just acceptance criteria but the specific Unity/Unreal/Godot APIs, patterns, and performance budgets the story must satisfy.

**Implementation:** Link Freeman implements stories with a 60fps commitment hardwired into every decision. Code is written for designers to iterate on without fear — values are data-driven, behaviour is composable.

**Code review:** Link Freeman reviews against the architecture document, the project context, and game-specific quality criteria: memory allocation patterns, frame budget impact, designer-friendliness of exposed variables.

**Retrospective:** Max facilitates after each epic, capturing lessons in game-dev terms — what mechanics emerged from implementation, what designer assumptions the code revealed as incorrect, what to change in the next sprint.

---

## Game QA — Testing Games Is Different

> **Cross-reference:** GLaDOS's platform certification checklists are platform- and version-specific. Before a submission, verify current requirements directly from the platform holder — they change with each SDK update and the BMad documentation may lag behind the latest specifications.

**Agent:** GLaDOS (Game QA)

GLaDOS is the most distinctive BMGD agent. Game QA is not just about catching bugs — it is about validating that the game *feels right*, that the balance is correct, that the performance holds on the target platform, and that the progression curve produces the intended emotional experience.

GLaDOS has access to a comprehensive game testing knowledge base covering engine-specific frameworks and game-specific testing disciplines:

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

**Key GLaDOS commands:**

| Command | Purpose |
|---|---|
| `test-framework` | Initialize the engine-specific test project (Unity/Unreal/Godot) |
| `test-design` | Create comprehensive game test scenarios for a feature |
| `automate` | Generate automated tests for a specific system |
| `playtest-plan` | Structure a first-play observation session |
| `performance` | Design a performance testing strategy for a target platform |
| `test-review` | Review coverage against the GDD and architecture |

**Where GLaDOS is involved throughout production:**

Unlike the core BMM testing approach (primarily Phase 4), GLaDOS integrates across all phases in BMGD:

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
npx bmad-method install
```

When prompted to select modules, choose **Game Dev Studio (BMGD)**. It can be installed alongside the core BMM module — some teams use both, running BMGD for the game itself and BMM for companion services (backend APIs, web portals, admin tools).

After installation, `bmad-help` is aware of BMGD and will suggest game-specific workflows when it detects a game project structure.

**Documentation:** `game-dev-studio-docs.bmad-method.org`



## Why Games Need a Specialised Module

Game development shares the fundamentals of software development — requirements, architecture, implementation, testing — but it has domain-specific concerns that general software frameworks handle poorly.

**Creative direction and gameplay feel:** Software requirements describe *what* a system does with objective precision. Game design requirements must describe *how* something *feels* — which is inherently subjective and difficult to specify in traditional requirement language. "The jump feels responsive" is not testable the way "the endpoint returns HTTP 200" is testable.

**Performance-first constraints:** Games run at 60 frames per second (or higher). Every feature, every system, every asset must be implemented within a performance budget that does not exist in most software development. An API endpoint that takes 50ms is fine. A game object that takes 50ms to update per frame is catastrophic.

**Platform certification requirements:** Games published on consoles, mobile, and PC must pass platform certification processes that impose specific technical requirements — memory limits, file system access patterns, input handling conventions, rating system integration. These requirements are platform-specific, version-specific, and enforced by external parties with no flexibility.

**Asset pipeline complexity:** Games are not just code — they are code plus assets (3D models, textures, audio, shaders, scripts) that are created by different people using different tools and must be integrated coherently. The workflow for adding a character model is fundamentally different from the workflow for adding a server endpoint.

The BMad Game Dev Studio (BMGD) module addresses these concerns with six specialized agents and 20+ workflows designed specifically for the game development context.

## The Six BMGD Agents in Depth

### Samus Shepard — Game Designer

Samus is the creative director of the BMGD team. Where John (the BMM PM agent) produces PRDs focused on measurable functional requirements, Samus produces Game Design Documents (GDDs) that balance creative vision with technical constraint.

The GDD Samus produces is structured differently from a PRD. The GDD has four interconnected sections:

- **The core gameplay loop** — what the player does, what the game does in response, what happens next
- **The emotional journey** — what the player should feel at each stage
- **The progression system** — how the game rewards and challenges the player over time
- **The feature set** — the concrete features that deliver all of the above Each feature is specified in terms of both its functional behaviour and its intended experiential impact.

Samus understands the language of game design: core loop, game feel, player agency, difficulty curve, reward schedule. She uses this language naturally in the GDD and in coaching conversations, which means game designers can work with her without translating their intent into generic software terminology.

### Cloud Dragonborn — Game Architect

Cloud is the technical architect for BMGD projects. His architecture decisions address concerns that Winston (the BMM Architect) does not specialise in: frame budget allocation, scene graph structure, rendering pipeline design, physics engine configuration, audio system architecture, and platform-specific technical constraints.

Cloud's decision sections in `architecture.md` address questions specific to game development: what is the memory budget for this feature, what is the CPU/GPU cost target, which game engine systems does this feature use, and what are the platform certification implications?

For a Unity project, Cloud would specify: which rendering pipeline (URP, HDRP, Built-in), the GameObject/MonoBehaviour vs. Entity Component System (ECS) choice, the asset loading strategy (addressables vs. resources), the multiplayer architecture (if applicable), and the platform-specific build settings required for target platforms.

### Link Freeman — Game Developer

Link is the implementation agent for BMGD. He shares Amelia's (BMM Developer) commitment to clean, reviewable code, but his implementation context is entirely game-specific. He understands Unity's component system, Unreal's Blueprint/C++ hybrid workflow, and Godot's GDScript and C# duality.

Link's most important operating principle is the 60fps budget. Every implementation decision is evaluated through the lens of frame time. He will not implement a feature that allocates memory every frame. He will not implement a feature that uses inefficient physics queries in the update loop. He will not implement a feature that blocks the main thread on I/O.

### GLaDOS — Game QA

GLaDOS (named for the testing AI from Portal) is the quality assurance agent for BMGD. Game testing has requirements that generic QA workflows do not cover: frame rate consistency testing, input lag measurement, platform certification requirement verification, save game integrity testing, and the subjective "game feel" evaluation that requires human judgment.

GLaDOS produces test plans that distinguish between automated tests (verifiable programmatically) and manual test cases (requiring human play). Her automated test coverage focuses on: game logic correctness (save/load round-trips, score calculations, progression unlocks), performance benchmarks (frame rate under load, memory usage, load times), and regression prevention (ensuring that new features do not break existing gameplay).

Her manual test cases are structured as test sessions with specific focus areas: "30-minute session, first-time player perspective, focus on tutorial comprehension and control feel."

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

During code review, GLaDOS applies platform-specific review checklists alongside the general code quality review. A Nintendo Switch submission review, for example, checks: that the game handles save data correctly according to Nintendo's save data guidelines, that the input handling matches Switch controller expectations, and that the game respects the Switch's power management model.

This platform awareness prevents the most expensive game development mistake: submitting for platform certification and failing for reasons that were knowable during development. Each certification failure adds weeks to the release schedule and costs significant developer time in rework.
