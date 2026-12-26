# Books

A collection of books, built and published as one
[Zensical](https://zensical.org) site. Each book is a folder under `docs/`
and a top-level tab on the site.

| Book | Folder |
| --- | --- |
| AI-Ready Application Guide | [`docs/ai-ready-application-guide/`](docs/ai-ready-application-guide/) |
| Modern Business Applications in Java | [`docs/modern-business-applications-java/`](docs/modern-business-applications-java/) |
| Designing MCP Servers | [`docs/designing-mcp-servers/`](docs/designing-mcp-servers/) |
| Build More, Architect Dreams (the BMad Method) | [`docs/bmad-method/`](docs/bmad-method/) |
| Building Agents for GitHub Copilot | [`docs/copilot-agents/`](docs/copilot-agents/) |
| Extending LLMs with Custom Knowledge | [`docs/llm-custom-knowledge/`](docs/llm-custom-knowledge/) |
| Application Architectures Explained | [`docs/application-architectures/`](docs/application-architectures/) |

## Run locally

Requires Python 3.10 or later.

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
scripts/serve.sh
```

Open <http://localhost:8000/publications/> (the path follows `site_url` in
`zensical.toml`). `scripts/serve.sh` runs
`zensical serve` and restarts it when it crashes with
`RuntimeError: No such file or directory`, which happens when pages are
deleted, renamed, or reordered while it is running (a known issue in
Zensical 0.1.x). Arguments are passed through to `zensical serve`. Press
Ctrl+C to stop.

To build the static site with all books:

```bash
zensical build
```

The generated site is written to `site/`.

## Build a PDF

```bash
scripts/build-pdf.sh ai-ready-application-guide
```

The script reads the chapter order from the book's `nav` entry in
`zensical.toml`, converts MkDocs-specific Markdown (admonitions, mermaid
diagrams, links between pages), and runs pandoc with XeLaTeX. The PDF is
written into the book's folder as `docs/<book>/<book>.pdf`, so the site
publishes it and the "Download as PDF" button on the book's start page works.
The file is generated and ignored by git. The book name can be omitted while
the site contains only one book. Use `--output FILE` for another location,
`--keep-markdown` to keep the combined Markdown as `pdf/<book>.md`, and
`--strict` to fail when a diagram cannot be rendered.

Content that belongs only on the website, such as the download button, goes
in a `<div class="web-only" markdown>` block; the PDF build leaves it out.

The publishing workflow builds the PDF of every book before it builds the
site, so the published PDF always matches the published pages.

Requirements: pandoc, a TeX Live installation with XeLaTeX, KOMA-Script,
fvextra, and tcolorbox, and the Lato, DejaVu Sans, and DejaVu Sans Mono fonts.
Mermaid diagrams are rendered with [mermaid-cli](https://github.com/mermaid-js/mermaid-cli)
(`mmdc`) when it is installed; otherwise the PDF shows their source. Emoji
such as ✅ have no glyph in these fonts; `scripts/pdf/header.tex` maps each one
to a similar symbol from DejaVu Sans, or leaves it out. Add a mapping there
when a book uses a new emoji, or the PDF shows a blank in its place.

## Add a book

1. Create a folder under `docs/` with a short, lowercase, hyphenated name,
   for example `docs/my-new-book/`, containing an `index.md`.
2. In `zensical.toml`, add a top-level `nav` entry for the book. List its
   `index.md` first, so that it becomes the book's start page:

   ```toml
   { "My New Book" = [
     "my-new-book/index.md",
     { "Part I: Basics" = [
       { "01 Introduction" = "my-new-book/chapters/01-introduction.md" },
     ] },
   ] },
   ```
3. Add a card for the book to the grid in `docs/index.md`, and a row to the
   table in this README.
4. Optionally, add a download button to the book's `index.md`, as in the
   AI-Ready Application Guide. The PDF is built and published automatically.

Links inside a book should be relative, so the book can be moved or renamed
without breaking them.

## Abbreviations

`includes/abbreviations.md` lists abbreviations such as MCP or IdP with a
short explanation. The site appends it to every page, so readers see the
explanation when they hover over the abbreviation. Add new abbreviations
there. The file is shared by all books and is not part of the PDF.

## Publish with GitHub Pages

The workflow in `.github/workflows/pages.yml` builds the site and publishes it
when changes are pushed to `main`. In the repository settings, choose **Pages**
as the deployment source and select **GitHub Actions**. The first deployment
may take a few minutes to become available.

The site is published at <https://icebergsarecool.github.io/publications/>.
This address is set as `site_url` in `zensical.toml`; change it there if the
site moves.

## AI-Ready Application Guide

A practical guide to designing, building, evaluating, and operating
applications that use AI responsibly and reliably. Its thesis: **hexagonal
architecture (ports and adapters) is the best architecture for AI-ready
applications.** Models are adapters behind ports the application owns, and
every entry point — including a REST API and an MCP server for AI agents — is
a thin adapter over the same use cases.

The chapters are Markdown files under `docs/ai-ready-application-guide/chapters/`,
grouped into parts in the book's `nav` section in `zensical.toml`. Update the
`nav` when adding, removing, or reordering chapters. The glossary is
`docs/ai-ready-application-guide/glossary.md`.

When contributing, keep recommendations vendor-neutral where possible, and
frame architectural guidance in terms of the hexagon: core, ports, and
adapters. Clearly distinguish measured evidence from assumptions, and revisit
guidance as tools, regulations, and organizational requirements change.

To keep the book readable:

- Open every chapter with an `!!! abstract "In short"` box of three to five
  plain sentences.
- Start a chapter or section with the problem it solves, preferably in terms
  of the running ticket-triage example, before the details.
- Explain a term where it first appears, and add it to the glossary.
- Keep sentences short. When a sentence lists more than three or four items,
  or a paragraph runs through "first … second … third …", use a list or a
  table instead.
- Keep standard numbers (RFCs, OWASP IDs) out of the running text where you
  can; put them in a reference table or a note.
