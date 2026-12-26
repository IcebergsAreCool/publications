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

Do not skip this chapter if you are heading for retrieval. Everything here
— how to mark documents, how to ask for "I don't know", how to order a
prompt for caching, how to use examples — carries over unchanged to the
later approaches. Retrieval only changes *which* documents go into the
prompt. How they go in is the subject of this chapter.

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

There is a strong argument for starting here even when you suspect the
knowledge will outgrow the prompt. A prompt-only system takes an hour to
build. It lets you collect real questions from real users, write your
first test set (Chapter 10), and learn what people actually ask. When you
later move to retrieval, you have something to compare against: a
retrieval system should answer your test questions at least as well as
the prompt did.

### Budgeting the context

"Fits comfortably" is easier to judge with a budget. Write down how many
tokens each part of the context may use, and check that the total stays
well inside the window your server really gives the model. For a model
running with a context of 32,000 tokens, a budget might look like this:

| Part | Tokens | Notes |
| --- | --- | --- |
| Instructions and examples | 800 | Stable; written by you |
| Documents | 20,000 | The handbook |
| Conversation so far | 4,000 | Trimmed to the last few turns (Chapter 02) |
| The new question | 100 | |
| The answer | 1,000 | Leave room; set `max_tokens` as a safety net |
| Margin | 6,100 | For documents that grow, and for the chat template |
| **Total** | **32,000** | |

If the documents alone take more than about half the window, you have
little room to grow, and long conversations will push the total over the
edge. That is an early sign that retrieval will be needed.

## Preparing the documents

The model can only be as good as the text in its prompt. Before you load
anything, spend some time on the documents themselves. This is the
cheapest quality improvement in the whole book.

| Do | Because |
| --- | --- |
| Use only current, final versions | A draft next to the final version invites the model to quote the draft |
| Put a title, version, and date at the top of each document | The model can name the document, and tell users how current it is |
| Convert to plain text or Markdown | PDFs and Word files contain layout the model does not need; Chapter 06 shows how to convert them |
| Remove navigation, footers, and boilerplate | "Back to top", page numbers, and legal footers waste tokens and distract |
| Spell out local terms once | "The portal (intranet.fernhill.example)" helps the model connect a question to the right rule |
| Keep tables simple | Models read small Markdown tables well; large, nested, or merged-cell tables are better turned into lists |

You will often find, while doing this, that the documents themselves are
unclear: two policies that contradict each other, a rule that depends on
an exception defined elsewhere, a page nobody has updated in three years.
Fix those at the source, together with the people who own the documents.
A model cannot resolve a contradiction that the documents leave open; it
can only pick a side.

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

### Adding more to the documents' marking

The `name` attribute is the minimum. You can add any detail the model
might need to use or cite a document well:

```text
<document name="travel.md" title="Travel policy" version="4" valid_from="2026-01-01" owner="HR">
...
</document>
```

The model can now say "according to the travel policy, version 4, valid
from 1 January 2026", and it can tell users who to ask. Only add what is
useful; every attribute costs a few tokens in every request.

### Keeping the prompt in a file

As the prompt grows, it stops being a string in your code and becomes a
document in its own right. Keep the instructions in a separate text file,
under version control, next to your test questions. Then a change to the
prompt is reviewed and tested like a change to code, and when answers get
worse, you can see exactly which wording changed. Teams that treat prompts
as throwaway strings tend to lose track of why each sentence is there.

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

There is a middle case that the instruction should also cover: the
documents answer *part* of the question. "Can I take my laptop to a
conference in Japan, and will the company pay for the visa?" The equipment
policy may answer the first part, and nothing may answer the second. A good
answer gives the first part, with its source, and says plainly that the
second part is not covered. Add a sentence to the instructions: "If the
documents answer only part of the question, answer that part and say which
part is not covered."

| Question | Documents contain | A good answer |
| --- | --- | --- |
| "How many holiday days do I get?" | The answer | "28 days a year (holiday.md)." |
| "Can I bring my dog?" | Nothing relevant | "The handbook does not cover pets in the office. Please ask HR." |
| "Laptop to Japan, and the visa?" | Half the answer | The laptop rule with its source, and a clear note that visas are not covered |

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

Examples have a side effect worth watching: models copy them closely. If
every example answer is exactly two sentences long, most real answers
will be too, even when a question needs more. If every example mentions
HR, the model may start suggesting HR for questions that have nothing to
do with it. Read a batch of real answers after adding examples, and vary
the examples where the model copies too much.

## Answering in the user's language

Fernhill's handbook is in English, but some employees ask in German,
Polish, or Spanish. Models handle this well: they read the English
documents and answer in the language of the question, if you ask them to.
Add one sentence to the instructions: "Answer in the language of the
question." Without it, a model may answer in English, because most of its
context is in English.

Two cautions. Small models translate less reliably than large ones, so a
number or an exception can get lost along the way; include questions in
other languages in your test set. And names of documents and sections
should stay as they are, so the user can find them. "Quote document and
section names exactly as they are written" helps.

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

### Testing your own model

Published results describe other models on other texts. You can run a
small version of the haystack test yourself, with your model and a text of
your choice, in a few minutes. The script below hides one fact in a long
text at different positions and sizes, and checks whether the model finds
it:

```python
# needle_test.py
import sys

from llm import client, CHAT_MODEL

FACT = "The Fernhill office in Aberdeen closes early, at 3 pm, on the first Friday of every month."
QUESTION = "When does the Fernhill office in Aberdeen close early?"
ACCEPT = ("3 pm", "3pm", "3:00", "15:00")

filler = open(sys.argv[1], encoding="utf-8").read()  # any long text without the fact


def build_context(size_tokens: int, position: float) -> str:
    text = filler[: size_tokens * 4]                  # about 4 characters per token
    cut = text.rfind("\n", 0, int(len(text) * position)) + 1  # at a line break
    return text[:cut] + FACT + "\n" + text[cut:]


for size in (2_000, 8_000, 16_000):
    if len(filler) < size * 4:
        print(f"The text is too short for {size} tokens.")
        break
    for position in (0.0, 0.5, 1.0):
        response = client.chat.completions.create(
            model=CHAT_MODEL,
            temperature=0,
            messages=[
                {"role": "system", "content": "Answer from the text below.\n\n"
                 + build_context(size, position)},
                {"role": "user", "content": QUESTION},
            ],
        )
        answer = response.choices[0].message.content
        found = any(a in answer for a in ACCEPT)
        print(f"{size:>6} tokens, fact at {position:.0%}: "
              f"{'found' if found else 'MISSED'} "
              f"(server counted {response.usage.prompt_tokens} tokens)")
```

Run it with any long text file, such as a public-domain novel or a large
document of your own that does not mention Aberdeen: `python
needle_test.py novel.txt`. Raise the server's context length first, as the
warning above describes, or the larger sizes are cut off before the model
sees them; the server's token count tells you whether that happened.

Treat the result as a lower bound on difficulty. Finding one odd sentence
in a novel is easy, because it stands out. Finding the right rule among
twelve similar policies is harder. If your model misses the planted fact
at sizes you intended to use, it will certainly miss real details there.
For a fairer test, use your own test questions with the real handbook, and
see whether answers get worse as you add documents.

## Shrinking the knowledge to fit

When the documents are a little too large, two shortcuts are tempting
before you build retrieval.

**Summarise them.** Ask a model to condense each document to its rules,
and put the summaries in the prompt. This can work for documents full of
explanation and repetition. It is risky for documents full of exceptions,
amounts, and deadlines, because a summary is exactly where "except for
trips longer than five days" quietly disappears. If you summarise, have
the document owners check the summaries, and keep a test question for
every exception you care about.

**Select by topic.** Group the documents into topics, and send only the
documents of the topic a question belongs to: travel questions get the
travel and expenses policies, holiday questions get the holiday and
sick-leave policies. Choosing the topic can be done by a quick, cheap
model call, or by keywords. This is a simple form of retrieval, and it
works well when topics are clearly separated. When questions often cross
topics, it is time for the real thing.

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

You can observe the effect locally, too. Run `handbook_prompt.py` twice in
quick succession with different questions, and time both runs. While the
model stays loaded, Ollama can reuse its work on the identical beginning,
so the second answer usually starts sooner. Change one word in the
instructions, and the advantage disappears for the next request.

## Keeping the prompt up to date

Knowledge in the prompt is only as fresh as the files it was built from.
The script above reads the handbook folder on every run, which is the
easiest way to stay current: change a file, and the next question sees
the change.

In a running service, you usually build the prompt once at start-up and
keep it in memory, for speed and for caching. Then you need a way to
rebuild it when a document changes: restart the service after each
handbook update, or check the files' modification times every few minutes
and rebuild when one has changed. Whichever you choose, write down where
the documents come from, and who is responsible for copying a new version
there. Chapter 14 shows how an unnoticed failure of exactly this step can
leave an assistant answering from last year's policy.

## A conversation over the handbook

The script above answers one question and stops. An assistant holds a
conversation, and with the whole handbook in the prompt, conversations
work almost by themselves: every follow-up is asked with all the
documents still in view. "And how many days can I carry over?" needs no
search to find the right policy, because nothing was ever left out. This
is one of the quiet advantages of the prompt approach over retrieval,
where follow-ups need extra work (Chapter 09).

Combine `handbook_prompt.py` with the conversation loop of Chapter 02:
keep the system prompt with the documents as the first message, append
each question and answer, and trim old turns as the conversation grows.
Two details matter here. The system prompt, documents included, must stay
exactly the same from turn to turn, so that prompt caching can reuse it;
trimming should remove old *turns*, never touch the system message. And
the token budget from the start of this chapter now has to hold the
conversation as well as the handbook. With 20,000 tokens of documents in
a 32,000-token context, a long conversation reaches the limit sooner than
you might expect; watch `prompt_tokens` grow, as you did in Chapter 02.

## Variants per user

Knowledge in the prompt is the same for everyone who gets that prompt. When
there are a few variants — one handbook per country, say — build one prompt
per variant and choose it by the user's country. Each variant still caches
well.

When every user needs different knowledge — their own orders, their own
documents, their team's projects — the prompt is the wrong place.
Retrieval can filter by user (Chapter 14), and tools can look up exactly
what one user may see (Chapter 11).

## Common mistakes

| Mistake | What happens | Fix |
| --- | --- | --- |
| No "I don't know" instruction | The model fills gaps with general knowledge that looks like policy | Say what to say, what to do instead, and what not to do |
| Documents without names | Answers cannot name their source; similar policies blur together | Mark each document with a name and, ideally, a version |
| The question at the top, documents after it | Answers miss details, especially with long documents | Instructions, then documents, then the question |
| A date or user name at the start of the prompt | Caching never works; every request is slow and costly | Move changing details to the end |
| Old and new versions side by side | The model quotes the wrong one | Load only current, final versions |
| The server's context smaller than the prompt | Documents cut off without an error | Compare the server's token count with your estimate; raise the context length |
| Testing only questions the documents answer | "I don't know" is never checked, and fails in use | Include unanswerable and half-answerable questions in the test set |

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
  prompt. It is simple and nothing can be missed by a search. Budget the
  context so there is room for conversation, the answer, and growth.
- Clean the documents first: current versions only, titled and dated,
  converted to plain text, without boilerplate.
- Instructions first, marked documents next, the question last. Always say
  what to do when the documents do not contain the answer, or contain only
  part of it.
- A few varied examples teach the style and format of answers better than
  long instructions; watch for the model copying them too closely.
- Long contexts cost time and money, and models overlook more as they grow.
  Test your own model with your own documents, and check that a local
  server is not silently cutting your prompt.
- Order the prompt from stable to changing, so prompt caching can reuse the
  unchanging beginning, and rebuild the prompt whenever the documents
  change.
- Move to retrieval or tools when the knowledge is too large, changes too
  often, or differs per user.
