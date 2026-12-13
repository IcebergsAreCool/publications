# Building Agents for GitHub Copilot

**Custom Agents, Skills, and Cloud Automation for Modern Software Teams**

*A field guide for architects and engineering teams building on Java/Quarkus and Angular*

## How to Read This Book

This book is split into four parts. Part I gives you the vocabulary of the AI coding agent ecosystem — the same concepts show up under different names in every vendor's tooling, so it's worth learning them once, generically, before we look at GitHub's implementation. Part II walks through every extension point GitHub Copilot exposes: instructions, custom agents, Agent Skills, MCP servers, and the cloud coding agent. Part III is a single running case study — a claims-processing feature built with **Quarkus** on the backend and **Angular** on the frontend — where we build a small team of custom agents and skills end to end. Part IV covers governance and rollout at organization scale, with a substantially deeper look at the security model, since that's the area where a wrong assumption costs the most.

Every code listing in this book is a real, working file you can commit to `.github/` in your own repository. Security-relevant details — tool scoping, firewall behavior, credential handling — are called out inline wherever they first come up, not just in the dedicated security chapter, because in practice these decisions get made at the moment you write an agent or skill file, not later during a review.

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
- [Chapter 7: The Coding Agent — GitHub's Cloud Agent in Depth](chapters/07-the-coding-agent.md)

**Part III — Hands-On: Building a Feature End to End**

- [Chapter 8: Case Study Setup](chapters/08-case-study-setup.md)
- [Chapter 9: Building the Agent Team](chapters/09-building-the-agent-team.md)
- [Chapter 10: Building the Skills](chapters/10-building-the-skills.md)
- [Chapter 11: Wiring the Backend to the Coding Agent](chapters/11-wiring-the-backend.md)
- [Chapter 12: The Full Run — Issue to Merged PR](chapters/12-the-full-run.md)

**Part IV — Operating Agents at Scale**

- [Chapter 13: Governance and Security](chapters/13-governance-and-security.md)
- [Chapter 14: Rolling This Out to a Team](chapters/14-rolling-out-to-a-team.md)

**Reference**

- [Appendix: Quick Reference](chapters/appendix-quick-reference.md)

</div>

## Keep the book current

This book reflects GitHub Copilot's agent, skill, and cloud-agent capabilities as documented through mid-2026. This surface area changes quickly — verify current behavior, file locations, and settings against GitHub's own documentation before relying on any specific detail in a production rollout.
