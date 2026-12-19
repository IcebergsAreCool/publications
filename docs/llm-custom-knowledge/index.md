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
| Reranking | A cross-encoder from `sentence-transformers` | Hosted reranking services |
| Knowledge graph | NetworkX | A graph database such as Neo4j |
| Fine-tuning | Hugging Face TRL and PEFT (LoRA) | A provider's fine-tuning service |
| Evaluation | A small harness written in the chapter | Ragas and other evaluation libraries |

!!! note "Models change quickly"
    New models appear every month, and model names in Ollama's library
    change with them. When this book names a model, it means "a small,
    capable model of this kind". If a name no longer exists, pick a current
    model with the same tags from the
    [Ollama library](https://ollama.com/library) and change one line.

## Who should read what

| If you are… | Start with |
| --- | --- |
| New to language models | Part I, in order |
| Able to call a model already, and wondering which approach to use | Chapter 03, then the reference chapter 16 |
| Building a question-answering system over documents | Part III, in order |
| Connecting a model to live data, such as orders or tickets | Chapters 03 and 11 |
| Thinking about fine-tuning | Chapter 13, before anything else |
| Taking a system to production | Part V |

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
  tokens, training, and the knowledge cutoff; why a model invents answers;
  the context window; and the gap between public knowledge and yours.
- [02 — Your first call to a model](chapters/02-your-first-model-call.md):
  installing Ollama and the Python package, messages and roles, the system
  prompt, temperature, counting tokens, and switching to a hosted provider.
- [03 — Four ways to add knowledge](chapters/03-four-ways-to-add-knowledge.md):
  the prompt, retrieval, tools, and fine-tuning side by side; what each
  costs; and a first way to choose.

### Part II: Knowledge in the prompt

- [04 — Putting knowledge in the prompt](chapters/04-knowledge-in-the-prompt.md):
  system prompts, examples, and whole documents in the context; how long a
  prompt can be before quality drops; prompt caching; and when the prompt is
  all you need.

### Part III: Retrieval-augmented generation

- [05 — How RAG works](chapters/05-how-rag-works.md): embeddings explained,
  and a complete RAG system in about sixty lines.
- [06 — Preparing documents](chapters/06-preparing-documents.md): loading
  PDFs, web pages, and Markdown; cleaning text; metadata; and chunking.
- [07 — Embeddings and vector databases](chapters/07-embeddings-and-vector-databases.md):
  choosing an embedding model, similarity, vector databases and their
  indexes, filters, and updates.
- [08 — Better retrieval](chapters/08-better-retrieval.md): keyword search,
  hybrid search, reranking, and rewriting the question.
- [09 — Grounded answers](chapters/09-grounded-answers.md): prompts that keep
  the model to its sources, citations, admitting "I don't know", and
  conversations with follow-up questions.
- [10 — Evaluating a RAG system](chapters/10-evaluating-rag.md): a test set,
  retrieval metrics, answer metrics, a model as judge, and tests that catch
  regressions.

### Part IV: Beyond retrieval

- [11 — Tools and live data](chapters/11-tools-and-live-data.md): function
  calling, tools over databases and APIs, agentic retrieval, and MCP.
- [12 — Knowledge graphs](chapters/12-knowledge-graphs.md): entities and
  relations, extracting them with a model, answering along connections, and
  when a graph is worth it.
- [13 — Fine-tuning](chapters/13-fine-tuning.md): what fine-tuning changes
  and what it does not, preparing examples, training a LoRA adapter, and
  checking the result.

### Part V: In production

- [14 — Fresh, permitted, and safe](chapters/14-fresh-permitted-and-safe.md):
  keeping knowledge current, deleting it, showing each user only what they
  may see, personal data, and instructions hidden in documents.
- [15 — Cost, speed, and monitoring](chapters/15-cost-speed-and-monitoring.md):
  where the time and money go, caching, streaming, logging, and learning
  from users' feedback.

### Reference

- [16 — Choosing an approach](chapters/16-choosing-an-approach.md): the
  whole book as a decision guide and a checklist.
- [Glossary](glossary.md): the terms used in this book, in plain words.

## Three rules to remember

1. Put the knowledge where the model can see it: in its context, at the
   moment it answers.
2. Spend your effort on finding the right text. An answer can be no better
   than what the model was given.
3. Keep a set of test questions from the first day, and run it after every
   change.
