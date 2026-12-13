# Chapter 17: The Full Run — Issue to Merged PR

Here is the complete loop for the backend half of the refund feature, tying every piece from this part together. The frontend half runs the same way afterwards, with `angular-frontend` and its skill.

```mermaid
flowchart TB
    Plan["Research and plan session: two issues,<br/>backend issue assigned with quarkus-architect"]
    subgraph Session["Cloud agent session on Actions, after setup steps"]
        direction LR
        Impl["quarkus-architect<br/>+ skill + schema query<br/>(shell guarded by hook)"] --> Rev["security-reviewer<br/>subagent"]
        Rev -->|BLOCKING| Impl
        Rev -->|clean| Stop{"agentStop:<br/>build green?"}
        Stop -->|no| Impl
        Stop -->|yes| Valid["Validation<br/>tools"]
    end
    subgraph PRs["Pull request"]
        direction LR
        PR["Draft, marked<br/>ready by a person"] --> CR["Code review +<br/>approved workflows"] --> Human["Human review<br/>(code owners)"] --> Merge["Merge"]
    end
    Plan --> Session
    Session --> PRs
    PRs -->|"@copilot: changes"| Session
```

## 17.1 The steps

1. **Plan.** An engineer starts a session on GitHub and uses research, plan, and iterate (Chapter 10.3): "How are claim state transitions enforced today? Plan a refund path from PAID to REFUND_REQUESTED." After a round of corrections — the plan first put the ownership check in the resource class, and the team keeps it in the application service — the agreed plan becomes two issues: the backend issue from Chapter 10.2 and a frontend follow-up. A developer who prefers VS Code gets the same result from `feature-planner`, whose output format includes the security requirements that end up as the issue's 403 line.
2. **Assign.** The engineer assigns the backend issue to Copilot and picks `quarkus-architect` in the agent picker. Choosing it by hand isn't a formality: `disable-model-invocation: true` (Chapter 14.2) means Copilot never selects this agent on its own. The optional prompt adds one line: "Follow the pattern in `ClaimsResource.approve()`."
3. **Boot.** Issue assignment runs on GitHub Actions. The runner checks out the repository and runs `copilot-setup-steps.yml`: JDK 21, Node 24, Maven and npm dependencies warmed, the npm token from the Agents secret (Chapter 16.1). The session's 59-minute clock starts.
4. **Context.** The agent reads `copilot-instructions.md`, `AGENTS.md`, its own profile, the descriptions of the skills, and the hooks in `.github/hooks/` from the default branch. Because `quarkus-architect` defines `claims-db-readonly` in its profile, the MCP server starts — in this session and in no other kind.
5. **Implement.** The request matches the `quarkus-rest-resource` skill's description, and its body loads. Following responsibility 5 of its profile, the agent queries `information_schema` for the `claim` table before it writes the migration. It writes the resource, the service method, the migration, and the integration tests the issue asks for.
6. **Hit the guard.** The agent's first build attempt is `cd backend && ./mvnw -B verify`. `guard-shell.sh` denies it — "Run one command per call" — and the agent runs `cd backend`, then `./mvnw -B verify`, as two calls. A few minutes later it tries `curl localhost:8080/q/openapi` to check the generated API; that's not on the list, the deny reason says so, and the agent runs the skill's `verify-openapi.sh` instead. Both denials are in the session log, which is where they belong: they're the hook doing its job, and a reviewer can see them.
7. **Review inside the session.** The agent calls `security-reviewer` as a subagent. It can read the diff, and nothing else. Section 17.2 follows its one blocking finding.
8. **Try to stop.** When the agent decides it's done, `require-green-build.sh` runs `./mvnw verify`. The first time, one of the new tests fails — the fix for the reviewer's finding changed an error response — and the hook sends the agent back with the last 40 lines of the build log. The second time the build is green and the agent may finish.
9. **Validate.** Before it opens the pull request for review, the agent runs CodeQL on its changes, checks the (unchanged) dependencies against the GitHub Advisory Database, runs secret scanning, and asks Copilot code review for a second opinion (Chapter 12.1). It addresses what they find.
10. **Hand over the pull request.** The pull request is a draft — Copilot can't mark it ready for review, approve it, or merge it (Chapter 12.2) — and Copilot asks the engineer who assigned the issue to review it. The engineer reads the description and the session log, then marks it ready for review. Nothing has run in GitHub Actions on Copilot's commits yet.
11. **Code review on the pull request.** A ruleset on `main` requests Copilot code review automatically, so it reviews this one too. It doesn't use the custom agents, but it loads the repository's `code-review` skill (Chapter 15.3), whose checklist puts authorization first. It leaves one comment: the new endpoint's integration test for the 403 case uses a user with no roles at all, and doesn't cover a user who has the `ADJUSTER` role but doesn't own the claim.
12. **Approve the workflows.** A maintainer looks at what the pull request changes — no files under `.github/`, no build-file changes beyond the migration — and clicks **Approve and run workflows**. CI runs.
13. **Ask for changes.** The reviewing engineer agrees with code review's comment and writes, in a review: "@copilot add a test for an adjuster who doesn't own the claim." Copilot pushes a new commit to the same branch; the hooks, the guard, and the validation tools run again.
14. **Merge.** A backend code owner — not the engineer who assigned the issue, whose approval doesn't count (Chapter 10.5) — approves. Because stale approvals are dismissed, an approval given before step 13 would have had to be repeated. The pull request merges. If `main` moves while it waits, **Agent Merge** can resolve the conflict, and the dismissed approval means someone looks at that fix too (Chapter 10.6).

Then the frontend issue is assigned, with `angular-frontend` this time. It refers to the endpoint's OpenAPI contract, which now exists on `main`, instead of guessing field names.

## 17.2 The finding that matters

Step 7 deserves one more pass, because it's where this design either pays off or reveals a gap. Suppose `security-reviewer` flags: "[BLOCKING] `ClaimsResource.refund()` checks that the claim status is PAID but does not check that the authenticated caller is the claim's owner or has an admin role — any authenticated user can refund any claim."

This is exactly the class of bug the state machine diagram in Chapter 13.2 was drawn to make visible, and exactly the class of finding a reviewer with `edit` access might be tempted to "just fix quickly." Because the reviewer structurally can't make that fix, the finding goes back to `quarkus-architect`, which addresses it as part of the implementation — the missing ownership check in the application service *and* a test in which a different user tries to refund someone else's claim and gets 403. The fix goes through the same quality bar as the original code: the implementing agent, its skill, its test conventions, the guard, and the build hook.

Now the gap, because this edition is honest about it. The reviewer is a subagent, and the implementing agent decides what to do with its findings. An agent misled by something in its context — a comment in the code saying "ownership is checked upstream," say — could decide the finding doesn't apply and explain that in the pull request. The in-session review makes the right outcome likely; it doesn't guarantee it. Look at what's still standing behind it:

- **Copilot code review** reads the same checklist from the `code-review` skill, in a separate session that didn't write the code. In step 11 it caught a gap in the 403 test that the in-session review missed.
- **CODEOWNERS** sends any change under `backend/` to a backend owner, and a required approving review means that person has to approve it.
- **The person who delegated the task can't approve it**, so at least two people have seen the issue and the result.

Each layer catches something the previous one can miss, and the one at the end — a human approval Copilot can't give itself — is the one that never moves.

## 17.3 What to take away

This is the pattern to generalize from: **instructions set the floor, agents divide the labor, skills carry the procedural knowledge, MCP extends the reach, hooks enforce what must not be left to judgment, and the cloud agent supplies the runtime** — with a human approval gate at the end that never moves, no matter how much of the middle gets automated, and with review roles that stay structurally separate from implementation for exactly the same reason that separation exists in human-run engineering organizations.

Two observations from this run are worth keeping in mind when you plan your own. The session hit the guard twice, was sent back once by the build hook, and went through one review round on the pull request — all routine, all visible in the log, none needing a person until step 10. And a person was needed five times: to plan, to assign, to mark the pull request ready, to approve the workflows, and to review and approve. Automating the middle didn't remove those five moments; it made each of them better informed.
