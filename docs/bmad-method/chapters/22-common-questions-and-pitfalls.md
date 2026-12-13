# Chapter 22: Common Questions and Pitfalls

This chapter collects the questions that come up most frequently when teams first adopt BMad, and the anti-patterns most likely to undermine the framework's value. The Q&A section is designed for reference — jump to the question that applies to your situation. The pitfalls section at the end covers the ten mistakes observed most often across BMad projects, with concrete guidance on how to avoid each one.

## "Do I always need to follow all four phases?"

No. BMad is explicitly designed to be scale-adaptive. For small, well-understood work, use Quick Flow. For larger work, use the phases that fit your situation. The key question is not "which phases am I required to complete?" but "what planning does this project need?"

A useful heuristic: if you cannot write a complete intent in two or three sentences without hedging, the work is complex enough to benefit from at least a story file. If the work involves new architectural patterns, it needs Phase 3. If the requirements are not yet clear, it needs Phase 2. Phase 1 is always optional.

## "Can I change my plan mid-project?"

Yes, with structure. Mid-project changes are handled by the `bmad-correct-course` workflow. The key is to surface changes explicitly — update the PRD, identify which stories are affected, adjust the architecture if needed — rather than just changing code and hoping things stay coherent.

Informal scope changes are the most common source of documentation debt in BMad projects. A verbal agreement in a meeting, a Slack message that modifies a requirement, a PR comment that introduces new behaviour — if these are not run through `correct-course`, the documents diverge from reality. Future stories are written against stale assumptions. Developers six months later read an `architecture.md` that describes a system that doesn't exist. The `correct-course` workflow is the valve that keeps documents and reality synchronized.

## "I have an existing project. Can I use BMad?"

Yes. BMad has an "Established Projects" path specifically for this situation. The approach is to generate a project context file from the existing codebase, use the Analyst and PM agents to document what exists, and then extend it with the full workflow for new work. Chapter 9 covers brownfield projects in full detail.

The key insight for existing projects: you do not need to retroactively document everything before you can start using BMad for new work. Start with the modules most relevant to the work you are about to do, generate the project context, reconstruct the architecture document for the areas you are modifying, and then apply the full workflow to new features. Coverage expands incrementally.

## "The AI keeps making decisions I didn't ask for."

This usually indicates that the project context file is missing or incomplete. The project context file is where you encode your conventions — architecture patterns, naming conventions, technology choices. Without it, the AI uses generic defaults. Create a strong project context file and this problem largely disappears.

If the project context is present and the problem persists, review it for gaps. Common missing entries include:

- **Injection style** — the AI may default to constructor injection when your project uses field injection
- **Error response format** — the AI may generate custom error objects when your project uses RFC 7807
- **Test framework assumptions** — the AI may generate Mockito-style tests when your project uses a different mock library

## "The agent is not following my preferences."

Always start a fresh chat for each workflow. This is perhaps the most common operational mistake: continuing a long conversation into a new workflow. Long conversations dilute focus and introduce subtle errors from accumulated context. Fresh chat, then invoke the agent.

If the problem persists with fresh chats, the preference may not be encoded anywhere the agent reads. Agent-level preferences belong in the project context file or in a TOML agent override (see Chapter 13). A preference stated once in a chat session is not remembered in the next session — documents are the memory, not conversation history.

## "My documents are getting too large."

BMad has two tools for large documents. The `bmad-distillator` performs lossless compression — converting prose to dense bullet format at typical ratios of 3:1 to 4:1. This is the preferred first approach. Document sharding (`bmad-shard-doc`) splits a document into section files, but is officially deprecated — use it only as a legacy escape hatch when distillation alone is not sufficient.

See the token management section of Chapter 22 for the full guide.

## "Do I need to be a developer to use BMad?"

You don't need to write code yourself to participate in Phases 1–3. The Analysis and Planning phases are fully accessible to non-technical stakeholders. Phase 3 (Solutioning) will be more useful with technical background, but a product manager can review and approve the architecture document and story breakdown without authoring them. Phase 4 (Implementation) is where technical hands-on work happens.

Non-technical stakeholders can contribute meaningfully at every phase by engaging with the content of the artefacts: are the requirements complete, are the epics capturing the right business capabilities, does the sprint status reflect the expected progress?

## "How is this different from just asking ChatGPT to build my app?"

The difference is structure and context. Asking an AI to "build my app" produces something generic. BMad builds context progressively across phases, so by the time the Developer agent writes a story, it has: the PRD, the architecture document, the project context file, and the story definition. It knows exactly what to build, why, and how — in the specific conventions of your project. The results are categorically different.

The other difference is accountability. In a raw AI session, there is no document that captures what was decided and why. In a BMad project, the PRD, the architecture decisions, and the story files are persistent records. When something goes wrong — and something always eventually goes wrong — you can trace the decision back to its source and understand what was known at the time.

## "How do I minimise token usage?"

Token usage matters for both cost and context window health. Token usage is governed by a small set of high-impact practices, ranked by savings:

- **Fresh chats for every workflow** — the single biggest saving. Accumulated conversation history is the primary source of unnecessary token cost.
- **Lean project context** — every word in `project-context.md` is re-sent in every session for the entire project lifetime. Precision beats completeness.
- **Distillate large documents** — run `bmad-distillator` before loading large artefacts into sessions. Typical compression is 3:1 to 4:1 with no information loss.
- **Index large document folders** — use `bmad-index-docs` when the output folder has grown large, so agents load only the files relevant to the current task.
- **Right-size the track** — use Quick Flow for small work. Full-phase planning overhead on a two-line bug fix wastes tokens proportional to the overhead.
- **Shard only as a legacy escape hatch** — `bmad-shard-doc` splits documents when distillation alone is insufficient, but it is officially deprecated and will become unnecessary as context handling improves.

A 500-word project context loaded in 50 sessions costs far less than a 5,000-word context loaded in the same sessions. Lean and precise always beats comprehensive.

## "I ran a workflow but nothing happened."

Two likely causes. First, the skill files may not have been discovered by your IDE. Check that the skills directory exists (`.claude/skills/` for Claude Code, etc.), and that the IDE has been restarted or reloaded after installation. Second, the skill may need to be invoked with the exact skill name. In some IDEs, typing a partial name does not activate the skill — the full name must match.

If `bmad-help` works but other skills don't, the core installation is fine and the issue is with a specific skill file. Re-run the installer to regenerate skill files.

## "The code review found nothing. Is that good?"

Sometimes yes, sometimes a warning sign. A code review that finds nothing on a complex story after a long implementation session may indicate that the reviewer did not have a adversarial perspective. Check that the review ran in a fresh chat with no prior context from the implementation session. A reviewer anchored to the implementation will find fewer issues than an independent reviewer. Fresh chat, every time.

## "A team member skipped the planning phases and pushed code directly. What now?"

Run `bmad-correct-course` to bring the documents into alignment with what was built. Do not retroactively write a story file that pretends the story was planned correctly — document what happened honestly, including the divergence, and update the architecture document if new patterns were introduced. Then use the retrospective to discuss why the planning was skipped and what process change will prevent it from recurring.

Skipped planning phases are recoverable. Undocumented divergences that accumulate over many stories are much harder to recover from.

## "How do I onboard a new developer to a BMad project?"

Point them to three documents in this order: `architecture.md` (what the system is and why it was built this way), `project-context.md` (how this codebase does things), `sprint-status.yaml` (where the project currently stands). These three documents, read in sequence, give a new developer the context that would take weeks of conversations to acquire informally. That continuity is one of BMad's most concrete long-term benefits.



## The Ten Most Common BMad Mistakes

> **How to use this section:** If something feels wrong with your BMad project, scan this list first — the root cause is almost always one of these ten patterns. Each entry names the anti-pattern, explains why it causes problems, and points to the fix.

Understanding the most common mistakes before making them is the most efficient form of learning. These are the patterns observed most frequently in teams adopting BMad.

### Mistake 1: Skipping the fresh chat rule
The single most common and most damaging operational mistake. A review run in the same chat as implementation misses 20-40% of what an independent review would find. There are no exceptions to this rule. Open a new chat. It takes fifteen seconds.

### Mistake 2: Treating the project context as a one-time setup
The project context file is a living document. It should be updated at the end of every epic retrospective, every time a new pattern is introduced, and every time the code review finds a convention violation that wasn't covered by existing rules. A project context that was set up in week 1 and never updated is increasingly misleading by week 20.

### Mistake 3: Writing stories before architecture
Stories written before the architecture is complete are written in an architectural vacuum. They use abstract terms ("implement the authentication service") rather than concrete references ("implement `POST /auth/login` in `AuthResource.java` calling `AuthService.authenticate()`"). The stories need to be revised after architecture anyway, so the work is wasted.

### Mistake 4: Using Quick Flow for architectural changes
Quick dev is for changes that fit within existing patterns. The moment a change introduces a new pattern — a new service, a new integration, a new architectural approach — it needs a story file, an architecture update, and potentially a project context update. Using Quick Flow for architectural changes produces inconsistent patterns and undocumented decisions.

### Mistake 5: Not reviewing story files before implementation
Amelia generates story files from the epic and the architecture document. These files are good, but they are not infallible. A five-minute review of the story file before starting implementation — checking that the acceptance criteria are testable, that the scope is appropriately bounded, that the out-of-scope section covers obvious alternatives — is worth the time.

### Mistake 6: Treating code review findings as optional
Code review findings are categorised as BLOCKER, REQUIRED, and MINOR for a reason. BLOCKER findings mean the story fails its acceptance criteria or introduces a security vulnerability. They are not suggestions. A story with unaddressed BLOCKER findings is not done, regardless of whether the code runs.

### Mistake 7: Skipping retrospectives
Retrospectives are not ceremony — they are the mechanism that makes the project context file accurate over time. Teams that skip retrospectives consistently report that the agent makes the same category of mistake across multiple epics, because the lesson from the first occurrence was never encoded.

### Mistake 8: Informal scope changes
A scope change that is agreed in a meeting but not run through `bmad-correct-course` is a scope change that the planning documents do not reflect. Future developers who read the PRD will find requirements that were superseded. Future stories will be written against a plan that no longer describes what was built. Run every scope change through the workflow, no matter how minor it seems.

### Mistake 9: Ignoring the implementation readiness check
The implementation readiness check (`bmad-check-implementation-readiness`) is optional in the sense that nothing forces you to run it. But skipping it reliably produces mid-sprint surprises. Run it. It takes an hour. The time it saves is measured in days.

### Mistake 10: Expecting the agent to know what you didn't write down
The agent knows what is in the documents. It does not know what is in your head, in your Slack messages, in the conversation you had with the architect last Tuesday. If something is important for the implementation, it needs to be in the story file, the project context, or the architecture document. "But surely the agent should know that we always..." is a sign that the convention in question is not in the project context.

## Diagnosing Common Failure Patterns

When BMad is not producing the expected results, the problem usually falls into one of three categories:

**Context problem:** The agent is producing output that is technically correct but wrong for this project. Symptoms: the code uses naming conventions different from the rest of the codebase, the tests use a different assertion style, the error handling format is inconsistent. Root cause: the project context file is incomplete or outdated. Fix: update the project context file and regenerate the affected artefact in a fresh session.

**Specification problem:** The agent is producing output that is correct given the specification but wrong given what you wanted. Symptoms: the code review passes but the implementation is not what you intended, the acceptance criteria are technically met but the feature doesn't work the way users need. Root cause: the story file or PRD requirement was underspecified. Fix: update the story file or PRD with the missing specification and re-implement.

**Process problem:** The workflow is producing inconsistent or degraded output across multiple sessions. Symptoms: code quality varies unpredictably between stories, the same type of review finding appears repeatedly, course corrections are frequent. Root cause: fresh chat discipline is not being maintained, or the retrospective feedback loop is not being used. Fix: enforce fresh chat for every session, run retrospectives after every epic, update the project context file with every retrospective.

Most BMad problems are context or specification problems, not process problems. The most valuable diagnostic question is: "did the agent have the information it needed to produce the correct output?" If the answer is no, the fix is to provide that information — in the right document, in the right place.

## When to Escalate Beyond BMad

BMad is a powerful framework, but it is not appropriate for all types of problems. Knowing when to step outside the framework prevents wasted effort.

**Legal and regulatory decisions:** BMad agents can identify that regulatory requirements exist and flag them for human attention. They cannot make legal interpretations. When a PRD requirement involves GDPR compliance, HIPAA data handling, financial regulation, or other legal domains, a qualified lawyer or compliance specialist must review the interpretation — not an AI agent.

**Production incident response:** The forensic investigation workflow is designed for non-urgent debugging and analysis. During an active production incident, the overhead of structured investigation is often counterproductive. Triage the incident with whatever tools are fastest. Use the investigation workflow for the post-incident root cause analysis.

**Novel technology evaluation:** BMad's technical research workflow can help evaluate technologies based on publicly available documentation and community experience. For a critical technology decision involving a technology that is too new, too specialised, or too organisation-specific for the agents to have reliable knowledge about — build a prototype and test it. Trust primary evidence over agent analysis.

**Human performance issues:** BMad cannot diagnose or address problems caused by team dynamics, organisational culture, unclear leadership, or individual performance issues. When a BMad project is not working well and the root cause is human rather than technical, BMad cannot fix it.
