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

Now imagine you hand the same colleague a printout of the holiday policy
and a page from the HR system showing how many days you have taken. They
read both and give you the right number in seconds. Nothing about the
colleague changed. What changed is what was on the desk in front of them.

That small story holds the whole book. A language model knows a great deal,
but not the things that matter most to you. You cannot easily change what
it knows. You can change what is on its desk.

This chapter explains why: what a language model is, where its knowledge
comes from, where that knowledge ends, and the one place where you can hand
it new knowledge at any time. You need no mathematics to follow it, and you
need no code yet; that starts in Chapter 02.

## A machine that continues text

A *large language model* (LLM) is a program that takes text and continues
it. Give it "The capital of France is", and it continues with " Paris". Give
it a question, and it continues with an answer.

The word *large* refers to the size of the model, measured in the numbers
it is built from (more on those below), and to the amount of text it was
trained on. *Language model* is an older term: any program that can say how
likely a piece of text is. A spelling checker that suggests the next word on
a phone keyboard is a tiny language model. An LLM is the same idea, scaled
up so far that it can write whole essays, answer questions, and follow
instructions.

It does this one small piece at a time. These pieces are called *tokens*.
A token is often a whole common word, sometimes part of a rarer word, and
sometimes a single character or punctuation mark:

| Text | Possible tokens |
| --- | --- |
| `The capital of France` | `The` · ` capital` · ` of` · ` France` |
| `Reimbursement` | `Re` · `imb` · `urse` · `ment` |
| `2026-12-19` | `202` · `6` · `-` · `12` · `-` · `19` |

How exactly text is split depends on the model. Each model comes with its
own *tokenizer*: a fixed list of tokens, often between 30,000 and 250,000
of them, and rules for cutting any text into pieces from that list. Common
words get their own token. Rare words, names, and numbers are assembled
from smaller pieces. Note the spaces in the table: a token usually carries
the space in front of a word with it, so ` capital` and `capital` are two
different tokens.

As a rule of thumb, one token is about three quarters of an English word,
so 1,000 tokens are about 750 words. Other languages, and code, often need
more tokens for the same amount of text. Tokens matter because nearly
everything about a model is measured in them: how much text it can read at
once, how fast it writes, and what a hosted model costs.

| Amount of text | Roughly, in tokens |
| --- | --- |
| A short question | 10 to 30 |
| A one-page email | 300 to 500 |
| A ten-page policy document | 5,000 to 7,000 |
| A 300-page book | 100,000 to 150,000 |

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

The model does not always pick the most likely token. If it did, it would
give the same answer to the same question every time, and its writing
would often sound flat and repetitive. Instead, it usually draws a token at
random, weighted by the likelihoods: "Paris" nine times out of ten here,
and occasionally something else. A setting called *temperature* controls how
adventurous that draw is. Chapter 02 shows how to change it, and why
knowledge systems usually keep it low.

That is the whole mechanism. There is no database of facts inside, no
lookup, and no step where the model checks whether its answer is true. It
writes what is *likely*, given everything it has seen.

!!! tip "A useful way to think about it"
    When you read a model's answer, read it as "the text that most
    plausibly follows this request", not as "the result of looking
    something up". Most of the time, the plausible text is also the true
    text. The cases where the two differ are the subject of this book.

### How a question becomes an answer

A chat assistant hides this mechanism behind a friendly interface, but it
is still there. When you type a question into a chat window, the
application wraps it in a text that looks roughly like this before it
reaches the model:

```text
<system>You are a helpful assistant.</system>
<user>What is the capital of France?</user>
<assistant>
```

The model's job is to continue that text. The most likely continuation of
an unfinished assistant turn is an assistant's answer, so that is what it
writes: "The capital of France is Paris." It then writes a special token
that means "end of turn", and the application stops asking it for more.

The exact markers differ from model to model, and you rarely see them. The
point is that a "conversation" with a model is one long text that keeps
growing, and the model continues it one token at a time. Chapter 02 shows
how your code builds that text out of *messages*.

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

A simple picture helps. Early in training, the model's guesses are random.
It sees "The capital of France is" and gives "Paris" the same tiny chance
as "banana". Training compares the guess with the token that actually came
next in the text, works out which way each parameter would have to move to
make "Paris" a little more likely, and moves every parameter a very small
step in that direction. Then it does the same for the next token, and the
next, trillions of times. No one ever writes a rule saying "Paris is the
capital of France". The model ends up behaving as if it knew the rule,
because that was the best way to predict the text.

The same pressure teaches it much more than facts. To predict the next
token of a legal contract, it helps to know how contracts are structured.
To predict the next line of a Python program, it helps to know what the
program is doing. To predict the next sentence of an argument, it helps to
follow the argument. This is why a model trained only to continue text can
summarise, translate, reason, and write code.

Training happens in stages:

| Stage | What the model reads | What it learns |
| --- | --- | --- |
| Pre-training | A huge collection of public text: web pages, books, articles, code | Language, facts, and reasoning patterns; it can now continue any text |
| Post-training (instruction tuning) | Many example conversations, written or rated by people, and feedback on its answers | To follow instructions, answer questions, refuse harmful requests, and behave like an assistant |

Pre-training is by far the larger stage. It takes weeks or months on
thousands of specialised chips and costs millions, often far more. Its
result, sometimes called a *base model*, is good at continuing text but
not at conversation: ask it a question, and it may continue with three more
questions, because that is what a list of questions on a web page looks
like.

Post-training turns the base model into an assistant. It is much smaller
and cheaper, and it shapes *behaviour* rather than knowledge: answering
the question that was asked, following the format that was requested,
declining harmful requests, and saying "I am not sure" more often. Keep
that distinction in mind. Chapter 13 shows that fine-tuning, the training
you can do yourself, works like a small extra round of post-training, and
inherits the same strength: it is good at shaping behaviour and poor at
adding facts.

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

### Model size

Models are described by the number of their parameters, written with a
"B" for billion: a 4B model has about four billion parameters, a 70B model
about seventy billion. The largest hosted models are thought to have
hundreds of billions or more, though most providers do not publish the
figure.

More parameters can hold more knowledge and more skill, so larger models
generally know more rare facts, follow complicated instructions better,
and make fewer mistakes in reasoning. They also need more memory, run more
slowly, and cost more. A 4B model runs on an ordinary laptop. A 70B model
needs a powerful workstation or a server.

| Size | Where it runs | Good at |
| --- | --- | --- |
| 1B to 4B | A laptop, even without a dedicated graphics card | Reading a given text and answering from it, short summaries, simple tool calls |
| 7B to 30B | A desktop with a good graphics card, or a small server | All of the above, more reliably; longer and more careful answers |
| 70B and larger, hosted models | Servers with several graphics cards, or a provider's cloud | Hard reasoning, long documents, subtle instructions, rare knowledge |

Here is the good news for this book. The skill that matters most for
answering from your knowledge is reading a given text carefully and
answering from it. Small models are surprisingly good at that, because the
knowledge does not have to be inside them. That is why the samples in this
book run on a 4B model on your own computer. Where a larger model makes a
real difference, the chapter says so.

## Where the knowledge ends

What the model learned in training has three limits.

**It stops at a date.** The training text was collected up to some point,
called the *knowledge cutoff*. Anything that happened later — a new law, a
new product version, last week's price change — the model does not know.
Model providers usually publish the cutoff date of each model. A model is
often released several months after its cutoff and then used for a year
or two, so the gap between what it knows and what is true grows every day
it is in use.

A model also tends to be vague about its own cutoff. It saw only a little
text about the last months before the cutoff, because the web had not
written much about them yet. So it knows the final months poorly, and may
believe its knowledge ends earlier, or later, than it really does. Do not
ask a model what its cutoff is; look it up in the provider's
documentation.

**It covers only public text.** Your company's handbook, your customer
database, your internal wiki, your emails, and your own notes were never in
the training text. To the model, they do not exist. Even public text is
filtered: training collections leave out much of the web, such as pages
behind logins, low-quality pages, and sites that ask not to be collected.

**It is uneven.** Facts that appear in thousands of documents, such as
the capital of France, are learned well. Facts that appear once or twice,
such as the opening hours of a small museum, are learned poorly or not at
all. The model has no way to tell you which kind a fact was. It also learns
what most texts *say*, which is not always what is true: a common
misconception that appears in many places can be learned more firmly than
a correction that appears in a few.

| Kind of knowledge | Example | Does the model know it? |
| --- | --- | --- |
| Common public knowledge | How photosynthesis works | Yes, usually reliably |
| Rare public knowledge | The founding year of a small local company | Perhaps, perhaps wrongly |
| Recent public knowledge | A law passed after the cutoff | No |
| Private knowledge | Your company's travel expense policy | No |
| Changing knowledge | Today's stock level of an item | No, and it could not: it changes every hour |
| Personal knowledge | The user's own open orders | No |

The last four rows are what this book is about. Notice that they are
different problems. Recent and private knowledge is missing but stable: a
policy, once written, stays the same for months. Changing and personal
knowledge is different for every moment or every user, so no amount of
training could ever capture it. Chapter 03 shows that these differences
decide which approach fits.

### Your knowledge is not like the web

There is one more reason a model struggles with company knowledge, even
when the general topic is familiar. Your knowledge is full of *local
meaning*. At a company called Fernhill, "the portal" means one particular
internal website, "level 2" means a particular support team, and "the
spring release" means version 4.2 of a particular product. A model trained
on the public web knows thousands of portals and releases, and none of
yours.

Local meaning also includes local rules that contradict general ones. The
web says that hotel bookings are usually reimbursed up to a city-based
rate; your policy may say a flat 150 euros a night, everywhere. A model
that "knows" the general rule is more dangerous than one that knows
nothing, because its wrong answer sounds so reasonable. This is the second
reason to give the model your text rather than trust its memory: your text
defines your terms and your rules.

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

Hallucinations come in several kinds, and it helps to recognise them:

| Kind | Example | Why it happens |
| --- | --- | --- |
| Invented fact | "Fernhill employees get 25 days of holiday." | The question asks for a number; a typical number is likely |
| Invented source | A plausible title, author, and page number for a paper that does not exist | References have a familiar shape; the model fills the shape |
| Outdated fact | Last year's price, stated as today's | The model only knows the past, and does not mark it as past |
| Blended fact | Two similar products' features mixed into one | Similar things sit close together in what the model learned |
| Wrong reading | A rule from a given document, stated with its exception left out | The model summarised too eagerly; this happens even with the right text in the context |

The last row is worth noting now, because it does not go away when you add
your knowledge. Giving the model the right text removes most invented
facts, but it can still misread, over-simplify, or mix the text with what
it already believes. Chapter 09 is about answers that stay close to their
sources, and Chapter 10 about measuring how often they do.

Post-training teaches models to admit uncertainty more often, and newer
models hallucinate less than older ones. But no model is free of it, and
it is most likely in exactly the cases this book cares about: rare,
recent, private, or specific facts.

!!! warning "Fluency is not evidence"
    A hallucinated answer reads exactly like a correct one: the same
    confident tone, the same tidy structure, the same specific details.
    You cannot tell them apart by reading the answer. You can only tell
    them apart by checking it against a source. That is why the systems in
    this book show their sources (Chapter 09).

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

Here is what that looks like, as plain text sent to a model. Without the
policy:

```text
How many days of holiday do Fernhill employees get?
```

The model has no way to know, and may guess. With the policy:

```text
Answer using only the policy below.

Fernhill holiday policy (valid from 1 January 2026):
Full-time employees receive 28 days of paid holiday per calendar year.
Part-time employees receive a share in proportion to their contract hours.
Up to 5 unused days may be carried over to the next year.

How many days of holiday do Fernhill employees get?
```

Now the answer is in front of it: 28 days for full-time employees, a
proportional share for part-time employees. The model does not need to
remember anything. It needs to read.

### The context window

The *context window* is the largest context a model can handle, in tokens.
It includes everything: instructions, documents, conversation, and the
answer being written. Context windows have grown quickly. Many current
models handle a few hundred thousand tokens; some handle a million or more;
small models running on a laptop often handle less in practice, because
memory runs out first. A long novel is about 150,000 tokens.

If the context grows larger than the window, something has to give. Some
servers refuse the request with an error. Others silently cut off the
oldest part of the text, which may be exactly the instructions or the
document you cared about. Either way, the model cannot read what does not
fit. Chapter 02 shows how to count tokens so you know where you stand.

A large window is not the whole story, though. Reading takes time and, on
a hosted model, money: every token in the context is processed on every
request. And models read long contexts less carefully than short ones; a
fact in the middle of a very long text is more easily overlooked than one
near the beginning or end. Chapter 04 shows that a large window does not
mean you should fill it.

### The context is forgotten

The last row of the table above is easy to miss and important. After the
model answers, the context is gone. The next request starts with nothing
but what you send with it.

This surprises many people who have used a chat assistant, because the
assistant seems to remember the conversation. It does so by sending the
whole conversation again with every new message. Each time you type a new
question, the application sends all the earlier questions and answers too,
and the model reads them all from the start. The memory is in the
application, not in the model. Chapter 02 shows this in code, and Chapter
09 shows how it affects knowledge systems that handle follow-up questions.

The same is true for your knowledge. If you put the holiday policy in one
request, the model does not know it in the next. Every request must bring
the knowledge it needs. That sounds wasteful, and it is part of why the
approaches in this book work hard to bring *only* the knowledge each
question needs.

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

The first way is where most of this book goes, for reasons that follow
from this chapter. The context is reliable: a model reads what it was just
given far more accurately than it recalls what it was trained on. The
context is current: you can change what you send with every request, so a
policy updated this morning can be used this afternoon. And the context is
visible: you can log exactly what the model was given, and check an answer
against it. Parameters offer none of these. They are a compressed, fixed,
opaque impression.

None of this makes the model's own knowledge useless. It is what lets the
model read your policy at all: it knows the language, understands what
"carried over" means, and can explain a rule in simpler words. Think of
the division of labour like this: the model brings the skill of reading,
reasoning, and writing; you bring the facts.

Chapter 03 compares these approaches side by side. Before that, Chapter 02
gets you to the point where you can send a model a request from your own
code, and see the context and the tokens for yourself.

## Summary

- A language model continues text one token at a time, choosing likely
  tokens. It has no fact lookup and no built-in check for truth.
- Tokens are the unit everything is measured in; one token is roughly
  three quarters of an English word.
- Its knowledge comes from training, which ends at the knowledge cutoff
  and covers only public text, unevenly. Post-training shapes behaviour
  more than knowledge.
- Your organisation's knowledge has local meanings and local rules that
  the model has never seen, and may contradict what it learned in general.
- When it lacks knowledge, it often hallucinates: it writes a fluent,
  confident, wrong answer that cannot be told apart from a right one by
  reading it.
- The context — the text you send with each request — is read in full every
  time, and the model answers well from it. It is limited by the context
  window and forgotten after each request.
- This is the main way to give a model your knowledge. The other way is to
  change the model's parameters by further training, which Chapter 13
  covers, along with why it is rarely the best way to add facts.
