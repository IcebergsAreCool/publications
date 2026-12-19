# 16 — Choosing an approach

!!! abstract "In short"
    - This chapter condenses the book into a decision guide and a set of
      checklists, for planning a new system or reviewing one that exists.
    - Decide per kind of knowledge: behaviour, small and stable facts,
      large collections, connected facts, or live and personal data. Each
      has a natural approach.
    - Build in order: test set first, simplest approach next, then one
      improvement at a time, each justified by a measured failure.
    - Before launch, check freshness, permissions, personal data, prompt
      injection, cost, and monitoring.

## The decision guide

### Step 1: Sort your knowledge into kinds

List what the assistant must know, and sort each item into one of these
kinds. Most systems have several.

| Kind of knowledge | Examples | Natural approach | Chapter |
| --- | --- | --- | --- |
| How to behave: tone, format, rules of conduct | "Answer briefly, in the user's language, always cite sources" | Instructions and examples in the system prompt | 02, 04 |
| A small, stable body of facts | A product FAQ, a price list, ten core policies | In the prompt | 04 |
| A large or growing collection of documents | A wiki, manuals, a support knowledge base, research papers | RAG | 05–10 |
| Facts connected through shared entities | Organisation structures, system dependencies, contracts and parties | RAG plus a knowledge graph, or tools over the structured source | 12, 11 |
| Questions about a whole collection | "Main themes in this year's feedback" | Community summaries (GraphRAG-style), or a summarising pipeline | 12 |
| Live or personal data | Orders, stock levels, account balances, calendars | Tools | 11 |
| A narrow task done at scale, or a behaviour prompts cannot produce reliably | Classifying tickets with a small model; a strict output format | Fine-tuning, after trying prompts | 13 |

### Step 2: Check each choice against its limits

| Approach | Reconsider if… |
| --- | --- |
| In the prompt | The knowledge fills more than about half the usable context; answers overlook details that are in the prompt; it differs per user; cost or latency is too high even with caching |
| RAG | Questions need live data (→ tools); questions follow chains of facts (→ graph); users ask about the whole collection (→ summaries) |
| Tools | The data is really a set of documents (→ RAG); the model picks the wrong tools (→ fewer, clearer tools) |
| Knowledge graph | Single passages answer most questions; relations exist only in changing prose and extraction errors pile up |
| Fine-tuning | The goal is facts (→ RAG); a prompt with examples already works; you cannot assemble a few hundred clean examples |

### Step 3: Plan the order of work

```mermaid
flowchart TD
    A[Write 20–50 test questions<br/>with answers and sources] --> B[Build the simplest approach<br/>that could work]
    B --> C[Run the test set]
    C --> D{Good enough?}
    D -- yes --> E[Production checklist]
    D -- no --> F[Read the failures:<br/>retrieval, generation,<br/>or documents?]
    F --> G[Apply one fix<br/>for that cause]
    G --> C
```

## Which fix for which failure

When a test question fails, find out where, then choose the fix:

| Where it failed | Symptom | Fixes, cheapest first | Chapter |
| --- | --- | --- | --- |
| Documents | The answer is not in the collection, or is outdated or contradictory | Add or correct documents; remove duplicates and old versions | 06, 14 |
| Chunking | The right text is found but incomplete, or without its context | Structure-aware chunking; heading paths; contextual retrieval; parent sections | 06 |
| Retrieval: exact terms | Codes, names, numbers, jargon not found | Hybrid search | 08 |
| Retrieval: wording | Colloquial or vague questions miss | Query rewriting; multiple queries; a better embedding model | 08, 07 |
| Retrieval: ranking | The right chunk is in the top 20 but not the top 5 | Reranking | 08 |
| Retrieval: connections | Each fact is found alone, but not the chain | More chunks; a knowledge graph; a tool over the structured source | 12, 11 |
| Generation: ungrounded | The answer adds facts not in the sources | Stricter prompt; quotes with checks; a stronger model | 09 |
| Generation: abstention | Unanswerable questions get answers, or answerable ones are declined | An explicit "not answered" outcome; test both kinds | 09 |
| Generation: conflicts | Old and new sources mixed | Dates in source labels; a rule for conflicts; clean index | 09, 14 |
| Conversation | Follow-up questions fail | Standalone question rewriting | 09 |
| Behaviour | Format or style inconsistent despite clear instructions | Examples in the prompt; then fine-tuning | 04, 13 |

## Checklists

### Design

- [ ] Each kind of knowledge has an approach, with a reason.
- [ ] The authoritative source for each kind is known, with an owner.
- [ ] A test set exists: realistic questions, expected answers, sources,
      and about one in five unanswerable.
- [ ] The chat model, embedding model, and where each runs are chosen with
      privacy and cost in mind.

### Documents and indexing

- [ ] Only authoritative, current documents; no duplicates.
- [ ] Text extraction checked by eye, especially for PDFs.
- [ ] Every chunk carries source, location, section, dates, permissions,
      and a stable document ID.
- [ ] Chunks follow the document structure and carry their heading path.
- [ ] The index records which embedding model and settings built it.
- [ ] New, changed, *and deleted* documents are synced automatically.

### Retrieval

- [ ] Queries and documents use the embedding model's prefixes, if it has
      any.
- [ ] Hybrid search, if questions contain codes, names, or jargon.
- [ ] Reranking, if the right chunk often ranks just below the top.
- [ ] A fixed number of chunks rather than a similarity threshold.
- [ ] Follow-up questions are rewritten before searching.

### Answers

- [ ] Sources are numbered and labelled with title and date.
- [ ] The prompt allows and asks for "not in the sources".
- [ ] Answers include quotes; code checks that every quote appears in its
      source.
- [ ] A rule for conflicting sources.
- [ ] Sources are marked as data, not instructions.
- [ ] Arithmetic is done by code, not the model.

### Tools

- [ ] Identity and permissions come from the application, never from tool
      arguments.
- [ ] Reading and changing are separate tools; changes need the user's
      confirmation.
- [ ] Tool descriptions say when to use each tool and what it returns.
- [ ] A limit on the number of tool rounds.

### Security and data protection

- [ ] Every search is filtered by the user's permissions; missing
      permissions mean no access.
- [ ] Caches, histories, and logs cannot leak answers across permissions.
- [ ] Personal data is minimised, its path to providers is known, and it
      can be deleted everywhere.
- [ ] Untrusted links and images in answers are not rendered.
- [ ] External content is separated or marked; injection tests are in the
      test set.
- [ ] Licences of external content allow indexing and quoting.

### Operations

- [ ] Every request is logged with retrieved chunks, tokens, time per
      step, outcome, and versions, and the logs are protected.
- [ ] Alerts on errors, latency, and sync failures.
- [ ] Cost per request is known, and multiplied by expected volume.
- [ ] Users can give feedback; failures become test questions.
- [ ] The test set runs on every change to document processing, prompts,
      models, or retrieval.

## Common mistakes

| Mistake | Better |
| --- | --- |
| Fine-tuning a model on documents to teach it facts | RAG for facts; fine-tuning for behaviour |
| Starting with the most complex architecture from an article | The simplest approach, then measured improvements |
| Testing by hand with the questions that worked last time | A test set, run on every change |
| Judging the system by its answers alone | Look at what was retrieved first |
| Pure vector search over documents full of codes and names | Hybrid search |
| A similarity threshold copied from a tutorial | A fixed number of chunks, reranked |
| "Do not reveal confidential documents" in the system prompt | Permission filters in the search |
| Indexing everything "in case" | Authoritative, current sources only |
| Forgetting deletions | Sync deletions, from the index and from logs and caches |
| Trusting a model as judge without checking it | Compare its grades with your own first |

## Where to go from here

The fields this book covers change quickly. New models make long contexts
cheaper, small models more capable, and tools more reliable. The
approaches stay the same, because the underlying facts do: a model answers
from its parameters and its context; parameters are fixed and general;
the context is yours to fill, with every request.

For the next steps on topics this book only touches:

- [Designing MCP Servers](../../designing-mcp-servers/index.md): offering
  tools and knowledge to many AI applications through the Model Context
  Protocol.
- [AI-Ready Application Guide](../../ai-ready-application-guide/index.md):
  building whole applications around models — architecture, evaluation,
  security, and operations.
