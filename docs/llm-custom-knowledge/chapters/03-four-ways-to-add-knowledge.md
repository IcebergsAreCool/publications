# 03 — Four ways to add knowledge

!!! abstract "In short"
    - There are four main ways to give a model your knowledge: put it in
      the prompt, retrieve the relevant parts for each question (RAG), let
      the model call tools that look it up, or train it in by fine-tuning.
    - The first three put knowledge into the context at the moment of the
      question. Fine-tuning changes the model itself, once, before use.
    - Choose by the knowledge: how much there is, how often it changes,
      whether it belongs to a particular user, and whether answers must
      cite their source.
    - Start with the simplest approach that could work, measure it, and
      move on only when it fails. Most real systems combine two or three
      approaches.

A team wants an assistant that answers employees' questions. Somebody
suggests training a model on the company wiki. Somebody else has read that
modern models can read a million tokens, so why not send the whole wiki with
every question? A third person wants a vector database, because that is
what every tutorial uses.

Each of them is right for *some* knowledge, and wrong for some other. This
chapter puts the four approaches side by side, so that you can match each
kind of knowledge to the approach that suits it. The rest of the book then
explains each approach in depth.

## The four approaches in brief

Every approach answers one question: how does the right knowledge get in
front of the model when it answers?

```mermaid
flowchart TB
    subgraph A["1. In the prompt"]
        A1[All the knowledge] --> A2[Context]
    end
    subgraph B["2. Retrieval (RAG)"]
        B0[Question] --> B1[Search]
        B1 --> B2[Relevant parts] --> B3[Context]
    end
    subgraph C["3. Tools"]
        C0[Model] -- "asks: get_order(4711)" --> C1[Your system]
        C1 -- result --> C2[Context]
    end
    subgraph D["4. Fine-tuning"]
        D1[Examples] --> D2[Training] --> D3[Changed model]
    end
```

### 1. Knowledge in the prompt

You put all the knowledge into the system prompt, with every request. You
saw this in Chapter 02 with the holiday policy.

```python
messages = [
    {"role": "system", "content": INSTRUCTIONS + ALL_OF_THE_KNOWLEDGE},
    {"role": "user", "content": question},
]
```

It is the simplest approach and, where it fits, the most reliable: the
model sees everything, so it cannot miss anything because a search failed.
It fits when the knowledge is small enough to send every time — a few
pages, perhaps a few hundred — and changes rarely. Chapter 04 covers it.

### 2. Retrieval-augmented generation (RAG)

When the knowledge is too large to send every time, you search it for each
question and send only what you found. This is *retrieval-augmented
generation*, usually shortened to *RAG*: the generation of the answer is
augmented (improved) by retrieval (searching).

```python
passages = search(knowledge_base, question, top=5)
messages = [
    {"role": "system", "content": INSTRUCTIONS + "\n\n".join(passages)},
    {"role": "user", "content": question},
]
```

The knowledge base can hold millions of documents, and you can add or
remove a document at any time without touching the model. Because you know
which passages the model was given, the answer can cite them. The price is
the search: if it does not find the right passage, the model cannot use it.
Part III, Chapters 05 to 10, covers RAG.

A *knowledge graph* is a variant of retrieval. It stores facts as entities
and the relations between them, such as "Anna — manages → Logistics team",
and retrieves along those relations. Chapter 12 covers when that helps.

### 3. Tools

Some knowledge is not in documents at all. It lives in systems: the order
database, the stock level in the warehouse, the user's calendar. It changes
every minute, and often each user may see only their own part.

For such knowledge, you give the model *tools*: functions it may ask your
code to run. The model reads the question, decides it needs an order's
status, and replies with a request: "call `get_order` with number 4711".
Your code runs the function, checks permissions, and sends the result back
into the context. Then the model answers.

```python
tools = [get_order_tool, find_product_tool]
reply = model(messages, tools=tools)       # "please call get_order(4711)"
result = get_order(4711, user=current_user) # your code runs it
messages += [reply, tool_result(result)]   # result goes into the context
answer = model(messages, tools=tools)
```

The knowledge is always current, because it is looked up at the moment of
the question, from the system that owns it. Chapter 11 covers tools,
including search itself as a tool, and the Model Context Protocol (MCP),
a standard for offering tools to many AI applications at once.

### 4. Fine-tuning

*Fine-tuning* continues the model's training on your own examples, so that
its parameters change. You do it once, before use, and then use the
changed model like any other.

```python
examples = [
    {"messages": [{"role": "user", "content": "..."},
                  {"role": "assistant", "content": "... the answer we want ..."}]},
    # hundreds or thousands more
]
tuned_model = train(base_model, examples)
```

Fine-tuning is very good at changing *behaviour*: a tone of voice, a strict
output format, a classification task, the habits of a particular kind of
writing. It is poor at adding *facts*. A fine-tuned model may still mix up
or invent facts it was trained on, it cannot cite where they came from,
it cannot forget one when it changes, and it needs training again for every
update. Chapter 13 explains why, and what fine-tuning is good for.

## Side by side

| | In the prompt | RAG | Tools | Fine-tuning |
| --- | --- | --- | --- | --- |
| Where the knowledge goes | Context | Context | Context | Parameters |
| How much knowledge | Small: up to a few hundred pages | Practically unlimited | Unlimited; it stays in your systems | Large, but learned unevenly |
| How fresh | As fresh as the text you send | As fresh as the index; minutes to days | Live | As old as the last training run |
| Per user and permissions | Hard: send different text per user | Possible: filter the search by what the user may see | Natural: the tool runs as the user | Not possible: every user gets the same model |
| Citations | Possible | Natural: you know what the model was given | Natural: you know which tool returned what | Not possible |
| Setup effort | Minutes | Days to weeks for a good system | Days, per system you connect | Weeks: data, training, evaluation |
| Cost per question | High if the prompt is long; caching helps | Moderate | Moderate; several model calls per question | Low, if the tuned model is small |
| Main way it fails | Too much text; the model overlooks a detail | The search misses the right passage | The model calls the wrong tool or misreads the result | The model invents or confuses learned facts |
| Chapters | 04 | 05–10, 12 | 11 | 13 |

## Choosing

Choose per *kind of knowledge*, not per project. A single assistant often
needs several kinds. Four questions about each kind lead to an approach:

```mermaid
flowchart TD
    S([A kind of knowledge]) --> Q1{"Is it about<br/>behaviour or format,<br/>not facts?"}
    Q1 -- yes --> P1["Instructions and examples<br/>in the prompt first;<br/>fine-tuning if that is not enough"]
    Q1 -- no --> Q2{"Does it change<br/>by the minute, or<br/>belong to one user?"}
    Q2 -- yes --> T[Tools]
    Q2 -- no --> Q3{"Does it fit easily<br/>in the context,<br/>with room to spare?"}
    Q3 -- yes --> P[In the prompt]
    Q3 -- no --> Q4{"Do the questions<br/>follow connections<br/>between many facts?"}
    Q4 -- no --> R[RAG]
    Q4 -- yes --> G["RAG, plus a<br/>knowledge graph"]
```

Here is how this works out for the assistant from the beginning of the
chapter:

| Knowledge | Size and change | Approach |
| --- | --- | --- |
| How to answer: friendly, brief, always in the employee's language, link the source | Small, stable, about behaviour | Instructions in the system prompt |
| The ten most important policies | About 30 pages, change twice a year | In the prompt |
| The full wiki | 40,000 pages, edited every day | RAG |
| The employee's remaining holiday days | Changes per booking, private to each employee | A tool that asks the HR system, as the employee |
| Who is responsible for what, across departments and projects | Many connected facts | Possibly a knowledge graph, if RAG answers these questions poorly |

None of these needs fine-tuning. That is typical. Fine-tuning becomes
worth considering when you need a behaviour the prompt cannot produce
reliably, or when you want a small, cheap model to do one narrow task as
well as a large one.

## Three misunderstandings

**"We will train the model on our documents."** This is usually the first
idea, and usually the wrong one for facts. It is expensive, slow to update,
cannot cite sources, cannot respect permissions, and still hallucinates.
RAG does all of these things better. Fine-tune for behaviour, not facts.

**"Context windows are huge now, so retrieval is obsolete."** Large windows
make the prompt approach work for much more knowledge than before, and that
is a real change: always ask first whether everything simply fits. But a
full context is slow and costly to send with every question, and models
overlook details in very long contexts more often than in short ones
(Chapter 04). For large or growing collections, retrieval remains the better
tool, and the two approaches combine well: retrieve generously, then let a
long-context model read it all.

**"RAG means a vector database."** RAG means *search, then answer from what
you found*. The search can be a vector database, a keyword search engine
you already run, a SQL query, or a combination (Chapter 08). Pick the
search that finds the right passages for your questions, not the one in the
tutorial.

## Start simple, then measure

There is a reliable order of work for any kind of knowledge:

1. Write down twenty real questions, with the answers you expect and where
   each answer can be found. These become your test set (Chapter 10).
2. Try the simplest approach that could work. If the knowledge fits in
   the prompt, start there.
3. Run your questions. Look at every wrong answer and find out *why* it was
   wrong: missing knowledge, wrong knowledge found, or the model misusing
   correct knowledge.
4. Fix that cause, with the technique from this book that addresses it, and
   run the questions again.

Each step up in complexity — from prompt to retrieval, from simple to hybrid
search, from retrieval to a graph or to fine-tuning — should be earned by a
failure you have seen and measured, not by a diagram in an article.

## Summary

- Prompt, retrieval, and tools put knowledge into the context for each
  question. Fine-tuning changes the model's parameters once.
- Put small, stable knowledge in the prompt; search large collections with
  RAG; look up live and personal data with tools; use fine-tuning for
  behaviour, not facts.
- Decide per kind of knowledge. Most assistants combine several approaches.
- Start with the simplest approach, test it with real questions, and add
  complexity only to fix failures you have seen.
