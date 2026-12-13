# Chapter 15: Building the Skills

The agents above are personas; they still need to know *how* this repo does specific, repeatable things. Three skills carry that knowledge: two for building, one for reviewing. This chapter looks at each in more depth than a code listing alone provides — at when it loads, what it relies on the active agent to provide, and why none of them carries an `allowed-tools` line.

## 15.1 `quarkus-rest-resource` skill

This is the same skill introduced in Chapter 5 — here it is invoked in context. When `quarkus-architect` is asked to "add `POST /claims/{id}/refund`," the skill's description ("Use when asked to add an endpoint, expose X via REST...") matches, and Copilot loads its full body automatically, without anyone naming it.

Look at what the skill asks for and what the agent supplies. Step 4 of its procedure runs `verify-openapi.sh`. The skill has no tools of its own: the agent runs the script with its `execute` tool, which is why Chapter 14.2 granted `quarkus-architect` `execute`, and why the shell guard in Chapter 16.3 allows that exact script path. The skill deliberately doesn't use `allowed-tools` to pre-approve the shell. In VS Code and Copilot CLI, leaving it out means a developer still confirms the command the first time; in the cloud agent, every tool is pre-granted anyway (Chapter 5.6), so the hook — not the frontmatter — is what decides which commands run. The skill's value comes from encoding *procedure*: the verification script is a specific, named step in a defined sequence, not open-ended shell access the skill hands to the agent.

## 15.2 `angular-feature-component` skill

```markdown
---
name: angular-feature-component
description: >-
  Scaffolds a new Angular standalone component with a typed service call,
  a confirmation dialog for state-changing actions, and a spec file. Use
  when asked to add a button, action, or small feature to an existing
  Angular page.
---

# When this skill is used

1. Locate the existing feature folder the request belongs to (e.g.
   `frontend/src/app/claims/`); do not create a new top-level folder for
   a single component.
2. For any action that calls a state-changing endpoint (POST/PUT/DELETE),
   wrap the call behind an Angular Material `MatDialog` confirmation —
   see `templates/confirm-action.component.ts.tmpl`.
3. Add the HTTP call to the existing typed service in
   `<feature>/services/<feature>.service.ts` — do not call `HttpClient`
   from the component.
4. Generate a `.spec.ts` using `TestBed` and `HttpTestingController` that
   asserts: the confirmation dialog opens, the correct HTTP call fires
   only after confirmation, and the UI reflects the success/error state.
5. Update the parent component's template to include the new
   button/action inside the existing `@if` permission checks.
6. Run `npm run lint` and `npm test` from `frontend/` before finishing.

# Anti-patterns to avoid
- Firing a state-changing HTTP call directly from a `(click)` handler
  with no confirmation step.
- Subscribing to an Observable in the component without an `async` pipe,
  `takeUntilDestroyed`, or explicit unsubscribe handling.
```

Like the Quarkus skill in Chapter 5.2, this one is incomplete without the template it points to in step 2. Here is `templates/confirm-action.component.ts.tmpl` in full:

```typescript
// templates/confirm-action.component.ts.tmpl
// Placeholders: {{ActionName}} = e.g. "Refund", {{actionVerb}} = e.g. "refund"
import { Component, inject, signal } from '@angular/core';
import { MatButtonModule } from '@angular/material/button';
import { MatDialog } from '@angular/material/dialog';
import { MatSnackBar } from '@angular/material/snack-bar';
import { ConfirmDialogComponent } from '@app/shared/confirm-dialog/confirm-dialog.component';

@Component({
  selector: 'app-{{actionVerb}}-action',
  imports: [MatButtonModule],
  template: `
    <button mat-raised-button color="warn" (click)="onTriggerClicked()"
            [disabled]="isSubmitting()">
      {{buttonLabel}}
    </button>
  `,
})
export class {{ActionName}}ActionComponent {
  private readonly dialog = inject(MatDialog);
  private readonly snackBar = inject(MatSnackBar);

  protected readonly isSubmitting = signal(false);
  protected readonly buttonLabel = '{{ActionName}}';

  onTriggerClicked(): void {
    const dialogRef = this.dialog.open(ConfirmDialogComponent, {
      data: {
        title: 'Confirm {{actionVerb}}',
        message: 'This action cannot be undone. Continue?',
      },
    });

    dialogRef.afterClosed().subscribe((confirmed: boolean) => {
      if (confirmed) {
        this.performAction();
      }
    });
  }

  private performAction(): void {
    this.isSubmitting.set(true);
    // Replace with the real service call for this feature, e.g.:
    // this.claimsService.{{actionVerb}}(this.claimId()).subscribe({
    //   next: () => this.snackBar.open('{{ActionName}} succeeded', 'Close'),
    //   error: () => this.snackBar.open('{{ActionName}} failed', 'Close'),
    //   complete: () => this.isSubmitting.set(false),
    // });
  }
}
```

The template has no `standalone: true` line because standalone is the default in current Angular; it imports what its template uses directly. It deliberately leaves the actual HTTP call as a commented-out placeholder rather than guessing at a service method signature — step 3 of the skill's procedure is what tells the agent to wire that call into the feature's real, existing service rather than inventing one, so the template's job is to fix the *shape* (confirmation dialog, submitting-state signal, snackbar feedback) while leaving the feature-specific wiring to the agent's reasoning about the surrounding codebase.

Step 2 of this skill's procedure — the mandatory confirmation dialog for any state-changing action — is worth pointing out as a security-relevant UX pattern, not just a usability nicety: for a refund action specifically, an accidental or automated double-click firing two refund requests is a real, costly failure mode, and encoding "state-changing actions always get a confirmation step" once, in a skill every future feature will load, is considerably more reliable than hoping every future developer (human or agent) remembers to add one from scratch each time. The dialog is a convenience for the user, though, not the protection: the backend's state machine rejecting a second refund with `409 Conflict` is what actually prevents a double refund (Chapter 10.2). This is a good general example of what a skill is *for*: not just saving typing, but encoding a hard-won lesson about this specific codebase's failure modes into something that gets applied automatically, every time, going forward.

## 15.3 `code-review` skill

The `security-reviewer` agent from Chapter 14.4 only runs when someone — a developer or an implementing agent — calls it. Copilot code review, the reviewer that runs on every pull request, doesn't use custom agents at all. It does read the repository's instructions, `AGENTS.md`, and skills. So the checklist that matters most needs a form code review can load:

```markdown
---
name: code-review
description: >-
  Review checklist for the claims platform. Use when reviewing a pull
  request or a diff that touches backend/ or frontend/ in this
  repository.
---

# Review this change for

1. **Authorization.** Every new or changed endpoint checks that the
   caller may act on *this* claim (ownership or role), not only that
   they are authenticated. A missing check is always a blocking finding.
2. **State machine integrity.** Every change to a claim's status goes
   through `ClaimStateMachine.transition()`. Check that the new
   transition can't be triggered from an invalid source state, or twice.
3. **Input validation.** Every new request DTO field carries Bean
   Validation annotations; every new Angular form field has validators.
4. **Sensitive data.** No log statement, exception message, or API error
   body contains claim amounts, payer bank details, or personal data.
5. **Tests.** Each new endpoint has an integration test for the success
   case and for every rejected case listed in the issue (wrong state,
   unknown claim, unauthorized caller).
6. **Agent configuration.** Flag any change under `.github/agents/`,
   `.github/skills/`, `.github/hooks/`, `.github/instructions/`,
   `.github/copilot-instructions.md`, `AGENTS.md`, or
   `.github/workflows/copilot-setup-steps.yml`, and summarize what it
   changes about how agents behave.

# How to report

Lead with blocking findings. For each, name the file and line, the
problem, and the case that would fail. Don't comment on formatting the
linters already enforce.
```

Three choices are worth explaining.

**It duplicates the reviewer agent's checklist on purpose.** The `security-reviewer` agent gives the implementing agent feedback during the session; this skill gives Copilot code review the same checklist after the pull request exists. The two run in different places, so the checklist has to exist in both. If the duplication bothers you, keep the list in one file — say, `docs/review-checklist.md` — and have both point to it; a skill can reference any file in the repository.

**Item 6 reviews the reviewer.** Chapter 12.7 explained that code review reads instructions and skills from the pull request's own branch, so a pull request that changes this skill changes its own review. Asking the reviewer to flag changes to agent configuration doesn't remove that risk — a pull request could delete item 6 too — but combined with CODEOWNERS on these paths (Chapter 18.8), it makes such a change visible from two directions.

**It carries no tools.** Code review reads code; it doesn't build it or run it. If the review ever needs data from an MCP server, code review only calls tools that the server marks as read-only (Chapter 6.3), which is the right default for a reviewer.

A skill is a better home for this checklist than a path-specific instructions file with `excludeAgent: "cloud-agent"` (Chapter 3.4) when the checklist is long and only matters during review: instructions are added to every matching request, while a skill's body loads only when its description matches the task. For a two-line rule, the instructions file is simpler; for a full checklist, the skill keeps the implementing agent's context free of review guidance it doesn't need.
