# 20 — Checklist

!!! abstract "How to use this checklist"
    - Use the short version for a quick review. Go through the sections
      from "Purpose and scope" to "Running it safely" before you build,
      the whole list before the first release, the sections from "Testing
      and evaluation" on before every release, and "For every change" with
      every change to what the model sees.
    - Items that start with **Local** or **Remote** apply only to that kind
      of server.
    - An unchecked item is not automatically a blocker. But it needs an
      owner and a decision: fix it, accept the risk, or rule it out of
      scope.
    - Each section names the chapters that explain its items. The
      [delivery checklist](../../ai-ready-application-guide/chapters/15-delivery-checklist.md)
      of the AI-Ready Application Guide covers the application behind the
      server.

## The short version

Ten items that prevent the worst failures: data that reaches the wrong
person, actions nobody wanted, and agents that break without anyone
noticing.

- [ ] Every right comes from the token, on every call. The user is never
  taken from an argument, and every tool checks the user's right to the
  object at hand (Chapters 11 and 12).
- [ ] Actions that are hard to undo are confirmed by the user, through the
  server, with the exact action shown (Chapters 07 and 12).
- [ ] No token is passed on to another system (Chapter 11).
- [ ] No server offers private data, content from others, and an
  unrestricted way to send data out, all at once (Chapter 12).
- [ ] Every tool has one job, and a description that says when to use it
  and when not to (Chapter 04).
- [ ] Errors say what happened, whether anything changed, and what to do
  next (Chapter 06).
- [ ] Every result has a maximum size, and a cut result says how to get
  the rest (Chapters 06 and 14).
- [ ] Limits count per user, client, and tenant, and every tool and client
  can be switched off within a minute (Chapter 13).
- [ ] The tool list is pinned in a test, and changes only with releases,
  checked for breaking changes (Chapters 15 and 17).
- [ ] Real models complete the main tasks in evaluations before every
  release (Chapter 16).

## Purpose and scope

A server built around endpoints instead of goals cannot be saved by good
descriptions. These items check that the team knows what the server is
for, for whom, and what it leaves out (Chapters 01 and 02).

- [ ] The server's goals are written down as sentences users would say,
  with who asks, what changes, and how bad a mistake would be. What the
  server does not do is written down, too.
- [ ] An MCP server is the right answer, rather than a REST API, a
  command-line tool, or a skill on its own.
- [ ] You know which hosts the server is meant for, and what they support:
  extensions, structured content, approval dialogs.
- [ ] Every tool works with nothing but its arguments and the token. None
  relies on the conversation, or on the host having asked the user.
- [ ] The client's name and version are treated as claims, never as
  identity.
- [ ] Servers are split by audience, trust, deployment, or release cycle,
  not by organization chart, and the team that owns the system behind a
  server owns the server.
- [ ] The choice between local, remote, or both is made.
- [ ] A one-page server brief exists, measures success per goal by
  completion, calls, and tokens, and is kept up to date.

## What the model sees

The model knows only what the server tells it: names, descriptions,
schemas, results, and errors. These items check that it is enough to
choose well and to recover from mistakes (Chapters 03 to 06).

### Building blocks

- [ ] Every building block is chosen by who should decide when it is
  used. Everything the model must be able to do on its own is reachable
  through a tool.
- [ ] Rules that must hold are enforced in code, not described in a
  resource, a prompt, an instruction, or a skill.
- [ ] Extensions are used only for requests whose client declared them,
  and every tool gives a useful text result without them.
- [ ] The server does not rely on Roots, Sampling, Logging, the HTTP+SSE
  transport, or Dynamic Client Registration.

### Tools

- [ ] Every tool serves a goal in the server brief, and has one job with
  one kind of consequence. No parameter switches between jobs.
- [ ] Tools that read are separate from tools that change, and tools that
  cannot be undone are separate from those that can.
- [ ] Names use a verb and a specific noun from the user's vocabulary, in
  one style, without version numbers.
- [ ] Every description says what the tool does, when to use it, when not
  to, and what it changes, in the words users and models use. None
  contains instructions about other tools or servers.
- [ ] The server's instructions explain how the tools fit together, and
  every tool also works without them.
- [ ] Annotations are true for every possible call, and nothing relies on
  them for safety.
- [ ] Each user sees the tools they may use, or could get with consent,
  and no others.
- [ ] The tool list is the same for the same user, byte for byte, in a
  fixed order, whatever the model did before, and changes only with
  releases.

### Inputs

- [ ] Every required parameter is one the model can fill in from what the
  user says, from another tool's result, or from the schema itself.
  Defaults fit the most common goal.
- [ ] No parameter asks for the user's identity, or for anything else that
  the token or the server already knows.
- [ ] The same identifier has the same name, pattern, and description in
  every tool, and some tool returns every identifier another tool needs.
- [ ] Closed sets are enumerations, values have formats and limits, and
  nothing accepts data of any shape.
- [ ] Rules beyond the schema are checked in code, and a broken rule
  returns a tool error that says what was wrong and what to do next.
- [ ] Parameters mirrored into headers serve routing or limits, and none
  carries a secret or personal data.

### Results and errors

- [ ] The text content of every result holds everything the model needs.
  Structured content matches the output schema, and tools whose result is
  a sentence send none.
- [ ] Results are short by default, with the fields the goal needs, in
  values people understand, and with the identifiers other tools take.
  Details, pages, and resource links come on request.
- [ ] Every result has a maximum enforced in code. Lists have a limit and
  a cursor, nothing is cut silently, and empty results say what was
  searched.
- [ ] Resources and resource links check permissions on every read, and
  validate the URI.
- [ ] Text from outside is kept in its own content blocks, introduced, and
  marked, and no tool depends on that marking for safety.
- [ ] Problems the model can act on are tool errors that say what
  happened, whether anything changed, what to do next, and whether to
  retry.
- [ ] No error reveals internal details, or data the user may not see.

## Beyond a single call

Work that spans calls needs state, questions to the user, guidance, and
time. These items check that each of them survives many instances,
impatient users, and models that get steps wrong (Chapters 07 to 09).

- [ ] No state lives per connection or in one instance's memory. Work that
  spans calls lives in a store that every instance can reach.
- [ ] Handles and task IDs are unguessable, bound to their owner, checked
  on every call, and have a lifetime that the creating tool's description
  states. An unknown or expired one leads to a tool error that says how to
  get a new one.
- [ ] Actions that are hard to undo ask the user through elicitation,
  never through a parameter that the model fills in. Every answer except
  an accepted yes is a no, and the tool checks its preconditions again on
  the retry.
- [ ] The server asks only in modes the client declared, and clients that
  cannot ask get a tool error that says what to do.
- [ ] Passwords, tokens, payments, and logins to other services go through
  URL mode, on pages that check who opens them, with nothing sensitive in
  the URL.
- [ ] Request state is encrypted, signed, bound to the user and the
  request, and short-lived. Actions that must happen once are guarded in
  the store.
- [ ] Skills contain only workflows whose steps the model may get wrong
  without harm. Everything that must happen is enforced by a tool.
- [ ] Each skill has a description that says what it does and when to use
  it, a name that matches its folder, and a short body that names tools
  exactly. Details live in linked files; anything executable is a tool.
- [ ] The server answers `skills/list`, `skills/get`, and `resources/read`
  for every skill and every file in its manifests, which are built from
  the files of a release. Hosts without the extension find skills through
  the instructions, as resources, and as prompts.
- [ ] Every tool's description says how long it may take. Calls that take
  more than a few seconds report progress, written for the user.
- [ ] Work that cannot be undone happens last, in one step, is finished
  once it has started, and is safe to request twice.
- [ ] Tasks are created only for clients that declared the extension, and
  only once they are stored. They have a lifetime, a polling interval, a
  status message, and cooperative cancelling, and the work runs on a
  durable queue.
- [ ] Clients without the tasks extension get a fallback that suits the
  duration.

## Running it safely

A server that works for one user on one laptop meets strangers' clients,
attackers, thousands of agents, and a bill for every token. These items
check that it holds up (Chapters 10 to 14).

### Transports and scale

- [ ] **Local:** the server writes nothing but protocol messages to
  standard output, logs to standard error, and takes credentials from the
  environment or the keychain, never from tool arguments.
- [ ] **Local:** a server that must use HTTP listens on `127.0.0.1` only,
  checks `Host` and `Origin`, and requires a secret.
- [ ] **Remote:** tools are safe to call twice and notice cancellation.
  Proxies do not buffer event streams, and their timeouts are longer than
  the keep-alive interval and the slowest tool call.
- [ ] **Remote:** the `Host` and `Origin` checks name the real host and
  the web applications that may call the server. Older clients get sticky
  routing, or stateless HTTP.
- [ ] Gateways act on mirrored headers only for requests whose revision
  requires them, and forward unknown `Mcp-Param-…` headers.
- [ ] Every cache hint is chosen on purpose: `public` only for what is the
  same for everyone, `private` for anything that differs between users.
- [ ] Changes reach the subscribers of every instance through a shared
  bus, and resource URIs contain no secrets.

### Authorization

- [ ] **Remote:** a server that touches anyone's data requires a token
  from the first release, publishes protected resource metadata, and
  answers requests without a valid token with `401` and a pointer to it.
- [ ] Every token is checked on every request: signature with a fixed
  algorithm, issuer, audience equal to the server's public address, and
  expiry.
- [ ] The authorization server is your identity provider or a hosted one,
  not code inside the MCP server, and it supports Client ID Metadata
  Documents if strangers' clients should connect.
- [ ] Scopes are few, grouped by consequence, and named for the consent
  screen. A call that needs more gets `403` with `insufficient_scope` and
  every scope it needs, and the tool checks the scope itself as well.
- [ ] Tokens without a user act as service accounts, with rights defined
  for them, and their actions are logged.
- [ ] Calls to other APIs for the user carry a token exchanged for that
  API, with the narrowest scope, or the server's own credentials, with the
  server checking the user's rights first.

### Security

- [ ] Destinations for data leaving the server are restricted. Tools and
  budgets limit what one call and one day can do.
- [ ] A server with broad credentials limits every query by the user and
  tenant from the token. An OAuth proxy asks for consent per client.
- [ ] Tools that fetch URLs use an allowlist, or an egress proxy that
  blocks internal addresses, check redirects, and limit size and time.
- [ ] **Local:** paths are resolved before they are compared, commands run
  with argument lists and no shell, and the model's choices are limited.
- [ ] Descriptions and skills contain no hidden goals. Skills come from
  the repository, and the release pipeline is protected.

### Load and token costs

- [ ] Limits count per user, client, and tenant from the token, never per
  connection or IP address, in units of cost, with a concurrency limit per
  caller. All instances share the counters, or the gateway enforces them.
- [ ] Budgets cap what a tenant and a user may cost, and change, per day.
- [ ] Limit messages say how long to wait and what to do instead. Budget
  and switch messages say not to retry. The gateway answers floods with
  `429` and overload with `503`, both with `Retry-After`.
- [ ] Calls to databases and services have timeouts below the host's,
  their own pools, circuit breakers, and few retries.
- [ ] Every tool, client, and tenant can be switched off within a minute,
  without a release. Switched-off tools stay listed and say so.
- [ ] **Local:** parallel subprocesses, sizes, and run times are limited,
  and work stops when a call is cancelled.
- [ ] Long guidance lives in skills, not in instructions or descriptions.
- [ ] Workflows take few calls: goal tools, batch tools, skills, and
  tasks. Filters, small pages, cache hints, and subscriptions keep load
  low.

## Testing and evaluation

Agents depend on the exact words the server publishes, and only models
can tell whether those words work. These items check both (Chapters 15
and 16).

- [ ] Tools are tested through the SDK's client, never only as functions.
  Tests assert the text of results and errors, and that failed calls
  changed nothing.
- [ ] Tests run as clients of revision 2026-07-28 and of older revisions,
  for as long as the server serves both, over HTTP and stdio, with the
  server started as it runs in production.
- [ ] The tool list is pinned in a lock file, and every change to it is
  reviewed. Token budgets for the tool list and typical results are
  tested.
- [ ] Tests check that skills name only existing tools, and that changed
  checksums are committed deliberately.
- [ ] The conformance suite runs before releases and after SDK upgrades.
- [ ] Every attack from Chapters 11 and 12 has a test that plants a secret
  and looks for it. Authorization is tested over HTTP, with missing,
  expired, foreign, and insufficient tokens.
- [ ] Load tests include bursts, loops, slow dependencies, scheduled
  starts, and switch drills.
- [ ] Evaluation cases cover the goals in the server brief, with hard
  cases, and check outcomes, not the wording of answers. Test data resets
  before every run.
- [ ] Every case runs several times, with every model your users run, with
  tools from other servers in the list. The evaluation records the right
  first tool, the goal, and calls and tokens per task.
- [ ] Thresholds fail releases, and evaluations run nightly with current
  model versions.
- [ ] The main tasks are tried in the main hosts before each release.

## Change, operations, and distribution

After the first release, the server changes, the protocol changes, and
the server runs for people who never read its code. These items check that
nobody is surprised (Chapters 17 to 19).

### Change

- [ ] The server serves the protocol revisions its users' hosts speak.
  Features that differ between revisions work in both, or say that they
  need the newer one.
- [ ] The share of requests per revision is measured, and old revisions
  are dropped by announcement, not by surprise.
- [ ] Someone reads the changelog of each revision, tests run against SDK
  betas, and deprecated protocol features are not used in new code.
- [ ] Every release is checked for breaking changes against the tool list
  of the last release.
- [ ] Tools are retired in steps, with their use measured, a date
  announced, and directions for calls after removal.
- [ ] The server's version changes with every release, and release notes
  list changes, deprecations, and dates.

### Operations

- [ ] The OpenTelemetry SDK is set up with an exporter, and traces
  continue into the systems behind the server.
- [ ] Metrics show durations, outcomes, and result sizes per tool, and the
  protocol revision of requests. Their attributes contain no user IDs.
- [ ] Every tool call is logged without arguments, results, or secrets,
  with a pseudonym for the user and the trace ID. Consequential actions
  also have an audit record, kept apart.
- [ ] Alerts watch errors, durations, refusals, loops, and result sizes
  per tool, and reach someone who can act.
- [ ] Runbooks cover looping agents, injected content, leaked tokens, and
  changed tool definitions. Every incident ends with a new test,
  evaluation case, limit, or alert.

### Distribution

- [ ] The server's name, title, version, and description are the same in
  `server/discover`, `server.json`, a server card, the bundle's manifest,
  and the package, and a test checks it. A server card contains nothing
  private.
- [ ] **Local:** the server is a package that one command runs, with a
  version users can pin, and needs no extra rights. A bundle is signed,
  lists the real tools, and asks only for what the server needs.
- [ ] Public servers are in the MCP Registry under a namespace you have
  verified, published from your release pipeline. Servers for your own
  company are in its registry.
- [ ] The documentation covers what the server does, what it needs, its
  data, permissions, limits, changes, and how to report a vulnerability.
  Every listing links to it and to the source code.

## For every change

Most changes to an MCP server are changes to text that a model reads.
Check these with every change to tools, schemas, results, errors,
instructions, or skills:

- [ ] The diff of the tool lock file is reviewed like code: names,
  descriptions, schemas, and annotations.
- [ ] The breaking-change check passes, or the change follows the steps
  for retiring a tool.
- [ ] Token budgets still pass, and skills still name only existing
  tools.
- [ ] Evaluations ran, and meet their thresholds.
- [ ] The release notes mention the change.

## Recording the result

Write down the result of each review, together with:

- the items left open, each with an owner and a decision,
- the evidence the review relied on: tests, evaluation results, and load
  tests,
- the risks you accepted, and
- the people who approved the release.

Review again when the hosts your users run, the protocol revision, the
SDK's major version, or the systems behind the server change.
