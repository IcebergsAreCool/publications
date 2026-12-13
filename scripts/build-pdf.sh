#!/usr/bin/env bash
# Build a PDF version of a book with pandoc and XeLaTeX.
#
# Usage: scripts/build-pdf.sh [BOOK_FOLDER] [--output FILE] [--keep-markdown]
#   BOOK_FOLDER is the folder under docs/, e.g. ai-ready-application-guide.
#   It may be omitted while the site contains only one book.
#   The PDF is written to docs/BOOK_FOLDER/BOOK_FOLDER.pdf unless --output is
#   given, so the site publishes it and the book's start page can link to it.
#
# Requires pandoc, XeLaTeX (TeX Live with KOMA-Script, fvextra, tcolorbox),
# and the Lato, DejaVu Sans, and DejaVu Sans Mono fonts. Mermaid diagrams are rendered when
# mermaid-cli (`mmdc`) is installed; otherwise their source is included.
# Set MMDC to a custom command (e.g. "npx -y @mermaid-js/mermaid-cli") and
# MMDC_PUPPETEER_CONFIG to a puppeteer config file if needed.

set -euo pipefail
cd "$(dirname "$0")/.."

if [ -x .venv/bin/python ]; then
  python=.venv/bin/python
else
  python=python3
fi

exec "$python" scripts/pdf/build_pdf.py "$@"
