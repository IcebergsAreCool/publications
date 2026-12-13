# Build More, Architect Dreams

**A Complete Guide to the BMad Method — AI-Driven Agile Development**

*For developers, architects, product managers, and everyone in between*

> *"Traditional AI tools do the thinking for you, producing average results. BMad agents and facilitated workflows act as expert collaborators who guide you through a structured process to bring out your best thinking in partnership with the AI."*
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

- [Chapter 4: The BMad Ecosystem — Tools, Agents & Modules](chapters/04-the-bmad-ecosystem.md)
- [Chapter 5: Phase 1 — Analysis (From Idea to Foundation)](chapters/05-phase-1-analysis.md)
- [Chapter 6: Phase 2 — Planning (Defining What to Build)](chapters/06-phase-2-planning.md)
- [Chapter 7: Phase 3 — Solutioning (Deciding How to Build It)](chapters/07-phase-3-solutioning.md)
- [Chapter 8: Phase 4 — Implementation (Building Story by Story)](chapters/08-phase-4-implementation.md)
- [Chapter 9: Brownfield Projects — Bringing BMad to Existing Codebases](chapters/09-brownfield-projects.md)
- [Chapter 10: Quick Flow — The Fast Track](chapters/10-quick-flow.md)
- [Chapter 11: BMad Story Automator — Autonomous Implementation Loop](chapters/11-story-automator.md)

**Part III: Specialized topics**

- [Chapter 12: Party Mode — Your Whole Team in One Room](chapters/12-party-mode.md)
- [Chapter 13: Customizing and Extending BMad](chapters/13-customizing-and-extending.md)
- [Chapter 14: Security with BMad — Workflows, Reviews, and the Security-First Mindset](chapters/14-security.md)
- [Chapter 15: Testing with BMad — The Built-in QA Workflow and Test Architect Module](chapters/15-testing.md)
- [Chapter 16: The Creative Intelligence Suite — Structured Creativity in BMad](chapters/16-creative-intelligence-suite.md)
- [Chapter 17: Paige the Technical Writer — Documentation as a First-Class Concern](chapters/17-technical-writer.md)
- [Chapter 18: BMad for Developers](chapters/18-for-developers.md)
- [Chapter 19: BMad for IT Architects](chapters/19-for-it-architects.md)
- [Chapter 20: BMad for Product Managers and Business Stakeholders](chapters/20-for-product-managers.md)
- [Chapter 21: Game Development with BMad — The Game Dev Studio Module](chapters/21-game-development.md)

**Part IV: Reference**

- [Chapter 22: Common Questions and Pitfalls](chapters/22-common-questions-and-pitfalls.md)
- [Chapter 23: Getting Started Today](chapters/23-getting-started-today.md)
- [Appendix A: Quick Reference — Agents](chapters/appendix-a-agents.md)
- [Appendix B: Quick Reference — Workflows & Commands](chapters/appendix-b-workflows-and-commands.md)
- [Appendix C: Glossary](chapters/appendix-c-glossary.md)

</div>

## Foreword: Why This Book Exists

Software development has always been a collaboration between people and tools. First came text editors, then IDEs, then version control, then cloud infrastructure. Each wave amplified what a small team could build. We are now in the next wave: AI-assisted development.

But AI assistance, used naively, produces mediocre results. Ask an AI to "build me an app," and you get something generic — code that technically compiles, but doesn't reflect your constraints, your domain knowledge, your team's conventions, or your users' real needs. The AI does the thinking *for* you, and average thinking produces average software.

The **BMad Method** takes a different stance. It treats AI not as a code generator, but as a team of expert collaborators — a product manager, an architect, a developer, a UX designer — each guided by structured workflows grounded in decades of agile practice. You bring the vision and domain knowledge. The AI agents bring structured process, consistency, and tireless execution.

### Who This Book Is For

This book is written for everyone who builds software, and for everyone who decides what gets built.

For **developers and architects**, it is a practitioner's guide. You will spend most of your time in Phase 4 — implementing stories, running code reviews, iterating through build cycles — and you need to understand not just how to invoke the tools, but why they are designed the way they are. Chapters 8, 17, and 18 speak to you directly. The rest of the book explains the context you are implementing within.

For **product managers and business stakeholders**, it is a strategic guide. You are the authors of the requirements that every downstream decision inherits. Understanding why BMad invests so heavily in structured discovery — and what happens to teams that skip it — makes the difference between a PRD that enables excellent implementation and one that quietly guarantees failure. Chapters 6, 20, and the analysis phase chapters speak to you directly.

For **engineering managers and technical leads**, it is a process guide. BMad is not just a set of tools — it is a way of structuring human-AI collaboration that produces consistent, predictable, reviewable outcomes. Understanding how the four phases compound, how retrospectives improve the process over time, and how the project context file evolves into institutional memory will help you introduce BMad to a team effectively.

For **everyone**, the chapters on philosophy (Chapter 2) and how BMad changes the workflow (Chapter 3) are the foundation. Read them first, regardless of your role. The specific tool knowledge is perishable — command names change, workflows evolve. The underlying principles are stable.

### How to Read This Book

The book is structured in four parts.

The first part (Chapters 1–3) establishes the what, the why, and the how of BMad at a conceptual level. Read these chapters in order, especially if you are new to the framework.

The second part (Chapters 4–11) covers the BMad ecosystem and the core workflow — installation, agents, the four phases, Quick Flow, the Automator, and Party Mode. This is the operational core of the book. Developers will return to Chapters 8, 10, and 11 frequently. Architects will return to Chapter 7. Product managers will return to Chapter 6.

The third part (Chapters 12–21) covers specialized topics — customization, security, testing, the CIS creative suite, documentation, the role-specific chapters, and game development. Read the chapters relevant to your context; you do not need to read every chapter in this section.

The fourth part (Chapters 22–23 and Appendices) is reference material. The Common Questions chapter is valuable when something isn't working as expected.

You don't need to be a programmer to read this book. You do need to care about building the right software, in the right way, faster than before.

---

> **A note on versioning and active development**
>
> This book is based on **BMad Method v6.6.0**. BMad is under active development — new workflows, agents, and modules are added regularly, and existing capabilities evolve as the framework matures. While the core philosophy and four-phase structure described here are stable, specific command names, workflow steps, module details, and agent capabilities may have changed since this version. As of the time of writing (May 2026), the current live version remains **v6**; no v7 release has been announced.
>
> Before starting a new project or relying on any specific workflow described in this book, check the official changelog for what has changed since v6.6.0:
>
> **`github.com/bmad-code-org/BMAD-METHOD/blob/main/CHANGELOG.md`**
>
> When in doubt, `bmad-help` is always the authoritative guide for the version you have installed — it reads your actual installed skills and tells you exactly what is available and what to do next.

### A Word on AI and Trust

There is a reasonable concern that a book about AI-assisted development, written with AI assistance, might be a self-serving argument for a technology the author benefits from promoting. It is worth naming that concern directly.

The BMad Method does not require you to trust AI with your most sensitive decisions. It does not automate the things that matter most — the product vision, the architectural judgement, the quality bar, the user empathy. Those remain yours. What BMad automates, or rather what it structures, is the mechanical work of translating good thinking into consistent, repeatable artefacts: the requirements document that captures your intent, the architecture document that records your decisions, the story file that tells a developer precisely what to build.

The agents in BMad are not smarter than you. They are more consistent than you — more consistent than any human, in fact, at following a prescribed process without forgetting steps or cutting corners under time pressure. That consistency is their value. You supply the intelligence; they supply the discipline.

If you finish this book and conclude that BMad is not right for your team, that is a valid outcome. The underlying principles — build context before building software, make decisions explicit, let retrospectives improve the process — apply whether you use BMad or not. The framework is a vehicle for those principles, not the principles themselves.

### What This Book Is Not

This book is not a tutorial. It does not walk you through installing BMad, running your first workflow, and producing your first PRD step by step. For that level of guidance, the official documentation at `docs.bmad-method.org` is the better resource.

This book is an explanation of why BMad works — the reasoning behind its design, the problems each phase and workflow is solving, and the principles that connect the pieces into a coherent whole. Understanding the why makes every workflow more useful: when you understand why the fresh chat rule exists, you follow it even when it feels inconvenient. When you understand why the project context file matters, you invest in making it precise. When you understand why the code review must be independent, you resist the temptation to shortcut it.

The tutorials teach you to use the tools. This book teaches you to think about the problem the tools are solving. Both matter. But the thinking tends to produce better results than the tool usage alone.

### Acknowledgements

This book was written as a practical companion to the open-source BMad Method framework, which is the work of the BMad Code organization and its community of contributors. The framework's design — the phase structure, the agent personas, the workflow architecture — is their creation. This book attempts to explain it clearly and completely, and any errors of explanation are the author's, not the framework's.

The BMad community on Discord and GitHub has been the source of countless insights about how the framework works in practice versus how it works in theory. Real projects stress-test frameworks in ways that documentation cannot anticipate. The examples in this book are grounded in real usage patterns observed in that community.
