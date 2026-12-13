# Chapter 23: Getting Started Today

Everything in the previous twenty-two chapters has been preparation. This chapter is action: installation, your first session, the first sprint day by day, the learning path by role, the resources to consult when you are stuck, and honest guidance on what to expect in the first week when the process feels unfamiliar. If you have read enough and are ready to build, start here.

## Before You Begin

Getting started with BMad is simple — the framework is designed to guide you from zero. But there are a few things worth understanding before the first session that will save you time.

**BMad guides you, it doesn't decide for you.** `bmad-help` will tell you what to do next at every step. But what you build, why you build it, and for whom — those are your decisions. The framework provides structure; you provide the thinking.

**Documents are the continuity, not conversations.** Each workflow runs in a fresh chat session. The documents you produce are what carry information forward. If you write a good PRD, the architect has what they need. If you write a vague PRD, the vagueness propagates into every downstream phase.

**Start small to learn the rhythm.** The first time you use BMad, do not pick your most important or most complex project. Pick something small — a side project, a feature you understand well, a problem you have been wanting to solve. Learn the workflow on low-stakes work, then bring it to the projects where it matters most.

## Prerequisites

- Node.js version 20.12 or higher (verify with `node --version`) — must be 20.12 or higher
- Git (recommended — BMad artefacts belong in version control)
- An AI-powered IDE: Claude Code (recommended by the BMad maintainers), Cursor, Windsurf, Codex CLI, GitHub Copilot, or any IDE that supports custom system prompts
- A project idea — even a simple one works for learning

## Installation

```bash
# Navigate to your project directory (or create one)
mkdir my-project && cd my-project
git init

# Install BMad
npx bmad-method install
```

The installer is interactive. It asks which modules you want (start with just BMad Method) and which AI IDE you are using. It generates skill files tailored to your IDE and writes them into the correct location for that tool to discover automatically.

**To add modules later**, re-run the installer:

```bash
npx bmad-method install
```

Select the additional modules you want. Existing skill files are not deleted — new ones are added alongside them.

**Want the latest prerelease features?**

```bash
npx bmad-method@next install
```

Expect higher churn than the stable channel.

## Your First Session

**Step 1: Open your project in your AI IDE**

Open the project folder in Claude Code, Cursor, Windsurf, or whichever IDE you chose.

> **First session habit:** In your very first session, run `bmad-help` before anything else. Do not type `bmad-prd` or `bmad-brainstorming` directly. Let `bmad-help` assess your project state and recommend the right starting point. This habit — starting every session with `bmad-help` if you are unsure what to do next — is one of the highest-value habits in the framework.

**Step 2: Invoke `bmad-help`**

Type `bmad-help` in your IDE. Tell it what you are working on. It will inspect your project, detect which documents exist, and recommend exactly where to start — no guessing required.

**Step 3: Follow the recommendations**

`bmad-help` will suggest the most appropriate starting workflow based on what you have told it and what documents exist. Common starting points:

- Fresh project with a clear concept → `bmad-prd` (Create intent)
- Fresh project needing exploration → `bmad-brainstorming`
- Small isolated change → `bmad-quick-dev`
- Existing project being adopted into BMad → `bmad-document-project`

**Step 4: Use fresh chats for each workflow**

When you finish one workflow and move to the next, open a new chat session. The documents produce the continuity; the chat session is for execution.

**Step 5: Let `bmad-help` guide transitions**

`bmad-help` runs automatically at the end of every workflow. After it runs, it will tell you what comes next and whether it is required or optional for your situation.

## The First Week

The first week with BMad on a new project typically looks like this:

**Day 1:** Install BMad. If the concept needs exploration, run brainstorming. If the concept is clear, run `bmad-prd` (Create). Aim to finish the PRD in a single session or two.

**Day 2:** Validate the PRD (`bmad-prd` → Validate intent). Review the findings report. Fix HIGH and MEDIUM severity gaps. If the project has a user interface, run `bmad-ux`.

**Day 3:** Run `bmad-create-architecture`. Work through the session with Winston, being explicit about your technology choices, NFR requirements, and integration constraints. Review the resulting `architecture.md`.

**Day 4:** Run `bmad-create-epics-and-stories`. Review the epic and story breakdown. Do the epics map to business capabilities you recognize? Are the acceptance criteria testable? Run `bmad-check-implementation-readiness`.

**Day 5:** Run `bmad-sprint-planning`. Start the first story with `bmad-agent-dev` → `CS`, then `DS`, then `CR`. Run the first code review. Mark the first story done.

By the end of the first week, you will have a complete planning foundation and your first implemented, reviewed story. The rhythm will be clear.

## Recommended Learning Path

**For developers and architects new to BMad:**

1. Read this book in full, focusing on Chapters 1–8 first
2. Install BMad in a small side project
3. Use Quick Flow for your first session to understand the rhythm without the full phase overhead
4. Run the full BMad Method on a real project — pick one small enough to complete Phase 1–3 in a week

**For product managers and stakeholders:**

1. Focus on Chapters 1, 2, 3, 5, 6, and 20 first
2. Participate in a Phase 2 (PRD creation) session alongside a developer — you do not need to drive it the first time
3. Try the product brief workflow or PRFAQ on your next product idea — even if it never gets built, the structured thinking process is immediately valuable

**For teams adopting BMad together:**

1. Designate one person to lead the first project through all phases and document what worked
2. Run a retrospective after the first project specifically focused on the BMad workflow, not just the software
3. Update the project context file and any TOML overrides based on what you learned
4. Apply those lessons to the second project — the learning curve is steepest at first and flattens quickly

## Community and Resources

- **GitHub:** `github.com/bmad-code-org/BMAD-METHOD` — source code, issues, discussions, changelog
- **Documentation:** `docs.bmad-method.org` — tutorials, reference, how-to guides
- **Discord:** `discord.gg/gk8jAdXWmj` — community, help, sharing what you're building
- **YouTube:** `youtube.com/@BMadCode` — video tutorials and walkthroughs
- **Roadmap:** `docs.bmad-method.org/roadmap/` — what's coming next



## The First Sprint in Detail

The "first sprint" concept in BMad is more nuanced than in traditional sprint planning. Because Phases 1–3 precede implementation, the first sprint of Phase 4 is typically much more efficient than the first sprint of a project managed without BMad. The requirements are clear. The architecture is designed. The stories are prepared. The developer agent can implement at full speed from day one.

But the first sprint still has specific setup steps that subsequent sprints do not. Understanding them prevents confusion.

**Session 0: Sprint planning.** Before any story is implemented, run `bmad-sprint-planning` in a fresh chat. This initialises the sprint status file from the epic files created in Phase 3. It is not a long session — 15 minutes to generate the YAML, 15 minutes to review and adjust the story sequencing. But it must happen before any implementation session.

**Session 1: First story.** The first story of the first sprint has an additional sub-step: read the project context file explicitly before reading the story file. For subsequent sessions, this becomes automatic — but the first time, spending 5 minutes reading the project context consciously helps you verify that it accurately describes the project you are about to implement.

**Session 2: First code review.** The first code review of the first sprint is the most instructive one. Run it with the same care you would apply to a critical review. The findings from this first review will calibrate your expectations for what BMad's code review catches — and it will almost certainly identify something useful.

**After the first epic.** The first epic retrospective is longer and more productive than subsequent ones, because the first epic reveals the gaps in the project context that were not anticipated during Phase 3. Budget an hour for the first retrospective (subsequent ones are typically 30–45 minutes) and update the project context file thoroughly.

## Introducing BMad to a Sceptical Team

Not every team will embrace BMad immediately. Some developers have had negative experiences with heavyweight process frameworks and are understandably sceptical. Some architects feel that structured workflow tools constrain their creativity. Some product managers worry that the PRD process is too rigid.

Addressing these concerns directly is more effective than overcoming them through authority:

**For sceptical developers:** The fresh chat rule and document-centric workflow were designed specifically to address the inconsistency problem that developers find most frustrating about AI coding assistants. Demo the code review on a real story from a real project — the findings will speak for themselves. Ask the developer to estimate how long they would have needed to find those issues in a manual review.

**For sceptical architects:** The architecture document's decision-section structure is not a constraint on architectural thinking — it is a documentation framework for architectural thinking that was already happening in conversations and in people's heads. The architecture session with Winston is a structured conversation, not a form to fill in. The output is more complete than what most teams produce without the structure.

**For sceptical product managers:** The PRD creation session is shorter than most PRD processes because the coaching approach surfaces the important questions efficiently. The validation report gives the PM an objective view of their requirements quality — not as a criticism, but as evidence that the requirements are ready for architecture. Most PMs who go through their first PRD creation session with John describe it as the most useful requirements clarification process they have experienced.

**For leadership:** The sprint status file gives leadership a real-time, accurate view of project progress without requiring status meetings. The retrospective documents provide an honest account of what was learned and what is being improved. The architecture document provides a complete record of every significant technical decision, which is the primary ask of most technical leadership in audits and reviews.

## Measuring BMad's Impact

Teams that adopt BMad can measure its impact through several leading and lagging indicators. Establishing baselines before adoption and tracking these metrics over time provides objective evidence of the framework's value.

**Leading indicators (visible within weeks):**

- Code review finding rate per story (should decrease as project context matures)
- Mid-sprint course correction frequency (should decrease as PRD quality improves)
- Story implementation time variance (should decrease as specification quality improves)
- Documentation coverage of architectural decisions (should increase rapidly)

**Lagging indicators (visible over months):**

- Onboarding time for new team members (should decrease as documentation matures)
- Defect escape rate to production (should decrease as test coverage and review quality improve)
- Sprint closure rate (percentage of planned stories done at sprint end — should increase)
- Developer-reported time spent on ambiguity resolution (should decrease significantly)

The most reliable indicator, and the hardest to measure, is the reduction in the "this isn't what I meant" moment — the discovery that what was built does not match what was envisioned. Teams that have been using BMad for six months consistently report that this discovery moment becomes rare, rather than a regular feature of every sprint review.

## Resources for Continued Learning

Beyond this book, the BMad ecosystem provides several paths for deepening your knowledge and connecting with the community:

**The official documentation** at `docs.bmad-method.org` is the most authoritative reference for specific workflows, commands, and module configurations. It is continuously updated as the framework evolves and is the first place to check when behaviour does not match what this book describes.

**The GitHub repository** at `github.com/bmad-code-org/BMAD-METHOD` is where the framework is developed. The Issues tracker documents known problems and feature requests. The Discussions section is active with community questions and usage patterns. The CHANGELOG.md is the authoritative record of what changed between versions.

**The Discord community** at `discord.gg/gk8jAdXWmj` is where practitioners discuss real-world usage patterns, share custom modules and TOML overrides, and help each other with specific problems. This is the fastest way to get help on a specific problem and to learn how other teams have solved challenges similar to yours.

**The YouTube channel** at `youtube.com/@BMadCode` provides video walkthroughs of workflows, tutorials for specific scenarios, and demos of new features. Video format is particularly effective for understanding the workflow rhythm — seeing a full implementation cycle from story creation through code review in real time.

**The roadmap** at `docs.bmad-method.org/roadmap/` shows what is coming next. Following the roadmap helps you anticipate capabilities that will affect your workflow and participate in discussions about feature priorities.

BMad is an open-source project. The community that built it welcomes contributions — whether bug reports, documentation improvements, custom module sharing, or workflow feedback. The framework improves fastest when practitioners share what they have learned.

## Troubleshooting Your First Week

Even with good preparation, the first week with BMad typically produces a few stumbling points. Here are the most common and their solutions.

**"The skill isn't being recognised."** Your IDE needs to discover the skill files. For Claude Code, run `claude` from your project root — it scans the `.claude/skills/` directory on startup. For Cursor and Windsurf, reload the window after installation. If the skill still isn't recognised, verify that the skills directory exists (`ls.claude/skills/` or equivalent) and that the files inside have `.md` extensions.

**"bmad-help isn't giving me useful recommendations."** `bmad-help` determines its recommendations by inspecting which artefact files exist in `_bmad-output/`. If no artefacts exist yet, it recommends starting from scratch. If artefacts exist from a previous session, it reads them and recommends the next step. Make sure you are running `bmad-help` from the project root so it can find `_bmad-output/`.

**"The PRD creation session is taking too long."** The PRD creation session has no fixed length — it ends when John (the PM agent) is satisfied that all dimensions of the product have been addressed. If a session is running very long, check whether you are answering questions with sufficient specificity. Vague answers ("the system should handle user data securely") produce follow-up questions. Precise answers ("all endpoints require JWT authentication; personally identifiable data is encrypted at rest using AES-256") resolve the requirement and move the session forward.

**"The architecture session is producing generic recommendations."** Winston's architecture recommendations are only as specific as the context he has. If the session produces generic advice ("use a relational database"), it typically means the PRD's NFR requirements are not specific enough to constrain the decision. Go back to the PRD, add measurable NFRs, and start a fresh architecture session.

**"The code review is too harsh / too lenient."** Code review quality depends on the project context file. A review that is too harsh (flagging conventions the project doesn't follow) indicates the project context is missing important exclusions. A review that is too lenient (not catching obvious convention violations) indicates the project context is missing the conventions. Update the project context and run the review again in a fresh session.

## A Commitment to the Process

The most honest thing to say about BMad adoption is this: the framework requires a commitment to process that many teams find uncomfortable at first. The fresh chat rule feels inconvenient. The PRD validation report feels bureaucratic. The retrospective update feels like admin work that could be skipped.

These feelings are accurate — in isolation, each step has a cost. The investment is real. What is also real, and what becomes clear after the first complete project cycle, is that the aggregate cost of the process is far lower than the aggregate cost of the problems it prevents. The fresh chat that takes fifteen seconds prevents the review that takes two hours because the context was polluted. The PRD validation hour prevents the architecture revision sprint. The retrospective thirty minutes prevents the repeated mistake in the next epic.

Trust the process long enough to see its returns. The returns are real, but they are not always immediate. A team that uses BMad for one project will see some benefit. A team that uses it for three projects, with honest retrospectives after each, will see compounding benefit. The process teaches you as you follow it — and what it teaches is visible in the quality of the artefacts you produce, the reliability of the estimates you make, and the consistency of the code you ship.
