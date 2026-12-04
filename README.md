# AI-Ready Application Guide

A practical guide to designing, building, evaluating, and operating
applications that use AI responsibly and reliably.

The book's thesis: **hexagonal architecture (ports and adapters) is the best
architecture for AI-ready applications.** Models are adapters behind ports the
application owns, and every entry point — including a REST API and an MCP
server for AI agents — is a thin adapter over the same use cases. The MCP
server can also ship multi-step agent workflows as skills.

## Run locally

Requires Python 3.10 or later.

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
zensical serve
```

Open the local address printed by Zensical.

`zensical serve` can crash with `RuntimeError: No such file or directory` when
pages are deleted, renamed, or reordered while it is running (a known issue in
Zensical 0.1.x). To restart it automatically after a crash, run:

```bash
scripts/serve.sh
```

Arguments are passed through to `zensical serve`. Press Ctrl+C to stop.

To build the static site:

```bash
zensical build
```

The generated site is written to `site/`.

## Publish with GitHub Pages

The workflow in `.github/workflows/pages.yml` builds the site and publishes it
when changes are pushed to `main`. In the repository settings, choose **Pages**
as the deployment source and select **GitHub Actions**. The first deployment
may take a few minutes to become available.

## Chapters

The book is written as separate Markdown files under `docs/chapters/`. Update
the `nav` section in `mkdocs.yml` when adding, removing, or reordering chapters.

## Contributing

Keep recommendations vendor-neutral where possible, and frame architectural
guidance in terms of the hexagon: core, ports, and adapters. Clearly distinguish
measured evidence from assumptions, and revisit guidance as tools, regulations,
and organizational requirements change.
