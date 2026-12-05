# 03 — Data readiness

!!! abstract "In short"
    - Know where every piece of data comes from, who owns it, and where it
      goes, including model providers, logs, and caches.
    - Check quality and freshness before you build. A model cannot fix bad
      data.
    - A search index is a copy of your data. Keep it in sync, and check
      permissions on every request.
    - Send the model only what the task needs.

Data readiness means the application can use the information it needs
lawfully, securely, and with enough quality and freshness for the task. More
data is not automatically better. Every extra field you send to a model is
something that can leak, go stale, or mislead.

## Map where data comes from and where it goes

For each input and output of the feature, find out:

- where it comes from, and who owns it,
- how sensitive it is,
- how long it may be kept, and
- what it may be used for.

Then follow the data. Note every place it is sent or stored: model providers,
embedding services, logs, analytics, caches, and the tools your reviewers
use.

Check contracts and policies before you send data to an outside service. Do
not assume that a provider's default terms on retention, training, or the
region where data is processed meet your requirements. Read them.

## Check quality and relevance

Ask whether the information is accurate, current, representative of real
cases, and available to the users who need it. Look for common problems:
missing records, duplicates, conflicting versions, outdated permissions, and
gaps in the languages or formats the feature must handle.

Features that search your own documents before answering (often called
*retrieval*) need extra care. Their search index is a copy of the data, and a
copy can quietly fall behind the original. Four habits prevent most problems:

1. Build the index only from an authoritative source.
2. Make sure changes and deletions reach the index quickly.
3. Check access rights on every request, not only when content is indexed.
   Otherwise a user can find documents they are no longer allowed to see.
4. Make every passage the feature uses traceable to its source.

Above all, give the index and its source data an owner and a refresh
schedule.

## Send only what is needed

Send the model only the information the task requires. Apply your existing
access controls *before* retrieval, not after. Keep secrets and unnecessary
personal data out of prompts, logs, traces, and test data.

Data derived from your data counts too. Decide how long embeddings and caches
are kept, and how they are deleted.

For development, use synthetic or properly anonymized data where possible.
Check that it still looks like real data, or your tests will miss real
problems.

## Data readiness checklist

- Data ownership, the legal basis for using it, and the permitted processing
  are documented.
- Sensitive fields and rules about where data may be stored are known.
- Quality, coverage, freshness, and access rules have been tested.
- Retention, deletion, and incident handling are defined.
- Dataset versions and test data are under version control.

Raise open questions about privacy, licensing, or ownership before the
feature goes into production, not after.
