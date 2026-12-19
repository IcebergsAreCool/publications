# 10 — Evaluating a RAG system

!!! abstract "In short"
    - A RAG system can be measured, and must be: changes that help some
      questions often hurt others, and only a test set shows the balance.
    - A test set is a list of realistic questions, each with the expected
      answer and the sources that contain it. Include questions the
      documents cannot answer.
    - Measure retrieval and answers separately. *Hit rate* and *MRR* say
      whether the search finds the right sources. *Correctness* and
      *groundedness* say whether the answer uses them well.
    - A model can grade answers, as a *judge*. Check its grades against
      your own on a sample before you trust it.
    - Run the evaluation after every change, and read the failures, not
      just the scores.

The team behind Fernhill's assistant switched to a new embedding model last
week. Answers felt better: the questions they tried by hand all worked.
Three days later, complaints arrived. Questions about travel expenses, which
had worked before, now returned the meal allowance policy. Nobody had tried
those questions with the new model.

This happens to every team that tests by hand. There are too many kinds of
questions to try after every change, and people try the ones they remember,
which are usually the ones that worked. Each technique in Chapters 06 to 09
— chunk sizes, embedding models, hybrid search, reranking, prompt wording —
helps some questions and can hurt others. The only way to know the net
effect is to measure it.

This chapter shows how, with a test set, a few metrics, and a model to help
with grading.

## The test set

A *test set* is a list of questions with what a good system should do for
each. It is the most valuable thing you will build for a knowledge system,
more valuable than any single technique, because it tells you which
techniques work for you.

Each entry has a question, the expected answer, and the sources that
contain it. Here is a small test set for the policies of Chapter 06, as a
file with one JSON object per line (*JSON Lines*, `.jsonl`):

```json
{"id": "q1", "question": "How many days of holiday do full-time staff get?", "answer": "28 days per year.", "sources": ["Holiday policy > Entitlement"]}
{"id": "q2", "question": "Do unused holiday days expire?", "answer": "Up to 5 days can be carried over; they expire on 31 March.", "sources": ["Holiday policy > Carry-over"]}
{"id": "q3", "question": "Can I take first class on the train?", "answer": "Only for journeys over four hours or with a medical certificate.", "sources": ["Travel policy > Train travel"]}
{"id": "q4", "question": "Which class do managers fly within Europe?", "answer": "Economy class.", "sources": ["Travel policy > Air travel > Short-haul flights"]}
{"id": "q5", "question": "Will the company pay for my cab?", "answer": "Taxi costs are reimbursed only with a receipt.", "sources": ["Travel policy > Taxis"]}
{"id": "q6", "question": "Can I work from abroad for a month?", "answer": null, "sources": []}
```

The sources are identified here by section, which is unique in this small
collection. In a real one, use stable chunk or document IDs (Chapter 06).
The last question has no answer in the documents: the expected behaviour
is to say so.

### Where the questions come from

| Source | Strength | Weakness |
| --- | --- | --- |
| Real questions from users, logs, or a support inbox | The questions people actually ask, in their words | You may not have any before launch |
| People who know the documents | Good coverage of important topics; correct answers | They phrase questions like the documents do, which is too easy |
| A model, given a chunk, asked to write a question it answers | Fast; many questions; known source | Questions copy the chunk's wording, which is too easy; check and rephrase them |

The best test sets mix all three, and grow over time: every failure a user
reports becomes a new test question. Aim for variety rather than size:

- **Wordings**: formal, colloquial, with typos, with synonyms the documents
  do not use (like "cab" for "taxi").
- **Kinds**: simple facts, questions that need two sources, comparisons,
  questions with codes and names.
- **Unanswerable questions**: about one in five, on topics close to your
  documents, so the system is tempted to answer anyway.
- **Every important topic**: at least a few questions each.

Fifty well-chosen questions are enough to start and catch most regressions.
A few hundred give results you can compare with more confidence.

## Measuring retrieval

Measure retrieval on its own first. If the right sources are not found, the
answer cannot be right, and no prompt will fix it. And retrieval metrics
are cheap: no model has to write or grade anything.

Two metrics cover most needs:

| Metric | Question it answers | Calculation per question |
| --- | --- | --- |
| *Hit rate* at *k* | How often is an expected source among the top *k* results? | 1 if any expected source is in the top *k*, else 0 |
| *MRR* (mean reciprocal rank) at *k* | How high up is the first expected source? | 1 / rank of the first expected source (1, ½, ⅓, …); 0 if not in the top *k* |

Both are averaged over all answerable questions. Choose *k* to match what
your system sends to the model: if the prompt gets the top five chunks,
hit rate at five tells you how often the model receives what it needs.
(Hit rate is also called *recall at k* when each question has one expected
source.)

Here is an evaluation script. The search under test is a simple keyword
search over the policies; replace the `search` function with yours.

```python
# eval_retrieval.py
import json
import re
from pathlib import Path

from rank_bm25 import BM25Okapi

from chunk_markdown import chunk_file

# --- The search under test: replace with your own -------------------------
chunks = [c for p in sorted(Path("policies").glob("*.md")) for c in chunk_file(p)]
bm25 = BM25Okapi([re.findall(r"\w+", c["text"].lower()) for c in chunks])


def search(question: str, k: int) -> list[str]:
    """Return the sections of the top k chunks."""
    scores = bm25.get_scores(re.findall(r"\w+", question.lower()))
    ranked = sorted(range(len(chunks)), key=lambda i: scores[i], reverse=True)
    return [chunks[i]["section"] for i in ranked[:k]]


# --- The evaluation --------------------------------------------------------
K = 2
cases = [json.loads(line) for line in Path("testset.jsonl").read_text().splitlines()]
answerable = [c for c in cases if c["sources"]]

hits, reciprocal_ranks = 0, []
for case in answerable:
    results = search(case["question"], K)
    ranks = [results.index(s) + 1 for s in case["sources"] if s in results]
    if ranks:
        hits += 1
        reciprocal_ranks.append(1 / min(ranks))
    else:
        reciprocal_ranks.append(0.0)
        print(f"MISS {case['id']}: {case['question']}")
        print(f"     expected {case['sources']}, got {results}")

print(f"\nhit rate@{K}: {hits / len(answerable):.2f}")
print(f"MRR@{K}:      {sum(reciprocal_ranks) / len(answerable):.2f}")
```

```text
MISS q5: Will the company pay for my cab?
     expected ['Travel policy > Taxis'], got ['Travel policy', 'Travel policy > Train travel']

hit rate@2: 0.80
MRR@2:      0.80
```

The scores matter less than the miss. Keyword search does not know that a
cab is a taxi, exactly the weakness Chapter 08 described, and the test set
caught it. Adding vector search (hybrid search) should fix q5; running the
script again would prove it, and show whether the change broke anything
else.

Always print the failures. A hit rate of 0.80 tells you that something is
wrong; the list of misses tells you what.

## Measuring answers

Good retrieval is necessary, not sufficient. The model may still ignore
the right chunk, combine chunks wrongly, or answer an unanswerable question.
Answer quality has several aspects, and it pays to measure them separately:

| Aspect | Question | Needs |
| --- | --- | --- |
| Correctness | Does the answer agree with the expected answer? | The reference answer |
| Groundedness (also *faithfulness*) | Is every statement supported by the sources the model was given? | The sources |
| Abstention | Did the system decline exactly the unanswerable questions? | Which questions are unanswerable |
| Citations | Do the quotes appear in their sources, and support the answer? | The sources |

Some of these can be checked with code. Abstention is a comparison of the
`answered` field of Chapter 09 with whether the test case has an answer.
Quotes can be checked with `unsupported_quotes` from the same chapter.
Correctness and groundedness need judgement: "28 days per year" and
"twenty-eight days annually" are the same answer, and no string comparison
will tell you so.

### A model as judge

Grading hundreds of answers by hand after every change is not practical.
Instead, you can ask a model to grade them. This is called *LLM-as-judge*:
the judge model gets the question, the reference answer, the sources, and
the system's answer, and returns a grade.

```python
# judge.py
from typing import Literal

from pydantic import BaseModel

from llm import client

JUDGE_MODEL = "qwen3.5:9b"  # ideally larger than the model being judged

PROMPT = """\
You are grading an answer given by a question-answering system.

<question>{question}</question>
<reference_answer>{reference}</reference_answer>
<sources_given_to_the_system>
{sources}
</sources_given_to_the_system>
<system_answer>{answer}</system_answer>

Grade two things.
1. correctness: does the system answer agree with the reference answer?
   "correct" if it states the same facts (wording may differ), "partial" if
   it misses or adds something important, "incorrect" if it contradicts the
   reference or answers something else. If the reference answer is "none",
   the correct behaviour is to say that the sources do not answer the
   question.
2. grounded: is every statement in the system answer supported by the
   sources? Answer false if any statement is not.

Explain your reasoning briefly before giving the grades."""


class Verdict(BaseModel):
    reasoning: str
    correctness: Literal["correct", "partial", "incorrect"]
    grounded: bool


def judge(question: str, reference: str | None, sources: list[str], answer: str) -> Verdict:
    completion = client.chat.completions.parse(
        model=JUDGE_MODEL,
        temperature=0,
        messages=[{"role": "user", "content": PROMPT.format(
            question=question,
            reference=reference or "none",
            sources="\n\n".join(sources),
            answer=answer,
        )}],
        response_format=Verdict,
    )
    return completion.choices[0].message.parsed


if __name__ == "__main__":
    verdict = judge(
        question="Which class do managers fly within Europe?",
        reference="Economy class.",
        sources=["Within Europe, book economy class. This also applies to managers."],
        answer="Managers may fly business class with approval.",
    )
    print(verdict)
```

A capable judge grades this answer `incorrect` and not grounded, with
reasoning that the sources say economy class and mention no approval.

Details that make judges more reliable:

- **Reasoning first.** The `reasoning` field comes before the grades in the
  schema, so the model writes its reasoning before deciding. Grades given
  after reasoning are more consistent, and the reasoning helps you
  understand disagreements.
- **Simple scales.** Three levels or yes/no, each with a definition. Scales
  from 1 to 10 produce numbers that drift and are hard to interpret.
- **One question per aspect.** Correctness and groundedness are graded
  separately, because an answer can be correct but not grounded (the model
  knew it), or grounded but wrong (the source was outdated).
- **A strong judge.** Use a model at least as capable as the one being
  judged, and ideally from a different family, since models tend to rate
  answers in their own style more kindly.

!!! warning "Check the judge"
    A judge is a model, and models make mistakes. Before you trust its
    grades, grade thirty or fifty answers yourself, and compare. If you
    disagree often, improve the judge's prompt — usually the definitions of
    each grade — until you mostly agree. Repeat this check when you change
    the judge model. Libraries for evaluating RAG systems, such as Ragas,
    offer ready-made judge prompts for these aspects; check them against
    your own grades the same way.

## Running evaluations

Put it together into one script that runs every test question through the
whole system, and records for each: the retrieved sources, the answer, the
grades, the time taken, and the tokens used. In outline:

```python
results = []
for case in cases:
    chunks = search(case["question"])
    result = answer(case["question"], chunks)              # Chapter 09
    verdict = judge(case["question"], case["answer"],
                    [c["text"] for c in chunks], result.answer)
    results.append({
        "id": case["id"],
        "hit": any(s in [c["section"] for c in chunks] for s in case["sources"]),
        "answered": result.answered,
        "should_answer": case["answer"] is not None,
        "correctness": verdict.correctness,
        "grounded": verdict.grounded,
    })
```

Then summarise: hit rate, share of correct answers, share of grounded
answers, and how often the system declined correctly and wrongly. Save
each run's results with a note of what changed, so that you can compare
runs.

How to use the results:

- **Compare against the previous run, question by question.** An overall
  score that stays the same can hide five questions that got better and
  five that got worse. List both.
- **Read the failures.** For each failed question, decide where it failed:
  retrieval (the right chunk was not found), generation (it was found but
  misused), or the test case itself (the expected answer was wrong — this
  happens more often than you would think).
- **Expect some noise.** Models do not answer identically every time, even
  at temperature 0, and judges vary too. A difference of one or two
  questions out of fifty may be chance. Run important comparisons more than
  once.
- **Run it on every change.** New chunk size, new prompt, new model, new
  documents. Make it a step that has to pass before a change goes live, like
  the tests of any other software.

## What to measure, by question

| You want to know… | Measure |
| --- | --- |
| Does the search find the right sources? | Hit rate and MRR at *k* |
| Does reranking help? | MRR before and after reranking |
| Are answers right? | Correctness, graded by a checked judge |
| Does the model stick to its sources? | Groundedness; quote checks |
| Does it admit when it does not know? | Correct and incorrect abstentions |
| Is it fast and affordable enough? | Time and tokens per question (Chapter 15) |
| Do real users find it useful? | Feedback and logs in production (Chapter 15) |

## Summary

- Without measurement, every change is a guess. Build a test set first,
  and keep growing it.
- A test set holds realistic questions, expected answers, and their
  sources, including questions the documents cannot answer.
- Measure retrieval with hit rate and MRR, cheaply and without models.
- Measure answers for correctness, groundedness, abstention, and citations.
  Use a model as judge, but check it against your own grades.
- Run the evaluation on every change, compare question by question, and
  read the failures.
