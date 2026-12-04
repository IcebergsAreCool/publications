# 13 — User experience and oversight

Users need to understand what the AI feature can do, where its information
comes from, and what to do when the result is uncertain or wrong. Good
oversight is a designed workflow, not a disclaimer.

## Make capability and limits clear

Explain when AI is being used and whether the output is generated, retrieved,
or reviewed. Set expectations about likely errors. Avoid interfaces that
present uncertain output as authoritative fact.

Show useful provenance when available, such as links to source documents or
the time information was retrieved. Do not show citations that have not been
verified to support the answer.

## Support user agency

Let users correct, dismiss, regenerate, or escalate results where appropriate.
Preserve the ability to complete the task without AI when feasible. Make it
clear before an AI suggestion triggers an external or consequential action.

Design for accessible interaction, different levels of AI familiarity, and
users who cannot or do not want to provide certain information.

## Oversight that holds in every channel

Users increasingly reach the application through an AI assistant rather than
your own interface. Oversight that exists only in the UI disappears in that
channel. Put review requirements in the use case result (for example a
`needs_human_review` flag) and in the core's rules for consequential actions,
so that the web UI, the REST API, and the MCP server all carry them
(Chapters 04 and 05). Each adapter then decides only how to *present* the
requirement to its audience.

## Make human review meaningful

Route cases for review when risk, uncertainty, or policy requires it. Give
reviewers enough context to judge the output, including source material and
the reason for escalation. Avoid asking a reviewer to approve a volume or
complexity of AI output they cannot reasonably assess.

Define reviewer authority, response expectations, and what happens if no
reviewer is available. Track overrides and feedback as signals for improvement,
not as a substitute for a formal evaluation process.

## Observe real-world impact

Measure task success and user-reported problems after launch. Look for
patterns across user groups and contexts, and investigate unexpected
disparities. Provide a clear channel to report errors or harm and ensure
reports reach an accountable owner.
