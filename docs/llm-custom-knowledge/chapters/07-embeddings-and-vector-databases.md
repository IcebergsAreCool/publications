# 07 — Embeddings and vector databases

!!! abstract "In short"
    - Choose an embedding model by testing it on your own questions.
      Public leaderboards are a starting point, not an answer. Language,
      maximum input length, size, and where it runs matter as much as the
      score.
    - Use the same model, with the same prefixes, for documents and
      questions. Changing the model means embedding everything again.
    - A *vector database* stores chunks, embeddings, and metadata; finds
      the closest vectors quickly, even among millions; filters by metadata;
      and lets you update and delete.
    - Most vector databases find the closest vectors *approximately*, to be
      fast. Below about a hundred thousand chunks, exact search is often
      fast enough.
    - If you already run PostgreSQL, start with its vector extension. If
      not, an embedded database such as Chroma is the easiest start.

The minimal RAG system of Chapter 05 kept its embeddings in a NumPy array
and computed them again every time it started. That is fine for a folder of
policies and a quick experiment. For the 40,000-page wiki, it is not:
embedding everything takes hours, the results must be kept, a changed page
must replace its old chunks, and each search should take milliseconds.

This chapter covers the two pieces that sit between your chunks and the
search: the embedding model that turns chunks into vectors, and the vector
database that stores and searches them.

## Choosing an embedding model

There are hundreds of embedding models, open and hosted. The questions that
narrow the choice:

| Question | Why it matters |
| --- | --- |
| How well does it retrieve *your* content? | The only measure that counts in the end. Test two or three candidates with your test set (Chapter 10). |
| Which languages? | Many models are trained mostly on English. If your documents or users speak other languages — or mix them — choose a *multilingual* model, and test across languages. |
| How long can the input be? | Each model has a maximum input length, from 512 tokens to 32,000 or more. Longer text is cut off or rejected. Your chunks must fit. |
| How many dimensions? | More dimensions can hold more nuance, but need more storage and slightly slower search. |
| Where does it run? | Locally (free, private, needs hardware) or hosted (no hardware, costs per token, sends your documents to a provider). |
| What is its license? | Some open models restrict commercial use. |

A useful starting point is the *Massive Text Embedding Benchmark* (MTEB),
a public leaderboard that scores models on many tasks, including retrieval,
in many languages. Look at the retrieval scores for your languages, not the
overall average. Then test the best candidates on your own data: leaderboard
tasks are public, and some models have been tuned for them more than for
real use.

Here are some options at the time of writing, to show the range:

| Model | Runs | Dimensions | Notes |
| --- | --- | --- | --- |
| `embeddinggemma` | Locally (Ollama, sentence-transformers) | 768, can be shortened | Small and fast; multilingual; expects query and document prefixes. This book's default. |
| `qwen3-embedding` | Locally | Larger, depending on size | Comes in several sizes; the larger ones score higher and need much more memory |
| `nomic-embed-text` | Locally | 768 | Small and widely used; expects prefixes too |
| Hosted embedding models | Provider's API | Often 1,000–3,000, some adjustable | Strong quality, no hardware; cost per token; data leaves your network |

Models appear and improve quickly, so check current options before you
choose. The choice is not permanent, but changing it later costs a full
re-embedding (see below).

### Testing candidates on your own questions

Chapter 10 builds a full evaluation. For choosing an embedding model, a
much smaller test already tells you a lot: a dozen questions, each with
the section that answers it, and a count of how often that section is
among the top three results. The script below runs that test for several
models from Ollama, each with its own prefixes:

```python
# compare_embeddings.py
from pathlib import Path

import numpy as np

from chunk_markdown import chunk_file
from llm import client

# Each model's prefixes for questions and documents, from its documentation
MODELS = {
    "embeddinggemma": ("task: search result | query: ", "title: none | text: "),
    "nomic-embed-text": ("search_query: ", "search_document: "),
}

TESTS = [  # (question, the section that answers it)
    ("Do managers fly business class in Europe?", "Travel policy > Air travel > Short-haul flights"),
    ("Is a taxi paid for without a receipt?", "Travel policy > Taxis"),
    ("When can I go first class on the train?", "Travel policy > Train travel"),
    # ... ten or more of your own
]

chunks = [c for p in sorted(Path("policies").glob("*.md")) for c in chunk_file(p)]


def embed(model: str, texts: list[str]) -> np.ndarray:
    response = client.embeddings.create(model=model, input=texts)
    vectors = np.array([item.embedding for item in response.data])
    return vectors / np.linalg.norm(vectors, axis=1, keepdims=True)


for model, (query_prefix, document_prefix) in MODELS.items():
    chunk_vectors = embed(model, [document_prefix + c["text"] for c in chunks])
    hits = 0
    for question, expected in TESTS:
        scores = chunk_vectors @ embed(model, [query_prefix + question])[0]
        top = [chunks[i]["section"] for i in np.argsort(scores)[::-1][:3]]
        hits += expected in top
    print(f"{model:20} {hits} of {len(TESTS)} answers in the top 3")
```

Pull each model with `ollama pull` before running it. The number you get
is the *hit rate at 3*, one of the retrieval measures in Chapter 10. With
a dozen questions it is a rough signal, not a verdict; but a model that
finds the right section for ten questions where another finds it for six
is worth a closer look. Include questions phrased the way your users
really write — short, informal, with typos and local abbreviations — and,
if your users write in several languages, questions in each of them.

### Input length

Every embedding model has a maximum input length. `embeddinggemma`, for
example, accepts about 2,000 tokens; others accept 512, or 8,000, or
more. What happens to longer text depends on the server: some cut it off
silently, others return an error. Cutting off is the worse of the two,
because the end of the chunk simply does not count, and nobody notices.

Chunks of a few hundred tokens, as Chapter 06 recommends, fit every
current model with room to spare. Check anyway when you change the
embedding model, and look for outliers with `chunk_stats.py` from
Chapter 06: one enormous table or a conversion without paragraph breaks
can produce a chunk far above the limit.

A longer input limit is not a reason to use longer chunks. The limit says
how much a model *can* read, not how much it can summarise into one sharp
point. Even with a model that accepts 8,000 tokens, chunks of a few
hundred tokens usually retrieve better.

### Dimensions and shortening

Some recent models are trained so that the first part of the vector carries
the most important information. You can keep only the first 256 or 128
numbers of a 768-number vector and still get most of the quality, with a
fraction of the storage. This is called *Matryoshka* representation
learning, after the Russian nesting dolls. For `embeddinggemma`, the model's
documentation reports only a small loss in benchmark scores at 256
dimensions. If you shorten vectors, normalize them again afterwards, and
test the effect on your own questions.

In code, shortening is a slice followed by normalization:

```python
short = vectors[:, :256]
short = short / np.linalg.norm(short, axis=1, keepdims=True)
```

Only do this with models trained for it. Cutting the vector of an
ordinary embedding model throws away information in a way the model never
learned to cope with, and quality drops sharply.

Storage adds up quickly. Each number is usually stored as a 4-byte float:

| Chunks | 768 dimensions | 256 dimensions |
| --- | --- | --- |
| 10,000 | about 30 MB | about 10 MB |
| 1,000,000 | about 3 GB | about 1 GB |

Plus the text, the metadata, and the search index on top. For most
knowledge bases this is small; for very large ones, dimensions matter.
Some databases can also store each number in fewer bytes, a technique
called *quantization*, at a small cost in precision. It is worth knowing
the word; for collections below a few million chunks, it is rarely needed.

### How long indexing takes

Embedding is the slow part of indexing. On a laptop without a graphics
card, a small model like `embeddinggemma` embeds perhaps a few dozen
chunks per second; with a graphics card, many times that; a hosted model
is limited mostly by the provider's rate limits. These figures are rough
and depend heavily on your hardware, but they let you plan:

| Collection | Chunks | At 30 chunks per second |
| --- | --- | --- |
| A handbook of 50 pages | About 200 | Seconds |
| A product manual library of 9,000 pages | About 30,000 | About 17 minutes |
| A wiki of 40,000 pages | About 150,000 | About 1.5 hours |

Measure your own rate on a few hundred chunks before you start a large
run. And make the indexer able to resume: if it stops at chunk 90,000, it
should not start again from zero. The content hashes in the indexer below
give you this for free, document by document.

### One model, both sides

The embeddings of questions and chunks must come from the same model,
used the same way. Vectors from different models live in different spaces:
comparing them is like comparing a street address with GPS coordinates.
Nothing raises an error; the results are simply meaningless.

The same applies to prefixes and settings. If the chunks were embedded with
`title: none | text: ` and the questions without `task: search result |
query: `, quality drops without any warning.

So record, with the index, which model and which settings built it, and
check them when you search. When you change the model, embed everything
again into a new index, test it, and switch over when it is better. Keep the
original chunk text, so re-embedding never requires going back to the
source documents.

### Local or hosted embeddings

The choice between a local and a hosted embedding model is less about
quality than it first seems; good models exist on both sides. It is
mostly about three things. **Data**: a hosted model receives every chunk
of every document, once at indexing time and again on every re-index,
plus every question. **Dependence**: if the provider retires the model,
the whole index must be rebuilt with another one, on their schedule
rather than yours. **Cost and speed**: hosted embeddings are cheap per
token, but a large collection re-embedded several times a year adds up,
while a local model costs only the time of your hardware. For many
organisations, a small local model like `embeddinggemma` is the simplest
answer to all three, and its quality is enough once hybrid search and
reranking (Chapter 08) are in place.

### Similarity measures

Vector databases offer several measures of closeness:

| Measure | Meaning | Notes |
| --- | --- | --- |
| Cosine similarity | The angle between vectors, ignoring their length | The usual choice for text embeddings. Databases often report *cosine distance* = 1 − similarity. |
| Dot product | Sum of products of the numbers | Equal to cosine similarity for normalized vectors, and slightly faster |
| Euclidean (L2) distance | Straight-line distance between the points | Gives the same ranking as cosine for normalized vectors |

For normalized vectors, all three produce the same ranking. Use what the
embedding model's documentation recommends — usually cosine — and set it
when you create the collection, because it usually cannot be changed later.

## What a vector database does

A *vector database* stores vectors and finds the ones closest to a given
vector. Most do more than that:

| Feature | What it gives you |
| --- | --- |
| Persistence | Embeddings computed once, kept across restarts |
| Fast nearest-neighbour search | Milliseconds, even for millions of vectors |
| Metadata storage and filters | "Only chunks of kind `policy`", "only documents this user may see" — applied during the search |
| Updates and deletes | Replace a document's chunks when it changes; remove them when it is deleted |
| Keyword search (some) | Full-text search next to vector search, for hybrid search (Chapter 08) |

### Exact and approximate search

The minimal system compared the question with every chunk. That is *exact*
search, and its cost grows with the number of chunks. For a hundred thousand
chunks it is still fast on a normal computer. For tens of millions it is
not.

To see why, count the work. Exact search over 100,000 chunks of 768
numbers is about 77 million multiplications per question. A modern
processor does that in a few tens of milliseconds with NumPy. Over 10
million chunks, it is a hundred times as much, and the vectors no longer
fit comfortably in memory.

Vector databases therefore use an *approximate nearest neighbour* (ANN)
index: a data structure that finds *almost* the closest vectors, much
faster. The most common is *HNSW* (hierarchical navigable small world). Think
of it as a network in which every vector is linked to a few of its close
neighbours, with a few long-distance links on upper levels. A search starts
at the top, jumps quickly towards the right region, and then walks from
neighbour to neighbour until it cannot get any closer.

```mermaid
flowchart TB
    subgraph L2["Top level: few vectors, long links"]
        A2((A)) --- F2((F))
    end
    subgraph L1["Middle level"]
        A1((A)) --- C1((C)) --- F1((F)) --- H1((H))
    end
    subgraph L0["Bottom level: every vector, short links"]
        A0((A)) --- B0((B)) --- C0((C)) --- D0((D)) --- E0((E)) --- F0((F)) --- G0((G)) --- H0((H))
    end
    A2 -.-> A1
    F2 -.-> F1
    A1 -.-> A0
    C1 -.-> C0
    F1 -.-> F0
    H1 -.-> H0
```

A search for a vector close to G might start at A on the top level, jump
to F, step down, move to H or stay at F, step down again, and walk to G —
a handful of comparisons instead of eight, or instead of millions in a
real index.

The trade-off is *recall*: an approximate search occasionally misses one of
the true closest vectors. Settings control the balance between speed,
memory, and recall; the defaults are usually fine for knowledge bases.
Filters can interact badly with approximate search: if a filter excludes
most vectors, the walk through the network may find too few that pass.
Good databases handle this, but test filtered searches on realistic data.

### Choosing a vector database

| Situation | A good choice |
| --- | --- |
| You already run PostgreSQL | The `pgvector` extension: vectors in the same database as everything else, with SQL, transactions, joins, and permissions you already know |
| A prototype, a single application, or a laptop | An embedded database that runs inside your Python program, such as Chroma or LanceDB |
| You run Elasticsearch or OpenSearch | Their vector search, next to the keyword search you already have |
| Large scale, many applications, or high query rates | A dedicated vector database such as Qdrant, Weaviate, or Milvus, self-hosted or as a service |
| You use a cloud platform's search service | Its vector search, if it fits your data and costs |

For most knowledge bases, the choice matters less than chunking, the
embedding model, and retrieval techniques. Prefer what your team already
knows how to run, back up, and secure.

A few practical questions help when the table leaves a choice open: Can
you back it up and restore it, and have you tried? Can it filter by the
metadata you need, including permissions, during the search rather than
after it? Does it offer keyword search, so hybrid search (Chapter 08)
needs no second system? And who will be woken up when it stops working?

## Indexing with Chroma

Chroma runs inside your Python program and stores its data in a folder;
there is no server to set up. Install it with `pip install chromadb`. The
following script indexes a folder of Markdown policies with the chunker
from Chapter 06 (`chunk_markdown.py`, in the same folder). It stores
metadata with each chunk, embeds in batches, and re-indexes a document only
when its content has changed:

```python
# index_chroma.py
import hashlib
from pathlib import Path

import chromadb

from chunk_markdown import chunk_file
from llm import client, EMBED_MODEL

DOCUMENT_PREFIX = "title: {title} | text: "
BATCH_SIZE = 64

db = chromadb.PersistentClient(path="index")
collection = db.get_or_create_collection(
    name="policies",
    embedding_function=None,  # we compute embeddings ourselves
    configuration={"hnsw": {"space": "cosine"}},
    metadata={"embedding_model": EMBED_MODEL},
)


def embed_documents(texts: list[str], title: str) -> list[list[float]]:
    vectors = []
    prefix = DOCUMENT_PREFIX.format(title=title)
    for start in range(0, len(texts), BATCH_SIZE):
        batch = [prefix + t for t in texts[start : start + BATCH_SIZE]]
        response = client.embeddings.create(model=EMBED_MODEL, input=batch)
        vectors += [item.embedding for item in response.data]
    return vectors


def index_file(path: Path) -> None:
    content_hash = hashlib.sha256(path.read_bytes()).hexdigest()
    doc_id = path.stem

    existing = collection.get(where={"doc_id": doc_id}, limit=1, include=["metadatas"])
    if existing["metadatas"] and existing["metadatas"][0]["hash"] == content_hash:
        print(f"unchanged: {path.name}")
        return

    collection.delete(where={"doc_id": doc_id})  # remove the old version's chunks
    chunks = chunk_file(path)
    title = chunks[0]["section"].split(" > ")[0] if chunks else "none"
    collection.add(
        ids=[f"{doc_id}#{i}" for i in range(len(chunks))],
        documents=[c["text"] for c in chunks],
        embeddings=embed_documents([c["text"] for c in chunks], title),
        metadatas=[
            {"doc_id": doc_id, "source": c["source"], "section": c["section"],
             "hash": content_hash, "kind": "policy"}
            for c in chunks
        ],
    )
    print(f"indexed: {path.name} ({len(chunks)} chunks)")


for path in sorted(Path("policies").glob("*.md")):
    index_file(path)
print(f"{collection.count()} chunks in the index")
```

Run it twice, and the second run reports every file as unchanged. Edit one
policy and run it again, and only that policy is re-indexed:

```text
$ python index_chroma.py
indexed: holiday_policy.md (2 chunks)
indexed: travel_policy.md (6 chunks)
8 chunks in the index
$ python index_chroma.py
unchanged: holiday_policy.md
unchanged: travel_policy.md
8 chunks in the index
```

The parts that matter:

- **`embedding_function=None`.** Chroma can compute embeddings itself with
  a built-in model. Here, the script computes them, so it controls the
  model and the prefixes, and uses the same ones for questions.
- **`configuration={"hnsw": {"space": "cosine"}}`.** Chroma's default
  measure is Euclidean distance. Cosine is set explicitly, when the
  collection is created.
- **`metadata={"embedding_model": ...}`.** The collection records which
  model built it, so the search script can check.
- **IDs and `doc_id`.** Each chunk's ID combines the document and the
  chunk's position, and each chunk carries its document's ID in its
  metadata. Replacing a document is then one `delete` with a filter,
  followed by an `add`.
- **The content hash.** A fingerprint of the file's bytes. If it matches
  the stored one, the document has not changed and embedding it again would
  be wasted work. For a large collection, this turns a re-index of hours into
  one of minutes.
- **Batches.** Embedding servers limit how much one request may contain.
  Sending chunks in batches of a few dozen keeps each request within limits,
  and is much faster than one request per chunk.

Metadata values in Chroma are simple values: text, numbers, and true or
false. Keep them flat. If you need a list, such as the groups allowed to
see a chunk, check how your database supports lists, or store one flag per
group; Chapter 14 starts with one group per chunk and shows what to do
when permissions are richer.

### Removing deleted documents

The script above does not remove the chunks of a file that has been
deleted from the folder. A real indexer compares the document IDs in the
index with those in the source, and deletes the ones that are gone. Two
more functions do that for this indexer:

```python
def indexed_doc_ids() -> set[str]:
    stored = collection.get(include=["metadatas"])
    return {meta["doc_id"] for meta in stored["metadatas"]}


def remove_deleted(source_ids: set[str]) -> None:
    gone = indexed_doc_ids() - source_ids
    if gone:
        collection.delete(where={"doc_id": {"$in": sorted(gone)}})
        print(f"removed: {', '.join(sorted(gone))}")
```

Call `remove_deleted({p.stem for p in Path("policies").glob("*.md")})`
after the indexing loop. For very large collections, `indexed_doc_ids`
should page through the results instead of loading all metadata at once,
or the indexer should keep its own list of indexed documents. Chapter 14
returns to deletion, because a deleted document that can still be found is
a privacy problem, not just an untidy index.

## Searching with Chroma

```python
# search_chroma.py
import sys

import chromadb

from llm import client, EMBED_MODEL

QUERY_PREFIX = "task: search result | query: "

db = chromadb.PersistentClient(path="index")
collection = db.get_collection("policies", embedding_function=None)
assert collection.metadata["embedding_model"] == EMBED_MODEL, "index built with another model"

question = " ".join(sys.argv[1:]) or "Do managers fly business class in Europe?"
query_vector = client.embeddings.create(
    model=EMBED_MODEL, input=[QUERY_PREFIX + question]
).data[0].embedding

results = collection.query(
    query_embeddings=[query_vector],
    n_results=3,
    where={"kind": "policy"},  # a metadata filter
)
for text, meta, distance in zip(
    results["documents"][0], results["metadatas"][0], results["distances"][0]
):
    print(f"{1 - distance:.2f}  {meta['source']} | {meta['section']}")
```

The search checks that the index was built with the same embedding model,
embeds the question with the query prefix, and asks Chroma for the three
closest chunks among those whose `kind` is `policy`. Chroma reports cosine
*distance*, so the script turns it back into similarity. The result has
one list per question, because `query` accepts several question vectors at
once; with one question, everything is at index `[0]`.

Filters are written as a small query language in the `where` argument: an
exact match like `{"kind": "policy"}`, or comparisons and combinations such
as `{"$and": [{"kind": "policy"}, {"year": {"$gte": 2025}}]}`. Other vector
databases use their own syntax, or SQL in the case of `pgvector`, but offer
the same ideas.

### When to filter

Filters narrow the search before ranking. They are the right tool when a
condition is a hard rule rather than a matter of similarity:

| Situation | Filter |
| --- | --- |
| The user may see only some documents | By access group (Chapter 14) — always, never left to the model |
| The question names a product, and manuals exist for sixty | By product, if the product can be recognised reliably |
| Only current documents should count | By validity date, or by a `status` field |
| A user's interface offers a choice, such as "search only HR policies" | By kind or department |

Filters have a cost: if the filter is wrong, the right chunk is excluded
before the search starts, and no amount of ranking brings it back. Use
them for rules you are sure of, and let similarity handle the rest.

## The same index in PostgreSQL

If your organisation runs PostgreSQL, the `pgvector` extension adds a
`vector` type and similarity operators to it. Chunks, embeddings, and
metadata then live in an ordinary table, and a search is an ordinary
query. A table for the policies might look like this:

```sql
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE chunks (
    id         text PRIMARY KEY,           -- e.g. 'travel_policy#3'
    doc_id     text NOT NULL,
    source     text NOT NULL,
    section    text,
    kind       text,
    content    text NOT NULL,
    embedding  vector(768) NOT NULL
);

CREATE INDEX ON chunks USING hnsw (embedding vector_cosine_ops);
CREATE INDEX ON chunks (doc_id);
```

The `<=>` operator computes cosine distance, so a search sorts by it.
From Python, the `psycopg` and `pgvector` packages pass NumPy arrays as
vectors:

```python
# search_pgvector.py
import sys

import numpy as np
import psycopg
from pgvector.psycopg import register_vector

from llm import client, EMBED_MODEL

QUERY_PREFIX = "task: search result | query: "

question = " ".join(sys.argv[1:]) or "Do managers fly business class in Europe?"
query_vector = np.array(client.embeddings.create(
    model=EMBED_MODEL, input=[QUERY_PREFIX + question]
).data[0].embedding)

with psycopg.connect("dbname=knowledge") as conn:
    register_vector(conn)
    rows = conn.execute(
        """SELECT source, section, 1 - (embedding <=> %(q)s) AS similarity
           FROM chunks
           WHERE kind = 'policy'
           ORDER BY embedding <=> %(q)s
           LIMIT 3""",
        {"q": query_vector},
    ).fetchall()

for source, section, similarity in rows:
    print(f"{similarity:.2f}  {source} | {section}")
```

Install the packages with `pip install "psycopg[binary]" pgvector`, and
adjust the connection string to your database. The filter is an ordinary
`WHERE` clause, which means it can also join other tables: a chunk is
visible if the user belongs to a group in the `document_access` table, for
example. That is a strong argument for `pgvector` when permissions already
live in PostgreSQL. Replacing a document is a transaction: delete its rows
by `doc_id`, insert the new ones, and commit, so a search never sees half
of the old version and half of the new.

## Looking inside the index

An index of thousands of vectors is hard to inspect by eye, and most
problems in it are invisible from a single search. One simple view helps
a great deal: for each chunk, which other chunks are closest to it? The
answer reveals duplicates, near-empty chunks, and boilerplate that makes
unrelated chunks look alike.

```python
# neighbours.py
from pathlib import Path

import numpy as np

from chunk_markdown import chunk_file
from llm import client, EMBED_MODEL

DOCUMENT_PREFIX = "title: none | text: "

chunks = [c for p in sorted(Path("policies").glob("*.md")) for c in chunk_file(p)]
response = client.embeddings.create(
    model=EMBED_MODEL, input=[DOCUMENT_PREFIX + c["text"] for c in chunks]
)
vectors = np.array([item.embedding for item in response.data])
vectors /= np.linalg.norm(vectors, axis=1, keepdims=True)

similarity = vectors @ vectors.T
np.fill_diagonal(similarity, -1)  # ignore each chunk's similarity to itself

for i in np.argsort(similarity.max(axis=1))[::-1][:10]:
    j = int(similarity[i].argmax())
    print(f"{similarity[i, j]:.2f}  {chunks[i]['source']} | {chunks[i]['section']}")
    print(f"      {chunks[j]['source']} | {chunks[j]['section']}")
```

The script embeds every chunk, compares all chunks with each other in one
matrix multiplication, and lists the ten pairs that are most alike. It
embeds all chunks in one request, which is fine for a folder of policies;
for more, embed in batches as `index_chroma.py` does, or read the vectors
back from the index. Comparing a few thousand chunks with each other takes
seconds; beyond that, compare a random sample instead of all pairs.

Read the top of the list. Pairs with a similarity close to 1 are almost
always duplicates: the same paragraph in two documents, or two versions of
one policy. Pairs of short chunks from different documents often turn out
to be leftovers — "See also", a lone heading, a footer — that should have
been removed during preparation (Chapter 06). And if many unrelated chunks
are highly similar to each other, a repeated disclaimer or template text
is probably dominating their embeddings.

### Questions in another language

If your users ask in several languages, test that explicitly. Take a few
of your test questions, translate them, and check whether the same chunks
come back. With a multilingual embedding model, "Wie viele Urlaubstage
bekomme ich?" should retrieve the English holiday policy almost as well as
"How many days of holiday do I get?". With a model trained mainly on
English, it often will not, and nothing in the system will tell you so.
Keyword search, by contrast, cannot match across languages at all, which
is one more reason to keep vector search in a hybrid system (Chapter 08).

## Changing the embedding model safely

Sooner or later, a better embedding model appears, or the one you use is
retired. Because questions and chunks must be embedded by the same model,
you cannot switch gradually: the whole index has to be rebuilt. A safe
way to do it:

1. Build a second, complete index with the new model, next to the old one
   — a new Chroma collection, or a new table or column in PostgreSQL. The
   old index keeps serving users.
2. Run your test set (Chapter 10) against both indexes, and compare.
3. If the new index is better, switch the search to it, for example by
   changing the collection name in your configuration. Keep the old one
   for a few days, in case you need to switch back.
4. Delete the old index.

While both indexes exist, every new or changed document must be indexed
into both, or the new index falls behind. This is easiest when the
indexer reads the list of active indexes from configuration and writes to
each of them.

## Summary

- Choose an embedding model by testing it on your own questions, with a
  simple hit-rate count at first. Consider languages, input length,
  dimensions, where it runs, and its license.
- Use the same model and prefixes for documents and questions, record them
  with the index, and re-embed everything when you change them — into a
  second index, compared before switching.
- Shortened (Matryoshka) vectors save storage at a small loss in quality,
  for models trained for it. Plan the time indexing takes, and make it
  resumable.
- Vector databases add persistence, fast approximate search, metadata
  filters, and updates. Exact search is fine for smaller collections.
- Prefer the database your team already runs. Chroma is an easy start;
  `pgvector` is a strong choice if you use PostgreSQL, especially when
  permissions live there too.
- Index incrementally: stable IDs, a document ID on every chunk, a content
  hash to skip unchanged documents, and a step that removes deleted ones.
  Filter only by rules you are sure of.
