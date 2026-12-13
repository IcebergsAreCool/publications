# Chapter 11: BMad Story Automator — Autonomous Implementation Loop

The Story Automator takes the implementation loop a step further: it runs the create-story → dev-story → code-review cycle autonomously for one or more stories, surfacing only the decisions and failures that require human judgment. Installation, prerequisites, the orchestration loop, configuration options, and the boundaries of what the automator can and cannot do are all covered below.

## What Is the Story Automator?

The BMad Story Automator is an optional module that automates the BMad implementation loop for one or more stories — running the full `create-story → dev-story → code-review` cycle without requiring you to manually start each workflow step. You set it running, and it works through the stories, surfacing only the decisions and blockers that require your attention.

It is an orchestrator: it manages state, spawns child agent sessions, monitors their completion, runs the review loop, and verifies results against the sprint status file. It is explicitly *not* a correctness guarantee — it is a supervisor that keeps the loop moving.

**Repository:** `github.com/bmad-code-org/bmad-automator`
**Skill name:** `bmad-story-automator`
**Supported IDEs:** Claude Code, Codex CLI, and mixed-IDE projects

> **Important:** The Story Automator is not part of the core BMad Method module. It is a separately installed community module. Sprint planning must be complete before the automator starts, and for best results the QA skill should be installed (see below).

---

## Installation

The automator installs into your BMad project from the official module source:

```bash
# Install via the BMad method installer
npx bmad-method install --custom-source https://github.com/bmad-code-org/bmad-automator --tools claude-code

# Or install standalone to a specific project directory
npx bmad-story-automator /absolute/path/to/your-bmad-project

# Or from the project root
cd /path/to/your-bmad-project
npx bmad-story-automator
```

The installer writes skill files into all supported skill roots it detects in your project (`.agents/skills`, `.claude/skills`, `.codex/skills`). Claude-only, Codex-only, and mixed projects are all supported.

Once installed, invoke the automator from Claude:

```
Use the bmad-story-automator skill.
```

---

## Prerequisites

The Story Automator has three hard requirements before it will start:

> **Prerequisites checklist:** Before starting the automator, verify: (1) `sprint-status.yaml` exists and reflects current sprint state; (2) epic files are present in `_bmad-output/planning-artifacts/epics/`; (3) `project-context.md` is complete and accurate — the automator loads it into every child session. Gaps in the project context produce inconsistent automated implementation.

**Sprint planning must be complete.** The automator reads `sprint-status.yaml` to discover which stories to process. If sprint planning has not been run (`bmad-sprint-planning`), the automator cannot determine what to work on.

**Story files must exist or be generatable.** The automator creates story files as part of its loop using the `create-story` skill. The epic files from Phase 3 must be present in `_bmad-output/planning-artifacts/epics/`.

**The QA skill is optional but recommended.** If `bmad-qa-generate-e2e-tests` is installed, the automator includes test generation as part of the loop. If it is not installed, set **Skip Automate = true** when running — otherwise the automator will halt looking for a QA skill it cannot find.

---

## How the Automator Works — The Loop

The automator operates through a five-step orchestration loop for each story:

```
┌─────────────────────────────────────────────────────┐
│ Orchestrator creates/loads orchestration state doc │
└────────────────────────┬────────────────────────────┘
 │
 ▼
┌─────────────────────────────────────────────────────┐
│ Spawn child session: create-story + dev-story │
│ (in tmux or equivalent child session) │
└────────────────────────┬────────────────────────────┘
 │
 ▼
┌─────────────────────────────────────────────────────┐
│ Monitor child session until completion │
│ Verify result against sprint status (source of truth) │
└────────────────────────┬────────────────────────────┘
 │
 ▼
┌─────────────────────────────────────────────────────┐
│ Run code-review loop (with bmad-story-automator-review) │
│ Loop until review passes or escalation threshold │
└────────────────────────┬────────────────────────────┘
 │
 ▼
┌─────────────────────────────────────────────────────┐
│ Sync story status to sprint-status.yaml │
│ Update orchestration state doc │
│ Move to next story or halt for human input │
└─────────────────────────────────────────────────────┘
```

Key design decisions in this loop:

**Review completion is gated by verification, not by child session exit alone.** The automator does not mark a story done because the implementation session exited. It runs the review skill and verifies that the story passes before updating sprint status. A session that exits with errors gets caught here, not silently marked complete.

**The sprint status file is the source of truth.** The automator never diverges from what `sprint-status.yaml` says. If the file says a story is done, the automator trusts it. If the file says a story is in-progress and the child session died unexpectedly, the automator detects the divergence and surfaces it.

**The orchestration state document is persistent.** The automator creates a state document that tracks progress, the current step, and an action log. If the automator is interrupted, it resumes from the last known state — it does not restart from scratch.

---

## The Review Skill

The automator bundles a separate review skill (`bmad-story-automator-review`) that is distinct from the standard `bmad-code-review` adversarial review. The automator's review skill is designed specifically for the automated loop context:

- It evaluates the implementation against the story's acceptance criteria programmatically
- It produces a structured pass/fail verdict (not just findings) so the orchestrator can make a continue/halt decision
- It retries up to a configurable number of times before escalating to the human

When the review loop passes, the orchestrator marks the story done in `sprint-status.yaml` and moves to the next story. When it exceeds the retry threshold, it halts and surfaces the issue for human judgment.

---

## Skip Automate Mode

When the QA test generation skill is not installed, run the automator with **Skip Automate = true**. In this mode, the loop runs `create-story → dev-story → code-review` without the QA generation step. The automator still works — it skips the automated test generation phase.

This is also useful when you want to run the implementation loop but generate tests manually in a separate pass, or when the project context specifies that QA is handled by a different tool.

---

## What the Automator Does Not Do

Understanding the boundaries of the Story Automator prevents misuse:

**It does not replace human judgment at decision points.** The automator handles the mechanical execution loop. It cannot decide whether a failing review means the spec was wrong, the implementation was wrong, or the acceptance criteria were ambiguous. When the review loop fails, it stops and asks you.

**It does not guarantee correctness.** It is an orchestrator. It runs the same workflows you would run manually — create-story, dev-story, code-review — and applies the same quality gates. If those workflows produce incorrect output, the automator surfaces the failure. It does not magically produce correct implementations from incorrect specs.

**It does not handle architectural divergences.** If a story surfaces a decision that requires updating the architecture or the PRD, the automator halts and escalates. `correct-course` is a human-in-the-loop workflow that cannot be automated.

**It does not replace the Phase 3 planning work.** The automator requires completed epics, complete story files (or the materials to generate them), and a complete project context. It amplifies the value of the planning phases by executing them efficiently — it does not substitute for them.

---

## Configuration and Tuning

The automator has several configurable parameters that control its behaviour. These are set when you invoke the skill or can be specified in a configuration file.

**Skip Automate (`Skip Automate = true/false`):** Disables the QA test generation step. Use this when the QA skill is not installed, when you want to handle test generation manually, or when the project context specifies a different testing approach.

**Review retry threshold:** Controls how many times the review loop will retry before escalating to a human. The default is typically 2-3 retries. For well-specified stories with stable acceptance criteria, this is usually sufficient. For stories involving novel patterns, a lower threshold (1 retry) reduces the risk of automated decisions compounding a misunderstanding.

**Story selection:** By default, the automator processes stories in sprint priority order from `sprint-status.yaml`. You can specify a specific story ID to run a single story, or a range to run a subset of the sprint.

**Child session timeout:** The maximum time allowed for a child implementation session before the orchestrator considers it stalled and escalates. This prevents the automator from waiting indefinitely on a session that has become unresponsive.

---

## Integration with Other BMad Workflows

The Story Automator does not replace any existing BMad workflow — it sequences them. Under the hood, it invokes the same `create-story`, `dev-story`, and `code-review` skills that you would invoke manually. The quality of the outputs depends entirely on the quality of those underlying skills and the context they receive.

This has an important implication: anything that improves the underlying skills also improves the automator's output. A more comprehensive project context means the development sessions produce better code. More precise acceptance criteria mean the review sessions find fewer issues. Better story files mean fewer escalations mid-loop.

The relationship between the automator and the project context is particularly direct. The automator loads the project context into every child session it spawns. This means every implementation session — even one spawned autonomously in an overnight run — applies your project's conventions consistently. The project context file is the most important thing to get right before running the automator on a new project.

---

## When to Use the Story Automator

The automator is most valuable when you have a well-planned epic with several stories, strong acceptance criteria, a mature project context, and you want to run through the implementation loop faster than manual step-by-step execution allows.

**Good fit:**

- An epic with 5+ stories where the architecture is well-established and the project context is comprehensive
- Overnight runs on a well-defined sprint where human intervention can happen in the morning
- Repetitive implementation work (CRUD endpoints, similar Angular components) where the pattern is known and encoded in the project context

**Poor fit:**

- The first epic of a project, where the project context is still being established
- Stories involving novel architectural decisions or new integration patterns
- Any work where the "what to build" question is still being answered

The Automator is the natural evolution of the Quick Flow philosophy: where Quick Flow reduces overhead for a single small change, the Automator reduces overhead for an entire sprint's worth of well-defined implementation work. The prerequisite is the same in both cases — a clear, complete, contradiction-free intent. In Quick Flow, that intent is a few sentences. In the Automator, it is a set of complete, architect-reviewed story files.

---


The automator is most valuable when you have a well-planned epic with several stories, strong acceptance criteria, a mature project context, and you want to run through the implementation loop faster than manual step-by-step execution allows.

**Good fit:**

- An epic with 5+ stories where the architecture is well-established and the project context is comprehensive
- Overnight runs on a well-defined sprint where human intervention can happen in the morning
- Repetitive implementation work (CRUD endpoints, similar Angular components) where the pattern is known and encoded in the project context

**Poor fit:**

- The first epic of a project, where the project context is still being established
- Stories involving novel architectural decisions or new integration patterns
- Any work where the "what to build" question is still being answered

The Automator is the natural evolution of the Quick Flow philosophy: where Quick Flow reduces overhead for a single small change, the Automator reduces overhead for an entire sprint's worth of well-defined implementation work. The prerequisite is the same in both cases — a clear, complete, contradiction-free intent. In Quick Flow, that intent is a few sentences. In the Automator, it is a set of complete, architect-reviewed story files.



## Understanding Orchestration vs. Implementation

A key conceptual distinction in the Story Automator is the separation between orchestration and implementation. The automator is an orchestrator — it manages state, sequences tasks, monitors children, and escalates failures. It does not write code, make architectural decisions, or determine what should be built. Those responsibilities remain with the underlying skills it invokes.

This separation is not just architectural — it is a design philosophy about where AI automation is safe and appropriate. Code implementation requires contextual judgment that benefits from human approval at key checkpoints (the story file review). Orchestration — "run this workflow, check the result, run the next workflow if it passed" — is mechanical enough to be automated without quality degradation.

Understanding this distinction helps set appropriate expectations. The automator will not produce better code than Amelia produces in a manual session. It will produce code at the same quality, more reliably, without requiring you to manually sequence the sessions. The value is in the orchestration, not in any enhancement of the underlying implementation.

## State Recovery and Resumption

One of the automator's most practically useful features is its ability to resume after interruption. Software development processes are frequently interrupted — the laptop goes to sleep, the IDE crashes, the network drops during an overnight run. Without state persistence, interruptions require restarting from the beginning of the sprint.

The automator maintains a state document that records the current step, the current story, and a log of completed actions. When the automator is restarted after an interruption, it reads the state document and resumes from the last checkpoint rather than the beginning.

The state document is a plain Markdown file in `_bmad-output/`. Its existence is visible and auditable — you can read it to understand exactly where the automator stopped and why. If the automator was interrupted mid-review, the state document will record that the implementation step completed but the review step did not, and the automator will resume from the review.

This state recovery behaviour makes overnight automation practical: you can start an automator run before leaving for the day, and if it encounters a problem mid-run, the state document will tell you exactly what happened and where to resume when you return.

## Diagnostic Signals During Automated Runs

Because the automator runs without constant human supervision, it needs to produce clear diagnostic signals when something goes wrong. Understanding these signals helps you quickly diagnose issues when reviewing an automated run's output.

**Review loop exhaustion:** The most common failure mode. The code review repeatedly finds issues that the implementation session addresses, but new issues emerge in the next review. After the configured retry threshold, the automator escalates with a summary of the review findings across all attempts. This signal typically indicates that the acceptance criteria are ambiguous or that the implementation approach is architecturally misaligned.

**Child session timeout:** The implementation session ran longer than the configured timeout. This can indicate that the story scope is larger than estimated, that the project context is incomplete (causing the session to make and undo decisions), or that the model encountered an issue it could not resolve automatically.

**Sprint status divergence:** The automator detected that the sprint status file records a story as done that the automator's state document records as in-progress. This indicates a manual intervention happened during the automated run — someone manually marked a story done, or the sprint status file was edited directly. The automator pauses and requests human clarification before proceeding.

**QA automation failure:** The test generation step failed or produced tests that immediately fail on execution. This typically indicates that the implementation is incomplete, that the test framework setup has an issue, or that the project context does not correctly specify the test framework in use.

Each of these signals appears in the automator's state document and in the orchestration session output, with enough context to diagnose the root cause without reading the full implementation session logs.

## Team Workflows with the Automator

The Story Automator changes team workflows in ways that are worth discussing explicitly to avoid misunderstanding.

**The automator is not a reason to skip story review.** Some teams, upon discovering that the automator can produce implemented stories without human involvement, are tempted to skip the story file review step entirely. This is a mistake. The story file review is the most important human checkpoint in the automated loop — it is the moment when a human verifies that the model's understanding of the story matches the team's intent. Removing it produces automation that may be executing efficiently in the wrong direction.

**The automator works best when stories are over-specified.** A story file that is precise enough for a human developer to implement without clarification questions is the right level of specification for the automator. If a story has acceptance criteria that could be interpreted multiple ways, a human developer would ask for clarification. The automator will choose an interpretation — and it may not choose yours. More specification is almost always better in the automated context.

**Automation does not replace retrospectives.** The epic retrospective is a learning event — it captures what was discovered during implementation and updates the project context for future sprints. The automator produces the inputs to the retrospective (implemented code, review findings, any escalations) but does not replace the reflective process of deciding what to change. Retrospectives in teams using the automator are typically shorter — fewer surprises, more consistent implementation — but they remain valuable.
