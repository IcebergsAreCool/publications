# Chapter 11: Unattended Builds — `bmad-build-auto` and BMad Loop

Once an epic's architecture and code patterns are settled, you do not have to sit beside every routine story. This chapter covers BMad's unattended building: `bmad-build-auto`, the worker that builds one story with nobody at the keyboard; Amelia, who can drive a batch of them from a chat; and BMad Loop, an optional orchestrator that runs whole epics from the terminal. It also covers the boundaries — what unattended runs will not do, and why that is the point.

## From Story Automator to Three Layers

Version 6 offered unattended implementation through a separate Story Automator module, which itself ran as an AI session that spawned and supervised other sessions. Version 7 splits the job into three layers, each with one responsibility:

| Layer | What it does | What it never does |
|---|---|---|
| **The worker** — `bmad-build-auto` | Builds exactly one ticket per run: clarify, plan, implement, review, commit, and stop with a clear status | Pick the next ticket, loop over a backlog, mark anything done |
| **The driver** — Amelia in a chat | Runs the ready stories of an epic one at a time, skipping and pausing where you told her to, and reports back | Decide product questions for you |
| **The orchestrator** — BMad Loop, or your own script or CI job | Picks tickets in build order, launches a fresh worker session for each, verifies, commits, and moves on | Let a language model decide whether the loop continues |

The separation matters. Implementation needs judgment, which belongs in a model working from a clear intent. Orchestration — "run this ticket, check the result, run the next if it passed" — is mechanical, and mechanical work is safest when it is done by ordinary code or by a person, not by a model narrating its own progress.

## When Unattended Runs Work

An unattended run succeeds when the codebase and the ticket leave no product guesswork behind:

| Mode | Best fit |
|---|---|
| Unattended, with `bmad-build-auto` | Follow-on stories after the foundational patterns exist in the repository; stories with atomic EARS requirements, invariants, and verification checks; well-scoped refactorings and bug fixes |
| Interactive, with `bmad-build` | The opening story of a new epic, which sets the patterns later stories copy; high-risk architectural changes; UI work where you want to steer the feel; any story marked as needing a human |

For the user management service, a reasonable split for the administration epic would be: build "an administrator finds and opens a user" interactively, because it sets the patterns for the admin screens and the Keycloak admin calls; then run "lock and unlock an account" and "assign roles with an audit entry" unattended, because they follow those patterns.

### Preparing an Epic

Unattended runs amplify whatever they are given. A story that a human developer could implement without asking a single question is the right level of detail; a story with criteria that could be read two ways will be read one way, and it may not be yours. Before starting:

- **Have Sofia review the stories** with you, so traceability, linked context files, and open questions are settled before nobody is at the keyboard:

  ```text
  /bmad-agent-po review the stories
  ```

- **Mark human work.** Any story with a real-world step — requesting a Keycloak realm from the platform team, configuring the production mail relay — gets `hitl`, and unattended runs skip it.
- **Set checkpoints** where you want them. A `plan_checkpoint` on a story pauses before coding for your approval of the plan; a `done_checkpoint` pauses after the build, before the next story starts. Sofia proposes a pre-coding pause on risky stories.
- **Settle `AGENTS.md`.** Every unattended session reads it; it is the most important thing to get right before automating (Chapter 9).

## The Worker: `bmad-build-auto`

`bmad-build-auto` runs exactly one unattended iteration per invocation: clarify and route, plan, implement, review, and write a terminal status. It is the same build as `bmad-build` with the human questions removed — where `bmad-build` would ask, `bmad-build-auto` stops.

### Safety Guardrails

Its guardrails exist so that a runaway run can never leave a half-broken repository behind:

- **Subagents are mandatory.** The worker runs independent review lenses as subagents. If your coding tool cannot launch them, the run halts immediately as `blocked`.
- **Clean tree, matching branch.** Before any code changes, the working tree must be clean and the branch must fit the epic. On success it commits locally and verifies the working copy is clean; it never pushes.
- **Repository store.** Status updates go to each story's build plan, so tickets must live in the repository store (the default).
- **Read-only tickets.** It reads the story file, the epic, the linked references, and the plans of earlier stories in the epic, but never edits a ticket file. At most it appends a one-line handoff note to a later, unstarted story in the same epic.
- **Never `done`.** It stops at `built`, so human acceptance remains an explicit decision.
- **Never chooses its own work.** You or an orchestrator pass it a specific ticket; if the required decisions are missing, it stops cleanly and says why.

### Running It

The usual way is to let Amelia drive a batch. Open a fresh chat on the epic's branch:

```text
/bmad-agent-dev Run the ready stories in this epic unattended and report back when finished or blocked.
```

Amelia checks which stories are ready, skips those marked as needing a human, honors your checkpoints, launches one `bmad-build-auto` worker per story in build order, and hands you a summary of every commit, deferred finding, and blocked story when she stops.

To run the worker on one story yourself, put the word `ticket` before its reference, so it links back to the tree and writes to the story's plan:

```text
/bmad-build-auto ticket 3.2
```

To have it draft the plan and stop for your review before writing code:

```text
/bmad-build-auto ticket 3.2. Halt after planning.
```

Inspect the plan; when it looks right, invoke `/bmad-build-auto ticket 3.2` again to implement and review it. The worker also accepts an existing plan file, a path to an intent file, or a bounded free-form request — though a request too vague to act on halts with `unclear intent`.

### Resuming from Any State

Every run reads the existing plan's status first and resumes where the work stopped: a `draft` plan resumes at planning, `ready-for-dev` and `in-progress` at implementation, `in-review` at review. A plan already at `built` gets a fresh follow-up review pass. A `blocked` or `dropped` plan is refused without writing anything, so a block is never cleared by accident. This makes interruptions harmless — a laptop that slept through the night, a crashed terminal — because the state is on disk, not in a conversation.

### How a Run Ends

Every invocation ends in one of four terminal statuses, written to the plan's frontmatter:

| Status | Meaning |
|---|---|
| `built` | Implemented, verified, reviewed, and committed locally |
| `ready-for-dev` | Only when you asked it to halt after planning, and the plan passed the readiness standard |
| `done` | Preserved when a follow-up review ran on a plan a person had already marked done |
| `blocked` | Unattended execution could not continue safely; the reason is recorded |

Alongside the status, the plan gets an **Auto Run Result** section: a summary of the change, the files changed, the review findings — patches applied, items deferred, and every rejected finding with its reason — the verification performed, and the residual risks. If the review patched a high-severity finding, or two medium ones, the run sets `followup_review_recommended`, and you should give that story a thorough `bmad-code-review` (Chapter 8) or run the worker on it once more.

The default review depth is `quick`. Ask for `thorough` on any single invocation, or make it the default with `bmad-customize`.

### Reading a Block

A `blocked` status is a safety stop, not a crash. The plan records one of a fixed set of blocking conditions. The ones you will meet most often:

| Condition | What it usually means | What to do |
|---|---|---|
| `intent gap` | Review found a defect whose root cause is in the intent itself — the story is ambiguous or wrong | Clarify the story with Sofia, then retry |
| `unclear intent` | The request was too vague to plan | Give it a ticket or a sharper request |
| `implementation verification failed` | Tests or checks failed and could not be fixed within the run | Read the output; often a missing fixture or an environment problem |
| `review repair loop exceeded 5 iterations (non-convergence)` | Each fix produced new findings | The acceptance criteria are ambiguous or the approach is misaligned — build the story interactively |
| `no subagents` | The coding tool cannot launch subagents | Use a tool that can, or build interactively |
| `matrix ambiguity` | The story's verification table could be read in more than one way | Sharpen the table with Sofia |
| `finalization left repository dirty` | Something outside the change was modified | Inspect the working tree before retrying |

An `intent gap` gets special handling, because the work done so far may be right even though the intent was unclear. The worker saves the attempted changes as a `.patch` file beside the plan, reverts the working tree to the baseline, and records the open questions. Once you have answered them, there are two paths. If the attempted reading was wrong, update the ticket and run again from planning. If it was right, make the intent explicit in the plan, apply the saved patch, and resume at review instead of re-implementing from scratch.

Sofia's "what's next?" shows every blocked story with its reason. Fix the cause, then ask Amelia to clear the block and retry — or finish the story interactively with `bmad-build`.

### Deferred Findings

Real issues the worker notices outside the current story are not fixed on the side and do not interrupt the run. They are appended to a `deferred:` list in the plan's frontmatter, each with a summary, evidence, a location, and a severity. Proposed edits to `AGENTS.md` or `CLAUDE.md` go there too: an unattended run never changes the instructions that govern the next unattended run. Amelia collects the deferred items into her summary. Nothing turns them into tickets automatically; review them with Sofia before the next epic (Chapter 8).

### After a Batch

When a batch finishes, review three things before merging or moving on:

1. **The built stories** and any follow-up review recommendations.
2. **The deferred findings**, with Sofia.
3. **The blocked stories**, each with its reason.

Then verify the finished stories — run them, read their verification tables, or walk through them with `bmad-walkthrough` — and tell Sofia which to mark done. At the end of the epic, run the retrospective as always. Unattended stories produce exactly the evidence it reads: plans, commits, review blocks, and deferred lists.

---

## BMad Loop: A Deterministic Orchestrator

Amelia drives a batch from inside a chat. **BMad Loop** (`bmad-loop`) drives it from the terminal, as an ordinary program. It is an optional add-on, in early open beta at the time of writing (version 0.13), and its support for version 7's ticket tree is marked experimental — so pin a release and expect breaking changes before 1.0.

Its defining property is in its tagline: *no LLM in the control loop*. Plain Python picks the story, launches a fresh coding-agent session for it inside a terminal multiplexer (tmux by default), checks what the session left on disk, runs your tests, and commits — then moves to the next story. Language models do only the creative work, inside disposable, fresh-context sessions you can attach to and watch. A session counts as complete only on a completion event from the coding tool or the end of its session, never because a model *said* it was done; timeouts, stalls, and budget caps end it as a failure.

### Installing on Version 7

```bash
uv tool install "bmad-loop[tui] @ git+https://github.com/bmad-code-org/bmad-loop.git"
npx skills add bmad-code-org/bmad-loop
```

Then, in your coding tool, run `/bmad setup bmad-loop` followed by `/bmad-loop-setup`, and set the story source to the ticket tree in `.bmad-loop/policy.toml` (`[stories] source = "tickets"`). It needs Python 3.11 or later, Git 2.34 or later, Linux, macOS, or Windows through WSL, and a supported coding CLI. Before the first run, start your coding CLI once in the project and accept its workspace-trust and hooks prompts, because spawned sessions cannot answer first-run dialogs. Plugin installs are also available as `bmad-loop@bmad` from the BMad plugin marketplace.

```bash
bmad-loop validate          # preflight: config, board, git, multiplexer, CLI, hooks
bmad-loop run --dry-run     # print the plan without starting anything
bmad-loop run               # go
bmad-loop tui               # or drive everything from the dashboard
```

### How a Story Flows

For each startable ticket, in build order:

1. **Develop.** A fresh session runs `bmad-build-auto` on the ticket.
2. **Verify.** The orchestrator checks the plan's status, the baseline commit, that code actually changed, and that the board matches — then runs *your* verification commands. A failure feeds a fix session with the output.
3. **Review** (when the worker recommends it). A separate session that never inherits the implementer's context — optionally on a different coding CLI or model — runs another review pass, for a bounded number of rounds.
4. **Verify again** after review's patches.
5. **Commit.** The orchestrator squashes the work into one commit per story. At an epic boundary, a gate or retrospective can pause the run.

A failed attempt is retried within a budget. A story that never converges is deferred, and the run moves on. A critical escalation pauses the run and notifies you; `bmad-loop resolve` fixes the spec with an interactive agent and re-drives the story. Work only a human can do parks until `bmad-loop confirm`. Every run is resumable state on disk. In ticket-tree mode it writes statuses only through `tickets.py mark`, and never while a ticket's session is still running.

### Worth Knowing

- **Worktree isolation.** With `[scm] isolation = "worktree"`, each story runs on its own branch in its own Git worktree and is merged back locally, so your main checkout stays free and a failed attempt never touches it. With parallelism above one, several tickets build at once and land in dispatch order. It opens no pull requests.
- **Deferred-work sweeps.** `bmad-loop sweep` triages the open entries in `deferred-work.md` against the code — already resolved, buildable, blocked, or a decision for you — and builds the buildable ones through the same pipeline.
- **Six coding CLIs.** Claude Code, Codex, Gemini, Copilot CLI, Antigravity, and OpenCode are configured as profiles and can be mixed per stage — implementation on one, review on another.
- **A dashboard.** The TUI shows every run, the ticket board, the deferred-work ledger, a per-story task table, and a journal; it can launch runs and answer pending decisions.

A minimal policy for the user management service might look like this:

```toml
[stories]
source = "tickets"

[gates]
mode = "per-epic"

[verify]
commands = ["./mvnw -q verify -Pit", "npm --prefix web run test -- --watch=false"]

[scm]
isolation = "worktree"
merge_strategy = "squash"

[adapter.review]
name = "codex"   # review on a different coding CLI than implementation
```

### Writing Your Own Orchestrator

If you would rather drive `bmad-build-auto` from a CI job or your own script, the BMad documentation publishes the full machine contract. The responsibilities that fall to the orchestrator are short:

- Dispatch one ticket (`ticket <ref>`) or one bounded intent per invocation, and pass the same reference on resume.
- Read the outcome from the plan's frontmatter — `status`, `blocked_reason`, `followup_review_recommended`, `deferred`, `warnings` — never from the chat output.
- Enforce `plan_checkpoint` and `done_checkpoint` yourself; the worker ignores them.
- Find a ticket's commits as the range from its `baseline_revision` to the next ticket's.
- Mark a `built` ticket `done` only after acceptance.
- Treat `blocked` as a routing signal — for a human, or for spec repair — not as a crash.

---

## What Unattended Runs Do Not Do

Understanding the boundaries prevents misuse.

**They do not replace judgment at decision points.** An unattended run cannot decide whether a failing review means the story was wrong, the implementation was wrong, or the criteria were ambiguous. It stops, records why, and keeps the evidence.

**They do not guarantee correctness.** The worker runs the same planning, implementation, and review as an interactive build, with the same quality gates. Incorrect stories produce incorrect code faster, not correct code by magic.

**They do not handle changes of direction.** When a story reveals that the PRD or the architecture must change, the run stops. "This changed, what now" is a conversation with Sofia and the owning agent, and it stays human.

**They do not replace planning.** Unattended runs need refined story files, a settled architecture, and a sound `AGENTS.md`. They amplify planning; they do not substitute for it.

## Orchestration Versus Implementation

The distinction between orchestration and implementation is not only an architecture detail; it is a view about where automation is safe. Implementation requires contextual judgment, which is why it needs a clear intent and a human approval of the story. Orchestration is mechanical enough to automate without loss of quality — provided it is done deterministically.

Set your expectations accordingly. An unattended run does not produce better code than an interactive build of the same story. It produces code of the same quality, without you sequencing the sessions by hand. The value is in the orchestration, not in any improvement of the implementation.

## Team Workflows

**Unattended runs are not a reason to skip story review.** Teams that discover stories can be built with no human involvement are tempted to stop reviewing story files. That is the one checkpoint you cannot automate away: it is where a person confirms the model's understanding matches the team's intent. Without it, automation runs efficiently in the wrong direction.

**Over-specify for unattended work.** A story precise enough for a human to implement without questions is the right level for an unattended run. Where a human would ask, the run will halt — or, worse, pick an interpretation.

**Keep the retrospective.** The retrospective is a learning event. Unattended runs produce its inputs — code, plans, review findings, blocks, deferred items — but not its decisions. Retrospectives on teams that automate are usually shorter, with fewer surprises, but they remain the place where lessons turn into rules.

**Read the blocks as feedback.** A pattern of `intent gap` and non-convergence blocks in one epic is a message about its story files. A pattern of verification failures is a message about the environment or `AGENTS.md`. Fix the cause in the planning, and the next unattended batch will run cleaner.
