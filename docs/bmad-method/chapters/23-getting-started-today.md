# Chapter 23: Getting Started Today

Everything in the previous twenty-two chapters has been preparation. This chapter is action: installation, your first session, the first week, upgrading from version 6, the learning path by role, the resources to consult when you are stuck, and honest guidance on what to expect while the process still feels unfamiliar. If you have read enough and are ready to build, start here.

## Before You Begin

Getting started with BMad is simple — the BMad Agent guides you from an empty folder. But a few things are worth understanding before the first session.

**BMad guides you; it does not decide for you.** Ask `/bmad What's next?` at any point and the BMad Agent reads your project and recommends the next step. But what you build, why, and for whom — those are your decisions. The framework provides structure; you provide the thinking.

**Documents carry the work forward, not conversations.** Each task runs in a fresh chat. The documents you produce — the PRD, the decision records, the tickets, the build plans — are what the next agent reads. A precise PRD gives the architect what they need. A vague one spreads its vagueness into every ticket built from it.

**Start small to learn the rhythm.** Do not pick your most important or most complex project for your first try. Pick something small — a side project, a feature you understand well, a problem you have wanted to solve for a while. Learn the workflow on low-stakes work, then bring it to the projects where it matters.

## Prerequisites

- **An AI coding tool that supports skills**, such as Claude Code, Codex, Cursor, or GitHub Copilot CLI
- **uv**, which BMad uses for project setup and its bundled Python helper scripts
- **Node.js 22 or later, npm, and Git**, used by the installer, the Skills CLI, and the build workflows
- **A Git repository with at least one commit** — builds expect a clean working tree
- **A project idea** — even a simple one works for learning

## Installation

From your project directory, run the official installer:

```bash
# Create a project, or change into an existing one
mkdir user-management && cd user-management
git init
git commit --allow-empty -m "chore: initial commit"

# Install BMad (interactive)
npx bmad-method
```

The installer asks which modules you want and which coding tools you use. Start with the BMad Method module; it always adds `core-tools`, which every installation needs, and resolves dependencies for you. For scripts and CI, the same choice runs headless:

```bash
npx bmad-method install -m method -t claude-code -y
```

If you prefer the Skills CLI, or the plugin marketplace of your coding tool, Chapter 4 lists the commands for each. Whatever route you choose, keep project and global installation scopes consistent across modules.

During install, the Skills CLI shows ratings from three security scanners, and some BMad skills get a medium or high risk rating. The scanners flag behaviour the skills use on purpose: running Python helper scripts with `uv run`, reading customization files that can add steps, and reading text written by other people, such as tickets and pull request diffs. Skills run with your coding tool's permissions, so add only customizations you trust (Chapter 14).

**To add modules later**, run `npx bmad-method` again, or ask the BMad Agent to show the module catalog and add one. Optional modules are covered in Chapter 4: Toolsmith (Chapter 13), Test Architect (Chapter 15), Creative (Chapter 16), Founder (Chapter 20), BMad Loop (Chapter 11), and Game Dev Studio, which still runs on version 6.12 (Chapter 21).

**To update**, run `/bmad setup` in chat, or `npx bmad-method update` in a terminal followed by `/bmad setup`. Setup asks any new configuration questions, moves your `_bmad/custom/` files when a skill was renamed, offers to remove retired skills, and checks whether a project migration applies.

## Your First Session

**Step 1: Open your coding tool in the project folder.** For Claude Code, run `claude` from the project root.

**Step 2: Run setup.** In chat — not in your shell — type:

```text
/bmad setup
```

Setup installs BMad's runtime configuration and helper scripts under `_bmad/`. It shows one summary of each module's settings with proposed defaults; reply with changes or accept them. With the Method installed, the summary includes whether this workspace is a single repository or one of several. After a first setup, BMad offers a short tour. Take it.

Depending on your coding tool, you invoke the BMad Agent as `/bmad`, `$bmad`, or just by name ("Hey BMad, ..."). Run `/bmad status` at any time to check installed modules and versions.

**Step 3: Record what agents need to know about your code.** In an existing repository, run `bmad-project-context` next. It writes a short block of conventions, build commands, and known pitfalls into `AGENTS.md`, between markers it maintains (Chapter 9). In an empty project, skip this for now and run it once there is code worth describing.

**Step 4: Ask what is next.** Tell the BMad Agent what you are working on:

```text
/bmad I want to add self-service password reset to our user management service. What's next?
```

It reads your installed modules, your active initiative, and the planning documents that exist, and recommends a starting point. Common ones:

- A single clear change → `bmad-build`, straight away
- A small feature with a few connected stories → Sofia (`bmad-agent-po`), who writes the epic and its stories
- A product or a large feature with several epics → John (`bmad-agent-pm`) for a PRD
- An idea that still needs shaping → Mary (`bmad-agent-analyst`), brainstorming, or `bmad-forge-idea`

**Step 5: Use a fresh chat for each task.** When BMad says "Start a fresh chat (or compact) before continuing," take the advice. The documents carry the continuity; the chat is only for doing the work.

> **First session habit:** Start with `/bmad What's next?` rather than guessing which skill to run. The BMad Agent sees what exists in your project and you do not have to remember the map. Asking it whenever you are unsure is one of the most valuable habits in the framework.

## Three Ways to Learn the Rhythm

The official documentation has a walkthrough that builds three small new projects of different sizes, so you can see how BMad matches the planning to the work. It is the fastest way to calibrate your instincts before a real project:

| Part | The work | Route | Time |
|---|---|---|---|
| Quick build | A single-page meeting cost timer | Straight to `bmad-build` | About 15 minutes |
| Product Owner route | A small web app with a few stories | Sofia, then build | About an hour |
| Full route | A company tool with several epics | Brief, PRD, UX, epics, shared architecture, stories, one epic built, retrospective | About 2 hours |

Give each part its own Git repository. If all three share one, the later parts build on top of the earlier code.

## The First Week

On a new project that deserves the full route, the first week with BMad typically looks like this. The days are a rhythm, not a schedule; BMad does not estimate, and neither should this plan.

**Day 1: Install and clarify.** Install BMad and run `/bmad setup`. If the idea needs exploring, work with Mary: brainstorm, forge the idea, or write a product brief (Chapter 5). If the idea is already clear, go straight to John.

**Day 2: Write the PRD.** Work through the PRD with John, then ask him to validate it, and fix the gaps the validation finds (Chapter 6). If the product has a user interface, work with Sally on `DESIGN.md` and `EXPERIENCE.md` (Chapter 7).

**Day 3: Make the shared decisions.** Work with Winston on the architecture spine, explicit about your technology choices, quality requirements, and integration constraints. Review each decision record: does it have a rule a reviewer can check? Then ask Sofia to slice the initiative into epics (Chapters 6 and 7).

**Day 4: Prepare the first epic.** Ask Sofia to run epic inception on the first epic: she expands its outline, checks whether it needs an epic PRD, UX, or technical design, and writes its refined stories. Review them. Is each story one capability you can verify end to end? Is every requirement testable?

**Day 5: Build the first story.** Start a fresh chat with a clean working tree and run `bmad-build` on the first story. Read the plan at Checkpoint 1 before approving it. When the story reaches `built`, check it yourself — `bmad-walkthrough` helps — and ask Sofia to mark it done (Chapter 8).

By the end of the first week, you have a planning foundation and your first built, reviewed, and accepted story. The rhythm will be clear.

## Upgrading from Version 6

Version 7 is a ground-up rebuild, not an update. Most version 6 workflows were renamed, merged, or replaced, and the planning files moved into a new layout. The upgrade path is careful about this: nothing changes before you approve a plan.

**Before you start:**

1. **Back up `_bmad/` and your output folder** (usually `_bmad-output/`), or commit both to Git.
2. **Decide whether to upgrade at all.** If you use Game Dev Studio, stay on version 6.12 until it supports version 7 (Chapter 21). To stay on or update a version 6.12 installation, run `npx bmad-method@6 install`. The version 6 documentation remains on the repository's V6.12 branch.

**The upgrade:**

1. **Install the version 7 skills** as described above. The installer guards legacy version 6 projects rather than overwriting them.
2. **Run `/bmad setup`.** The BMad Agent detects version 6 leftovers, stale configuration, retired skills, and module migrations. It shows you the full plan and asks for approval before removing anything or moving your planning files.
3. **Run `bmad migrate method`** (setup offers it) to move your planning into the ticket tree.

The migration is cautious by design. It first copies `_bmad/` and the source folders to `.v6-v7-migration-backup-<datetime>/` at the project root, with a `.gitignore` so the backup is never committed. It inventories what you have, asks two questions — whether it found all your planning and implementation content, and whether the planning files should live in their own repository or workspace — then writes its plan to `migration-v6-v7/migration-v6-v7.md` and waits for your approval. Only then does it move anything, using `git mv` when the files are under Git so their history follows them.

What changes in the output folder:

| Version 6 | After migration |
|---|---|
| The planning folder | `initiative-<slug>/`, with an `initiative-<slug>.md` envelope |
| Dated document folders (PRD, brief, UX, architecture) | Moved whole into the initiative, names kept |
| `epics.md` and `sprint-status.yaml` | A ticket tree: `tickets/tickets.toml` and one `epic-<slug>/` folder per epic |
| Story files with their status | `story-<slug>-plan.md` build plans, which own the status |
| The original tracking files | `archive-v6/`, unchanged |
| Loose stories and bugs with no epic | `backlog/` |
| `deferred-work.md` | The initiative folder, unchanged |

Some things stay where they are on purpose. `party-mode/` stays, because version 7 Party Mode reads its memory there. `project-context.md` stays, and `bmad-project-context` offers to absorb it into `AGENTS.md` — run it after the migration. TEA's `test-artifacts/` stays, because TEA has its own migration, `bmad migrate tea` (Chapter 15). When the migration finishes, it reports the new ticket tree, the archived sources, and the files it left alone. The backup folder is yours to delete once you are satisfied.

**After the upgrade:**

- **Relearn the names.** Appendix B maps every retired version 6 skill to its version 7 replacement. The short version: `bmad-help` is now `bmad`, `bmad-quick-dev` is `bmad-build`, and story creation, sprint planning, and course correction all belong to Sofia.
- **Check your customizations.** `/bmad setup` moves `_bmad/custom/` files for renamed skills. Overrides for removed skills no longer apply; recreate what you still need with `bmad-customize` (Chapter 13).
- **Stop estimating.** Version 7 removed estimation. Size work by the ticket tree instead: one goal per build session, one verifiable capability per story (Chapter 8).

## Recommended Learning Path

**For developers and architects new to BMad:**

1. Read Chapters 1–4, then 8 and 10. Architects add Chapters 7 and 19; developers add Chapter 18.
2. Install BMad on a small side project and run the three-route walkthrough.
3. Use `bmad-build` for your first real changes to learn the rhythm without planning overhead (Chapter 10).
4. Take one small real project through all four activities — small enough to plan and build its first epic in a week.

**For product managers and stakeholders:**

1. Focus on Chapters 1, 2, 3, 5, 6, and 20 first.
2. Join a PRD session with John alongside a developer — you do not need to drive it the first time.
3. Try a product brief or a PRFAQ with Mary on your next product idea. Even if it never gets built, the structured thinking pays off immediately.

**For teams adopting BMad together:**

1. Designate one person to lead the first project through all four activities and record what worked.
2. After the first project, run a retrospective focused on the BMad workflow, not just the software.
3. Update `AGENTS.md` and your team's customizations based on what you learned, and commit `_bmad/custom/` so everyone shares them (Chapter 13).
4. Apply those lessons to the second project. The learning curve is steepest at first and flattens quickly.

## The First Epic in Detail

The first epic is more efficient than the first sprint of a project run without BMad. The requirements are clear, the shared decisions are made, and the stories are refined before anyone builds them. But the first epic still has a few steps that later epics do not.

**Before the first build: read `AGENTS.md` yourself.** Every agent reads it in every session, so spend five minutes reading it consciously and confirm that it describes the project you are about to build. Delete anything that is not true.

**The first build: read the plan closely.** The first plan at Checkpoint 1 shows you how `bmad-build` interprets your stories, your architecture, and your conventions. Where it misreads them, the fix is usually in the documents, not in the plan.

**The first review: ask for a thorough one.** The findings of the first thorough review calibrate your expectations for what BMad's review catches — and it will almost certainly find something useful. Later, quick reviews are enough for most changes.

**After the first epic: run the retrospective with care.** The first retrospective reveals the gaps in `AGENTS.md` and the planning documents that nobody anticipated. Give it more time than later ones, decide what to do with each action item, and record the recurring lessons with `bmad-project-context`. Then ask Sofia to close the epic, and review `deferred-work.md` with her before the second epic starts.

## Introducing BMad to a Sceptical Team

Not every team embraces BMad immediately. Some developers have bad memories of heavyweight process frameworks. Some architects feel that structured workflows constrain their creativity. Some product managers worry that the PRD process is too rigid.

Addressing these concerns directly works better than overriding them with authority:

**For sceptical developers:** Fresh chats and document-centred work exist to solve the inconsistency that developers find most frustrating about AI coding assistants. And the process scales down: a small change goes straight to `bmad-build` with no planning documents at all. Demo a thorough code review on a real change from a real project and let the findings speak. Ask the developer how long they would have needed to find those issues by hand.

**For sceptical architects:** Decision records do not constrain architectural thinking; they capture thinking that was already happening in conversations and in people's heads. A session with Winston is a structured conversation, not a form to fill in, and his filter keeps the architecture to the decisions that actually cross boundaries. The result is more complete than what most teams write without the structure.

**For sceptical product managers:** John's PRD sessions are coaching conversations that surface the important questions quickly, and his validation gives the PM an objective view of the requirements' quality — not as criticism, but as evidence that the requirements are ready for architecture. Requirements stay editable: a change goes to Sofia, who keeps the IDs stable and tells you what it affects.

**For leadership:** The ticket tree gives an accurate view of progress without status meetings — every story's status is recorded, from planned through in progress and built to done or dropped, and Sofia can summarize it in plain language. Retrospectives give an honest, evidence-based account of each epic. The decision records give a complete history of every significant technical decision, which is what audits and reviews ask for first.

## Measuring BMad's Impact

Teams that adopt BMad can measure its impact through leading and lagging indicators. Establish baselines before adoption and track the indicators over time; that gives you evidence rather than impressions.

**Leading indicators (visible within weeks):**

- **Review findings per story** — should fall as `AGENTS.md` matures
- **Mid-flight changes per epic** — should fall as PRD quality improves
- **Questions at Checkpoint 1** — product questions in particular should fall as stories improve
- **Recorded decisions** — the share of significant technical decisions with a decision record should rise quickly

**Lagging indicators (visible over months):**

- **Onboarding time** for new team members — should fall as the documents mature
- **Defects escaping to production** — should fall as tests and reviews improve
- **Retrospective verdicts** — the share of epics `accepted` without open items should rise
- **Time spent resolving ambiguity**, as reported by developers — should fall significantly

The most valuable indicator, and the hardest to measure, is how often the "this isn't what I meant" moment happens: the discovery that what was built does not match what was envisioned. The goal is for that moment to become rare, instead of a regular feature of every demo.

## Resources for Continued Learning

Beyond this book, these are the places to go deeper:

**The official documentation** at `docs.bmad-method.org` is the authoritative reference for skills, agents, configuration, and modules. It changes with every release, so check it first when behaviour does not match what this book describes.

**The GitHub repository** at `github.com/bmad-code-org/BMAD-METHOD` is where the framework is developed. The issue tracker holds reproducible bugs and enhancement proposals, Discussions holds longer community conversations, and `CHANGELOG.md` is the authoritative record of what changed between versions. If your coding tool can read repositories, point it at the source and ask a concrete question.

**The Discord community** at `discord.gg/gk8jAdXWmj` is where practitioners discuss real-world usage, share custom modules and customizations, and help each other. The help-requests forum is the fastest way to get help with a specific problem.

**The YouTube channel** at `youtube.com/@BMadCode` has tutorials and master classes. Video is particularly good for seeing the rhythm of the work — a whole build, from request to reviewed commit, in real time.

BMad is free and open source, with no paywalled workflows. The community welcomes contributions — bug reports, documentation fixes, shared modules, and workflow feedback. The framework improves fastest when practitioners share what they learn.

## Troubleshooting Your First Week

Even with good preparation, the first week usually brings a few stumbling points. Here are the most common, with their fixes.

**"The skills are not recognised."** Confirm that skills are enabled in your coding tool's settings, then restart it or reload the window. For Claude Code, start `claude` from the project root; skills live in `.claude/skills/`, and most other tools use `.agents/skills/`. If skills are missing, install the module again with `--skill '*'` and run `/bmad setup`.

**"`/bmad` is not giving useful recommendations."** The BMad Agent reads your installed modules, your active initiative, and your planning documents. If it seems unaware of your work, check that you ran `/bmad setup` in this project — or at the shared workspace root, for several repositories — and that the right initiative is active. You can ask the agent to switch it.

**"The build refuses to start."** Builds expect a clean Git working tree, so the new commit holds only this change. Commit or stash leftover edits first; after setup, commit the generated files or let `bmad-build` commit them when it asks.

**"The PRD session is taking too long."** A PRD session ends when the requirements are clear, so vague answers produce follow-up questions. "The system should handle user data securely" opens a discussion; "Credentials never leave Keycloak, and every role change is audited" closes one. If you would rather react than answer, ask John to work fast: he drafts everything for you to correct.

**"The architecture is generic."** Winston's decisions are only as specific as their constraints. Advice like "use a relational database" usually means the PRD has no measurable quality requirements to decide against. Add them with John, then start a fresh session with Winston.

**"The code review is too harsh, or too lenient."** Review follows the intent and the conventions it can read. A review that flags conventions your project does not use means `AGENTS.md` is missing an exception or is out of date. A review that misses obvious violations means the convention is not written down, or the review was quick where a thorough one was needed. Fix the document, then review again in a fresh chat. For checks your team always wants, add a custom lens with `bmad-customize` (Chapter 13).

## A Commitment to the Process

The most honest thing to say about adopting BMad is this: it asks for a commitment to process that many teams find uncomfortable at first. The fresh chat feels inconvenient. Reading the plan at Checkpoint 1 feels slow. The retrospective feels like admin work that could be skipped.

These feelings are accurate — in isolation, each step has a cost. What also becomes clear after the first complete epic is that the total cost of the process is far lower than the total cost of the problems it prevents. The fifteen-second fresh chat prevents the two-hour review of a change built on polluted context. The hour spent validating the PRD prevents rewriting the architecture. Thirty minutes of retrospective prevents the same mistake in the next epic.

Trust the process long enough to see its returns. They are real, but not always immediate. A team that uses BMad for one project sees some benefit. A team that uses it for three, with honest retrospectives after each epic, sees compounding benefit. The process teaches you as you follow it, and what it teaches shows in the quality of your documents, the predictability of your delivery, and the consistency of the code you ship.
