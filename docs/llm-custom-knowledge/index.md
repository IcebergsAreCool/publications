# Extending LLMs with Custom Knowledge

This book is for people who are new to AI and want a language model to
answer from *their* knowledge: a company handbook, product manuals, support
tickets, research notes, or a database that changes every minute. It starts
from what a model is and explains every term on the way. It ends with
systems you can run, measure, and keep up to date.

A large language model (LLM) such as the one behind a chat assistant has
read a great deal of public text. It has never read your documents. Ask it
about your travel expense policy, and it does one of two things: it says it
does not know, or — worse — it invents a policy that sounds right. The
questions this book answers all follow from that:

- What does a model actually know, and where does that knowledge come from?
- When is it enough to paste your knowledge into the prompt?
- How does a system find the three paragraphs that matter among ten
  thousand documents, and hand only those to the model?
- How do you make the model answer only from those paragraphs, cite them,
  and admit when they do not contain the answer?
- When should the model look something up in a live system instead?
- When are relationships between facts worth a knowledge graph?
- What does fine-tuning change in a model, and why is it rarely the right
  way to teach it facts?
- How do you know that any of it works, and keep it working?

<div class="web-only" markdown>

[:lucide-file-down: Download as PDF](llm-custom-knowledge.pdf){ .md-button .md-button--primary }

</div>

## The idea in one picture

A model has two places where knowledge can live. Its *parameters* hold what
it learned in training: billions of numbers, fixed once training ends. Its
*context* holds the text you send with each request: your instructions, the
conversation so far, and anything else you put there. The model reads the
context fresh every time.

You can add your knowledge to either place, and in four main ways:

```mermaid
flowchart LR
    Q[Question] --> APP[Your application]
    subgraph CTX["Into the context, at each request"]
        P["1. In the prompt<br/>paste it in"]
        R["2. Retrieval (RAG)<br/>search, then paste<br/>what was found"]
        T["3. Tools<br/>the model asks a live<br/>system for it"]
    end
    subgraph PAR["Into the parameters, once"]
        F["4. Fine-tuning<br/>train the model further<br/>on your examples"]
    end
    APP --> P & R & T
    P & R & T --> M[Model]
    F -. changes .-> M
    M --> A[Answer]
```

| Approach | In one sentence | Best for | Chapters |
| --- | --- | --- | --- |
| In the prompt | Send the knowledge with every question | A small, stable body of knowledge: a few pages to a few hundred | 04 |
| Retrieval-augmented generation (RAG) | Search your documents for each question, and send only what was found | Large collections of documents that change from time to time | 05–10 |
| Tools | Let the model call a function that looks the answer up in a live system | Data that changes all the time, or that belongs to one user: orders, stock levels, calendars | 11 |
| Knowledge graph | Store facts as entities and relations, and retrieve along those relations | Questions that follow connections: "who approves what for whom" | 12 |
| Fine-tuning | Train the model further on examples | Behaviour, style, and format; rarely facts | 13 |

The three approaches that fill the context are where most of the work and
most of the value lie, and so they are where most of this book goes. The
most important lesson about the fourth is when not to use it.

Three ideas run through the book:

1. **The model answers from what it sees.** Whatever you want it to use must
   be in its context when it answers, or trained into it beforehand. Most of
   building a knowledge system is deciding what to put in the context.
2. **Finding is harder than answering.** Modern models answer well once the
   right text is in front of them. Most failures happen earlier, when the
   system does not find that text, or finds the wrong text.
3. **Measure, don't guess.** A system that answers ten test questions well
   can still fail on the eleventh. A small set of questions with known
   answers tells you whether a change helped or hurt (Chapter 10).

## One question, through the whole book

To see how the parts fit together, follow one question an employee of
Fernhill, the fictional company that appears throughout the book, might
ask: "Can my manager fly business class to Vienna?"

Asked of a model on its own, the question gets a guess, because the model
has never seen Fernhill's travel policy (Chapter 01). With the policy
pasted into the prompt, the model answers correctly (Chapters 02 and 04).
When the policy is one document among forty thousand, a search has to find
the right paragraph first: the documents are converted, cleaned, and cut
into chunks that make sense on their own (Chapter 06), embedded and stored
(Chapters 05 and 07), and found with a combination of meaning and keyword
search, then reranked (Chapter 08). The model answers from what was found,
quotes the sentence it relied on, and says so when nothing answers the
question (Chapter 09). A test set shows whether all this works, and
whether each change made it better or worse (Chapter 10).

If the question were "who approves my trip?", the answer might need the
employee's team from the HR system, through a tool (Chapter 11), or a
chain of facts from a knowledge graph (Chapter 12). And in production, the
system must answer from the current policy, show each employee only what
they may see, resist documents that try to give it orders (Chapter 14), and
do all this fast and affordably, with a record of every answer
(Chapter 15).

## Code in this book

The book explains ideas, not one application. It has no running example:
each code sample is short, stands on its own, and shows the idea in the
text around it. You can copy any sample into a file and run it.

The samples are written in **Python** and talk to models through the
*OpenAI-compatible API*: a way of calling models that most model servers
and providers understand. By default, they call [Ollama](https://ollama.com),
which runs open models on your own computer, for free and without an
account. Changing two lines points the same code at a hosted provider
instead (Chapter 02).

| Concern | Choice in this book | Alternatives the book discusses |
| --- | --- | --- |
| Language | Python 3.12 or later | — |
| Talking to models | The `openai` Python package, version 3, against any OpenAI-compatible server | A provider's own SDK |
| Running models locally | Ollama | A hosted provider |
| Chat model | `qwen3.5:4b` in Ollama | Any model with tool support; a larger one if your computer allows |
| Embedding model | `embeddinggemma` in Ollama | `qwen3-embedding`, hosted embedding models |
| Vector database | A NumPy array first, then Chroma | pgvector, Qdrant, LanceDB, and others |
| Keyword search | `rank_bm25` | The full-text search of your database |
| Reranking | A cross-encoder from `sentence-transformers` | Hosted reranking services; a chat model as judge of relevance |
| Knowledge graph | NetworkX | A graph database such as Neo4j |
| Fine-tuning | Hugging Face TRL and PEFT (LoRA) | A provider's fine-tuning service |
| Evaluation | A small harness written in the chapter, and `pytest` for retrieval checks | Ragas and other evaluation libraries |

!!! note "Models change quickly"
    New models appear every month, and model names in Ollama's library
    change with them. When this book names a model, it means "a small,
    capable model of this kind". If a name no longer exists, pick a current
    model with the same tags from the
    [Ollama library](https://ollama.com/library) and change one line.

### What you need

A computer with at least 8 GB of memory runs every sample except the
fine-tuning in Chapter 13, which needs a graphics card for anything beyond
a tiny test model. Without a graphics card, answers take longer — seconds
to tens of seconds — but everything works. You need no account with any
provider, and no money. Chapter 02 walks through the installation.

### Samples that build on each other

Most samples stand alone. A few later samples import an earlier one, so
that a chapter can build on the previous chapter's work instead of
repeating it. Keep the files of each chapter in one folder, and these
imports work:

| File | Written in | Used by |
| --- | --- | --- |
| `llm.py` | Chapter 02 | Every sample |
| `chunk_markdown.py` | Chapter 06 | Chapters 07, 08, 10 |
| `hybrid_search.py` | Chapter 08 | Chapters 09, 10, 11, 15 |
| `grounded_answer.py`, `checked_answer.py` | Chapter 09 | Chapters 09, 10 |
| `judge.py` | Chapter 10 | Chapter 10 |
| `graph_query.py` | Chapter 12 | Chapter 12 |

### Outputs shown in the book

Where the book shows the output of a sample, it is either the output of a
real run, or labelled as illustrative. Models do not answer identically
every time, and different models word things differently, so your output
will often differ in its wording. What should match is the substance: the
right chunk found, the right fact in the answer, the right refusal when
the documents are silent.

## How each chapter is built

The chapters follow the same pattern, so you always know where to look:

- **"In short"** at the top: the chapter's main points in a few lines.
  Read it first; it tells you whether the chapter is for you now.
- **A story from Fernhill**: a concrete situation, usually a problem, that
  the chapter solves. Fernhill and its people are fictional, and appear
  only to make the ideas concrete.
- **The explanation**, with tables that compare options side by side, and
  diagrams where a picture helps.
- **Code you can run**, in short files, each named in its first line.
- **Tables of symptoms and fixes**, so that you can come back to the
  chapter later with a specific problem and find the cause quickly.
- **A summary** at the end, which repeats the essentials in a form you
  can use as a checklist.

Boxes marked as tips, warnings, and notes contain practical advice that
is easy to miss and expensive to learn the hard way. The warnings in
particular are about mistakes that cause no error message, only worse
answers.

## Who should read what

| If you are… | Start with |
| --- | --- |
| New to language models | Part I, in order |
| Able to call a model already, and wondering which approach to use | Chapter 03, then the reference chapter 16 |
| Building a question-answering system over documents | Part III, in order |
| Improving a RAG system that already exists | Chapter 10 first, then Chapters 06, 08, and 09 |
| Connecting a model to live data, such as orders or tickets | Chapters 03 and 11 |
| Thinking about fine-tuning | Chapter 13, before anything else |
| Taking a system to production | Part V |
| Choosing a product rather than building one | Chapter 16, then Chapters 09, 10, and 14 |

Every chapter opens with a short summary, so you can decide quickly whether
to read on. Unfamiliar terms are explained where they first appear and in
the [glossary](glossary.md).

<div class="web-only" markdown>

You can also hover over an abbreviation such as RAG or LLM to see what it
stands for.

</div>

## What is in the book

### Part I: Foundations

- [01 — What a language model knows](chapters/01-what-a-model-knows.md):
  tokens, training, and the knowledge cutoff; model sizes; why a model
  invents answers; the context window; and the gap between public
  knowledge and yours.
- [02 — Your first call to a model](chapters/02-your-first-model-call.md):
  installing Ollama and the Python package, messages and roles, the system
  prompt, temperature and other settings, conversations, streaming,
  counting tokens, handling errors, and switching to a hosted provider.
- [03 — Four ways to add knowledge](chapters/03-four-ways-to-add-knowledge.md):
  the prompt, retrieval, tools, and fine-tuning side by side; what each
  costs; how they combine; and a first way to choose, with two worked
  examples.

### Part II: Knowledge in the prompt

- [04 — Putting knowledge in the prompt](chapters/04-knowledge-in-the-prompt.md):
  budgeting the context, preparing documents, system prompts, examples,
  and whole documents in the context; testing how long a prompt can be
  before your model overlooks details; prompt caching; and when the prompt
  is all you need.

### Part III: Retrieval-augmented generation

- [05 — How RAG works](chapters/05-how-rag-works.md): embeddings explained,
  a complete RAG system in about sixty lines, one question traced step by
  step, and keeping the index on disk.
- [06 — Preparing documents](chapters/06-preparing-documents.md): choosing
  sources, loading PDFs, Word files, and web pages; cleaning text;
  metadata; chunking by structure; and chunking different kinds of
  documents.
- [07 — Embeddings and vector databases](chapters/07-embeddings-and-vector-databases.md):
  choosing and testing an embedding model, similarity, vector databases
  and their indexes, Chroma and pgvector, filters, updates, and changing
  models safely.
- [08 — Better retrieval](chapters/08-better-retrieval.md): keyword search,
  hybrid search, reranking, rewriting the question, and finding out at
  which stage the right chunk was lost.
- [09 — Grounded answers](chapters/09-grounded-answers.md): prompts that keep
  the model to its sources, checked quotes and citations, admitting "I
  don't know", conditions and dates, and conversations with follow-up
  questions.
- [10 — Evaluating a RAG system](chapters/10-evaluating-rag.md): a test set,
  retrieval metrics and automatic tests, answer metrics, a model as judge,
  comparing runs, and telling real changes from noise.

### Part IV: Beyond retrieval

- [11 — Tools and live data](chapters/11-tools-and-live-data.md): function
  calling, writing tools a model can use, tools over databases and APIs, a
  safe calculator, agentic retrieval, testing tool choice, and MCP.
- [12 — Knowledge graphs](chapters/12-knowledge-graphs.md): entities and
  relations, building graphs from structured data and from text, answering
  along connections, keeping a graph current, and when a graph is worth
  it.
- [13 — Fine-tuning](chapters/13-fine-tuning.md): what fine-tuning changes
  and what it does not, preparing examples, training a LoRA adapter,
  evaluating the result against a prompt, and tuning retrieval models.

### Part V: In production

- [14 — Fresh, permitted, and safe](chapters/14-fresh-permitted-and-safe.md):
  keeping knowledge current, deleting it, showing each user only what they
  may see, personal data, instructions hidden in documents, and what to do
  when something goes wrong.
- [15 — Cost, speed, and monitoring](chapters/15-cost-speed-and-monitoring.md):
  where the time and money go, caching, capacity, streaming, logging,
  reports, and learning from users' feedback.

### Reference

- [16 — Choosing an approach](chapters/16-choosing-an-approach.md): the
  whole book as a decision guide, three worked examples, a plan in phases,
  checklists, and questions to ask when buying instead of building.
- [Glossary](glossary.md): the terms used in this book, in plain words.

## What this book does not cover

The book stays with one task: answering questions from your knowledge. It
does not cover training models from scratch, the mathematics inside them,
models that generate images or speech, or general-purpose agents that act
on their own over long tasks. Where a neighbouring topic matters, such as
offering tools to many applications through MCP, or building whole
applications around models, the book says so and points to the other
books on this site (Chapter 16).

## Three rules to remember

1. Put the knowledge where the model can see it: in its context, at the
   moment it answers.
2. Spend your effort on finding the right text. An answer can be no better
   than what the model was given.
3. Keep a set of test questions from the first day, and run it after every
   change.
