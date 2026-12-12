# 19 — Distribution and discovery

!!! abstract "In short"
    - Users find servers in their host's directory, in company registries,
      and on the websites of the services they already use. Most of these
      read the MCP Registry.
    - Describe the server the same way everywhere: in `server/discover`,
      in the registry's `server.json`, in a server card, in a bundle's
      manifest, and in the package. Generate them from one source, and test
      that they agree.
    - Publish a local server as a package that one command runs, and as a
      bundle that one click installs. Publish a remote server as a URL.
    - Write documentation for the people who install the server: what it
      can do, what it needs, what happens to their data, and how to get
      help.
    - Make trust checkable: a verified name, public source code, packages
      built and signed by your pipeline, few permissions, and no silent
      changes.

A team publishes its notes server on GitHub. The README says: clone the
repository, create a virtual environment, install the requirements, and
add a block to the host's configuration file, with the full path to
Python. A few colleagues manage. A month later, someone publishes a
package built from a fork, with a similar name and a better description,
and lists it in two directories. It is installed ten times as often as
the original. Three months later, its tool descriptions change in a minor
release, and nobody notices.

The team's server was good. Users could not find it, could not install it
easily, and could not tell it from the copy. This chapter covers how
servers are found and installed, and how to make yours the one users can
check: metadata, the MCP Registry and company registries, server cards,
bundles, documentation, and the signals that make a server trustworthy.

## How users find a server

| Where | Who looks there | What you provide |
| --- | --- | --- |
| The host's directory of servers | Users of that host | An entry in the MCP Registry, and whatever the host's maker asks for |
| A company registry | Employees, whose administrators approve servers | An entry the company can mirror, and answers to its security questions |
| The service's own website | Customers of the service | A page with the URL or the bundle, and instructions per host |
| The MCP Registry and its mirrors | Directories, developers, tools | `server.json` |
| A package index such as PyPI | Developers | A package with an entry point |
| A file someone sends | Desktop users | A signed bundle |

## One description, everywhere

The same facts about a server appear in many places: its name, title,
version, description, website, and icons. They appear in the server's
answer to `server/discover` (and, for older clients, in the answer to
`initialize`), in the registry's `server.json`, in a server card, in a
bundle's manifest, and in the package's metadata. When they disagree,
users and administrators see a different version in each place, and
cannot tell which one they are running.

The server states its own part with the arguments of `MCPServer`, and
reads its version from the installed package, so that `pyproject.toml`
is the one place where the version is set:

```python
from importlib.metadata import version

from mcp.server import MCPServer

mcp = MCPServer(
    "notes",
    title="Notes",
    version=version("notes-mcp"),  # the installed package's version, set in pyproject.toml
    description="Read the Markdown notes in a folder on your computer, and who changed them.",
    website_url="https://github.com/example/notes-mcp",
)
```

The title is what hosts show to users; the name is for programs. The
description says what the server is for in one sentence, written for the
person who decides whether to install it. It is not the place for
instructions to the model; those belong in the instructions and the tool
descriptions (Chapter 04).

## Packaging a local server

A local server is a Python package with an entry point:

```toml
[project]
name = "notes-mcp"
version = "1.4.0"
description = "An MCP server that reads the Markdown notes in one folder, and their history."
readme = "README.md"
license = "MIT"
requires-python = ">=3.10"
dependencies = ["mcp>=2.3,<3"]

[project.urls]
Repository = "https://github.com/example/notes-mcp"

[project.scripts]
notes-mcp = "notes_mcp.server:main"

[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"
```

Published on PyPI, it runs with one command, `uvx notes-mcp@1.4.0`, which
downloads the package into an isolated environment and starts it. Users
need `uv`, and nothing else: no repository to clone, no virtual
environment to set up, no path to Python. Many hosts take the command in
this form; the key names differ a little between hosts:

```json
{
  "mcpServers": {
    "notes": {
      "command": "uvx",
      "args": ["notes-mcp@1.4.0"],
      "env": {"NOTES_DIR": "/Users/kim/notes"}
    }
  }
}
```

- **Show the version in the instructions.** `uvx notes-mcp` without a
  version runs whatever was published last, which is convenient, and is
  also how a changed release reaches users who never agreed to it
  (Chapter 12). Let users choose, and say what each choice means.
- **Need no extra rights.** No `sudo`, no installation scripts, no
  services that start with the computer. Hosts that install servers with
  one click show the command and ask first; a command that asks for more
  than the server needs is a reason not to install it.
- **Allow a range of dependency versions,** such as `mcp>=2.3,<3`, so
  that the package installs next to others; pin exact versions in your
  own tests and builds.
- **Write nothing to standard output but protocol messages** (Chapter 15).

## The MCP Registry

The MCP Registry at `registry.modelcontextprotocol.io` is the official
list of public MCP servers. It holds metadata only: where a server's
package or URL is, and how to run it. The packages stay on PyPI, npm, and
the other package registries. Hosts' directories, company registries,
and other catalogs read it, and show their own selection. At the time of
writing, the registry is in preview.

An entry is a `server.json` file:

```json
{
  "$schema": "https://static.modelcontextprotocol.io/schemas/2025-12-11/server.schema.json",
  "name": "io.github.example/notes",
  "title": "Notes",
  "description": "Read the Markdown notes in a folder on your computer, and who changed them.",
  "version": "1.4.0",
  "repository": {"url": "https://github.com/example/notes-mcp", "source": "github"},
  "packages": [
    {
      "registryType": "pypi",
      "identifier": "notes-mcp",
      "version": "1.4.0",
      "runtimeHint": "uvx",
      "transport": {"type": "stdio"},
      "environmentVariables": [
        {"name": "NOTES_DIR", "description": "The folder with your notes", "isRequired": true}
      ]
    }
  ]
}
```

- **The name** has a namespace and a server name. `io.github.example/`
  belongs to the GitHub user or organization `example`, which proves it by
  logging in with GitHub. A namespace from a domain, such as
  `example.shop/`, belongs to whoever proves they control `shop.example`,
  with a DNS record or a file under `/.well-known/` on the website. Users
  can check either, and nobody else can publish under them.
- **The description** may have at most 100 characters.
- **The version** is the version of this entry. It is a single version,
  not a range, and not `latest`. The package's version is stated
  separately, and is usually the same.
- **The package** says where to get the server and how to run it: from
  PyPI, run with `uvx`, over stdio, with the environment variables it
  needs. Mark variables that hold secrets, such as API keys, with
  `"isSecret": true`, so that hosts handle them as secrets.

A remote server lists its URL instead of a package:

```json
{
  "$schema": "https://static.modelcontextprotocol.io/schemas/2025-12-11/server.schema.json",
  "name": "example.shop/orders",
  "title": "Shop orders",
  "description": "Find, track, cancel, and return your orders at the shop.",
  "version": "2.7.0",
  "websiteUrl": "https://shop.example/help/assistants",
  "remotes": [{"type": "streamable-http", "url": "https://mcp.shop.example/mcp"}]
}
```

Users sign in when they connect, so the entry contains no credentials
(Chapter 11).

The registry also checks that the package belongs to the entry's owner.
For a PyPI package, the package's README must contain the entry's name.
A comment is enough, so readers do not see it:

```markdown
# Notes for AI assistants

Lets your AI assistant read the Markdown notes in one folder, and see who
changed them. It reads nothing outside that folder, and changes nothing.

<!-- mcp-name: io.github.example/notes -->
```

Publishing takes three steps: publish the package to PyPI, then log in
and publish the entry with the registry's command-line tool:

```console
$ mcp-publisher login github
$ mcp-publisher publish
```

`mcp-publisher init` creates a first `server.json` from the project. In
a release pipeline, `mcp-publisher login github-oidc` proves the
repository with the token that GitHub Actions issues to the job, so no
secret is stored; the job needs the permission `id-token: write`. Pin the
version of the publisher in the pipeline, and publish only from your own
release tags, never from workflows that run code from pull requests.

A published version cannot be changed. A mistake is fixed by publishing
the next version. An old version can be marked as deprecated, or as
deleted, for example when it has a vulnerability.

## Company registries

Companies do not want their employees to install any server from the
internet. Their administrators run a registry of their own, which offers
the servers they have approved, often in the versions they have checked,
together with internal servers that the public registry does not accept.
Hosts that the company manages read only that registry. Registries that
follow the official one's API use the same `server.json` format, so an
approved entry can be copied.

To be approved, a server must answer an administrator's questions before
they ask them: what data it reads, where it sends data, which scopes it
requests (Chapter 11), what it logs (Chapter 18), how it handles
vulnerabilities, and how it announces changes (Chapter 17). The
documentation later in this chapter answers them. For servers that only
your own company uses, publish to its registry, not to the public one.

## Server cards

A remote server can also describe itself in a *server card*, a public
JSON document at a known address next to its endpoint, which development
tools and catalogs can read before they connect (Chapter 03). It states
the same facts as `server/discover` and `server.json`, so generate all
three from the same source. Server cards are in beta at the time of
writing, and their format may still change; the registry entry is what
catalogs read today.

## Bundles for local servers

An *MCP Bundle* is one file, with the extension `.mcpb`, that a desktop
host installs with a click, such as the Claude desktop app on macOS and
Windows. It is a ZIP archive with the server's code and a `manifest.json`
that tells the host how to run it and what to ask the user:

```json
{
  "manifest_version": "0.4",
  "name": "notes-mcp",
  "display_name": "Notes",
  "version": "1.4.0",
  "description": "Read the Markdown notes in a folder on your computer, and who changed them.",
  "author": {"name": "Example Notes Team", "url": "https://github.com/example"},
  "repository": {"type": "git", "url": "https://github.com/example/notes-mcp"},
  "license": "MIT",
  "server": {
    "type": "uv",
    "entry_point": "src/notes_mcp/server.py",
    "mcp_config": {
      "command": "uv",
      "args": ["run", "--directory", "${__dirname}", "src/notes_mcp/server.py"],
      "env": {"NOTES_DIR": "${user_config.notes_dir}"}
    }
  },
  "user_config": {
    "notes_dir": {
      "type": "directory",
      "title": "Notes folder",
      "description": "The folder with your Markdown notes. The server reads nothing outside it.",
      "required": true
    }
  },
  "tools": [
    {"name": "read_note", "description": "Read one note."},
    {"name": "note_history", "description": "Show who changed a note and when."}
  ],
  "compatibility": {"platforms": ["darwin", "linux", "win32"], "runtimes": {"python": ">=3.10"}}
}
```

- **`user_config`** is what the host asks the user for when it installs
  the bundle: a folder, a file, a text, a number, or a yes or no, each
  with a title and a description. A text marked `"sensitive": true` is
  masked and stored securely. The host passes the answers to the server,
  here as the variable `NOTES_DIR`.
- **`tools`** lists the tools for the user to see before installing.
  Keep it in step with the real tool list (Chapter 15).
- **The server type `uv`** lets the host install the dependencies listed
  in `pyproject.toml` for the user's platform. The older type `python`
  requires every dependency inside the bundle, which does not work across
  platforms for packages with compiled parts, such as `pydantic`, which
  the MCP SDK needs. The type `uv` came with version 0.4 of the manifest,
  which hosts are still adopting at the time of writing; check that your
  target hosts accept it.

The bundle tool packs, checks, and signs bundles:

```console
$ npm install -g @anthropic-ai/mcpb
$ mcpb validate manifest.json
$ mcpb pack . notes-mcp-1.4.0.mcpb
$ mcpb sign notes-mcp-1.4.0.mcpb --cert cert.pem --key key.pem
```

The signature uses a code-signing certificate, and shows that the bundle
has not changed since you signed it; `mcpb verify` checks it. Publish
the bundle as a release asset, and list it in the registry as a package
with `"registryType": "mcpb"`, the download URL as its identifier, and
the file's SHA-256 hash in `fileSha256`, which clients must compare
before they run it.

## Keeping the release files in step

`pyproject.toml`, `server.json`, `manifest.json`, and the README now
state the same facts in four places. A test keeps them in step, and runs
with the other tests before every release:

```python
import json
import tomllib
from pathlib import Path

from jsonschema import validate

HERE = Path(__file__).parent


def load(name: str) -> dict:
    return json.loads((HERE / name).read_text())


def test_versions_agree():
    project = tomllib.loads((HERE / "pyproject.toml").read_text())["project"]
    entry, bundle = load("server.json"), load("manifest.json")
    assert entry["version"] == entry["packages"][0]["version"] == project["version"]
    assert bundle["version"] == project["version"]


def test_registry_entry_matches_its_schema():
    validate(load("server.json"), load("schemas/server.schema.json"))  # a copy of the $schema


def test_readme_names_the_registry_entry():
    assert f"mcp-name: {load('server.json')['name']} " in (HERE / "README.md").read_text()
```

The schema is a copy of the file that `$schema` names, kept in the
repository, so the test needs no network. A release then raises the
version in all files at once, or the test fails.

## Documentation for the people who install a server

The model reads the tool descriptions. People read the documentation, and
they decide whether the model gets the tools at all:

| Section | Answers |
| --- | --- |
| What it does | What users can ask for, with examples; which tools only read and which change something |
| What it needs | Accounts, plans, permissions, and the settings to provide |
| Installing | For each host: the bundle, the URL, or the command with a version |
| Data | What the server reads, where it sends data, what it stores and logs, and for how long |
| Permissions | Which scopes it requests and why, and what an administrator can restrict (Chapter 11) |
| Limits | How many calls, how large the results, and what happens at the limit (Chapter 13) |
| Changes | A changelog, deprecated tools with their dates, the protocol revisions supported (Chapter 17) |
| Problems | Common errors and what to do; how to reach support |
| Security | How to report a vulnerability, and how fast you answer |

Generate the list of tools from the tool list that the tests pin
(Chapter 15), so that it cannot fall behind. Write for the person
installing: an administrator wants the data and permission sections
first, a user the examples.

## Signals that make a server trustworthy

A server runs with the user's data, and a local server with the user's
rights. Users and administrators decide whether to trust it from what
they can check:

| Signal | What it shows |
| --- | --- |
| A verified namespace in the registry | The entry comes from the owner of that GitHub account or domain |
| Public source code, linked from every listing | Anyone can check what the server does |
| Packages built and published by your pipeline | The package was built from that code. PyPI's trusted publishing needs no stored token, and records which repository and workflow built the package |
| A signed bundle | The bundle has not changed since you signed it |
| Versions that users choose, and a changelog | Nothing changes behind the user's back (Chapter 12) |
| Few permissions | Read-only tools marked as such, narrow scopes, no extra rights: little damage if something goes wrong |
| A data section and a security contact | Someone is responsible, and says what happens to the data |
| Passing the conformance tests (Chapter 15) | The server follows the protocol |
| Regular releases and answered issues | Someone maintains it |

Stars, download counts, and words like "official" in a name are not on
the list: anyone can make them. Use a distinct name, publish under the
namespace that users already know from your website, and link to the
registry entry and the repository from that website, so users can get
from a name they trust to the server.

## Checklist

- [ ] The server's name, title, version, and description are the same in
  `server/discover`, `server.json`, the bundle's manifest, and the
  package, and a test checks it.
- [ ] A local server is a package that one command runs, with a version
  users can pin, and needs no extra rights.
- [ ] The server is in the MCP Registry under a namespace you have
  verified, and published from your release pipeline.
- [ ] Servers for your own company are in its registry, not the public
  one.
- [ ] A remote server's card, if it has one, states the same facts as
  `server/discover`.
- [ ] A bundle is signed, lists the real tools, and asks the user only
  for what the server needs.
- [ ] The documentation covers what the server does, what it needs, its
  data, permissions, limits, changes, and how to report a vulnerability.
- [ ] Every listing links to the source code and the documentation.
