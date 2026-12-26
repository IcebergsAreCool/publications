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

## Four ways to brief a new colleague

Before the technical view, return to the new colleague from Chapter 01:
well read, quick, and knowing nothing about your company. There are four
ways you could prepare them to answer questions.

1. **Hand them a binder.** Everything they need, printed and in one
   place. They read it before each question. This works beautifully if the
   binder is thin. If it has three thousand pages, they spend all day
   reading and still miss things.
2. **Give them a librarian.** For each question, a librarian fetches the
   three or four pages that matter, and the colleague answers from those.
   The library can be enormous. Everything depends on the librarian
   fetching the right pages.
3. **Give them a phone.** For questions about live things — an order's
   status, a room booking, a stock level — they call the department that
   knows, and read out what they are told. The answer is always current,
   and the department decides what each caller may hear.
4. **Send them on a training course.** Weeks later they come back with new
   habits: they write in the house style, they know the usual ways of
   handling a complaint. They also come back with a hazy memory of a great
   many facts, some of them wrong, and no idea which page each came from.

These are the four approaches of this book, in the same order. Keep the
picture in mind; it predicts most of their strengths and weaknesses.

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

The code sketches in this section are not complete programs. They show the
shape of each approach in a few lines, so you can compare them; later
chapters turn each one into code you can run.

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

**What it is good at.** Questions that need several parts of the
knowledge at once ("compare the two parental leave options"), because all
parts are always present. Questions phrased in unexpected ways, because
there is no search that could misunderstand them. And speed of building:
you can have a working assistant in an afternoon.

**Where it struggles.** Every question carries the whole body of
knowledge, so cost and response time grow with its size, even for "thank
you". And beyond a certain length, models start to overlook details in
the middle of the text. Chapter 04 shows how to find that point for your
model and your documents.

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

**What it is good at.** Large collections of text: manuals, wikis, policy
libraries, support articles, research papers. Collections that change:
an edited page can be searchable minutes later. Answers that must show
where they came from, because each passage carries its source. And
permissions: the search can leave out documents a user may not see
(Chapter 14).

**Where it struggles.** Questions whose answer is spread over many
documents ("list every policy that mentions contractors"), because the
search hands over only a few passages. Questions whose words do not match
the documents' words, until you improve the search (Chapter 08). And
knowledge that is not text at all, such as numbers in a live database.

A *knowledge graph* is a variant of retrieval. It stores facts as entities
and the relations between them, such as "Anna — manages → Logistics team",
and retrieves along those relations. Where ordinary retrieval finds
passages that *sound like* the question, a graph can follow a chain of
facts: from Priya to her team, from her team to its manager, from the
manager to the approval rule. Chapter 12 covers when that helps, and when
it is more effort than it is worth.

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

Note who does what. The model never touches your database. It only *asks*
for a function to be run, by name and with arguments. Your code decides
whether to run it, runs it with the user's permissions, and decides what
to send back. That division is what makes tools safe enough to connect to
real systems.

**What it is good at.** Live data, personal data, and exact data: "how
many units are in stock?" has one right answer, and a database query gives
it, where a search through documents could only find an outdated mention.
Tools can also *do* things, such as booking a room or opening a ticket,
though this book focuses on looking things up.

**Where it struggles.** Each tool must be built, described, and secured,
one system at a time. A question may need several rounds of calling tools,
each one a full request to the model, which takes time. And small models
are less reliable at choosing the right tool and filling in its arguments
than large ones.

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

**What it is good at.** Teaching a model a task it will do thousands of
times in the same way: sorting support emails into categories, writing
replies in a particular structure, extracting fields from a kind of form.
Making a small, cheap model do such a narrow task as well as a much larger
one. Shortening prompts, because the instructions and examples that would
otherwise be repeated in every request are now built in.

**Where it struggles.** Everything the other three approaches do well:
fresh knowledge, citations, permissions, and correcting a single fact.
It also needs the most preparation: hundreds or thousands of good
examples, a way to measure the result, and a plan for training again when
the task changes.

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

### What the cost row means in numbers

"High if the prompt is long" becomes clearer with a rough example. Suppose
an assistant answers 1,000 questions a day, and each question and answer
together are about 300 tokens.

| Approach | Tokens per question | Tokens per day |
| --- | --- | --- |
| 30 pages in the prompt | About 20,000 | About 20 million |
| RAG, five passages of 300 tokens | About 2,000 | About 2 million |
| Tools, two rounds of calls | About 3,000, over three model requests | About 3 million |

These figures are illustrative, and your own will differ. The pattern is
what matters: sending everything costs about ten times as much per
question as sending what was found. Whether that matters depends on what
a token costs you. On your own computer, it costs time rather than money.
With a hosted model, it is real money, though *prompt caching* can cut the
cost of a long, unchanging prompt a great deal (Chapter 04). Chapter 15
shows how to measure where your tokens actually go.

## Questions to ask about your knowledge

The right approach depends far more on the knowledge than on the
technology. Before you choose, describe each kind of knowledge your
assistant needs, with these questions:

| Question | Why it matters |
| --- | --- |
| How much is there, in pages or tokens? | Decides whether it can go in the prompt at all |
| How often does it change, and how quickly must answers follow? | Daily changes rule out fine-tuning; minute-by-minute changes call for tools |
| Is it the same for everyone, or different per user? | Personal data needs tools, or retrieval filtered by user |
| Who may see which part? | Permissions are easy with tools, possible with RAG, impossible with fine-tuning |
| Must answers cite their source? | Rules out fine-tuning; favours RAG and tools |
| Is it prose, tables, or records in a database? | Prose suits retrieval; records suit tools; tables need care with both |
| Where does it live today, and who maintains it? | A knowledge system should read from the place people already keep up to date |
| How bad is a wrong answer? | A wrong lunch-menu answer is harmless; a wrong dosage or legal deadline is not, which calls for citations, evaluation, and a way to say "I don't know" |

Answering these takes an hour with the people who own the knowledge, and
often settles the choice before any code is written.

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

### A second example: a product support assistant

The mix changes with the domain. Consider a company that sells heating
systems and wants an assistant for its customers and installers:

| Knowledge | Size and change | Approach |
| --- | --- | --- |
| Tone and rules: polite, never give advice that needs a certified installer, always name the product model | Small, stable, about behaviour | Instructions in the system prompt |
| Installation and repair manuals for 60 product models | 9,000 pages; a few manuals revised each month | RAG, with the product model as a filter (Chapter 07) |
| Error codes and their meaning | 400 codes in a table; changes with new firmware | A tool that looks up a code exactly, because a search for "E42" in prose is unreliable |
| The customer's own devices, warranty dates, and service visits | Per customer, changes with each visit | A tool, as the logged-in customer |
| Which spare part fits which model and which firmware version | Thousands of compatibility facts | A database query as a tool; a knowledge graph if the rules get complicated |
| Writing service reports in the company's fixed format | Behaviour, many thousands of reports a year | Examples in the prompt; fine-tuning a small model if volume makes it worthwhile |

Notice the error codes. They look like documents, but questions about them
need an exact match, not a similar passage. A small tool that looks up the
code in a table is both simpler and more reliable than retrieval. Treat
"is this a search problem or a lookup problem?" as a separate question for
each kind of knowledge.

## Approaches combine

Real assistants almost never use one approach alone. A few combinations
come up again and again:

| Combination | How it works | Example |
| --- | --- | --- |
| Prompt and RAG | Core knowledge always in the system prompt; the rest retrieved per question | The ten main policies always present; the full wiki searched |
| RAG and tools | Search over documents is offered to the model as one tool among others | The model searches the manual, then looks up the customer's device |
| RAG and a knowledge graph | Passages and connected facts retrieved together | A passage about the approval rule, plus the chain "Priya → team → manager" |
| Fine-tuning and RAG | A tuned model for behaviour, with retrieval for the facts | A small model tuned to write service reports, given the right manual pages |

The third approach in particular has a way of swallowing the others.
Search is a tool too: instead of always searching before the model
answers, you can let the model decide when to search, with which words,
and whether to search again. Chapter 11 calls this *agentic retrieval* and
shows when it is worth the extra requests.

## Four misunderstandings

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

**"A bigger model will fix it."** When an assistant answers wrongly, the
first instinct is often to try a larger model. Sometimes that helps,
especially with reasoning across several passages. But most wrong answers
in knowledge systems come from the knowledge, not the model: the right
passage was never found, the document was out of date, or the text was
mangled when it was loaded. A larger model given the wrong passage gives a
more eloquent wrong answer. Find the cause first, as the next section
describes.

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

The causes in step 3 point to different fixes, which is why telling them
apart matters so much:

| Cause | How you recognise it | Where to look |
| --- | --- | --- |
| The knowledge is missing | The answer is not in any document you gave the system | Add the document, or tell the model to say "I don't know" (Chapters 04 and 09) |
| The knowledge was not found | The answer is in your documents, but not in what the model was given | Better preparation, embeddings, or search (Chapters 06 to 08) |
| The knowledge was misused | The right passage was in the context, and the answer still went wrong | Clearer instructions, citations, a stronger model (Chapter 09) |
| The knowledge was wrong | The model faithfully repeated an outdated or incorrect document | Fix the source, and keep the index fresh (Chapter 14) |

Logging exactly what the model was given for each question makes this
diagnosis possible. Without it, every wrong answer looks the same.

Each step up in complexity — from prompt to retrieval, from simple to hybrid
search, from retrieval to a graph or to fine-tuning — should be earned by a
failure you have seen and measured, not by a diagram in an article.

## Summary

- Prompt, retrieval, and tools put knowledge into the context for each
  question. Fine-tuning changes the model's parameters once.
- Put small, stable knowledge in the prompt; search large collections with
  RAG; look up live and personal data with tools; use fine-tuning for
  behaviour, not facts.
- Describe each kind of knowledge first: its size, how often it changes,
  who owns it, who may see it, and how bad a wrong answer would be.
- Decide per kind of knowledge. Most assistants combine several
  approaches, and exact lookups are often better served by a tool than by
  a search.
- Start with the simplest approach, test it with real questions, and add
  complexity only to fix failures you have seen. Find out whether a wrong
  answer came from missing, unfound, misused, or wrong knowledge before
  you change anything.
