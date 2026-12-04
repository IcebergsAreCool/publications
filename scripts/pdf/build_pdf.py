"""Build a PDF of one book with pandoc.

The chapter order comes from the book's entry in the `nav` of mkdocs.yml.
MkDocs-specific Markdown is converted for pandoc first:

- admonitions (`!!! note "Title"`) become callout boxes,
- ```mermaid blocks are rendered with mermaid-cli (`mmdc`) when it is
  installed, and otherwise kept as source code with a short note,
- links between pages of the book become links inside the PDF,
- blocks marked `<div class="web-only" markdown>` (such as the download
  button on the book's start page) are left out.

By default the PDF is written into the book's folder, so that the site
publishes it next to the pages.

Usage: build_pdf.py [BOOK_FOLDER] [--output FILE] [--keep-markdown] [--strict]
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import os
import re
import shutil
import subprocess
import sys
import textwrap
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


# --------------------------------------------------------------------------
# mkdocs.yml


class _TolerantLoader(yaml.SafeLoader):
    """Safe loader that ignores tags such as !!python/name:..."""


_TolerantLoader.add_multi_constructor(
    "tag:yaml.org,2002:python/", lambda loader, suffix, node: None
)


def load_config() -> dict:
    with open(ROOT / "mkdocs.yml", encoding="utf-8") as f:
        return yaml.load(f, Loader=_TolerantLoader)


def flatten(nav) -> list[str]:
    """All page paths of a nav subtree, in order."""
    pages: list[str] = []
    for item in nav if isinstance(nav, list) else [nav]:
        if isinstance(item, str):
            pages.append(item)
        elif isinstance(item, dict):
            for value in item.values():
                pages.extend(flatten(value))
    return pages


def find_books(config: dict) -> dict[str, tuple[str, list[str]]]:
    """Map book folder -> (title, pages) for every top-level nav section
    whose pages all live in one folder under docs/."""
    books = {}
    for item in config.get("nav", []):
        if not isinstance(item, dict):
            continue
        for title, value in item.items():
            pages = flatten(value)
            folders = {p.split("/", 1)[0] for p in pages if "/" in p}
            if pages and len(folders) == 1 and all("/" in p for p in pages):
                books[folders.pop()] = (title, pages)
    return books


# --------------------------------------------------------------------------
# Markdown preprocessing

ADMONITION = re.compile(r'^(?P<indent>[ ]*)!!!\s+(?P<kind>[\w-]+)(?:\s+"(?P<title>[^"]*)")?\s*$')
FENCE = re.compile(r"^(?P<indent>[ ]*)(?P<fence>`{3,}|~{3,})\s*(?P<lang>[\w+-]*)")
MD_LINK = re.compile(r"\]\((?P<target>(?!https?:|mailto:|#)[^)\s]+?\.md)(?P<frag>#[^)\s]*)?\)")
FRONT_MATTER = re.compile(r"\A---\n.*?\n---\n", re.S)


def page_anchor(page: str) -> str:
    return "page-" + re.sub(r"[^a-z0-9]+", "-", page.lower().removesuffix(".md")).strip("-")


def convert_admonitions(text: str) -> str:
    lines = text.split("\n")
    out: list[str] = []
    i = 0
    while i < len(lines):
        m = ADMONITION.match(lines[i])
        if not m:
            out.append(lines[i])
            i += 1
            continue
        indent = m["indent"]
        body_indent = indent + "    "
        kind = m["kind"].lower()
        title = m["title"] if m["title"] is not None else kind.capitalize()
        i += 1
        body: list[str] = []
        while i < len(lines) and (lines[i].startswith(body_indent) or not lines[i].strip()):
            body.append(lines[i][len(body_indent):] if lines[i].strip() else "")
            i += 1
        while body and not body[-1]:
            body.pop()
        title_attr = title.replace('"', "'")
        out.append(f'{indent}::: {{.callout .{kind} title="{title_attr}"}}')
        out.extend(indent + line if line else "" for line in body)
        out.append(f"{indent}:::")
        out.append("")
    return "\n".join(out)


class Mermaid:
    def __init__(self, workdir: Path) -> None:
        self.workdir = workdir
        self.count = 0
        cmd = os.environ.get("MMDC") or shutil.which("mmdc")
        self.mmdc = cmd.split() if cmd else None
        self.config = os.environ.get("MMDC_PUPPETEER_CONFIG")
        self.failed = 0
        # mermaid-cli < 12 needs --pdfFit to crop the PDF to the diagram;
        # from version 12 on that is the default and the option is gone.
        self.fit = []
        if self.mmdc:
            help_text = subprocess.run([*self.mmdc, "--help"], capture_output=True,
                                       text=True).stdout
            if "--pdfFit" in help_text:
                self.fit = ["--pdfFit"]

    def render(self, source: str) -> str | None:
        """Return the path of a rendered PDF, or None."""
        if not self.mmdc:
            return None
        self.count += 1
        src = self.workdir / f"diagram-{self.count:02d}.mmd"
        dst = src.with_suffix(".pdf")
        src.write_text(source, encoding="utf-8")
        config = self.workdir / "mermaid-config.json"
        if not config.exists():
            # Use the book's text font; mermaid's default font is often not
            # installed, and the fallback renders with odd letter spacing.
            font = "Lato, DejaVu Sans, sans-serif"
            config.write_text(json.dumps({"fontFamily": font,
                                          "themeVariables": {"fontFamily": font}}))
        cmd = [*self.mmdc, "-i", str(src), "-o", str(dst), "--quiet",
               "-c", str(config), *self.fit]
        if self.config:
            cmd += ["-p", self.config]
        result = subprocess.run(cmd, capture_output=True, text=True)
        if result.returncode != 0 or not dst.exists():
            self.failed += 1
            print(f"warning: mermaid diagram {self.count} not rendered:\n"
                  f"{textwrap.indent(result.stderr.strip(), '  ')}", file=sys.stderr)
            return None
        return str(dst)


TEXT_WIDTH_PT = 595 - 2 * 68       # A4 with the 2.4 cm margins set below
MAX_HEIGHT = 0.45                  # share of the text height a diagram may use
TEXT_HEIGHT_PT = 842 - 2 * 68


def diagram_size(pdf: str) -> str:
    """Full text width, unless that would make the diagram taller than
    MAX_HEIGHT of the page; then cap the height instead. Setting only one
    dimension keeps the aspect ratio."""
    m = re.search(rb"/MediaBox\s*\[\s*([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)",
                  Path(pdf).read_bytes())
    if m:
        width = float(m[3]) - float(m[1])
        height = float(m[4]) - float(m[2])
        if width > 0 and height * TEXT_WIDTH_PT / width > MAX_HEIGHT * TEXT_HEIGHT_PT:
            return f"height={MAX_HEIGHT:.0%}"
    return "width=100%"


def convert_mermaid(text: str, mermaid: Mermaid) -> str:
    lines = text.split("\n")
    out: list[str] = []
    i = 0
    while i < len(lines):
        m = FENCE.match(lines[i])
        if not m or m["lang"] != "mermaid":
            out.append(lines[i])
            i += 1
            continue
        indent, fence = m["indent"], m["fence"]
        i += 1
        body: list[str] = []
        while i < len(lines) and not lines[i].strip().startswith(fence):
            body.append(lines[i][len(indent):])
            i += 1
        i += 1  # closing fence
        pdf = mermaid.render("\n".join(body) + "\n")
        if pdf:
            out.append(f"{indent}![]({pdf}){{{diagram_size(pdf)}}}")
        else:
            out.append(f"{indent}{fence}text")
            out.extend(indent + line for line in body)
            out.append(f"{indent}{fence}")
            out.append("")
            out.append(f"{indent}*Diagram source. Install mermaid-cli (`mmdc`) to render it.*")
    return "\n".join(out)


def convert_links(text: str, page: str, pages: set[str]) -> str:
    page_dir = Path(page).parent

    def replace(m: re.Match) -> str:
        target = os.path.normpath(page_dir / m["target"]).replace(os.sep, "/")
        if target not in pages:
            return m.group(0)
        return f"]({m['frag'] or '#' + page_anchor(target)})"

    return MD_LINK.sub(replace, text)


def outside_code(text: str, convert) -> str:
    """Apply convert() to the parts of text that are not fenced code."""
    parts, buf, in_code, fence = [], [], False, ""
    for line in text.split("\n"):
        m = FENCE.match(line)
        if not in_code and m and m["lang"] != "mermaid":
            parts.append((False, buf)); buf = [line]; in_code, fence = True, m["fence"]
        elif in_code and line.strip().startswith(fence) and not line.strip()[len(fence):].strip():
            buf.append(line); parts.append((True, buf)); buf = []; in_code = False
        else:
            buf.append(line)
    parts.append((in_code, buf))
    return "\n".join("\n".join(b) if code else convert("\n".join(b)) for code, b in parts if b)


def preprocess(page: str, pages: set[str], mermaid: Mermaid) -> str:
    text = (ROOT / "docs" / page).read_text(encoding="utf-8")
    text = FRONT_MATTER.sub("", text)
    text = convert_mermaid(text, mermaid)
    text = outside_code(text, convert_admonitions)
    text = outside_code(text, lambda t: convert_links(t, page, pages))
    # Give the page's first heading an anchor that links can point to.
    text = re.sub(r"^# (.+)$", lambda m: f"# {m[1]} {{#{page_anchor(page)}}}",
                  text, count=1, flags=re.M)
    return text.strip() + "\n"


# --------------------------------------------------------------------------


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("book", nargs="?", help="book folder under docs/")
    parser.add_argument("-o", "--output",
                        help="PDF file (default: docs/BOOK/BOOK.pdf, published with the site)")
    parser.add_argument("--keep-markdown", action="store_true",
                        help="also keep the combined Markdown as pdf/BOOK.md")
    parser.add_argument("--strict", action="store_true",
                        help="fail if a mermaid diagram cannot be rendered (for CI)")
    args = parser.parse_args()

    if not shutil.which("pandoc"):
        print("error: pandoc is not installed", file=sys.stderr)
        return 1

    config = load_config()
    books = find_books(config)
    if args.book:
        book = args.book.strip("/").removeprefix("docs/")
        if book not in books:
            print(f"error: no book '{book}' in mkdocs.yml nav. Books: {', '.join(books)}",
                  file=sys.stderr)
            return 2
    elif len(books) == 1:
        book = next(iter(books))
    else:
        print(f"error: name a book. Books: {', '.join(books)}", file=sys.stderr)
        return 2

    title, pages = books[book]
    output = Path(args.output) if args.output else ROOT / "docs" / book / f"{book}.pdf"
    output = output.resolve()
    workdir = ROOT / "pdf" / ".build" / book
    shutil.rmtree(workdir, ignore_errors=True)
    workdir.mkdir(parents=True)
    output.parent.mkdir(parents=True, exist_ok=True)

    mermaid = Mermaid(workdir)
    if not mermaid.mmdc:
        if args.strict:
            print("error: mermaid-cli (mmdc) not found", file=sys.stderr)
            return 1
        print("note: mermaid-cli (mmdc) not found; diagrams are included as source",
              file=sys.stderr)

    page_set = set(pages)
    combined = "\n\n".join(preprocess(p, page_set, mermaid) for p in pages)
    if args.strict and mermaid.failed:
        print(f"error: {mermaid.failed} mermaid diagram(s) failed to render",
              file=sys.stderr)
        return 1
    source = workdir / f"{book}.md"
    source.write_text(combined, encoding="utf-8")

    resource_dirs = sorted({str((ROOT / "docs" / p).parent) for p in pages})
    cmd = [
        "pandoc", str(source),
        "--from", "markdown+lists_without_preceding_blankline-tex_math_dollars-raw_tex",
        "--to", "pdf",
        "--pdf-engine", "xelatex",
        "--output", str(output),
        "--top-level-division", "chapter",
        "--toc", "--toc-depth", "2",
        "--lua-filter", str(HERE / "filters.lua"),
        "--include-in-header", str(HERE / "header.tex"),
        "--resource-path", os.pathsep.join([str(workdir), *resource_dirs]),
        "--metadata", f"title={title}",
        "--metadata", f"date={dt.date.today():%B %Y}",
        "--variable", "documentclass=scrbook",
        "--variable", "classoption=oneside",
        "--variable", "papersize=a4",
        "--variable", "geometry=margin=2.4cm",
        "--variable", "mainfont=Lato",
        "--variable", "sansfont=Lato",
        "--variable", "monofont=DejaVu Sans Mono",
        "--variable", "monofontoptions=Scale=0.85",
        "--variable", "fontsize=11pt",
        "--variable", "colorlinks=true",
    ]
    print(f"Building {output.relative_to(ROOT) if output.is_relative_to(ROOT) else output} "
          f"from {len(pages)} pages…")
    result = subprocess.run(cmd, cwd=workdir)
    if result.returncode != 0:
        print(f"error: pandoc failed; combined Markdown is in {source}", file=sys.stderr)
        return result.returncode
    if args.keep_markdown:
        # Not next to the PDF: in docs/ it would become a page of the site.
        kept = ROOT / "pdf" / f"{book}.md"
        shutil.copy(source, kept)
        print(f"Combined Markdown: {kept}")
    if mermaid.failed:
        print(f"warning: {mermaid.failed} diagram(s) included as source", file=sys.stderr)
    print(f"Done: {output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
