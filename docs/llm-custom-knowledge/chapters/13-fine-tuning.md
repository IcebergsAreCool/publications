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

## Summary

- Fine-tuning continues training on your examples and changes the model's
  behaviour in every request.
- Use it for behaviour — formats, styles, narrow tasks, small models that
  must act like large ones. Use retrieval for facts.
- Try instructions and examples in the prompt first. Fine-tune when the
  prompt is not reliable enough, or too long and costly.
- LoRA trains a small adapter instead of the whole model, with far less
  memory. QLoRA reduces memory further.
- Data quality decides the result: real inputs, correct outputs, variety,
  and a held-out test set.
- Evaluate against the untuned model and the best prompt, per category,
  and check for lost abilities.
