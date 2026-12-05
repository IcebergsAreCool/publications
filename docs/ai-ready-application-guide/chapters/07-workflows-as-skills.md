# 07 — Workflows as skills over MCP

!!! abstract "In short"
    - Real work often takes several tool calls in a row. A *skill* is a
      packaged set of instructions that teaches an agent how to combine your
      tools for a recurring task.
    - If the steps must always happen in exactly the same way, do not write a
      skill. Write a composite use case in the core instead.
    - A skill grants no authority. Every call it describes still goes through
      a use case that checks permissions.
    - Serve skills from the MCP adapter, test that the tools they name exist,
      and measure whether they actually help.

Chapter 05 exposed each use case as one MCP tool. But real work is rarely one
call. "Work through this morning's support backlog" means: find the tickets
that have not been triaged, triage each one, draft replies for the urgent
ones, and report anything that is waiting for a person to review. An agent
that sees only a list of tools has to work out that sequence by itself, every
time, and it will do it a little differently each time.

This chapter shows how an MCP server can ship such workflows as **skills**:
packaged instructions that teach an agent how to combine the server's tools
for a recurring task. It also shows where skills fit in the hexagon, and when
a workflow should become a use case in the core instead.

## Two kinds of workflow

Before writing a skill, decide what kind of workflow you have.

| | Deterministic workflow | Judgment workflow |
| --- | --- | --- |
| Steps and order | Fixed, known in advance | Depend on content, context, or conversation with the user |
| Correctness | Must be exact, transactional, or auditable as a unit | Good outcomes vary; a person or agent judges them |
| Examples | Close a ticket and issue a credit note; nightly re-triage of stale tickets | Work through a backlog; investigate a customer complaint; prepare a weekly support summary |
| Belongs in | **The core**, as a composite use case | **A skill**, served by the MCP adapter |
| Exposed as | A tool (MCP) and an endpoint (REST) | A skill that calls existing tools |

The rule follows from the guide's core principle. If a sequence must happen
in exactly one way, write it in deterministic code and give it one entry
point. Do not ask a model to rebuild it from written instructions. Skills are
for the other cases, where the agent's flexibility is the point.

A composite use case is an ordinary use case that calls several other domain
operations in a fixed order:

```python
class CloseWithCredit:
    """Deterministic: always both, or neither."""
    def __call__(self, actor: Actor, cmd: CloseWithCreditCommand) -> Closure:
        with self._uow.transaction():
            ticket = self._close.execute(actor, cmd.ticket_id)
            note = self._credit.execute(actor, ticket, cmd.amount)
        return Closure(ticket.id, note.id)
```

Many workflows are a mix of both: a skill guides the steps that need
judgment and calls composite tools for the parts that must be exact.

## Where skills sit in the hexagon

A skill is **part of a driving adapter**. It is a manual for the MCP door,
written for a model to read, much like the tool descriptions in Chapter 05.
It belongs in `adapters/inbound/`, next to the MCP server, not in the core.

```mermaid
flowchart LR
    Agent[AI agent] -- "loads skill<br/>(instructions)" --> SK[Skills<br/>in MCP adapter]
    Agent -- "calls tools<br/>(as the skill directs)" --> MCP[MCP tools]
    MCP --> UC[Use cases<br/>in the core]
    SK -. "names" .-> MCP
```

This placement leads to the most important rule of the chapter:

!!! warning "A skill adds no authority"
    A skill can only tell an agent which tools to call and how. Every call
    still passes through a tool, into a use case, which authenticates,
    authorizes, and validates as usual. Never rely on a skill for correctness
    or safety. If an agent ignores the skill, misreads it, or uses a modified
    copy, the worst result is a poorly chosen sequence of permitted
    operations. It can never be a forbidden operation.

In practice, this means putting every rule in the right place. "Never refund
more than €200 without approval" belongs in the core's refund policy. The
skill may *mention* it, so that the agent plans well, but the core enforces
it. A rule such as "always draft a reply before closing" is less clear. It is
either a business rule, enforced in the close use case, or a recommendation,
stated in the skill. Decide which it is, and write the decision down.

```text
triage/adapters/inbound/
├── rest_api.py
├── mcp_server.py
└── mcp_skills/
    ├── triage-backlog/
    │   ├── SKILL.md
    │   └── references/
    │       └── priority-rubric.md   # generated from TriagePolicy
    └── investigate-complaint/
        └── SKILL.md
```

## Writing a workflow skill

A skill is a folder that contains a file called `SKILL.md`, and optionally
some supporting files. `SKILL.md` starts with a short header in YAML (the
*frontmatter*) with the skill's name and a description that tells the agent
when to use it. The body is plain Markdown instructions. Here is the backlog
workflow from the start of the chapter:

```markdown
---
name: triage-backlog
description: >
  Work through untriaged support tickets: triage each one, draft replies for
  urgent tickets, and report tickets that wait for human review. Use when the
  user asks to "go through", "clear", or "sort" the support queue or backlog.
license: Proprietary
metadata:
  version: "1.4.0"
---

# Triage the support backlog

## Steps

1. Call `list_untriaged_tickets` (default limit 20). If there are none,
   say so and stop.
2. For each ticket, call `triage_ticket` with its ID.
   - If the result has `needs_human_review: true`, do **not** draft a reply.
     The review has already been requested; note its `review_id`.
   - If the tool reports that triage is temporarily unavailable, stop
     and report how far you got. Do not retry more than once.
3. For tickets with priority `urgent` that do not need review, call
   `draft_reply`. Drafts are not sent; a person sends them.
4. Summarize the result for the user in a table: ticket, category, priority,
   and action taken. List the tickets waiting for review with their
   `review_id`.

## Judgment notes

- See [the priority rubric](references/priority-rubric.md) to explain
  priorities to the user. You cannot override a priority. If the user
  disagrees, use `request_review`.
- If the user asks you to handle a specific customer differently, follow
  that for this session but do not change ticket data to do so.

## Do not

- Do not close tickets or send replies. This workflow only prepares work.
```

Five guidelines follow from the hexagon:

1. **Name tools exactly, and test the names.** The skill refers to tools by
   their exact names, which turns those names into a contract between the
   skill and the adapter. Add a CI test that reads every skill and fails if
   it names a tool the MCP adapter does not offer.
2. **Treat the outcomes the skill relies on as a public contract.** The skill
   reacts to the `needs_human_review` flag and to the "temporarily
   unavailable" error. Both come from the core's results and errors
   (Chapter 05), so the skill is only as stable as they are.
3. **Generate reference material from the core.** The priority rubric lists
   the categories and priorities that `TriagePolicy` actually accepts.
   Generate it from the policy's configuration when you build the release,
   instead of writing it by hand, and it cannot go out of date.
4. **Put limits on everything.** Agents follow open-ended instructions for a
   long time. Every skill should say when to stop, how often to retry, and how
   many items to handle at once, as the example does.
5. **Avoid scripts.** Skills may contain scripts that run on the user's
   computer, outside your hexagon and its controls, and AI applications ask
   the user separately before running them. If a step needs code, make it a
   tool backed by a use case instead.

## The MCP Skills extension

So far, a skill is just a folder of files. This section describes how an MCP
server offers skills to AI applications (in MCP terms, *hosts*). It matters
most to whoever implements the server.

MCP defines an official extension for serving skills:
**`io.modelcontextprotocol/skills`**, specified in
[SEP-2640](https://modelcontextprotocol.io/seps/2640-skills-extension) and
documented in the
[Skills extension overview](https://modelcontextprotocol.io/extensions/skills/overview).
It packages skills in the open
[Agent Skills format](https://agentskills.io/specification) and serves them
using MCP's existing resources primitive.

!!! note "Maturity"
    SEP-2640 is marked Final, and the extension targets protocol revision
    `2026-07-28` or later. At the time of writing, SDK and host support is
    still being implemented. Check the
    [client support matrix](https://modelcontextprotocol.io/extensions/client-matrix)
    before relying on it, and plan the fallbacks described below.

A server that offers skills declares both resources and the extension in its
capabilities:

```json
{
  "capabilities": {
    "resources": {},
    "extensions": {
      "io.modelcontextprotocol/skills": { "directoryRead": true }
    }
  }
}
```

The folder name must match the `name` in the skill's frontmatter. Every file
is addressed by a URI of the form `skill://<skill-path>/<file-path>`, for
example `skill://triage-backlog/SKILL.md`, and is read with the standard
`resources/read`. Keep each skill within 512 files and 16 MiB.

Clients find skills through `skills/list`. It returns a *manifest* for each
skill: the URI of its `SKILL.md`, its frontmatter, and every file with its
size and a SHA-256 checksum (`digest`). `skills/get` returns the manifest of
a single skill. With `directoryRead`, clients can also browse a skill's
folders with `resources/directory/read`.

AI applications use these manifests in two ways:

- **Loading on demand.** The model first sees only names and descriptions;
  files are loaded only when they are needed. The specification forbids
  fetching files earlier, for example when connecting or listing.
- **Approval tied to content.** The application checks sizes, checksums, and
  frontmatter against the manifest, and asks the user to approve a skill
  before using it. If any file changes, the approval is revoked, and the user
  must approve the skill again.

A trimmed `skills/list` result looks like this:

```json
{
  "resultType": "complete",
  "skills": [
    {
      "uri": "skill://triage-backlog/SKILL.md",
      "frontmatter": {
        "name": "triage-backlog",
        "description": "Work through untriaged support tickets: triage, draft urgent replies, report pending reviews."
      },
      "resources": [
        { "uri": "skill://triage-backlog/SKILL.md", "digest": "sha256:…", "size": 2140 },
        { "uri": "skill://triage-backlog/references/priority-rubric.md", "digest": "sha256:…", "size": 812 }
      ]
    }
  ],
  "ttlMs": 300000,
  "cacheScope": "public"
}
```

## Serving skills from the MCP adapter

Skills are served from the same MCP adapter and composition root as the
tools. Where your SDK supports the extension, registration is a few lines.
SEP-2640 illustrates a Python decorator along these lines:

```python
SKILLS_DIR = Path(__file__).parent / "mcp_skills"

@server.skill("triage-backlog")          # → skill://triage-backlog/SKILL.md
def triage_backlog():
    return SKILLS_DIR / "triage-backlog"
```

Check your SDK's current API. The decorator name and signature are the
SEP's illustration, not a guaranteed interface.

Without SDK support, the adapter builds the manifest itself. It walks the
skill folder, computes each file's checksum and size, answers `skills/list`
and `skills/get` from that manifest, and serves each file through
`resources/read`. Compute the manifest **when you build the release** and ship
it with the release. Checksums then change only when a release changes a
skill. That matters because every change forces users to approve the skill
again.

### Fallbacks for AI applications without the extension

Until support is widespread, offer the same skill files through MCP's basic
building blocks as well. Keep one source, the skill folder, and generate every
form from it:

| Form | How | Trade-off |
| --- | --- | --- |
| Skills extension | `skills/list`, `skills/get`, `resources/read` | Best: on-demand loading, content-bound approval |
| **Prompt** | An MCP prompt `triage_backlog` that returns `SKILL.md` as its message | User-invoked (often shown as a slash command), so the user starts it explicitly. Good for workflows a user kicks off. |
| **Resource** | `skill://triage-backlog/SKILL.md` as a plain resource | The host or user must choose to attach it, with no approval semantics |
| **Tool** | `get_workflow_instructions(name)` | Works everywhere, but instructions arrive as tool output, which many hosts treat as untrusted data. Use only as a last resort. |

With FastMCP, the prompt and resource fallbacks look like this:

```python
from mcp.server.fastmcp.prompts import Prompt


def _constant(text: str):
    def body() -> str:          # no parameters: FastMCP would expose them
        return text             # as prompt arguments or URI template fields
    return body


def register_skill_fallbacks(mcp: FastMCP, skills_dir: Path) -> None:
    for skill in sorted(p for p in skills_dir.iterdir() if (p / "SKILL.md").is_file()):
        name = skill.name
        text = (skill / "SKILL.md").read_text(encoding="utf-8")
        description = parse_frontmatter(text)["description"]

        mcp.add_prompt(Prompt.from_function(
            _constant(text), name=name.replace("-", "_"), description=description))

        mcp.resource(f"skill://{name}/SKILL.md", name=name,
                     description=description,
                     mime_type="text/markdown")(_constant(text))
```

## Skills per actor and tenant

Skills follow the same client profiles as tools (layer 1 in Chapter 06): a
client only sees skills whose tools it can see. A server may also offer
different skills to different users. It might offer an administrator a
`rebuild-search-index` workflow and hide it from support staff, or ship
variants for particular tenants.

This is a usability choice, not a security control. Hiding a skill does not
remove the permission checks from the tools it would call; keep authorization
in the use cases. Remember too that a skill's URI and content are part of its
identity. Variants for different tenants need different names or paths, and
users approve each variant separately.

## REST clients and the promotion path

Skills are specific to agents and MCP. A REST client gets no skill. It gets
the same tools as endpoints, plus any composite use cases. This asymmetry is
healthy. It is the reason judgment workflows stay out of the core.

Watch for skills that harden. If evaluation shows that a skill's steps are
always the same, that the order matters for correctness, or that REST clients
need the same workflow, **promote it**: move the sequence into a composite use
case, expose it as one tool and one endpoint, and shrink the skill to the
judgment that remains. The reverse also happens. If a composite use case
keeps gaining options for situations that need judgment, part of it may be
better as a skill.

## Evaluating workflow skills

A skill is a prompt that spans many turns, so evaluate it as one
(Chapter 11). Build a set of scenarios with seeded data: an empty backlog, a
backlog with review cases, an outage of the model adapter, and a user who
disputes a priority.

For each scenario, check two things:

- **The path.** Look at the sequence of tool calls the agent made (its
  *trajectory*). Were the required calls made? Were forbidden calls avoided?
  Did loops stay within their limits, and did the agent stop when it should?
  A recorded MCP session against fake driven adapters makes these checks
  repeatable and cheap; this is the hexagon paying off again.
- **The outcome.** Is the final state in the fake repositories correct? Is
  the summary given to the user accurate?

Then run the same scenarios once more without the skill. If the skill does
not measurably improve task success or consistency, delete it.

Version skills in `metadata.version`, evaluate every change before release,
and remember that published changes trigger re-approval for every user.

## Operating skills

Once skills are live, observe whether they are used. Log `skills/list`,
`skills/get`, and `resources/read` calls for skill URIs, tagged with the actor
and channel. The server generally cannot see which skill an agent is
following, so correlate by session and time rather than assuming.

Skills, the tool names they use, and the error taxonomy they depend on change
together, so release them together. Retire them deliberately, too: removing
or renaming a tool breaks every skill that names it. The CI check described
above catches your own skills, but users may have copied a skill elsewhere,
so document deprecations for them.

## Checklist

- [ ] Each workflow has been classified as deterministic (composite use case)
  or judgment (skill).
- [ ] No skill is needed for correctness or safety; all rules are enforced in
  use cases.
- [ ] Skills live in the MCP adapter, generated reference material comes from
  the core, and a CI test verifies every referenced tool exists.
- [ ] Skills are served through the `io.modelcontextprotocol/skills` extension,
  with prompt or resource fallbacks generated from the same files.
- [ ] Manifests and digests are produced at build time and change only with
  intentional releases.
- [ ] Server-provided skills contain no host-executed scripts, or those
  scripts are explicitly justified and reviewed.
- [ ] Skills are versioned and evaluated with trajectory and outcome checks,
  including a comparison without the skill.
