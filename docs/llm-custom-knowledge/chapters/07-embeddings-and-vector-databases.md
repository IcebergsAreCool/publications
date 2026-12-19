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

### Dimensions and shortening

Some recent models are trained so that the first part of the vector carries
the most important information. You can keep only the first 256 or 128
numbers of a 768-number vector and still get most of the quality, with a
fraction of the storage. This is called *Matryoshka* representation
learning, after the Russian nesting dolls. For `embeddinggemma`, the model's
documentation reports only a small loss in benchmark scores at 256
dimensions. If you shorten vectors, normalize them again afterwards, and
test the effect on your own questions.

Storage adds up quickly. Each number is usually stored as a 4-byte float:

| Chunks | 768 dimensions | 256 dimensions |
| --- | --- | --- |
| 10,000 | about 30 MB | about 10 MB |
| 1,000,000 | about 3 GB | about 1 GB |

Plus the text, the metadata, and the search index on top. For most
knowledge bases this is small; for very large ones, dimensions matter.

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

Vector databases therefore use an *approximate nearest neighbour* (ANN)
index: a data structure that finds *almost* the closest vectors, much
faster. The most common is *HNSW* (hierarchical navigable small world). Think
of it as a network in which every vector is linked to a few of its close
neighbours, with a few long-distance links on upper levels. A search starts
at the top, jumps quickly towards the right region, and then walks from
neighbour to neighbour until it cannot get any closer.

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

One thing the script does not do: remove the chunks of a file that has been
deleted from the folder. A real indexer compares the document IDs in the
index with those in the source, and deletes the ones that are gone.
Chapter 14 returns to this, because a deleted document that can still be
found is a privacy problem, not just an untidy index.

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

## Summary

- Choose an embedding model by testing it on your own questions. Consider
  languages, input length, dimensions, where it runs, and its license.
- Use the same model and prefixes for documents and questions, record them
  with the index, and re-embed everything when you change them.
- Shortened (Matryoshka) vectors save storage at a small loss in quality.
- Vector databases add persistence, fast approximate search, metadata
  filters, and updates. Exact search is fine for smaller collections.
- Prefer the database your team already runs. Chroma is an easy start;
  `pgvector` is a strong choice if you use PostgreSQL.
- Index incrementally: stable IDs, a document ID on every chunk, and a
  content hash to skip unchanged documents.
