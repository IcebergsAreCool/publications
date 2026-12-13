# Chapter 14: Rolling This Out to a Team

## 14.1 A staged adoption path

```mermaid
flowchart LR
    S1["Stage 1<br/>Instructions only<br/>(copilot-instructions.md,<br/>AGENTS.md)"] --> S2["Stage 2<br/>Agent mode +<br/>1-2 custom agents"]
    S2 --> S3["Stage 3<br/>Shared skills for the<br/>team's most repeated tasks"]
    S3 --> S4["Stage 4<br/>Coding agent, pilot repos,<br/>firewall on, MCP off"]
    S4 --> S5["Stage 5<br/>MCP servers, reviewed<br/>and added one at a time"]
```

Resist the urge to start at Stage 4. Teams that skip straight to "assign everything to the coding agent" without first agreeing on instructions and a couple of well-scoped agents tend to produce a wave of low-quality PRs, get frustrated, and abandon the tooling before it's had a fair chance — the same failure pattern as handing a new hire ambiguous tickets on day one with no onboarding doc. It's worth walking through each stage in more detail than the diagram conveys, since "resist the urge to skip ahead" is easy advice to agree with and easy to ignore under delivery pressure.

**Stage 1 — Instructions only.** The entire investment here is writing `copilot-instructions.md` and `AGENTS.md` (Chapter 3), and it pays off across *every* surface immediately, including plain inline completions, without requiring anyone to change how they work day to day. This is deliberately the lowest-friction, lowest-risk starting point, and teams that get real, visible value here build the credibility needed to justify the investment in the later stages.

**Stage 2 — Agent mode plus a small number of custom agents.** Introduce agent mode as a tool developers opt into for exploratory or well-understood tasks, and define one or two agents for the team's most common, most clearly-scoped roles — a reviewer agent is often the highest-value first choice, since it's read-only by design (Chapter 4.4, Chapter 9.4) and therefore carries the least risk of the agents you'll eventually build. Everything here is still synchronous and human-watched (Chapter 2.2), which keeps the blast radius of a misconfigured early agent small while the team is still learning what good agent design looks like.

**Stage 3 — Shared skills.** Once the team has a few agents in regular use, patterns worth encoding as skills (Chapter 5) tend to become obvious — the same procedure gets re-explained in chat repeatedly. This is the right moment to invest in skills, not earlier, because a skill written before the team has real experience with what actually needs standardizing tends to guess wrong about what's worth encoding.

**Stage 4 — Coding agent, piloted narrowly.** Only once the team trusts its instructions, agents, and skills in the synchronous, human-watched surfaces should the coding agent enter the picture, and even then, in a small number of genuinely low-stakes repositories first, with the firewall on (the default — leave it there) and MCP still off. This is the stage where the security discipline from Chapter 13 first actually matters in practice, since it's the first fully-unattended surface the team is using.

**Stage 5 — MCP, added deliberately, one server at a time.** Each MCP server goes through the credential-scoping exercise from Chapter 13.4 individually before it's wired up — resist the temptation to batch several servers into one "MCP enablement" project; each one is a distinct trust decision and deserves to be reviewed as one.

## 14.2 Where agents and skills should live in your repo layout

- Keep `.github/copilot-instructions.md` and `AGENTS.md` short and load-bearing — if either grows past a couple hundred lines, split path-specific rules into `.github/instructions/*.instructions.md` (Chapter 3.4). A long instructions file isn't just harder to maintain; per Chapter 1.2, it also consumes context budget on every single request regardless of relevance, which is a real, ongoing cost, not just an aesthetic one.
- Treat `.github/agents/` and `.github/skills/` as code: PR review, not a wiki page nobody keeps current. A stale skill that references a renamed class is worse than no skill, because it will confidently produce broken output — and, per Chapter 5.5 and Chapter 13.3, a skill's `scripts/` folder and `allowed-tools` grant are security-relevant configuration, not just documentation, so this review needs to include the same scrutiny you'd apply to a dependency update, not just a proofread for clarity.
- For patterns useful across many repositories in your org (not just this one), consider a shared template repository that seeds new repos with a baseline agent/skill set, rather than hand-copying files repo to repo — there's no built-in org-wide sync for these files as of this writing. A shared template also gives you one place to update when a security lesson from one repository (per the pattern-tracking advice in Chapter 13.6) needs to propagate everywhere else.

## 14.3 Change management: getting a skeptical team on board

Two objections come up in nearly every rollout, and both are worth taking seriously rather than dismissing:

- **"This is going to produce code I can't trust."** The honest answer is that trust here is built the same way it's built with a new human contributor: through review discipline (Chapter 13.7) and through narrowing scope until the agent's output is reliably good, then widening it (the staged path in 14.1). Nothing in this book argues for trusting agent output *by default* — every design decision, from tool scoping to the mandatory PR gate, assumes it shouldn't be, and is reviewed exactly as carefully either way.
- **"We don't have time to write all these instruction and skill files."** The honest answer is that these files pay for themselves quickly once a team's most common tasks are covered, and Stage 1 alone (instructions only) requires a genuinely modest one-time investment relative to the ongoing value across every surface — the later stages' cost scales with how much automation the team chooses to adopt, not with a large up-front commitment.

## 14.4 Measuring whether it's working

Don't just track "PRs opened by Copilot." Track the same things you'd track for any contributor's onboarding: PR rejection/rework rate, time-to-merge, and — most tellingly — how often a `security-reviewer`-style agent finds a BLOCKING issue on the first pass versus the fifth. A downward trend in that last number is the clearest signal your instructions and skills are actually encoding the right knowledge, rather than the model simply getting lucky. It's also worth explicitly tracking the security-specific signals introduced in Chapter 13.6 — the rate and category of security-relevant PR rejections over time — as a distinct metric from general code quality, since the two can move independently: a team can get faster and cleaner at ordinary feature work while a specific, recurring security gap (an authorization check pattern the instructions never quite captured, say) persists unnoticed if it's only being measured as part of an aggregate "PR quality" number.
