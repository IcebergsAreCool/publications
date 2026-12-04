# 12 — Security and governance

AI features use the same security fundamentals as other software and add
risks around untrusted instructions, sensitive context, generated actions, and
provider dependencies. A model's refusal behavior is not a security control.

## Apply standard security controls

Use least privilege for users, services, tools, and data. In a hexagonal
application the split is explicit: driving adapters (REST, MCP) authenticate
and turn credentials into a protocol-neutral actor; use cases in the core
authorize that actor. Because every channel goes through the same use cases,
there is exactly one place to review for each permission decision, and no
channel — including an AI agent — can reach data or models around it.
Protect credentials, encrypt data in transit and at rest, patch dependencies,
and review provider and third-party risks.

Validate model output before using it in a query, command, user interface, or
downstream API. Use parameterized operations and allowlists. Never treat
generated text as executable code or trusted markup without appropriate
validation and rendering safeguards.

## Address AI-specific threats

Consider prompt injection, unsafe or unauthorized tool use, sensitive data
disclosure, poisoned or stale knowledge sources, output manipulation, denial
of service, and dependency or model changes. Threat-model how an attacker or
ordinary user could influence each data source and each action.

Treat an AI agent calling your MCP server as an external, untrusted actor
acting on behalf of a user, exactly like a browser. Never accept identity from
tool arguments, never forward the caller's token to downstream services, and
do not rely on MCP tool annotations or host confirmation prompts for
safety — enforce confirmation and approval of consequential actions in the
core (Chapters 05, 06, and 13). Workflow skills served over MCP (Chapter 07) are
instructions, not controls: they grant no authority, and every step they
describe still passes through a use case. Review skill content like code, and
avoid shipping host-executed scripts in them.

Retrieved documents and user-provided text are data, not trusted instructions.
Separate them from system policy, enforce permissions before retrieval, and
require explicit application-side checks before any consequential action.

## Establish governance

Assign accountable owners for product decisions, data, risk acceptance,
security, evaluation, and operations. Classify the feature by impact and
exposure, and apply review appropriate to that classification.

Document purpose, users, data flows, model and provider choices, limitations,
evaluation evidence, human oversight, retention, and incident procedures.
Check applicable laws, contracts, accessibility obligations, and
organizational policies with qualified reviewers.

## Prepare for incidents

Define how to disable the feature — per channel and per use case, which the
hexagon makes possible by unmounting an adapter or swapping the model adapter
for a safe fallback — revoke credentials, preserve relevant
evidence safely, notify the right owners, and support affected users. Practice
the response for privacy incidents, harmful output, unauthorized actions, and
provider compromise.
