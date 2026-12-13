# Chapter 5: Agent Skills — Reusable Procedural Knowledge

## 5.1 Skills vs. agents vs. instructions, one more time — and why the boundary is worth defending

This is the distinction teams get wrong most often, so state it plainly, and then defend it against the natural drift that happens once a team starts writing a lot of these files:

- **Instructions** describe how to write code *in general*, always.
- **An agent** is *who* is doing the work — a persona with a toolset.
- **A skill** is *how to do one specific, repeatable task* — loaded only when that task comes up, by whichever agent is active.

A `quarkus-architect` agent might, in the course of one conversation, load a `flyway-migration` skill, then a `panache-repository-scaffold` skill, without you ever mentioning either by name — Copilot matches your request against each skill's `description` and pulls in the relevant one.

The drift to watch for: once a team has a working skill, the path of least resistance for the *next* piece of knowledge is often "just add it to the same skill" or "just add it to `copilot-instructions.md`," rather than asking whether it's actually a new, separate skill. Resist this. A skill that's grown to cover five unrelated procedures is exactly as hard to route correctly as an agent that's grown five unrelated responsibilities (Chapter 4.6) — its description can no longer be specific, because it's no longer about one thing, and a vague description breaks the progressive-disclosure matching that makes skills useful in the first place (Section 5.3). If a procedure doesn't fit the existing skill's description without stretching it, it's a new skill, not an addition to the old one.

## 5.2 Anatomy of a `SKILL.md`

Skills are a **folder**, not a single file. At minimum, the folder holds `SKILL.md`; it can also hold `scripts/`, `templates/`, and `references/` subfolders that the agent only opens when the instructions inside `SKILL.md` tell it to — this lazy-loading of the folder's contents, not just of the skill's existence, is a second layer of progressive disclosure stacked on top of the description-matching layer, and it's what lets a skill bundle a genuinely large template or reference document without that size cost being paid unless the skill actually fires.

```
.github/skills/
└── quarkus-rest-resource/
    ├── SKILL.md
    ├── templates/
    │   ├── Resource.java.tmpl
    │   └── ResourceTest.java.tmpl
    └── scripts/
        └── verify-openapi.sh
```

```markdown
---
name: quarkus-rest-resource
description: >-
  Scaffolds a new JAX-RS resource in the Quarkus backend following this
  repo's hexagonal layout: resource, application service, and Panache
  repository, plus an integration test. Use when asked to "add an
  endpoint", "expose X via REST", or "create a new resource" in the
  backend.
license: Internal use only, claims-platform team
---

# When this skill is used

Follow this procedure exactly:

1. **Confirm the layer split** before writing code: a `XyzResource`
   (adapter.rest), an `XyzService` interface + implementation
   (application), and — only if new persistence is needed — a
   `XyzRepository` extending `PanacheRepositoryBase` (adapter.persistence).
2. Use `templates/Resource.java.tmpl` as the starting shape for the
   resource class; adapt package names and the entity type.
3. Every new endpoint must have Bean Validation annotations on its request
   DTO and a corresponding `@QuarkusTest` using `RestAssured`, based on
   `templates/ResourceTest.java.tmpl`.
4. After scaffolding, run
   `.github/skills/quarkus-rest-resource/scripts/verify-openapi.sh` from the
   repository root to confirm the generated OpenAPI schema is valid.
5. Never put `@Transactional` on the resource class — it belongs on the
   application service.

# Anti-patterns to avoid

- Returning JPA/Panache entities directly from a REST resource. Always
  map to a DTO.
- Catching `Exception` broadly in the resource layer instead of using a
  `jakarta.ws.rs.ext.ExceptionMapper`.
```

`SKILL.md` is only half the folder — the two `templates/` files and the `scripts/verify-openapi.sh` script it points to are what make this a *working* skill rather than a description of one. Here they are in full, so the folder shown in the directory listing above is actually complete rather than something you'd have to reconstruct yourself:

```java
// templates/Resource.java.tmpl
// Placeholders: {{Entity}} = e.g. "Refund", {{entityPath}} = e.g. "refunds"
package com.claims.adapter.rest;

import com.claims.application.{{Entity}}Service;
import com.claims.adapter.rest.dto.{{Entity}}RequestDto;
import com.claims.adapter.rest.dto.{{Entity}}ResponseDto;
import jakarta.validation.Valid;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;

@Path("/{{entityPath}}")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
public class {{Entity}}Resource {

    private final {{Entity}}Service service;

    public {{Entity}}Resource({{Entity}}Service service) {
        this.service = service;
    }

    @POST
    @Path("/{id}")
    public Response create(@PathParam("id") Long id, @Valid {{Entity}}RequestDto request) {
        {{Entity}}ResponseDto result = service.handle(id, request);
        return Response.status(Response.Status.CREATED).entity(result).build();
    }
}
```

```java
// templates/ResourceTest.java.tmpl
// Placeholders: {{Entity}} = e.g. "Refund", {{entityPath}} = e.g. "refunds"
package com.claims.adapter.rest;

import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.is;

@QuarkusTest
class {{Entity}}ResourceTest {

    @Test
    void returns201OnHappyPath() {
        given()
            .contentType(ContentType.JSON)
            .body("{}") // replace with a valid {{Entity}}RequestDto payload
        .when()
            .post("/{{entityPath}}/{id}", 1)
        .then()
            .statusCode(201);
    }

    @Test
    void returns404WhenEntityDoesNotExist() {
        given()
            .contentType(ContentType.JSON)
            .body("{}")
        .when()
            .post("/{{entityPath}}/{id}", 999_999)
        .then()
            .statusCode(404);
    }
}
```

```bash
#!/usr/bin/env bash
# scripts/verify-openapi.sh
# Fails the skill's procedure (non-zero exit) if the generated OpenAPI
# schema doesn't parse, so a malformed annotation on the new resource is
# caught before the pull request is opened rather than in code review.
set -euo pipefail

cd "$(git rev-parse --show-toplevel)/backend"
QUARKUS_PORT="${QUARKUS_PORT:-8081}"

./mvnw -q quarkus:dev -Dquarkus.http.port="${QUARKUS_PORT}" &
QUARKUS_PID=$!
trap 'kill ${QUARKUS_PID} 2>/dev/null || true' EXIT

for _ in {1..30}; do
  if curl -sf "http://localhost:${QUARKUS_PORT}/q/openapi" > /tmp/openapi.json; then
    break
  fi
  sleep 1
done

if [ ! -s /tmp/openapi.json ]; then
  echo "verify-openapi.sh: could not fetch OpenAPI schema" >&2
  exit 1
fi

python3 -c "import json,sys; json.load(open('/tmp/openapi.json'))" \
  && echo "verify-openapi.sh: OpenAPI schema is valid JSON"
```

The templates use a simple `{{Placeholder}}` convention rather than a templating engine — the skill's own instructions (step 2 above) tell the agent to substitute the real entity name and path itself, which a capable model does reliably for a substitution this mechanical, without needing an actual template-rendering tool call. The frontmatter has only the two required fields, `name` and `description`, plus the optional `license`. It deliberately has no `allowed-tools` line, and that needs explaining, because the first edition got this field wrong. **`allowed-tools` doesn't restrict what a skill can do; it pre-approves tools so Copilot uses them without asking for confirmation.** A tool that isn't listed still works — Copilot asks for permission first (in Copilot CLI, existing permission settings can allow it without a prompt). There is also no separate "platform script-execution mechanism": when a skill tells the agent to run `verify-openapi.sh`, the agent runs it with its shell tool, so the agent using this skill needs `execute`. What bounds a skill is the active agent's `tools` list (Chapter 4) and any hooks (Chapter 7), not the skill's own frontmatter. Section 5.6 explains why that distinction matters for security.

## 5.3 Progressive disclosure — why this scales, in more mechanical detail

If every skill's full body were injected into every request, context windows would fill with irrelevant procedures within a few turns, and — just as importantly for a large skill library — every additional skill your team wrote would make every *other* skill's chance of firing correctly slightly worse, since the model would be reasoning over an ever-growing pile of full procedure text rather than a compact set of routing descriptions. Instead, Copilot keeps only the lightweight `name` + `description` pairs from every skill in view at all times, and loads a skill's full `SKILL.md` body — and only that skill's — the moment the current task matches its description closely enough. This two-stage process (cheap description matching, then expensive full-content loading only for the winner) is the entire reason skills scale where a giant instructions file doesn't.

This is why writing a precise, trigger-rich `description` matters more than almost anything else in a skill: it *is* the routing logic, not documentation about the routing logic. A skill with a vague description ("Helps with backend tasks") will either never fire, because nothing about a specific request looks distinctively like "backend tasks" in general, or fire for everything and crowd out more specific skills, because a vague description is a superset of every specific one. A skill with a specific description ("Use when asked to add an endpoint, expose X via REST, or create a new resource in the backend") fires reliably and only when relevant, because it names the actual phrasings a request is likely to use.

A practical technique: when writing a skill's `description`, brainstorm three or four different ways a real developer might phrase the request that should trigger it, and include enough of that vocabulary that the match is robust to phrasing, not just to one exact wording. The `quarkus-rest-resource` example above does this explicitly — "add an endpoint," "expose X via REST," "create a new resource" are three different natural phrasings of the same underlying task, and including all three meaningfully increases the odds that whichever one a developer actually types is the one that fires the skill.

## 5.4 Where skills live, and portability

| Location | Scope |
|---|---|
| `.github/skills/`, `.claude/skills/`, or `.agents/skills/` | Project skills: committed to the repository, shared with the whole team, reviewed through pull requests. Copilot reads all three, so a skill written for another agent tool works without moving it |
| `~/.copilot/skills/` or `~/.agents/skills/` | Personal skills: across repositories, not shared with the team |
| `.copilot/skills/` in your dotfiles repository | Personal skills in cloud sandbox sessions (Chapter 9.3); not in Actions sessions |

Each skill is a directory with a lowercase, hyphenated name, and its `name` field typically matches it. Skills work in the cloud agent, Copilot code review, Copilot CLI, the Copilot app, and agent mode in VS Code, Visual Studio, and JetBrains IDEs — but not every location is read everywhere. A personal skill in `~/.copilot/skills/` is invisible to a cloud session, for example. Anything the team relies on belongs in the repository.

Because `SKILL.md` is now an open, cross-vendor format, a skill written for this book's Quarkus case study will also work, unmodified, if the same repository is opened in Claude Code or another compliant agent — a genuine advantage over the earlier generation of vendor-locked "Copilot Extensions." It's worth planning for this portability deliberately rather than as an accident: write skill procedures in terms a reasonable engineer would understand regardless of which specific agent tool executes them (avoid referencing Copilot-only concepts inside the procedure text itself where a more neutral phrasing works just as well), and you get a skill library that survives a future tooling change, which — given how quickly this ecosystem has moved in the last two years — is not a hypothetical concern.

## 5.5 Installing and updating shared skills with `gh skill`

Skills are easy to share, and GitHub CLI (2.90 or later) has a `gh skill` command, in public preview, for finding and installing them from GitHub repositories:

```shell
gh skill search openapi                                  # find skills by topic
gh skill preview github/awesome-copilot documentation-writer   # read before installing
gh skill install github/awesome-copilot documentation-writer --pin v1.2.0
gh skill update                                          # check installed skills for changes
gh skill publish --dry-run                               # validate a skill you maintain
```

Three properties make it worth using instead of copying folders by hand:

- **`preview` renders the skill and its file tree without installing anything.** It's the cheapest point at which to read what you're about to adopt.
- **`--pin` locks a skill to a tag or commit SHA**, so `gh skill update` skips it. Install an external skill pinned, and move the pin deliberately after reading the diff. (`@VERSION` installs a version without pinning it; the two forms are mutually exclusive.)
- **Installing records provenance** — source repository, ref, and tree SHA — in the skill's frontmatter. That's what `update` uses, and it's what a reviewer needs to answer "where did this come from?" months later.

GitHub's own documentation is blunt about the limits: skills "are not verified by GitHub and may contain prompt injections, hidden instructions, or malicious scripts." `gh skill` makes skills easier to fetch, update, and trace. It doesn't make them safe; Section 5.6 is about that.

## 5.6 Security: skills can run code, and this deserves its own discipline

A skill's `scripts/` folder can execute arbitrary code the moment an agent decides it's relevant, and its `allowed-tools` field can pre-approve `shell` or `bash` so the agent never asks for confirmation before running it. This combination — automatic relevance-triggering plus pre-approved execution — is the single riskiest capability described anywhere in Part II, because it removes both of the safeguards that would normally apply: a human isn't choosing to invoke this specific code, the description-matching logic is; and a human isn't confirming the specific command before it runs, the pre-approval already covered it.

Treat every skill — especially one pulled from a public repository — like an unreviewed dependency: **read the full `SKILL.md` body and every script before merging it into `.github/skills/`.** Specifically:

- Read the `SKILL.md` prose completely, not just skim the headers — a skill's instructions can direct an agent to use **any tool the active agent has**, including tools unrelated to the skill's stated purpose. `allowed-tools` doesn't narrow that; only the agent's `tools` list and hooks do.
- Open every file under `scripts/` and read it the way you'd read a new dependency's install script — because that's functionally what it is: code that will execute with whatever privileges the session has, triggered automatically.
- Check what `allowed-tools` pre-approves against what the skill's purpose needs. A skill described as "converts SVG images to PNG" pre-approving `shell` to run an image conversion binary is plausible; the same skill's script also reaching the network or reading environment variables is a mismatch worth asking about before merging.
- Only pre-approve `shell` or `bash` on skills your team wrote or has fully audited line by line — GitHub gives the same advice. This is worth treating as close to an absolute rule for anything sourced externally — the cost of auditing a script once, at merge time, is small compared to the cost of a compromised skill running with pre-approved shell access inside every future session that happens to match its description.

Two environment details sharpen this. In the **cloud agent**, every tool the agent has is already pre-granted, so `allowed-tools` changes nothing there: a skill that fires in a cloud session runs its scripts without any confirmation, whatever its frontmatter says. And **Copilot code review reads skills from the pull request's branch**, so a pull request can add or change the skill that reviews it (Chapter 12.7). Both are reasons to put `.github/skills/` under CODEOWNERS.

We return to this as part of a fuller threat model in Chapter 18, but the mental model worth carrying forward from this chapter is: **a skill is not just documentation your agent reads — it is, potentially, executable code your agent runs, automatically, based on a relevance match it computed itself.** Every review practice that would apply to accepting a new library dependency into your build applies here, and for the same underlying reason.
