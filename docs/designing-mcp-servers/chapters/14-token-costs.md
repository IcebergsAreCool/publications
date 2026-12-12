# 14 — Token costs

!!! abstract "In short"
    - Before any tool is called, a server costs the model its tool
      definitions, its instructions, and its skill descriptions: on every
      turn of every conversation, whether the server is used or not.
    - Every result stays in the conversation and is read again on every
      later turn. Errors that lead to retries, and tasks that take more
      calls than they need, add more.
    - Measure tokens per tool definition, per typical result, and per task,
      with the counting of the models your users use, and keep budgets in
      tests.
    - Keep the tool list stable, in a fixed order, and free of changing
      values, so that the host's prompt cache can reuse it.
    - Return short answers by default and details on request; do not say
      everything twice; use resource links and pages; and enforce a token
      budget for every result in code.
    - Hosts that load tools on demand find them by name and description,
      so write both in the words that users and models use.

A team connects five servers to its assistant: the issue tracker, the
wiki, the build system, the cloud console, and the log store. Together they
offer 110 tools. Before anyone types a word, the model reads about 30,000
tokens of tool definitions, and it reads them again on every turn. Then a
developer asks why last night's deployment failed. The log server's search
returns 60,000 tokens of log lines. Two searches later, the conversation
nears the model's limit, the host starts dropping older messages, and the
model loses track of the question. The developer starts over. No single
tool did anything wrong.

Every MCP server spends tokens of a model it does not pay for, and does
not control. The users pay, in money, in speed, and in answers that get
worse as the context fills up. This chapter shows where a server's tokens
go, how to measure them, and how to spend fewer.

## Where the tokens go

A model remembers nothing between requests. On every turn, the host sends
it everything again: its own system prompt, the definitions of all tools,
and the whole conversation so far, with every tool result. A *turn* here is
one request to the model: one for each message of the user, and one after
each round of tool calls.

| What | Sent | Stays |
| --- | --- | --- |
| Tool definitions: names, descriptions, input schemas | On every turn, for every tool of every connected server | For the whole conversation |
| Server instructions | On every turn, in hosts that use them | For the whole conversation |
| Skill names and descriptions | On every turn; a skill's body only when the model loads it | For the whole conversation |
| Arguments of a tool call | Once, as output the model writes | For the rest of the conversation |
| Tool results | Once per call | For the rest of the conversation, read again on every later turn |
| Errors, and the retries they cause | Once per failed call | For the rest of the conversation |

A rough example shows the sizes. Take a server with 20 tools whose
definitions take 150 tokens each: 3,000 tokens. In a conversation of 30
turns, the model reads them 30 times, or 90,000 input tokens, before any
tool is called. Add ten calls that return 2,000 tokens each. Spread over
the conversation, each result is read again on about half the turns, some
15 times: another 300,000 input tokens.

Three things follow:

- **Both parts matter.** Definitions cost the most in short conversations
  and for servers that are rarely used; results cost the most in long
  ones.
- **The context window is shared** by all connected servers, the
  conversation, and the model's own work. Every token your server takes is
  one the user's task cannot use, and in long contexts, models find the
  details that matter less reliably.
- **Hosts may help, but cannot be relied on.** Some drop or summarize old
  results, some load tool definitions only when needed (below), and most
  use prompt caching. A server that is cheap by design is cheap in every
  host.

## Measuring

Count what a server really sends: list its tools and call them, as a host
would:

```python
import json
from collections.abc import Callable

from mcp import Client
from mcp.server import MCPServer


def estimate(text: str) -> int:
    """A rough count: about four characters per token for English and JSON."""
    return round(len(text) / 4)


async def definition_costs(server: MCPServer, count: Callable[[str], int] = estimate) -> dict:
    """What each tool definition adds to every turn, in the form most hosts pass to the model."""
    async with Client(server) as client:
        tools = (await client.list_tools()).tools
    costs = {}
    for tool in tools:
        definition = {
            "name": tool.name,
            "description": tool.description,
            "input_schema": tool.input_schema,
        }
        costs[tool.name] = count(json.dumps(definition))
    return costs


async def result_cost(
    server: MCPServer, tool: str, arguments: dict, count: Callable[[str], int] = estimate
) -> int:
    """What one result adds to the conversation: the text content the model reads."""
    async with Client(server) as client:
        result = await client.call_tool(tool, arguments)
    return sum(count(block.text) for block in result.content if block.type == "text")
```

The functions take the counting as a parameter, because there is no single
right count. Every model family splits text into tokens its own way, and
even a new generation from the same provider can count noticeably more
tokens for the same text. The estimate of four characters per token is
good enough to compare designs and to notice growth. For exact numbers,
pass a function that asks your provider: Anthropic's API, for example, has
a token counting endpoint that takes tool definitions and messages for a
given model. Do not count with another provider's tokenizer; it counts
differently. Hosts also wrap definitions in their own formats, so no count
matches every host to the last token.

Budgets in the test suite then catch growth before it ships:

```python
import pytest

from orders import mcp
from token_costs import definition_costs, result_cost

TOOL_LIST_BUDGET = 1_500  # tokens per turn, for all of this server's tools together
RESULT_BUDGET = 2_000  # tokens for the result of a typical call


@pytest.fixture
def anyio_backend():
    return "asyncio"


@pytest.mark.anyio
async def test_tool_list_fits_its_budget():
    costs = await definition_costs(mcp)
    assert sum(costs.values()) <= TOOL_LIST_BUDGET, f"Tool definitions cost {costs}"


@pytest.mark.anyio
async def test_typical_search_fits_its_budget():
    assert await result_cost(mcp, "search_orders", {"customer": "C-1001"}) <= RESULT_BUDGET
```

`orders` is the server under test. A release that doubles a description,
or a change that makes a typical search return every field of every order,
now fails the build with the numbers in the message. For the sample
server, the estimate puts `search_orders` at about 120 tokens, `get_order`
at about 70, and a typical search result at about 290.

Measuring also shows what you did not write. The SDK generates input
schemas from function signatures, and gives every parameter and the schema
itself a title that repeats its name, such as `"title": "Customer"`; in the
sample, the titles make up about a sixth of each definition. A tool that
returns a string also gets an output schema, and every result a structured
copy of its text. For tools whose result is text, `structured_output=False`
removes both (Chapter 06).

## The fixed cost

Tool definitions, instructions, and skill descriptions are sent on every
turn, so every word in them is paid for many times:

- **Fewer tools.** One tool per goal, not one per endpoint of the system
  behind the server, and each user sees only the tools they may use
  (Chapter 04).
- **Descriptions that say what the model needs to choose,** including
  when not to use the tool, and nothing else: no marketing, no repetition
  of the schema, no history (Chapter 04).
- **Lean schemas.** Parameter descriptions only where the name and type do
  not say it; enumerations instead of explanations; few optional
  parameters; no deep nesting (Chapter 05).
- **Short server instructions** about how the tools fit together, not a
  manual (Chapter 04).
- **Skills for long guidance.** Only a skill's name and description are
  always loaded; its body only when the model needs it (Chapter 08).

Your server is rarely the only one. A user who connects five servers pays
for all five on every turn, and judges each by what it costs.

## Keep it cacheable

Model providers offer *prompt caching*: when a request begins with exactly
the same text as a recent one, the provider reuses the work already done
for that start, which makes the request cheaper and faster. Tool
definitions usually come first. At Anthropic, for example, the tools come
before the system prompt and the messages, reading from the cache costs
about a tenth of the normal input price or less, and writing to it costs a
quarter more than normal input, for a cache that lasts five minutes. Any
change to the tool list, such as a tool added, removed, or moved, or a
single character of a description, makes everything after it a cache
miss.

So the tool list must be the same, byte for byte, from one turn to the
next:

- **The same tools in the same order** for the same user (Chapter 04). The
  SDK lists tools in the order they were registered, which is stable as
  long as the code is.
- **No changing values in definitions:** no dates, counts, "currently 3
  open tickets", or build numbers. Put current facts in results.
- **No order that depends on chance.** A description or an enumeration
  built from a Python set changes order with every process start, because
  string hashing is randomized per process. Sort it.
- **Changes with releases,** and a change notification only when something
  really changed (Chapter 10). Every notification makes every subscribed
  client fetch the list again, and every real change costs every
  conversation its cache.

A list that depends on the user stays cacheable, as long as it is the same
for that user from turn to turn.

## Results

Chapter 06 covers what a result should contain. For token costs, a few of
its rules matter most:

- **Short by default, details on request.** The fields that answer typical
  questions, and a separate tool or a parameter for the rest.
- **Compact text.** One line per item instead of indented JSON with
  repeated keys. For ten orders, the estimate is about 110 tokens for the
  table in Chapter 06, and about 260 for the SDK's default JSON.
- **Nothing twice.** Hosts differ in whether the model reads the text, the
  structured content, or both. Keep the text compact, and send structured
  content only where programs use it.
- **Pages with small defaults,** and a maximum the model cannot exceed.
- **Resource links for large content,** such as files and reports. The
  host decides whether to read them, and how much (Chapter 06).
- **Short errors that say what to do.** An error that leads to three
  retries costs three calls and three results.

Text whose size the server does not control, such as log lines, search
hits, or documents, needs a limit in code. This helper fills a token budget
and says how to get the rest:

```python
from collections.abc import Callable

from token_costs import estimate

NOTE = 40  # tokens kept free for the note at the end


def fit(lines: list[str], budget: int, rest: Callable[[int, int], str]) -> str:
    """As many lines as fit into the token budget, then a note that says how to get the rest."""
    shown, used = [], 0
    for line in lines:
        used += estimate(line) + 1
        if used > budget - NOTE:
            break
        shown.append(line)
    text = "\n".join(shown)
    return text if len(shown) == len(lines) else text + "\n" + rest(len(shown), len(lines))
```

A log search uses it:

```python
from mcp.server import MCPServer

from budget import fit

LOG = [
    f"2026-12-12T10:{i % 60:02d}:00 ERROR payments: bank timeout, order A-{i}"
    for i in range(500)
]

mcp = MCPServer("logs")


@mcp.tool()
def search_logs(text: str, offset: int = 0) -> str:
    """Find log lines that contain the text, oldest first."""
    matches = [line for line in LOG if text in line][offset:]

    def rest(shown: int, total: int) -> str:
        return (
            f"Showing matches {offset + 1}-{offset + shown} of {offset + total}. "
            f"Narrow the text, or call again with offset={offset + shown}."
        )

    return fit(matches, budget=1_500, rest=rest)
```

A search for "ERROR" matches all 500 lines. The model gets the first 91,
about 1,400 tokens, and a last line: "Showing matches 1-91 of 500. Narrow
the text, or call again with offset=91." It knows the result is
incomplete, and how to get more; usually, a narrower search is the better
choice, and the note says so first.

The estimate is good enough at run time: it costs nothing, and the budget
leaves room for its error. Keep exact counting for tests and evaluations.

## Fewer calls per task

Every call costs more than its result. The model writes the arguments, the
host sends the whole conversation again, and the model reads it all
before the next step. A task that takes eight calls instead of three costs
five extra turns:

- **Tools for goals.** One call to `track_my_orders` instead of one for
  the user, one for their orders, and one for each order's shipment
  (Chapter 02 and Chapter 04).
- **Batch tools** for work on many items (Chapter 13).
- **Skills** that show the model the shortest way through a workflow,
  loaded only when needed (Chapter 08).
- **Tasks for slow work.** In a pair of tools, every check is a model turn;
  with a task, the client checks without the model (Chapter 09).
- **Errors that say what to do,** so that the model does not explore
  (Chapter 06).

Compare designs by the tokens per completed task, not per call. A tool
that returns more, but saves two calls, can be the cheaper one.

## Hosts that load tools on demand

More and more hosts avoid the fixed cost of large tool lists. Two
approaches are common:

- **Tool search.** The host gives the model a search tool, and adds the
  definitions of the tools it finds only when it finds them. Anthropic's
  API, for example, offers a tool search tool with deferred loading. It
  adds the definitions it finds to the conversation, not to the start of
  the request, so the cache stays valid.
- **Code that calls tools.** The model writes a program that calls tools,
  and only the program's output enters the conversation. Results then
  pass through code, where structured content and output schemas matter
  more than text.

Neither is universal, so design for hosts that load everything. But both
change what matters most. A model that searches for tools finds them by
their names and descriptions, so these must contain the words users and
models use: "refund" and "money back", not only `reverse_transaction`. And
the first sentence of a description should say what the tool is for.

## Budgets, measured

Give every tool a token budget for a typical result and a maximum for any
result, and decide them as part of the tool's design. Enforce the maximum
in code, as `fit` does, and test the typical result, as the tests above
do. Then measure what really happens:

- **In evaluations,** count the tokens per task for each model your users
  run, and compare designs by them, together with how often the task
  succeeds (Chapter 16).
- **In production,** record the size of every result per tool, and watch
  the largest ones; they show where a limit is missing (Chapter 18).

A tool that is cheap for a customer with five orders must stay cheap for
one with five thousand.

## Checklist

- [ ] The tool list has a token budget, checked in a test, with the counts
  in the failure message.
- [ ] Typical results of the main tools have budgets in tests; every
  result has a maximum enforced in code.
- [ ] Tokens are counted with the counting of the models your users use,
  or estimated for comparisons.
- [ ] Each tool exists for a goal; descriptions say what the model needs
  to choose, and schemas say the rest.
- [ ] Long guidance lives in skills, not in instructions or descriptions.
- [ ] The tool list is the same, byte for byte, from turn to turn: fixed
  order, no changing values, nothing built from unordered collections.
- [ ] Results are short by default, with details, pages, or resource
  links on request.
- [ ] Results do not say everything twice; tools whose result is text
  send no structured copy.
- [ ] Cut results say so, and say how to get the rest.
- [ ] Workflows take few calls: goal tools, batch tools, skills, and tasks.
- [ ] Names and descriptions contain the words that users and models use.
- [ ] Evaluations measure tokens per task across models, and production
  measures result sizes per tool.
