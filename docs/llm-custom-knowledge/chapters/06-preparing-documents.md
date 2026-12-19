# 06 — Preparing documents

!!! abstract "In short"
    - A RAG system can only be as good as its documents. Decide which
      sources are authoritative, remove outdated and duplicate documents,
      and keep only the current version of each.
    - Turn every format into clean text, preferably Markdown, so that the
      structure — headings, lists, tables — survives. PDFs need the most
      care.
    - Store *metadata* with every chunk: where it came from, its section,
      its date, and who may see it. You need it for citations, filters, and
      updates.
    - Split documents along their structure, and give every chunk the
      headings above it, so it makes sense on its own. Chunks of a few
      hundred tokens are a good starting point.

The minimal RAG system in Chapter 05 split documents at blank lines. Run it
on a real policy, and its weaknesses show at once. A heading becomes a chunk
of its own. A paragraph that says "This also applies to managers" loses the
heading above it, so nobody — neither the search nor the model — can tell
what "this" is. And if last year's policy is still in the folder, the
system finds both versions and the model has to guess which one counts.

None of this is the model's fault, or the search's. It happens before
either sees anything: in the documents themselves, and in how they are cut
up. This chapter covers that preparation, in the order it happens.

```mermaid
flowchart LR
    S[Choose sources] --> L[Load and convert]
    L --> C[Clean]
    C --> M[Add metadata]
    M --> K[Chunk]
    K --> I[(Embed and index:<br/>Chapter 07)]
```

## Choose the sources

Start with an inventory. List every place your knowledge lives — the wiki,
a shared drive, a ticket system, PDFs on a website — and decide for each:

| Question | Why it matters |
| --- | --- |
| Is it authoritative? | A wiki page that summarises the travel policy, written by someone in 2021, competes with the real policy. Index the original, not copies and summaries. |
| Is it current? | Outdated documents produce outdated answers that look correct. Leave them out, or mark them clearly (see metadata, below). |
| Are there duplicates? | Five copies of one document fill the top five search results with the same text, and push everything else out. |
| Who may see it? | If some documents are restricted, you must record that now, for every chunk (Chapter 14). |
| How does it change? | You will have to re-index changed documents. Know whether you can detect changes: dates, version numbers, an API that lists edits. |

This step is unglamorous, and it is the one with the greatest effect on
answer quality. A small, clean, current collection beats a large, messy one.

## Load and convert to text

Embedding models and chat models read text. Every document must first
become text, and the quality of that text varies a lot by format:

| Format | Difficulty | Notes |
| --- | --- | --- |
| Markdown, plain text | Easy | Read the file. Markdown keeps headings and lists, which helps chunking. |
| HTML (web pages, wikis) | Moderate | Remove navigation, menus, footers, and cookie banners; keep headings, lists, and tables. Libraries such as Trafilatura or Beautiful Soup help. |
| Word documents | Moderate | Libraries such as `python-docx` read paragraphs and headings; tables need extra care. |
| PDF with text | Hard | Text comes out in the right characters, but often in the wrong order, with lost spaces, broken lines, and headers and footers mixed in. |
| Scanned PDF, images | Hardest | There is no text, only pictures of text. It needs *optical character recognition* (OCR), or a model that can read images. |

A good habit is to convert everything to Markdown first, then treat all
documents the same way from there on. Markdown is plain text, so you can
read and check it, and its headings and lists preserve the structure that
chunking needs.

### PDFs

PDF is a format for printing, not for reading text back out. It stores
characters at positions on a page, with no notion of paragraphs, columns,
or reading order. Here is the simplest way to get text from a PDF, with the
`pypdf` package:

```python
# load_pdf.py
import sys

from pypdf import PdfReader


def load_pdf(path: str) -> list[dict]:
    """Return the text of each page, with its page number."""
    reader = PdfReader(path)
    pages = []
    for number, page in enumerate(reader.pages, start=1):
        text = page.extract_text() or ""
        if text.strip():
            pages.append({"source": path, "page": number, "text": text})
    return pages


if __name__ == "__main__":
    pages = load_pdf(sys.argv[1])
    print(f"{len(pages)} pages with text")
    print(pages[0]["text"][:500])
```

Keeping the page number with the text lets answers cite "page 12", which
readers of a PDF can check. But look at what comes out. Run on the PDF of
another book on this site, the first page's title, "Designing MCP Servers",
came out as `DesigningMCPServers` — the spaces were lost, because the PDF
positions words next to each other rather than storing space characters.
An embedding model will not recognise that as the words it is made of.
Other common problems are text from two columns interleaved line by line,
tables flattened into a stream of numbers, and the same header and footer
on every page.

For anything beyond simple PDFs, use a tool built for converting documents
to Markdown. Several open-source ones exist, such as Docling, Marker, and
Unstructured; they detect headings, tables, and reading order, and some can
run OCR on scanned pages. Some teams send page images to a model that can
read images and ask it for Markdown. Whatever you choose, **look at the
output** for a sample of your documents. Problems that are obvious to a
human reader are invisible in a search result score.

## Clean

After conversion, remove what does not belong to the content:

- Headers, footers, and page numbers repeated on every page.
- Navigation, menus, "related articles", and cookie notices from web pages.
- Words split by a hyphen at the end of a line ("reim-\nbursement").
- Long runs of blank lines and spaces.
- Boilerplate that appears in every document, such as a legal disclaimer.
  Repeated in every chunk, it makes all chunks look alike to the search.

Do not over-clean. Headings, list markers, and table structure carry
meaning, and so do dates and version numbers. Keep them.

## Metadata: what you know about each chunk

*Metadata* is data about the text, stored alongside it: not what a chunk
says, but where it came from and what it is. Record it while you still know
it, at loading time. You will need it later, for four purposes:

| Metadata | Example | Used for |
| --- | --- | --- |
| Source and location | `travel-policy.pdf`, page 3; or a URL | Citations the user can check (Chapter 09) |
| Title and section | "Travel policy > Air travel" | Chunk context; citations |
| Dates and version | Valid from 2026-01-01; last edited 2026-03-14 | Preferring current documents; filtering out old ones; re-indexing changes |
| Kind of document | `policy`, `faq`, `meeting-notes` | Filtering ("only official policies") |
| Language | `de`, `en` | Filtering; choosing a prompt language |
| Access | Group `hr-staff`; or the source system's permission list | Showing each user only what they may see (Chapter 14) |
| Identity | A stable ID for the document, and for each chunk | Replacing and deleting a document's chunks when it changes |

A stable document ID deserves special mention. When a document changes,
you need to find and replace all of its chunks. That is easy if each chunk
carries the ID of its document, and nearly impossible if it does not.

## Chunking

Embedding a whole document as one vector rarely works. An embedding is a
single point that summarises the meaning of the text it was given. For a
paragraph, that point is sharp. For a 30-page policy, it blurs into
"something about travel and expenses", and a question about taxi receipts
matches it only weakly. Whole documents are also too large to put several
into the prompt. So documents are split into *chunks*, and each chunk gets
its own embedding.

### How large?

| Chunk size | Advantages | Disadvantages |
| --- | --- | --- |
| Small (a sentence or two, under 100 tokens) | Precise embeddings; exact matches | Lose context ("this applies to managers"); many chunks needed to answer anything |
| Medium (a paragraph to a section, 200–500 tokens) | A good balance; usually a complete thought | — |
| Large (a page or more, 1,000+ tokens) | Plenty of context for the model | Blurred embeddings; fewer chunks fit in the prompt; more irrelevant text |

A few hundred tokens is a good starting point. Then measure (Chapter 10):
the right size depends on your documents and questions, and testing two or
three sizes is cheap. The embedding model also sets a hard limit: each has a
maximum input length, and longer text is cut off or rejected.

### Fixed-size chunks

The simplest method cuts the text every *n* characters, regardless of
content. To avoid cutting a sentence in half at every boundary without a
trace, each chunk repeats the end of the one before. This repetition is
called *overlap*:

```python
# fixed_size.py
def fixed_size_chunks(text: str, size: int = 1000, overlap: int = 200) -> list[str]:
    """Cut text into pieces of `size` characters; each piece repeats the
    last `overlap` characters of the piece before it."""
    chunks, start = [], 0
    while True:
        chunks.append(text[start : start + size])
        if start + size >= len(text):
            return chunks
        start += size - overlap
```

For a text of 2,500 characters, this gives three chunks of 1,000, 1,000, and
900 characters. It works on any text, and is a fair choice for unstructured
text such as transcripts. But it cuts through headings, lists, and tables
without noticing them. Most libraries offer a smarter variant that prefers
to cut at paragraph breaks, then line breaks, then sentence ends, and only
cuts mid-sentence when it must. Libraries call this *recursive* splitting.

### Chunks that follow the structure

Most knowledge has structure: chapters, sections, headings. Authors use it
to keep things that belong together in one place. Splitting along that
structure keeps a section's content together, and lets every chunk carry
the headings above it as context.

Here is a chunker for Markdown that does both. It splits at headings,
remembers the path of headings above each section, splits sections that are
too long at paragraph breaks, and puts the heading path at the top of each
chunk:

```python
# chunk_markdown.py
import re
from pathlib import Path

MAX_CHARS = 1500  # about 375 tokens


def split_sections(markdown: str) -> list[tuple[list[str], str]]:
    """Split Markdown at headings. Return (heading path, text) per section."""
    sections, path, lines = [], [], []

    def flush():
        text = "\n".join(lines).strip()
        if text:
            sections.append((list(path), text))
        lines.clear()

    for line in markdown.splitlines():
        heading = re.match(r"^(#{1,6})\s+(.*)", line)
        if heading:
            flush()
            level = len(heading.group(1))
            path[:] = path[: level - 1] + [heading.group(2).strip()]
        else:
            lines.append(line)
    flush()
    return sections


def split_long(text: str, max_chars: int = MAX_CHARS) -> list[str]:
    """Split a long section at paragraph boundaries into pieces of max_chars."""
    pieces, current = [], ""
    for paragraph in text.split("\n\n"):
        if current and len(current) + len(paragraph) > max_chars:
            pieces.append(current.strip())
            current = ""
        current += paragraph + "\n\n"
    if current.strip():
        pieces.append(current.strip())
    return pieces


def chunk_file(path: Path) -> list[dict]:
    chunks = []
    for headings, text in split_sections(path.read_text(encoding="utf-8")):
        for piece in split_long(text):
            chunks.append({
                "source": path.name,
                "section": " > ".join(headings),
                # what gets embedded: the heading path, then the text
                "text": " > ".join(headings) + "\n\n" + piece,
            })
    return chunks


if __name__ == "__main__":
    for chunk in chunk_file(Path("travel_policy.md")):
        print(chunk["text"])
        print("-" * 40)
```

Given this policy:

```markdown
# Travel policy

Valid from 1 January 2026. Replaces the policy of 2023.

## Train travel

Train travel is reimbursed in second class.

First class is reimbursed for journeys of more than four hours, and for
employees with a medical certificate.

## Air travel

Flights need approval from your manager before booking.

### Short-haul flights

Within Europe, book economy class. This also applies to managers.

### Long-haul flights

For flights of more than eight hours, premium economy may be booked.

## Taxis

Taxi costs are reimbursed only with a receipt.
```

it produces these chunks:

```text
Travel policy

Valid from 1 January 2026. Replaces the policy of 2023.
----------------------------------------
Travel policy > Train travel

Train travel is reimbursed in second class.

First class is reimbursed for journeys of more than four hours, and for
employees with a medical certificate.
----------------------------------------
Travel policy > Air travel

Flights need approval from your manager before booking.
----------------------------------------
Travel policy > Air travel > Short-haul flights

Within Europe, book economy class. This also applies to managers.
----------------------------------------
Travel policy > Air travel > Long-haul flights

For flights of more than eight hours, premium economy may be booked.
----------------------------------------
Travel policy > Taxis

Taxi costs are reimbursed only with a receipt.
----------------------------------------
```

Compare the chunk about managers with what the blank-line splitter of
Chapter 05 produced. "This also applies to managers" now comes with "Travel
policy > Air travel > Short-haul flights", so both the embedding and the
model know it is about economy-class flights within Europe. The headings
became part of each chunk instead of chunks of their own.

The chunker is deliberately short, and has limits you would fix for real
use: a `#` at the start of a line inside a code block is mistaken for a
heading, and a single paragraph longer than `MAX_CHARS` stays in one piece.
Libraries for RAG include Markdown and HTML splitters that handle such
cases.

!!! tip "Keep tables, lists, and code whole"
    A table cut in half loses its column headings in the second half, and a
    numbered procedure cut after step 3 loses steps 4 to 7. Treat each as
    one unit when you can, even if the chunk becomes larger than usual. For
    very large tables, repeat the header row in every piece.

## Giving chunks their context

Heading paths help, but a chunk can still depend on things far away in its
document: which company, which year, which product. Several techniques add
that context, in increasing order of effort.

**Add the document title and other metadata to the embedded text.** For
example, prefix every chunk with "Fernhill travel policy, valid from
2026-01-01". Some embedding models have a field for this; `embeddinggemma`
accepts the title in its document prefix (Chapter 05).

**Let a model write the context.** For each chunk, give a model the whole
document and the chunk, and ask it for a sentence or two that situates the
chunk in the document. Put that sentence in front of the chunk before
embedding and indexing it. Anthropic published this technique in 2024 as
*contextual retrieval*; in its own tests, it reduced failed retrievals by
about a third, and by about half when combined with keyword search
(Chapter 08). Independent tests have found smaller gains for some
collections, so measure it on yours.

```python
# contextualize.py
from llm import client, CHAT_MODEL

PROMPT = """\
<document>
{document}
</document>

Here is a chunk from the document above:
<chunk>
{chunk}
</chunk>

Write one or two sentences that situate this chunk within the document,
to improve search retrieval of the chunk. Answer only with those sentences."""


def contextualize(document: str, chunk: str) -> str:
    response = client.chat.completions.create(
        model=CHAT_MODEL,
        temperature=0,
        messages=[{"role": "user",
                   "content": PROMPT.format(document=document, chunk=chunk)}],
    )
    context = response.choices[0].message.content.strip()
    return f"{context}\n\n{chunk}"  # embed and index this instead of the bare chunk
```

This costs one model call per chunk at indexing time, each with the whole
document in the prompt. Prompt caching (Chapter 04) makes this much
cheaper, because the document — the beginning of every prompt — is the same
for all chunks of one document. A small local model is usually good enough
for the job.

**Retrieve small, return large.** Embed small, precise chunks for the
search, but put the larger section or page they came from into the prompt.
The search stays sharp, and the model gets enough context. This is
sometimes called *parent–child* or *small-to-big* retrieval. It needs the
section or page stored alongside each small chunk, or a link to it — one
more use for metadata.

## A checklist for document preparation

| Step | Check |
| --- | --- |
| Sources | Only authoritative, current documents; no duplicates |
| Conversion | Spot-check the text of a sample of documents, especially PDFs |
| Cleaning | No repeated headers, footers, navigation, or boilerplate |
| Metadata | Source, location, section, dates, access, and a stable document ID on every chunk |
| Chunking | Along the structure; heading path in every chunk; tables and lists kept whole |
| Size | A few hundred tokens to start; tested against alternatives |
| Context | Document title or model-written context, where chunks lack it |

## Summary

- Answer quality starts with the collection: authoritative, current, and
  free of duplicates.
- Convert every format to clean text, ideally Markdown. Check PDF
  extraction by eye; use a conversion tool for difficult documents.
- Record metadata for every chunk while loading: source, section, dates,
  access, and a stable document ID.
- Split along the document's structure, and put the heading path in every
  chunk. Start with a few hundred tokens per chunk and measure.
- Add context that chunks lack: titles, model-written context sentences, or
  larger parent sections for the prompt.
