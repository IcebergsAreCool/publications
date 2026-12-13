# Chapter 10: Building the Skills

The agents above are personas; they still need to know *how* this repo does specific, repeatable things. Two skills carry that knowledge, and this chapter looks at both in more depth than a code listing alone provides — specifically, at how each skill's `allowed-tools` grant was decided, echoing the same discipline from Chapter 9.

## 10.1 `quarkus-rest-resource` skill

This is the same skill introduced in Chapter 5 — here it is invoked in context. When `quarkus-architect` receives the handoff from `feature-planner` with "add `POST /claims/{id}/refund`," its description ("Use when asked to add an endpoint, expose X via REST...") matches, and Copilot loads the skill's full body automatically, without anyone naming it explicitly. Its `allowed-tools: [read, edit]` grant (shown in full in Chapter 5.2) deliberately excludes `shell` even though the skill references `scripts/verify-openapi.sh` — worth re-emphasizing here in context: the skill's value comes from encoding *procedure*, not from maximizing what it's able to do on its own initiative, and the verification script is invoked as a specific, named, auditable step within a defined procedure rather than as open-ended shell access the skill could use however its own reasoning saw fit.

## 10.2 `angular-feature-component` skill

```markdown
---
name: angular-feature-component
description: >-
  Scaffolds a new Angular standalone component with a typed service call,
  a confirmation dialog for state-changing actions, and a spec file. Use
  when asked to add a button, action, or small feature to an existing
  Angular page.
allowed-tools: [read, edit]
---

# When this skill is used

1. Locate the existing feature module the request belongs to (e.g.
   `frontend/src/app/claims/`); do not create a new top-level module for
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
   button/action, respecting existing `*ngIf` permission checks.

# Anti-patterns to avoid
- Firing a state-changing HTTP call directly from a `(click)` handler
  with no confirmation step.
- Subscribing to an Observable in the component without an `async` pipe
  or explicit unsubscribe handling.
```

Like the Quarkus skill in Chapter 5.2, this one is incomplete without the template it points to in step 2. Here is `templates/confirm-action.component.ts.tmpl` in full:

```typescript
// templates/confirm-action.component.ts.tmpl
// Placeholders: {{ActionName}} = e.g. "Refund", {{actionVerb}} = e.g. "refund"
import { Component, inject, signal } from '@angular/core';
import { MatDialog } from '@angular/material/dialog';
import { MatSnackBar } from '@angular/material/snack-bar';
import { ConfirmDialogComponent } from '@app/shared/confirm-dialog/confirm-dialog.component';

@Component({
  selector: 'app-{{actionVerb}}-action',
  standalone: true,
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

This template deliberately leaves the actual HTTP call as a commented-out placeholder rather than guessing at a service method signature — step 3 of the skill's procedure is what tells the agent to wire that call into the feature's real, existing service (`<feature>/services/<feature>.service.ts`) rather than inventing one, so the template's job is to fix the *shape* (confirmation dialog, submitting-state signal, snackbar feedback) while leaving the feature-specific wiring to the agent's own reasoning about the surrounding codebase.

Step 2 of this skill's procedure — the mandatory confirmation dialog for any state-changing action — is worth pointing out as a security-relevant UX pattern, not just a usability nicety: for a refund action specifically, an accidental or automated double-click firing two refund requests is a real, costly failure mode, and encoding "state-changing actions always get a confirmation step" once, in a skill every future feature will load, is considerably more reliable than hoping every future developer (human or agent) remembers to add one from scratch each time. This is a good general example of what a skill is *for*: not just saving typing, but encoding a hard-won lesson about this specific codebase's failure modes into something that gets applied automatically, every time, going forward.
