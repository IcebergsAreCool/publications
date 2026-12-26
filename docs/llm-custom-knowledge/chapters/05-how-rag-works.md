# 05 — How RAG works

!!! abstract "In short"
    - Retrieval-augmented generation (RAG) searches your documents for each
      question and gives the model only the passages it found.
    - It has two phases. *Indexing*, done ahead of time, splits documents
      into chunks and stores them in a searchable form. *Querying*, done
      for each question, retrieves the best chunks and asks the model to
      answer from them.
    - Most RAG systems search by meaning, using *embeddings*: lists of
      numbers that place texts with similar meaning close together.
    - A complete, working RAG system fits in about fifty lines of Python.
      Making it good — finding the right passages reliably — is what the
      rest of Part III is about.

Fernhill's handbook was small enough to send whole (Chapter 04). The
company wiki is not: 40,000 pages, written by hundreds of people over ten
years. No context window holds it, and even if one did, sending it with
every question would be slow and expensive, and the model would overlook
most of it.

But no single question needs the whole wiki. "Can I travel first class?"
needs the two paragraphs of the travel policy that talk about train
classes. If a program could find those two paragraphs, the model could
answer from them as easily as from the small handbook.

That program is a search engine, and the combination of search and model
is called retrieval-augmented generation. This chapter explains how it
works, introduces embeddings, and builds a complete RAG system you can run.

## An open-book exam

A useful way to think about RAG is an open-book exam. A student who must
answer from memory can only use what they learned, and may confidently
misremember. A student allowed to bring the textbook can look up each
answer — if they can find the right page quickly. Their grade depends on
two skills: finding the page, and reading it correctly.

RAG turns a model's closed-book exam into an open-book one. The search
finds the pages; the model reads them and writes the answer. Chapter 04
already showed that models read well. What RAG adds is the finding, and
finding turns out to be the harder of the two skills. That is why most of
this part of the book is about search, and only one chapter (Chapter 09)
is about the answer.

The name comes from a research paper published in 2020, which combined a
search component with a language model and called the result
*retrieval-augmented generation*. The idea has since become the most
common way to connect language models to an organisation's documents, and
the name has stuck, even though today's systems look quite different from
the original.

## The two phases

A RAG system does its work in two phases, at different times:

```mermaid
flowchart LR
    subgraph IDX["Indexing: ahead of time"]
        direction LR
        D[Documents] --> L[Load and clean] --> C[Split into chunks] --> E1[Embed] --> S[(Index)]
    end
    subgraph QRY["Querying: for each question"]
        direction LR
        Q[Question] --> E2[Embed] --> R[Retrieve<br/>closest chunks]
        R --> P[Build prompt] --> M[Model] --> A[Answer]
    end
    S --> R
```

**Indexing** prepares the documents for searching. It loads them, cleans
them up, splits them into small pieces called *chunks* (usually a paragraph
to a page each), computes an embedding for each chunk, and stores chunks
and embeddings in an *index*. It runs once at the start, and again whenever
documents change.

**Querying** happens for every question. It computes the question's
embedding, finds the chunks whose embeddings are closest to it, puts those
chunks into the prompt, and asks the model to answer from them.

The model only appears at the very end. Everything before it is search,
and that is where most of the quality of a RAG system is decided.

The split into two phases matters for practical reasons too. Indexing is
slow — embedding 40,000 pages can take hours on a laptop — but it happens
rarely, and nobody is waiting for it. Querying must be fast, because a
person is waiting, and it only embeds one short question. Good RAG systems
do as much work as possible at indexing time, so that querying has little
left to do.

| | Indexing | Querying |
| --- | --- | --- |
| When it runs | Once, then whenever documents change | For every question |
| What it processes | Every chunk of every document | One question, plus the few chunks found |
| How long it may take | Minutes to hours | Ideally a second or two |
| Who waits for it | Nobody, usually | The user |
| Where mistakes show up | In every later answer, until the index is rebuilt | In one answer |

## Embeddings: meaning as numbers

To search a wiki for "Can I travel first class?", you could look for
chunks that contain the words "travel" and "first class". That is *keyword
search*, and it works well when the question uses the same words as the
document. It fails when it does not: an employee asks about "time off", and
the policy talks about "holiday" and "annual leave".

*Semantic search* — search by meaning — handles this, using embeddings.

An *embedding* is a list of numbers that represents the meaning of a text.
An *embedding model* computes it: you give it a sentence, a paragraph, or a
page, and it returns a list of a few hundred to a few thousand numbers,
always the same length for a given model. Such a list of numbers is called
a *vector*, and its length is the vector's *dimension*.

```text
"Full-time employees receive 28 days of paid holiday per year."
   → [0.047, 0.017, 0.078, 0.041, -0.075, 0.001, …]   (384 numbers)
```

The individual numbers mean nothing on their own. What matters is how
vectors relate to each other. The embedding model was trained so that texts
with similar meanings get similar vectors, and unrelated texts get
different ones. Think of each vector as a point in a space with hundreds of
dimensions, where texts about the same topic lie close together — the
holiday policy near questions about time off, far from the canteen's
opening hours.

```mermaid
---
config:
  themeVariables:
    quadrant1Fill: "rgba(92, 107, 192, 0.30)"
    quadrant2Fill: "rgba(92, 107, 192, 0.20)"
    quadrant3Fill: "rgba(92, 107, 192, 0.06)"
    quadrant4Fill: "rgba(92, 107, 192, 0.13)"
    quadrantPointFill: "#7986cb"
    quadrantInternalBorderStrokeFill: "rgba(121, 134, 203, 0.6)"
    quadrantExternalBorderStrokeFill: "rgba(121, 134, 203, 0.8)"
---
quadrantChart
    title Texts as points (two of many dimensions)
    x-axis Dimension 1
    y-axis Dimension 2
    "How much time off do I get?": [0.22, 0.80]
    "28 days of paid holiday": [0.28, 0.72]
    "Annual leave carry-over": [0.18, 0.66]
    "Train travel: second class": [0.75, 0.30]
    "Taxi needs a receipt": [0.82, 0.22]
    "Canteen opens at 11:30": [0.60, 0.88]
```

The picture is a simplification: real embeddings have hundreds of
dimensions, and no axis has a simple meaning. But the idea holds: closeness
means similarity.

### How an embedding model learns

An embedding model is a language model of a different shape. Instead of
continuing text, it reads a text and produces one vector for it. It is
trained on huge numbers of pairs of texts that belong together — a
question and its answer, a title and its article, a search query and the
page people clicked — and on texts that do not belong together. Training
pulls the vectors of each matching pair closer and pushes non-matching
ones apart. After enough pairs, texts that are *used* similarly end up
close together, even when they share no words: "time off" lands near
"annual leave" because both appear in similar questions and answers.

This also explains the blind spots you will meet below. The model learned
what kinds of text belong together, not the exact facts inside them. Two
holiday rules with different numbers belong together very well — they are
about the same thing — even though one of them answers the question and
the other does not.

### Measuring closeness

The usual measure of closeness between two embeddings is *cosine
similarity*. It looks at the angle between the two vectors and ignores
their length. The result is a number up to 1: close to 1 for very similar
texts, around 0 for unrelated ones.

Here are real cosine similarities between four sentences, computed with a
small, widely used embedding model (`all-MiniLM-L6-v2`; other models give
different numbers, but a similar order):

| | Q: holiday days? | Policy: 28 days | Train travel | Canteen |
| --- | --- | --- | --- | --- |
| "How many days of holiday do I get?" | 1.00 | **0.72** | 0.11 | 0.09 |
| "Full-time employees receive 28 days of paid holiday per year." | 0.72 | 1.00 | 0.18 | 0.11 |
| "Train travel is reimbursed in second class." | 0.11 | 0.18 | 1.00 | 0.15 |
| "The canteen opens at 11:30." | 0.09 | 0.11 | 0.15 | 1.00 |

The question and the policy that answers it score 0.72; everything else
scores below 0.2. Search by meaning, then, means: compute the question's
embedding, compute its cosine similarity to every chunk, and take the
chunks with the highest scores.

If all vectors are first scaled to length 1 (*normalized*), cosine
similarity is simply the sum of the products of their numbers, the *dot
product*. That is one line of NumPy, and it is what the code below does.

!!! info "Scores are for ranking, not for judging"
    A score of 0.72 does not mean "72 % relevant". Each embedding model
    has its own range: with one model, a good match scores 0.8 and an
    unrelated text 0.3; with another, a good match scores 0.5 and an
    unrelated one 0.1. Compare scores with each other, for the same
    question and the same model. Be careful with a fixed threshold such as
    "ignore everything below 0.5": it will behave differently for every
    model, and often for every kind of question.

### Trying it yourself

The quickest way to get a feeling for embeddings is to compute a few. This
script embeds one question and a handful of sentences with the book's
embedding model, and lists the sentences from most to least similar:

```python
# similarity.py
import sys

import numpy as np

from llm import client, EMBED_MODEL

QUERY_PREFIX = "task: search result | query: "
DOCUMENT_PREFIX = "title: none | text: "

SENTENCES = [
    "Full-time employees receive 28 days of paid holiday per year.",
    "Each year, the company reviews salaries in March.",
    "Train travel is reimbursed in second class.",
    "The canteen opens at 11:30.",
    "Up to 5 unused holiday days may be carried over.",
]


def embed(texts: list[str]) -> np.ndarray:
    response = client.embeddings.create(model=EMBED_MODEL, input=texts)
    vectors = np.array([item.embedding for item in response.data])
    return vectors / np.linalg.norm(vectors, axis=1, keepdims=True)


question = " ".join(sys.argv[1:]) or "How much time off do I get?"
question_vector = embed([QUERY_PREFIX + question])[0]
sentence_vectors = embed([DOCUMENT_PREFIX + s for s in SENTENCES])
print(f"{len(question_vector)} numbers per embedding\n")

for score, sentence in sorted(zip(sentence_vectors @ question_vector, SENTENCES), reverse=True):
    print(f"{score:.2f}  {sentence}")
```

Run it with different questions: "How much time off do I get?", "Can I
keep holiday I did not take?", "When is lunch?", "Is a taxi paid for?".
Watch which sentence wins, and how far ahead it is. Then try a question
that none of the sentences answers, and notice that one of them still
comes first. Search always returns *something*; it is the prompt's job to
make the model say when that something does not answer the question.

### What embeddings are not

Embeddings capture what a text is *about*. They are not a precise
understanding of what it *says*. With the same model, the question "How
much time off do I get each year?" scores:

| Chunk | Similarity |
| --- | --- |
| "Full-time employees receive 28 days of paid holiday per year." | 0.49 |
| "Each year, the company reviews salaries in March." | 0.42 |
| "Train travel is reimbursed in second class." | 0.10 |
| "The canteen opens at 11:30." | 0.10 |

The right chunk wins, but only just. The salary sentence shares "each year"
and the general topic of employment, and scores almost as high. Embeddings
also struggle with negation ("employees who are *not* full-time"), exact
numbers and codes ("error E-4021"), and names they have never seen. Chapter
07 helps you choose a better embedding model, and Chapter 08 adds keyword
search and reranking for exactly these weaknesses.

### Query and document prefixes

Some embedding models, including `embeddinggemma`, which this book uses,
work best when you tell them whether a text is a question or a document.
You do this by adding a fixed prefix to the text before embedding it:

| Text | Prefix for `embeddinggemma` |
| --- | --- |
| A question (a *query*) | `task: search result \| query: ` |
| A chunk (a *document*) | `title: none \| text: ` (or the document's title instead of `none`) |

Questions and the passages that answer them are different kinds of text — a
short question, a longer statement — and the prefixes help the model place
them close together anyway. Other embedding models use other prefixes, or
none; the model's documentation says which. Forgetting them does not cause
an error, only worse search results, so check this whenever you change the
embedding model.

## A complete RAG system

Here is a complete RAG system over a folder of Markdown files. It indexes
the files in memory each time it starts, which is fine for a few hundred
chunks; Chapter 07 adds a proper vector database.

```python
# rag_minimal.py
import sys
from pathlib import Path

import numpy as np

from llm import client, CHAT_MODEL, EMBED_MODEL

# embeddinggemma expects these prefixes on queries and documents
QUERY_PREFIX = "task: search result | query: "
DOCUMENT_PREFIX = "title: none | text: "


def embed(texts: list[str]) -> np.ndarray:
    """Return one normalized embedding (a row) per text."""
    response = client.embeddings.create(model=EMBED_MODEL, input=texts)
    vectors = np.array([item.embedding for item in response.data])
    return vectors / np.linalg.norm(vectors, axis=1, keepdims=True)


# --- Indexing: split the documents into chunks, embed each chunk ----------
chunks = []
for path in sorted(Path("handbook").glob("*.md")):
    for paragraph in path.read_text(encoding="utf-8").split("\n\n"):
        if paragraph.strip():
            chunks.append({"source": path.name, "text": paragraph.strip()})

chunk_vectors = embed([DOCUMENT_PREFIX + c["text"] for c in chunks])
print(f"Indexed {len(chunks)} chunks.\n")


# --- Retrieval: find the chunks closest to the question -------------------
def retrieve(question: str, top_k: int = 4) -> list[tuple[dict, float]]:
    question_vector = embed([QUERY_PREFIX + question])[0]
    scores = chunk_vectors @ question_vector  # cosine similarity
    best = np.argsort(scores)[::-1][:top_k]
    return [(chunks[i], float(scores[i])) for i in best]


# --- Generation: answer from the retrieved chunks -------------------------
def answer(question: str) -> str:
    found = retrieve(question)
    for chunk, score in found:
        print(f"  {score:.2f}  {chunk['source']}: {chunk['text'][:60]}")
    context = "\n\n".join(
        f'<source name="{chunk["source"]}">\n{chunk["text"]}\n</source>'
        for chunk, _ in found
    )
    response = client.chat.completions.create(
        model=CHAT_MODEL,
        temperature=0,
        messages=[
            {"role": "system", "content":
                "Answer the question using only the sources below. "
                "Name the source you used. If the sources do not contain "
                "the answer, say so.\n\n" + context},
            {"role": "user", "content": question},
        ],
    )
    return response.choices[0].message.content


question = " ".join(sys.argv[1:]) or "Can I travel first class?"
print("\n" + answer(question))
```

Install NumPy (`pip install numpy`), make sure `embeddinggemma` is pulled in
Ollama, and run it with a question. Before the answer, it prints the chunks
it retrieved and their scores. With a `handbook` folder that holds a short
travel policy, the output looks like this (the scores and the wording of
the answer are illustrative):

```text
Indexed 6 chunks.

  0.61  travel.md: First class is reimbursed for journeys over four hours.
  0.52  travel.md: Train travel is reimbursed in second class.
  0.41  travel.md: # Travel expenses
  0.17  travel.md: Taxi costs need a receipt.

First class is reimbursed only for journeys of more than four hours;
otherwise, train travel is reimbursed in second class (travel.md).
```

Your scores depend on your documents and the embedding model, and the
answer's wording depends on the chat model.

Each part of the script corresponds to a box in the diagram above.

**`embed`** sends a list of texts to the embedding model in one request and
gets one vector per text back. It then normalizes each vector to length 1,
so that the dot product is the cosine similarity.

**Indexing** splits each file at blank lines, so each paragraph becomes a
chunk, and remembers which file it came from. Then it embeds all chunks in
one request. In a real system, indexing runs separately and stores its
results, so they do not have to be computed again for every question.

**`retrieve`** embeds the question, computes its similarity with every
chunk in a single matrix multiplication (`chunk_vectors @ question_vector`),
and returns the `top_k` best chunks with their scores. Checking every chunk
like this is called *exact* or *brute-force* search. It is fast enough for
tens of thousands of chunks; beyond that, vector databases use cleverer
indexes (Chapter 07).

**`answer`** puts the retrieved chunks into the system prompt, each marked
with its source, and asks the model to answer only from them. That is
exactly the prompt technique of Chapter 04, applied to four chunks instead
of a whole handbook.

!!! tip "Always look at what was retrieved"
    The script prints the retrieved chunks before the answer, and every RAG
    system you build should make this just as easy to see. When an answer
    is wrong, the first question is always: did the model get the right
    chunks? If not, no prompt can fix it, and you need to work on
    retrieval. If it did, the problem is in the prompt or the model.

### What the model actually receives

It is easy to forget, with all the machinery around it, that the model
sees nothing but text. For the question "Can I travel first class?", the
script above sends exactly two messages. The system message is the
instruction followed by the four retrieved chunks:

```text
Answer the question using only the sources below. Name the source you
used. If the sources do not contain the answer, say so.

<source name="travel.md">
First class is reimbursed for journeys over four hours.
</source>

<source name="travel.md">
Train travel is reimbursed in second class.
</source>

<source name="travel.md">
# Travel expenses
</source>

<source name="travel.md">
Taxi costs need a receipt.
</source>
```

The user message is the question itself. That is the whole of what the
model knows about Fernhill when it answers. Read the prompt as if you were
the model, and the strengths and weaknesses of the system become obvious:
the two chunks about trains answer the question; the heading wastes a
place; the taxi rule is irrelevant but harmless; and if the first-class
rule had come at position five, the model would never have seen it.

Printing or logging the complete prompt for a few questions is the
single most instructive thing you can do with a new RAG system. Chapter 15
shows how to record it for every request.

### One question, step by step

It helps to follow one question through the script, and see what each
step hands to the next:

| Step | Input | Output |
| --- | --- | --- |
| 1. Add the prefix | "Can I travel first class?" | "task: search result \| query: Can I travel first class?" |
| 2. Embed | The prefixed question | One vector of 768 numbers (the size of `embeddinggemma`'s vectors) |
| 3. Compare | That vector and every chunk vector | One score per chunk: six scores for six chunks, forty thousand for forty thousand |
| 4. Rank | The scores | The four chunks with the highest scores, best first |
| 5. Build the prompt | Instructions and the four chunks, each marked with its source | A system prompt of a few hundred tokens |
| 6. Generate | The system prompt and the question | The answer, citing `travel.md` |

Only steps 2 and 6 call a model. Step 2 is quick, because the question is
short. Step 6 takes most of the time, as it did in Chapter 04 — but with a
prompt of a few hundred tokens instead of twenty thousand. That is where
RAG saves time and money: the model reads only what the question needs.

### How many chunks to retrieve

The script retrieves four chunks (`top_k=4`). That number is a trade-off
you will adjust for every system:

| Fewer chunks (1–3) | More chunks (10–20) |
| --- | --- |
| Short, cheap, fast prompts | Longer, slower, more expensive prompts |
| The model is not distracted by marginal passages | Less risk that the right passage is just below the cut |
| Fails when the answer needs several passages | Handles questions that need several passages |
| Every retrieval mistake becomes an answer mistake | The model can still find the answer at position eight |

A reasonable start is five to ten chunks of a paragraph or two each. Then
measure: Chapter 10 shows how to find out how often the right chunk is in
the top five, the top ten, and so on, which tells you how far down the
list you need to go. Chapter 08 adds *reranking*, which lets you search
wide and then pass only the best few to the model.

## Keeping the index

`rag_minimal.py` embeds every chunk each time it starts. That is fine for
a handful of files and wasteful for anything larger. The usual next step,
before a vector database, is to build the index once and save it to disk:

```python
# build_index.py
import json
from pathlib import Path

import numpy as np

from llm import client, EMBED_MODEL

DOCUMENT_PREFIX = "title: none | text: "
BATCH_SIZE = 64  # texts per request to the embedding model


def embed(texts: list[str]) -> np.ndarray:
    response = client.embeddings.create(model=EMBED_MODEL, input=texts)
    vectors = np.array([item.embedding for item in response.data])
    return vectors / np.linalg.norm(vectors, axis=1, keepdims=True)


chunks = []
for path in sorted(Path("handbook").glob("*.md")):
    for paragraph in path.read_text(encoding="utf-8").split("\n\n"):
        if paragraph.strip():
            chunks.append({"source": path.name, "text": paragraph.strip()})

batches = []
for start in range(0, len(chunks), BATCH_SIZE):
    batch = chunks[start:start + BATCH_SIZE]
    batches.append(embed([DOCUMENT_PREFIX + c["text"] for c in batch]))
    print(f"Embedded {start + len(batch)} of {len(chunks)} chunks")

np.save("index_vectors.npy", np.vstack(batches))
Path("index_chunks.json").write_text(
    json.dumps({"model": EMBED_MODEL, "chunks": chunks}, ensure_ascii=False),
    encoding="utf-8",
)
```

The query side then loads the two files instead of embedding everything:

```python
index = json.loads(Path("index_chunks.json").read_text(encoding="utf-8"))
if index["model"] != EMBED_MODEL:
    raise SystemExit("The index was built with another embedding model. Rebuild it.")
chunks = index["chunks"]
chunk_vectors = np.load("index_vectors.npy")
```

Two details deserve attention. **Batches**: sending all chunks in one
request works for a few dozen; for thousands, the request becomes too
large, so the script sends 64 at a time and reports progress. **The model
name is saved with the index.** Vectors from different embedding models
cannot be compared — they are points in different spaces — so a question
embedded with one model and chunks embedded with another give meaningless
scores, without any error. Storing the model's name, and checking it on
load, turns that silent failure into a loud one.

## What can go wrong

Run the script with a few questions of your own, and you will soon see
answers that are wrong or incomplete. Look at the retrieved chunks, and
the cause is usually one of these:

| Symptom | Likely cause | Chapter |
| --- | --- | --- |
| A heading such as `# Travel expenses` is retrieved as a chunk on its own, and paragraphs have lost their heading | Splitting at blank lines ignores the structure of the document | 06 |
| A chunk says "This applies to all employees", but not what "this" is | The chunk was cut from its context | 06 |
| The right chunk is not among the top four | The embedding model does not see the similarity; or the question uses a code or name the model does not know | 07, 08 |
| The right chunk is found, but ranked below similar, unhelpful ones | Embeddings capture the topic, not the precise answer | 08 |
| The answer mixes the current policy with an outdated one | Old documents are in the index, with nothing to tell them apart | 06, 14 |
| The model answers from general knowledge although the chunks do not contain the answer | The prompt does not keep the model to its sources firmly enough | 09 |
| A change made things better for one question and worse for three others, unnoticed | No test set | 10 |

The next five chapters take these one at a time: preparing documents and
chunking them well (Chapter 06), storing and searching embeddings
(Chapter 07), finding better chunks (Chapter 08), getting grounded answers
from them (Chapter 09), and measuring all of it (Chapter 10).

## When RAG is the wrong tool

RAG is so widely used that it is easy to reach for it by habit. It is the
wrong tool for some questions, and it helps to recognise them early:

- **Questions about the whole collection.** "How many policies mention
  contractors?" or "Summarise every complaint from last month" need every
  document, not the five most similar chunks. Such questions need a
  different process: go through all documents, one batch at a time, and
  combine the results.
- **Questions about live or exact data.** "How many laptops are in stock?"
  has a single right answer in a database. Searching for text about stock
  levels finds descriptions, not numbers. Use a tool (Chapter 11).
- **Questions that follow many links.** "Who approves travel for people
  in Anna's teams?" needs facts from several places, joined together. RAG
  may find some of them; a knowledge graph or a tool over the HR system
  finds all of them (Chapters 11 and 12).
- **Knowledge small enough for the prompt.** If the handbook fits, RAG
  adds a search that can fail, for no benefit (Chapter 04).

Most assistants get questions of several kinds. A common design routes
each question to the method that suits it — a step that Chapter 11 shows
the model can often take itself.

## Common mistakes in a first RAG system

Some mistakes appear in nearly every first RAG system. None of them
raises an error; each one quietly makes answers worse. Check for them
before you start tuning anything else:

| Mistake | What happens | Fix |
| --- | --- | --- |
| Different embedding models, or prefixes, for chunks and questions | Scores become meaningless; the search returns near-random chunks | One model and one set of prefixes, recorded with the index |
| Vectors not normalized before the dot product | Long chunks win because their vectors are longer, not because they match | Normalize, or let the database compute cosine similarity |
| Whole documents embedded as single chunks | Every document matches every question a little; none matches well | Split into chunks of a few hundred tokens (Chapter 06) |
| Only one chunk retrieved | Any ranking mistake becomes a wrong answer | Five to ten chunks to start, and measure |
| No "say so" instruction | When the chunks do not answer the question, the model answers anyway | Make "not in the sources" an explicit outcome (Chapter 09) |
| Retrieved chunks never looked at | Wrong answers are blamed on the model, and the real cause is never fixed | Print or log the retrieved chunks for every question |
| Testing only with questions the documents answer | The system looks perfect until users ask something else | Include unanswerable questions in the test set (Chapter 10) |

The last two rows are habits rather than code. They are also the two that
make the biggest difference over the life of a system.

## Summary

- RAG searches for the passages that matter to a question and gives only
  those to the model, so knowledge of any size can be used. It turns a
  closed-book exam into an open-book one, and finding the right page is
  the harder part.
- Indexing splits documents into chunks and embeds them, ahead of time.
  Querying embeds the question, retrieves the closest chunks, and asks the
  model to answer from them.
- An embedding is a vector that represents meaning. Similar texts have
  similar vectors, measured with cosine similarity. Scores rank chunks for
  one question and one model; they are not an absolute measure of
  relevance.
- Embeddings capture topic, not precise content, and have blind spots such
  as codes, names, and negation.
- Some embedding models need different prefixes for questions and
  documents. Missing prefixes cost quality silently.
- Retrieve a handful of chunks to start, then measure. Save the index with
  the name of the embedding model that built it.
- When an answer is wrong, look at the retrieved chunks first. And when a
  question is about the whole collection, live data, or chains of facts,
  consider another approach.
