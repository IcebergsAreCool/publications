# Chapter 22: Common Questions and Pitfalls

This chapter collects the questions that come up most often when teams adopt BMad, and the habits most likely to undermine its value. The Q&A section is for reference: jump to the question that matches your situation. The second half covers the ten mistakes seen most often in BMad projects, a way to diagnose what went wrong, and the problems BMad is the wrong tool for.

When your question is not here, ask the BMad Agent first. It reads your installed modules and your active initiative, so its answer fits your project rather than a generic one:

```text
/bmad The build keeps asking me product questions. What am I doing wrong?
```

If the agent cannot answer, point an agent-capable coding tool at the BMAD-METHOD repository and ask a concrete question, or bring what you found to the community's help forum on Discord.

---

## "Do I always need to go through all four activities?"

No. The four activities — Clarify, Plan, Build and verify, Learn and adjust — are kinds of work, not a sequence of phases you must complete. BMad sizes the process to the work. A typo fix goes straight to `bmad-build`, which takes the one-shot route for small, simple changes. A new product goes through all four activities, with several epics and a retrospective after each.

The useful question is not "which activities am I required to do?" but "what is still unclear, and what would it cost to get wrong?" A practical heuristic:

- If you cannot state the change in two or three sentences without hedging, it needs at least a ticket.
- If the change makes a decision that other stories will depend on — a data format, an API convention, a security boundary — it needs Winston and a decision record before the stories are sliced.
- If nobody can say what problem the work solves, it needs Clarify.
- Clarify is optional when the problem is already well understood.

Chapter 10 covers small changes, and Chapter 6 covers how size and stakes decide how much planning a piece of work deserves.

## "Can I change my plan mid-project?"

Yes, and BMad expects you to. Requirements change when people see working software. What matters is that the change flows through the documents that created the plan.

Tell Sofia "this changed, what now", and say what shifted and where the decision came from. She reads the affected specification, its history, its stories, the linked PRD, UX, and architecture files, and the work already done. She tells you whether the requirement itself changed or only how it is delivered, names the builds to pause and the documents that no longer hold, and proposes options: adjust the remaining stories, add a follow-up story, roll back built code, or cut scope. You decide.

Three rules make this safe:

- Requirement IDs stay stable. Sofia updates a changed requirement in place and tells you which stories are now stale.
- Finished stories are never silently rewritten. They remain the historical record, and a new story carries the change.
- When the change breaks a PRD, a UX design, or shared architecture, Sofia stops and lists the fresh chats you need — John, then Sally, then Winston — with a brief for each. She never edits their files herself.

Informal scope changes remain the most common source of documentation debt. A verbal agreement in a meeting, a chat message that changes a requirement, a pull request comment that introduces new behaviour: if none of these reach Sofia, the documents drift away from the code. Future stories are written against stale assumptions, and a developer six months from now reads an architecture that no longer describes the system.

## "I have an existing project. Can I use BMad?"

Yes. Version 7 reverses the old advice to document the whole codebase before starting. Agents read source code more accurately than prose descriptions of it, so the first step is small: run `bmad-project-context`, which writes a short block of conventions, build commands, and known pitfalls into `AGENTS.md`. Then learn the code you are about to touch with `bmad-walkthrough` or `bmad-deep-recon`, and make a first small change with `bmad-build`.

You do not need to document everything before you start. Bring in architecture where you are about to change it, and let coverage grow with the work. Chapter 9 covers existing codebases in full.

## "The AI keeps making decisions I didn't ask for."

Usually the agent is filling a gap with a generic default. There are three places to close it, depending on what kind of gap it is:

- **A repository convention** belongs in the `AGENTS.md` block that `bmad-project-context` maintains. Every coding and review session reads it.
- **A decision that binds several stories** belongs in Winston's architecture, as a decision record with a rule a reviewer can check.
- **A requirement of this story** belongs in the story file, as an EARS requirement with a verification check.

For our Quarkus service, typical gaps look like this:

- **Injection style.** The agent uses field injection with `@Inject` where the codebase uses constructor injection.
- **Error response format.** The agent invents custom error objects where the API returns RFC 7807 problem details.
- **Test conventions.** The agent writes tests with a mocking library the project does not use.

Do not try to predict every such mistake in advance. The `AGENTS.md` block keeps only facts that are expensive to rediscover or that an agent learns only after a mistake. Record a pitfall as soon as an agent actually makes it: run `bmad-project-context` and describe what went wrong.

The plan is the other guard. On the full route, `bmad-build` stops at Checkpoint 1 with a plan that shows how it intends to make the change. Read it. A wrong decision found in the plan costs a sentence; the same decision found in review costs a rebuild.

## "The agent is not following my preferences."

Start with a fresh chat. Continuing a long conversation into a new task is still the most common operational mistake: old context dilutes focus and carries assumptions from the previous task into the next one. BMad's skills are built around this. A build can stop after the plan so you continue in a fresh chat, and its reviews run in independent subagents that did not write the code.

If the problem persists in fresh chats, the preference is probably not written anywhere the agent reads. A preference stated in one chat is gone in the next; documents are the memory, not conversation history. Where it belongs depends on what it is:

| Preference | Where it goes |
|---|---|
| A repository convention, for every agent and every coding tool | `AGENTS.md`, through `bmad-project-context` |
| How one BMad agent should behave — a persistent fact, a working style | An agent override created with `bmad-customize` (Chapter 13) |
| How one skill should run — default review depth, an extra review lens | A skill override in `_bmad/custom/<skill>.toml`, created with `bmad-customize` |
| A personal setting you do not want to impose on the team | The `.user.toml` variant of the same file |

When an override seems to have no effect, ask `bmad-customize` to inspect your overrides. The most common cause is a file name that does not match the skill's directory name exactly: `bmad-agent-dev.toml` works, `bmad-dev.toml` does not.

## "My documents are getting too large."

Large documents cost tokens and dilute attention. Version 7 has one tool for this: `bmad-shard-pro`. Give it a document of more than about 50 KB, and it recommends one of three outcomes — leave the document alone, split it into section files, or add a table of contents that lets agents read only the sections they need. The version 6 tools for this job (`bmad-distillator`, `bmad-index-docs`, and `bmad-shard-doc`) are gone. Chapter 17 covers `bmad-shard-pro` and how to keep documentation small in the first place.

Often the better fix is structural. A PRD that keeps growing may be several epics' worth of detail that belongs in epic PRDs, written just in time during epic inception. An architecture that keeps growing may be recording decisions that do not cross any boundary and so do not need recording at all (Chapter 7).

## "Do I need to be a developer to use BMad?"

No. You do not need to write code to work with Mary in Clarify or with John and Sofia in Plan. A product manager can review an architecture decision and a story breakdown without having written them, and Sofia can tell you in plain language what is blocked, in progress, and ready. Building is where hands-on technical work happens, and even there a non-developer can read the walkthrough of a change.

Non-technical stakeholders contribute most by questioning the artefacts: are the requirements complete, does each epic deliver a capability someone wants, does the retrospective's verdict match what users see? Chapter 20 covers this role, and the Founder module covers the business side for founders.

## "How is this different from asking a chat AI to build my app?"

Structure and context. Asked to "build my app," an AI produces something generic. BMad builds context in stages, so when `bmad-build` starts a story it has the ticket with its requirements and verification checks, the epic and its decisions, the shared architecture, and the conventions in `AGENTS.md`. It knows what to build, why, and in the conventions of your codebase.

The other difference is accountability. A raw AI session leaves no record of what was decided and why. A BMad project leaves the PRD, the decision records, the tickets with their dated decisions, and a build plan for every change. When something goes wrong — and eventually something does — you can trace it back to the decision that caused it and see what was known at the time.

## "How do I keep token use down?"

Token use matters for cost and for the health of the context window. The practices that save the most, roughly in order:

- **A fresh chat for every task.** Accumulated conversation is the largest source of wasted tokens.
- **A lean `AGENTS.md`.** Every line is read in every session for the life of the project. Ask `bmad-project-context` to audit the block when it feels bloated; the audit re-checks every claim and prunes lines that no longer change behaviour, so the block ends the same size or smaller.
- **Right-sized builds.** A build session has one goal of roughly 500 changed lines, excluding tests. When a request mixes two goals, `bmad-build` offers to split the second one out.
- **Right-sized review.** The default quick review suits most changes. Save thorough reviews, with their parallel lenses, for changes where the stakes justify them.
- **Split large documents.** Run `bmad-shard-pro` on planning documents of more than about 50 KB so agents load only what they need.

A short `AGENTS.md` read in fifty sessions costs far less than a long one read in the same fifty. Lean and precise beats comprehensive.

## "Skills do not show up, or a skill does nothing."

Work through these in order:

1. Confirm that skills are enabled in your coding tool's settings, then restart it or reload the window.
2. Confirm the skill folders exist in your tool's skills directory — `.claude/skills/` for Claude Code, `.agents/skills/` for most other tools.
3. If expected skills are missing, install the module again with `--skill '*'`, for example `npx skills add bmad-code-org/BMAD-METHOD/skills/method --skill '*'`, then run `/bmad setup`.
4. Run `/bmad status` in chat to check installed modules and versions, or `npx bmad-method status` in a terminal to check for missing dependencies.

If a module you removed still shows up, ask the BMad Agent to remove it; it previews what it will delete first. If `/bmad` works but one skill does not, the installation is fine and the problem is that skill's files: update the module and run `/bmad setup` again.

## "The code review found nothing. Is that good?"

Sometimes. On a small change, a clean review is normal. On a complex story after a long implementation session, it is a warning sign. Check three things:

- **Did the review know the intent?** Review quality depends on knowing what the change is supposed to do. Without the ticket or the plan, reviewers can only check the diff against itself.
- **Was it a quick review?** A thorough review runs several lenses in parallel, each looking for a different kind of problem. Ask for one when the stakes justify it.
- **Did it run in a fresh context?** A reviewer that shares the implementer's context inherits its blind spots. `bmad-code-review` in a fresh chat sees only what the code actually says.

## "A team member skipped planning and pushed code directly. What now?"

Treat it like any other mid-flight change. Tell Sofia what happened and what was built. She names the documents that no longer hold and proposes options; if the code introduced a new pattern or crossed an architectural boundary, update the architecture with Winston first. Do not write a story after the fact that pretends the work was planned. Record what happened honestly, including the divergence, as a dated decision.

`bmad-walkthrough` helps you understand what was actually changed before you decide. Then use the retrospective to discuss why planning was skipped and what would prevent it next time. One unplanned change is easy to recover from. Undocumented divergences that accumulate over many stories are not.

## "How do I onboard a new developer to a BMad project?"

Point them to four things, in this order:

1. The **architecture spine** — what the system is, and the decisions that bind it.
2. **`AGENTS.md`** — how this codebase does things, and the pitfalls agents have already hit.
3. The **initiative file and the ticket tree** — what is being built and where each epic stands. Asking Sofia "what's next?" gives the same in a short summary.
4. **`bmad-walkthrough`** on a recent pull request — how a real change looked in this codebase.

Then let them ask `/bmad What's next?`. These documents give a new developer, in a day, context that would take weeks of conversation to gather informally.

## "We are on version 6. Should we upgrade? Where did my workflows go?"

Version 7 is a ground-up rebuild, and most version 6 workflows have a different name or a different owner. Appendix B maps every retired version 6 skill to its version 7 replacement, and Chapter 23 walks through the upgrade, including `bmad migrate method`, which moves your planning documents, `epics.md`, and `sprint-status.yaml` into the ticket tree. If you use Game Dev Studio, stay on version 6.12 for now (Chapter 21).

---

## The Ten Most Common BMad Mistakes

> **How to use this section:** If something feels wrong with your BMad project, scan this list first. The cause is usually one of these ten patterns. Each entry names the mistake, explains why it hurts, and points to the fix.

### Mistake 1: Skipping fresh chats

The most common and most damaging operational mistake. A review in the same context as the implementation shares its assumptions and misses what an independent reviewer would find. A build continued in a chat full of an earlier task carries that task's assumptions with it. Open a new chat. It takes fifteen seconds.

### Mistake 2: Treating `AGENTS.md` as a one-time setup — or as a dumping ground

The `AGENTS.md` block is a living document. Record a pitfall as soon as an agent makes a real mistake, and when the same mistake shows up in two stories or reviews, it belongs there for certain. The opposite mistake is just as costly: a block stuffed with repository tours and technology summaries that agents could read from the code. Every line is read in every session. Audit it when it feels bloated.

### Mistake 3: Slicing stories before the shared decisions are made

Stories sliced before the architecture exists are written in a vacuum. They say "implement the authentication service" rather than naming the boundary, the endpoint, and the decision they must follow. They need rewriting once the architecture arrives, so the work is wasted. This is why Sofia, before slicing an epic, checks whether it needs technical alignment and offers a fresh chat with Winston for contracts, schemas, migrations, or state flows: settle the decisions that several stories depend on, then slice (Chapter 7).

### Mistake 4: Pushing an architectural change through the small-change route

The one-shot route is for small changes that fit existing patterns — roughly 100 lines in up to five simple files. A change that introduces a new pattern — a new service, a new integration, a new way of handling errors — needs a decision record from Winston, a ticket, and possibly a line in `AGENTS.md`. Squeezing it into a small change produces inconsistent patterns and undocumented decisions.

### Mistake 5: Approving the plan without reading it

On the full route, Checkpoint 1 shows you the plan, its risk score, and any open questions before a line of code is written. Approving it unread throws away the cheapest point at which to correct a build. Five minutes reading the plan — does it match the ticket, does it follow the architecture, is anything missing? — is worth more than an hour of review later.

### Mistake 6: Treating `built` as `done`

A build stops at `built`: the code is written, verified, and reviewed. Only a person, or automation a person has set up for the purpose, marks a story `done`. The difference is where human judgment enters. A team that marks stories done automatically has removed the one check that no build can perform on itself.

### Mistake 7: Skipping retrospectives

Every story passed its own review, but no single review sees the epic as a whole. The retrospective does: it inspects the commits, diffs, and plans against the epic's criteria and records a verdict. It is also the mechanism that keeps `AGENTS.md` accurate over time. Teams that skip retrospectives watch the agent make the same kind of mistake across several epics, because the lesson from the first time was never recorded.

### Mistake 8: Making scope changes informally

A scope change agreed in a meeting but never brought to Sofia is a change the planning documents do not reflect. Future readers of the PRD find requirements that no longer hold; future stories are written against a plan that no longer describes the product. Bring every change to Sofia, however small it seems — it takes one sentence.

### Mistake 9: Letting deferred work pile up

Builds stay focused on one goal, so real issues outside the current story go to `deferred-work.md` instead of derailing the session. Nothing turns those items into tickets automatically. A team that never reviews the file accumulates known bugs nobody owns. Before planning the next epic, review it with Sofia, so every item becomes a story or a backlog bug, or is dropped with a reason.

### Mistake 10: Expecting the agent to know what you did not write down

The agent knows what is in the documents. It does not know what is in your head, in your chat messages, or in last Tuesday's conversation with the architect. If something matters to the implementation, it belongs in the ticket, the architecture, or `AGENTS.md`. "But surely the agent should know that we always…" is a sign that the convention is missing from `AGENTS.md`.

---

## Diagnosing Common Failure Patterns

When BMad is not producing the results you expect, the problem usually falls into one of three categories:

**Context problem.** The output is technically correct but wrong for this project. Symptoms: naming that differs from the rest of the codebase, tests in a different style, inconsistent error handling. Cause: `AGENTS.md` or the architecture is missing a convention or a decision. Fix: record it with `bmad-project-context` or Winston, then rebuild the affected change in a fresh chat.

**Specification problem.** The output is correct for the specification but not what you wanted. Symptoms: the review passes but the behaviour is wrong; the acceptance criteria are met but users cannot do what they need. Cause: the ticket or the PRD was underspecified. A build that keeps stopping at Checkpoint 1 with product questions is reporting the same gap. Fix: take the gap to Sofia (or John, if the PRD is wrong) and rebuild against the corrected story.

**Process problem.** Results vary unpredictably across sessions. Symptoms: quality differs from story to story, the same kind of review finding keeps returning, mid-flight changes are constant. Cause: fresh chats are not used, retrospectives are skipped, or lessons are not recorded. Fix: a fresh chat for every task, a retrospective after every epic, and recurring lessons recorded in `AGENTS.md`.

Most BMad problems are context or specification problems, not process problems. The most useful diagnostic question is: "Did the agent have the information it needed to produce the right output?" If not, the fix is to supply that information — in the right document, in the right place.

---

## When to Escalate Beyond BMad

BMad is a strong framework, but not the right tool for every problem. Knowing when to step outside it prevents wasted effort.

**Legal and regulatory decisions.** Agents can flag that a regulatory requirement exists and route it to a person. They cannot make legal interpretations. When a requirement touches GDPR, HIPAA, financial regulation, or another legal domain, a qualified lawyer or compliance specialist must review the interpretation — not an AI agent.

**Production incident response.** During an active incident, structured process is usually too slow. Triage with whatever tools are fastest. Afterwards, use BMad for the analysis: Winston's postmortem template for a blameless review, `bmad-deep-recon` and `bmad-walkthrough` to understand the code involved, and a bug ticket for the fix (Chapter 14).

**Evaluating new technology.** `bmad-deep-recon` gathers cited evidence from public sources, and Winston's technology evaluation template structures the comparison. But for a critical decision about a technology that is too new, too specialised, or too specific to your organisation for public evidence to be reliable, build a prototype and test it. Trust primary evidence over agent analysis.

**People problems.** BMad cannot diagnose or fix problems caused by team dynamics, organisational culture, unclear leadership, or individual performance. When a BMad project struggles and the cause is human rather than technical, the framework cannot solve it.
