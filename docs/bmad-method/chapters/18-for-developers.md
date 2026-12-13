# Chapter 18: BMad for Developers

*This chapter is written for developers: the people who build the stories, review the diffs, and in the end produce the software that all the planning exists to enable.*

It covers the developer's whole experience in BMad version 7. That includes the daily rhythm of building, how to read a story file and the documents behind it, the fresh chat rule, what to do when the plan turns out to be wrong, and the habit that turns every agent mistake into a rule the next session follows.

## The Developer's Experience in BMad

From a developer's point of view, BMad closes the most frustrating gap in software work: the gap between what was asked for and what you need to know to build it. A traditional ticket leaves too much unsaid. A BMad story says what must be true when it is done, in numbered, testable requirements, and it links the decisions and designs that constrain it.

By the time a story reaches you, the work around it has been clarified and planned. The PRD sets its outcomes and invariants, Winston's architecture settles the shared decisions, Sally's design fixes the screens, and Sofia has written the story just in time, when its epic started. You are not interpreting a vague request. You are building a bounded capability with its context already assembled.

Version 7 also changes *what* the story does not tell you. It no longer lists the files to touch or the tasks to do. That planning happens in your build session, against the code as it is today, and you approve it before any code is written. The story says *what* and *why*; the build plan, made fresh each time, says *how*.

BMad does not remove developer judgment. It removes the wrong kind of mental load — the background worry of "am I building the right thing?" — so you can concentrate on building it well.

---

## Your Primary Agent: Amelia

Amelia (`bmad-agent-dev`) is your counterpart for building and verifying. You can talk to her in plain language or use one of her optional menu codes:

| Code | What it covers | Skill behind it |
|---|---|---|
| `BUILD` | A story, bug fix, or change built with you present; a build resumed or given another pass | `bmad-build` |
| `UNATTENDED` | Ready tickets built with nobody watching, one run each; a blocked run read and retried | `bmad-build-auto` |
| `REVIEW` | Agents review a built ticket, pull request, branch, or diff | `bmad-code-review` |
| `WALKTHROUGH` | A change or unfamiliar code walked through with you, block by block | `bmad-walkthrough` |
| `TESTS` | API and end-to-end tests for features that already work | `bmad-qa-generate-e2e-tests` |
| `RETRO` | A finished epic judged as a whole against the evidence it left | `bmad-retrospective` |

```text
/bmad-agent-dev I want to add dark-mode persistence to user settings. Should I build this directly or plan it first?
```

When you already know which skill you want, run it directly in a fresh chat: `/bmad-build 1.2`. Amelia is most useful when you are unsure which route fits, and least necessary when you are not.

---

## What a Developer Day Looks Like in BMad

A day of building has a clear, repeatable rhythm. There is no doubt about what to work on next and no vague ticket to decode.

**1. Ask what is ready.** Ask Sofia "what's next?" She groups the open tickets into four lists: blocked, in progress, ready to refine, and ready to start. A story is ready when its prerequisites are finished and its requirements are approved.

**2. Open a fresh chat on a clean tree.** Every build starts in a new session, with no uncommitted changes left over, on the branch your team uses for the epic or the story. If the branch name contains the ticket reference, such as `story/1.2-password-reset`, `bmad-build` detects the story by itself.

**3. Read the story — five minutes, every time.** Read the requirements, the invariants, and the verification table before the agent does. If something is unclear, say so now. A question at this point costs a minute; an ambiguity discovered halfway through a build costs the build.

**4. Build it.**

```text
/bmad-build 1.2
```

`bmad-build` reads the story, its epic, and the linked designs and decisions, investigates the code silently, and writes a plan. On the full route it stops at **Checkpoint 1** with the plan: approve and continue, approve and stop, or review the plan first. The plan is your best chance to steer cheaply, so read it. When you approve, a fresh implementation subagent builds from the plan alone, runs the verification commands, and an independent review checks the diff. Triage patches what is clear, defers pre-existing bugs, and asks you about real decisions. The story ends at `built`, with a local commit.

**5. Inspect the result.** Read the summary, then decide how much more checking the change deserves. For anything you do not fully understand, ask for a walkthrough. For a high-risk story, run another review pass at `thorough`, or add API and end-to-end tests.

**6. Mark it done — yourself.** No agent marks a story `done`. When you are satisfied, tell Sofia; she records it. That decision is yours on purpose (Chapter 8).

**7. Close the epic with a retrospective.** When the last story of an epic is built, run `bmad-retrospective` before starting the next epic, then close the epic with Sofia.

---

## The Fresh Chat Rule — Why It Matters for Developers

The fresh chat rule is the most important operational habit in BMad, and it matters most for developers, because build sessions are the longest and the most context-heavy.

In a long chat, every message carries the whole conversation. A session that built one story and moves on to the next carries thousands of tokens of drafts, abandoned approaches, and exploration that the next task does not need. Worse, it carries *assumptions*. A reviewer that watched the code being written is anchored to the writer's view and less likely to see what an independent reader would.

Version 7 builds the rule into its skills. On the full route, `bmad-build` hands implementation to a subagent that reads only the plan and the files it lists. The review lenses start without any conversation history. Your part of the rule is simple:

**Practical rule:** one story, one build chat. Reviews, walkthroughs, and the next story each get their own.

---

## Understanding Your Context Documents

Every build reads a small set of files. Knowing what each holds tells you where to look when something seems wrong:

**The story file** (`tickets/story-<slug>.md`) — your brief. A description, flat EARS requirements with IDs, the invariants and boundaries it must respect, a verification table, references, and notes with assumptions, open questions, and dated decisions.

**The epic file** (`epic-<slug>.md`) — the capability the story is part of: its objective, its requirements, and what is out of scope. Stories trace their requirements to it.

**The design and architecture files** — the screens and states from Sally (`DESIGN.md`, `EXPERIENCE.md`) and Winston's decisions: the initiative's architecture spine with its `AD-n` decisions, and the epic's technical design. The story's `context:` frontmatter lists exactly which ones apply.

**`AGENTS.md`** — the project's rules for agents: commands and their caveats, conventions that differ from the defaults, policy the code cannot express, and pitfalls earlier agents fell into. Every session loads it, and every review checks the diff against it.

**The build plan** (`story-<slug>-plan.md`) — the session's own plan: the intent, frozen once you approve it, the code map, the tasks, the verification commands, and the status from `draft` through `built`. It is also where review findings are recorded.

**`deferred-work.md`** — real problems found along the way that do not belong to this story. They are kept so they do not vanish, and reviewed with Sofia before the next epic.

There is no `sprint-status.yaml` and no `project-context.md` in version 7. The ticket tree holds the status, and `AGENTS.md` holds the rules.

---

## Reading Story Files Like a Professional

A refined story has a fixed shape. Each part tells you something specific:

**Frontmatter** — `covers` lists the epic requirements the story delivers, `invariants` the binding `INV-N` rules, `okrs` the outcomes it moves, `context` the designs and decisions to read, `after` its prerequisites, and `risk` how much damage a mistake would do. A `hitl: true` flag means a person carries out part of the work.

**Description** — what works when the story is done, in a sentence or two. If you cannot explain the story in your own words after reading it, stop and ask.

**Requirements** — the definition of done. Each is one atomic EARS rule with an ID, such as `E01-REQ-05`: *WHEN a user submits an unknown email address, the reset form shall show the same confirmation as for a known address.* Every requirement must be verifiable; if one is not, flag it before building.

**Invariants and boundaries** — what must not break, and what the story explicitly does not do. This part keeps you from building the next story's features in this one.

**Verification** — the condition, the expected result, and how to verify it, row by row. It is the closest thing to a test plan the story contains, and the build uses it.

**Notes** — assumptions, open questions, and dated decisions. A decision recorded here overrides your memory of a conversation.

Two other kinds of leaf ticket appear in the tree. A **bug** adds the reproduction steps, a cause hypothesis, EARS acceptance criteria, and a severity from P0 to P3. A **spike** — a time-boxed investigation — adds an approach and the criteria that prove it is finished, and by default involves a person.

---

## Small Changes Skip the Story

Not every change needs a ticket. When the change is clear, bounded, and fits one session — about 500 changed lines, tests excluded — give it straight to `bmad-build`:

```text
/bmad-build Viewers get a 500 instead of a 403 on the role management page; fix it.
```

Changes of about 100 lines or fewer, in up to five simple files, take the **one-shot** route: a compact plan, then straight to implementation, with no separate approval stop. Larger changes take the **full** route and stop at Checkpoint 1. Chapter 10 covers this in detail. Do not skip the story when the change introduces a new pattern, crosses an architecture boundary, touches a security-critical path, or needs coordination across an epic. When in doubt, a ticket costs a few minutes with Sofia. Building the wrong thing without one costs far more.

---

## When the Plan Turns Out to Be Wrong

Real projects drift from their plans. A library behaves differently than expected, an infrastructure constraint appears that nobody wrote down, a stakeholder changes a requirement after the stories are written. When this happens, do not quietly work around it.

There are two cases:

- **The build finds a gap.** On the full route, when its investigation leaves gaps only a person can answer, `bmad-build` asks numbered questions with options before planning. Answer them. If the answer changes a requirement, the change belongs in the story, not only in the chat.
- **The requirement itself changed.** Tell Sofia: "this changed, what now". She reads the affected tickets, the documents above them, and the work already finished, explains whether the requirement changed or only its delivery, and proposes options. Finished stories are never silently rewritten; a new story carries the change. When the change reaches the PRD, the design, or the architecture, she lists the fresh chats you need — John, Sally, Winston — in order (Chapter 8).

Version 6 had a `correct-course` workflow for this. In version 7 it is one of Sofia's jobs, and the habit is the same: surface the divergence, decide it deliberately, and let the documents follow.

> **Warning:** Silent workarounds are the most expensive mistake a developer can make in BMad. A five-minute conversation with Sofia is always cheaper than a code base that no longer matches its stories, its decisions, or its architecture.

---

## Tests and Coverage

`bmad-build` writes unit tests with the change and keeps the existing suite green; the verification commands in the plan must pass. When a feature works, ask Amelia for `TESTS` to add API and end-to-end coverage in your existing framework. For a Quarkus backend that means JUnit and RestAssured. For the Angular frontend, whatever runner the project already uses, with locators by role, label, and text. Each scenario carries the requirement ID it covers.

Good test habits in a BMad project:

- Every requirement in the story has at least one test that would fail if the requirement broke.
- Error paths — validation failures, `401`, `403`, conflicts — are tested alongside the happy path.
- Every access rule has a test proving that a stranger is refused.
- Test names read as feature documentation: a failing test says what broke.

For risk-based test planning, acceptance tests written before the code, and release gates, add the TEA module (Chapter 15).

---

## Retrospectives — Learning After Each Epic

When an epic's last story is built, `bmad-retrospective` checks the epic as a whole. It compares the code and tests against every traced requirement, invariant, and OKR measurement, runs review lenses across the epic's whole diff, and looks for repeated mistakes across the stories. It ends with a verdict and writes `epic-<slug>-retrospective.md` (Chapter 8).

The lasting value is in what you do with the lessons. If a lesson lands only in the retrospective report, the next epic's agents repeat it. If it lands where the next sessions read it, every later session inherits it:

- A mistake agents keep making becomes a pitfall in `AGENTS.md` — run `bmad-project-context` and record it.
- A rule a tool can check becomes a linter rule or an architecture test.
- A missing requirement becomes a ticket.

---

## Developer Anti-Patterns to Avoid

**Anti-pattern 1: Building without reading the story.** The invariants and boundaries are there for a reason. Skipping them produces scope creep and stories that fail review.

**Anti-pattern 2: Approving the plan without reading it.** Checkpoint 1 is the cheapest moment to catch a wrong approach. "Approve and continue" on autopilot turns the checkpoint into a formality.

**Anti-pattern 3: Reusing a chat.** Building the next story, or reviewing, in the chat that built the last one brings the last one's assumptions along. Fresh chat, every time.

**Anti-pattern 4: Taking the small-change route for architectural changes.** The moment a change introduces a new pattern, it needs a story and, often, a decision from Winston — because the next story will copy whatever this one does.

**Anti-pattern 5: Silently working around planning gaps.** When a story is unclear, when the architecture does not cover a case, when a prerequisite is wrong, say so. A short conversation with Sofia costs far less than building the wrong thing.

**Anti-pattern 6: Treating `built` as `done`.** `built` means the agent finished and the checks passed. `done` means a person looked and accepted it. Skipping that step removes the one human judgment the process depends on.

---

## BMad and Your Existing Tools

**Version control:** `bmad-build` commits locally on your current branch and never pushes without your permission. `_bmad-output/` — the ticket tree, the plans, the decisions — is committed with the code, so a pull request carries the story that explains it.

**Issue tracking:** The ticket tree lives in the repository by default. If your team uses GitHub Issues, Jira, Linear, Notion, or Trello, Sofia can publish tickets there and keep them in sync, with the story file staying the detailed spec (Chapter 6).

**CI/CD pipelines:** The tests that builds and the QA skill write run in CI without changes. `bmad-code-review` can review every pull request in a pipeline, non-interactively, and in `no-code` mode if the bot must not change code (Chapter 8). TEA adds release gates (Chapter 15).

**Tools and knowledge:** Customizations can give Amelia persistent facts — "read `docs/api-standards.md`" — and extra activation steps, for example to look up library documentation through a connected tool before planning. Shared knowledge sources such as a wiki can be configured once for the team (Chapter 13).

---

## The Developer as Architecture Guardian

Every story either reinforces or erodes the architecture. Reinforcement happens when the code applies Winston's decisions — the `AD-n` rules in the spine and the epic design — precisely and consistently. Erosion happens with a shortcut, a different pattern, or a "just this once" exception that no decision records.

The most damaging erosion is silent: a developer builds something slightly differently from a decision, because the difference seems minor. Over many stories, minor differences add up to a codebase that no longer matches its architecture. The next developer reads the spine and finds a different system from the one that exists, and so does every agent that plans against it.

The norm BMad asks of developers: if a change would deviate from an architecture decision in any way — even a way that seems obviously right — stop. Either the decision is wrong, and Winston updates it in a fresh chat, or the deviation is wrong, and the code follows the decision. The review lenses help here, because they check the diff against the plan and the linked decisions. They can only check what was written down, though.

---

## Pairing BMad with Your Existing Practices

BMad is designed to work alongside your existing practices, not to replace them.

**Git workflow:** BMad has no opinion on your branching strategy. One branch per epic is the most common; one branch per story suits teams that prefer small pull requests; worktrees let two people or two agents build independent epics in parallel. Put the ticket reference in the branch name — `story/1.2-password-reset` — and `bmad-build` finds the story by itself.

**Pull requests:** Agent review complements human review; it does not replace it. The agent review catches correctness problems, broken rules, missing tests, and drift from the stated intent. Human review catches what needs the team's context and judgment. Run the agent review first, and let the human reviewers see its findings alongside the code.

**Pair programming:** One person reads the plan and steers the agent, the other reads the code as it lands. Human pair, agent, and story file together work well for complex stories and for bringing junior developers up to speed.

**Test-driven development:** The story's requirements are already the test list. If you want failing tests before any code, TEA's red mode writes acceptance tests from the story before the build implements it, and a small customization makes that the default for every full build (Chapter 15).

---

## Growing as a Developer Inside BMad

BMad is not only a process improvement; it is a learning environment. Developers who engage with it seriously build skills that serve them whether or not they keep using it.

**Reading decisions, not just code.** Every story points at the decisions that constrain it. Over time you get quick at finding the relevant decision, understanding why it was made, and applying it.

**Writing precise requirements.** EARS requirements force the question "what exactly is true when this is done?" before any code exists. Developers who read and review many of them become better at scoping their own work and at spotting a vague request immediately.

**Reviewing like an adversary.** The review lenses — the blind read, the boundary walk, the search for untested behavior, the check against intent — are a curriculum in what to look for. Developers who read many triaged findings start asking the same questions of their own code before they commit it.

**Writing for readers.** The editorial lenses and the facilitated documents (Chapter 17) build an instinct for clear structure and plain prose. That instinct shows up in better commit messages, pull request descriptions, and READMEs.

---

## Debugging Without a Forensic Workflow

Every developer eventually meets a failure that defies simple diagnosis: a production problem with ambiguous logs, a test that fails now and then for no obvious reason, a slowdown that matches no recent change. Version 6 had a forensic investigation workflow for these. Version 7 removed it, and spreads the job across tools that fit each kind of problem:

- **A reproducible bug** becomes a bug ticket with reproduction steps, a cause hypothesis, acceptance criteria, and a severity. `bmad-build` then investigates the code before it plans the fix.
- **An unclear failure** becomes a spike: a time-boxed investigation ticket whose result is an answer, not code.
- **A question about how the code behaves** goes to `bmad-deep-recon`, whose codebase analyses cite lines and commits and can be handed to `bmad-build` as evidence.
- **An incident in production** gets a blameless postmortem with Winston (Chapter 14).

The discipline that made the old workflow valuable still applies, whichever tool you use:

1. **Collect evidence.** What do the logs, the metrics, and the recent changes say for certain? Keep evidence separate from guesses.
2. **Form testable hypotheses.** "The connection pool is exhausted under load" can be tested. "Something is wrong with the database" cannot.
3. **Rank them.** Start with the hypothesis that explains the most evidence with the fewest assumptions.
4. **Run the smallest test that decides.** For each hypothesis in turn, find the cheapest experiment that confirms or refutes it.
5. **Record the result where it will be found.** The confirmed cause and the evidence trail belong in the bug ticket or the spike, which the fix's story then cites. If the cause reveals a gap in the architecture, Winston records a decision. If it reveals a trap agents keep falling into, it becomes a pitfall in `AGENTS.md`.

The last step is what turns debugging into learning. An investigation that lives only in a chat helps once. An investigation that lands in the ticket tree, the decisions, or `AGENTS.md` helps every developer and every agent who meets the same problem later.
