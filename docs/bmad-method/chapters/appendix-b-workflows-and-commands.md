# Appendix B: Quick Reference — Workflows & Commands

## Your Intelligent Guide
| Command | Purpose |
|---------|---------|
| `bmad-help` | Ask anything — detects your project state and advises on next steps. Runs automatically at the end of every workflow. |

## Installation Commands
| Command | Purpose |
|---------|---------|
| `npx bmad-method install` | Interactive install — prompts for modules and IDE |
| `npx bmad-method@next install` | Install latest prerelease (higher churn) |
| `npx bmad-method install --yes --modules bmm --tools claude-code` | Non-interactive install |
| `npx bmad-story-automator /path/to/project` | Install the Story Automator module |

## Phase 1 — Analysis
| Command | Purpose | Output |
|---------|---------|--------|
| `bmad-brainstorming` | Facilitated creative ideation | `brainstorming-report.md` |
| `bmad-forge-idea` | Pressure-test an idea until it hardens or dies cheaply | `forge-report.html` every run; `forged-idea.md` if hardened |
| `bmad-market-research` | Market and competitive analysis | Research findings |
| `bmad-domain-research` | Domain and industry research | Research findings |
| `bmad-technical-research` | Technical feasibility research | Research findings |
| `bmad-product-brief` | Structured product concept summary | `product-brief.md` |
| `bmad-prfaq` | Working Backwards challenge | `prfaq-{project}.md` |

## Phase 2 — Planning
| Command | Purpose | Output |
|---------|---------|--------|
| `bmad-prd` | Create / Update / Validate PRD | Create/Update: `PRD.md`, `addendum.md`, `.memlog.md`; Validate: `validation-report.html` + `.md` |
| `bmad-ux` | UX design specification (invoke via `bmad-agent-ux-designer`) | `ux-spec.md` |

## Phase 3 — Solutioning
| Command | Purpose | Output |
|---------|---------|--------|
| `bmad-create-architecture` | Technical architecture with embedded decision sections | `architecture.md` |
| `bmad-generate-project-context` | Auto-generate project conventions file (Analyst agent) | `project-context.md` |
| `bmad-create-epics-and-stories` | Break PRD into epics and stories | Epic files |
| `bmad-check-implementation-readiness` | Gate check before implementation | PASS / CONCERNS / FAIL |

## Phase 4 — Implementation
| Command | Purpose | Output |
|---------|---------|--------|
| `bmad-sprint-planning` | Initialize sprint tracking | `sprint-status.yaml` |
| `bmad-create-story` | Prepare a story for implementation | `story-{slug}.md` |
| `bmad-dev-story` | Implement a story | Working code + tests |
| `bmad-code-review` | Multi-layer adversarial code review | Approval or change requests |
| `bmad-sprint-status` | Current sprint progress | Human-readable summary |
| `bmad-correct-course` | Handle significant mid-sprint changes | Updated PRD + stories |
| `bmad-retrospective` | Epic retrospective | Lessons learned + project context updates |
| `bmad-investigate` | Forensic investigation of issues | `{slug}-investigation.md` |
| `bmad-qa-generate-e2e-tests` | Generate API and E2E tests | Test files in project framework |

## Quick Flow & Automation
| Command | Purpose | Output |
|---------|---------|--------|
| `bmad-quick-dev` | Unified plan + implement for small work | `spec-*.md` + code |
| `bmad-story-automator` | Autonomous implementation loop for one or more stories | Implemented stories, updated sprint status |
| `bmad-checkpoint-preview` | Guided human-in-the-loop review of a change | Structured walkthrough + review decision |

## Multi-Agent & Reviews
| Command | Purpose |
|---------|---------|
| `bmad-party-mode` | Bring all agents into one collaborative session |
| `bmad-review-adversarial-general` | Adversarial review of any artefact (code, config, architecture) |
| `bmad-review-edge-case-hunter` | Systematic boundary condition and edge case analysis |

## Document Management
| Command | Purpose | Output |
|---------|---------|--------|
| `bmad-distillator` | Lossless LLM-optimised compression of a document | Compressed version (3:1–4:1) |
| `bmad-shard-doc` | Split a large document into section files (deprecated) | Section files + `index.md` |
| `bmad-index-docs` | Generate a concise index of a document folder | `index.md` |
