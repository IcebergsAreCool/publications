# 10 — Models and interaction

!!! abstract "In short"
    - Choose a model by testing it on your own examples, not by benchmarks
      or demos.
    - Use the smallest model that does the job well enough. Because the
      model is an adapter, you can change it later.
    - Keep your instructions and untrusted content clearly apart, and check
      every output in code.
    - MCP tool descriptions are prompts that someone else's model reads.
      Write, version, and evaluate them with the same care.

Choosing a model and writing prompts is engineering work that you settle by
experiment. Try candidate models on examples that represent your real task,
instead of relying on benchmarks, demos, or what providers say about their
models.

## The model is a driven adapter

Everything in this chapter happens inside one driven adapter, behind a model
port that the core defines (Chapter 04). The port speaks the language of the
business, such as `propose(ticket) -> TriageProposal`. The adapter owns
everything specific to the model: the provider's client library, the prompt,
the output schema, timeouts, and parsing. The core never sees raw model text.

This makes experiments easy. Candidate models, prompt versions, and simple
non-AI baselines are just different adapters for the same port, measured
against the same tests.

## Choose a model against requirements

Compare candidate models on what matters for your task:

- quality on the task, and safety,
- the languages it must handle,
- how much input it can take at once (its *context limit*),
- response time and availability,
- the provider's terms for handling your data,
- where it can run, and
- the total cost.

Include in the decision how you would fall back to another model, or move to
one.

Use the smallest, least capable model that reliably does the job. Because
the model is an adapter, switching later is a contained change, so there is no
need to pay for capacity you might need one day. A larger model may not
improve the task enough to justify its extra cost, response time, or
exposure.

## Make instructions explicit

Give the model a clear task, the relevant context, the output format you
want, and the constraints it must respect. Keep your own trusted instructions
clearly apart from content that comes from users or from retrieval. Do not
write instructions that suggest the model can guarantee facts or compliance
with a policy. It cannot.

For structured output, define a schema and check the output in code, in two
steps. The adapter parses it and checks its shape; the core then applies the
business rules. Treat refusals, empty results, malformed output, and uncertain
answers as normal outcomes that the code handles. Never quietly turn invalid
output into a success.

## Treat context as a controlled input

Give the model only the information it needs for the current request. If
that information comes from retrieval or from tools, check permissions
*before* it reaches the model, keep a reference to each source, and make the
sources available for review.

Limit conversation history and tool output, too. Old messages and long
retrieved documents can bring in irrelevant instructions, expose private
data, and add cost.

## Tool descriptions are prompts too

When agents use the application through MCP (Chapter 05), *someone else's*
model reads the tool names, descriptions, and parameter schemas in your MCP
adapter. Those texts decide whether the right use case is called with the
right arguments. Write them with the same care as your own prompts, keep
business rules out of them (rules belong in the core), and evaluate them. The
same applies to the workflow skills the server ships (Chapter 07).

## Version the interaction

Keep everything that shapes the model's behavior under version control:
prompts, schemas, retrieval settings, model IDs, MCP tool descriptions, and
the relevant runtime settings. A change to any of them can change behavior,
so evaluate it like any other change to the application.

Do not put secrets, private data, or access decisions in prompts. Prompts
guide the model's behavior; they are not a security boundary.
