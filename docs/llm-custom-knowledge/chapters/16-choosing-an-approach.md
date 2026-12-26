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
| Exact lookups in a table | Error codes, product specifications, tariffs | A tool that looks the item up, rather than a search | 11 |
| A narrow task done at scale, or a behaviour prompts cannot produce reliably | Classifying tickets with a small model; a strict output format | Fine-tuning, after trying prompts | 13 |

A simple inventory, filled in with the people who own the knowledge,
makes the sorting concrete. One row per kind of knowledge:

| Knowledge | Where it lives | Owner | Size | Changes | Same for all? | Kind | Approach |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Travel and expense policies | Wiki, HR space | HR | 40 pages | Twice a year | Yes | Small, stable | In the prompt |
| IT knowledge base | Ticket system | IT service desk | 3,000 articles | Daily | Mostly | Large collection | RAG |
| Remaining holiday days | HR system | HR | — | Per booking | No | Personal | Tool |
| … | | | | | | | |

The table takes an hour to fill in, and it often settles the design. It
also surfaces the questions that need an answer before any code is
written: who owns this, how do we learn about changes, and who may see
what.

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

"Good enough" deserves a decision before you start, not after. Agree with
the people who will rely on the assistant what a launch requires: for
example, nine in ten test questions answered correctly, no wrongly
answered unanswerable questions, and answers within five seconds. A
target written down in advance keeps the loop from running forever, and
keeps it from stopping too early because the demo looked good.

## Three examples

The guide is easier to apply after seeing it applied. Three short cases
follow, each from the first inventory to a first version.

### An HR assistant for 2,000 employees

**The knowledge.** Twenty policies, about 60 pages in total, changing a
few times a year; an FAQ the HR team maintains; and each employee's own
holiday balance and pending requests in the HR system.

**The sorting.** Behaviour: answer in the employee's language, cite the
policy, never give legal advice. The policies and FAQ: small and stable,
so in the prompt — at around 40,000 tokens, they fit comfortably in a
hosted model's window, and prompt caching makes the cost acceptable.
Holiday balances: personal and changing, so a read-only tool that runs as
the logged-in employee.

**The first version.** One system prompt with instructions, examples,
and all policies, ordered for caching (Chapter 04); one tool,
`get_my_holiday_balance`; a test set of 60 questions, written with the HR
team, a fifth of them unanswerable. No vector database, no reranker, no
fine-tuning.

**What would change the design.** If the policies grew to several
hundred pages, or test questions started failing because details were
overlooked, retrieval would replace the prompt for the policies. The
tool would stay as it is.

### A support assistant for a product company

**The knowledge.** Manuals for sixty products, 9,000 pages, a few revised
every month; 400 error codes in a table; each customer's devices and
warranty dates in the customer system.

**The sorting.** Manuals: a large collection, so RAG, filtered by product
where the product is known. Error codes: an exact lookup, so a tool, not
a search. Customer devices: personal, so a tool running as the logged-in
customer.

**The first version.** Structure-aware chunking with heading paths
(Chapter 06), hybrid search from the start because manuals are full of
model numbers and codes (Chapter 08), grounded answers with quotes
(Chapter 09), and the two tools. Search is offered as a third tool, so
the model can combine "look up the customer's device" with "search that
device's manual" (Chapter 11).

**What would change the design.** If test questions showed the right
manual page ranking just below the cut, a reranker. If the compatibility
of spare parts became a frequent topic, a tool over the parts database —
and only if its rules grew complicated, a knowledge graph.

### A research team's literature assistant

**The knowledge.** Four thousand research papers as PDFs, growing by a
few dozen a week; questions such as "which studies measured X under
condition Y?" and "what are the main open questions in this area?".

**The sorting.** Specific questions: a large collection, so RAG — with
careful PDF conversion, because papers have two columns, tables, and
formulas (Chapter 06). Questions about the whole collection: these need
summaries across many papers, not the top five chunks, so a separate,
summarising pipeline or a GraphRAG-style approach (Chapter 12), run
occasionally rather than for every question.

**The first version.** A conversion tool that handles columns and tables,
with a spot check of fifty papers; chunks with the paper's title, authors,
and year as context; hybrid search, because authors' names and technical
terms matter; citations to paper and page. The "whole collection"
questions are explicitly out of scope for the first version, and the
assistant says so when asked.

**What would change the design.** If whole-collection questions turned
out to be what users mostly want, the summarising pipeline would move to
the front — a much larger project, which is why it was deferred until the
need was measured.

## A sensible first version

Across most document-based assistants, a first version that is likely to
work well, without unnecessary parts, looks like this:

```mermaid
flowchart LR
    subgraph Indexing["Indexing, on every change"]
        S[Sources] --> CV[Convert to Markdown] --> CH[Chunk by structure,<br/>with heading paths<br/>and metadata] --> IX[(Index: vectors<br/>and keywords)]
    end
    subgraph Query["For each question"]
        Q[Question] --> SQ[Standalone question<br/>for follow-ups] --> H[Hybrid search,<br/>filtered by permissions]
        H --> A[Grounded answer<br/>with checked quotes]
        A --> L[Log]
    end
    IX --> H
```

Every box earns its place in almost every system: clean text, chunks
that make sense on their own, two kinds of search, a permission filter,
answers that show their sources, and a log. Everything else in this book
— reranking, query rewriting beyond follow-ups, contextual retrieval,
graphs, agentic retrieval, fine-tuning — is an improvement to add when
the test set shows a need for it.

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
| Generation: conditions | A rule is stated without its conditions | A rule to state conditions; test questions with conditions | 09 |
| Generation: abstention | Unanswerable questions get answers, or answerable ones are declined | An explicit "not answered" outcome; test both kinds | 09 |
| Generation: conflicts | Old and new sources mixed | Dates in source labels; a rule for conflicts; clean index | 09, 14 |
| Generation: arithmetic | Wrong totals or date calculations | Extract the numbers; calculate in code or with a tool | 09, 11 |
| Conversation | Follow-up questions fail | Standalone question rewriting | 09 |
| Tools | The wrong tool is called, or none | Clearer, fewer tool descriptions; tool-choice tests | 11 |
| Behaviour | Format or style inconsistent despite clear instructions | Examples in the prompt; then fine-tuning | 04, 13 |
| Speed | Answers take too long | Remove helper calls that do not earn their time; streaming; smaller models for helper steps | 15 |

## A plan in phases

Projects that follow the book's order of work tend to move through the
same phases. The durations below are rough and depend on the size of the
knowledge and the team; the order matters more than the weeks.

| Phase | What happens | Done when |
| --- | --- | --- |
| 1. Inventory and test set | Sort the knowledge into kinds with its owners; write 50 test questions with answers and sources | Each kind has an approach and an owner; the test set exists |
| 2. First version | Build the simplest approach for each kind; run the test set | A baseline score is recorded |
| 3. Improve | Read failures, fix one cause at a time, re-run | The agreed launch targets are met on the development set, and confirmed on the held-out set |
| 4. Production readiness | Sync, permissions, personal data, injection defences, logging, alerts, cost estimate | The checklists below are complete |
| 5. Pilot | A small group of real users, with feedback switched on | A few weeks of feedback read; failures added to the test set |
| 6. Launch and operate | Wider rollout; weekly reviews (Chapter 15) | Never; this phase continues |

The pilot is easy to skip and expensive to miss. Real users ask questions
in ways nobody on the team predicted, and a few weeks with twenty of them
improves the test set more than months of internal testing.

## Checklists

### Design

- [ ] Each kind of knowledge has an approach, with a reason.
- [ ] The authoritative source for each kind is known, with an owner.
- [ ] A test set exists: realistic questions, expected answers, sources,
      and about one in five unanswerable.
- [ ] Launch targets are agreed in advance: accuracy, abstention, speed.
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
- [ ] A rule for conflicting sources, and one for conditional rules.
- [ ] Sources are marked as data, not instructions.
- [ ] Arithmetic and dates are handled by code, not the model.

### Tools

- [ ] Identity and permissions come from the application, never from tool
      arguments.
- [ ] Arguments are validated; database queries use parameters.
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
- [ ] Nothing secret is in the system prompt.
- [ ] Licences of external content allow indexing and quoting.

### Operations

- [ ] Every request is logged with retrieved chunks, tokens, time per
      step, outcome, and versions, and the logs are protected.
- [ ] Alerts on errors, latency, and sync failures, including syncs that
      never ran.
- [ ] Cost per request is known, and multiplied by expected volume.
- [ ] Capacity is measured, and there is a plan for rate limits.
- [ ] Users can give feedback; failures become test questions.
- [ ] The test set runs on every change to document processing, prompts,
      models, or retrieval.
- [ ] A short plan exists for incidents: removing a document, clearing
      caches, finding who was affected.

## Building or buying

Many products now offer "chat with your documents" out of the box, from
office suites, wiki vendors, and specialised providers. For many
organisations, one of them is the right answer, at least to start. The
book's ideas still apply: they tell you what to ask before you choose.

| Ask | Because |
| --- | --- |
| Which sources can it connect to, and how does it learn about changes and deletions? | Freshness (Chapter 14) |
| Does it apply each source's permissions to every search, for every user? | The most common serious failure (Chapter 14) |
| Do answers cite their sources, at the level of a section or page? | Users must be able to check (Chapter 09) |
| Does it say "I don't know" when the sources do not answer? | Abstention (Chapter 09) |
| Can we run our own test set against it, and see what it retrieved? | Without that, you cannot measure it (Chapter 10) |
| Where are documents, embeddings, prompts, and logs stored and processed, and for how long? | Personal data and confidentiality (Chapter 14) |
| What can it do besides answering — links, tools, actions — and how is that controlled? | Prompt injection (Chapter 14) |
| What does it cost at our volume? | Cost grows with tokens and users (Chapter 15) |

A product that cannot answer the first two questions well is not ready
for restricted documents, however good its demo. A product that cannot
answer the fifth leaves you unable to tell whether it works for your
knowledge. Bring your test set to the evaluation; it is as useful for
choosing a product as for building one.

## Who you need

A knowledge assistant is not only an engineering project. The roles that
make the difference, whether or not they are different people:

| Role | Responsible for |
| --- | --- |
| Knowledge owners | The content of each source: what is authoritative, current, and correct; answers for the test set |
| A product owner | What the assistant is for, launch targets, and the weekly review |
| Engineering | Indexing, retrieval, prompts, tools, logging, and operations |
| Security and data protection | Permissions, personal data, provider terms, and incident handling |
| Users | Real questions, feedback, and the pilot |

The first row is the one most often missing. An assistant without
knowledge owners slowly fills with stale and contradictory answers, and
nobody feels responsible. Ask early who will own each source, and make
sure they see the declined questions and the negative feedback that
concern their topic.

## Common mistakes

| Mistake | Better |
| --- | --- |
| Fine-tuning a model on documents to teach it facts | RAG for facts; fine-tuning for behaviour |
| Starting with the most complex architecture from an article | The simplest approach, then measured improvements |
| Testing by hand with the questions that worked last time | A test set, run on every change |
| Judging the system by its answers alone | Look at what was retrieved first |
| Pure vector search over documents full of codes and names | Hybrid search |
| Searching a table of codes as if it were prose | A lookup tool |
| A similarity threshold copied from a tutorial | A fixed number of chunks, reranked |
| "Do not reveal confidential documents" in the system prompt | Permission filters in the search |
| Indexing everything "in case" | Authoritative, current sources only |
| Forgetting deletions | Sync deletions, from the index and from logs and caches |
| Trusting a model as judge without checking it | Compare its grades with your own first |
| Launching to everyone at once | A pilot with a small group, then wider rollout |
| No owner for the knowledge | A named owner per source, who sees the feedback |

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
