# Appendix A: Quick Reference — Agents

## Core BMM Agents

| Agent | Skill ID | Primary Phase | Menu Triggers | Core Responsibilities |
|---|---|---|---|---|
| Analyst (Mary) | `bmad-agent-analyst` | Phase 1 | `BP`, `FI`, `MR`, `DR`, `TR`, `CB`, `WB`, `DP` | Brainstorming, forge idea, market/domain/technical research, product brief, PRFAQ, document project |
| Product Manager (John) | `bmad-agent-pm` | Phases 2–3, 4 | `CP`, `VP`, `EP`, `CE`, `IR`, `CC` | Create/validate/update PRD, create epics and stories, implementation readiness, correct course |
| Architect (Winston) | `bmad-agent-architect` | Phase 3 | `CA`, `IR` | Create architecture, implementation readiness check |
| Developer (Amelia) | `bmad-agent-dev` | Phase 4 | `DS`, `QD`, `QA`, `CR`, `SP`, `CS`, `ER`, `IN` | Dev story, quick dev, QA tests, code review, sprint planning, create story, retrospective, forensic investigation |
| UX Designer (Sally) | `bmad-agent-ux-designer` | Phase 2 | `CU` | Create UX design specification (`bmad-ux`) |
| Technical Writer (Paige) | `bmad-agent-tech-writer` | All phases | `DP`, `WD`, `US`, `MG`, `VD`, `EC` | Document project, write doc, update standards, generate diagram, validate doc, explain concept |

## Trigger Type Reference

**Workflow triggers** (type the code alone, workflow starts and guides you): `BP`, `MR`, `DR`, `TR`, `CB`, `WB`, `CP`, `VP`, `EP`, `CE`, `IR`, `CA`, `CC`, `DS`, `QD`, `QA`, `CR`, `SP`, `CS`, `ER`, `IN`, `CU`, `DP`

**Conversational triggers** (type the code + description): `WD Write a deployment guide for our Quarkus service`, `US Always use RFC 7807 for error responses`, `MG Create a sequence diagram for the auth flow`, `VD Validate the architecture document`, `EC Explain the strangler fig pattern`

## Optional Module Agents

| Module | Agent | Skill ID | Description |
|---|---|---|---|
| TEA | Murat (Test Architect) | `bmad-tea` | Risk-based test strategy, 9 testing workflows |
| BMGD (`gds`) | Samus Shepard (Game Designer) | Via `bmad-game-dev` | Game brief, GDD creation, narrative design |
| BMGD | Cloud Dragonborn (Game Architect) | Via `bmad-game-dev` | Game architecture, engine-specific patterns |
| BMGD | Link Freeman (Game Developer) | Via `bmad-game-dev` | Game implementation, 60fps-first coding |
| BMGD | GLaDOS (Game QA) | Via `bmad-game-dev` | Game testing, platform certification |
| BMGD | Indie (Game Solo Dev) | Via `bmad-game-dev` | Quick prototype, quick dev for game jams |
| CIS | Carson | Via `bmad-party-mode` or `/cis` | Structured brainstorming, 23 techniques |
| CIS | Maya | Via CIS | Design thinking, five phases |
| CIS | Victor | Via CIS | Innovation strategy, Blue Ocean, JTBD |
| CIS | Dr. Quinn | Via CIS | Problem solving, Five Whys, TRIZ |
| CIS | Sophia | Via CIS | Storytelling, 25 narrative frameworks |
