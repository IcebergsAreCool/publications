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

Think of the pipeline as a funnel. The first stages are cheap and cast a
wide net: they look at every chunk, quickly and roughly, and keep a few
dozen. The later stages are expensive and careful: they look at only those
few dozen, slowly and precisely, and keep a handful. Each stage can only
choose from what the stage before it kept. That simple fact explains most
retrieval failures, and it is why the chapter ends with a way to see at
which stage the right chunk was lost.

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

A small example makes the idea of rarity concrete. In a knowledge base of
1,000 chunks, suppose "badge" appears in 40 of them, "reader" in 25, and
"e-4021" in exactly one. A chunk that contains all three gets most of its
score from "e-4021", because finding that word narrows 1,000 chunks down
to one. "Badge" narrows them down to 40, which is useful but much less so.
A word in every chunk, such as "the", narrows nothing, and BM25 gives it
almost no weight. Repetition also counts, with diminishing returns: a
chunk that says "badge" three times scores a little higher than one that
says it once, but not three times as high.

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

### Words that should match but do not

Keyword search only matches words that are spelled the same. That causes
three common failures, each with a standard remedy:

| Failure | Example | Remedy |
| --- | --- | --- |
| Different forms of a word | The question says "reimbursed", the chunk "reimbursement" | *Stemming*: reduce each word to a common stem before indexing and searching |
| Compound words | A German question asks about "Reisekosten", the chunk says "Reisekostenabrechnung" | A language-aware analyser that splits compounds; or a search engine configured for the language |
| Spelling variants and typos | "e-mail" and "email"; "reciept" | Normalising common variants; fuzzy matching in the search engine; or simply relying on the vector search to catch them |

Stemming is easy to add to the tokenizer. The `snowballstemmer` package
(`pip install snowballstemmer`) knows the rules for many languages:

```python
import re

import snowballstemmer

stemmer = snowballstemmer.stemmer("english")


def tokenize(text: str) -> list[str]:
    return stemmer.stemWords(re.findall(r"[\w-]+", text.lower()))
```

Now "reimbursed" and "reimbursement" both become "reimburs", and match.
Use the same tokenizer for chunks and questions — exactly as with
embedding prefixes, a mismatch causes no error, only worse results. And
choose the stemmer for the language of your documents; an English stemmer
applied to German text does more harm than good.

### Keyword search in your database

In production, you rarely use `rank_bm25` itself, which keeps everything in
memory. Use the full-text search of a database or search engine you already
have: PostgreSQL, Elasticsearch, OpenSearch, and several vector databases
offer BM25 or something similar.

In PostgreSQL, for example, the `chunks` table from Chapter 07 can get a
full-text index next to its vector index, and a keyword search is one
query:

```sql
ALTER TABLE chunks ADD COLUMN words tsvector
    GENERATED ALWAYS AS (to_tsvector('english', content)) STORED;
CREATE INDEX ON chunks USING gin (words);

SELECT id, section, ts_rank(words, query) AS score
FROM chunks, websearch_to_tsquery('english', 'What does E-4021 mean?') AS query
WHERE words @@ query
ORDER BY score DESC
LIMIT 50;
```

The `'english'` setting gives stemming and ignores common words.
PostgreSQL's built-in ranking is not BM25, but it serves the same purpose
in hybrid search, where only the order of the results is used. Check how
your search engine splits codes like "E-4021" into words; each one has its
own rules, and a quick test with your own codes saves surprises later.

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

### Weighting the two searches

Plain RRF treats both searches as equals. Sometimes one deserves more
say: in an IT knowledge base full of error codes, keyword search; in a
collection of long, discursive reports, vector search. A *weighted* RRF
multiplies each list's points by a weight:

```python
def weighted_rrf(rankings: list[list[int]], weights: list[float], k: int = 60) -> list[int]:
    points: dict[int, float] = {}
    for ranking, weight in zip(rankings, weights):
        for rank, index in enumerate(ranking, start=1):
            points[index] = points.get(index, 0.0) + weight / (k + rank)
    return sorted(points, key=points.get, reverse=True)
```

Start with equal weights, and change them only when your test set shows
that one search is consistently more useful. Tuning weights on a handful
of questions is a reliable way to make the system worse on all the others.

### Only real matches count

A keyword search returns chunks in order of their score, but most chunks
in a large collection score zero: they share no word with the question.
Their order among themselves is arbitrary. If you hand that whole list to
RRF, zero-score chunks receive points for ranks they did not earn. So a
keyword ranking should contain only chunks with a score above zero, as
`keyword_ranking` in the complete pipeline below does. Vector search has
no such cut-off — every chunk has some similarity — which is one more
reason to take only its top few dozen.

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

```mermaid
flowchart LR
    subgraph BI["Bi-encoder: embeddings"]
        direction TB
        Q1[Question] --> E1[Embed] --> V1[Vector]
        C1[Chunk] --> E2["Embed<br/>(in advance)"] --> V2[Vector]
        V1 & V2 --> S1[Compare]
    end
    subgraph CROSS["Cross-encoder: reranker"]
        direction TB
        Q2[Question] --> J[Read together]
        C2[Chunk] --> J
        J --> S2[Score]
    end
```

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

### A chat model as reranker

If you have no reranker model at hand, a chat model can do the same job:
show it the question and one chunk, and ask for a relevance score. It is
slower and more expensive than a cross-encoder, because every candidate
costs a full model request, but it needs no extra model, and a large chat
model can judge subtle cases well.

```python
# llm_rerank.py
import re

from llm import client, CHAT_MODEL

PROMPT = """\
Question: {question}

Passage:
{passage}

How well does the passage answer the question? Reply with a single number
from 0 (not at all) to 10 (fully), and nothing else."""


def relevance(question: str, passage: str) -> int:
    response = client.chat.completions.create(
        model=CHAT_MODEL,
        temperature=0,
        messages=[{"role": "user",
                   "content": PROMPT.format(question=question, passage=passage)}],
    )
    match = re.search(r"\d+", response.choices[0].message.content)
    return int(match.group()) if match else 0
```

Scores from 0 to 10 often tie, so keep the order from the fused ranking
for chunks with equal scores. Use this for experiments, or when only a
few candidates need judging. For every question in a busy system, a
cross-encoder is usually the better trade.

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
    return [int(i) for i in np.argsort(scores)[::-1]]


def keyword_ranking(question: str) -> list[int]:
    scores = bm25.get_scores(tokenize(question))
    return [int(i) for i in np.argsort(scores)[::-1] if scores[i] > 0]  # real matches only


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


if __name__ == "__main__":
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

### Where was the right chunk lost?

When a test question fails, the funnel picture suggests the first thing
to find out: at which stage did the right chunk drop out? This script
imports the pipeline above and reports the position of the expected
section after each stage:

```python
# trace_retrieval.py
import sys

import numpy as np

from hybrid_search import (chunks, keyword_ranking, reciprocal_rank_fusion,
                           reranker, texts, vector_ranking)

CANDIDATES = 20


def position(ranking: list[int], wanted: str) -> str:
    for rank, index in enumerate(ranking, start=1):
        if chunks[index]["section"] == wanted:
            return str(rank)
    return "missing"


question, wanted = sys.argv[1], sys.argv[2]
vector = vector_ranking(question)
keyword = keyword_ranking(question)
fused = reciprocal_rank_fusion([vector, keyword])
candidates = fused[:CANDIDATES]
scores = reranker.predict([(question, texts[i]) for i in candidates])
reranked = [candidates[i] for i in np.argsort(scores)[::-1]]

for stage, ranking in [("vector", vector), ("keyword", keyword),
                       ("fused", fused), ("reranked", reranked)]:
    print(f"{stage:9} {position(ranking, wanted)}")
```

Run it with a question and the section that should answer it:

```bash
python trace_retrieval.py "What class do bosses fly to Paris?" \
    "Travel policy > Air travel > Short-haul flights"
```

The four positions tell you where to look. If the section is far down in
both the vector and keyword rankings, the problem is earlier: the chunk,
the document, or the embedding model. If it is high in one ranking and
missing from the other, hybrid search is earning its keep. If it is among
the fused candidates but drops after reranking, the reranker disagrees —
read the chunk, because the reranker is sometimes right. If it is first
after reranking and the answer is still wrong, retrieval is not the
problem at all; look at the prompt (Chapter 09).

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

### Hypothetical answers and sub-questions

The other two techniques follow the same pattern: one model call before
the search, then ordinary search with what it wrote. For a hypothetical
answer, ask for a short passage in the style of the documents, and embed
that passage *as a document* — with the document prefix, not the query
prefix — because it is meant to look like a chunk:

```python
HYDE_PROMPT = """\
Write a short paragraph, in the style of a company policy, that answers
the question below. If you do not know the real answer, write a plausible
one. Answer only with the paragraph.

Question: {question}"""
```

The facts in the hypothetical answer may be wrong, and that is fine: it is
only used to search, never shown to anyone. What matters is that it uses
the vocabulary and shape of a policy paragraph, which brings it closer to
the real policy than the short question was.

For decomposition, ask for sub-questions, one per line, and search for
each separately:

```python
DECOMPOSE_PROMPT = """\
Split the question below into the simplest separate questions that
together answer it. Write one question per line, with nothing else. If the
question is already simple, repeat it unchanged.

Question: {question}"""
```

"Compare the travel rules for interns and contractors" becomes "What are
the travel rules for interns?" and "What are the travel rules for
contractors?". Take the best few chunks from each search, so that both
sides of the comparison reach the prompt; merging them into one ranking
could let one side crowd out the other.

### The cost of rewriting

Rewriting costs a model call before the search can start, which adds time
to every question. It can also drift: a model that misunderstands the
question searches for the wrong thing, confidently. Keep the original
question among the queries, and measure whether rewriting helps your
questions before making it permanent.

A middle way is to rewrite only when it is likely to help: when the first
search returns weak results, when the question is very short, or when it
is a follow-up in a conversation. That keeps the common case fast and
spends the extra call where it matters.

## Filters from the question

Some questions contain a condition that should become a filter rather
than part of the search: "How do I descale the Heatwave 300?" is about one
product among sixty, and the manuals of the other fifty-nine are noise.
Chapter 07 showed how to filter by metadata. The remaining step is to
recognise the condition in the question.

A model with structured output can do that, given the list of allowed
values:

```python
# question_filters.py
from typing import Literal

from pydantic import BaseModel

from llm import client, CHAT_MODEL

Product = Literal["Heatwave 300", "Heatwave 500", "Coolbreeze 20", "none"]


class Filters(BaseModel):
    product: Product


def filters_for(question: str) -> dict:
    completion = client.chat.completions.parse(
        model=CHAT_MODEL,
        temperature=0,
        messages=[{"role": "user", "content":
            "Which product is this question about? Answer 'none' if it names "
            f"no product or several.\n\nQuestion: {question}"}],
        response_format=Filters,
    )
    product = completion.choices[0].message.parsed.product
    return {} if product == "none" else {"product": product}


print(filters_for("How do I descale the Heatwave 300?"))  # {'product': 'Heatwave 300'}
```

The result can go straight into the `where` argument of a Chroma search,
or into a `WHERE` clause. The `Literal` list matters: without it, the model
might return "Heatwave-300", "HW300", or a product that does not exist,
and the filter would exclude everything.

Be careful about when to trust such a filter. A filter is a hard rule: if
it is wrong, the right chunk is excluded before the search starts
(Chapter 07). Three habits keep it safe. Apply it only when the model is
confident, which the "none" option supports. Fall back to an unfiltered
search when the filtered one returns weak results. And for very common
cases, a plain keyword check — does the question contain a known product
name? — is faster, cheaper, and more predictable than a model call.

## When nothing matches well

Every search returns its top results, even when none of them is any good.
For a question the documents cannot answer, the top five chunks are
simply the five least irrelevant ones. Chapter 09 makes the model say so;
it can also help to notice it earlier, before the model is called.

Reranker scores are the most useful signal for this, because they judge
each chunk against the question directly. If the best reranker score for a
question is far below the scores your answerable test questions get, the
documents probably do not contain the answer. The system can then skip
the model call and answer at once that nothing was found, or try a second
strategy: rewrite the question and search again, or search without a
filter.

Find the threshold with your test set, not by guessing. Run the reranker
on the answerable and the unanswerable questions, and look at the best
score of each:

| Questions | Typical best reranker score (illustrative) |
| --- | --- |
| Answerable, answer clearly in one chunk | Well above zero |
| Answerable, answer spread over chunks | Around zero |
| Unanswerable | Well below zero |

If the two groups barely overlap, a threshold between them saves model
calls and avoids answers built from irrelevant chunks. If they overlap a
lot, do not use a threshold; let the model decide with all the chunks in
front of it, as Chapter 09 describes. Either way, re-check the threshold
whenever you change the reranker, because each model's scores have their
own range.

## Using metadata in the ranking

Chapter 07 used metadata to *filter*: a chunk either passes or it does
not. Sometimes you want a softer effect. When two chunks are equally
relevant, the more recent one should usually win; an official policy
should outrank a team's meeting notes that mention it. This is called
*boosting*.

A simple way to boost is to add a third ranking to the fusion: all
candidates ordered by date, newest first, or by kind of document, official
first. Give it a small weight with `weighted_rrf`, so that it decides
between near-equals without overruling relevance. Be careful with recency
in particular: the newest document is not always the right one. A
two-year-old policy that is still valid beats last week's meeting notes
that discuss changing it.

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

## The time each stage takes

Every stage adds to the time a user waits. Rough figures for a small
system on a laptop give a sense of proportion; measure your own, because
hardware and models vary widely:

| Stage | Typical time | Grows with |
| --- | --- | --- |
| Rewriting the question | Hundreds of milliseconds to a few seconds | The chat model's speed |
| Embedding the question | Tens of milliseconds | The embedding model's size |
| Vector search | A few milliseconds to tens of milliseconds | The number of chunks (slowly, with an ANN index) |
| Keyword search | A few milliseconds | The number of chunks (slowly, with a search index) |
| Reranking 20 candidates | Tens to hundreds of milliseconds | The number of candidates and the reranker's size |
| Generating the answer | One to many seconds | The answer's length and the chat model's speed |

Two things stand out. Searching is cheap; the model calls are not. And
rewriting is the only retrieval technique whose cost is comparable to
generating the answer, which is why it deserves a measured case before you
make it part of every question. Chapter 15 shows how to log these times
for every request.

## Which technique, when

| Symptom in your tests | Technique |
| --- | --- |
| Questions with codes, names, numbers, or jargon fail | Hybrid search |
| The right chunk is among the top 20, but not the top 5 | Reranking |
| Colloquial or vague questions fail; precise ones work | Rewriting, multiple queries |
| Multi-part questions get half an answer | Decomposition |
| Follow-up questions in a chat fail | Conversation rewriting (Chapter 09) |
| Outdated or unofficial documents beat current, official ones | Boosting by date or kind; better still, clean up the collection (Chapter 06) |
| The right chunk is not among the top 50 at all | Look at chunking and documents (Chapter 06), or the embedding model (Chapter 07) |

Each technique adds latency, cost, and something more to maintain. Add one
at a time, and keep it only if the test set shows that it helps
(Chapter 10).

## Summary

- Keyword search (BM25) finds exact terms that embeddings miss: codes,
  names, numbers, and jargon. Stemming and language-aware analysers help
  it match different forms of a word.
- Hybrid search runs both searches and merges them with reciprocal rank
  fusion. It is the most reliable single upgrade to vector search. Only
  real keyword matches should take part in the fusion.
- Rerankers read question and chunk together and separate answers from
  related text. Use them on 20 to 50 candidates, not the whole collection.
  A chat model can rerank too, more slowly.
- When a question fails, trace the right chunk through each stage to see
  where it was lost.
- Rewriting, multiple queries, hypothetical answers, and decomposition
  help with vague and complex questions, at the cost of an extra model
  call.
- Boost by metadata to break ties, and send a fixed number of good chunks
  rather than filtering by similarity score. Add every technique only when
  tests show it helps.
