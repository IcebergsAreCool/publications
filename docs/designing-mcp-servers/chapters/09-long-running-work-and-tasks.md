# 09 — Long-running work and tasks

!!! abstract "In short"
    - A call that takes more than a few seconds reports its progress and
      stops cleanly when the client cancels it. Work that cannot be undone
      is done last, and then finished even if the client goes away.
    - Work that takes longer than a client waits answers with a *task*: an
      ID that the client uses to check on the work, answer its questions,
      cancel it, and fetch the result later.
    - Create a task only for clients that declared the Tasks extension, and
      only once it is stored where every instance can find it.
    - Bind every task to the user who started it, give it a lifetime, and
      tell clients how often to check. Cancelling is a request that may come
      too late.
    - Few hosts support tasks yet. Every slow tool also needs a way to work
      for the others.

An accounting server offers `export_transactions`, which exports a year's
transactions as a CSV file. For a large company, that takes forty minutes.
The gateway in front of the server closes connections after a minute. The
model sees a timeout, assumes the call failed, and calls again. Now two
exports are running, then three. Meanwhile the user has closed the laptop,
and the exports run on for nobody.

Two different problems hide here. Some calls take a minute instead of a
second: the user wants to see that something is happening, and to be able
to stop it. Other work takes longer than any client waits: it must go on
without an open connection, and deliver its result later. This chapter
covers both, from progress and cancellation in ordinary calls to the Tasks
extension and what to offer hosts without it.

## How long is too long?

| Expected duration | What to offer |
| --- | --- |
| A few seconds | An ordinary call |
| Up to a minute or two | An ordinary call that reports progress and can be cancelled |
| Longer, or the client may go away before the end | A task, for clients that declared the Tasks extension, and a fallback for the others |

The limits come from outside the server. Hosts set timeouts for tool
calls, gateways and load balancers close idle connections, and users stop
waiting. Measure how long a tool takes in production, at the slow end, not
on average, and say in its description how long it may take, so that the
model can tell the user.

## Progress and cancellation in ordinary calls

A tool that imports a bank statement matches each row to open invoices,
which takes a while for large statements, and then writes all rows at
once:

```python
import anyio

from mcp.server import MCPServer
from mcp.server.mcpserver import Context

mcp = MCPServer("accounting")

LEDGER: dict[str, list[dict]] = {"checking": []}


async def download_statement(statement_url: str) -> list[dict]:
    """Stands in for downloading and parsing the bank's statement file."""
    return [{"date": "2026-11-03", "amount": -42.5, "text": f"Row {i}"} for i in range(1, 451)]


async def match_rows(account: str, rows: list[dict]) -> list[dict]:
    """Stands in for matching rows to open invoices, the slow part."""
    await anyio.sleep(0.05)
    return rows


async def commit(account: str, rows: list[dict]) -> None:
    """Stands in for writing all rows in one database transaction."""
    await anyio.sleep(0.05)
    LEDGER[account] += rows


@mcp.tool()
async def import_statement(account: str, statement_url: str, ctx: Context) -> str:
    """Import a bank statement into an account. Large statements take up to two minutes."""
    rows = await download_statement(statement_url)
    matched = []
    for start in range(0, len(rows), 100):
        await ctx.report_progress(start, len(rows), f"Matched {start} of {len(rows)} rows")
        matched += await match_rows(account, rows[start : start + 100])
    with anyio.CancelScope(shield=True):  # once the commit has started, finish it
        await commit(account, matched)
    return f"Imported {len(matched)} rows into {account}."
```

### Progress

A client that wants progress sends a `progressToken` in the request's
`_meta`. The server then sends notifications for that token while it works:

```json
{
  "jsonrpc": "2.0",
  "method": "notifications/progress",
  "params": {"progressToken": "p-7", "progress": 200, "total": 450, "message": "Matched 200 of 450 rows"}
}
```

`ctx.report_progress` sends them, and does nothing if the client asked for
no progress. The rules are few: `progress` must increase with every
notification, `total` may be left out when it is unknown, and no
notification may follow the result. Beyond that:

- **Report in steps a person notices.** A notification per batch, or every
  few seconds, is enough. Thousands per second load the client and say
  nothing more.
- **Write the message for the user.** Hosts may show it as it is: "Matched
  200 of 450 rows", not "batch 3 done".
- **Progress does not extend every deadline.** A client may restart its
  timeout when progress arrives, but the specification also lets it keep a
  maximum. Progress makes a slow call bearable; it does not turn a call
  into a task.

### Cancellation

Clients cancel calls, and they do not always say so politely. Over
Streamable HTTP, closing the response stream is the cancellation. Over
stdio, the client sends `notifications/cancelled` with the request's ID.
Either way, the server should stop the work, free what it holds, and send
no result.

In the Python SDK, cancellation arrives as `CancelledError` at the next
`await` in the tool. Over HTTP, a client that disconnects during the
matching stops the tool there, and nothing is written. That is safe only
because of how the tool is built:

1. **Do the work that cannot be undone last,** in one step. The import
   reads and matches first, and writes everything in one transaction at
   the end. A cancellation before the commit leaves nothing behind.
2. **Finish what has started.** Once the commit begins, a cancellation must
   not leave half of the rows written. The shielded scope lets the commit
   complete even if the client has gone away.
3. **Expect cancellations that come too late.** A client may cancel after
   the commit, or lose the result on the way. The import has happened, and
   the model may try again. A tool like this one should remember which
   statements it has imported, and answer a second import of the same
   statement with what happened the first time (Chapter 04).
4. **Clean up in `finally` blocks,** not in code that runs only on success:
   temporary files, locks, and connections to other systems.

## When to answer with a task

A task decouples the work from the request. The client calls the tool as
usual, but instead of the result, the server answers at once with a task
ID. The client checks on the task with `tasks/get` until it is finished,
and the result arrives with the last check. The user can close the laptop
in between; the work goes on, and the result waits.

Tasks come from the [Tasks
extension](https://modelcontextprotocol.io/extensions/tasks/overview)
(`io.modelcontextprotocol/tasks`), which is on its way into the core
protocol. A few rules define who decides what:

- **Only `tools/call` can answer with a task.** Resources and prompts
  cannot.
- **The server decides,** call by call. The client cannot ask for a task,
  and must handle both an ordinary result and a task.
- **Only for clients that declared the extension,** in the capabilities of
  that request. To anyone else, the server answers in the call. If it
  cannot, the specification provides error -32021, which names the missing
  extension in `requiredCapabilities`.
- **Only once the task exists.** The server must not send the task ID
  before the task is stored, so that `tasks/get` finds it at once, at any
  instance.
- **Ask questions before the task starts, if you can.** The specification
  recommends settling input-required exchanges (Chapter 07) while the call
  is still synchronous, and creating the task afterwards.

Revision 2025-11-25 had an experimental form of tasks. The extension is not
compatible with it: the client no longer asks for a task with a `task`
parameter in `tools/call`, and servers must ignore that parameter.

## A task from start to finish

A task is always in one of five states:

```mermaid
stateDiagram-v2
    [*] --> working
    working --> input_required
    input_required --> working
    working --> completed
    working --> failed
    working --> cancelled
    input_required --> cancelled
    completed --> [*]
    failed --> [*]
    cancelled --> [*]
```

| State | Meaning | What `tasks/get` adds |
| --- | --- | --- |
| `working` | The work is in progress | — |
| `input_required` | The work waits for the user | `inputRequests`: the questions, as in Chapter 07 |
| `completed` | The work is done | `result`: the complete tool result, which may be a tool error with `isError: true` |
| `failed` | The work ended with a protocol error | `error`: the JSON-RPC error |
| `cancelled` | The work was stopped at the client's request | — |

The last three states are final. Note the difference between `completed`
and `failed`: an export that finds no transactions for the year completes,
with a tool error that says so (Chapter 06). `failed` is for the errors that
would have been protocol errors in an ordinary call.

The client uses three methods, each with the task ID in `taskId`:

| Method | What it does | Answer |
| --- | --- | --- |
| `tasks/get` | Returns the task's state, and its result or error once it is final | The task |
| `tasks/update` | Sends answers to the task's questions in `inputResponses` | An empty acknowledgment |
| `tasks/cancel` | Asks the server to stop the work | An empty acknowledgment |

The Python SDK has no Tasks extension in version 2.3. This one is built on
the SDK's extension interface. Its interceptor sees every tool call before
the tool does, and turns calls of slow tools into tasks for clients that
declared the extension:

```python
import asyncio
import secrets
from collections.abc import Awaitable
from datetime import datetime, timedelta, timezone
from typing import Any

from mcp import MCPError
from mcp.server.extension import Extension, MethodBinding
from mcp.types import INVALID_PARAMS, CallToolResult, RequestParams

TASKS: dict[str, dict[str, Any]] = {}  # in production: a database that every instance shares
JOBS: dict[str, asyncio.Task] = {}  # in production: a durable job queue and its workers
LIFETIME = timedelta(hours=24)


def current_user() -> str:
    """Stands in for the user named by the verified access token (Chapter 11)."""
    return "user-17"


def timestamp() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


class TaskParams(RequestParams):
    task_id: str


class UpdateTaskParams(TaskParams):
    input_responses: dict[str, Any]


class Tasks(Extension):
    """Runs slow tools as tasks for clients that declared the Tasks extension."""

    identifier = "io.modelcontextprotocol/tasks"

    def __init__(self, slow_tools: set[str]) -> None:
        self.slow_tools = slow_tools

    async def intercept_tool_call(self, params, ctx, call_next):
        capabilities = ctx.session.client_capabilities
        declared = (capabilities.extensions or {}) if capabilities else {}
        if params.name not in self.slow_tools or self.identifier not in declared:
            return await call_next(ctx)  # answer in this call, as for any tool
        task_id = "task_" + secrets.token_urlsafe(16)
        now = timestamp()
        TASKS[task_id] = {
            "owner": current_user(),
            "expires": datetime.now(timezone.utc) + LIFETIME,
            "fields": {
                "taskId": task_id,
                "status": "working",
                "createdAt": now,
                "lastUpdatedAt": now,
                "ttlMs": int(LIFETIME.total_seconds() * 1000),
                "pollIntervalMs": 5000,
            },
        }  # stored before the client learns the task ID
        JOBS[task_id] = asyncio.create_task(self.run(task_id, call_next(ctx)))
        return {"resultType": "task", **TASKS[task_id]["fields"]}

    async def run(self, task_id: str, work: Awaitable[CallToolResult]) -> None:
        try:
            result = await work
        except asyncio.CancelledError:
            self.finish(task_id, "cancelled", statusMessage="Cancelled at the user's request.")
        except MCPError as error:
            error_data = error.error.model_dump(exclude_none=True)
            self.finish(task_id, "failed", statusMessage=error.message, error=error_data)
        else:
            outcome = result.model_dump(by_alias=True, mode="json", exclude_none=True)
            self.finish(task_id, "completed", result=outcome)
        finally:
            JOBS.pop(task_id, None)

    def finish(self, task_id: str, status: str, **outcome: Any) -> None:
        TASKS[task_id]["fields"].update(status=status, lastUpdatedAt=timestamp(), **outcome)

    def methods(self) -> list[MethodBinding]:
        return [
            MethodBinding("tasks/get", TaskParams, self.get_task),
            MethodBinding("tasks/update", UpdateTaskParams, self.update_task),
            MethodBinding("tasks/cancel", TaskParams, self.cancel_task),
        ]

    def load(self, task_id: str) -> dict[str, Any]:
        task = TASKS.get(task_id)
        if task is None or task["owner"] != current_user():  # others' tasks do not exist
            raise MCPError(INVALID_PARAMS, "Failed to retrieve task: Task not found")
        if task["expires"] < datetime.now(timezone.utc):
            del TASKS[task_id]
            raise MCPError(INVALID_PARAMS, "Failed to retrieve task: Task has expired")
        return task

    async def get_task(self, ctx: Any, params: TaskParams) -> dict[str, Any]:
        return dict(self.load(params.task_id)["fields"])

    async def update_task(self, ctx: Any, params: UpdateTaskParams) -> dict[str, Any]:
        self.load(params.task_id)
        return {}  # these tasks ask no questions, so every answer is ignored

    async def cancel_task(self, ctx: Any, params: TaskParams) -> dict[str, Any]:
        self.load(params.task_id)
        job = JOBS.get(params.task_id)
        if job is not None:  # a finished task keeps its outcome
            job.cancel()
        return {}
```

The tool itself does not know whether it runs as a task:

```python
import asyncio

from mcp.server import MCPServer

from tasks import Tasks

mcp = MCPServer("accounting", extensions=[Tasks(slow_tools={"export_transactions"})])


@mcp.tool()
async def export_transactions(year: int) -> str:
    """Export all transactions of a year as a CSV file. Takes up to an hour."""
    for month in range(1, 13):
        await asyncio.sleep(0.1)  # stands in for reading a month of transactions
    return f"The export is ready: https://accounting.example/exports/{year}.csv"
```

A client without the extension gets the result in the call. A client that
declared it gets an answer at once (the `_meta` of each result is left
out):

```json
{
  "resultType": "task",
  "taskId": "task_cC9ex1YSkn5Gihj9ksBI2w",
  "status": "working",
  "createdAt": "2026-12-12T17:50:17Z",
  "lastUpdatedAt": "2026-12-12T17:50:17Z",
  "ttlMs": 86400000,
  "pollIntervalMs": 5000
}
```

Later, `tasks/get` returns the result:

```json
{
  "resultType": "complete",
  "taskId": "task_cC9ex1YSkn5Gihj9ksBI2w",
  "status": "completed",
  "createdAt": "2026-12-12T17:50:17Z",
  "lastUpdatedAt": "2026-12-12T17:50:18Z",
  "ttlMs": 86400000,
  "pollIntervalMs": 5000,
  "result": {
    "content": [
      {"type": "text", "text": "The export is ready: https://accounting.example/exports/2025.csv"}
    ],
    "structuredContent": {"result": "The export is ready: https://accounting.example/exports/2025.csv"},
    "isError": false,
    "resultType": "complete"
  }
}
```

A task the user may not see, or one that never existed, gets the same
answer:

```json
{"code": -32602, "message": "Failed to retrieve task: Task not found"}
```

Over HTTP, requests about a task carry its ID in the `Mcp-Name` header, as
tool calls carry the tool's name (Chapter 05). Gateways can route and limit
them without reading the body.

## Polling hints and lifetime

Two numbers in every task tell the client how to behave.

**`pollIntervalMs`** says how often to check. Clients should follow it,
and servers may limit clients that check more often (Chapter 13). Choose it
from the expected duration: every few seconds for work of a few minutes,
every minute for work of an hour. The value may change from one answer to
the next, for example when the work nears its end. A client that wants to
hear about changes instead can listen for `notifications/tasks` with
`subscriptions/listen`, naming the task IDs it cares about (Chapter 10).

**`ttlMs`** says how long the task exists, counted from its creation;
`null` means without limit. After that, the server may delete the task and
its result, and answers with "Task has expired", or with "Task not found"
once it has purged the task. The lifetime is also a promise about data: a
result may contain personal or confidential data, and it should not live
longer than the user needs it. Twenty-four hours, as in the sample, gives a
user time to come back the next morning. Avoid `null`.

While the task works, `statusMessage` can say what is happening: "Read 7
of 12 months". That is how a task reports progress. Progress notifications
must not be sent for tasks.

## Questions along the way

Some questions come up only during the work. An export may find payroll
transactions, which contain salaries, and need the user to decide whether
to include them. The task then moves to `input_required`, and `tasks/get`
carries the question:

```json
{
  "resultType": "complete",
  "taskId": "task_cC9ex1YSkn5Gihj9ksBI2w",
  "status": "input_required",
  "statusMessage": "Waiting for the user to decide about payroll transactions.",
  "createdAt": "2026-12-12T17:50:17Z",
  "lastUpdatedAt": "2026-12-12T17:52:03Z",
  "ttlMs": 86400000,
  "pollIntervalMs": 5000,
  "inputRequests": {
    "include_payroll": {
      "method": "elicitation/create",
      "params": {
        "mode": "form",
        "message": "2025 has 1,204 payroll transactions, which show salaries. Include them in the export?",
        "requestedSchema": {
          "type": "object",
          "properties": {"include": {"type": "boolean", "description": "Include payroll transactions?"}},
          "required": ["include"]
        }
      }
    }
  }
}
```

The client asks the user and sends the answer with `tasks/update`:

```json
{
  "jsonrpc": "2.0",
  "id": 7,
  "method": "tasks/update",
  "params": {
    "taskId": "task_cC9ex1YSkn5Gihj9ksBI2w",
    "inputResponses": {
      "include_payroll": {"action": "accept", "content": {"include": false}}
    }
  }
}
```

The server acknowledges at once, with an empty result, and the work goes on
in the background. For the server, that means:

- **Store the question and the answer with the task,** not in the
  process that asked: the answer may arrive at any instance, and the
  worker that continues may be another one.
- **Use every key only once** in the life of a task. A second question
  gets a new key, even if it asks the same thing again.
- **Ignore answers you did not ask for,** or that were already answered,
  and accept answers to some questions while others are still open.
- **The next `tasks/get` may still show `input_required`** for a moment.
  The update is acknowledged, not necessarily processed yet.
- **A task is not a channel with more trust.** The rules of Chapter 07
  apply unchanged: ask only in modes the client declared, never ask for
  secrets in a form, and check the answers.

The sample's tasks ask no questions, so its `tasks/update` accepts any
answer and ignores it.

## Cancellation that may come too late

`tasks/cancel` asks the server to stop. It is a request, not a command: the
server acknowledges it at once, and stops the work if it still can. A task
that completed a moment earlier stays completed, with its result. In the
sample, a cancellation after the end changes nothing, and one during the
work ends the task as `cancelled`. For tasks, clients use `tasks/cancel`,
never `notifications/cancelled`.

The rules from ordinary calls apply here too, at a larger scale:

- **Check for cancellation between steps,** and make the step that cannot
  be undone the last one.
- **Say what happened** in `statusMessage` when the task ends: whether
  anything was written, and what is left to do.
- **A task that cannot stop any more completes.** The client keeps
  checking until the task is final, and learns from the state, not from
  the acknowledgment, how it ended.

## Task IDs belong to the user who started them

A task ID gives access to the work and its result, so it gets the
protection a handle gets (Chapter 07), and more:

- **Make task IDs unguessable.** The specification allows a server without
  authorization to treat the task ID as the only credential, which works
  only if nobody can guess it.
- **Check the caller on every request** about a task, if the server knows
  its users. `load` in the sample compares the task's owner with the user
  of the current request.
- **Reveal nothing about other users' tasks.** A task that belongs to
  someone else is answered like one that does not exist. Logs and metrics
  must not let one caller learn about another's tasks either.
- **There is no list of tasks.** The extension has no `tasks/list` on
  purpose. A client that loses a task ID cannot look it up, and nobody can
  browse others' work.

## Tasks in a stateless server with several instances

The sample keeps everything in one process: the tasks in a dictionary, the
work in `asyncio` tasks. That shows the protocol, but it breaks as soon as
there is a second instance or a restart. In production:

| Concern | In the sample | In production |
| --- | --- | --- |
| The task record | A dictionary | A database that every instance reads and writes |
| The work | An `asyncio` task in the process that took the call | A job in a durable queue, run by workers |
| Cancellation | `job.cancel()` in the same process | A flag on the task, which the worker checks between steps |
| A worker that dies | The task is lost | The worker renews a lease on the task. When the lease runs out, the job is retried or the task fails with a message |
| The result | Kept in memory | Kept with the task, and deleted when the task expires. Large results are files behind resource links (Chapter 06) |

The order matters in every row: the task record exists before the client
sees the ID, the job is queued before the call is answered, and a final
state is written only once. Polling also adds load, which grows with the
number of tasks and the number of clients. Chapter 13 covers how to limit
it, and Chapter 10 covers what instances share.

## Clients without the extension

Few hosts support the Tasks extension yet, so most users reach a slow tool
without it. The sample falls back to answering in the call, which suits
work of a minute or two. Longer work needs a different fallback:

| Fallback | How it works | Its cost |
| --- | --- | --- |
| Answer in the call, with progress | The tool reports progress and finishes within the client's timeout | Works only for work that is short enough |
| A pair of tools with a handle | `start_export` returns an export ID; `get_export` returns the state or the result (Chapter 07) | Works with every host, but the model has to check back, and every check is a model turn that costs tokens (Chapter 14) |
| Delivery outside MCP | The tool starts the work and says where the result will appear: an email, a page in your application | The model cannot use the result in the same conversation |
| Refuse | Error -32021, naming the Tasks extension in `requiredCapabilities` | The user gets nothing; use it only if nothing else works |

A pair of tools should tell the model when to check again, in the result:
"The export has started. Check again with `get_export` in about ten
minutes." Without that, models check every few seconds, or never. Whatever
the fallback, it runs on the same job queue as the tasks, so there is only
one way to do the work.

## Checklist

- [ ] Every tool's description says how long it may take, based on
  measurements at the slow end.
- [ ] Calls that take more than a few seconds report progress in steps a
  person notices, with messages written for the user.
- [ ] Work that cannot be undone happens last and in one step, is finished
  once it has started, and is safe to request twice.
- [ ] Tasks are created only for clients that declared the extension in
  that request, and only after the task is stored where every instance
  finds it.
- [ ] Questions are asked before the task starts where possible, and
  questions during a task follow the rules of Chapter 07.
- [ ] Every task has a lifetime that suits its data, a polling interval
  that suits its duration, and a status message that says what is
  happening.
- [ ] Cancelling is cooperative. A task that finished before the
  cancellation keeps its result, and the status message says what was done.
- [ ] Task IDs are unguessable, checked against the caller on every
  request, and never revealed to other users.
- [ ] The work runs on a durable queue, with leases that turn lost workers
  into retries or failed tasks.
- [ ] Clients without the extension get a fallback that suits the
  duration: an answer in the call, a pair of tools with a handle, or
  delivery outside MCP.
