# 02 — Your first call to a model

!!! abstract "In short"
    - Ollama runs open models on your own computer. The `openai` Python
      package talks to it, and to almost every hosted provider, through the
      same *OpenAI-compatible API*.
    - A request is a list of *messages*, each with a *role*: `system` for
      instructions, `user` for the person, `assistant` for the model's
      earlier answers.
    - The model remembers nothing between requests. To hold a conversation,
      your code sends the whole conversation again every time.
    - Every response reports how many tokens went in and came out. Watch
      that number: it is your context, and with a hosted model, your bill.
    - All samples in this book import their connection from one small file,
      `llm.py`. Change it, and every sample talks to a different model.

Chapter 01 claimed that a model answers from its context, and that you
control the context. This chapter makes that concrete. By its end, you will
have sent requests to a model from Python, given it a document it has never
seen, and watched its answer change from a guess to a correct answer.

Along the way, you will meet the handful of settings and habits that every
later chapter relies on: the roles of messages, temperature, token counts,
limits on answer length, conversations, streaming, and what to do when a
request fails. None of them is difficult. All of them come back.

## What you need

You need Python 3.12 or later, a terminal, and a computer with at least
8 GB of memory. A graphics card helps but is not required; without one,
answers take longer. If you have never used a terminal, any beginner's
guide for your operating system covers what you need: changing folders,
running a command, and setting an environment variable.

### Install Ollama and two models

[Ollama](https://ollama.com) downloads open models and runs them on your
computer. Install it from its website (on Linux, the site gives a one-line
install command). Then download the two models this book uses:

```bash
ollama pull qwen3.5:4b
ollama pull embeddinggemma
```

| Model | Size on disk | What it does |
| --- | --- | --- |
| `qwen3.5:4b` | A few GB | A *chat model*: reads messages and writes answers. Supports tools (Chapter 11). |
| `embeddinggemma` | Well under 1 GB | An *embedding model*: turns text into a list of numbers that captures its meaning (Chapter 05). |

The two kinds of model do different jobs, and almost every knowledge
system needs both. The chat model writes answers. The embedding model
never writes anything; it helps the system *find* text, which Part III
explains. You will not need the embedding model until Chapter 05, but
downloading it now saves a step later.

Check that the chat model works:

```bash
ollama run qwen3.5:4b "Say hello in three languages."
```

The first run takes a little longer, because Ollama loads the model from
disk into memory. Later requests are faster, as long as the model stays
loaded; Ollama unloads models that have not been used for a few minutes.

Ollama now runs in the background and listens at
`http://localhost:11434`. Your Python code will send its requests there.
Two other commands are worth knowing:

| Command | What it shows |
| --- | --- |
| `ollama list` | The models you have downloaded, with their sizes |
| `ollama ps` | The models loaded in memory right now, how much memory they use, and their context length |

!!! tip "If your computer is small or slow"
    A model with fewer parameters needs less memory and answers faster, at
    the cost of quality. Try a smaller size of the same family, such as
    `qwen3.5:2b`. If you have a strong graphics card, a larger model such
    as `qwen3.5:9b` gives noticeably better answers. Check the
    [Ollama library](https://ollama.com/library) for current models and
    sizes.

### Create a project

Create a folder for the samples, a *virtual environment* (a private set of
Python packages for this project), and install the `openai` package:

```bash
mkdir knowledge-samples && cd knowledge-samples
python -m venv .venv
source .venv/bin/activate        # on Windows: .venv\Scripts\activate
pip install openai
```

A virtual environment keeps the packages for this book apart from any
other Python work on your computer. You activate it once in each new
terminal window; the prompt then usually shows `(.venv)` at the start.
Later chapters install more packages into the same environment.

The `openai` package is made by OpenAI, but it speaks a protocol that has
become a common standard. Ollama understands it, and so do most hosted
providers and model servers. That is why this book uses it: you learn one
way of calling models, and it works almost everywhere.

### The connection file

Every sample in this book starts by importing three names from a small file
called `llm.py`. Create it now:

```python
# llm.py: the connection to a model, shared by all samples in this book
import os

from openai import OpenAI

client = OpenAI(
    base_url=os.environ.get("LLM_BASE_URL", "http://localhost:11434/v1"),
    api_key=os.environ.get("LLM_API_KEY", "ollama"),
)
CHAT_MODEL = os.environ.get("CHAT_MODEL", "qwen3.5:4b")
EMBED_MODEL = os.environ.get("EMBED_MODEL", "embeddinggemma")
```

| Name | What it is |
| --- | --- |
| `client` | The object that sends requests. `base_url` says where to; `api_key` proves who you are. Ollama needs no key, but the package insists on one, so any text will do. |
| `CHAT_MODEL` | The name of the chat model to use. |
| `EMBED_MODEL` | The name of the embedding model, used from Chapter 05 on. |

Each value can be overridden with an *environment variable*, so you can
switch models without editing any code. The section
[Switching to a hosted model](#switching-to-a-hosted-model) shows how.

Keep `llm.py` in the same folder as the samples, so that `from llm import
...` finds it. The file is deliberately tiny. It is the one place that
knows *where* the model lives; every other file only knows *what* to ask.
That separation is worth keeping in your own projects too: when you change
provider, or a model is retired, you change one file.

## The first request

```python
# first_call.py
from llm import client, CHAT_MODEL

response = client.chat.completions.create(
    model=CHAT_MODEL,
    messages=[
        {"role": "user", "content": "In one sentence: what is a language model?"},
    ],
)

print(response.choices[0].message.content)
print(response.usage)
```

Run it with `python first_call.py`. After a moment, you see an answer and a
line of usage figures, something like this (your answer and numbers will
differ):

```text
A language model is a program that predicts and generates text based on
patterns it learned from large amounts of written language.
CompletionUsage(completion_tokens=27, prompt_tokens=22, total_tokens=49, ...)
```

Three parts of this code come back in every sample in the book:

- `client.chat.completions.create(...)` sends one request and waits for the
  complete answer. The name comes from the protocol: the model *completes*
  a *chat*.
- `messages` is the context: a list of messages, in order.
- `response.choices[0].message.content` is the answer text. (A request can
  ask for several alternative answers; you almost always ask for one, so
  you take the first.)

`response.usage` counts tokens. `prompt_tokens` is the size of everything
you sent, including some formatting the server adds around each message.
`completion_tokens` is the size of the answer. Keep an eye on both: the
first tells you how full the context is, and with a hosted model, both
appear on your bill.

### What actually travels over the wire

The `openai` package hides very little. Behind the call is a single web
request: your program sends a piece of JSON to the server, and the server
sends a piece of JSON back. You can send the same request without Python,
using the `curl` command:

```bash
curl http://localhost:11434/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
        "model": "qwen3.5:4b",
        "messages": [
          {"role": "user", "content": "In one sentence: what is a language model?"}
        ]
      }'
```

The answer that comes back has the same parts you used in Python. This one
is shortened and illustrative:

```json
{
  "id": "chatcmpl-123",
  "model": "qwen3.5:4b",
  "choices": [
    {
      "index": 0,
      "message": {"role": "assistant", "content": "A language model is ..."},
      "finish_reason": "stop"
    }
  ],
  "usage": {"prompt_tokens": 22, "completion_tokens": 27, "total_tokens": 49}
}
```

Seeing the raw request is useful for two reasons. It shows that there is
no magic: no hidden memory, no session, nothing but the messages you sent.
And when something goes wrong, `curl` lets you test the server on its own,
so you know whether the problem is in the server or in your code.

### Reading the response

The response holds more than the answer. These parts are worth knowing:

| Part | What it tells you |
| --- | --- |
| `choices[0].message.content` | The answer text |
| `choices[0].finish_reason` | Why the model stopped: `stop` means it finished on its own; `length` means it hit a limit and the answer is cut off; `tool_calls` means it wants to call a tool (Chapter 11) |
| `usage.prompt_tokens` | The size of the context you sent |
| `usage.completion_tokens` | The size of the answer |
| `model` | The model that actually answered, which is useful when a provider maps a general name to a specific version |

Check `finish_reason` in any code that matters. An answer cut off halfway
through a sentence looks like a strange answer, not like an error, unless
you look for it.

## Messages and roles

Each message has a `role` and a `content`. There are three roles you will
use all the time:

| Role | Who speaks | Used for |
| --- | --- | --- |
| `system` | You, the developer | Instructions that hold for the whole conversation: who the model is, how it should answer, what it may and may not do — and, as you will see, knowledge it should use |
| `user` | The person using your application | Questions and requests |
| `assistant` | The model | Its earlier answers, sent back so it can see the conversation so far |

A fourth role, `tool`, carries the results of tools; Chapter 11 introduces
it.

The *system prompt* (the `system` message) is the most important place in
the context for you as a developer. Models are trained to follow it, and to
give it more weight than what the user says. Nearly every technique in this
book ends with text placed in or next to the system prompt.

Remember from Chapter 01 that the model sees one long text, not a list. The
server turns your messages into that text using the model's *chat
template*: a fixed pattern of markers that tell the model where each
message starts and ends, and who wrote it. That is why `prompt_tokens` is a
little larger than the words you sent. You never need to write the markers
yourself; the roles are how you tell the server what to write.

### Writing a system prompt

A system prompt is plain language. There is no special syntax, and longer
is not better. A good system prompt for a knowledge system usually says
four things:

| What to say | Example |
| --- | --- |
| Who the model serves | "You answer questions from Fernhill employees." |
| What it should use | "Use only the policy below." |
| What to do when that is not enough | "If the policy does not answer the question, say so, and suggest asking HR." |
| How to answer | "Answer in two or three sentences, in the language of the question." |

Write instructions as you would for a capable new colleague: direct,
specific, and with the reason when the reason is not obvious. "Keep
answers short, because people read them on their phones" works better
than "BE CONCISE!!!". Capital letters and exclamation marks do not make an
instruction stronger; clear wording does. Chapter 04 and Chapter 09 return
to system prompts in depth.

## The model learns your policy

Now the experiment from Chapter 01. Fernhill, a fictional company, has a
holiday policy the model has never seen. The script asks the same question
twice: once on its own, once with the policy in the system prompt.

```python
# holiday.py
from llm import client, CHAT_MODEL

POLICY = """\
Fernhill holiday policy (valid from 1 January 2026)
- Full-time employees receive 28 days of paid holiday per calendar year.
- Up to 5 unused days may be carried over to the next year. They expire on
  31 March.
- Holiday requests longer than 10 working days need approval two months
  in advance.
"""

QUESTION = "Can I carry unused holiday over into next year?"


def ask(messages: list[dict]) -> str:
    response = client.chat.completions.create(
        model=CHAT_MODEL, messages=messages, temperature=0
    )
    return response.choices[0].message.content


# 1. Without the policy: the model can only guess.
print(ask([{"role": "user", "content": QUESTION}]))
print("-" * 40)

# 2. With the policy in the context.
print(ask([
    {
        "role": "system",
        "content": "You answer questions from Fernhill employees. "
        "Use only the policy below. If it does not answer the question, "
        "say so.\n\n" + POLICY,
    },
    {"role": "user", "content": QUESTION},
]))
```

The first answer is general: it depends on your country and employer, many
companies allow some carry-over, ask HR. That is a *good* outcome; a weaker
model, or a differently worded question, may produce a specific rule that
Fernhill does not have. The second answer is specific and correct: yes, up
to five days, and they expire on 31 March.

Nothing about the model changed between the two requests. Only the context
did. This is the core move of this book, and every later chapter refines
one of its parts:

- *Which* knowledge to put in the context, when there is too much to send
  all of it (Part III).
- *How* to tell the model to use it, cite it, and stay within it
  (Chapter 09).
- *Where* to get it from, when it lives in a system rather than a document
  (Chapter 11).

### Try it yourself

Small experiments teach more than reading. Change `QUESTION` in
`holiday.py` and run it again with each of these:

1. "How many days of holiday do I get?" The policy answers this directly.
2. "Do I need approval for a three-week holiday?" The answer needs a small
   step of reasoning: three weeks is 15 working days, which is more than
   10, so yes, two months in advance.
3. "Can I take unpaid leave?" The policy says nothing about unpaid leave.
   Does the model say so, as instructed, or does it invent a rule?
4. "Wie viele Urlaubstage habe ich?" The same question in German. Does the
   model answer in German, from an English policy?

Note what happens with the third question in particular. Saying "the
policy does not cover that" is the behaviour you want, and a small model
does not always manage it. Chapter 04 and Chapter 09 show how to make it
more reliable, and Chapter 10 how to measure it.

## Temperature: how adventurous the answer is

The sample passes `temperature=0`. Recall from Chapter 01 that the model
computes a likelihood for every possible next token and then picks one.
*Temperature* controls the picking:

| Temperature | Behaviour | Use for |
| --- | --- | --- |
| 0 | Almost always the most likely token. Answers are focused and, mostly, the same each time. | Answering from documents, extracting data, anything where you want consistency |
| Around 0.7–1 | Often less likely tokens. Answers vary and read more naturally. | Conversation, brainstorming, creative writing |
| Above 1 | Increasingly random. | Rarely useful |

For the systems in this book, low temperatures are the rule. You want the
model to stay close to the text it was given. Note that even at 0, answers
are not guaranteed to be identical every time; small differences in how the
server computes can change a token here and there.

To see the effect, run the same question five times at temperature 0, then
five times at 1, and compare:

```python
# temperature.py
from llm import client, CHAT_MODEL

QUESTION = "Suggest a name for a company newsletter. Reply with the name only."

for temperature in (0, 1):
    print(f"temperature={temperature}")
    for _ in range(5):
        response = client.chat.completions.create(
            model=CHAT_MODEL,
            messages=[{"role": "user", "content": QUESTION}],
            temperature=temperature,
        )
        print("  ", response.choices[0].message.content.strip())
```

At 0 you will mostly see the same name five times. At 1 you will see
variety. For a newsletter name, variety is what you want. For "how many
days of holiday do I get?", it is not: there is one right answer, and any
variation can only move away from it.

Some providers ignore temperature for some models, particularly models that
*reason* before they answer. Such a model first writes out its thinking,
then the answer. Ollama and most providers return the thinking separately,
so `message.content` holds only the answer; but the thinking still takes
time, and with hosted models it is counted and billed as output tokens.

### Other settings worth knowing

Temperature is the setting you will change most often, but a few others
appear in later chapters:

| Setting | What it does | When to use it |
| --- | --- | --- |
| `max_tokens` | Stops the answer after this many tokens; `finish_reason` is then `length` | To cap cost and time, and to stop a model that rambles |
| `stop` | A list of texts; the answer stops as soon as the model writes one of them | Rarely, for special output formats |
| `seed` | Asks the server to make the random choices repeatable | Testing, when a provider supports it; not a guarantee |
| `response_format` | Asks for the answer as JSON that follows a given shape | Answers with citations, judging, extracting facts (Chapters 09, 10, and 12) |

Names and support vary a little between providers; some, for example, call
the length limit `max_completion_tokens`. The provider's documentation for
its OpenAI-compatible API lists what it accepts.

A limit on answer length deserves a word of caution. It does not make the
model write shorter answers; it cuts them off. If you want short answers,
ask for them in the system prompt, and keep `max_tokens` as a safety net
well above the length you expect.

## A conversation is a growing list

Ask the model a follow-up question in a new request, and it has no idea
what you talked about. It remembers nothing between requests. To hold a
conversation, your code keeps the list of messages and sends all of it,
every time:

```python
# chat_loop.py
from llm import client, CHAT_MODEL

messages = [{"role": "system", "content": "You are a concise assistant."}]

while True:
    question = input("You: ")
    if not question:
        break
    messages.append({"role": "user", "content": question})
    response = client.chat.completions.create(model=CHAT_MODEL, messages=messages)
    answer = response.choices[0].message.content
    messages.append({"role": "assistant", "content": answer})
    print("Model:", answer)
    print(f"  ({response.usage.prompt_tokens} tokens in the context)")
```

Ask a few questions and watch the token count grow with every turn. Every
earlier question and answer is sent again. A long conversation eventually
fills the context window, and before that, it makes each request slower
and, with a hosted model, more expensive. Applications deal with this by
dropping or summarising old turns. For knowledge systems it matters for
another reason: whatever knowledge you add to the context competes for
space with the conversation.

To see that the memory really lives in your code, try this: ask "My name is
Sam", then "What is my name?". The model answers "Sam". Now delete the
first exchange from `messages` before the second request, and it cannot.
Nothing was stored anywhere else.

### Keeping a conversation within bounds

The simplest way to keep the context from growing without end is to keep
the system prompt and only the most recent turns:

```python
# trim.py
def trim(messages: list[dict], keep_turns: int = 6) -> list[dict]:
    """Keep the system message and the last `keep_turns` user/assistant pairs."""
    system = [m for m in messages if m["role"] == "system"]
    rest = [m for m in messages if m["role"] != "system"]
    return system + rest[-2 * keep_turns:]
```

In `chat_loop.py`, call `client.chat.completions.create(model=CHAT_MODEL,
messages=trim(messages))` instead of passing the whole list. The model now
forgets anything older than six exchanges, but the context stays roughly
the same size however long the conversation runs.

| Strategy | How it works | Trade-off |
| --- | --- | --- |
| Keep the last turns | Drop the oldest exchanges | Simple and predictable; forgets early details |
| Summarise old turns | Ask the model to write a short summary of the older part, and send the summary instead | Keeps the gist; costs an extra request, and the summary can lose or distort details |
| Keep everything | Send the full history | Perfect memory, until the window is full; slower and more expensive with every turn |

Most applications combine the first two. Chapter 09 shows a problem that
is special to knowledge systems: a follow-up such as "and for managers?"
only makes sense together with the earlier question, so the system must
turn it into a complete question before searching.

## Streaming: showing the answer as it is written

A long answer can take many seconds. Rather than wait for all of it, you can
ask the server to send each piece as soon as it is written. This is called
*streaming*:

```python
# stream.py
from llm import client, CHAT_MODEL

stream = client.chat.completions.create(
    model=CHAT_MODEL,
    messages=[{"role": "user", "content": "Explain tokens in three sentences."}],
    stream=True,
)
for chunk in stream:
    if chunk.choices and chunk.choices[0].delta.content:
        print(chunk.choices[0].delta.content, end="", flush=True)
print()
```

Each `chunk` carries a small `delta`: the few characters written since the
previous chunk. Your code prints them as they arrive, so the answer appears
word by word, the way chat interfaces show it.

Streaming does not make the model faster. It makes the wait feel shorter,
because the user starts reading after the first token instead of after the
last. Chat interfaces almost always stream. The samples in this book mostly
do not, because it makes them shorter. Chapter 15 returns to streaming, and
to the two numbers that describe speed: the time until the first token,
and the time until the last.

## Counting tokens before you send

`response.usage` tells you the size of a request after you sent it. Often
you want to know before: will this document fit? How much of the window
will it use? There are two ways to find out.

**Estimate.** For English text, dividing the number of characters by four
gives a rough token count. It is free and instant, and good enough to stop
a request that is far too large.

**Ask the server.** Send the request with `max_tokens=1`. The model writes a
single token, and `usage.prompt_tokens` gives the exact size of the
context, as this model counts it:

```python
# count_tokens.py
import sys

from llm import client, CHAT_MODEL


def count_tokens(messages: list[dict]) -> int:
    response = client.chat.completions.create(
        model=CHAT_MODEL, messages=messages, max_tokens=1
    )
    return response.usage.prompt_tokens


text = open(sys.argv[1], encoding="utf-8").read()
exact = count_tokens([{"role": "user", "content": text}])
print(f"{len(text):,} characters, about {len(text) // 4:,} tokens estimated, "
      f"{exact:,} tokens counted")
```

Run it on a few of your own documents with `python count_tokens.py
handbook.md`. You will see how good the estimate is for your kind of text,
and Chapter 04 uses the same idea to decide whether a handbook fits in a
prompt.

!!! warning "The model's window and the server's window"
    A model may support a large context window, while the server that runs
    it gives it a much smaller one to save memory. Ollama, for example,
    often starts models with a context of only a few thousand tokens, and
    may shorten a longer prompt without an error. Chapter 04 shows how to
    check and raise it. Until then, keep your experiments short.

## When a request fails

Requests fail sometimes: the server is not running, the model name is
wrong, a hosted provider is busy. The `openai` package raises an
*exception* for each kind of failure, and it is worth recognising the
common ones:

| Exception | Usual cause | What to do |
| --- | --- | --- |
| `openai.APIConnectionError` | The server is not running, or `LLM_BASE_URL` is wrong | Start Ollama; check the address |
| `openai.NotFoundError` | The model name does not exist on this server | Run `ollama list`, or check the provider's model names |
| `openai.AuthenticationError` | A hosted provider rejected your key | Check `LLM_API_KEY` |
| `openai.RateLimitError` | Too many requests, or the account's limit is reached | Wait and retry; check your plan |
| `openai.APITimeoutError` | The answer took too long | Retry; use a smaller model or a shorter context |
| `openai.BadRequestError` | The request itself is wrong, for example a context larger than the window | Read the message; shorten the context |

The package already retries some failures, such as timeouts and rate
limits, a couple of times before it gives up. For the rest, catch the
exception and tell the user something useful:

```python
# safe_call.py
import openai

from llm import client, CHAT_MODEL

try:
    response = client.chat.completions.create(
        model=CHAT_MODEL,
        messages=[{"role": "user", "content": "Hello!"}],
    )
    print(response.choices[0].message.content)
except openai.APIConnectionError:
    print("Cannot reach the model server. Is Ollama running?")
except openai.NotFoundError:
    print(f"The server has no model called {CHAT_MODEL!r}.")
except openai.APIError as error:
    print(f"The request failed: {error}")
```

The samples in this book leave out error handling to stay short. Code that
real people use should not.

## Switching to a hosted model

A model on your laptop is free, private, and works offline. A hosted model
from a provider is usually larger and better, answers faster, and costs
money per token. Your code does not need to change: point `llm.py` at the
provider's OpenAI-compatible address, with your key, and name one of its
models.

```bash
export LLM_BASE_URL="https://api.example-provider.com/v1"   # from the provider's docs
export LLM_API_KEY="..."                                    # from your account
export CHAT_MODEL="..."                                     # a model name the provider offers
export EMBED_MODEL="..."                                    # an embedding model, if it offers one
python holiday.py
```

Most providers document an OpenAI-compatible endpoint. Some offer chat
models but no embedding models; in that case, keep using Ollama, or another
provider, for embeddings. Nothing in this book requires chat and embeddings
to come from the same place.

The `export` commands work in the terminal where you type them, until you
close it. On Windows, the PowerShell equivalent is `$env:LLM_BASE_URL =
"..."`. Many projects keep such settings in a file called `.env` and load
it at start-up; if you do that, make sure the file is never committed to
version control.

| | Local model (Ollama) | Hosted model |
| --- | --- | --- |
| Cost | Free, apart from your hardware and electricity | Per token, in and out |
| Quality | Good for reading and answering; weaker on hard reasoning | Usually better, especially the largest models |
| Speed | Depends on your computer; often slow without a graphics card | Usually fast |
| Privacy | Nothing leaves your computer | Requests go to the provider, under its terms |
| Availability | Works offline; one user at a time on a laptop | Needs a network; serves many users; can have outages and limits |

A common pattern is to develop and test with a local model, and to compare
it with a hosted one before deciding what to run in production. Because the
code is the same, the comparison is a change of environment variables.
Chapter 10 shows how to make that comparison with numbers rather than
impressions.

!!! warning "Keep keys out of code"
    Never write an API key into a source file. Files get committed, shared,
    and pasted into chats. Keep keys in environment variables, or in a
    secrets manager, and give each application its own key so you can
    revoke one without breaking the others.

Before you send real documents to a hosted provider, find out what it does
with them: how long it keeps requests, whether it uses them for training,
and where it processes them. For a company handbook this may not matter. For
customer data or medical records it decides whether you may use the provider
at all (Chapter 14).

## Summary

- Ollama runs models locally; the `openai` package talks to it and to
  most hosted providers through the same API. Behind the package is a
  single web request with JSON in and JSON out.
- A request is a list of messages with roles. The system prompt is where
  your instructions — and soon your knowledge — go. Write it as plain,
  specific instructions for a capable colleague.
- Putting a document in the context changes the answer from a guess to a
  correct answer. The model itself did not change.
- The model is stateless. Conversations work by resending the whole
  history, which grows the context with every turn; trim or summarise old
  turns to keep it in bounds.
- Keep temperature low for answers from documents. Use streaming in user
  interfaces. Check `finish_reason` to catch answers that were cut off.
- Count tokens before sending large documents, either by estimate or by
  asking the server, and handle failed requests with clear messages.
- `llm.py` holds the connection. Switch models and providers with
  environment variables, and keep keys out of code.
