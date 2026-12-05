# 10 — Models and interaction

!!! abstract "In short"
    - The application talks to the model only through its own port. The
      port's contract, not the model's behavior, is what the core relies on.
    - Any model call can fail, refuse, return unusable output, or answer
      differently than last time. The adapter and the core turn each of these
      into a defined outcome.
    - The application controls what goes into the model and checks what comes
      out. Prompts improve the odds of a good answer; they guarantee nothing.
    - Pin the model version, store accepted answers instead of asking again,
      and treat every change to the model or the prompt as a release.

From the application's point of view, a model is an unusual dependency. It is
slow, it costs money for every call, and it can give different answers to the
same question. Its behavior can change when the provider releases a new
version, sometimes under the same name. This chapter is about how the
application works with such a dependency: what the port promises, how
unreliable answers become defined outcomes, how the application controls what
the model sees, and how to choose and change models without changing the
application.

## The model is a driven adapter

Everything specific to the model happens inside one driven adapter, behind a
model port that the core defines (Chapter 04). The port speaks the language
of the business, such as `propose(ticket) -> TriageProposal`. The adapter owns
the provider's client library, the prompt, the output schema, timeouts, and
parsing. The core never sees raw model text.

So the rest of the application depends on the port's contract, not on any
particular model. Candidate models, prompt versions, and simple rule-based
versions are just different adapters for the same port.

## Define what the port promises

Write down the port's contract in terms the core can rely on, whichever model
sits behind it:

- **What a result looks like**: its type, its allowed values, and its limits,
  such as a category from a fixed list and a summary of at most 400
  characters.
- **Which failures can occur**: the model is unavailable, it refuses, or its
  output cannot be used.
- **What a result does *not* promise**: that it is correct, or that the next
  call with the same input returns the same thing.

The `TriageModel` port in Chapter 04 is an example. Its description says that
the proposal is untrusted, and it names the failure the core must expect.
Every adapter must keep this contract, and the core is written against the
contract alone.

## Turn every answer into a defined outcome

A model call can end in more ways than an ordinary function call. Give each
of them a defined path through the application:

| The model… | The adapter… | The core… |
| --- | --- | --- |
| times out, is rate-limited, or the provider fails | raises `ModelUnavailable` | uses its fallback: a rule-based adapter, a clear error, or a person (Chapter 04) |
| refuses, or returns nothing useful | reports this as an outcome of its own | treats it as "no result", never as a success |
| returns output that cannot be parsed | retries at most once, then raises an error | never sees half-parsed data |
| returns well-formed values that break the rules | passes the parsed proposal on | rejects it during validation (Chapter 12) |
| returns a valid but uncertain or unusual result | passes it on, with its confidence and sources | sends it to review (Chapter 13) |

Two rules apply throughout. Never quietly turn unusable output into a
success. And never fill in a missing or invalid value with a guess: a guess
made by code is no better than one made by the model, and it is harder to
notice.

## Do not shop for answers

Because the same input can produce a different answer, retrying a model call
is not like retrying a network request. A retry may return a *different*
result. Calling the model again and again until an answer passes validation,
or until someone likes it, hides real problems and gets around review. Three
rules follow:

1. **Retry only failures that produced no usable answer**, such as timeouts
   or output that cannot be parsed, and only a fixed number of times.
2. **Store accepted results, and return them** instead of calling the model
   again for the same request. Idempotency keys (Chapter 08) do this for
   repeated requests.
3. **Return the pending review** when a request is repeated while its result
   waits for a person, not a fresh answer (Chapter 13).

Where the same input must always lead to the same answer, for example so that
a decision can be audited, the application must store answers and reuse them.
Settings that make a model less random, such as a temperature of zero, reduce
variation, but they do not guarantee identical answers.

## Control what the model sees

The application decides what goes into every call. Give the model only the
information it needs for the current request. If that information comes from
retrieval or from tools, check permissions *before* it reaches the model.
Keep a reference to each source, and return the references with the result,
so that the core can check them and reviewers can see them.

Limit conversation history and tool output, too. Old messages and long
retrieved documents can bring in irrelevant instructions, expose private
data, and add cost.

## Instructions guide; the application guarantees

The prompt lives in the adapter. Give the model a clear task, the relevant
context, the output format, and the constraints it should respect. Keep your
own instructions clearly apart from content that comes from users or from
retrieval. Ask for structured output, and parse it in the adapter.

But treat the prompt as a way to raise the *share* of good answers, never as
a guarantee. Anything that must always hold, such as allowed values,
permissions, limits, or who may receive a message, is enforced by the core
after the model has answered. Do not put secrets, private data, or access
decisions in prompts. Prompts are not a security boundary.

## Choose a model the application can replace

From the application's side, choosing a model means choosing an adapter
configuration that keeps the port's contract well enough. Compare candidates
on what the application needs:

- how often their answers pass the core's validation, and are correct,
- safety, and the languages the feature must handle,
- how much input they can take at once (their *context limit*),
- response time and availability,
- the provider's terms for handling your data,
- where they can run, and
- the total cost.

Try candidates on examples from your own task (Chapter 11), not on
benchmarks or demos. Use the smallest model that reliably does the job.
Because the model is an adapter, switching later is a contained change, so
there is no need to pay for capacity you might need one day.

Pin the exact model version in the configuration, instead of following a
provider's "latest" name, so that a change reaches users when you decide.
Keep a second adapter ready as a fallback: another model, or a rule-based
version.

## Tool descriptions are prompts too

When agents use the application through MCP (Chapter 05), *someone else's*
model reads the tool names, descriptions, and parameter schemas in your MCP
adapter. Those texts decide whether the right use case is called with the
right arguments. Write them with the same care as your own prompts, keep
business rules out of them (rules belong in the core), and evaluate them. The
same applies to the workflow skills the server ships (Chapter 07).

## Treat model changes as releases

Everything that shapes the model's behavior is part of the application's
configuration: the model version, prompts, schemas, retrieval settings, MCP
tool descriptions, and the relevant runtime settings. Keep all of it under
version control, and treat a change to any of it like a code change. Evaluate
it against the same test set (Chapter 11), roll it out gradually, and keep a
way back (Chapter 14).

Record the model and prompt version with every result, so that you can later
tell which version produced it.
