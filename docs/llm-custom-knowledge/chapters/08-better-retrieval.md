# 08 — Better retrieval

!!! abstract "In short"
    - Search by meaning misses exact terms: error codes, product numbers,
      names, abbreviations. *Keyword search* finds them reliably.
    - *Hybrid search* runs both searches and merges their results, usually
      with *reciprocal rank fusion*. It is the single most useful upgrade to
      a basic RAG system.
    - A *reranker* reads the question and each candidate chunk together and
      scores how well the chunk answers the question. Retrieve many
      candidates cheaply, then rerank them and keep the best few.
    - Questions are often vague, colloquial, or depend on the conversation.
      A model can *rewrite* them into better search queries.
    - Add each technique only when your test set shows it helps.

An employee asks the IT assistant: "What does E-4021 mean?" The knowledge
base has a chunk that begins "Error E-4021 means the badge reader cannot
reach the access server." It also has one that begins "Error E-4012 means
the printer is out of toner." To an embedding model, these two sentences
are nearly the same: same structure, same kind of content, and two codes
that look alike. It may well rank the printer first.

Chapter 05 noted that embeddings capture what a text is about, not
precisely what it says. This chapter fixes the weaknesses that follow from
that, with three techniques: keyword search for exact terms, reranking for
precision, and query rewriting for poorly worded questions. Together they
make up most of the difference between a demo and a system people rely on.

```mermaid
flowchart LR
    Q[Question] --> RW["Rewrite<br/>(optional)"]
    RW --> V[Vector search]
    RW --> K[Keyword search]
    V --> F[Merge<br/>rankings]
    K --> F
    F -- "20–50 candidates" --> RR[Rerank]
    RR -- "best 3–8" --> P[Prompt]
```

## Keyword search

*Keyword search* finds chunks that contain the words of the question. It is
the search you know from every search box, and it is decades older than
embeddings. Its strengths are exactly where embeddings are weak:

| Kind of query | Embeddings | Keywords |
| --- | --- | --- |
| Different words for the same idea ("time off" → "holiday") | Strong | Weak |
| Exact codes and numbers ("E-4021", "invoice 2026-0815") | Weak | Strong |
| Names of people, products, and places the model never saw | Weak | Strong |
| Abbreviations and internal jargon | Weak | Strong |
| Long, conversational questions | Strong | Moderate |

The standard way to score keyword matches is called *BM25*. For each word
in the question, it rewards chunks that contain the word, more so if the
word appears several times, and especially if the word is *rare* across all
chunks. A rare word such as "E-4021" counts for a lot; a word that appears
in half the chunks, such as "means", counts for nearly nothing. It also
adjusts for length, so long chunks do not win just by containing more
words.

The `rank_bm25` package implements it in a few lines
(`pip install rank_bm25`):

```python
# keyword_search.py
import re

from rank_bm25 import BM25Okapi

chunks = [
    "Error E-4021 means the badge reader cannot reach the access server.",
    "If the badge reader shows a red light, hold the badge closer.",
    "Error E-4012 means the printer is out of toner.",
    "Visitors receive a temporary badge at reception.",
]


def tokenize(text: str) -> list[str]:
    return re.findall(r"[\w-]+", text.lower())


bm25 = BM25Okapi([tokenize(c) for c in chunks])

query = "What does E-4021 mean?"
scores = bm25.get_scores(tokenize(query))
for score, chunk in sorted(zip(scores, chunks), reverse=True):
    print(f"{score:5.2f}  {chunk}")
```

```text
 0.80  Error E-4021 means the badge reader cannot reach the access server.
 0.00  Visitors receive a temporary badge at reception.
 0.00  If the badge reader shows a red light, hold the badge closer.
 0.00  Error E-4012 means the printer is out of toner.
```

Only one chunk contains "e-4021", so only one scores. The printer error gets
nothing, despite its similar wording. For comparison, a small embedding
model (`all-MiniLM-L6-v2`) scores the same chunks 0.49 for the right error
and 0.37 for the printer: right, but by a margin that a slightly different
wording could overturn.

The `tokenize` function matters more than it looks. It decides what counts
as a word. This one lower-cases the text and keeps hyphens inside words, so
"E-4021" stays one token. A tokenizer that splits at hyphens would turn it
into "e" and "4021", and match every chunk with an "e" in it. Real search
engines also reduce words to their stem ("reimbursed", "reimbursement" →
"reimburs"), handle languages differently, and ignore very common words.

In production, you rarely use `rank_bm25` itself, which keeps everything in
memory. Use the full-text search of a database or search engine you already
have: PostgreSQL, Elasticsearch, OpenSearch, and several vector databases
offer BM25 or something similar.

## Hybrid search: both at once

You do not have to choose. *Hybrid search* runs a vector search and a
keyword search for the same question and merges the two result lists.

Merging is less obvious than it sounds, because the scores are not
comparable: cosine similarities lie between −1 and 1, BM25 scores can be
anything from 0 upwards, and both vary from question to question. The
common solution ignores the scores and uses only the *ranks*. It is called
*reciprocal rank fusion* (RRF): each list gives each chunk
1 / (*k* + rank) points, and the points are added up. With the usual
*k* = 60:

| Chunk | Vector rank | Keyword rank | Points |
| --- | --- | --- | --- |
| A | 1 | 3 | 1/61 + 1/63 = 0.0323 |
| B | 2 | — | 1/62 = 0.0161 |
| C | 5 | 1 | 1/65 + 1/61 = 0.0318 |
| D | — | 2 | 1/62 = 0.0161 |

Chunks that rank well in both lists rise to the top; chunks found by only
one search still get a place. The constant *k* dampens the difference
between rank 1 and rank 2, so that neither search dominates.

```python
def reciprocal_rank_fusion(rankings: list[list[int]], k: int = 60) -> list[int]:
    """Merge rankings: each list gives a chunk 1 / (k + rank) points."""
    points: dict[int, float] = {}
    for ranking in rankings:
        for rank, index in enumerate(ranking, start=1):
            points[index] = points.get(index, 0.0) + 1.0 / (k + rank)
    return sorted(points, key=points.get, reverse=True)
```

Hybrid search is the most reliable improvement over vector search alone,
across many kinds of collections. If you add only one technique from this
chapter, add this one. Some databases offer hybrid search built in, with RRF
or a similar method; then you only set a parameter.

## Reranking

Both searches so far are fast because they prepare the chunks in advance.
Every chunk is embedded or indexed once, without knowing the question; at
query time, only the question is processed and compared. Models that work
this way, embedding question and chunk separately, are called
*bi-encoders*. The price of their speed is that the question and the chunk
never meet: each is summarised alone, and the summaries are compared.

A *reranker* works differently. It is a model that reads the question and
one chunk *together*, as one text, and outputs a score for how well this
chunk answers this question. Such a model is called a *cross-encoder*.
Because it sees both at once, it notices what a bi-encoder misses: that the
chunk mentions business class but only for long-haul flights; that it is
about managers approving flights, not flying them.

The difference shows on the chunks from Chapter 06. For the question "Do
managers fly business class within Europe?", here are the scores of the
same small embedding model and of a small cross-encoder
(`cross-encoder/ms-marco-MiniLM-L6-v2`):

| Chunk | Embedding similarity | Reranker score |
| --- | --- | --- |
| Air travel > Short-haul flights: "Within Europe, book economy class. This also applies to managers." | 0.58 | **5.63** |
| Air travel: "Flights need approval from your manager before booking." | 0.33 | −9.84 |
| Train travel: "…First class is reimbursed for journeys of more than four hours…" | 0.26 | −11.08 |
| Air travel > Long-haul flights: "…premium economy may be booked." | 0.24 | −11.40 |

Both put the right chunk first. But the embedding model gives the
manager-approval chunk a respectable 0.33, because it is about managers and
flights. The reranker separates the answer from the merely related by a
wide margin. Its scores are not similarities and have no fixed range; only
their order matters.

The price is time. A reranker must run once for every pair of question and
chunk, at query time, and cannot prepare anything in advance. Running it
over a whole collection would be far too slow. So it is used as a second
stage: retrieve 20 to 50 candidates with the fast searches, rerank only
those, and keep the best few.

```python
from sentence_transformers import CrossEncoder

reranker = CrossEncoder("cross-encoder/ms-marco-MiniLM-L6-v2")
scores = reranker.predict([(question, chunk) for chunk in candidates])
```

The model in this example is small, fast on a normal processor, and
trained on English. For other languages, choose a multilingual reranker,
such as `BAAI/bge-reranker-v2-m3`. Several providers also offer reranking
as a hosted service.

## Putting it together

Here is the complete pipeline: vector and keyword search over the policy
chunks from Chapter 06, merged with RRF, then reranked. Install the extra
packages with `pip install numpy rank_bm25 sentence-transformers`. The first
run downloads the reranker, about 90 MB.

```python
# hybrid_search.py
import re
import sys
from pathlib import Path

import numpy as np
from rank_bm25 import BM25Okapi
from sentence_transformers import CrossEncoder

from chunk_markdown import chunk_file
from llm import client, EMBED_MODEL

QUERY_PREFIX = "task: search result | query: "
DOCUMENT_PREFIX = "title: none | text: "

chunks = [c for p in sorted(Path("policies").glob("*.md")) for c in chunk_file(p)]
texts = [c["text"] for c in chunks]


def embed(batch: list[str]) -> np.ndarray:
    response = client.embeddings.create(model=EMBED_MODEL, input=batch)
    vectors = np.array([item.embedding for item in response.data])
    return vectors / np.linalg.norm(vectors, axis=1, keepdims=True)


def tokenize(text: str) -> list[str]:
    return re.findall(r"[\w-]+", text.lower())


vectors = embed([DOCUMENT_PREFIX + t for t in texts])
bm25 = BM25Okapi([tokenize(t) for t in texts])
reranker = CrossEncoder("cross-encoder/ms-marco-MiniLM-L6-v2")


def vector_ranking(question: str) -> list[int]:
    scores = vectors @ embed([QUERY_PREFIX + question])[0]
    return list(np.argsort(scores)[::-1])


def keyword_ranking(question: str) -> list[int]:
    scores = bm25.get_scores(tokenize(question))
    return list(np.argsort(scores)[::-1])


def reciprocal_rank_fusion(rankings: list[list[int]], k: int = 60) -> list[int]:
    """Merge rankings: each list gives a chunk 1 / (k + rank) points."""
    points: dict[int, float] = {}
    for ranking in rankings:
        for rank, index in enumerate(ranking, start=1):
            points[index] = points.get(index, 0.0) + 1.0 / (k + rank)
    return sorted(points, key=points.get, reverse=True)


def search(question: str, candidates: int = 20, top_k: int = 4) -> list[dict]:
    # 1. Two searches, merged
    fused = reciprocal_rank_fusion(
        [vector_ranking(question), keyword_ranking(question)]
    )[:candidates]
    # 2. Rerank the candidates by reading question and chunk together
    scores = reranker.predict([(question, texts[i]) for i in fused])
    order = np.argsort(scores)[::-1][:top_k]
    return [chunks[fused[i]] | {"score": float(scores[i])} for i in order]


question = " ".join(sys.argv[1:]) or "Do managers fly business class within Europe?"
for hit in search(question):
    print(f"{hit['score']:6.2f}  {hit['section']}")
```

```text
  5.63  Travel policy > Air travel > Short-haul flights
 -9.84  Travel policy > Air travel
-11.08  Travel policy > Train travel
-11.40  Travel policy > Air travel > Long-haul flights
```

The rankings here are lists of all chunks, which is fine for a folder of
policies. With a vector database and a search engine, each search returns
its top 50 or so, and RRF merges those.

## Rewriting the question

Some questions are hard to search for as they are asked:

| Question | Problem |
| --- | --- |
| "can i take my kid to work if daycare is closed" | Colloquial; the policy says "childcare emergencies" and "dependants" |
| "And for managers?" | Means nothing without the previous question (Chapter 09) |
| "Compare the travel rules for interns and contractors" | Needs two separate searches |
| "Why was my claim rejected?" | Needs the user's claim, from a system (Chapter 11), before any search |

A model can turn such questions into better search queries before the
search runs. Common techniques:

| Technique | What the model does | Helps with |
| --- | --- | --- |
| Rewriting | Rephrases the question in the terms documents would use | Colloquial and vague questions |
| Multiple queries | Writes several differently worded queries; you search with each and merge with RRF | Questions with many possible wordings |
| Decomposition | Splits a question into sub-questions, searched separately | Comparisons, multi-part questions |
| Hypothetical answer | Writes a plausible (possibly wrong) answer, and you search with *its* embedding, since answers resemble chunks more than questions do. Known as *HyDE*. | Short questions over long, formal documents |
| Conversation rewriting | Turns a follow-up into a complete, standalone question (Chapter 09) | Chat |

Here is multiple queries, with the original question always kept:

```python
# rewrite_query.py
from llm import client, CHAT_MODEL

PROMPT = """\
Write three different search queries that would find documents answering
the question below. Use other words than the question where you can, for
example the terms an official policy would use. Write one query per line,
with nothing else.

Question: {question}"""


def rewrite(question: str) -> list[str]:
    response = client.chat.completions.create(
        model=CHAT_MODEL,
        temperature=0,
        messages=[{"role": "user", "content": PROMPT.format(question=question)}],
    )
    lines = response.choices[0].message.content.splitlines()
    queries = [line.strip("-*• ").strip() for line in lines if line.strip()]
    return [question] + queries[:3]  # always keep the original question


print(rewrite("can i take my kid to work if daycare is closed"))
```

A model might return queries such as "childcare emergency policy",
"bringing children to the office", and "leave for dependant care". Search
with each of the four, merge all rankings with RRF, and rerank against the
*original* question, since that is what the user wants answered.

Rewriting costs a model call before the search can start, which adds time
to every question. It can also drift: a model that misunderstands the
question searches for the wrong thing, confidently. Keep the original
question among the queries, and measure whether rewriting helps your
questions before making it permanent.

## How many chunks?

After reranking, how many chunks should go into the prompt? Fewer chunks
mean less noise and lower cost; more chunks mean a better chance that the
answer is among them. A good starting point is three to eight chunks of a
few hundred tokens each. Questions that combine information from several
places need more.

Resist the temptation to drop chunks below a fixed similarity score, such
as "only chunks above 0.5". Similarity scores differ between models,
between questions, and between kinds of text, so a threshold that works for
one question fails for the next. Reranker scores are more meaningful, and a
threshold on them can work, but calibrate it with your test set. A safer
approach is a fixed number of chunks, plus a prompt that tells the model to
ignore chunks that do not help (Chapter 09).

Two details improve the prompt further. Remove near-duplicate chunks, which
waste space without adding information. And if several chunks come from
the same document, consider putting them in their original order, so the
model reads them as the author wrote them.

## Which technique, when

| Symptom in your tests | Technique |
| --- | --- |
| Questions with codes, names, numbers, or jargon fail | Hybrid search |
| The right chunk is among the top 20, but not the top 5 | Reranking |
| Colloquial or vague questions fail; precise ones work | Rewriting, multiple queries |
| Multi-part questions get half an answer | Decomposition |
| Follow-up questions in a chat fail | Conversation rewriting (Chapter 09) |
| The right chunk is not among the top 50 at all | Look at chunking and documents (Chapter 06), or the embedding model (Chapter 07) |

Each technique adds latency, cost, and something more to maintain. Add one
at a time, and keep it only if the test set shows that it helps
(Chapter 10).

## Summary

- Keyword search (BM25) finds exact terms that embeddings miss: codes,
  names, numbers, and jargon.
- Hybrid search runs both searches and merges them with reciprocal rank
  fusion. It is the most reliable single upgrade to vector search.
- Rerankers read question and chunk together and separate answers from
  related text. Use them on 20 to 50 candidates, not the whole collection.
- Rewriting, multiple queries, and decomposition help with vague and
  complex questions, at the cost of an extra model call.
- Send a fixed number of good chunks rather than filtering by similarity
  score. Add every technique only when tests show it helps.
