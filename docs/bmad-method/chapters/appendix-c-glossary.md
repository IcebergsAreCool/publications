# Appendix C: Glossary

**Activity:** One of the four kinds of work in BMad: **Clarify**, **Plan**, **Build and verify**, and **Learn and adjust**. Activities are not a sequence of phases you must complete. BMad sizes the process to the work, so a small change goes straight to building while a new product passes through all four.

**Agent:** A specialized AI persona with a role, domain expertise, and a working style. The BMad Method ships six: Mary (Analyst), John (Product Manager), Sofia (Product Owner), Sally (UX Designer), Winston (Architect), and Amelia (Developer). Load one with its skill ID and ask in plain language. See Appendix A.

**`AGENTS.md`:** The file at the repository root that coding tools read in every session. `bmad-project-context` maintains a short block in it, between `<!-- bmad:context -->` markers: conventions, verified build commands, and pitfalls agents have actually hit. It replaces version 6's `project-context.md`. A line earns its place only if it changes agent behaviour.

**Architecture decision (`AD-n`):** A shared technical decision recorded in Winston's architecture spine, with a stable ID, the rule it imposes, and why. Decisions are amended in place and their IDs are never reused. Larger single decisions can get their own decision record from the `decision-record` template.

**Architecture spine:** The initiative-level architecture (`arch-spine` template): the stack, the seams between parts, the `AD-n` decisions every epic must follow, AI and cost bounds, and a contract index. An epic that needs more gets an epic technical design (`arch-epic`) just in time.

**BMad Agent (`bmad`):** The front door to BMad, included in every installation. It answers questions, recommends the next step from your project folder, runs setup, status checks, updates, and migrations, manages modules and the active initiative, and routes to other skills. It replaces version 6's `bmad-help`.

**Bug:** A leaf ticket for a defect, with reproduction steps, a cause hypothesis, EARS acceptance criteria, and a severity from P0 to P3.

**Build plan:** The file a build writes beside the ticket (`story-<slug>-plan.md`), or `plan-<slug>.md` for a change without a ticket. It holds the investigation, the decisions made at Checkpoint 1, the verification results, and the ticket's live status.

**Built / Done:** Two different statuses. `built` is the last status any build writes: the code is written, verified, reviewed, and committed. `done` means a person checked the story and told Sofia to mark it, or automation set up for that purpose did. Human judgment lives in the difference.

**Checkpoint 1:** The stop on a build's full route after planning and before implementation. It shows a summary, a risk score, and a link to the plan, and offers to continue, to stop for a fresh chat, or to review the plan first.

**Clarify:** The activity that shapes an idea before planning: brainstorming, research with `bmad-deep-recon`, pressure-testing with `bmad-forge-idea`, product briefs, and PRFAQs, mostly with Mary. Optional when the problem is already well understood.

**Core Tools:** The module every installation includes: the BMad Agent and ten general skills, such as `bmad-review`, `bmad-facilitate`, `bmad-party-mode`, and `bmad-shard-pro`, that work in any project without loading an agent.

**Deferred work:** Real issues found during a build or review that lie outside the current change. Interactive runs append them to `deferred-work.md`; unattended runs record them in the build plan. Nothing turns them into tickets automatically — review them with Sofia before the next epic.

**EARS:** Easy Approach to Requirements Syntax, the sentence patterns BMad uses for requirements in tickets ("When … the system shall …"). Each requirement is flat, atomic, and paired with a verification check.

**Epic:** One cohesive capability, made of one or a few stories. The unit at which retrospectives run. An epic can stand alone or sit inside an initiative.

**Epic inception:** The just-in-time planning pass right before an epic is built. Sofia expands the epic's outline, checks whether it needs an epic PRD, UX design, or technical design, and writes its refined stories, while later epics stay light.

**Facilitation template:** A markdown template that `bmad-facilitate` coaches you through — a PRD, an architecture spine, a postmortem, a pitch deck. The Method ships 35, Founder 17, and Creative 8. Teams can write their own or extend the shipped ones.

**Fresh chat:** A new AI session for each task. Accumulated conversation dilutes focus and carries one task's assumptions into the next. Documents, not conversation history, carry the work between sessions. BMad's skills are built around it: builds offer to stop for a fresh chat, and reviews run in independent subagents.

**`hitl`:** "Human in the loop", a ticket flag that is `true` when a person performs part of the work. Spikes default to it. Amelia's unattended mode skips such tickets, because part of the work needs a person.

**Initiative:** A body of work spanning several epics, with its own folder (`initiative-<slug>/`) holding its planning documents and ticket tree. The usual top level of a product or feature set.

**Invariant:** A non-negotiable pass/fail rule — a permission, an audit trail, a legal rule — that every epic inherits from the PRD. Kept separate from graded objectives.

**Learn and adjust:** The activity that closes the loop: epic retrospectives, mid-flight changes through Sofia, triage of deferred work, and recording recurring lessons in `AGENTS.md` or customizations.

**Lens:** One independent perspective in a review. `bmad-review` offers adversarial, edge case, verification gap, structure, and prose lenses; `bmad-build` and `bmad-code-review` run their own lenses in parallel. Teams can add custom lenses with `bmad-customize`.

**Module:** A package of agents and skills for a domain. Official modules: Core Tools and the BMad Method, plus the optional Toolsmith, Founder, Creative, Test Architect (TEA), and BMad Loop. Game Dev Studio still runs on version 6.12.

**One-shot route / full route:** The two routes `bmad-build` chooses between after investigating a change. The one-shot route handles small, simple changes — about 100 lines in up to five files — with a compact plan and no approval stop. Everything else takes the full route, with Checkpoint 1.

**Party Mode:** A discussion with several agents or personas at once (`bmad-party-mode`), in `session`, `subagent`, or `agent-team` mode, with optional memory and an HTML keepsake. Useful for decisions that need several perspectives.

**Plan:** The activity that turns intent into buildable tickets: PRDs with John, UX with Sally, architecture with Winston, and slicing and refinement with Sofia.

**PRD (Product Requirements Document):** What to build, for whom, why, and within which constraints. John writes it at the level the work needs: a program PRD across initiatives, an initiative PRD with outcomes, invariants, and an epic map, or an epic PRD for one capability.

**PRFAQ:** A Press Release / Frequently Asked Questions document, adapted from Amazon's Working Backwards method: write the press release before any code exists, then answer the hardest questions customers and stakeholders would ask. A template Mary coaches.

**Product brief:** A one-to-two page case for building a product: the problem, the audience, the value, and the key assumptions. A template Mary coaches; it can feed the PRD directly.

**Program:** The optional top level of the ticket tree, spanning several initiatives.

**Retrospective:** The epic-level review (`bmad-retrospective`) that inspects the actual commits, diffs, and plans against the epic's criteria and records a verdict: `accepted`, `accepted-with-open-items`, or `rejected`, with action items. It writes `epic-<slug>-retrospective.md` and never changes ticket statuses itself.

**Skill:** A named capability installed into your coding tool, one folder with a `SKILL.md` per skill. A skill loads an agent persona, runs a multi-step workflow, or runs a focused task. Claude Code reads skills from `.claude/skills/`; most other tools use `.agents/skills/`.

**Size and stakes:** The two questions that decide how much process work gets. Scope and coupling decide how many stories or epics it needs; stakes — from a hobby project to regulated software — decide how much planning and sign-off happen up front.

**Spike:** A time-boxed investigation ticket whose result is an answer, not code. It has an approach and a "Verify:" check, and defaults to `hitl`.

**Story:** One complete capability, verifiable end to end, even if building it takes more than one session. A refined story holds a description, EARS requirements, invariants and boundaries, and a verification matrix. One build per story.

**Ticket tree:** BMad's planning structure: Program (optional) > Initiative > Epic > Story, bug, or spike. Each level has its own file, and the ticket is the spec. It replaces version 6's `epics.md` and `sprint-status.yaml`. Stored as files in the repository by default, or published to GitHub Issues, Jira, Linear, Notion, or Trello.

**Triage:** The step after review that inspects every finding on its merits: noise is dismissed with a reason, and confirmed findings become a **patch** (one clear fix), a **defer** (a real bug that existed before the change), or a **decision needed** (several reasonable fixes, with a recommendation).

**Unattended build:** A build with nobody watching (`bmad-build-auto`), driven by Amelia's `UNATTENDED` mode or an orchestrator such as BMad Loop. It stops with `blocked` and a reason when it cannot continue safely.

**Walkthrough:** A guided human review of a change (`bmad-walkthrough`), one chunk at a time, grouped by concern rather than by file. It replaces version 6's checkpoint preview.

**Workspace:** The folder that holds `_bmad/` and the output folder. For a single repository, that is the repository itself; for several, a shared parent folder or a linked workspace, set during `/bmad setup`.

---

*Build More. Architect Dreams.*

*BMad Method v7.2.1 — docs.bmad-method.org*
*GitHub: github.com/bmad-code-org/BMAD-METHOD*
*License: MIT — Free for everyone, always.*
