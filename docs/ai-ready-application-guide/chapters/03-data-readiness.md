# 03 — Data readiness

!!! abstract "In short"
    - Callers and outside services reach data only through the application's
      operations, and each operation checks permissions on every object.
    - Map what each operation reads, writes, and sends out: to partner
      systems, agents, outside services, copies, and logs. Data you return to
      an agent leaves your control.
    - Add what AI-assisted work needs to the data model: proposed values kept
      apart from accepted ones, a state for work that waits, and a record of
      where each value came from.
    - Check quality and freshness before you build, keep copies such as search
      indexes in sync, and share only what each task needs.

Today, the support application's ticket data goes to one place: the web app,
used by the company's own support staff. Once triage is AI-ready, the same
data also goes to partner systems, to customers' AI assistants, and to a
model provider that proposes categories. Each of these is a new destination,
with rules of its own.

*Data readiness* means the application can use and share the data its
operations need, lawfully, securely, and with enough quality and freshness
for the task. It also means the application keeps the records it needs to
explain what it decided. More data is not automatically better. Every extra
field that leaves the application is something that can leak, go stale, or
mislead.

## Reach data only through operations

No caller reads the database directly, and an agent is no exception. Callers
use the application's operations, and each operation checks that the caller
may see *this* ticket, not only that it may use the operation. Chapter 12
explains why this check on each object matters so much.

Be wary of operations that open everything at once, such as a tool that runs
any database query or searches every document. They are quick to build, and
they get around every rule the application has. Offer task-shaped operations
instead, such as *list the untriaged tickets of my team*, with a fixed
maximum number of results.

The same holds in the other direction. When the application sends data to an
outside service, such as a model provider, the operation decides which fields
go. No adapter adds data on its own.

## Map where data comes from and where it goes

For each input and output of an operation, find out:

- where it comes from, and who owns it,
- how sensitive it is,
- how long it may be kept, and
- what it may be used for.

Then follow the data out of the application. Each kind of destination raises
its own question:

| Destination | Examples | Question to answer |
| --- | --- | --- |
| Callers' systems | Partner systems, AI assistants | Which fields does this caller need? |
| Outside services | Model providers, embedding services | What do their terms say about retention, training, and region? |
| Copies | Search indexes, caches | How quickly do changes and deletions reach them? |
| Records | Logs, traces, the audit trail, analytics | Who can read them, and how long are they kept? |
| People's tools | The review queue | Does each reviewer see only what they may? |

Agents deserve a special note. What an operation returns to an agent goes
into that agent's model, and into the AI application around it, which someone
else runs. From then on, you cannot control where it goes. Return only the
fields the task needs.

Check contracts and policies before you send data to an outside service. Do
not assume that a provider's default terms on retention, training, or the
region where data is processed meet your requirements. Read them.

## Record what the application decided

AI-assisted work creates data that ordinary work does not. Where a person used
to set a ticket's category, there is now a proposal, a check, perhaps a
review, and a final value. Plan for this in the data model from the start,
not as an afterthought in the logs.

For triage, the application keeps a record like this:

| Field | Example |
| --- | --- |
| Ticket | T-10423 |
| Requested by, and through which channel | Alice, through her support copilot (MCP) |
| Proposed category and priority | Billing, high |
| Proposed by | The model, with the model and prompt version |
| Sources used | The ticket text and the customer's contract tier |
| Status | Waiting for review |
| Accepted category and priority | Billing, high |
| Accepted by, and when | A reviewer on Alice's team, 20 minutes later |

Keeping the proposed value apart from the accepted value pays off in many
places:

- When a request is repeated, the application returns the stored result
  instead of asking the model again (Chapter 10).
- A triage on hold is a real state, which every channel can show and every
  caller can ask about (Chapter 13).
- When a customer complains, you can see who decided what, and on which
  basis.
- Evaluation can compare proposals with what people accepted (Chapter 11).

Give these records the same care as other business data: an owner, access
rules, and a retention period.

## Check quality and freshness

An operation is only as good as the data behind it. Ask whether the data is
accurate, current, representative of real cases, and available to the users
who need it. Look for common problems: missing records, duplicates,
conflicting versions, outdated permissions, and gaps in the languages or
formats the operation must handle.

Agents make stale data more dangerous. A person may notice that a customer's
contract tier looks wrong; an agent acts on it. Where freshness matters,
return the time of the last update together with the data.

### Copies such as search indexes

Some operations search the application's documents before they answer, for
example to find similar tickets from the past. Their search index is a copy of
the data, and a copy can quietly fall behind the original. Four habits
prevent most problems:

1. Build the index only from an authoritative source.
2. Make sure changes and deletions reach the index quickly.
3. Check access rights on every request, not only when content is indexed.
   Otherwise a user can find documents they are no longer allowed to see.
4. Make every passage an operation uses traceable to its source.

Give the index and its source data an owner and a refresh schedule. In the
structure from Chapter 04, the index is reached through one more adapter, and
the decision about who may see what stays in the core.

## Share only what is needed

Keep data to a minimum for every destination, not only for the model:

- Return to each caller only the fields its task needs.
- Send an outside service only what its step needs. A model that proposes a
  category needs the ticket text, not the customer's payment history.
- Apply access controls *before* data is retrieved, not after.
- Keep secrets and unnecessary personal data out of logs, traces, and test
  data.

Data derived from your data counts too. Decide how long caches, search
indexes, and stored proposals are kept, and how they are deleted.

For development, use synthetic or properly anonymized data where possible.
Check that it still looks like real data, or your tests will miss real
problems.

## Data readiness checklist

- Every caller and outside service reaches data only through operations that
  check permissions on each object.
- Data ownership, the legal basis for using it, and the permitted processing
  are documented.
- Every destination of the data is known, including callers' systems,
  outside services, copies, and logs.
- Proposed values, accepted values, review status, and their origin are part
  of the data model, with an owner and a retention period.
- Quality, coverage, freshness, and access rules have been tested.
- Retention, deletion, and incident handling are defined, including for
  derived data.
- Dataset versions and test data are under version control.

Raise open questions about privacy, licensing, or ownership before the
feature goes into production, not after.
