# Build More, Architect Dreams

**A Complete Guide to the BMad Method — AI-Driven Agile Development**

*For developers, architects, product managers, and everyone in between*

*Second edition, for BMad Method v7.2*

> *"Think it through, then build it. You make the calls, so you understand what you ship."*
>
> — BMad Method Documentation

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](bmad-method.pdf){ .md-button .md-button--primary }

## Contents

**Part I: What, why, and how**

- [Chapter 1: What Is the BMad Method?](chapters/01-what-is-the-bmad-method.md)
- [Chapter 2: The Philosophy Behind BMad](chapters/02-the-philosophy-behind-bmad.md)
- [Chapter 3: How BMad Changes the Software Development Workflow](chapters/03-how-bmad-changes-the-workflow.md)

**Part II: Ecosystem and core workflow**

- [Chapter 4: The BMad Ecosystem — Skills, Agents & Modules](chapters/04-the-bmad-ecosystem.md)
- [Chapter 5: Clarify — From Idea to Intent](chapters/05-clarify.md)
- [Chapter 6: Plan — Requirements and the Ticket Tree](chapters/06-plan-requirements-and-tickets.md)
- [Chapter 7: Plan — UX, Architecture, and Stories](chapters/07-plan-ux-and-architecture.md)
- [Chapter 8: Build, Verify, and Adjust — Story by Story](chapters/08-build-verify-and-adjust.md)
- [Chapter 9: Brownfield Projects — Bringing BMad to Existing Codebases](chapters/09-brownfield-projects.md)
- [Chapter 10: Small Changes — Straight to `bmad-build`](chapters/10-small-changes.md)
- [Chapter 11: Unattended Builds — `bmad-build-auto` and BMad Loop](chapters/11-unattended-builds.md)

**Part III: Specialized topics**

- [Chapter 12: Party Mode — Your Whole Team in One Room](chapters/12-party-mode.md)
- [Chapter 13: Customizing and Extending BMad](chapters/13-customizing-and-extending.md)
- [Chapter 14: Security with BMad — Reviews, Decisions, and the Security-First Mindset](chapters/14-security.md)
- [Chapter 15: Testing with BMad — Tests in Every Build, the QA Skill, and the Test Architect](chapters/15-testing.md)
- [Chapter 16: The Creative Module — Clio and Structured Creativity](chapters/16-creative-module.md)
- [Chapter 17: Documentation — Writing, Reviewing, and Maintaining Docs After Paige](chapters/17-documentation.md)
- [Chapter 18: BMad for Developers](chapters/18-for-developers.md)
- [Chapter 19: BMad for IT Architects](chapters/19-for-it-architects.md)
- [Chapter 20: BMad for Product Managers and Business Stakeholders](chapters/20-for-product-managers.md)
- [Chapter 21: Game Development with BMad — The Game Dev Studio Module](chapters/21-game-development.md)

**Part IV: Reference**

- [Chapter 22: Common Questions and Pitfalls](chapters/22-common-questions-and-pitfalls.md)
- [Chapter 23: Getting Started Today](chapters/23-getting-started-today.md)
- [Appendix A: Quick Reference — Agents](chapters/appendix-a-agents.md)
- [Appendix B: Quick Reference — Skills and Commands](chapters/appendix-b-skills-and-commands.md)
- [Appendix C: Glossary](chapters/appendix-c-glossary.md)

</div>

## Foreword: Why This Book Exists

Software development has always been a collaboration between people and tools. First came text editors, then IDEs, then version control, then cloud infrastructure. Each wave amplified what a small team could build. We are now in the next wave: AI-assisted development.

But AI assistance, used naively, produces mediocre results. Ask an AI to "build me an app," and you get something generic — code that technically compiles, but doesn't reflect your constraints, your domain knowledge, your team's conventions, or your users' real needs. The AI does the thinking *for* you, and average thinking produces average software.

The **BMad Method** takes a different stance. It treats AI not as a code generator, but as a team of expert collaborators — a product manager, an architect, a developer, a UX designer — each guided by structured skills grounded in decades of agile practice. You bring the vision and domain knowledge. The AI agents bring structured process, consistency, and tireless execution.

### Who This Book Is For

This book is written for everyone who builds software, and for everyone who decides what gets built.

For **developers and architects**, it is a practitioner's guide. You will spend most of your time building and verifying — implementing stories, reviewing changes, iterating through build cycles — and you need to understand not just how to invoke the tools, but why they are designed the way they are. Chapters 8, 10, and 18 speak to you directly, and architects will add Chapters 7 and 19. The rest of the book explains the context you are implementing within.

For **product managers and business stakeholders**, it is a strategic guide. You are the authors of the requirements that every downstream decision inherits. Understanding why BMad invests so heavily in structured discovery — and what happens to teams that skip it — makes the difference between a PRD that enables excellent implementation and one that quietly guarantees failure. Chapters 5, 6, and 20 speak to you directly.

For **engineering managers and technical leads**, it is a process guide. BMad is not just a set of tools — it is a way of structuring human-AI collaboration that produces consistent, predictable, reviewable outcomes. Understanding how the four activities compound, how retrospectives improve the process over time, and how `AGENTS.md` and the ticket tree evolve into institutional memory will help you introduce BMad to a team effectively.

For **everyone**, the chapters on philosophy (Chapter 2) and how BMad changes the workflow (Chapter 3) are the foundation. Read them first, regardless of your role. The specific tool knowledge is perishable — between this book's first and second editions, almost every command name changed. The underlying principles did not.

### How to Read This Book

The book is structured in four parts.

The first part (Chapters 1–3) establishes the what, the why, and the how of BMad at a conceptual level. Read these chapters in order, especially if you are new to the framework.

The second part (Chapters 4–11) covers the BMad ecosystem and the core workflow — installation, agents, the four activities, existing codebases, small changes, and unattended builds. This is the operational core of the book. Developers will return to Chapters 8, 10, and 11 frequently. Architects will return to Chapter 7. Product managers will return to Chapter 6.

The third part (Chapters 12–21) covers specialized topics — Party Mode, customization, security, testing, the Creative module, documentation, the role-specific chapters, and game development. Read the chapters relevant to your context; you do not need to read every chapter in this section.

The fourth part (Chapters 22–23 and Appendices) is reference material. The Common Questions chapter is valuable when something isn't working as expected, and Chapter 23 covers installation and the upgrade from version 6.

You don't need to be a programmer to read this book. You do need to care about building the right software, in the right way, faster than before.

---

> **A note on versioning and active development**
>
> This second edition is based on **BMad Method v7.2.1** (December 2026) and was checked against the official documentation at `docs.bmad-method.org`. The first edition described v6.6.0. Version 7 is a ground-up rebuild: the four phases became four activities, sprint files became the ticket tree, `bmad-help` became the BMad Agent, and most workflows were renamed, merged, or replaced. Appendix B maps the old names to the new ones, and Chapter 23 covers the upgrade.
>
> BMad is under active development — new skills, agents, and modules are added regularly, and existing capabilities evolve. The principles described here are stable; specific skill names, steps, and module details may change after v7.2.1. One module still lags behind: Game Dev Studio runs only on the legacy v6.12 line, and Chapter 21 describes it in version 6 terms.
>
> Before relying on a specific workflow, check the official changelog for what has changed since v7.2.1:
>
> **`github.com/bmad-code-org/BMAD-METHOD/blob/main/CHANGELOG.md`**
>
> When in doubt, ask the BMad Agent (`/bmad`). It reads your installed skills and your project, and tells you what is available and what to do next.

### A Word on AI and Trust

There is a reasonable concern that a book about AI-assisted development, written with AI assistance, might be a self-serving argument for a technology the author benefits from promoting. It is worth naming that concern directly.

The BMad Method does not require you to trust AI with your most sensitive decisions. It does not automate the things that matter most — the product vision, the architectural judgement, the quality bar, the user empathy. Those remain yours. What BMad automates, or rather what it structures, is the mechanical work of translating good thinking into consistent, repeatable artefacts: the requirements document that captures your intent, the decision records that explain your architecture, the ticket that tells a developer precisely what to build.

The agents in BMad are not smarter than you. They are more consistent than you — more consistent than any human, in fact, at following a prescribed process without forgetting steps or cutting corners under time pressure. That consistency is their value. You supply the intelligence; they supply the discipline.

If you finish this book and conclude that BMad is not right for your team, that is a valid outcome. The underlying principles — build context before building software, make decisions explicit, let retrospectives improve the process — apply whether you use BMad or not. The framework is a vehicle for those principles, not the principles themselves.

### What This Book Is Not

This book is not a tutorial. It does not walk you through installing BMad, running your first workflow, and producing your first PRD step by step. For that level of guidance, the official documentation at `docs.bmad-method.org` is the better resource.

This book is an explanation of why BMad works — the reasoning behind its design, the problems each activity and skill is solving, and the principles that connect the pieces into a coherent whole. Understanding the why makes every workflow more useful: when you understand why the fresh chat rule exists, you follow it even when it feels inconvenient. When you understand why `AGENTS.md` matters, you invest in keeping it precise. When you understand why the code review must be independent, you resist the temptation to shortcut it.

The tutorials teach you to use the tools. This book teaches you to think about the problem the tools are solving. Both matter. But the thinking tends to produce better results than the tool usage alone.

### Acknowledgements

This book was written as a practical companion to the open-source BMad Method framework, which is the work of the BMad Code organization and its community of contributors. The framework's design — the four activities, the agent personas, the skill architecture — is their creation. This book attempts to explain it clearly and completely, and any errors of explanation are the author's, not the framework's.

The BMad community on Discord and GitHub has been the source of countless insights about how the framework works in practice versus how it works in theory. Real projects stress-test frameworks in ways that documentation cannot anticipate. The examples in this book are grounded in real usage patterns observed in that community.
