# 10 — Models and interaction

Model selection and prompt design are empirical engineering tasks. Evaluate
candidate models with representative examples rather than relying only on
benchmarks, demonstrations, or provider claims.

## The model is a driven adapter

Everything in this chapter happens inside a driven adapter behind a model port
that the core defines (Chapter 04). The port speaks the domain's language —
`propose(ticket) -> TriageProposal` — and the adapter owns the provider
client, the prompt, the output schema, timeouts, and parsing. The core never
sees raw model text.

This placement makes model work empirical in practice: candidate models,
prompt versions, and non-AI baselines are alternative adapters for the same
port, evaluated against the same tests.

## Choose a model against requirements

Compare candidates on task quality, safety, language coverage, context limits,
latency, availability, data handling terms, deployment options, and total cost.
Include fallback and migration options in the decision.

Use the smallest and least capable model that reliably meets the requirement.
Because the model is an adapter, switching to a different model later is a
contained change, so there is no need to over-provision for the future.
A larger model may not improve the task enough to justify added cost, latency,
or exposure.

## Make instructions explicit

Provide a clear task, relevant context, output format, and constraints. Separate
trusted instructions from untrusted user or retrieved content. Avoid
instructions that imply the model can guarantee facts or policy compliance.

For structured outputs, define a schema and validate it in code: parse it in
the adapter, then apply business validation in the core. Treat refusal,
empty results, malformed output, and uncertainty as expected outcomes. Do not
silently convert invalid output into a success response.

## Treat context as a controlled input

Include only information necessary to answer the current request. If context
comes from retrieval or tools, enforce permissions before it reaches the
model, preserve source references, and make its provenance available for
review.

Limit conversation history and tool output. Older messages or large retrieved
documents can introduce irrelevant instructions, privacy exposure, and
unnecessary cost.

## Tool descriptions are prompts too

When the application is exposed to agents through MCP (Chapter 05), the tool
names, descriptions, and parameter schemas in the MCP adapter are read by
*someone else's* model. They shape whether the right use case is called with
the right arguments. Write them with the same care as your own prompts, keep
them free of business rules (which belong in the core), and evaluate them.
The same applies to workflow skills the server ships (Chapter 07).

## Version the interaction

Keep prompts, schemas, retrieval settings, model identifiers, MCP tool
descriptions, and relevant runtime configuration under version control.
Changes to any of these can alter behavior and should be evaluated like
application changes.

Do not put secrets, private data, or access-control decisions in prompts.
Prompts guide model behavior; they are not a security boundary.
