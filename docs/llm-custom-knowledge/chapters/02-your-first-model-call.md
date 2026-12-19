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

## What you need

You need Python 3.12 or later, a terminal, and a computer with at least
8 GB of memory. A graphics card helps but is not required; without one,
answers take longer.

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

Check that the chat model works:

```bash
ollama run qwen3.5:4b "Say hello in three languages."
```

Ollama now runs in the background and listens at
`http://localhost:11434`. Your Python code will send its requests there.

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

Some providers ignore temperature for some models, particularly models that
*reason* before they answer. Such a model first writes out its thinking,
then the answer. Ollama and most providers return the thinking separately,
so `message.content` holds only the answer; but the thinking still takes
time, and with hosted models it is counted and billed as output tokens.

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

Streaming does not make the model faster. It makes the wait feel shorter,
because the user starts reading after the first token instead of after the
last. Chat interfaces almost always stream. The samples in this book mostly
do not, because it makes them shorter.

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
  most hosted providers through the same API.
- A request is a list of messages with roles. The system prompt is where
  your instructions — and soon your knowledge — go.
- Putting a document in the context changes the answer from a guess to a
  correct answer. The model itself did not change.
- The model is stateless. Conversations work by resending the whole
  history, which grows the context with every turn.
- Keep temperature low for answers from documents. Use streaming in user
  interfaces.
- `llm.py` holds the connection. Switch models and providers with
  environment variables, and keep keys out of code.
