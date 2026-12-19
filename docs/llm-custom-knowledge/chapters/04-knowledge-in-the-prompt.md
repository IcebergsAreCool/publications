# 04 — Putting knowledge in the prompt

!!! abstract "In short"
    - If your knowledge fits comfortably in the context, put all of it in
      the prompt. Nothing can be missed by a search, and there is nothing
      to build or maintain.
    - Structure the prompt: instructions first, then each document clearly
      marked with its name, then the question. Tell the model what to do
      when the documents do not answer the question.
    - Examples of good answers are knowledge too: they teach the model how
      to answer, not just what to say.
    - Long prompts have costs. Models overlook details more often as the
      context grows, every request pays for the whole prompt again, and a
      local server may silently cut a prompt that is too long.
    - Keep the unchanging part at the start of the prompt, so that prompt
      caching can reuse it. Move to retrieval when the knowledge no longer
      fits, changes often, or differs per user.

Fernhill's HR team has a handbook of twelve short documents: holidays,
travel, expenses, sick leave, equipment, and a few more. Together they are
about 15,000 words — perhaps 20,000 tokens. They change twice a year. Every
day, employees ask the same questions about them.

This is the case where the simplest approach is also the best one: put the
whole handbook in the prompt. This chapter shows how to do it well, and
where its limits are.

## When the prompt is enough

Before building anything more complex, ask four questions:

| Question | Prompt is enough if… |
| --- | --- |
| How large is the knowledge? | It fills well under half of the context window you can actually use, leaving room for instructions, conversation, and the answer |
| How often does it change? | Rarely, or you can rebuild the prompt automatically when it does |
| Is it the same for every user? | Yes; or there are only a few variants, such as one per country |
| How many questions a day? | Few enough that sending the whole prompt each time is affordable, or your provider caches it |

A surprising amount of knowledge passes this test: a product's FAQ, a
style guide, a team's runbook, the rules of a board game, a price list, the
documentation of a small API. For such knowledge, everything in Part III
would be extra work, with extra ways to fail.

## Building the prompt

Here is the Fernhill handbook as a script. It reads every Markdown file in
a folder, wraps each in a marked block with its name, and puts all of them
after the instructions:

```python
# handbook_prompt.py
import sys
from pathlib import Path

from llm import client, CHAT_MODEL

MAX_PROMPT_TOKENS = 24_000  # leave room for the conversation and the answer

INSTRUCTIONS = """\
You answer questions from Fernhill employees about company policies.
Answer only from the documents below. Name the document you used.
If the documents do not answer the question, say that you do not know and
suggest asking HR. Do not guess."""


def load_documents(folder: str) -> str:
    parts = []
    for path in sorted(Path(folder).glob("*.md")):
        text = path.read_text(encoding="utf-8").strip()
        parts.append(f'<document name="{path.name}">\n{text}\n</document>')
    return "\n\n".join(parts)


documents = load_documents("handbook")
system_prompt = f"{INSTRUCTIONS}\n\n<documents>\n{documents}\n</documents>"

estimated_tokens = len(system_prompt) // 4  # rough: about 4 characters per token
if estimated_tokens > MAX_PROMPT_TOKENS:
    sys.exit(f"About {estimated_tokens} tokens: too large for the prompt. Use retrieval.")

question = " ".join(sys.argv[1:]) or "Is first-class train travel reimbursed?"
response = client.chat.completions.create(
    model=CHAT_MODEL,
    temperature=0,
    messages=[
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": question},
    ],
)
print(response.choices[0].message.content)
print(f"(estimated {estimated_tokens} tokens; the server counted "
      f"{response.usage.prompt_tokens})")
```

Put a few Markdown files into a folder called `handbook` and run
`python handbook_prompt.py "How many days of holiday do I get?"`.

Several details in this script matter more than they look.

**Instructions come first.** The model should know what it is doing before
it reads twenty thousand tokens of material. The instructions say what to
use, what to name, and — most important — what to do when the answer is not
there.

**Each document is marked.** The `<document name="…">` tags are not special
syntax; the model has simply seen enough XML and HTML to understand that
everything between the tags belongs together and has that name. Any clear,
consistent marking works: Markdown headings, `### Document: travel.md`, or
tags. Tags have one advantage: the end of a document is as clear as its
start. Marked documents let the model tell the policies apart, and name the
one it used.

**The question comes last.** The user's question goes in its own message,
after all the material. With long documents, most providers recommend this
order: the model reads the material first, then the question that tells it
what to look for, and starts answering right after it.

**There is a size check.** The estimate of four characters per token is
rough, and is worse for languages other than English and for code, but it
is enough to stop a prompt that is far too large. The server's own count
in `response.usage.prompt_tokens` is exact; compare the two once for your
documents, and adjust the factor.

!!! warning "Local servers may cut your prompt silently"
    A model's maximum context window and the context a server actually
    gives it are different things. Ollama, for example, starts models with
    a context length much smaller than their maximum, to save memory —
    often just a few thousand tokens, depending on the version and your
    hardware. A longer prompt is then shortened without an error, and the
    model answers without the documents that were cut off. Check the
    context length of a loaded model with `ollama ps`, and raise it for the
    server, for example with the `OLLAMA_CONTEXT_LENGTH` environment
    variable or the context length setting in the Ollama app. More context
    needs more memory. The
    [Ollama documentation](https://docs.ollama.com/context-length) has the
    details for your version. Comparing the server's token count with your
    estimate catches this problem.

## The "I don't know" instruction

Of all the lines in the prompt, the most important is the one that says
what to do when the documents do not contain the answer. Without it, a
model asked "Can I bring my dog to the office?" may well answer from
general knowledge — "Many companies allow dogs, but check with your
manager" — and the employee cannot tell that this was not company policy.

Make the instruction concrete:

- Say what to say: "say that the handbook does not cover this".
- Say what to do instead: "suggest asking HR at hr@fernhill.example".
- Forbid the alternative: "do not answer from general knowledge".

Then test it. Ask questions whose answers are *not* in the documents, and
check that the model says so. Chapter 09 returns to this in detail, along
with citations and answers that combine several documents.

## Examples are knowledge too

Some knowledge is not a fact but a way of answering: the format of a
support reply, the level of detail, the tone. Instructions can describe
these, but an example shows them more precisely. A prompt that includes a
few example questions with model answers is called *few-shot prompting*
(each example is a "shot").

```python
EXAMPLES = """\
<example>
<question>Do I need a receipt for a taxi?</question>
<answer>Yes. Taxi costs are reimbursed only with a receipt
(source: expenses.md, section "Receipts").</answer>
</example>
<example>
<question>Can I work from Spain for a month?</question>
<answer>The handbook does not cover working from abroad. Please ask HR
(hr@fernhill.example).</answer>
</example>"""

system_prompt = (
    f"{INSTRUCTIONS}\n\nAnswer in the style of these examples:\n{EXAMPLES}\n\n"
    f"<documents>\n{documents}\n</documents>"
)
```

Two or three examples usually do more than a paragraph of instructions.
Choose examples that differ from each other — one answer found, one not
found, one that combines two documents — so the model learns the pattern,
not one particular answer. Make sure the examples match your real
documents; an example that contradicts the handbook confuses the model.

## How long is too long?

Modern models accept very long prompts. That does not mean they use every
part of a long prompt equally well. Three effects grow with length.

**Details get overlooked.** In a much-cited experiment from 2023, models
found an answer most reliably when it stood at the beginning or the end of
the context, and least reliably in the middle. The effect was named *lost
in the middle*. Newer models are much better at this, and score nearly
perfectly on simple tests that hide one sentence in a long text (the
"needle in a haystack" test). But real questions are harder than finding
one planted sentence: they need several passages combined, or a detail
noticed among similar ones. On such tasks, quality still tends to drop as
the context grows, earlier for small models than for large ones.

**Cost and time grow.** The server must process the whole prompt for every
request before it writes the first token. A prompt of 100,000 tokens takes
noticeably longer to start answering than one of 2,000, and with a hosted
model, costs fifty times as much for the input.

**Contradictions creep in.** The more documents, the more likely two of
them disagree: last year's travel policy next to this year's, a draft next
to the final version. The model has to pick, and may pick wrongly. With a
small, curated set of documents, you can make sure only the current version
is in the prompt.

The practical rule: put in what the questions need, not everything you
have. If you find yourself adding documents "in case", or if your test
questions start failing as you add material, it is time for retrieval
(Chapter 05).

## Prompt caching: paying once for the unchanging part

In a prompt like the handbook's, the instructions and documents are the
same for every question; only the question changes. Most hosted providers
take advantage of this with *prompt caching*: when a request begins with
exactly the same text as a recent one, the server reuses the work it did
for that beginning. Cached input tokens are typically much cheaper than
uncached ones, and the answer starts sooner. Local servers such as Ollama
do something similar while the model stays loaded.

Caching only works for an identical *beginning* (a *prefix*). One changed
character early in the prompt, and everything after it must be processed
again. So order the prompt from most stable to least stable:

```mermaid
flowchart LR
    A["Instructions<br/>(change: rarely)"] --> B["Documents<br/>(change: when the handbook does)"]
    B --> C["Conversation so far<br/>(grows each turn)"]
    C --> D["New question<br/>(changes every time)"]
```

Things that break caching without anyone noticing: today's date or the
user's name at the top of the system prompt, documents loaded in a
different order each time (the script above sorts them for this reason),
and a timestamp in a header. Put such details at the end, next to the
question.

Some providers cache automatically; others need you to mark where the
reusable part ends, or cache only prompts above a certain length, for a
limited time. Their documentation explains the rules, and the response's
usage figures often report how many tokens came from the cache.

## Variants per user

Knowledge in the prompt is the same for everyone who gets that prompt. When
there are a few variants — one handbook per country, say — build one prompt
per variant and choose it by the user's country. Each variant still caches
well.

When every user needs different knowledge — their own orders, their own
documents, their team's projects — the prompt is the wrong place.
Retrieval can filter by user (Chapter 14), and tools can look up exactly
what one user may see (Chapter 11).

## When to move on

The prompt approach has served its purpose when one of these happens:

| Sign | Next step |
| --- | --- |
| The knowledge no longer fits, or fills most of the usable context | Retrieval (Chapter 05) |
| Test questions fail because the model overlooks a passage that is in the prompt | Retrieval, so the model sees fewer, more relevant passages |
| Answers mix up current and outdated documents | Clean up the documents first; then retrieval with metadata such as dates (Chapter 06) |
| Each user needs different knowledge | Retrieval with permission filters (Chapter 14), or tools (Chapter 11) |
| The knowledge changes by the hour, or lives in a database | Tools (Chapter 11) |
| Cost or latency is too high, even with caching | Retrieval, which sends a fraction of the text |

Even then, the prompt remains part of every later system: the instructions,
the examples, and the small amount of knowledge every question needs stay in
the system prompt, and retrieval or tools add the rest.

## Summary

- When knowledge fits comfortably in the context, put all of it in the
  prompt. It is simple and nothing can be missed by a search.
- Instructions first, marked documents next, the question last. Always say
  what to do when the documents do not contain the answer.
- A few varied examples teach the style and format of answers better than
  long instructions.
- Long contexts cost time and money, and models overlook more as they grow.
  Check that a local server is not silently cutting your prompt.
- Order the prompt from stable to changing, so prompt caching can reuse the
  unchanging beginning.
- Move to retrieval or tools when the knowledge is too large, changes too
  often, or differs per user.
