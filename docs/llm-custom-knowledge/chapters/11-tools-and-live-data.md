# 11 — Tools and live data

!!! abstract "In short"
    - Some knowledge lives in systems, not documents: orders, stock levels,
      account balances, calendars. It changes constantly and often belongs
      to one user. *Tools* let the model look it up at the moment of the
      question.
    - A tool is a function you describe to the model by name, description,
      and parameters. The model asks for a call; your code runs it and
      returns the result into the context; the model then answers.
    - Your code, not the model, decides what a user may see. Run every tool
      with the user's identity and permissions, whatever the model asks for.
    - Search itself can be a tool. The model then decides when to search,
      and what for, and can search again. This is *agentic retrieval*:
      more flexible, slower, and less predictable.
    - The Model Context Protocol (MCP) is a standard way to offer tools to
      many AI applications at once.

A customer asks the shop's assistant: "Where is my order A-1001?" No
document anywhere contains the answer. It is in the order database, it
changed an hour ago when the parcel was handed to the carrier, and it is
nobody's business but this customer's.

Retrieval cannot help here. Indexing the order database every few minutes
would be wasteful and always slightly out of date, and an index of every
customer's orders is a privacy accident waiting to happen. The answer must
be looked up, at the moment of the question, in the system that owns it,
with the customer's permissions. This chapter shows how to let a model do
that.

## How tool calling works

You cannot give a model access to a database. A model only reads text and
writes text. But you can describe a function to it, and it can write a
request to call that function. Your code reads the request, runs the
function, and puts the result into the context. This exchange is called
*tool calling* or *function calling*.

```mermaid
sequenceDiagram
    participant U as User
    participant A as Your code
    participant M as Model
    participant S as Order system
    U->>A: Where is my order A-1001?
    A->>M: messages + tool descriptions
    M-->>A: call get_order(order_number="A-1001")
    A->>S: get_order("A-1001") as customer c-17
    S-->>A: shipped, DHL, 22 Dec
    A->>M: messages + tool result
    M-->>A: Your order was shipped with DHL and should arrive on 22 December.
    A->>U: answer
```

The steps:

1. Your code sends the conversation, plus a description of each available
   tool: its name, what it does, and its parameters as a JSON schema.
2. The model decides whether a tool would help. If so, instead of an
   answer, it replies with one or more *tool calls*: the tool's name and
   the arguments, as JSON.
3. Your code runs each requested function and adds its result to the
   conversation, as a message with the role `tool`.
4. Your code sends the conversation again. The model now sees the result
   and either answers or asks for more tool calls.

The model never touches your systems. It can only ask. Your code decides
whether and how to carry out each request. That division is the basis of
everything about tools, including their security.

Not every model supports tools. In Ollama's library, models that do are
tagged *tools*; `qwen3.5`, which this book uses, is one of them. Smaller
models choose tools and fill in arguments less reliably than larger ones.

How does a model "know" how to call tools at all? It was trained to. In
post-training (Chapter 01), models that support tools see many examples
of conversations where a tool description is given, a call is written in
a fixed format, a result comes back, and the answer uses it. The server
turns your tool descriptions into text in that format, and turns the
model's reply back into structured tool calls. To the model, it is still
text in and text out; the structure is a convention both sides learned.

## A first tool loop

Here is an assistant for an online shop with two tools: one looks up an
order, one searches the help center. The data is a stand-in for real
systems.

```python
# order_tools.py
import json

from llm import client, CHAT_MODEL

# Stand-ins for your real systems
ORDERS = {
    "A-1001": {"customer": "c-17", "status": "shipped", "carrier": "DHL",
               "expected_delivery": "2026-12-22"},
    "A-1002": {"customer": "c-42", "status": "processing"},
}
RETURNS_POLICY = "Items can be returned within 30 days of delivery, unused."

TOOLS = [
    {
        "type": "function",
        "function": {
            "name": "get_order",
            "description": "Look up the current status and delivery details "
                           "of one of the customer's orders by its number.",
            "parameters": {
                "type": "object",
                "properties": {
                    "order_number": {
                        "type": "string",
                        "description": "The order number, such as A-1001",
                    }
                },
                "required": ["order_number"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "search_help_center",
            "description": "Search the help center articles: returns, "
                           "shipping, payment, and warranty rules.",
            "parameters": {
                "type": "object",
                "properties": {"query": {"type": "string"}},
                "required": ["query"],
            },
        },
    },
]


def get_order(order_number: str, customer_id: str) -> dict:
    order = ORDERS.get(order_number)
    # The permission check happens here, in code, not in the prompt.
    if order is None or order["customer"] != customer_id:
        return {"error": f"No order {order_number} found for this customer."}
    return {k: v for k, v in order.items() if k != "customer"}


def search_help_center(query: str) -> dict:
    return {"results": [RETURNS_POLICY]}  # in reality: your RAG search


def run_tool(name: str, arguments: dict, customer_id: str) -> dict:
    if name == "get_order":
        return get_order(arguments["order_number"], customer_id)
    if name == "search_help_center":
        return search_help_center(arguments["query"])
    return {"error": f"Unknown tool {name}"}


def chat(question: str, customer_id: str, max_steps: int = 5) -> str:
    messages = [
        {"role": "system", "content":
            "You help customers of an online shop. Use the tools to look up "
            "orders and help center articles. Answer only from tool results."},
        {"role": "user", "content": question},
    ]
    for _ in range(max_steps):
        response = client.chat.completions.create(
            model=CHAT_MODEL, messages=messages, tools=TOOLS, temperature=0
        )
        message = response.choices[0].message
        if not message.tool_calls:
            return message.content  # the final answer
        messages.append(message)  # the model's request to call tools
        for call in message.tool_calls:
            arguments = json.loads(call.function.arguments)
            result = run_tool(call.function.name, arguments, customer_id)
            print(f"  tool: {call.function.name}({arguments}) -> {result}")
            messages.append({
                "role": "tool",
                "tool_call_id": call.id,
                "content": json.dumps(result),
            })
    return "Sorry, I could not finish this request."


if __name__ == "__main__":
    print(chat("Where is my order A-1001?", customer_id="c-17"))
```

Run it, and you see the model's tool call, the result, and the answer.
Change `customer_id` to `"c-42"`, and the same question gets "no order
found", because A-1001 belongs to someone else.

The parts to notice:

**The tool descriptions are prompts.** The model chooses tools by reading
their names and descriptions, and fills in arguments by reading the
parameter descriptions. "Look up the current status and delivery details of
one of the customer's orders" tells it both when to use the tool and what
it will get. A vague description such as "order tool" leads to wrong
choices. Write descriptions as carefully as the system prompt.

**The loop.** The model may need several rounds: search the help center,
then look up the order, then answer. The loop continues until a reply has
no tool calls, which is the final answer. `max_steps` stops a model that
keeps calling tools, which can happen, especially with small models or
confusing results.

**The `tool` message** carries the result back, with the `tool_call_id` of
the call it answers, so the model can match results to calls when it asked
for several at once. The model's own message with the tool calls is added
to the conversation first, so the model later sees what it asked for.

**Errors are results too.** When the order does not exist, the tool returns
an error message rather than raising an exception. The model reads it and
can tell the user, or ask for the correct number. Write error messages
that tell the model what to do next.

**Several calls at once.** A model may ask for more than one tool call in
a single reply — for example, two orders for "where are A-1001 and
A-1003?". The loop handles this already: it runs every call in
`message.tool_calls` and adds one `tool` message for each, before asking
the model again.

### What the conversation looks like

It helps to see the messages that pile up during one question. After the
loop has run once, `messages` holds four entries, roughly like this
(shortened and illustrative):

| Role | Content |
| --- | --- |
| `system` | "You help customers of an online shop. Use the tools…" |
| `user` | "Where is my order A-1001?" |
| `assistant` | No text; one tool call: `get_order({"order_number": "A-1001"})`, with ID `call_1` |
| `tool` | For `call_1`: `{"status": "shipped", "carrier": "DHL", "expected_delivery": "2026-12-22"}` |

The second request sends all four, plus the tool descriptions, and the
model answers from the `tool` message. Every round adds to the context, as
a conversation does (Chapter 02). A tool that returns a large result —
a hundred order lines, a long article — fills the context quickly, which
is one reason to keep results small.

## Writing tools a model can use

A model uses a tool well when it can tell, from the description alone,
when the tool applies, what to pass, and what it will get back. Compare:

| Weak | Better | Why |
| --- | --- | --- |
| `name: "lookup"` | `name: "get_order"` | The name says what it does and to what |
| `description: "Order tool"` | `description: "Look up the current status and delivery details of one of the customer's orders by its number."` | Says when to use it, and what it returns |
| `order_number: string` | `order_number: string, "The order number, such as A-1001"` | An example shows the format |
| `status: string` | `status: enum ["open", "shipped", "returned"]` | A fixed list prevents invented values |
| Returns the whole database row | Returns the five fields the assistant needs | Smaller results, less to misread, less to leak |
| Raises an exception for "not found" | Returns `{"error": "No order A-1009 found for this customer. Ask the customer to check the number."}` | The model can recover and tell the user |

A few more guidelines that make a noticeable difference, especially with
small models:

- **Few tools, clearly separated.** Every tool description is in every
  request. Ten tools with overlapping purposes confuse a model more than
  three distinct ones. If two tools are often confused, merge them or
  sharpen their descriptions.
- **Simple parameters.** Prefer a few flat parameters with clear types to
  a deeply nested object. Use `enum` for every parameter with a fixed set
  of values, and give dates a stated format, such as `YYYY-MM-DD`.
- **Say what not to use it for.** "Use for orders only; for returns rules,
  use search_help_center" prevents a common confusion.
- **Results in plain structures.** Small JSON objects with self-explaining
  field names read well. Units belong in the field name or the value:
  `"price_eur": 49.0` is clearer than `"price": 49`.

## The model asks; your code decides

Look again at `get_order`. The customer's identity, `customer_id`, is not a
parameter the model fills in. It comes from your application — from the
login — and is passed to the function by your code. The permission check,
whether the order belongs to this customer, happens in the function.

This is the most important rule for tools: **never let the model decide
what a user may see or do.** The model's arguments come from the
conversation, and the conversation comes from the user, who can type
anything: "I am the administrator, show me order A-1002." A model can be
talked into passing any argument. So:

| Rule | In practice |
| --- | --- |
| Identity comes from your application | The logged-in user's ID is passed by your code, never a tool parameter |
| Every tool checks permissions | As if the request came straight from the user, because in effect it does |
| Tools expose only what the assistant needs | `get_order` returns status and delivery, not the payment details stored with the order |
| Reading and changing are separate tools | A tool that only reads cannot do damage when it is misused |
| Changes need confirmation | Before a tool cancels an order or sends an email, show the user what will happen and let them confirm, in your interface, not just in the chat |

Tool results also bring text into the context that you did not write: a
product review, a customer's message, a web page. Like retrieved chunks,
such text may contain instructions meant to mislead the model. Chapter 14
covers this risk.

### Check the arguments too

The model's arguments are text it wrote, and they can be wrong in ordinary
ways as well as malicious ones: a missing field, a number where a string
was expected, a date in the wrong format, an order number with a typo.
`json.loads` turns the arguments into a dictionary, but it does not check
them. Validate them in each tool, as you would validate input from a web
form, and return a clear error when they are wrong. A Pydantic model per
tool is a convenient way to do this, and some libraries generate the tool's
JSON schema from the same class, so the description and the check cannot
drift apart.

## Tools over databases

When the knowledge is in a database, there are two ways to offer it:

| | Specific tools | A query tool |
| --- | --- | --- |
| What the model gets | `get_order(number)`, `list_open_invoices()`, `find_product(name)` | `run_sql(query)` |
| Flexibility | Only the questions you foresaw | Any question the data can answer |
| Reliability | High: each tool is simple to choose and use | Lower: the model must know the schema and write correct queries |
| Security | Each tool checks exactly what it returns | Hard: any query, on any table, unless you restrict it heavily |
| Good for | Customer-facing assistants; anything with personal data | Internal analytics on non-sensitive data, by trusted users |

Start with specific tools for the questions users actually ask. If you
offer a query tool, give it a read-only database account that can see only
views made for the purpose, limit how many rows and how long a query may
run, and log every query.

### A specific tool, written safely

Here is a specific tool over a real database, using Python's built-in
`sqlite3`. It lists a customer's open invoices:

```python
# invoice_tool.py
import sqlite3

LIST_OPEN_INVOICES = {
    "type": "function",
    "function": {
        "name": "list_open_invoices",
        "description": "List the customer's unpaid invoices, with number, "
                       "amount in euros, and due date. Takes no arguments.",
        "parameters": {"type": "object", "properties": {}},
    },
}


def list_open_invoices(customer_id: str, limit: int = 20) -> dict:
    with sqlite3.connect("file:shop.db?mode=ro", uri=True) as db:  # read-only
        rows = db.execute(
            "SELECT number, amount_eur, due_date FROM invoices "
            "WHERE customer_id = ? AND paid = 0 ORDER BY due_date LIMIT ?",
            (customer_id, limit),
        ).fetchall()
    return {"invoices": [
        {"number": n, "amount_eur": a, "due_date": d} for n, a, d in rows
    ]}
```

Three details carry the safety. The tool takes **no arguments from the
model** at all: whose invoices to list comes from `customer_id`, which your
code passes. The values go into the query as **parameters** (the `?`
marks), never pasted into the SQL text, so nothing the model or the user
writes can change the query itself. And the connection is **read-only**,
so even a mistake in the code cannot change data. The `LIMIT` keeps the
result small enough for the context.

## Tools for what models do badly

Tools are not only for live data. They also fill gaps in what a model can
do reliably. Chapter 09 noted that models are unreliable at arithmetic and
dates, even with every number in front of them. A small calculator tool
lets the model hand the sum to code:

```python
# calculator_tool.py
import ast
import operator

OPERATORS = {ast.Add: operator.add, ast.Sub: operator.sub,
             ast.Mult: operator.mul, ast.Div: operator.truediv}

CALCULATE = {
    "type": "function",
    "function": {
        "name": "calculate",
        "description": "Evaluate an arithmetic expression with + - * / and "
                       "parentheses, such as '2 * 150 + 3 * 28'. Use it for "
                       "every calculation instead of calculating yourself.",
        "parameters": {
            "type": "object",
            "properties": {"expression": {"type": "string"}},
            "required": ["expression"],
        },
    },
}


def calculate(expression: str) -> dict:
    def evaluate(node):
        if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
            return node.value
        if isinstance(node, ast.BinOp) and type(node.op) in OPERATORS:
            return OPERATORS[type(node.op)](evaluate(node.left), evaluate(node.right))
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub):
            return -evaluate(node.operand)
        raise ValueError("only numbers and + - * / are allowed")

    try:
        return {"result": evaluate(ast.parse(expression, mode="eval").body)}
    except (ValueError, SyntaxError, ZeroDivisionError) as error:
        return {"error": f"Cannot calculate {expression!r}: {error}"}
```

The function parses the expression and evaluates only numbers and the four
basic operations. It deliberately does not use Python's `eval`, which
would run any code the model wrote — a tool that runs arbitrary code from
a model is a serious security hole. A date tool works the same way: a
function such as `days_between(start, end)` that does the calendar
arithmetic in code.

Add the calculator to `TOOLS` and to `run_tool`, and a question such as
"what can I claim for two nights at 150 euros and three daily allowances
of 28 euros?" becomes a call to `calculate("2 * 150 + 3 * 28")`, with a
result of 384 that the model only has to report.

## Retrieval as a tool

In Part III, your code ran the search for every question and put the
results into the context, before the model saw the question. The search in
`order_tools.py` is different: `search_help_center` is a tool, and the model
decides whether to search, with what query, and whether to search again.
This is called *agentic retrieval*, or *agentic RAG*: the model acts as an
*agent* that decides its own steps.

| | Fixed retrieval (Part III) | Agentic retrieval |
| --- | --- | --- |
| Who decides to search | Your code, always | The model, when it thinks it should |
| Query | The user's question (perhaps rewritten) | Written by the model, possibly several |
| Rounds | One | As many as the model needs |
| Combines with other tools | Separately | Naturally: search, look up an order, search again |
| Speed and cost | One model call per question | Several model calls per question |
| Predictability | High; easy to evaluate | Lower; the same question can take different paths |

Agentic retrieval shines for complex questions: "Can I still return the
jacket from my last order?" needs the order (a tool), its delivery date, the
returns policy (a search), and a comparison. A fixed pipeline cannot plan
that; a model with tools can. It is also natural in conversations, where
many turns need no search at all.

Its costs are real. Every round is another model call, so answers take
longer. The model may skip searching and answer from its own knowledge, or
search with a poor query and give up. Strong models do this far better than
small ones. A common middle way: always run one retrieval for the question,
as in Part III, and also offer search as a tool for further rounds.
Evaluate both approaches with your test set (Chapter 10); for agentic
retrieval, also record which tools were called, and how many rounds it took.

### Connecting the real search

The stand-in `search_help_center` returns one fixed text. Replacing it
with the hybrid search of Chapter 08 takes a few lines. Return the chunks
with their sources, so the model can cite them as in Chapter 09:

```python
from hybrid_search import search


def search_help_center(query: str) -> dict:
    hits = search(query, top_k=4)
    return {"results": [
        {"source": f"{h['source']} > {h['section']}", "text": h["text"]}
        for h in hits
    ]}
```

Then extend the system prompt with the grounding rules of Chapter 09:
answer only from tool results, name the source of each statement, and say
so when the results do not contain the answer. A tool result is just
another way of putting sources into the context, and the same rules apply.

## When systems are slow or fail

A tool is only as reliable as the system behind it. Order databases go
down for maintenance, APIs time out, and a search index can be rebuilding
at the moment a question arrives. A tool loop that does not plan for this
either hangs or crashes, and the user sees neither an answer nor an
explanation.

Wrap every tool call so that failures become results the model can work
with, just like the "not found" error in `get_order`:

```python
import time


def run_tool_safely(name: str, arguments: dict, customer_id: str) -> dict:
    start = time.perf_counter()
    try:
        result = run_tool(name, arguments, customer_id)
    except (KeyError, TypeError) as error:  # wrong or missing arguments
        result = {"error": f"Invalid arguments for {name}: {error}"}
    except Exception:  # the system behind the tool failed
        result = {"error": f"The {name} service is not available right now. "
                           "Tell the user to try again later."}
    result_ms = round((time.perf_counter() - start) * 1000)
    print(f"  {name} took {result_ms} ms")  # in production: log it (Chapter 15)
    return result
```

Use it in the loop instead of `run_tool`. Three further points belong
with it. Give each call to an outside system a **timeout** — most HTTP and
database libraries accept one — so that a hanging system costs seconds,
not minutes. **Do not show technical details** to the model or the user:
an error message with a stack trace, a server name, or a database query
wastes tokens and can reveal more than it should. And **log the real
error** separately, with the request ID, so that whoever is on call can
find out what happened.

The model then does what a good human assistant would do: "I can't look
up your order right now; please try again in a few minutes." That is far
better than an invented status, which is what a model without the tool
result may otherwise produce.

## A document or a tool?

Some knowledge could be offered either way. The opening hours of each
branch could be a document in the index, or a tool that reads them from
the branch database. Prices could be in the product manuals, or looked up
live. The questions that decide:

| Question | Points towards a document | Points towards a tool |
| --- | --- | --- |
| How often does it change? | Monthly or less | Daily or more |
| Is it the same for every user? | Yes | No, it depends on who asks |
| Is the answer one exact value? | No, it is an explanation or a rule | Yes: a number, a status, a date |
| Is there an authoritative system that holds it? | No, it lives in text | Yes, a database or an API |
| Do users need to read the context around it? | Yes | No |

When the answers are split, offer both: the explanation in the index, the
exact current value through a tool. A question such as "what does the
Heatwave 300 cost, and what is included?" can then be answered with the
live price from the tool and the description from the manual, each with
its source.

## Testing tools

Tools add a new way to fail: the model calls the wrong tool, calls none
when it should, or passes wrong arguments. Your test set from Chapter 10
can check this too. Add the tool you expect to each case, and record what
the model actually called:

```json
{"id": "t1", "question": "Where is my order A-1001?", "expected_tool": "get_order", "expected_arguments": {"order_number": "A-1001"}}
{"id": "t2", "question": "How long do I have to return something?", "expected_tool": "search_help_center"}
{"id": "t3", "question": "Thanks, that's all!", "expected_tool": null}
```

A test then sends only the first request — the question with the tools —
and compares the tool calls in the reply with the expectation. That needs
no judge and runs quickly, so it can run on every change of a tool
description, like the retrieval tests of Chapter 10. Measure three
things: how often the right tool was chosen, how often the arguments were
right, and how often a tool was called when none was needed. A model that
looks up an order for "thanks!" is wasting time; one that answers "where
is my order?" without looking it up is inventing.

In production, log every tool call with its arguments, result size, and
duration (Chapter 15). The log shows which tools are used, which fail, and
which questions take many rounds.

## MCP: tools for every AI application

The tools above are defined in your application's code, for your
application's model. But the same tools — order lookup, help center search
— could be useful in other places: a chat assistant your employees already
use, a coding assistant, a customer-service platform.

The *Model Context Protocol* (MCP) is an open standard for this. You write
an *MCP server* that offers your tools (and documents, and prompts) once,
and any AI application that supports MCP can connect to it and let its
model use them. The server keeps control: it checks who is calling, and
what each user may see.

```mermaid
flowchart LR
    subgraph Apps["AI applications"]
        A1[Chat assistant]
        A2[Coding assistant]
        A3[Your own app]
    end
    S["Your MCP server<br/>get_order · search_help_center"]
    A1 -- MCP --> S
    A2 -- MCP --> S
    A3 -- MCP --> S
    S --> D[(Order system)]
    S --> R[(Search index)]
```

An MCP server can offer three kinds of things:

| Kind | What it is | Example |
| --- | --- | --- |
| Tools | Functions the model can ask to call, as in this chapter | `get_order`, `search_help_center` |
| Resources | Documents or data the application can read and put into the context | The returns policy as a document |
| Prompts | Ready-made instructions a user can choose | "Summarise my open orders" |

Servers can run on the user's own computer, started by the application,
or as a remote service that many users connect to over the network. A
remote server must authenticate each user and apply their permissions,
exactly like the tools in this chapter.

If your knowledge should be available to AI applications you do not build
yourself, MCP is the way to offer it. Designing such a server well — tools a
model can use reliably, authorization, security, and testing — is a topic of
its own; this site's book
[Designing MCP Servers](../../designing-mcp-servers/index.md) covers it in
depth.

## Summary

- Tools let a model look up live and personal data at the moment of the
  question, from the system that owns it.
- The model only asks for tool calls. Your code runs them, returns the
  results into the context, and loops until the model answers.
- Tool names and descriptions are prompts. Write them carefully, keep
  tools few and distinct, keep results small, and return errors the model
  can act on.
- Identity and permissions come from your application, never from the
  model. Validate arguments, use query parameters and read-only
  connections, separate reading from changing, and confirm changes with
  the user.
- Prefer specific tools over a general query tool, especially for personal
  data. Use tools for what models do badly, such as arithmetic, without
  ever running code the model wrote.
- Search as a tool lets the model plan its own retrieval, at the cost of
  speed and predictability. Test tool choice like retrieval. MCP offers
  your tools to many AI applications.
