# Glossary

Short explanations of the terms this book uses. The chapter named at the end
of an entry explains the term in depth. Abbreviations are listed at the
[end of this page](#abbreviations).

## Terms

Abstention
:   A system declining to answer because its sources do not contain the
    answer. Good abstention is a feature: it tells users when the system
    would otherwise be guessing. Measured as wrongly answered and wrongly
    declined questions. ([Chapter 09](chapters/09-grounded-answers.md),
    [Chapter 10](chapters/10-evaluating-rag.md))

Adapter
:   A small set of extra parameters trained next to a model's own, which
    changes its behaviour without changing the model. LoRA produces
    adapters. An adapter works only with the base model it was trained on.
    ([Chapter 13](chapters/13-fine-tuning.md))

Agent
:   A model that decides its own next steps, such as which tool to call or
    what to search for, in a loop, until it can answer.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

Agentic retrieval
:   Retrieval in which the model decides when to search and what for, by
    calling search as a tool, possibly several times. Also called agentic
    RAG. More flexible than fixed retrieval, and slower and less
    predictable. ([Chapter 11](chapters/11-tools-and-live-data.md))

Approximate nearest neighbour search (ANN)
:   A way of finding *almost* the closest vectors much faster than checking
    every vector. Vector databases use it for large collections.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Base model
:   A model after pre-training only: good at continuing text, but not yet
    trained to follow instructions. Also used for the model a fine-tuned
    adapter is built on. ([Chapter 01](chapters/01-what-a-model-knows.md),
    [Chapter 13](chapters/13-fine-tuning.md))

Batch
:   A group of texts sent to an embedding model in one request, or a group
    of examples processed together in one training step.
    ([Chapter 05](chapters/05-how-rag-works.md),
    [Chapter 13](chapters/13-fine-tuning.md))

Bi-encoder
:   A model that embeds the question and each chunk separately, so chunks
    can be embedded in advance. Embedding models are bi-encoders.
    Compare *cross-encoder*. ([Chapter 08](chapters/08-better-retrieval.md))

BM25
:   The standard way of scoring keyword matches. It rewards chunks that
    contain the question's words, especially rare words, and adjusts for
    chunk length. ([Chapter 08](chapters/08-better-retrieval.md))

Boosting
:   Raising the rank of some search results by their metadata, such as
    newer or official documents, without excluding the others. Compare
    *filter*. ([Chapter 08](chapters/08-better-retrieval.md))

Chat model
:   A model that reads a list of messages and writes the next one, the
    answer. Compare *embedding model*, which writes nothing and turns text
    into vectors. ([Chapter 02](chapters/02-your-first-model-call.md))

Chat template
:   The fixed pattern of markers a model was trained with, which the server
    uses to turn a list of messages into one text. It is why a request uses
    a few more tokens than the words you sent.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Chunk
:   A piece of a document, usually a paragraph to a section long, that is
    embedded, indexed, and retrieved on its own. A good chunk can be
    understood without the rest of its document.
    ([Chapter 06](chapters/06-preparing-documents.md))

Citation
:   A reference from a statement in an answer to the source that supports
    it. Exact quotes make citations checkable.
    ([Chapter 09](chapters/09-grounded-answers.md))

Content hash
:   A short fingerprint computed from a document's content, which changes
    whenever the content does. Used to re-index only documents that changed.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Context
:   All the text sent to a model with one request: instructions,
    conversation, retrieved chunks, tool results. The model reads all of it
    before it answers, and forgets it afterwards.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Context window
:   The largest context a model can handle, in tokens, including the answer
    it writes. A server may give a model a smaller context than its
    maximum, and cut longer prompts silently.
    ([Chapter 01](chapters/01-what-a-model-knows.md),
    [Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Contextual retrieval
:   Adding a short, model-written description of where a chunk fits in its
    document to the chunk before embedding and indexing it.
    ([Chapter 06](chapters/06-preparing-documents.md))

Cosine similarity
:   A measure of how similar two vectors are, based on the angle between
    them: close to 1 for very similar texts, around 0 for unrelated ones.
    Databases often report *cosine distance*, which is 1 minus the
    similarity. ([Chapter 05](chapters/05-how-rag-works.md))

Cross-encoder
:   A model that reads a question and a chunk together and scores how well
    the chunk answers the question. Rerankers are cross-encoders.
    ([Chapter 08](chapters/08-better-retrieval.md))

Decomposition
:   Splitting a complex question into simpler sub-questions that are
    searched separately. ([Chapter 08](chapters/08-better-retrieval.md))

Development set
:   The part of a test set you use while improving a system. Compare
    *held-out set*. ([Chapter 10](chapters/10-evaluating-rag.md))

Dimension
:   The number of values in a vector. An embedding model always produces
    vectors of the same dimension.
    ([Chapter 05](chapters/05-how-rag-works.md))

Direct preference optimisation (DPO)
:   A kind of fine-tuning on pairs of answers, one better and one worse,
    that teaches a model to prefer the better kind.
    ([Chapter 13](chapters/13-fine-tuning.md))

Distillation
:   Training a small model on outputs written or labelled by a larger one,
    so that the small model imitates it on a narrow task.
    ([Chapter 13](chapters/13-fine-tuning.md))

Dot product
:   The sum of the products of two vectors' numbers. For normalized vectors,
    it equals cosine similarity. ([Chapter 05](chapters/05-how-rag-works.md))

Embedding
:   A vector that represents the meaning of a text, so that texts with
    similar meanings have similar vectors.
    ([Chapter 05](chapters/05-how-rag-works.md))

Embedding model
:   A model that turns text into embeddings. Questions and chunks must be
    embedded with the same model, and with the same prefixes if the model
    uses them. ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Entity
:   A thing with an identity, such as a person, team, product, or place: a
    node in a knowledge graph.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Entity resolution
:   Recognising that different names refer to the same entity, such as
    "Logistics Berlin" and "the Berlin logistics team", and merging them.
    A table of official names and aliases is a simple, reliable start.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

Environment variable
:   A named setting that a program reads from its surroundings rather than
    from its code. The samples in this book use them to choose the model
    server, key, and models. ([Chapter 02](chapters/02-your-first-model-call.md))

Epoch
:   One pass of training through all the training examples. A few epochs
    are usually enough for fine-tuning; many more invite overfitting.
    ([Chapter 13](chapters/13-fine-tuning.md))

Exact search
:   Comparing the question's vector with every stored vector. Precise, and
    fast enough for collections up to about a hundred thousand chunks.
    Also called brute-force search.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Fallback
:   What a system does when its main path fails: a second provider, a
    smaller model, or an honest "I could not find a reliable answer".
    ([Chapter 09](chapters/09-grounded-answers.md),
    [Chapter 15](chapters/15-cost-speed-and-monitoring.md))

Few-shot prompting
:   Including a few example questions with model answers in the prompt, to
    show the model how to answer. Each example is a "shot".
    ([Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Filter
:   A condition on metadata that excludes chunks from a search before
    ranking, such as "only documents this user may read". Compare
    *boosting*. ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Fine-tuning
:   Continuing a model's training on your own examples, which changes its
    parameters and therefore its behaviour. Good for behaviour, poor for
    facts. ([Chapter 13](chapters/13-fine-tuning.md))

Finish reason
:   The part of a response that says why the model stopped: it finished,
    it hit a length limit, or it wants to call a tool.
    ([Chapter 02](chapters/02-your-first-model-call.md))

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
:   A fluent, confident answer that is wrong or invented. It cannot be told
    apart from a correct answer by reading it; only by checking a source.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Held-out set
:   Test questions kept aside and used only occasionally, to check that
    improvements made with the development set carry over to new
    questions. ([Chapter 10](chapters/10-evaluating-rag.md))

Hit rate
:   The share of test questions for which an expected source is among the
    top *k* retrieved chunks. ([Chapter 10](chapters/10-evaluating-rag.md))

HNSW
:   Hierarchical navigable small world: the most common index for
    approximate nearest neighbour search, a network of links between nearby
    vectors. ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Hybrid search
:   Running a vector search and a keyword search for the same question and
    merging the results. ([Chapter 08](chapters/08-better-retrieval.md))

HyDE
:   Hypothetical document embeddings: searching with the embedding of a
    model-written, possibly wrong answer instead of the question, because
    answers resemble chunks more than questions do.
    ([Chapter 08](chapters/08-better-retrieval.md))

Index
:   The stored, searchable form of your documents: chunks, their
    embeddings, keyword data, and metadata.
    ([Chapter 05](chapters/05-how-rag-works.md))

Indexing
:   Preparing documents for search: loading, cleaning, chunking, embedding,
    and storing them in an index.
    ([Chapter 05](chapters/05-how-rag-works.md))

Instruction-tuned model
:   A model that has been through post-training and behaves like an
    assistant. The usual starting point for fine-tuning.
    ([Chapter 13](chapters/13-fine-tuning.md))

JSON Lines
:   A file format with one JSON object per line, file extension `.jsonl`.
    Common for test sets, training data, and logs.
    ([Chapter 10](chapters/10-evaluating-rag.md))

JSON schema
:   A description of the shape a piece of JSON must have: its fields, their
    types, and allowed values. Used to describe tool parameters and to
    constrain structured output.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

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

Learning curve
:   The results of training on growing amounts of data, compared on the
    same test set. Its shape shows whether more data is likely to help.
    ([Chapter 13](chapters/13-fine-tuning.md))

Learning rate
:   How large each adjustment to the parameters is during training. Too
    high, and the loss jumps around; too low, and it hardly falls.
    ([Chapter 13](chapters/13-fine-tuning.md))

Ligature
:   A single character that stands for two letters, such as "ﬁ". PDFs often
    contain them; to a search they differ from the plain letters, so they
    are replaced during cleaning. ([Chapter 06](chapters/06-preparing-documents.md))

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

Lost in the middle
:   The tendency of models to overlook information in the middle of a long
    context more often than at its beginning or end.
    ([Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Matryoshka embeddings
:   Embeddings trained so that their first values carry the most
    information, so they can be shortened with little loss of quality.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Message
:   One entry in the list sent to a chat model, with a role and content.
    A conversation is a growing list of messages.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Metadata
:   Data about a chunk rather than its content: source, section, dates,
    permissions, document ID. Recorded at loading time, used for
    citations, filters, and updates.
    ([Chapter 06](chapters/06-preparing-documents.md))

Model Context Protocol (MCP)
:   An open standard through which AI applications connect to servers that
    offer tools, resources, and prompts.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

MRR
:   Mean reciprocal rank: the average over test questions of 1 divided by
    the rank of the first expected source (0 if it is not found).
    ([Chapter 10](chapters/10-evaluating-rag.md))

Multi-hop question
:   A question whose answer needs several facts linked through shared
    entities. ([Chapter 12](chapters/12-knowledge-graphs.md))

Multiple queries
:   Searching with several differently worded versions of a question,
    written by a model, and merging the results.
    ([Chapter 08](chapters/08-better-retrieval.md))

Needle in a haystack
:   A test that hides one fact in a long text and checks whether a model
    finds it. Passing it is easier than answering real questions over long
    documents. ([Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Normalization (Unicode)
:   Replacing characters that look alike but differ, such as ligatures and
    unusual spaces, with their plain forms, so that searches match.
    ([Chapter 06](chapters/06-preparing-documents.md))

Normalized vector
:   A vector scaled to length 1. For normalized vectors, cosine similarity
    equals the dot product. ([Chapter 05](chapters/05-how-rag-works.md))

Online evaluation
:   Grading a sample of real answers after launch, to catch problems the
    fixed test set does not contain.
    ([Chapter 10](chapters/10-evaluating-rag.md))

Ontology
:   The list of entity kinds and relations a knowledge graph may contain,
    each with a definition. Also called its schema.
    ([Chapter 12](chapters/12-knowledge-graphs.md))

OpenAI-compatible API
:   The way of calling chat and embedding models that the `openai` Python
    package uses, understood by Ollama and most model providers.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Optical character recognition (OCR)
:   Reading text from images, such as scanned pages. Needed before a
    scanned document can be chunked and searched.
    ([Chapter 06](chapters/06-preparing-documents.md))

Overfitting
:   When a model memorises its training examples instead of learning the
    pattern behind them, and does worse on new inputs. The same word
    describes tuning a system so closely to one test set that it does no
    better on new questions. ([Chapter 13](chapters/13-fine-tuning.md),
    [Chapter 10](chapters/10-evaluating-rag.md))

Overlap
:   Text repeated at the start of a chunk from the end of the previous one,
    so that a cut does not lose context entirely.
    ([Chapter 06](chapters/06-preparing-documents.md))

Parameters
:   The billions of numbers inside a model, set during training, that hold
    what it learned. Also called weights. A model's size is given as its
    number of parameters, such as 4B for four billion.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Parent–child retrieval
:   Searching with small, precise chunks but putting the larger section they
    belong to into the prompt. Also called small-to-big retrieval.
    ([Chapter 06](chapters/06-preparing-documents.md))

Percentile
:   The value below which a given share of measurements falls. The 95th
    percentile of response times is the time that 95 percent of requests
    stay under. ([Chapter 15](chapters/15-cost-speed-and-monitoring.md))

Pilot
:   A first release to a small group of real users, with feedback
    switched on, before a wider launch.
    ([Chapter 16](chapters/16-choosing-an-approach.md))

Post-training
:   The training stage, after pre-training, that teaches a model to follow
    instructions and behave as an assistant. Also called instruction tuning.
    It shapes behaviour more than knowledge.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Pre-training
:   The first and largest training stage, on huge amounts of public text.
    ([Chapter 01](chapters/01-what-a-model-knows.md))

Precision and recall
:   For extracted facts: precision is the share of extracted facts that are
    correct; recall is the share of the facts in the text that were
    extracted. ([Chapter 12](chapters/12-knowledge-graphs.md))

Prefix (embedding)
:   A fixed text some embedding models expect in front of a question or a
    document, so that both are placed well. Missing prefixes cause no
    error, only worse results. ([Chapter 05](chapters/05-how-rag-works.md))

Prompt caching
:   Reusing the work done for an identical beginning of a prompt across
    requests, which makes them cheaper and faster. Works only if the
    beginning is exactly the same.
    ([Chapter 04](chapters/04-knowledge-in-the-prompt.md))

Prompt injection
:   Placing instructions in text a model will read, hoping it follows them.
    *Indirect* prompt injection arrives through documents, web pages, or
    tool results; *direct* prompt injection is typed by the user.
    ([Chapter 14](chapters/14-fresh-permitted-and-safe.md))

QLoRA
:   LoRA with the base model loaded in a compressed, lower-precision form,
    to save more memory during training.
    ([Chapter 13](chapters/13-fine-tuning.md))

Quantization
:   Storing a model's parameters, or a vector's numbers, with fewer bytes
    each, to save memory at a small cost in precision.
    ([Chapter 07](chapters/07-embeddings-and-vector-databases.md))

Query
:   The text used to search: the user's question, or a rewritten version of
    it. ([Chapter 08](chapters/08-better-retrieval.md))

Rate limit
:   A provider's limit on how many requests or tokens an account may use in
    a given time. ([Chapter 15](chapters/15-cost-speed-and-monitoring.md))

Reciprocal rank fusion (RRF)
:   Merging several rankings by giving each item 1 / (*k* + rank) points
    per ranking and adding them up. A weighted variant gives some rankings
    more say than others. ([Chapter 08](chapters/08-better-retrieval.md))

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

Semantic chunking
:   Splitting text into chunks wherever the meaning changes sharply between
    sentences, found with embeddings. Worth testing for long texts without
    headings. ([Chapter 06](chapters/06-preparing-documents.md))

Semantic search
:   Search by meaning, using embeddings, rather than by matching words.
    ([Chapter 05](chapters/05-how-rag-works.md))

Standalone question
:   A follow-up question rewritten so that it can be understood without the
    conversation, for searching. ([Chapter 09](chapters/09-grounded-answers.md))

Stemming
:   Reducing words to a common stem, such as "reimbursed" and
    "reimbursement" to "reimburs", so that keyword search matches different
    forms of a word. ([Chapter 08](chapters/08-better-retrieval.md))

Streaming
:   Receiving the answer piece by piece as the model writes it.
    ([Chapter 02](chapters/02-your-first-model-call.md))

Structured output
:   Constraining a model's answer to a given schema, such as a JSON
    structure with fixed fields. The structure is guaranteed; the quality
    of its content is not. ([Chapter 09](chapters/09-grounded-answers.md))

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
    to measure a system after every change. It includes questions the
    documents cannot answer. ([Chapter 10](chapters/10-evaluating-rag.md))

Time to first token
:   How long a request takes until the first token of the answer arrives.
    ([Chapter 15](chapters/15-cost-speed-and-monitoring.md))

Timeout
:   A limit on how long a call to a model, a database, or another system
    may take before it is abandoned and treated as a failure.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

Token
:   The small piece of text a model reads and writes: a word, part of a
    word, or a character. About three quarters of an English word on
    average. ([Chapter 01](chapters/01-what-a-model-knows.md))

Tokenizer
:   The part of a model that cuts text into tokens, from a fixed list. In
    keyword search, the function that decides what counts as a word.
    ([Chapter 01](chapters/01-what-a-model-knows.md),
    [Chapter 08](chapters/08-better-retrieval.md))

Tool
:   A function described to a model by name, description, and parameters,
    which the model may ask your code to run. Asking for it is a *tool
    call*; the mechanism is also called function calling.
    ([Chapter 11](chapters/11-tools-and-live-data.md))

Top *k*
:   The *k* highest-ranked results of a search, such as the top five
    chunks that go into the prompt.
    ([Chapter 05](chapters/05-how-rag-works.md))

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

Virtual environment
:   A private set of Python packages for one project, kept apart from the
    rest of the computer. ([Chapter 02](chapters/02-your-first-model-call.md))

## Abbreviations

| Abbreviation | Stands for |
| --- | --- |
| ANN | Approximate nearest neighbour |
| API | Application programming interface |
| BM25 | Best Matching 25, a keyword scoring method |
| CSV | Comma-separated values |
| DPO | Direct preference optimisation |
| GDPR | General Data Protection Regulation (EU) |
| HNSW | Hierarchical navigable small world |
| HyDE | Hypothetical document embeddings |
| JSON | JavaScript Object Notation |
| LLM | Large language model |
| LoRA | Low-rank adaptation |
| MCP | Model Context Protocol |
| MRR | Mean reciprocal rank |
| MTEB | Massive Text Embedding Benchmark |
| NFKC | A Unicode normalization form (compatibility composition) |
| OCR | Optical character recognition |
| QLoRA | Quantized low-rank adaptation |
| RAG | Retrieval-augmented generation |
| RRF | Reciprocal rank fusion |
| SQL | Structured Query Language |
