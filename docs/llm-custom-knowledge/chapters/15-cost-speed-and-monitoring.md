# 15 — Cost, speed, and monitoring

!!! abstract "In short"
    - Measure where each request spends its time. Searches take
      milliseconds; model calls take seconds. Every extra model call, such
      as query rewriting, adds directly to the wait.
    - Cost follows tokens. Count what goes into the prompt and what comes
      out, per request and per indexing run, and multiply by the expected
      volume before you launch.
    - The cheapest tokens are the ones you do not send: fewer, better
      chunks; prompt caching; small models for small jobs.
    - Log every request with what was retrieved, the tokens, the time per
      step, and the outcome. Without it, you cannot explain a bad answer.
    - Collect feedback from users, read it, and turn each reported failure
      into a test question.

Fernhill's assistant has grown up. It now rewrites questions, runs hybrid
search, reranks, answers with quotes, and checks them. Users like the
answers, and complain about the wait: eight seconds for a simple question.
The finance team has questions too: the hosted model's monthly bill has
doubled since the reranker and the longer prompt went live, and nobody can
say exactly why.

A system that answers well but slowly, expensively, or opaquely will not
last. This chapter covers the operational side: where time and money go,
how to reduce both, and how to see what the system is doing once real
people use it.

## Where the time goes

A request passes through several steps, and they differ in cost by orders
of magnitude:

| Step | Typical time | Depends on |
| --- | --- | --- |
| Rewriting the question (a model call) | About a second, often more | Model size, length of conversation |
| Embedding the question | Milliseconds to tens of milliseconds | Embedding model; local or hosted |
| Vector and keyword search | Milliseconds | Index size; database |
| Reranking 20–50 candidates | Tens to hundreds of milliseconds | Reranker size; whether it runs on a graphics card |
| Processing the prompt | Grows with prompt length | Model, hardware, prompt caching |
| Writing the answer | Grows with answer length | Model, hardware; tokens per second |

Two numbers describe how fast a system feels:

- **Time to first token**: how long until the answer starts appearing. It
  includes every step before generation, plus processing the prompt.
- **Total time**: until the answer is complete. It adds the time to write
  every token of the answer.

With streaming (Chapter 02), users start reading at the first token, so
that number matters most for chat interfaces. It is also the number that
every extra step before generation makes worse: a rewriting call adds its
full duration to the time to first token.

Ways to make answers come faster:

| Technique | Effect |
| --- | --- |
| Stream answers | Users read while the model writes |
| Skip steps that do not earn their time | Measure each step's benefit with your test set (Chapter 10); drop rewriting if it does not help |
| Rewrite only when needed | For example, only for follow-up questions in a conversation, not for the first one |
| Run independent steps in parallel | Vector and keyword search at the same time |
| Shorter prompts | Fewer or shorter chunks; less prompt to process |
| Prompt caching | The unchanging start of the prompt is processed once (Chapter 04) |
| Shorter answers | Ask for brevity; set a maximum number of output tokens |
| A smaller or faster model | For rewriting and other helper steps first; for answers only if the test set allows |

## Where the money goes

With hosted models, cost follows tokens. Providers charge per million
tokens, with input usually cheaper than output, and cached input cheaper
still. With local models, cost follows hardware and electricity instead,
but the same tokens determine how much hardware you need.

Estimate the cost of one request before you launch. For a typical RAG
answer:

| Part of the prompt | Tokens |
| --- | --- |
| System prompt with instructions and examples | 600 |
| Five chunks of about 400 tokens | 2,000 |
| Conversation so far | 400 |
| Question | 30 |
| **Input total** | **about 3,000** |
| Answer with quotes | 250 |

At an illustrative price of 1 unit of money per million input tokens and 5
per million output tokens, that is 0.003 + 0.00125, about 0.004 units per
answer, or about 4 units per thousand answers. Add each extra model call —
rewriting, a judge in production, a second round of agentic retrieval —
with its own tokens. Then multiply by the expected number of questions per
day. Use your provider's real prices; they differ widely between models,
and change often.

Indexing has costs too: embedding every chunk, and — if you use it —
a model call per chunk for contextual retrieval (Chapter 06). These costs
recur whenever documents change or you switch the embedding model.

The biggest levers, roughly in order:

1. **Send fewer tokens.** Five good chunks instead of fifteen mediocre
   ones; reranking (Chapter 08) makes that possible. Trim the system prompt
   and the conversation history.
2. **Cache the prompt's stable start.** Instructions and examples first,
   then the changing parts (Chapter 04).
3. **Use small models for small jobs.** Rewriting a question or writing a
   chunk's context does not need the largest model.
4. **Cache answers, carefully.** If many users ask the same question, a
   stored answer costs nothing. But a cached answer must respect
   permissions — an answer built from HR documents must not be served to
   someone without HR rights — and must expire when its sources change.
   Cache per permission set, and invalidate on re-indexing.

## Logging every request

When a user reports a wrong answer, you need to answer three questions:
what did the system retrieve, what did the model receive, and what did it
return? Without a record, you can only guess. So log every request, with
everything needed to replay it:

```python
# instrumented.py
import json
import time
import uuid
from contextlib import contextmanager
from datetime import datetime, timezone

from llm import client, CHAT_MODEL


@contextmanager
def timed(record: dict, step: str):
    start = time.perf_counter()
    try:
        yield
    finally:
        record["ms"][step] = round((time.perf_counter() - start) * 1000)


def retrieve(question: str) -> list[dict]:
    # stand-in for your search (Chapters 05-08)
    return [{"id": "travel#3", "score": 5.63,
             "text": "Within Europe, book economy class. This also applies to managers."}]


def answer(question: str, user_id: str) -> str:
    record = {
        "request_id": str(uuid.uuid4()),
        "time": datetime.now(timezone.utc).isoformat(),
        "user": user_id,  # or a pseudonym; see Chapter 14
        "question": question,
        "model": CHAT_MODEL,
        "ms": {},
    }
    with timed(record, "total"):
        with timed(record, "retrieve"):
            chunks = retrieve(question)
        record["chunks"] = [{"id": c["id"], "score": c["score"]} for c in chunks]

        sources = "\n\n".join(c["text"] for c in chunks)
        with timed(record, "generate"):
            response = client.chat.completions.create(
                model=CHAT_MODEL,
                temperature=0,
                messages=[
                    {"role": "system", "content": "Answer only from these sources:\n" + sources},
                    {"role": "user", "content": question},
                ],
            )
        record["tokens"] = {"input": response.usage.prompt_tokens,
                            "output": response.usage.completion_tokens}
        text = response.choices[0].message.content

    with open("requests.jsonl", "a", encoding="utf-8") as log:
        log.write(json.dumps(record) + "\n")
    return text


if __name__ == "__main__":
    print(answer("Which class do managers fly in Europe?", user_id="u-123"))
```

Each request becomes one line of JSON in `requests.jsonl`, like this one
(the times and token counts are illustrative):

```json
{"request_id": "0e6f3c6f-…", "time": "2026-12-19T09:53:18+00:00", "user": "u-123", "question": "Which class do managers fly in Europe?", "model": "qwen3.5:4b", "ms": {"retrieve": 41, "generate": 1830, "total": 1871}, "chunks": [{"id": "travel#3", "score": 5.63}], "tokens": {"input": 412, "output": 38}}
```

The `timed` helper measures each step and stores its duration in
milliseconds; wrap every step of your pipeline in it — rewriting,
embedding, each search, reranking, generation. The chunk IDs and scores
let you see exactly what the model was given, and look up the chunk text
in the index. The token counts let you add up costs per user, per day, or
per feature.

What to add in a real system:

- The standalone or rewritten query, if you rewrite (Chapter 09).
- The outcome: whether the question was answered, how many quotes failed
  the check (Chapter 09), and which tools were called (Chapter 11).
- The versions of everything that affects answers: model, prompt, index.
  When answers change, you can then tell why.
- The answer itself, or a reference to it.

A file of JSON lines is enough to start. As traffic grows, send the
records to your logging or observability platform. *OpenTelemetry*, an
open standard for traces and metrics, has conventions for recording model
calls, and several tools specialise in tracing applications that use
language models.

!!! warning "Logs contain your users' questions"
    Questions and answers can contain personal data, and answers can contain
    restricted content. Treat the logs accordingly: restrict who can read
    them, keep them only as long as needed, and include them when you delete
    a person's data (Chapter 14). Consider logging a pseudonym instead of
    the user's identity.

## Watching the system

From the logs, build a few numbers to watch over time:

| Metric | What a change can mean |
| --- | --- |
| Time to first token and total time, typical and slowest 5 % | A slow step; a model server under load; prompts growing |
| Tokens per request, input and output | Prompts or answers growing; a change that sends more chunks |
| Share of questions not answered | Rising: retrieval misses or a sync problem. Falling to near zero: the model may have started guessing. |
| Share of answers with failed quote checks | Groundedness getting worse |
| Share of negative feedback | Users less satisfied; read the examples |
| Time since the last successful sync, per source | Stale knowledge (Chapter 14) |
| Errors and timeouts from model servers | Capacity or provider problems |

Alert on the ones that need action quickly — errors, sync failures, sharp
latency increases — and review the rest weekly.

## Learning from users

Users find failures your test set does not contain, because they ask the
questions you did not think of. Make it easy for them to tell you:

- **Ask for feedback on every answer.** A thumbs up and down is enough,
  with an optional comment or reason ("wrong", "outdated", "not what I
  asked"). Store it with the request ID, so it links to the full record.
- **Read the negative feedback.** For each case, look up the request and
  decide where it failed: retrieval, generation, or the documents
  themselves.
- **Turn failures into test questions.** Every confirmed failure goes into
  the test set (Chapter 10), with the expected answer. The test set then
  grows towards the questions that matter, and the fix stays fixed.
- **Look at unanswered questions.** Questions the system correctly declined
  show gaps in your documents. If fifty people asked about working from
  abroad this month, the problem is not the assistant: the handbook needs a
  page about it.

Over time, this loop — log, review, test, fix — does more for quality than
any single technique in this book.

## Summary

- Measure time per step. Model calls dominate; every extra one adds to the
  wait. Stream answers, and drop steps that do not earn their time.
- Estimate cost per request from tokens, then multiply by volume. Include
  indexing costs.
- Reduce cost by sending fewer tokens, caching the prompt's stable start,
  using small models for helper steps, and caching answers per permission
  set.
- Log every request with retrieved chunks, tokens, times, outcome, and
  versions. Protect the logs like the data they contain.
- Watch latency, tokens, abstention, groundedness, feedback, and sync
  freshness. Turn every user-reported failure into a test question.
