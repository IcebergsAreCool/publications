# 08 — Skills

!!! abstract "In short"
    - A skill teaches the model a workflow that takes several tool calls and
      some judgment. The host shows the model only the skill's name and
      description, and loads the rest when a task needs it.
    - A skill is advice. Anything that must happen, such as a permission
      check, a limit, or the user's approval of an action, belongs in a
      tool.
    - Write skills in the Agent Skills format, for your own tools, and serve
      them with the Skills extension: `skills/list`, `skills/get`, and
      `resources/read`.
    - Users approve a skill as a whole. Every changed byte in any of its
      files asks them again, so build the manifest with each release and
      change skills deliberately.
    - Most hosts do not support the extension yet. Point to the skill from
      the server's instructions, offer the same workflow as a prompt, and
      test that skills and tools stay in step.

A project management server has three tools: `find_my_projects`,
`list_issues`, and `post_status_report`. Every Friday, team leads ask their
assistant for the weekly status report. Each report comes out differently.
One model lists every issue, another only the blocked ones. One posts the
report before anyone has read it. None of them uses the team's format,
which the model has never seen.

The tools are fine. What is missing is the workflow: which calls to make in
which order, what goes into the report, and when to ask the user. You could
write all of that into the server's instructions or the tool descriptions,
but then every conversation pays for it, including the many that never
write a report (Chapter 14). A *skill* holds such a workflow, and costs a
few lines until it is needed.

This chapter covers when a workflow belongs in a skill, how to write one
for your own tools, how to serve it, why every change makes users approve
it again, how to offer different skills to different users, what to do for
hosts without the extension, and how to test that skills and tools fit
together.

## Skill or tool?

A skill is text for the model. The model may follow it well, follow it
partly, or mix it up with another skill. That decides what may go into a
skill:

| Put it in a tool when… | Put it in a skill when… |
| --- | --- |
| The server must enforce it: permissions, limits, validation, the user's approval | The model should follow it, and a deviation costs quality, not safety |
| It is one action with one consequence | It is an order of several calls, with decisions between them |
| The result must be exact, such as a calculation or a file that programs read | The result is written for people, in a house style |
| It needs data or credentials that the server holds | It needs knowledge: terms, conventions, the team's format |
| The same calls always come together, with no decision between them | Only some conversations need it, and those differ |

The last row of the left column is Chapter 04's rule again: steps that
always come together are one tool. A skill is for workflows with judgment
in them.

The status report skill below says that the model should show the draft to
the user before posting it. For a report to one's own team, that is a
matter of quality. If posting reached customers, the approval would have
to be certain, and `post_status_report` would ask the user itself
(Chapter 07).

## Writing a skill for your own tools

Skills use the [Agent Skills](https://agentskills.io/specification) format,
which hosts also use for skills that do not come from MCP servers. A skill
is a folder with a file called `SKILL.md`, and optionally further files:
references, templates, and scripts.

```text
weekly-status-report/
├── SKILL.md
└── references/
    └── template.md
```

`SKILL.md` starts with frontmatter in YAML, followed by the instructions in
Markdown:

```markdown
---
name: weekly-status-report
description: Write the weekly status report for one of the user's projects, in the team's format. Use when the user asks for a status report, a weekly update, or a summary of what happened in a project this week.
metadata:
  version: "1.3.0"
---

# Weekly status report

1. If the user has not named the project, call `find_my_projects` and ask
   which one they mean.
2. Call `list_issues` with the project, `status` set to `done`, and `since`
   set to last Monday. These are the results of the week.
3. Call `list_issues` with `status` set to `blocked`. For each blocked issue,
   note who or what it waits for.
4. Fill in the template in [references/template.md](references/template.md).
   Keep each item to one line, and name people only by their role.
5. Show the draft to the user. Call `post_status_report` only after they
   have approved it, and post exactly the approved text.
```

The template is a file of its own, which the model reads only in step 4:

```markdown
# Status: {project}, week of {monday}

## Done
- {one line per finished issue}

## Blocked
- {issue}: waiting for {role or system}

## Next week
- {up to three priorities}
```

The format loads a skill in three stages. At the start of a conversation,
the host shows the model only the name and the description of every
skill, about a hundred tokens each. When a task matches, the model loads
the body of `SKILL.md`. Further files are read only when the body points to
them. Write for these stages:

- **The description decides whether the skill is used.** It is all the
  model sees until then, so it says what the skill does and when to use
  it, in the words users use: "status report", "weekly update". It may be
  up to 1,024 characters long.
- **The name follows strict rules:** up to 64 characters, lowercase
  letters, digits, and hyphens, and the same as the folder's name.
- **Name your tools exactly,** with their parameters and values. The skill
  is the only place where the model learns which call comes first.
- **Keep the body short.** The format recommends fewer than 500 lines.
  Move details, examples, and templates into further files, and link to
  them directly from `SKILL.md`, not through other files.
- **Write what the model cannot know.** It knows what a status report is.
  It does not know your format, your rule about naming people, or which
  status means "finished".
- **Prefer tools to scripts.** A skill can contain scripts, but whether a
  host runs a script from an MCP server, and where, is up to the host.
  Anything your server can do belongs in a tool, where the server runs it
  and checks every call.

The format has further optional fields in the frontmatter: `license`,
`compatibility`, and `allowed-tools`, a list of tools the skill may use
without asking. Hosts ignore `allowed-tools` in skills from MCP servers
unless the user explicitly approved it, so never rely on it.

## Serving skills with the Skills extension

The [Skills extension](https://modelcontextprotocol.io/extensions/skills/overview)
(`io.modelcontextprotocol/skills`) serves skills through MCP. A server that
offers it declares the extension and the `resources` capability, and
answers two methods:

| Method | What it returns |
| --- | --- |
| `skills/list` | Every skill the server offers: its URI, its frontmatter, and its *manifest*, the list of its files with a checksum and a size for each |
| `skills/get` | The same entry for one skill, by URI. A URI the server does not serve is answered with error -32602 |
| `resources/read` | The content of one file, by URI, as for any resource |

Each file has a URI of the form `skill://<skill>/<path>`, such as
`skill://weekly-status-report/references/template.md`. A server whose
skills live in folders, as in many projects, can serve them all with one
extension class. The Python SDK has no Skills extension in version 2.3, so
this one is built on the SDK's extension interface:

```python
import hashlib
from pathlib import Path
from typing import Any

import yaml

from mcp import MCPError
from mcp.server.extension import Extension, MethodBinding, ResourceBinding
from mcp.server.mcpserver.resources import TextResource
from mcp.types import INVALID_PARAMS, PaginatedRequestParams, RequestParams


class GetSkillParams(RequestParams):
    uri: str


class Skills(Extension):
    """Serves the skills in a folder through the Skills extension."""

    identifier = "io.modelcontextprotocol/skills"

    def __init__(self, folder: Path) -> None:
        self.files: dict[str, bytes] = {}  # URI -> content
        self.entries: dict[str, dict[str, Any]] = {}  # URI of SKILL.md -> listing entry
        for skill_md in sorted(folder.glob("*/SKILL.md")):
            name = skill_md.parent.name
            manifest = []
            for path in sorted(p for p in skill_md.parent.rglob("*") if p.is_file()):
                uri = f"skill://{name}/{path.relative_to(skill_md.parent).as_posix()}"
                data = path.read_bytes()
                self.files[uri] = data
                digest = "sha256:" + hashlib.sha256(data).hexdigest()
                manifest.append({"uri": uri, "digest": digest, "size": len(data)})
            frontmatter = yaml.safe_load(skill_md.read_text(encoding="utf-8").split("---")[1])
            if frontmatter["name"] != name:
                raise ValueError(f"{skill_md}: the name in the frontmatter must be {name!r}")
            uri = f"skill://{name}/SKILL.md"
            self.entries[uri] = {"uri": uri, "frontmatter": frontmatter, "resources": manifest}

    def resources(self) -> list[ResourceBinding]:
        return [
            ResourceBinding(TextResource(
                uri=uri, name=uri.removeprefix("skill://"), text=data.decode("utf-8"),
                mime_type="text/markdown" if uri.endswith(".md") else "text/plain",
            ))
            for uri, data in self.files.items()
        ]

    def methods(self) -> list[MethodBinding]:
        return [
            MethodBinding("skills/list", PaginatedRequestParams, self.list_skills),
            MethodBinding("skills/get", GetSkillParams, self.get_skill),
        ]

    async def list_skills(self, ctx: Any, params: PaginatedRequestParams) -> dict[str, Any]:
        return {"skills": list(self.entries.values()), "ttlMs": 300_000, "cacheScope": "public"}

    async def get_skill(self, ctx: Any, params: GetSkillParams) -> dict[str, Any]:
        if params.uri not in self.entries:
            raise MCPError(code=INVALID_PARAMS, message=f"No skill at {params.uri}")
        return {"skill": self.entries[params.uri], "ttlMs": 300_000, "cacheScope": "public"}
```

The server passes the extension to `MCPServer`, next to its tools:

```python
from datetime import date
from pathlib import Path
from typing import Literal

from mcp.server import MCPServer

from skills import Skills

mcp = MCPServer(
    "projects",
    instructions=(
        "Tools for the user's projects and their issues. To write a weekly "
        "status report, follow the skill skill://weekly-status-report/SKILL.md."
    ),
    extensions=[Skills(Path(__file__).parent / "skills")],
)


@mcp.tool()
def find_my_projects() -> str:
    """List the projects the current user works on."""
    return "apollo: Customer portal relaunch\nhermes: Billing migration"


@mcp.tool()
def list_issues(
    project: str,
    status: Literal["open", "blocked", "done"] = "open",
    since: date | None = None,
) -> str:
    """List a project's issues with a status, optionally only those changed since a date."""
    return "APO-112 Login with passkeys (done)\nAPO-118 Invoice download (done)"


@mcp.tool()
def post_status_report(project: str, text: str) -> str:
    """Post an approved status report to the project's channel."""
    return "Posted."
```

`server/discover` now lists `"extensions": {"io.modelcontextprotocol/skills":
{}}` among the capabilities, and `skills/list` returns (without `_meta`):

```json
{
  "skills": [
    {
      "uri": "skill://weekly-status-report/SKILL.md",
      "frontmatter": {
        "name": "weekly-status-report",
        "description": "Write the weekly status report for one of the user's projects, in the team's format. Use when …",
        "metadata": {"version": "1.3.0"}
      },
      "resources": [
        {
          "uri": "skill://weekly-status-report/SKILL.md",
          "digest": "sha256:2ce89643890f3dfa0d789135d2e1871dc4b2938500cb78dc434c78afafbc0e85",
          "size": 920
        },
        {
          "uri": "skill://weekly-status-report/references/template.md",
          "digest": "sha256:f5d7e96f5ddb467a86943307eb961542227ef5052e7f94388b1182db6d2c8bcc",
          "size": 172
        }
      ]
    }
  ],
  "ttlMs": 300000,
  "cacheScope": "public",
  "resultType": "complete"
}
```

A few details of the extension matter for a server author:

- **Every skill needs an answer from `skills/get`,** with the same entry as
  in the list, and every file in a manifest must be readable with
  `resources/read`.
- **Hosts identify a skill by its entry, not by the URI scheme.** A host
  must not treat a resource as a skill just because its URI starts with
  `skill://`.
- **A list may be incomplete,** and hosts must not take a missing skill as
  proof that the server has none. Large lists can be paged with a cursor,
  as other lists are.
- **Reading a file is not using the skill.** A host may read `SKILL.md`
  with `resources/read` to show it to the user, which does not activate it.
- **Skills have limits.** The extension caps a skill at 512 files and
  16 MiB, and the format's advice on short bodies keeps them much smaller.
- **Folders can be listed** with `resources/directory/read`, if the server
  declares `directoryRead` in the extension's settings. A server whose
  manifests list every file does not need it.

## Manifests and approval

The manifest is what makes skills from a server safe to use. A skill
changes what the model does, so hosts ask the user to approve a skill
before using it, and they bind that approval to the manifest: every URI and
every checksum. If the server later serves a changed file, even one byte in
a template, the approval no longer holds and the host asks again. Hosts
also compare the frontmatter field by field and show where the skill comes
from. This stops a server from changing a skill quietly after users have
approved it.

For a server author, that turns every change into a small release:

- **Build the manifest from the files of the release.** The sample computes
  it at startup, from files shipped with the server, so every instance of
  one release serves the same manifest. Never let a skill's files depend on
  anything that changes while the server runs: today's date, a database
  row, the user's name. Live data comes from tools.
- **Change skills in batches.** Each release with a changed skill asks
  every user again. Fix typos together with real changes, not one by one.
- **The version is for people.** `metadata.version` helps users and
  support tell versions apart, but hosts bind approval to the checksums,
  not to the version.
- **Keep rollouts short.** While old and new instances answer side by side,
  a host may see the manifest change back and forth.
- **Avoid dynamic skills.** A skill whose files cannot be listed in advance
  can say `"resources": "dynamic"` instead of a manifest. Then nothing pins
  its content, and hosts have less to check before they trust it.

The caching hints in the result tell hosts how long they may reuse the
list. Five minutes, as in the sample, is enough for a list that changes
only with releases.

## Different skills for different users

The extension leaves open whether every user sees the same skills. Nothing
stops a server from offering a skill for closing a sprint only to project
leads, or a skill per tenant with that tenant's format. If you do:

- **Mark the list as private.** If the skills depend on the user, your
  server must return `"cacheScope": "private"` in its `skills/list` and
  `skills/get` results. Otherwise a shared cache may serve one user's
  skills to another.
- **Answer `skills/get` and `resources/read` the same way.** A skill that
  the user does not see in the list does not exist for them: the same
  error -32602, the same "not found" for its files.
- **A skill is not a permission.** Hiding a skill hides advice, not
  abilities. The tools check what the user may do on every call
  (Chapter 11), whichever skills the user sees.
- **Do not offer skills for tools the user cannot call.** A skill whose
  steps fail at step two is worse than none.

## Hosts without the extension

Few hosts support the Skills extension yet, and the extension itself is in
beta. A server can still help the others:

1. **Point to the skill from the server's instructions,** as the sample
   does. The specification allows instructions to name skill URIs, and a
   host that reads resources can follow the pointer.
2. **The skill's files are ordinary resources.** A client without the
   extension sees them in `resources/list` and can read them with
   `resources/read`, like any other resource.
3. **Offer the workflow as a prompt,** for hosts that let users start
   prompts as commands (Chapter 03). Build it from the same files, so that
   there is one source:

```python
SKILL = Path(__file__).parent / "skills" / "weekly-status-report"


@mcp.prompt()
def weekly_status_report(project: str) -> str:
    """Write this week's status report for a project, in the team's format."""
    steps = (SKILL / "SKILL.md").read_text(encoding="utf-8").split("---", 2)[2]
    template = (SKILL / "references" / "template.md").read_text(encoding="utf-8")
    return f"Write the weekly status report for {project}.\n{steps}\nThe template:\n\n{template}"
```

4. **Make the tools work without the skill,** less well but correctly.
   Their descriptions say what comes next (Chapter 04), and the tools
   enforce what must happen.

Do not copy the whole workflow into the instructions or the tool
descriptions to make up for missing support. Every conversation would pay
for it, with or without a status report.

## Tests that keep skills and tools in step

A skill names tools, parameters, and values. When a tool is renamed, the
skill still names the old one, and nobody notices until the model tries to
follow it. A test catches that. A second test makes every change to a
skill's files deliberate, because each one asks users to approve the skill
again:

```python
import json
import re
from pathlib import Path

import pytest

from mcp import Client
from projects import mcp
from skills import Skills

HERE = Path(__file__).parent


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_skills_name_only_tools_that_exist():
    async with Client(mcp) as client:
        tools = {tool.name for tool in (await client.list_tools()).tools}
    for skill_md in (HERE / "skills").glob("*/SKILL.md"):
        named = set(re.findall(r"`([a-z]+(?:_[a-z]+)+)`", skill_md.read_text()))
        assert named <= tools, f"{skill_md.parent.name} names unknown tools: {named - tools}"


def test_skill_changes_are_deliberate():
    skills = Skills(HERE / "skills")
    current = {
        uri: [file["digest"] for file in entry["resources"]]
        for uri, entry in skills.entries.items()
    }
    approved = json.loads((HERE / "skills.lock.json").read_text())
    assert current == approved, "A skill changed, so users must approve it again."
```

The first test finds every name in backticks that looks like a tool name,
and checks that the server has such a tool. Renaming `post_status_report`
in the skill makes it fail with the unknown name. The second test compares
the checksums with a file in the repository, `skills.lock.json`. Whoever
changes a skill updates that file in the same commit, so the review shows
that users will be asked again.

These tests check that the skill fits the tools. Whether models follow it,
and write good reports, takes evaluation with models (Chapter 16).

## Checklist

- [ ] Everything that must happen is enforced by a tool. Skills contain
  only workflows whose steps the model may get wrong without harm.
- [ ] Each skill has a description that says what it does and when to use
  it, a name that matches its folder, and a short body that names tools
  exactly.
- [ ] Details and templates live in further files that `SKILL.md` links to
  directly. Anything executable is a tool, not a script in the skill.
- [ ] The server answers `skills/list`, `skills/get`, and `resources/read`
  for every skill and every file in its manifests.
- [ ] Manifests are built from the files of a release, contain nothing that
  changes at runtime, and change only on purpose.
- [ ] Lists that depend on the user are marked private, and no skill is
  treated as a permission.
- [ ] Hosts without the extension find the skill through the instructions,
  as resources, and as a prompt built from the same files.
- [ ] Tests check that skills name only existing tools, and that changed
  checksums are committed deliberately.
