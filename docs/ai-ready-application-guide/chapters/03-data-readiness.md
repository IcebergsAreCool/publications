# 03 — Data readiness

Data readiness means the application can use the necessary information
lawfully, securely, and with enough quality and freshness for the task. More
data is not automatically better.

## Inventory information flows

For each input and output, identify its source, owner, sensitivity, retention
period, and permitted uses. Map where information is sent and stored, including
model providers, embedding services, logs, analytics, caches, and human review
tools.

Check contractual and policy requirements before sending data to an external
service. Do not assume that a provider's default retention, training, or
regional processing terms meet your requirements.

## Check quality and relevance

Assess whether information is accurate, representative, current, and
accessible to the users who need it. Identify missing records, duplicated
content, conflicting versions, stale permissions, and language or format
coverage gaps.

For retrieval-based features, verify that:

- content is indexed from an authoritative source;
- changes and deletions propagate promptly;
- access controls are enforced for each request;
- retrieved passages can be traced to their source; and
- the index and source data have an owner and refresh schedule.

## Minimize and protect

Send only the information needed for the task. Apply existing access controls
before retrieval and avoid placing secrets or unnecessary personal data in
prompts, traces, or evaluation fixtures. Define retention and deletion
behavior for derived data such as embeddings and caches.

Use synthetic or appropriately de-identified data for development where
possible, while validating that test data still represents real operating
conditions.

## Data readiness checklist

- Data ownership, lawful basis, and allowed processing are documented.
- Sensitive fields and data residency requirements are known.
- Quality, coverage, freshness, and access rules are tested.
- Retention, deletion, and incident handling are defined.
- Dataset versions and evaluation fixtures are controlled.

Escalate unresolved privacy, licensing, or ownership questions before
production use.
