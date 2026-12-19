# Glossary

Short explanations of the terms this book uses. The chapter named at the end
of an entry explains the term in depth. Abbreviations are listed at the
[end of this page](#abbreviations).

## Terms

Adapter
:   A small set of extra parameters trained next to a model's own, which
    changes its behaviour without changing the model. LoRA produces
    adapters. ([Chapter 13](chapters/13-fine-tuning.md))

Agentic retrieval
:   Retrieval in which the model decides when to search and what for, by
    calling search as a tool, possibly several times. Also called agentic
    RAG. ([Chapter 11](chapters/11-tools-and-live-data.md))

Approximate nearest neighbour search (ANN)
:   A way of finding *almost* the closest vectors much faster than checking
    every vector. Vector databases use it for large collections.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Bi-encoder
:   A model that embeds the question and each chunk separately, so chunks
    can be embedded in advance. Embedding models are bi-encoders.
    Compare *cross-encoder*. ([Chapter 08](chapters/08-better-retrieval.md))

BM25
:   The standard way of scoring keyword matches. It rewards chunks that
    contain the question's words, especially rare words, and adjusts for
    chunk length. ([Chapter 08](chapters/08-better-retrieval.md))

Chunk
:   A piece of a document, usually a paragraph to a section long, that is
    embedded, indexed, and retrieved on its own.
    ([Chapter 06](chapters/06-preparing-documents.md))

Context
:   All the text sent to a model with one request: instructions,
    conversation, retrieved chunks, tool results. The model reads all of it
    before it answers, and forgets it afterwards.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Context window
:   The largest context a model can handle, in tokens, including the answer
    it writes. ([Chapter 01](chapters/01-what-a-model-knows.md))

Contextual retrieval
:   Adding a short, model-written description of where a chunk fits in its
    document to the chunk before embedding and indexing it.
    ([Chapter 06](chapters/06-preparing-documents.md))

Cosine similarity
:   A measure of how similar two vectors are, based on the angle between
    them: close to 1 for very similar texts, around 0 for unrelated ones.
    ([Chapter 05](chapters/05-how-rag-works.md))

Cross-encoder
:   A model that reads a question and a chunk together and scores how well
    the chunk answers the question. Rerankers are cross-encoders.
    ([Chapter 08](chapters/08-better-retrieval.md))

Dimension
:   The number of values in a vector. An embedding model always produces
    vectors of the same dimension.
    ([Chapter 05](chapters/05-how-rag-works.md))

Embedding
:   A vector that represents the meaning of a text, so that texts with
    similar meanings have similar vectors.
    ([Chapter 05](chapters/05-how-rag-works.md))

Embedding model
:   A model that turns text into embeddings. Questions and chunks must be
    embedded with the same model.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Entity
:   A thing with an identity, such as a person, team, product, or place: a
    node in a knowledge graph.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Entity resolution
:   Recognising that different names refer to the same entity, such as
    "Logistics Berlin" and "the Berlin logistics team", and merging them.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Exact search
:   Comparing the question's vector with every stored vector. Precise, and
    fast enough for collections up to about a hundred thousand chunks.
    Also called brute-force search.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Few-shot prompting
:   Including a few example questions with model answers in the prompt, to
    show the model how to answer.
    ([Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Fine-tuning
:   Continuing a model's training on your own examples, which changes its
    parameters and therefore its behaviour.
    ([Chapter 13](chapters/13-fine-tuning.md))

GraphRAG
:   An approach, published by Microsoft Research, that extracts a knowledge
    graph from a collection, groups it into communities, and summarises
    each, to answer questions about the collection as a whole.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Grounded
:   Said of an answer whose every statement is supported by the sources the
    model was given. Also called faithful.
    ([Chapter 09](chapters/09-grounded-answers.md))

Hallucination
:   A fluent, confident answer that is wrong or invented.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Hit rate
:   The share of test questions for which an expected source is among the
    top *k* retrieved chunks. ([Chapter 10](chapters/10-evaluating-rag.md))

HNSW
:   Hierarchical navigable small world: the most common index for
    approximate nearest neighbour search, a network of links between nearby
    vectors. ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

HyDE
:   Hypothetical document embeddings: searching with the embedding of a
    model-written, possibly wrong answer instead of the question, because
    answers resemble chunks more than questions do.
    ([Chapter 08](chapters/08-better-retrieval.md))

Hybrid search
:   Running a vector search and a keyword search for the same question and
    merging the results. ([Chapter 08](chapters/08-better-retrieval.md))

Indexing
:   Preparing documents for search: loading, cleaning, chunking, embedding,
    and storing them in an index.
    ([Chapter 05](chapters/05-how-rag-works.md))

JSON Lines
:   A file format with one JSON object per line, file extension `.jsonl`.
    Common for test sets, training data, and logs.
    ([Chapter 10](chapters/10-evaluating-rag.md))

Keyword search
:   Finding chunks that contain the words of the question.
    ([Chapter 08](chapters/08-better-retrieval.md))

Knowledge cutoff
:   The date up to which a model's training text was collected. The model
    knows nothing that happened later.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Knowledge graph
:   Knowledge stored as entities and the relations between them.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Large language model (LLM)
:   A model trained on large amounts of text that continues text one token
    at a time. ([Chapter 01](chapters/01-what-a-model-knows.md))

LLM-as-judge
:   Using a model to grade the answers of a system, for example for
    correctness or groundedness. Its grades must be checked against human
    grades. ([Chapter 10](chapters/10-evaluating-rag.md))

LoRA
:   Low-rank adaptation: fine-tuning by training a small adapter instead of
    all of a model's parameters, with far less memory.
    ([Chapter 13](chapters/13-fine-tuning.md))

Loss
:   During training, a measure of how far the model's outputs are from the
    examples. It should fall as training proceeds.
    ([Chapter 13](chapters/13-fine-tuning.md))

Matryoshka embeddings
:   Embeddings trained so that their first values carry the most
    information, so they can be shortened with little loss of quality.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Metadata
:   Data about a chunk rather than its content: source, section, dates,
    permissions, document ID. ([Chapter 06](chapters/06-preparing-documents.md))

Model Context Protocol (MCP)
:   An open standard through which AI applications connect to servers that
    offer tools and other context.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

MRR
:   Mean reciprocal rank: the average over test questions of 1 divided by
    the rank of the first expected source (0 if it is not found).
    ([Chapter 10](chapters/10-evaluating-rag.md))

Multi-hop question
:   A question whose answer needs several facts linked through shared
    entities. ([Chapter 12](chapters/12-knowledge-graphs.md))

Normalized vector
:   A vector scaled to length 1. For normalized vectors, cosine similarity
    equals the dot product. ([Chapter 05](chapters/05-how-rag-works.md))

OpenAI-compatible API
:   The way of calling chat and embedding models that the `openai` Python
    package uses, understood by Ollama and most model providers.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Overfitting
:   When a model memorises its training examples instead of learning the
    pattern behind them, and does worse on new inputs.
    ([Chapter 13](chapters/13-fine-tuning.md))

Overlap
:   Text repeated at the start of a chunk from the end of the previous one,
    so that a cut does not lose context entirely.
    ([Chapter 06](chapters/06-preparing-documents.md))

Parameters
:   The billions of numbers inside a model, set during training, that hold
    what it learned. Also called weights.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Parent–child retrieval
:   Searching with small, precise chunks but putting the larger section they
    belong to into the prompt. Also called small-to-big retrieval.
    ([Chapter 06](chapters/06-preparing-documents.md))

Post-training
:   The training stage, after pre-training, that teaches a model to follow
    instructions and behave as an assistant. Also called instruction tuning.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Pre-training
:   The first and largest training stage, on huge amounts of public text.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Prompt caching
:   Reusing the work done for an identical beginning of a prompt across
    requests, which makes them cheaper and faster.
    ([Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Prompt injection
:   Placing instructions in text a model will read, hoping it follows them.
    *Indirect* prompt injection arrives through documents, web pages, or
    tool results rather than from the user.
    ([Chapter 14](chapters/14-fresh-permitted-and-safe.md))

QLoRA
:   LoRA with the base model loaded in a compressed, lower-precision form,
    to save more memory during training.
    ([Chapter 13](chapters/13-fine-tuning.md))

Query
:   The text used to search: the user's question, or a rewritten version of
    it. ([Chapter 08](chapters/08-better-retrieval.md))

Reciprocal rank fusion (RRF)
:   Merging several rankings by giving each item 1 / (*k* + rank) points
    per ranking and adding them up.
    ([Chapter 08](chapters/08-better-retrieval.md))

Reranker
:   A model that rescores retrieved candidates by reading the question and
    each candidate together. ([Chapter 08](chapters/08-better-retrieval.md))

Retrieval-augmented generation (RAG)
:   Searching your documents for each question and giving the model only
    what was found, to answer from.
    ([Chapter 05](chapters/05-how-rag-works.md))

Role
:   The label of a message in a request: `system`, `user`, `assistant`, or
    `tool`. ([Chapter 02](chapters/02-your-first-model-call.md))

Semantic search
:   Search by meaning, using embeddings, rather than by matching words.
    ([Chapter 05](chapters/05-how-rag-works.md))

Standalone question
:   A follow-up question rewritten so that it can be understood without the
    conversation, for searching. ([Chapter 09](chapters/09-grounded-answers.md))

Streaming
:   Receiving the answer piece by piece as the model writes it.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Structured output
:   Constraining a model's answer to a given schema, such as a JSON
    structure with fixed fields. ([Chapter 09](chapters/09-grounded-answers.md))

System prompt
:   The `system` message: the developer's instructions for the whole
    conversation, and the usual place for knowledge in the prompt.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Temperature
:   A setting that controls how adventurous the model's choice of tokens
    is. Low for answers from documents; higher for creative text.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Test set
:   A list of realistic questions with expected answers and sources, used
    to measure a system after every change.
    ([Chapter 10](chapters/10-evaluating-rag.md))

Time to first token
:   How long a request takes until the first token of the answer arrives.
    ([Chapter 15](chapters/15-cost-speed-and-monitoring.md))

Token
:   The small piece of text a model reads and writes: a word, part of a
    word, or a character. About three quarters of an English word on
    average. ([Chapter 01](chapters/01-what-a-model-knows.md))

Tool
:   A function described to a model by name, description, and parameters,
    which the model may ask your code to run. Asking for it is a *tool
    call*; the mechanism is also called function calling.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

Triple
:   A fact in a knowledge graph: subject, relation, object.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Vector
:   A list of numbers. Embeddings are vectors.
    ([Chapter 05](chapters/05-how-rag-works.md))

Vector database
:   A database that stores vectors with their text and metadata, and finds
    the vectors closest to a given one, usually with filters.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

## Abbreviations

| Abbreviation | Stands for |
| --- | --- |
| ANN | Approximate nearest neighbour |
| API | Application programming interface |
| BM25 | Best Matching 25, a keyword scoring method |
| GDPR | General Data Protection Regulation (EU) |
| HNSW | Hierarchical navigable small world |
| HyDE | Hypothetical document embeddings |
| JSON | JavaScript Object Notation |
| LLM | Large language model |
| LoRA | Low-rank adaptation |
| MCP | Model Context Protocol |
| MRR | Mean reciprocal rank |
| MTEB | Massive Text Embedding Benchmark |
| OCR | Optical character recognition |
| QLoRA | Quantized low-rank adaptation |
| RAG | Retrieval-augmented generation |
| RRF | Reciprocal rank fusion |
