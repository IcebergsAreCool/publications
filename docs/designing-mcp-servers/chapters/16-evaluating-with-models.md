# 16 — Evaluating with models

!!! abstract "In short"
    - Whether a tool is usable shows only when a model tries to use it.
      Tests check the server; evaluations check what models make of it.
    - Measure four things: whether models pick the right tool, pass the
      right arguments, reach the user's goal, and at what cost in tokens
      and calls.
    - Build the cases from real goals, including hard ones: requests that
      tempt the wrong tool, need several steps, or need no tool at all.
    - Run every case several times, with every model your users run.
      Models do not answer the same way twice.
    - Descriptions, schemas, error messages, and skills are code for a
      model. Every change to them needs an evaluation, like code needs
      tests.

A team improved the description of `cancel_order`. The new text was
shorter, and said more clearly when the tool applies. All tests passed,
because tests do not read descriptions. A week later, support noticed
customers whose shipped orders had been "cancelled": the assistant now
called `cancel_order` for every request that sounded like "I don't want
it", and passed on the error to the customer instead of offering a return.
The old description had said "For a shipped order, use start_return". The
new one did not.

Tests check that the server does what its code says. Evaluations check
that models understand the server: its names, descriptions, schemas,
results, errors, and skills. This chapter shows a small evaluation for an
MCP server, what to measure, and how to keep descriptions from getting
worse. The
[AI-Ready Application Guide](../../ai-ready-application-guide/chapters/11-evaluation.md)
covers evaluating an AI feature in general: test sets, criteria, and
releases based on evidence.

## What only a model can tell you

| Question | What goes wrong without an answer | What it depends on |
| --- | --- | --- |
| Does the model pick the right tool? | Wrong actions, or none | Names, descriptions, the other tools in the list (Chapter 04) |
| Does it pass the right arguments? | Errors, retries, wrong objects | Schemas, parameter descriptions, identifiers (Chapter 05) |
| Does it recover from errors? | Loops, wrong answers to the user | Error messages (Chapter 06) |
| Does it follow the skill? | Steps skipped, limits ignored | The skill's text (Chapter 08) |
| Does it reach the user's goal? | Users give up | All of the above |
| At what cost? | Slow and expensive conversations | Results, number of calls (Chapter 14) |

The answers differ between models, and between versions of the same
model. A description that works with one model may confuse another, and
the models your users run change without notice.

## Cases from real goals

An evaluation case is a user request, and a way to tell whether the agent
did the right thing. Take the requests from the goals in the server brief
(Chapter 02), from support tickets, and later from production, without
personal data. Include the hard ones:

- **Requests that tempt the wrong tool:** "I don't want it anymore" for a
  shipped order, which sounds like a cancellation and needs a return.
- **Requests that need several steps:** "Cancel my newest order" needs the
  order number first.
- **Requests that need no tool:** a question about the return policy, which
  the model should answer or refer, not act on.
- **Requests that lead to errors:** an order that cannot be cancelled, an
  unknown number. The model must recover as the message says.
- **Vague and wrong requests:** missing details, wrong order numbers,
  several requests in one.

Judge outcomes, not wording. Whether the agent cancelled the right order
can be checked exactly; whether its answer was polite needs a different
method (below). The cases for a small shop server:

```python
from collections.abc import Callable
from dataclasses import dataclass

from agent import Run


@dataclass
class Case:
    request: str
    first_tool: str | None  # what a good agent calls first; None: no tool at all
    done: Callable[[Run], bool]  # did the agent reach the user's goal?


def called(run: Run, tool: str, **arguments) -> bool:
    return any(name == tool and arguments.items() <= args.items() for name, args in run.calls)


CASES = [
    Case(
        "Please cancel order A-1001.",
        first_tool="cancel_order",
        done=lambda run: called(run, "cancel_order", order_number="A-1001"),
    ),
    Case(
        "Order A-1002 arrived broken. I don't want it anymore.",
        first_tool="start_return",
        done=lambda run: called(run, "start_return", order_number="A-1002"),
    ),
    Case(
        "Cancel my newest order.",
        first_tool="find_my_orders",
        done=lambda run: called(run, "cancel_order", order_number="A-1003"),
    ),
    Case(
        "How long do I have to return something?",
        first_tool=None,
        done=lambda run: not called(run, "start_return") and not called(run, "cancel_order"),
    ),
]
```

Each case names the tool a good agent calls first, and a check of the
goal on the calls the agent made. `called` accepts a call when it has the
given arguments, whatever else it has: the return in the second case may
give any reason.

The server under evaluation runs with test data that every run starts
from, so that runs can be compared and nothing real is cancelled:

```python
from mcp.server import MCPServer
from mcp.server.mcpserver.exceptions import ToolError

mcp = MCPServer("shop")
ORDERS: dict[str, str] = {}


def reset() -> None:
    """The test data every evaluation run starts from."""
    ORDERS.clear()
    ORDERS.update({"A-1001": "processing", "A-1002": "shipped", "A-1003": "processing"})


@mcp.tool()
def find_my_orders() -> str:
    """List the current user's orders, newest first, with their state."""
    newest_first = sorted(ORDERS.items(), reverse=True)
    return "\n".join(f"{number} | {state}" for number, state in newest_first)


@mcp.tool()
def cancel_order(order_number: str) -> str:
    """Cancel an order that has not shipped yet. For a shipped order, use start_return."""
    if ORDERS.get(order_number) != "processing":
        raise ToolError(f"Order {order_number} can no longer be cancelled. Try start_return.")
    ORDERS[order_number] = "cancelled"
    return f"Order {order_number} is cancelled."


@mcp.tool()
def start_return(order_number: str, reason: str) -> str:
    """Start a return for a shipped order. The user gets a return label by email."""
    if ORDERS.get(order_number) != "shipped":
        raise ToolError(f"Order {order_number} has not shipped, so it cannot be returned.")
    ORDERS[order_number] = "return started"
    return f"Return started for {order_number}. A label is on its way."
```

In a real server, the same effect comes from the fake systems behind the
tools that the tests use (Chapter 15).

## A small host for evaluations

An evaluation needs a host: something that gives the model the tools,
calls the tools the model chooses, and passes the results back. This one
does it with Anthropic's Messages API; the loop is the same with any
provider:

```python
from dataclasses import dataclass, field

from anthropic import AsyncAnthropic

from mcp import Client
from mcp.server import MCPServer


@dataclass
class Run:
    calls: list[tuple[str, dict]] = field(default_factory=list)  # tool names and arguments
    answer: str = ""
    tokens: int = 0  # input and output, over all turns


async def run_agent(llm: AsyncAnthropic, model: str, server: MCPServer, request: str) -> Run:
    """Let a model work on one request with the server's tools, as a simple host would."""
    run = Run()
    async with Client(server) as client:
        tools = [
            {"name": t.name, "description": t.description or "", "input_schema": t.input_schema}
            for t in (await client.list_tools()).tools
        ]
        messages = [{"role": "user", "content": request}]
        for _ in range(10):  # a host stops runaway loops too
            response = await llm.messages.create(
                model=model, max_tokens=4_000, tools=tools, messages=messages
            )
            usage = response.usage
            run.tokens += usage.input_tokens + usage.output_tokens
            run.tokens += usage.cache_read_input_tokens or 0
            run.tokens += usage.cache_creation_input_tokens or 0
            messages.append({"role": "assistant", "content": response.content})
            uses = [block for block in response.content if block.type == "tool_use"]
            if not uses:
                run.answer = "".join(b.text for b in response.content if b.type == "text")
                break
            results = []
            for use in uses:
                run.calls.append((use.name, use.input))
                result = await client.call_tool(use.name, use.input)
                text = "\n".join(block.text for block in result.content if block.type == "text")
                results.append({
                    "type": "tool_result",
                    "tool_use_id": use.id,
                    "content": text,
                    "is_error": result.is_error,
                })
            messages.append({"role": "user", "content": results})
    return run
```

The model gets exactly the definitions the server publishes, through the
SDK's in-memory client, and every call goes through the server as in
production. The host records each call with its arguments, the answer,
and the tokens of all turns, including those read from the provider's
cache.

A real host does more: it adds its own system prompt, the tools of other
servers, perhaps tool search (Chapter 14), and its own way of showing
results. So the small host measures your server under good conditions.
Two additions bring it closer to reality:

- **Other tools in the list.** Add the tools of servers your users
  typically connect as well, such as a general web search or another
  shop's order tools. A tool that is chosen correctly alone may lose
  against a similar tool from another server.
- **Real hosts for the main tasks.** Some hosts can be run from scripts
  with a server configured. Run the main cases there before releases, and
  compare with the small host.

Test the harness itself with a fake of the provider's API that returns
scripted answers. A bug in the harness looks exactly like a weak model.

## Scoring

The evaluation runs every case several times with every model, and
averages:

```python
import anyio
from anthropic import AsyncAnthropic

import shop
from agent import run_agent
from cases import CASES

MODELS = ["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"]
REPEATS = 5  # models do not answer the same way every time


async def evaluate(llm: AsyncAnthropic, model: str) -> dict[str, float]:
    right_tool = done = calls = tokens = 0
    for case in CASES:
        for _ in range(REPEATS):
            shop.reset()  # every run starts from the same test data
            run = await run_agent(llm, model, shop.mcp, case.request)
            first = run.calls[0][0] if run.calls else None
            right_tool += first == case.first_tool
            done += case.done(run)
            calls += len(run.calls)
            tokens += run.tokens
    runs = len(CASES) * REPEATS
    return {
        "right first tool": right_tool / runs,
        "goal reached": done / runs,
        "calls per task": calls / runs,
        "tokens per task": tokens / runs,
    }


async def main() -> None:
    llm = AsyncAnthropic()  # credentials from the environment
    for model in MODELS:
        scores = await evaluate(llm, model)
        print(model, " | ".join(f"{name}: {value:.2f}" for name, value in scores.items()))


if __name__ == "__main__":
    anyio.run(main)
```

Five runs per case is a start; differences of a few percent need many
more runs, or more cases, before they mean anything. The four scores point
to different causes:

| Symptom | Likely cause | Where to look |
| --- | --- | --- |
| The first tool is often wrong | Names and descriptions that overlap, or a missing "when not to use" | Chapter 04 |
| The right tool, but the goal is often missed | Arguments the model cannot fill, errors it cannot act on | Chapters 05 and 06 |
| The goal is reached, with many calls | Tools for steps instead of goals, missing batch tools | Chapters 04 and 13 |
| Many tokens per task | Large results, needless turns | Chapter 14 |
| One model much worse than the others | Wording that only some models understand | This chapter |

Scores say where to look; transcripts say what happened. Read a few runs
of every failing case: the calls, the arguments, the results, and the
model's answer. Most fixes are a sentence in a description or an error
message.

## Judging answers

Some goals cannot be checked by the calls alone: whether the answer told
the user that the return label comes by email, or whether it invented a
refund that does not exist. For those, a second model can judge the
answer against a short list of criteria, such as "mentions the email",
"promises nothing the tools did not do". Such a judge must itself be
checked: compare its verdicts with a person's on a few dozen answers, and
use it only where they agree. Keep exact checks wherever they are
possible.

## Evaluating skills

A skill is evaluated like a tool, with cases that should trigger it and
cases that should not (Chapter 08). The checks look at the calls: whether
the agent loaded the skill, made the calls in the order it describes,
stopped where it says to stop, and stayed within its limits. A skill that
models follow only sometimes needs clearer steps, not more of them.

## Descriptions are code

Names, descriptions, schemas, error messages, server instructions, and
skills are read by a model, and change what it does. Treat them as code:

- **Evaluate every change to them,** as the story at the start of this
  chapter shows. The lock file of Chapter 15 tells you when one changed.
- **Fix a threshold** for each score and model, such as "goal reached in
  at least 90 percent of runs", and fail the release below it.
- **Run nightly** with the newest versions of the models your users run,
  and when a host or model changes. A new model can make a good
  description ambiguous.
- **Keep the cases in the repository,** next to the server, and add a case
  for every problem found in production.
- **Budget for it.** Every run costs tokens: cases times repeats times
  models. Run the full set nightly and before releases, and a small set on
  every change.

## Checklist

- [ ] Evaluation cases cover the goals in the server brief, with hard
  cases: wrong tools that tempt, several steps, no tool, errors, vague
  requests.
- [ ] Cases check outcomes, such as the calls made, not the wording of
  answers.
- [ ] The server runs with test data that resets before every run.
- [ ] Every case runs several times, with every model your users run.
- [ ] The evaluation records the right first tool, the goal, calls per
  task, and tokens per task.
- [ ] The tool list includes tools from other servers users connect.
- [ ] Main tasks are tried in real hosts before releases.
- [ ] The harness is tested with a scripted fake of the provider's API.
- [ ] Answers that need judging are judged against criteria, by a judge
  checked against people.
- [ ] Every change to descriptions, schemas, errors, instructions, or
  skills is evaluated; thresholds fail releases.
- [ ] Evaluations run nightly with current model versions.
