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

Experienced teams often say that most of the work in a RAG system is in
this chapter, and most of the improvement too. It is easy to see why. A
better embedding model or a cleverer search moves the right chunk a few
places up the list. A badly converted PDF, a missing heading, or a stale
duplicate makes the right chunk unfindable, or makes the wrong one look
right. No later step can recover information that was lost here.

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

### Talk to the people who own the knowledge

An inventory is not only a technical exercise. For each source, find the
person or team who keeps it up to date, and ask them three things: which
documents are the real ones, which are out of date but still lying
around, and what questions people ask them most often. The first two
answers tell you what to index. The third gives you the start of a test
set (Chapter 10).

These conversations also uncover knowledge that is not written down
anywhere. If HR answers "can I take holiday during my notice period?" by
email ten times a month, and no policy covers it, the assistant cannot
answer it either. The best fix is a short new document, written by HR. An
assistant that makes such gaps visible is useful in its own right.

### Finding duplicates

Exact duplicates — the same file saved in two places — are easy to find:
compute a hash of each file's content, as Chapter 07 does, and keep one
per hash. Near-duplicates are harder: the policy as a PDF and as a wiki
page, or version 3 and version 4 with one paragraph changed. Two practical
ways to find them:

- Compare titles and dates. Documents with the same title and different
  versions are usually easy to spot in a list sorted by title.
- Compare embeddings. Embed the first page of every document and list the
  pairs with very high similarity. You will need embeddings anyway
  (Chapter 07), and this is a good first use for them.

Decide for each pair which one is authoritative, and leave the other out.
When two documents legitimately coexist — this year's policy and last
year's, needed for old expense claims — keep both, and make the difference
visible in their metadata.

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

### Web pages

A web page contains much more than its content: menus, sidebars, cookie
notices, footers, scripts. A library that extracts the main text saves you
from writing rules for every site. Trafilatura is one such library; it can
return the main content of a page as Markdown:

```python
# load_html.py
import sys

import trafilatura

html = open(sys.argv[1], encoding="utf-8").read()  # a saved web page
markdown = trafilatura.extract(html, output_format="markdown", include_tables=True)
print(markdown or "No main content found.")
```

Install it with `pip install trafilatura`, save a wiki page from your
browser, and compare the output with the page. Extraction libraries guess
which part of the page is content, and they guess well on articles and
wiki pages. They guess less well on pages that are mostly tables, forms,
or short snippets. If your wiki has an API or an export function that
returns the page content without the surrounding site, use that instead;
it is more reliable than any extraction.

### Word documents

Word documents store their structure explicitly: each paragraph has a
*style*, such as "Heading 1" or "List Bullet". That makes them easier to
convert than PDFs, as long as the authors used the styles rather than
bold, larger text. A short converter with `python-docx` turns headings and
list items into Markdown:

```python
# load_docx.py
import sys

from docx import Document


def docx_to_markdown(path: str) -> str:
    lines = []
    for paragraph in Document(path).paragraphs:
        text = paragraph.text.strip()
        if not text:
            continue
        style = paragraph.style.name if paragraph.style is not None else ""
        if style.startswith("Heading") and style.split()[-1].isdigit():
            lines.append("#" * int(style.split()[-1]) + " " + text)
        elif style.startswith("List"):
            lines.append("- " + text)
        else:
            lines.append(text)
        lines.append("")
    return "\n".join(lines)


if __name__ == "__main__":
    print(docx_to_markdown(sys.argv[1]))
```

Install it with `pip install python-docx`. This converter reads only the
paragraphs. Tables are stored separately (`Document(path).tables`), and
need their own conversion into Markdown tables or lists; headers,
footers, comments, and tracked changes are ignored. For documents that
rely on tables, or whose authors formatted headings by hand, a conversion
tool of the kind described under PDFs below gives better results.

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

!!! tip "Check whether a PDF has text at all"
    If `load_pdf.py` reports far fewer pages with text than the PDF has,
    or the text is empty, the PDF is probably scanned: every page is a
    picture. Such documents need OCR before anything else. Count them
    early, because OCR is slower and less accurate than reading text, and
    a collection with many scanned documents needs a different plan.

### Images, diagrams, and slides

Some knowledge is in pictures: an organisation chart, a process diagram,
a screenshot of a form, a slide with three bullet points and a chart.
Text extraction skips them, so the knowledge they hold is lost. Where it
matters, a model that can read images can describe each picture in text —
"An organisation chart: the Logistics team, led by Anna Berg, reports to
the Head of Operations" — and the description is indexed like any other
text, with the picture's location as metadata. Check a sample of the
descriptions: models are good at reading the text in images, and less
reliable at the relationships a diagram shows with lines and arrows.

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

Much of this can be done with a few lines of code. This function handles
the character-level problems that conversions commonly leave behind:

```python
# clean.py
import re
import unicodedata


def clean_text(text: str) -> str:
    text = unicodedata.normalize("NFKC", text)    # "ﬁ" -> "fi", odd spaces -> plain spaces
    text = re.sub(r"(\w)-\n(\w)", r"\1\2", text)  # join words hyphenated at line ends
    text = re.sub(r"[ \t]+", " ", text)           # runs of spaces and tabs
    text = re.sub(r" *\n *", "\n", text)          # spaces around line breaks
    text = re.sub(r"\n{3,}", "\n\n", text)        # runs of blank lines
    return text.strip()
```

The first line deserves an explanation. PDFs often contain *ligatures* —
single characters for letter pairs, such as "ﬁ" — and unusual space
characters. They look right on screen, but to a search they are different
characters, so "ﬁrst class" does not match "first class". Unicode
*normalization* replaces them with the ordinary characters. The second
line joins words that were split at the end of a line, with a cost: a
genuine hyphenated word broken at a line end, such as "follow-\nup", loses
its hyphen. For search, that is a small price.

### Repeated headers and footers

Lines that appear on almost every page — "Fernhill Ltd · Confidential",
"Travel policy v4" — are almost always headers or footers. Counting how
many pages each line appears on finds them without any rules written by
hand:

```python
# repeated_lines.py
from collections import Counter


def remove_repeated_lines(pages: list[str], share: float = 0.6) -> list[str]:
    """Remove lines that appear on at least `share` of all pages."""
    counts = Counter()
    for page in pages:
        counts.update({line.strip() for line in page.splitlines() if line.strip()})
    repeated = {line for line, n in counts.items() if n >= share * len(pages)}
    return [
        "\n".join(line for line in page.splitlines() if line.strip() not in repeated)
        for page in pages
    ]
```

Use it on the page texts from `load_pdf.py` before joining the pages. It
needs documents with at least a handful of pages to tell repetition from
chance. Page numbers such as "Page 3 of 40" are different on every page,
so this does not catch them; a regular expression such as
`^Page \d+ of \d+$` does.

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

### Choosing IDs

A good document ID is stable: the same document gets the same ID every
time you index it, even after its content changes. The ID from the source
system is ideal — the wiki's page ID, the document management system's
number. Failing that, a path or file name works, as long as files are not
renamed often. A random ID generated at indexing time is the worst choice,
because the next run cannot tell that "a5f…" and "c91…" are the same
document.

Chunk IDs then combine the document ID and the chunk's position:
`travel-policy#0`, `travel-policy#1`, and so on. Chapter 07 uses exactly
this scheme, together with a *hash* of each document's content — a short
fingerprint that changes whenever the content changes — to re-index only
the documents that really changed.

### Where metadata comes from

Some metadata is in the document itself: a title on the first line, a
"valid from" date in the introduction. Some comes from the source system:
the last edit date, the author, the permissions. And some you add by
rule: every file in the `policies` folder is of kind `policy`. Gather all
three at loading time, and put them in one place per chunk, as a
dictionary next to its text. When a field is missing for a document, say
so explicitly (`"valid_from": null`) rather than leaving it out; a filter
that silently skips documents without a date is a hard bug to find.

You can also ask a model to extract metadata that is only written in the
text — the validity date, the department responsible, the product a
manual is about. This works well for well-written documents, and should
be checked on a sample like any other automatic step.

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

The kind of question matters as much as the kind of document. Questions
that ask for one fact — "how many days?", "who approves?" — are answered
best by small, sharp chunks. Questions that ask for an explanation or a
procedure — "how do I submit an expense claim?" — need the whole
procedure, and suffer when it is spread over several chunks. If your users
ask both kinds, the "retrieve small, return large" technique later in this
chapter gives you some of both.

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

### Looking at the chunks you made

Chunking is easy to get subtly wrong, and the errors do not show up as
errors. A quick statistical look at all chunks finds most of them:

```python
# chunk_stats.py
import statistics
from pathlib import Path

from chunk_markdown import chunk_file

chunks = [c for path in sorted(Path("handbook").glob("*.md")) for c in chunk_file(path)]
sizes = [len(c["text"]) // 4 for c in chunks]  # rough tokens

print(f"{len(chunks)} chunks; tokens per chunk: min {min(sizes)}, "
      f"median {statistics.median(sizes):.0f}, max {max(sizes)}")

for chunk, size in zip(chunks, sizes):
    if size < 30:
        print(f"\nTINY ({size} tokens) in {chunk['source']}:\n{chunk['text']}")
    elif size > 800:
        print(f"\nHUGE ({size} tokens) in {chunk['source']}: {chunk['section']}")
```

Tiny chunks are often headings with no text below them, a lone line such
as "See also:", or leftovers of navigation; most should be merged with a
neighbour or removed. Huge chunks are often a single very long paragraph,
a table, or a conversion that lost all its paragraph breaks. Read a dozen
chunks at random as well. If you cannot tell from a chunk alone what it is
about, the search and the model cannot either.

### Different kinds of documents

Policies with headings are the friendly case. Other kinds of knowledge
need their own approach to chunking:

| Kind of document | A good unit for a chunk | Notes |
| --- | --- | --- |
| FAQ pages | One question with its answer | Embed the question and answer together; the question is often worded like a user's question, which helps the search |
| Support tickets, email threads | One resolved ticket or thread, summarised | Raw threads are full of greetings, quotes, and dead ends; a model-written summary of problem and solution is a better chunk |
| Meeting notes | One agenda item or decision | Add the date and meeting name to every chunk; decisions are only meaningful with their date |
| Transcripts of calls or videos | Fixed-size pieces with overlap, plus the speaker and time | There is no structure to follow; time stamps let users jump to the source |
| Spreadsheets and CSV files | One row, written as a sentence or as "column: value" lines | "Product: Heatwave 300 · Max. output: 12 kW · Warranty: 5 years" embeds far better than a row of bare numbers; for many rows, a tool with real queries is better (Chapter 11) |
| Source code | One function or class | Keep the file path and the function name as context; split by the language's structure, not by lines |
| Legal texts and contracts | One clause or article, with its number | Clause numbers are what people cite and ask about; keep them exactly |

The common thread: find the unit that a person would point to when
answering a question, and make that a chunk.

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

For the chunk "This also applies to managers", a model might write
something like: "From the Fernhill travel policy, valid from 1 January
2026, section on short-haul flights within Europe, which must be booked in
economy class." (This sentence is illustrative.) That sentence carries
exactly the words — travel, flights, Europe, economy — that a question
about managers' flights would contain, and that the bare chunk lacked.

**Retrieve small, return large.** Embed small, precise chunks for the
search, but put the larger section or page they came from into the prompt.
The search stays sharp, and the model gets enough context. This is
sometimes called *parent–child* or *small-to-big* retrieval. It needs the
section or page stored alongside each small chunk, or a link to it — one
more use for metadata.

A simple way to implement it with the chunker above: keep `split_sections`
as it is, store each whole section under an ID, and give every piece from
`split_long` the ID of its section as metadata. Search over the pieces;
then, for the best pieces, look up their sections and put those into the
prompt, leaving out duplicates when two pieces come from the same section.

### Semantic chunking

You may come across *semantic chunking*: methods that embed each sentence
and start a new chunk wherever the meaning changes sharply between one
sentence and the next. They promise chunks that follow the content even
when the document has no headings. In practice, results vary: for
well-structured documents, following the headings is simpler and usually
at least as good, and the extra embeddings make indexing slower. Try it
for long, unstructured texts, such as transcripts or reports without
headings, and compare it with fixed-size chunks using your test set.

## Tables deserve special care

Tables carry a large share of the hard facts in many collections: rates,
limits, deadlines, specifications. They are also where preparation most
often goes wrong, because a table's meaning lives in its structure. The
number "150" means nothing until you know that it is in the row "Munich"
and the column "Hotel per night (EUR)".

Consider a table of daily allowances in a travel policy:

```markdown
| City    | Hotel per night (EUR) | Meals per day (EUR) |
| ------- | --------------------- | ------------------- |
| Berlin  | 120                   | 26                  |
| Munich  | 150                   | 28                  |
| Vienna  | 140                   | 30                  |
```

As a Markdown table in one chunk, it works well: models read small tables
reliably, and the heading path ("Travel policy > Allowances") gives the
chunk its context. Three situations need more:

- **Large tables.** A table of 200 cities does not fit one chunk. Split it
  into groups of rows, and repeat the header row in every piece, so that
  each piece can still be read on its own.
- **Tables that lost their structure in conversion.** If a PDF table came
  out as "Berlin 120 26 Munich 150 28 Vienna 140 30", no model can be sure
  which number belongs where. Fix the conversion (see PDFs, above), or
  rebuild the table from the source.
- **Questions about single rows.** "What is the hotel limit in Munich?"
  matches a chunk with sixty cities only weakly, because most of the chunk
  is about other cities. Writing each row as its own short sentence —
  "Travel policy, allowances: in Munich, hotels are reimbursed up to 150
  euros per night, and meals up to 28 euros per day" — gives every row a
  sharp embedding and a clear match.

The third technique is especially useful when users ask about one row at a
time, which they usually do. It can be done with a few lines of code for
tables with a header row, or by a model for irregular tables. When a table
is really a database — thousands of products, prices that change weekly —
it is better served by a tool that queries it (Chapter 11) than by any
chunking.

## Documents in several languages

Many organisations keep documents in more than one language: the
headquarters policy in English, local versions in German and Polish, some
documents in only one of them. Three decisions follow.

**Which embedding model.** A multilingual model places a German question
close to the English passage that answers it, so one index can serve all
languages (Chapter 07). An English-only model cannot, and cross-language
questions fail silently.

**Which version counts.** If the German translation of a policy lags
behind the English original, the two disagree. Record each document's
language and, for translations, which original it belongs to and which
version it translates. Then you can prefer the original, or the user's
language when it is current, and say so in the answer.

**How to chunk and clean.** Rules for cleaning and stemming are
language-specific: joining hyphenated words works differently in German,
where long compound words are common, and keyword search needs a
language-aware analyser (Chapter 08). Record the language as metadata at
loading time, so that every later step can act on it.

## A checklist for document preparation

| Step | Check |
| --- | --- |
| Sources | Only authoritative, current documents; no duplicates; an owner for each source |
| Conversion | Spot-check the text of a sample of documents, especially PDFs; count scanned documents |
| Cleaning | No repeated headers, footers, navigation, or boilerplate; ligatures and hyphenation fixed |
| Metadata | Source, location, section, dates, access, and a stable document ID on every chunk |
| Chunking | Along the structure; heading path in every chunk; tables and lists kept whole |
| Size | A few hundred tokens to start; no tiny or huge outliers; tested against alternatives |
| Context | Document title or model-written context, where chunks lack it |
| Review | A dozen random chunks read by a person, who can tell what each one is about |

## Summary

- Answer quality starts with the collection: authoritative, current, and
  free of duplicates. Talk to the people who own each source.
- Convert every format to clean text, ideally Markdown. Check PDF
  extraction by eye; use a conversion tool for difficult documents, and
  describe important images in text.
- Clean at the character level (ligatures, hyphenation, spaces) and the
  page level (repeated headers and footers), without removing structure.
- Record metadata for every chunk while loading: source, section, dates,
  access, and a stable document ID taken from the source system.
- Split along the document's structure, and put the heading path in every
  chunk. Start with a few hundred tokens per chunk, check the sizes, and
  measure. Choose the unit a person would point to when answering.
- Add context that chunks lack: titles, model-written context sentences, or
  larger parent sections for the prompt.
