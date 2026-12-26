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

### Measuring both numbers

Both numbers are easy to measure with a streamed request. The script
below sends one question and reports the time to the first piece of text,
the total time, and the speed at which the model wrote:

```python
# ttft.py
import sys
import time

from llm import client, CHAT_MODEL

question = " ".join(sys.argv[1:]) or "Explain in five sentences what a context window is."
start = time.perf_counter()
first, pieces = None, 0
stream = client.chat.completions.create(
    model=CHAT_MODEL,
    messages=[{"role": "user", "content": question}],
    stream=True,
)
for chunk in stream:
    if chunk.choices and chunk.choices[0].delta.content:
        if first is None:
            first = time.perf_counter()
        pieces += 1
end = time.perf_counter()

if first is None:
    print("No text was returned.")
else:
    print(f"time to first token: {first - start:.2f} s")
    print(f"total time:          {end - start:.2f} s")
    print(f"writing speed:       about {pieces / max(end - first, 1e-6):.0f} pieces per second")
```

Each streamed piece is usually one token, sometimes a few, so the last
line is a fair estimate of tokens per second. Run the script with a short
question and with a long document pasted into it, and compare: the time
to first token grows with the prompt, while the writing speed stays
roughly the same. That is the difference between processing the prompt
and writing the answer, measured on your own hardware.

### Making answers come faster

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

Running the two searches of Chapter 08 in parallel takes a few lines with
Python's standard library. Both spend most of their time waiting — for the
embedding server, for the database — so threads let them wait at the same
time:

```python
from concurrent.futures import ThreadPoolExecutor

from hybrid_search import keyword_ranking, reciprocal_rank_fusion, vector_ranking

with ThreadPoolExecutor() as pool:
    vector = pool.submit(vector_ranking, question)
    keyword = pool.submit(keyword_ranking, question)
fused = reciprocal_rank_fusion([vector.result(), keyword.result()])
```

The gain is the time of the shorter search, often only tens of
milliseconds. It is worth doing, but notice the proportions: removing one
unnecessary model call saves more than parallelising every search in the
pipeline.

### The right model for each step

A pipeline with several model calls does not need the same model for all
of them. Helper steps are simpler than the final answer, and a small, fast
model often does them as well as a large one:

| Step | What it needs | Often enough |
| --- | --- | --- |
| Rewriting a question | Understanding the conversation; fluent rephrasing | A small chat model |
| Writing chunk context at indexing time | Reading a document; one or two sentences | A small chat model |
| Reranking | Judging relevance | A dedicated reranker, not a chat model |
| Answering with quotes | Careful reading, combining sources, following rules | The best model you can afford, measured with the test set |
| Judging answers in evaluation | Careful comparison | A strong model, checked against human grades (Chapter 10) |

Change one step at a time, and run the test set after each change. A
smaller rewriting model that drops a detail now and then can quietly cost
more in failed answers than it saves in time.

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

### A careful answer cache

The fourth lever is worth a closer look, because it is the one most often
built carelessly. A safe cache key contains everything that could change
the answer: the question, the user's permissions, and the version of the
index the answer was built from:

```python
# answer_cache.py
import hashlib
import json
import time

TTL_SECONDS = 24 * 3600
_cache: dict[str, tuple[float, str]] = {}


def cache_key(question: str, user_groups: list[str], index_version: str) -> str:
    normalized = " ".join(question.lower().split())
    raw = json.dumps([normalized, sorted(user_groups), index_version])
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def cached_answer(question, user_groups, index_version, compute):
    key = cache_key(question, user_groups, index_version)
    hit = _cache.get(key)
    if hit and time.time() - hit[0] < TTL_SECONDS:
        return hit[1]
    answer = compute(question)
    _cache[key] = (time.time(), answer)
    return answer
```

Three details make it safe. **The groups are part of the key**, so a user
without HR rights can never receive an answer computed for an HR user.
**The index version is part of the key**: increase it after every
successful sync, and every cached answer built from the old index is
simply never found again. **Entries expire** after a day, as a backstop.

Use it only for questions that stand on their own. A follow-up such as
"and for managers?" means different things in different conversations;
cache by the standalone question (Chapter 09), or not at all. In a
service with several processes or servers, the dictionary becomes a shared
store such as Redis, with the same key and an expiry time. And measure the
hit rate before celebrating: in many assistants, few questions repeat
exactly, and the cache saves less than hoped.

### Budgets and limits

A per-request estimate is reassuring until one user, or one script,
sends ten thousand requests in an afternoon. Hosted providers let you set
spending limits on an account; set one, a little above what you expect,
so that a mistake costs a known amount. Inside your application, a limit
per user — a number of questions per hour or day — protects both the
budget and the capacity for everyone else, and is easy to add once every
request is logged with its user.

Know what happens when a limit is reached. A clear message ("You have
reached today's limit of questions; it resets at midnight") is better
than an error, and much better than silently switching to a weaker model
without telling anyone.

### The cost of running locally

Local models have no bill per token, but they are not free. The hardware
must be bought or rented, it must be large enough for the busiest hour
rather than the average one, and someone must keep it running. For a
small team with modest traffic, a single machine with a good graphics
card often costs less than a hosted model within months. For a large
organisation with uneven traffic, hosted models avoid paying for idle
hardware. Compare both with your own volume, and include the people who
run the system, which is easy to forget and often the largest cost.

## Capacity: how many users at once

A hosted provider serves many requests in parallel, up to the limits of
your account. A model on your own hardware does not scale that way. A
laptop or a single graphics card typically works through a small number
of requests at a time, and further requests wait. If each answer takes
four seconds and ten people ask at once, the last of them waits much
longer than four seconds.

Find your limit before your users do. Send requests from several threads
at once — five, ten, twenty — and record the time each one takes. The
point where times start to climb steeply is your capacity. Servers have
settings for how many requests they handle in parallel; Ollama, for
example, has an `OLLAMA_NUM_PARALLEL` setting, and each parallel request
needs extra memory for its context. Beyond that, more capacity means more
or larger hardware, a serving engine built for many users, such as vLLM,
or a hosted model for peak times.

Rate limits on hosted models are the same problem in another form. Plan
for them: the `openai` package retries some failures automatically
(Chapter 02); beyond that, decide what users see when the limit is
reached, and consider a *fallback*, such as a second provider or a
smaller model, for when the main one is unavailable.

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

### A report from the log

A log is only useful if someone looks at it. A short script turns
`requests.jsonl` into the figures that matter most — how fast, how
large, how expensive:

```python
# log_report.py
import json
import statistics
import sys
from collections import Counter

PRICE_PER_MILLION = {"input": 1.0, "output": 5.0}  # illustrative; use your provider's prices

path = sys.argv[1] if len(sys.argv) > 1 else "requests.jsonl"
rows = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
if len(rows) < 2:
    sys.exit("Need at least two logged requests.")

print(f"{len(rows)} requests")
for step in sorted({s for r in rows for s in r["ms"]}):
    times = [r["ms"][step] for r in rows if step in r["ms"]]
    p95 = statistics.quantiles(times, n=20)[-1] if len(times) > 1 else times[0]
    print(f"  {step:10} median {statistics.median(times):6.0f} ms   95% under {p95:6.0f} ms")

tokens = {kind: sum(r["tokens"][kind] for r in rows) for kind in ("input", "output")}
cost = sum(tokens[k] / 1e6 * PRICE_PER_MILLION[k] for k in tokens)
print(f"tokens: {tokens['input']:,} in, {tokens['output']:,} out; "
      f"cost about {cost:.4f} units, {cost / len(rows):.6f} per request")

per_day = Counter(r["time"][:10] for r in rows)
print("requests per day:", dict(sorted(per_day.items())))
```

The 95th percentile — the time that 95 percent of requests stay under —
matters as much as the median. A system whose median is two seconds but
whose slowest one in twenty takes fifteen feels unreliable, and the slow
requests often share a cause worth finding: very long questions, a
particular kind of document, a step that sometimes times out. Sort the
log by total time and read the slowest ten records.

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

Watch especially for changes you did not make. A hosted provider may
update a model behind the same name; a document owner may restructure the
wiki; a new team may start using the assistant for questions it was never
meant for. Each of these shows up first as a shift in the numbers above,
long before anyone files a complaint. Record the model name the provider
reports in each response (Chapter 02), so you can see when it changed.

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

Storing feedback needs nothing more than another log, linked by the
request ID:

```python
import json
from datetime import datetime, timezone


def record_feedback(request_id: str, helpful: bool, reason: str | None = None) -> None:
    entry = {"request_id": request_id, "helpful": helpful, "reason": reason,
             "time": datetime.now(timezone.utc).isoformat()}
    with open("feedback.jsonl", "a", encoding="utf-8") as log:
        log.write(json.dumps(entry) + "\n")
```

Your interface calls it when a user clicks a thumb, with the request ID
it received alongside the answer. Joining the two logs by `request_id`
gives you, for every piece of negative feedback, the question, the chunks
that were retrieved, the tokens, the times, and the answer — everything
needed to decide where it failed.

Expect feedback to be sparse and skewed. Most users never click anything,
and those who do are more often unhappy than happy. Treat the share of
negative feedback as a trend to watch, not as a measure of quality; the
test set remains your measure.

### A weekly review

A routine keeps all of this from becoming something everyone means to do.
An hour a week, by the people responsible for the assistant, is enough
for most systems:

1. Look at the numbers: latency, tokens, cost, abstention rate, feedback,
   sync status. Anything that moved more than usual gets a closer look.
2. Read every piece of negative feedback from the week, with its log
   record. Decide where each one failed.
3. Read a sample of declined questions. Pass gaps in the documents to the
   people who own them.
4. Add the confirmed failures to the test set, with expected answers.
5. Choose at most one change for the coming week, and run the evaluation
   before and after it.

Over time, this loop — log, review, test, fix — does more for quality than
any single technique in this book.

## Summary

- Measure time per step, and both time to first token and total time.
  Model calls dominate; every extra one adds to the wait. Stream answers,
  run independent steps in parallel, use small models for helper steps,
  and drop steps that do not earn their time.
- Estimate cost per request from tokens, then multiply by volume. Include
  indexing costs.
- Reduce cost by sending fewer tokens, caching the prompt's stable start,
  using small models for helper steps, and caching answers with a key
  that includes the user's permissions and the index version.
- Know how many requests your hardware can serve at once, and plan for
  rate limits and fallbacks.
- Log every request with retrieved chunks, tokens, times, outcome, and
  versions. Protect the logs like the data they contain, and report from
  them regularly, including the slowest requests.
- Watch latency, tokens, abstention, groundedness, feedback, and sync
  freshness, and changes you did not make. Turn every user-reported
  failure into a test question, in a weekly review.
