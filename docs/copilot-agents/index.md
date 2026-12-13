# Building Agents for GitHub Copilot

**Custom Agents, Skills, and Cloud Automation for Modern Software Teams**

*A field guide for architects and engineering teams building on Java/Quarkus and Angular*

*Second edition, December 2026*

## How to Read This Book

This book is split into five parts. Part I gives you the vocabulary of the AI coding agent ecosystem — the same concepts show up under different names in every vendor's tooling, so it's worth learning them once, generically, before we look at GitHub's implementation. Part II walks through the building blocks GitHub Copilot gives you to shape an agent: instructions, custom agents, Agent Skills, MCP servers, and hooks. Part III is about Copilot's cloud agent: how its sessions run, how to prepare the environment they run in, how to delegate work and automate it, and which protections GitHub builds in. Part IV is a single running case study — a claims-processing feature built with **Quarkus** on the backend and **Angular** on the frontend — where we build a small team of custom agents, skills, and hooks and take the feature from issue to merged pull request with the cloud agent. Part V covers governance and rollout at organization scale, with a substantially deeper look at the security model, since that's the area where a wrong assumption costs the most.

Every code listing in this book is a real, working file you can commit to `.github/` in your own repository. Security-relevant details — tool scoping, hooks, firewall behavior, credential handling — are called out inline wherever they first come up, not just in the dedicated security chapter, because in practice these decisions get made at the moment you write an agent or skill file, not later during a review.

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](copilot-agents.pdf){ .md-button .md-button--primary }

## Contents

**Part I — Foundations**

- [Chapter 1: The AI Coding Agent Ecosystem](chapters/01-the-ai-coding-agent-ecosystem.md)
- [Chapter 2: GitHub Copilot in 2026 — From Autocomplete to Agent Platform](chapters/02-github-copilot-in-2026.md)

**Part II — The Building Blocks**

- [Chapter 3: Instructions — The Always-On Context Layer](chapters/03-instructions.md)
- [Chapter 4: Custom Agents — Building Named Specialists](chapters/04-custom-agents.md)
- [Chapter 5: Agent Skills — Reusable Procedural Knowledge](chapters/05-agent-skills.md)
- [Chapter 6: Extending Agents with MCP Servers](chapters/06-mcp-servers.md)
- [Chapter 7: Hooks — Deterministic Checks Around the Agent Loop](chapters/07-hooks.md)

**Part III — Cloud Agents**

- [Chapter 8: How Cloud Agent Sessions Work](chapters/08-how-cloud-agent-sessions-work.md)
- [Chapter 9: Preparing the Cloud Environment](chapters/09-preparing-the-cloud-environment.md)
- [Chapter 10: Delegating Work to the Cloud Agent](chapters/10-delegating-work.md)
- [Chapter 11: Automations and Agentic Workflows](chapters/11-automations-and-agentic-workflows.md)
- [Chapter 12: The Cloud Agent's Built-in Protections](chapters/12-built-in-protections.md)

**Part IV — Hands-On: Building a Feature End to End**

- [Chapter 13: Case Study Setup](chapters/13-case-study-setup.md)
- [Chapter 14: Building the Agent Team](chapters/14-building-the-agent-team.md)
- [Chapter 15: Building the Skills](chapters/15-building-the-skills.md)
- [Chapter 16: Wiring the Backend to the Cloud Agent](chapters/16-wiring-the-backend.md)
- [Chapter 17: The Full Run — Issue to Merged PR](chapters/17-the-full-run.md)

**Part V — Operating Agents at Scale**

- [Chapter 18: Governance and Security](chapters/18-governance-and-security.md)
- [Chapter 19: Rolling This Out to a Team](chapters/19-rolling-out-to-a-team.md)

**Reference**

- [Appendix: Quick Reference](chapters/appendix-quick-reference.md)

</div>

## What changed in this edition

The first edition described Copilot's agent features as documented in mid-2026. Since then, GitHub has reorganized much of that surface, and this edition was checked against GitHub's Copilot documentation as of December 2026. The main changes:

- **Cloud agents get their own part.** The single chapter on the "coding agent" became Part III: how sessions run and where (cloud sandboxes and GitHub Actions), how to prepare each environment, how to delegate and review work, automations and agentic workflows, and the protections GitHub builds in. "Copilot in the cloud" now brings chat and delegated work together under one policy, and the book uses GitHub's current name, the **cloud agent**.
- **Hooks are a building block.** Chapter 7 is new: deterministic checks that run on every tool call and before the agent stops, and the place to enforce what a prompt can only ask for.
- **Corrections to how agents and skills work.** An omitted `tools` list grants every tool; `model` and `handoffs` don't apply on GitHub; `allowed-tools` pre-approves tools rather than restricting them; MCP tools are named `server/tool`, and MCP servers can be defined in an agent's own profile.
- **A reworked case study.** The refund feature is now two issues, planned with research, plan, and iterate, implemented by agents whose shell access is narrowed by a hook, reviewed by a read-only subagent and by Copilot code review with a `code-review` skill, and merged under CODEOWNERS and a ruleset.
- **Governance for local sessions.** Chapter 18 adds protecting agent configuration with CODEOWNERS and rulesets, Copilot approvals, and the controls for local sessions: assisted permissions, local sandboxing, and enterprise managed settings.

## Keep the book current

This book reflects GitHub Copilot's agent, skill, hook, and cloud agent capabilities as documented in December 2026. This surface area changes quickly — verify current behavior, file locations, and settings against GitHub's own documentation at `docs.github.com/en/copilot` before relying on any specific detail in a production rollout. Features GitHub marks as preview, such as `gh skill` and connectors, are the most likely to change.
