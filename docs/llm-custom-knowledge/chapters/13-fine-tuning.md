# 13 — Fine-tuning

!!! abstract "In short"
    - Fine-tuning continues a model's training on your own examples, and
      changes its parameters. The changed model then behaves differently in
      every request, without needing the examples in the prompt.
    - It is good at teaching *behaviour*: a format, a style, a narrow task
      such as classification, the habits of a domain. It is poor at
      teaching *facts*: fine-tuned facts are recalled unreliably, cannot be
      cited, and go stale.
    - Try prompts with instructions and examples first. Fine-tune when
      they cannot produce the behaviour reliably, or when you want a small,
      cheap model to do a narrow task well.
    - *LoRA* trains a small add-on to the model, an *adapter*, instead of
      all its parameters. It needs far less memory and produces a file of
      a few megabytes.
    - The data decides the result. A few hundred clean, varied examples
      beat thousands of sloppy ones. Evaluate the tuned model against the
      untuned one, on examples it has not seen.

Fernhill's support team receives hundreds of emails a day. Each needs a
category — billing, shipping, account — and a priority. A large hosted
model does this well with a careful prompt, but at this volume it is
expensive, and the emails contain customer data the team would rather keep
on its own servers. A small local model is cheap and private, but with the
same prompt it sorts tickets inconsistently and often ignores the required
format.

This is the situation fine-tuning is made for: a narrow, repetitive task,
with a clear right answer, where you want a small model to behave like a
specialist. This chapter explains what fine-tuning changes, when it is the
right tool, and how to do it — and why it is almost never the right way to
give a model your company's facts.

## What fine-tuning changes

Chapter 01 described training in two stages: pre-training on huge amounts
of text, then post-training on example conversations, which turns a text
continuer into an assistant. *Fine-tuning* is a third stage that you run
yourself: further training on your own examples, starting from a model
someone else has trained.

Each example is a conversation with the answer you want. Training shows the
model the conversation, compares the answer the model would write with the
one in the example, and adjusts the parameters a little towards the
example. After a few passes over a few hundred examples, the model writes
answers like the examples, for inputs like the examples.

That last phrase matters. Fine-tuning teaches a *pattern*: given input of
this kind, write output of that kind. What the model learns most reliably
is what the examples have in common — the format, the length, the tone,
the categories, the way of reasoning — because every example teaches it
again. What it learns least reliably is what appears in only one or two
examples: an individual fact.

An analogy may help. A new employee who spends a month answering support
tickets alongside an experienced colleague learns *how* tickets are
handled: the categories, the tone, the usual steps, what counts as
urgent. They do not come out of that month with a reliable memory of
every customer's order number. Fine-tuning gives a model the month of
practice. Retrieval gives it the customer's file when the ticket arrives.

## Behaviour, not facts

The most common first idea about fine-tuning is to train a model on the
company's documents so that it "knows" them. It sounds natural. It works
poorly, for reasons that follow from how training works:

| Fine-tuning facts | Why it disappoints | What RAG does instead |
| --- | --- | --- |
| Each fact appears in few examples | The model learns it weakly, and mixes it up with similar facts it learned elsewhere. It still hallucinates, now with your vocabulary. | The fact is in the context, in full, when the model answers |
| The model cannot say where a fact came from | No citations; nobody can check an answer | Every answer cites its sources |
| Facts change | Every change needs a new training run, and the old fact may linger | Re-index one document, in minutes |
| A fact must be forgotten (a mistake, a deletion request) | No reliable way to remove a fact from parameters | Delete the chunks |
| Different users may see different facts | Everyone gets the same model | Filter retrieval by permissions |

Research comparing the two has generally found the same thing: for
injecting new factual knowledge, retrieval works better than fine-tuning,
and fine-tuning on unfamiliar facts can even make a model more prone to
hallucinate.

That last finding is worth understanding, because it is counter-intuitive.
When a model is trained to produce answers containing facts it did not
know, it does not only learn those facts. It also learns the habit of
answering confidently about things it does not know — which is the
definition of hallucination. Teaching a model new facts by fine-tuning
can make it worse at the very thing you wanted to improve.

What fine-tuning *is* good at:

| Goal | Example |
| --- | --- |
| A consistent output format | Always the same JSON structure, or a fixed report layout |
| A narrow task, done reliably | Classifying tickets, extracting fields from invoices, routing requests |
| A style or tone | Replies in the company's voice; plain-language summaries for customers |
| A domain's way of writing | Clinical notes, legal drafting conventions, the structure of a bug report |
| A small model doing a large model's job | A 1-billion-parameter model that classifies as well as a hosted giant, at a fraction of the cost |
| Shorter prompts | Behaviour that otherwise needs a page of instructions and examples, in every request |

The last row hints at the alternative you should always try first. Most of
these behaviours can also be produced by a prompt with clear instructions
and a few examples (Chapter 04). If the prompt works reliably and its cost
is acceptable, you do not need fine-tuning. Fine-tune when the prompt does
not get there, or when its length makes every request too slow or too
expensive.

And the two combine: a model fine-tuned to answer in your format and to
admit when it does not know, fed with retrieved chunks at runtime, uses
each approach for what it does best.

## Before you fine-tune

Fine-tuning is a project, not a setting. It needs data, a training
environment, an evaluation, a way to serve the result, and a plan for
training again. Before you start, answer these questions honestly:

| Question | If the answer is no |
| --- | --- |
| Have you measured a prompt-only baseline on a held-out test set? | Do that first; it may be good enough, and you need it to judge the tuned model anyway |
| Is the task narrow and stable, with a clear right answer? | Fine-tuning will chase a moving target; improve the prompt instead |
| Can you collect a few hundred real, correctly labelled examples? | The tuned model will learn your mistakes; invest in data first |
| Is there a reason the prompt is not enough: cost, speed, privacy, or reliability you have measured? | Stay with the prompt |
| Do you have a plan to retrain when the task changes — a new category, a new format? | Expect the tuned model to become a liability within months |

A rough calculation often settles the cost question. If a hosted model
with a long prompt classifies 2,000 tickets a day at 3,000 tokens each,
that is six million input tokens a day, every day. A small local model
with a fine-tuned adapter and a prompt of 100 tokens costs the hardware
it runs on. Whether the difference is worth a project depends on the
provider's prices and your volume; work it out with real numbers before
deciding.

## LoRA: training an adapter

Training all of a model's parameters — *full fine-tuning* — needs a lot of
memory: the model itself, plus several times its size for the training
process. For a model of a few billion parameters, that means large,
expensive graphics cards.

*LoRA* (low-rank adaptation) avoids this. It leaves the model's parameters
untouched, and trains a small set of additional parameters next to some of
its layers, which adjust the model's output. These additional parameters
are called an *adapter*. Typically, an adapter has well under one percent
of the model's parameter count. Training needs far less memory, and the
result is a file of a few to a few hundred megabytes instead of a copy of
the whole model.

```mermaid
flowchart LR
    I[Input] --> B["Base model<br/>(frozen, unchanged)"]
    I --> AD["Adapter<br/>(small, trained)"]
    B --> S((+))
    AD --> S
    S --> O[Output]
```

At use time, you load the base model and the adapter together. You can keep
several adapters for one base model — one for tickets, one for summaries —
and choose per task. Or you can *merge* an adapter into the base model to
get a single, ordinary model.

A variant called *QLoRA* loads the base model in a compressed,
lower-precision form during training, which cuts memory needs further. It
makes fine-tuning models of several billion parameters possible on a single
consumer graphics card.

Where to train:

| Option | Notes |
| --- | --- |
| Your own computer with a graphics card | Fine for models up to a few billion parameters with LoRA or QLoRA |
| A cloud machine or notebook service with a graphics card, rented by the hour | The usual choice if you have no suitable card |
| A provider's fine-tuning service | Upload examples, get a tuned model hosted by the provider. No setup, but only for the models they offer, and your data goes to them. |

### Choosing a base model

The base model sets the ceiling. Fine-tuning sharpens what a model can
already do roughly; it does not add abilities the model lacks. Some
guidance for choosing:

- **Start small.** For classification and extraction, models below a few
  billion parameters are often enough after tuning, and they are fast and
  cheap to run. Try the smallest model that could work, and move up only
  if evaluation shows the need.
- **Use an instruction-tuned model** — one that already behaves like an
  assistant — rather than a base model from pre-training alone. It already
  follows the chat format, and your examples only need to teach the task.
- **Match the languages.** A model that writes poor German will not
  become fluent from a few hundred German tickets.
- **Check the license.** Open models come with licenses that differ in
  what they allow, especially for commercial use and for distributing
  tuned versions.
- **Plan for the model's lifetime.** When a better base model appears, you
  will want to train a new adapter on it. Keep your data and training
  script ready for that; the adapter itself only works with the base model
  it was trained on.

## Preparing the data

The data matters more than any setting. Each example is a conversation: the
input as it will arrive in real use, and the output you want. For a
classifier, the *prompt–completion* format separates the two clearly, and
lets training focus on the completion:

```json
{"prompt": [{"role": "system", "content": "Classify the support ticket."}, {"role": "user", "content": "I was charged twice for order A-1042."}], "completion": [{"role": "assistant", "content": "{\"category\": \"billing\", \"priority\": \"high\"}"}]}
{"prompt": [{"role": "system", "content": "Classify the support ticket."}, {"role": "user", "content": "Can I change the delivery address for A-1043?"}], "completion": [{"role": "assistant", "content": "{\"category\": \"shipping\", \"priority\": \"normal\"}"}]}
```

What makes a good training set:

- **Real inputs.** Use real tickets, emails, or documents, with personal
  data removed or replaced. Examples you invent are cleaner and more uniform
  than reality, and the model learns that.
- **Correct outputs.** Every wrong label teaches the wrong behaviour. Have
  someone who knows the task check the outputs, especially if a model wrote
  them.
- **Variety.** Short and long, polite and angry, typos, several languages
  if your users write in several, and the rare categories as well as the
  common ones. The model only learns what the examples show.
- **Enough, but no more than you can check.** For a narrow task, a few
  hundred good examples often suffice. Start there, measure, and add
  examples where the model fails.
- **A held-out test set.** Keep a share of the examples — 10 to 20 percent
  — out of training, and use it only to evaluate. A model always looks good
  on the examples it was trained on.

### From a spreadsheet to training data

Labelled examples often start life as a spreadsheet or an export from the
ticket system. This script turns a CSV file with the columns `text`,
`category`, and `priority` into training data, and does three things on
the way: it masks obvious personal data, drops duplicates, and counts the
examples per category, so that you see the balance before training:

```python
# prepare_tickets.py
import csv
import json
import random
import re
from collections import Counter

SYSTEM = "Classify the support ticket."
EMAIL = re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+")
PHONE = re.compile(r"\+?\d[\d /-]{7,}\d")


def mask(text: str) -> str:
    return PHONE.sub("[phone]", EMAIL.sub("[email]", text))


examples, seen = [], set()
with open("tickets.csv", encoding="utf-8", newline="") as f:
    for row in csv.DictReader(f):
        text = mask(" ".join(row["text"].split()))
        if text.lower() in seen:
            continue  # an exact duplicate
        seen.add(text.lower())
        label = json.dumps({"category": row["category"], "priority": row["priority"]})
        examples.append({
            "prompt": [{"role": "system", "content": SYSTEM},
                       {"role": "user", "content": text}],
            "completion": [{"role": "assistant", "content": label}],
        })

random.seed(42)
random.shuffle(examples)
cut = len(examples) // 10  # keep 10 percent for testing
for name, part in (("tickets-test.jsonl", examples[:cut]), ("tickets.jsonl", examples[cut:])):
    with open(name, "w", encoding="utf-8") as out:
        out.writelines(json.dumps(e, ensure_ascii=False) + "\n" for e in part)

counts = Counter(json.loads(e["completion"][0]["content"])["category"] for e in examples)
print(f"{len(examples)} examples:", dict(counts.most_common()))
```

The test file is written separately and never used in training, so it can
evaluate the tuned model's real answers later in this chapter. The masking
is deliberately simple. It catches email addresses and phone numbers, and
misses names, addresses, and anything unusual; Chapter 14 discusses
personal data in more depth. Read a sample of the masked texts before you
train on them.

The category counts often bring a surprise. If 70 percent of tickets are
shipping and 2 percent are account questions, the model sees few account
examples and learns them poorly. Collect more examples of the rare
categories, if you can; otherwise, at least measure them separately, as
the evaluation below does.

### Examples written by a larger model

When labelled examples are scarce, a common shortcut is to have a large,
capable model label real inputs — or write examples — and to train a
small model on the result. This is sometimes called *distillation*: the
small model learns to imitate the large one on a narrow task. It works
well, and it brings two obligations. First, a person still checks the
labels, because the small model will faithfully learn the large model's
mistakes. Second, check the terms of the provider whose model writes the
examples; some restrict using their models' output to train other models.

## Training with TRL and PEFT

Hugging Face's TRL library provides the training loop, and its PEFT
library provides LoRA. Install them with
`pip install trl peft datasets`. The following script trains a LoRA
adapter for ticket classification from a file `tickets.jsonl` with examples
like the ones above:

```python
# finetune_lora.py
import os

from datasets import load_dataset
from peft import LoraConfig
from trl import SFTConfig, SFTTrainer

BASE_MODEL = os.environ.get("BASE_MODEL", "Qwen/Qwen3-0.6B")

dataset = load_dataset("json", data_files="tickets.jsonl", split="train")
dataset = dataset.train_test_split(test_size=0.1, seed=42)

trainer = SFTTrainer(
    model=BASE_MODEL,
    train_dataset=dataset["train"],
    eval_dataset=dataset["test"],
    args=SFTConfig(
        output_dir="ticket-classifier",
        num_train_epochs=3,
        per_device_train_batch_size=4,
        learning_rate=2e-4,
        max_length=512,
        logging_steps=10,
        eval_strategy="epoch",
        save_strategy="epoch",
    ),
    peft_config=LoraConfig(
        r=16,
        lora_alpha=32,
        lora_dropout=0.05,
        target_modules="all-linear",
        task_type="CAUSAL_LM",
    ),
)
trainer.train()
trainer.save_model("ticket-classifier/final")  # saves only the small adapter
```

The base model is downloaded from the Hugging Face Hub, a public
repository of models, on the first run. Ollama's models are packaged for
running, not training, so training uses the original model files.

The `train_test_split` inside the script sets aside a further tenth of the
training file, which training uses to report the *evaluation loss* after
each epoch. That is a different job from `tickets-test.jsonl`: the loss
tells you whether training is going well; the separate test file tells
you, at the end, whether the tuned model classifies real tickets
correctly.

The settings, in plain words:

| Setting | Meaning | Starting point |
| --- | --- | --- |
| `num_train_epochs` | How many times training goes through all examples | 1–3. More risks *overfitting*: the model memorises the examples instead of learning the pattern. |
| `per_device_train_batch_size` | How many examples are processed together in one step | As large as memory allows; 4–16 |
| `learning_rate` | How large each adjustment is | 1e-4 to 2e-4 for LoRA; much lower for full fine-tuning |
| `max_length` | Longest example, in tokens; longer ones are cut | Long enough for your longest real input and output |
| `eval_strategy` | When to measure the loss on the held-out examples | Once per epoch |
| `r` | The size of the adapter: how much it can learn | 8–32 |
| `lora_alpha` | How strongly the adapter affects the output | Often twice `r` |
| `target_modules` | Which layers get an adapter | `"all-linear"` is a robust default |

With a prompt–completion dataset, TRL computes the training signal only on
the completion, the part you want the model to learn to write, not on the
system prompt and ticket text.

!!! note "Training without a graphics card"
    By default, training expects a graphics card. On a computer without
    one, add `use_cpu=True, bf16=False` to the `SFTConfig`. Training is then
    very slow, and only practical for tiny models, but good for checking
    that your data and script work before you rent a machine.

During training, the script reports the *loss*: a measure of how far the
model's answers are from the examples, which should fall. Here is the
output of a test run on a laptop without a graphics card, with a tiny
model (`HuggingFaceTB/SmolLM2-135M-Instruct`, set via `BASE_MODEL`), sixty
example tickets, and the CPU settings above (shortened):

```text
{'loss': '0.4063', ..., 'mean_token_accuracy': '0.9111', 'epoch': '1.429'}
{'loss': '0.103', ..., 'mean_token_accuracy': '0.9745', 'epoch': '2.143'}
{'loss': '0.02948', ..., 'mean_token_accuracy': '0.9915', 'epoch': '2.857'}
{'eval_loss': '0.01083', ..., 'epoch': '3'}
```

The training loss falls, and so does the loss on the held-out examples
(`eval_loss`). If the training loss kept falling while the evaluation loss
rose, the model would be memorising its examples: stop earlier, or add
more varied data. The saved adapter was 19 MB.

### When training goes wrong

Most problems in a first training run show up in the loss or in the first
few answers. A few common ones:

| What you see | Likely cause | What to try |
| --- | --- | --- |
| The process stops with an out-of-memory error | The model, batch, or examples are too large for the card | A smaller batch size; a shorter `max_length`; QLoRA; a smaller model |
| The loss hardly falls | Learning rate too low, or labels that contradict each other | Check a sample of labels; raise the learning rate a little |
| The loss jumps around or rises | Learning rate too high | Lower it, for example to 1e-4 |
| Training loss near zero, evaluation loss rising | Overfitting: the model memorises the examples | Fewer epochs; more and more varied examples |
| The tuned model writes the format, but ignores the input | Too little variety; one label dominates | Balance the categories; add hard examples |
| The tuned model forgets how to stop, or repeats itself | The completions lack the end-of-turn marker the model expects | Use the chat format through TRL as above, rather than plain text |

Change one setting at a time, and keep a note of each run's settings and
results. The habit is the same as for RAG in Chapter 10: without a record,
you cannot tell which change helped.

## Using the adapter

Load the base model with the adapter, and generate as with any model:

```python
# use_adapter.py
import sys

from peft import AutoPeftModelForCausalLM
from transformers import AutoTokenizer

ADAPTER = "ticket-classifier/final"

tokenizer = AutoTokenizer.from_pretrained(ADAPTER)
model = AutoPeftModelForCausalLM.from_pretrained(ADAPTER)  # base model + adapter

messages = [
    {"role": "system", "content": "Classify the support ticket."},
    {"role": "user", "content": " ".join(sys.argv[1:]) or "My parcel arrived crushed."},
]
inputs = tokenizer.apply_chat_template(
    messages, add_generation_prompt=True, return_dict=True, return_tensors="pt"
)
output = model.generate(**inputs, max_new_tokens=50, do_sample=False)
print(tokenizer.decode(output[0][inputs["input_ids"].shape[1]:], skip_special_tokens=True))
```

The adapter records which base model it belongs to, so loading it fetches
both. `do_sample=False` always picks the most likely token, the equivalent
of temperature 0. The slicing at the end prints only the newly written
tokens, not the prompt.

Here is the tiny test model, before and after training, on three tickets
it had not seen:

| Ticket | Untuned base model | With the adapter |
| --- | --- | --- |
| "I was charged twice for order A-2001." | A rambling reply that invents a second order, "B-1000" | `{"category": "billing", "priority": "high"}` |
| "How do I reset my password?" | Step-by-step instructions for resetting a password in a web browser | `{"category": "account", "priority": "normal"}` |
| "My parcel arrived crushed." | A confused comment on the word "crushed" | `{"category": "shipping", "priority": "normal"}` |

A model with 135 million parameters, after four minutes of training on a
laptop, reliably writes the format and picks sensible categories. The third
row shows the limit of the training data: in the sixty examples, only
parcels described as "damaged" had high priority, so "crushed" did not
trigger it. The model learned the examples, not the intention behind them.
More varied examples — "broken", "smashed", "arrived in pieces" — are the
fix, not more training.

### Serving the tuned model

For production, there are several ways to run the result:

- **Merge and export.** `model.merge_and_unload()` folds the adapter into
  the base model; save the result with `save_pretrained`, and you have an
  ordinary model that any serving software can load.
- **Ollama.** Ollama can import fine-tuned models: either an adapter on top
  of a matching base model, for the model families it supports for this, or
  a merged model. The
  [Ollama import documentation](https://docs.ollama.com/import) lists the
  steps and supported families. Once imported, the model works with the
  OpenAI-compatible API, and all the code in this book.
- **A serving engine** such as vLLM, which can serve many adapters on one
  base model.

## Evaluating a fine-tuned model

Evaluate the tuned model the way Chapter 10 evaluates a RAG system: on
held-out examples, with metrics that fit the task, compared against a
baseline.

| Compare | To learn |
| --- | --- |
| Tuned model vs. the same model with your best prompt | Whether fine-tuning was worth it at all |
| Tuned model vs. a large hosted model with a prompt | Whether the small model is good enough to replace the large one |
| This training run vs. the previous one | Whether more data or other settings helped |

For a classifier, measure accuracy per category, not just overall: a model
can score 95 percent by getting the common categories right and every rare
one wrong. For generated text, use a judge (Chapter 10), checked against
human grades. And check what the model may have *lost*: fine-tuning on a
narrow task can weaken a model's general abilities, such as following other
instructions. If the tuned model will do more than its narrow task, test
that too.

### A classifier evaluation

Once a tuned model is imported into Ollama, or served by any
OpenAI-compatible server, the same script can evaluate it and the prompted
baseline, so the comparison is fair. It reads the held-out test file,
optionally replaces the system prompt — the baseline needs full
instructions and examples, the tuned model only the short one it was
trained with — and reports accuracy per category and how often the reply
was not valid JSON:

```python
# eval_classifier.py
import json
import os
import sys
from collections import Counter

from llm import client

MODEL = os.environ.get("CLASSIFIER_MODEL", "qwen3.5:4b")
cases = [json.loads(line) for line in open(sys.argv[1], encoding="utf-8")]
system = open(sys.argv[2], encoding="utf-8").read() if len(sys.argv) > 2 else None

correct, total, bad_format = Counter(), Counter(), 0
for case in cases:
    messages = case["prompt"]
    if system:  # replace the short training prompt with full instructions
        messages = [{"role": "system", "content": system}] + [
            m for m in messages if m["role"] != "system"]
    expected = json.loads(case["completion"][0]["content"])
    reply = client.chat.completions.create(
        model=MODEL, messages=messages, temperature=0
    ).choices[0].message.content
    try:
        got = json.loads(reply)
    except json.JSONDecodeError:
        got, bad_format = {}, bad_format + 1
    if not isinstance(got, dict):
        got = {}
    total[expected["category"]] += 1
    correct[expected["category"]] += got.get("category") == expected["category"]

print(f"{MODEL}: {sum(correct.values())}/{len(cases)} correct, "
      f"{bad_format} replies were not valid JSON")
for category in sorted(total):
    print(f"  {category:10} {correct[category]}/{total[category]}")
```

Run it twice, with the prompted base model and with the tuned one:

```bash
CLASSIFIER_MODEL=qwen3.5:4b python eval_classifier.py tickets-test.jsonl full_prompt.txt
CLASSIFIER_MODEL=ticket-classifier python eval_classifier.py tickets-test.jsonl
```

Here `full_prompt.txt` holds your best prompt for the base model — the
categories, their definitions, the output format, and a few examples —
and `ticket-classifier` is the name you gave the tuned model when you
imported it into Ollama. If the tuned small model is as accurate as the
prompted larger one, with no format failures, the project has done its
job. If it is not, the per-category lines show where to add examples.

### How many examples are enough?

"A few hundred" is a starting point, not an answer. Your own data can tell
you more precisely, with a simple experiment called a *learning curve*:
train the same model on growing shares of your training examples — say
100, 200, and 400 — and evaluate each on the same held-out test file.

| Training examples | Accuracy on held-out tickets (illustrative) |
| --- | --- |
| 100 | 78 % |
| 200 | 86 % |
| 400 | 89 % |

Read the shape, not the numbers. If accuracy still climbs steeply from
200 to 400, more examples will probably help further, and collecting them
is the best use of your time. If it has flattened, more of the same kind
of examples will not help much; look at the failures instead, per
category, and add examples of the specific cases that go wrong. A curve
that flattens far below your target suggests the task, the labels, or the
base model is the problem, not the amount of data.

The experiment costs three training runs, which for a small model and a
LoRA adapter is an afternoon. It replaces a guess about the size of the
next data-collection effort with a measurement.

### A realistic timeline

For a first fine-tuning project like the ticket classifier, the time goes
mostly to data and evaluation, not training:

| Step | Share of the effort |
| --- | --- |
| Measuring the prompt-only baseline | Small |
| Collecting, cleaning, masking, and labelling examples | The largest share, often more than half |
| Training runs, including the learning curve | Small, mostly waiting |
| Evaluating against the baseline, reading failures, adding examples | Large |
| Serving the model, and setting up retraining | Moderate, once |

Teams that plan the project as "a week of training" are usually surprised;
teams that plan it as "a few weeks of data work, with some training at the
end" usually are not.

## Other things you can fine-tune

This chapter has been about tuning a chat model for a task. Two other
kinds of fine-tuning come up in knowledge systems, and one of them is
often more useful than tuning the chat model.

**Embedding models and rerankers.** The retrieval models of Chapters 07
and 08 can be fine-tuned too, on pairs of questions and the chunks that
answer them. A tuned embedding model learns your vocabulary: that "LOG-BER"
is a team, that "the portal" is the intranet, that "E-4021" belongs with
badge readers. When your test set shows retrieval failing on local terms
that hybrid search does not fix, this is the fine-tuning to consider. The
`sentence-transformers` library supports training both kinds of model.
The pairs can come from your test set's development part and from real
questions with the chunks users found helpful — never from the held-out
questions you use to measure the result.

**Answering from sources.** The grounded behaviour of Chapter 09 —
answer only from the given sources, quote them, decline when they are
silent — is itself a behaviour, and therefore something fine-tuning can
teach. The training examples are prompts with retrieved chunks, some of
them relevant and some deliberately not, and answers that quote the right
chunk or decline. Research on this idea, sometimes under the name *RAFT*
(retrieval-augmented fine-tuning), reports that models tuned this way
use their sources more faithfully and are less distracted by irrelevant
chunks. It is worth considering when a small model follows the grounding
rules of Chapter 09 unreliably and a larger model is not an option.
Notice what it does not do: the facts still come from retrieval at the
moment of the question. The tuning only teaches the model how to read
them.

**Preference tuning.** Instead of examples of the right answer, you give
pairs of answers — a better one and a worse one — and the model learns to
prefer the better kind. Methods such as *DPO* (direct preference
optimisation) do this, and TRL supports them. It is useful when the right
answer is hard to write but easy to recognise, such as the tone of a
reply. For most knowledge systems, it is a later refinement, not a
starting point.

## Risks to keep in mind

Fine-tuning has a few risks that the other approaches do not:

- **Personal data in the parameters.** A model can memorise parts of its
  training data and reproduce them later, word for word, for anyone who
  asks the right question. Remove personal data before training. Once it
  is in the parameters, there is no reliable way to delete it except
  training again without it — which matters when someone asks for their
  data to be erased (Chapter 14).
- **Forgetting.** Training on a narrow task can weaken other abilities.
  A model tuned only on ticket classification may get worse at following
  other instructions. If it must do more than one thing, include examples
  of the other things, or keep it separate.
- **A frozen snapshot.** The tuned model reflects the task as it was when
  you collected the data. When categories, products, or rules change, it
  keeps doing the old thing confidently until you train again.
- **Maintenance.** Every tuned model is something to retrain, re-evaluate,
  and redeploy, each time the task or the base model changes. Count that
  work when you compare fine-tuning with a longer prompt.

## Summary

- Fine-tuning continues training on your examples and changes the model's
  behaviour in every request. It gives a model practice, not a reference
  library.
- Use it for behaviour — formats, styles, narrow tasks, small models that
  must act like large ones. Use retrieval for facts; fine-tuning on new
  facts can even increase hallucination.
- Try instructions and examples in the prompt first, and measure them.
  Fine-tune when the prompt is not reliable enough, or too long and costly,
  and when you have the data and a plan to retrain.
- LoRA trains a small adapter instead of the whole model, with far less
  memory. QLoRA reduces memory further. Choose a small, instruction-tuned
  base model with a suitable license.
- Data quality decides the result: real inputs, correct outputs, variety,
  balanced categories, masked personal data, and a held-out test set.
- Evaluate against the untuned model and the best prompt, per category,
  with the same script, and check for lost abilities.
- Embedding models and rerankers can be fine-tuned too, and often help a
  knowledge system more than tuning the chat model.
