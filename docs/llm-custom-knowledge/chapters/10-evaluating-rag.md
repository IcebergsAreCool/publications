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
with grading. By its end, you will have scripts that measure retrieval in
seconds, measure answers in minutes, compare two versions of your system
question by question, and run as automatic tests before a change goes
live.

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

Keep the test set in version control, next to the code and the prompt.
Every change to it should be as deliberate as a change to the code: a new
question because a user found a failure, a corrected answer because a
policy changed. When a policy changes, the test set changes with it — an
outdated expected answer makes a correct system look broken.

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

### Generating questions with a model

When you have documents but no real questions yet, a model can write a
first draft of the test set. Ask it, for a sample of chunks, to write a
question that the chunk answers, in the words a user would use, together
with the answer:

```python
# generate_questions.py
import json
import random
from pathlib import Path

from pydantic import BaseModel

from chunk_markdown import chunk_file
from llm import client, CHAT_MODEL

PROMPT = """\
Here is a passage from a company document:

<passage>
{text}
</passage>

Write one question that an employee might type into a chat assistant, and
that this passage answers. Write it the way people really type: short,
informal, and in your own words. Do not copy phrases from the passage.
Then give the answer, based only on the passage."""


class Generated(BaseModel):
    question: str
    answer: str


chunks = [c for p in sorted(Path("policies").glob("*.md")) for c in chunk_file(p)]
random.seed(1)
with open("generated.jsonl", "w", encoding="utf-8") as out:
    for number, chunk in enumerate(random.sample(chunks, min(20, len(chunks))), start=1):
        completion = client.chat.completions.parse(
            model=CHAT_MODEL,
            temperature=0.7,  # some variety in the wording
            messages=[{"role": "user", "content": PROMPT.format(text=chunk["text"])}],
            response_format=Generated,
        )
        item = completion.choices[0].message.parsed
        out.write(json.dumps({
            "id": f"g{number}", "question": item.question, "answer": item.answer,
            "sources": [chunk["section"]], "checked": False,
        }, ensure_ascii=False) + "\n")
```

The `checked` field is a reminder that every generated case needs a
person's review before it joins the test set. Read each one and fix what
is wrong: questions that are too easy because they still echo the
passage, answers that miss a condition, questions that several sections
could answer (add them all to `sources`). Throw away the ones that no
real person would ask. Generated questions cannot replace real ones; they
are scaffolding until real ones arrive.

### Do not tune on the test set alone

There is a trap in having one test set. If you change the prompt, the chunk
size, and the reranker until every question in the set passes, you may
have built a system that is very good at those fifty questions and no
better at the next fifty. This is called *overfitting*, and it happens to
careful teams too.

A simple defence: split the questions. Use most of them, the
*development set*, while you work. Keep a smaller part, the *held-out
set*, aside, and run it only occasionally, to check that improvements on
the development set carry over. If the development score rises and the
held-out score does not, you are tuning to the questions rather than
improving the system.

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

A small worked example shows how the two differ. Suppose three questions,
and the expected source appears at rank 1, rank 3, and not at all in the
top five:

| Question | Rank of expected source | Hit at 5 | Reciprocal rank |
| --- | --- | --- | --- |
| A | 1 | 1 | 1.00 |
| B | 3 | 1 | 0.33 |
| C | — | 0 | 0.00 |
| **Average** | | **0.67** | **0.44** |

Hit rate says the model received what it needed for two questions out of
three. MRR adds that, for one of them, the right source was not at the
top. If you send five chunks to the model, the hit rate is the number to
watch. If you plan to send fewer, or to rerank, MRR tells you how much
room there is to improve the order.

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

### Retrieval checks as automatic tests

Because retrieval metrics need no judge, they can run as ordinary
automated tests, every time anything changes. With `pytest`
(`pip install pytest`), each test question becomes one test that passes
when its expected source is retrieved:

```python
# test_retrieval.py
import json
from pathlib import Path

import pytest

from hybrid_search import search

CASES = [json.loads(line) for line in
         Path("testset.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]
ANSWERABLE = [case for case in CASES if case["sources"]]


@pytest.mark.parametrize("case", ANSWERABLE, ids=[case["id"] for case in ANSWERABLE])
def test_expected_source_is_retrieved(case):
    sections = [hit["section"] for hit in search(case["question"], top_k=5)]
    assert any(source in sections for source in case["sources"]), f"got {sections}"
```

Run it with `pytest test_retrieval.py`. A failure names the question and
shows what was retrieved instead. Embedding and keyword search give the
same result for the same input, so these tests are stable; unlike answer
grades, a failure here is never chance. If a few questions are known to
fail and you accept that for now, mark them with `pytest.mark.xfail`
rather than deleting them, so that you notice when they start passing.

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

### Abstention has four outcomes

Abstention is easiest to understand as a small table of four outcomes,
counted over all test questions:

| | The documents answer it | The documents do not answer it |
| --- | --- | --- |
| **The system answered** | Expected (then grade correctness) | **Wrongly answered**: the dangerous case |
| **The system declined** | **Wrongly declined**: unhelpful | Expected |

Both kinds of mistake matter, but not equally. A wrongly answered
question is usually an invented policy, delivered confidently. A wrongly
declined question is a missed chance to help. Most knowledge systems
should accept a few more wrong declines in exchange for fewer wrong
answers, and the two counts let you see where yours stands. Tightening
the prompt usually moves questions from the top-right cell to the
bottom-left one; watch both numbers when you change it.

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

### Measuring agreement with the judge

"Mostly agree" becomes a number when you write your own grades into the
results file, next to the judge's, and count. Suppose each result has a
`correctness` field from the judge and a `human` field you filled in for a
sample:

```python
# judge_agreement.py
import json
import sys
from collections import Counter
from pathlib import Path

rows = [json.loads(line) for line in Path(sys.argv[1]).read_text(encoding="utf-8").splitlines()]
graded = [r for r in rows if r.get("human")]
pairs = Counter((r["human"], r["correctness"]) for r in graded)

agreement = sum(n for (human, judge), n in pairs.items() if human == judge) / len(graded)
print(f"{len(graded)} answers graded by both; agreement {agreement:.0%}\n")
for (human, judge), n in sorted(pairs.items()):
    if human != judge:
        print(f"  human {human!r:12} judge {judge!r:12} {n}x")
```

The disagreements are more informative than the percentage. If the judge
often says `partial` where you say `correct`, its definition of
"important" is stricter than yours; adjust the wording of the grades. If
it says `correct` where you say `incorrect`, read those cases carefully:
a lenient judge is the more dangerous kind, because it hides real
failures. Agreement of around nine in ten on a varied sample is a
reasonable bar before you rely on the judge for decisions.

## Running evaluations

Put it together into one script that runs every test question through the
whole system, and records for each: the retrieved sources, the answer, the
grades, the time taken, and the tokens used. The script below uses the
hybrid search of Chapter 08, the checked answers of Chapter 09, and the
judge above:

```python
# eval_answers.py
import json
import sys
import time
from pathlib import Path

from checked_answer import checked_answer
from hybrid_search import search
from judge import judge

label = sys.argv[1] if len(sys.argv) > 1 else "run"
cases = [json.loads(line) for line in
         Path("testset.jsonl").read_text(encoding="utf-8").splitlines() if line.strip()]

results = []
for case in cases:
    start = time.perf_counter()
    hits = search(case["question"], top_k=5)
    chunks = [{"title": h["section"], "valid_from": "unknown",
               "source": h["source"], "text": h["text"]} for h in hits]
    result = checked_answer(case["question"], chunks)
    seconds = time.perf_counter() - start

    verdict = judge(case["question"], case["answer"],
                    [c["text"] for c in chunks], result.answer)
    results.append({
        "id": case["id"],
        "question": case["question"],
        "hit": any(s in [h["section"] for h in hits] for s in case["sources"]),
        "should_answer": case["answer"] is not None,
        "answered": result.answered,
        "answer": result.answer,
        "correctness": verdict.correctness,
        "grounded": verdict.grounded,
        "reasoning": verdict.reasoning,
        "seconds": round(seconds, 2),
    })
    print(f"{case['id']:5} {verdict.correctness:9} {'grounded' if verdict.grounded else 'UNGROUNDED'}")

Path(f"results-{label}.jsonl").write_text(
    "\n".join(json.dumps(r, ensure_ascii=False) for r in results) + "\n", encoding="utf-8"
)

answerable = [r for r in results if r["should_answer"]]
n = len(results)
print(f"\nhit rate@5        {sum(r['hit'] for r in answerable) / len(answerable):.2f}")
print(f"correct           {sum(r['correctness'] == 'correct' for r in results) / n:.2f}")
print(f"grounded          {sum(r['grounded'] for r in results) / n:.2f}")
print(f"wrongly answered  {sum(r['answered'] and not r['should_answer'] for r in results)}")
print(f"wrongly declined  {sum(not r['answered'] and r['should_answer'] for r in results)}")
print(f"seconds/question  {sum(r['seconds'] for r in results) / n:.1f}")
```

Run it with a label for what you are testing, such as `python
eval_answers.py baseline`, and again after a change, with
`python eval_answers.py reranker`. Each run leaves a results file behind,
with every answer and the judge's reasoning, so you can read the failures
afterwards and compare runs.

### Comparing two runs

Overall scores hide what changed. This script lists every question whose
grade changed between two runs, better or worse:

```python
# compare_runs.py
import json
import sys
from pathlib import Path

ORDER = {"incorrect": 0, "partial": 1, "correct": 2}


def load(path: str) -> dict[str, dict]:
    lines = Path(path).read_text(encoding="utf-8").splitlines()
    return {r["id"]: r for r in map(json.loads, lines) if r}


before, after = load(sys.argv[1]), load(sys.argv[2])
better, worse = [], []
for qid in sorted(before.keys() & after.keys()):
    b, a = before[qid]["correctness"], after[qid]["correctness"]
    if ORDER[a] > ORDER[b]:
        better.append(f"  {qid}: {b} -> {a}  {after[qid]['question']}")
    elif ORDER[a] < ORDER[b]:
        worse.append(f"  {qid}: {b} -> {a}  {after[qid]['question']}")

print(f"better ({len(better)}):", *better, sep="\n")
print(f"worse ({len(worse)}):", *worse, sep="\n")
```

`python compare_runs.py results-baseline.jsonl results-reranker.jsonl`
might report three questions better and one worse. Read the one that got
worse before deciding: it may be noise, a real regression, or a test case
whose expected answer was wrong all along.

### Using the results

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

### How large a difference is real?

With fifty questions, each question is worth two percentage points. A
change from 80 % to 84 % correct is two questions — small enough that a
second run of the same system could produce it by chance. Some rules of
thumb, short of statistics:

- Run the baseline twice, unchanged, and see how much it moves on its
  own. That is your noise level. Treat differences smaller than it as no
  difference.
- Trust question-level changes more than totals. If the same three
  questions improve in both of two runs, the improvement is real.
- For decisions that matter — a new model, a new embedding model — grow
  the test set before you decide. A few hundred questions narrow the
  noise considerably.

Retrieval metrics have no such noise: the same index and the same
question give the same ranking every time. That is one more reason to
measure retrieval separately and first.

### Results by topic

Averages over the whole set can also hide a weak area. Add a `topic` field
to each test case — travel, holiday, equipment, IT — and report the
scores per topic as well as overall. A system that is excellent on
holidays and poor on IT may have a perfectly respectable average, and a
very unhappy IT department. Per-topic scores also show where new
documents or better chunking would help most.

### What an evaluation costs

Each answer evaluation needs the system's model calls plus one judge call
per question, and the judge is ideally a larger model. For fifty questions
on a laptop, that is minutes; for five hundred with a hosted judge, it is
a cost worth knowing before you put it in an automatic pipeline. A
practical split: run the retrieval tests on every change, because they
are fast and free; run the full answer evaluation before every release,
and whenever the prompt or model changes.

## Evaluating conversations

Everything so far evaluates single questions. Real users ask follow-ups,
and follow-ups fail in their own ways (Chapter 09): the standalone
question loses a detail, or the answer ignores what was said before. A
test case for a conversation records the earlier turns as well as the
final question:

```json
{"id": "c1", "history": [{"role": "user", "content": "Which class do I book for a flight to Vienna?"}, {"role": "assistant", "content": "Within Europe, book economy class."}], "question": "And for managers?", "answer": "Economy class; the rule also applies to managers.", "sources": ["Travel policy > Air travel > Short-haul flights"]}
```

Running such a case means rewriting the question with the history, as
the system would, then retrieving and answering as usual. Measure the
same things as for single questions, and one more: whether the standalone
question is right. Logging it, and reading it for every failed
conversation case, usually shows the cause at once — "And for managers?"
rewritten as "What are the rules for managers?" has lost the flight and
the destination.

A dozen conversation cases are enough to start: follow-ups that add a
condition ("and for managers?"), that refer back ("does that also apply
to trains?"), that change the topic completely, and a few that are not
questions at all ("thanks, that's all"). Keep the history short; two or
three earlier turns cover most real follow-ups.

## Evaluating after launch

The test set measures the system before it reaches users. After launch,
the questions change: people ask about things nobody anticipated, in words
nobody tested. Evaluation then continues in two ways.

**Grow the test set from real questions.** Every week, add a handful of
real questions from the logs (Chapter 15), especially ones that received
negative feedback or were declined. Write their expected answers with the
people who own the documents. Over months, the test set comes to resemble
what users actually ask, which is the best test set there is.

**Sample and grade live answers.** Take a small random sample of real
answers each week — twenty is plenty — and grade them, with the judge or
by hand. This *online evaluation* catches problems that the fixed test set
cannot: a new topic that is poorly covered, a change in how people phrase
questions, a document that changed and broke answers nobody tests. Keep
the grades over time; a slow decline is easy to miss week by week and
obvious on a chart of three months.

Both depend on logs that record what was retrieved and answered for every
request, and on handling those logs with the care that the users' data
deserves (Chapter 14).

## What to measure, by question

| You want to know… | Measure |
| --- | --- |
| Does the search find the right sources? | Hit rate and MRR at *k* |
| Does reranking help? | MRR before and after reranking |
| Are answers right? | Correctness, graded by a checked judge |
| Does the model stick to its sources? | Groundedness; quote checks |
| Does it admit when it does not know? | Wrongly answered and wrongly declined questions |
| Is it equally good on every topic? | All of the above, per topic |
| Is it fast and affordable enough? | Time and tokens per question (Chapter 15) |
| Do real users find it useful? | Feedback and logs in production (Chapter 15) |

## Summary

- Without measurement, every change is a guess. Build a test set first,
  keep it in version control, and keep growing it, mostly from real
  questions.
- A test set holds realistic questions, expected answers, and their
  sources, including questions the documents cannot answer. Generated
  questions are a start, after a person has checked them. Keep some
  questions aside to detect tuning to the test set.
- Measure retrieval with hit rate and MRR, cheaply and without models, and
  run those checks as automatic tests.
- Measure answers for correctness, groundedness, abstention, and citations.
  Use a model as judge, but measure its agreement with your own grades.
- Run the evaluation on every change, compare question by question and
  topic by topic, know your noise level, and read the failures.
