# 01 — What a language model knows

!!! abstract "In short"
    - A language model writes text one small piece at a time, each time
      choosing a likely next piece. Everything it knows, it learned from the
      text it was trained on.
    - Training ends on a fixed date, the *knowledge cutoff*. The model knows
      nothing that happened later, and nothing that was never in its
      training text, such as your company's documents.
    - When a model does not know something, it often writes a fluent,
      confident, wrong answer. This is called a *hallucination*.
    - Each request also carries a *context*: the text you send with it. The
      model reads it in full, every time, and answers from it. This is where
      your knowledge can go.

Imagine a new colleague who has read every public web page, book, and
manual up to last year, and remembers most of it. They can explain tax law,
write a poem, and fix a spreadsheet formula. On their first day, you ask
them: "How many days of holiday do I have left?"

They cannot know. They have never seen your company's holiday policy, and
they have no access to the HR system. A careful colleague would say so. A
language model, unless it is told otherwise, may instead tell you that "most
employees receive 25 days per year", because that sentence looks like a
good answer to a question like yours.

This chapter explains why: what a language model is, where its knowledge
comes from, where that knowledge ends, and the one place where you can hand
it new knowledge at any time.

## A machine that continues text

A *large language model* (LLM) is a program that takes text and continues
it. Give it "The capital of France is", and it continues with " Paris". Give
it a question, and it continues with an answer.

It does this one small piece at a time. These pieces are called *tokens*.
A token is often a whole common word, sometimes part of a rarer word, and
sometimes a single character or punctuation mark:

| Text | Possible tokens |
| --- | --- |
| `The capital of France` | `The` · ` capital` · ` of` · ` France` |
| `Reimbursement` | `Re` · `imb` · `urse` · `ment` |
| `2026-12-19` | `202` · `6` · `-` · `12` · `-` · `19` |

How exactly text is split depends on the model. As a rule of thumb, one
token is about three quarters of an English word, so 1,000 tokens are about
750 words. Other languages, and code, often need more tokens for the same
amount of text. Tokens matter because nearly everything about a model is
measured in them: how much text it can read at once, how fast it writes, and
what a hosted model costs.

To continue a text, the model looks at all the tokens so far and computes,
for every token it knows, how likely that token is to come next. Then it
picks one, adds it to the text, and repeats. An answer of 200 tokens takes
200 of these steps.

```mermaid
flowchart LR
    T["The capital of France is"] --> M[Model]
    M --> P["Paris: 92%<br/>a: 3%<br/>the: 2%<br/>…"]
    P --> C["choose: Paris"]
    C --> T2["The capital of France is Paris"]
    T2 -. next step .-> M
```

That is the whole mechanism. There is no database of facts inside, no
lookup, and no step where the model checks whether its answer is true. It
writes what is *likely*, given everything it has seen.

## Where the knowledge comes from

How does the model know that "Paris" is likely? It learned it in
*training*.

A model is, at heart, a very large mathematical function with billions of
adjustable numbers, called *parameters* or *weights*. Training shows the
model enormous amounts of text, asks it to predict each next token, and
nudges the parameters a tiny bit towards the right answer each time. After
trillions of tokens of practice, the parameters encode a great deal about
language and about the world: facts, how arguments are built, how code
works, how a polite email sounds.

Training happens in stages:

| Stage | What the model reads | What it learns |
| --- | --- | --- |
| Pre-training | A huge collection of public text: web pages, books, articles, code | Language, facts, and reasoning patterns; it can now continue any text |
| Post-training (instruction tuning) | Many example conversations, written or rated by people, and feedback on its answers | To follow instructions, answer questions, refuse harmful requests, and behave like an assistant |

Both stages end before the model is released. After that, its parameters
stay fixed. When you use a model, it does not learn from your conversation,
and it does not remember it the next time. (Some chat applications store
notes about you and show them to the model again later. That is the
application at work, using the method this book is about, not the model
learning.)

!!! info "Knowledge is stored, but not like in a database"
    You cannot point to the parameters that hold "Paris is the capital of
    France". The knowledge is spread across billions of numbers, mixed with
    everything else the model learned. This is why you cannot simply edit
    a fact inside a model, or delete one, and why adding facts by further
    training is harder than it sounds (Chapter 13).

## Where the knowledge ends

What the model learned in training has three limits.

**It stops at a date.** The training text was collected up to some point,
called the *knowledge cutoff*. Anything that happened later — a new law, a
new product version, last week's price change — the model does not know.
Model providers usually publish the cutoff date of each model.

**It covers only public text.** Your company's handbook, your customer
database, your internal wiki, your emails, and your own notes were never in
the training text. To the model, they do not exist.

**It is uneven.** Facts that appear in thousands of documents, such as
the capital of France, are learned well. Facts that appear once or twice,
such as the opening hours of a small museum, are learned poorly or not at
all. The model has no way to tell you which kind a fact was.

| Kind of knowledge | Example | Does the model know it? |
| --- | --- | --- |
| Common public knowledge | How photosynthesis works | Yes, usually reliably |
| Rare public knowledge | The founding year of a small local company | Perhaps, perhaps wrongly |
| Recent public knowledge | A law passed after the cutoff | No |
| Private knowledge | Your company's travel expense policy | No |
| Changing knowledge | Today's stock level of an item | No, and it could not: it changes every hour |
| Personal knowledge | The user's own open orders | No |

The last four rows are what this book is about.

## Why a model makes things up

Ask a model about something it does not know, and you would hope for "I
don't know". Often you get a confident, detailed, plausible, wrong answer
instead: a policy that does not exist, a quote nobody said, a book with an
invented title and author. This is called a *hallucination*.

It follows directly from how the model works. It continues text with what
is likely. A question about your holiday policy looks like many questions
about holiday policies it saw in training, and those were followed by
answers with numbers in them. So it writes an answer with a number in it.
Nothing in the mechanism separates "likely to follow" from "true".

Post-training teaches models to admit uncertainty more often, and newer
models hallucinate less than older ones. But no model is free of it, and
it is most likely in exactly the cases this book cares about: rare,
recent, private, or specific facts.

The most effective cure is not a better model. It is to give the model the
facts, and tell it to answer only from them.

## The second place: the context

Everything so far is about what the model learned before you ever used it.
There is a second source of knowledge, and it is the one you control.

Every time you send a request to a model, you send text with it: your
question, any instructions, and the conversation so far. All of this is the
model's *context*. Before it writes the first token of its answer, the
model reads the whole context. Each token it then writes is chosen with the
entire context in view.

The context works as the model's short-term working memory:

| | Parameters | Context |
| --- | --- | --- |
| What it holds | What the model learned in training | The text sent with this one request |
| Who decides what goes in | The model's maker | You, with every request |
| When it changes | Only with new training | With every request |
| How much it holds | A compressed impression of trillions of tokens | Up to the model's *context window*: from a few thousand tokens to a million or more |
| How reliable it is | Good for common facts, weak for rare ones | Very good: the model can quote and use what it has just read |
| What happens after the answer | Stays the same | Forgotten; the next request starts empty |

Put your holiday policy in the context, ask the same question again, and
the model answers correctly, because the answer is right there in front of
it. Models are very good at reading a text they were just given and
answering from it. That skill is the foundation of almost everything in
this book.

The *context window* is the largest context a model can handle, in tokens.
It includes everything: instructions, documents, conversation, and the
answer being written. Context windows have grown quickly. Many current
models handle a few hundred thousand tokens; some handle a million or more;
small models running on a laptop often handle less in practice, because
memory runs out first. A long novel is about 150,000 tokens. Chapter 04
shows that a large window does not mean you should fill it.

## What "adding knowledge" means

You now have the two places where a model can get knowledge from, and the
problem: your knowledge is in neither.

So every approach in this book does one of two things:

1. **It puts your knowledge into the context**, at the moment the model
   answers. You can paste all of it in (Chapter 04), search for the parts
   that matter to the question and paste only those (Chapters 05 to 10), or
   let the model ask a live system for them (Chapter 11).
2. **It changes the parameters**, by training the model further on your
   own examples (Chapter 13).

Chapter 03 compares these approaches side by side. Before that, Chapter 02
gets you to the point where you can send a model a request from your own
code, and see the context and the tokens for yourself.

## Summary

- A language model continues text one token at a time, choosing likely
  tokens. It has no fact lookup and no built-in check for truth.
- Its knowledge comes from training, which ends at the knowledge cutoff
  and covers only public text, unevenly.
- When it lacks knowledge, it often hallucinates: it writes a fluent,
  confident, wrong answer.
- The context — the text you send with each request — is read in full every
  time, and the model answers well from it. This is the main way to give a
  model your knowledge.
- The other way is to change the model's parameters by further training,
  which Chapter 13 covers, along with why it is rarely the best way to add
  facts.
