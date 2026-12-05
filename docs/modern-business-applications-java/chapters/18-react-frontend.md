# 18 — Web frontend with React

!!! abstract "In short"
    - The frontend is a React app written in TypeScript and built with
      Vite. Its API client is generated from the OpenAPI description, so the
      frontend and the backend cannot disagree about a field name.
    - The app logs in through the backend. It never sees a token; it sends
      its requests with the session cookie, and handles an expired session
      by sending the user to the login again.
    - Forms check formats while the user types, as a convenience. Business
      rules are checked by the core, and the form shows each violation next
      to its field.
    - The app does not even decide which buttons to show. Each ticket lists
      the actions the user may take on it, computed by the core.

## The problem: a friendly face that decides nothing

Support agents work in the helpdesk all day, and customer contacts use it
when something is broken and they are already annoyed. The frontend must be
fast, clear, and helpful. It should tell the user that a title is too short
before they submit the form, and it should not offer a "Resolve" button to
someone who may not resolve the ticket.

Both wishes tempt developers to copy business rules into the frontend:
"critical priority only for outages", "only agents of the assigned team may
resolve". Each copy is a second home for a rule, and the two homes drift
apart ([Chapter 03](03-domain-modelling.md)). This chapter builds a
frontend that is helpful without deciding anything.

## What this chapter builds

| Path under `code/frontend/` | What it holds |
| --- | --- |
| `package.json`, `vite.config.ts`, `tsconfig.json` | The project, the build, and the development server |
| `src/api/schema.ts` | Types generated from `code/api/helpdesk-api.yaml` |
| `src/api/client.ts` | The API client, with session handling |
| `src/api/problems.ts` | Problem Details as a TypeScript error type |
| `src/tickets/` | Screens, forms, and hooks for tickets |
| `src/messages/` | Texts for each violation code, per language |

## The project

The project is a standard Vite project for React and TypeScript, with a
few additions. React Router handles the pages, TanStack Query handles data
from the server, and two small libraries, `openapi-typescript` and
`openapi-fetch`, provide the typed API client. The scripts in
`package.json` cover the daily work:

```json
{
  "scripts": {
    "dev": "vite",
    "build": "tsc -b && vite build",
    "generate-api": "openapi-typescript ../api/helpdesk-api.yaml -o src/api/schema.ts",
    "test": "vitest",
    "e2e": "playwright test"
  }
}
```

During development, the app runs on Vite's development server, and the
backend runs in Quarkus dev mode ([Chapter 11](11-project-setup.md)). The
browser must see both under one address, so that the session cookie works
without cross-site settings. Vite's proxy forwards the backend's paths:

```ts
import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

const backend = "http://localhost:8080";

export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      "/api": backend,
      "/login": backend,
      "/logout": backend,
    },
  },
});
```

The proxy keeps the browser's host name in the requests it forwards. Quarkus
therefore builds the login's redirect address for `localhost:5173`, and the
development realm of Keycloak allows that address. In production, the API
gateway plays the role of the proxy ([Chapter 23](23-running-on-kubernetes.md)).

## The typed API client

`npm run generate-api` reads the OpenAPI description from `code/api/` and
writes TypeScript types for every path, parameter, request, and response.
The generated file is committed, and the build checks that it is up to
date. When the backend changes a response field, the frontend's build fails
at every place that uses the old name, rather than showing an empty field
in production.

The client itself is a thin wrapper around `fetch`, typed by the generated
paths. A middleware adds what every request needs:

```ts
import createClient, { type Middleware } from "openapi-fetch";
import type { paths } from "./schema";

const sessionHandling: Middleware = {
  onRequest({ request }) {
    request.headers.set("X-Requested-With", "JavaScript");
    return request;
  },
  onResponse({ response }) {
    if (response.status === 499) {
      const returnTo = window.location.pathname + window.location.search;
      window.location.assign(`/login?returnTo=${encodeURIComponent(returnTo)}`);
    }
    return response;
  },
};

export const api = createClient<paths>({ baseUrl: "/" });
api.use(sessionHandling);
```

The header tells Quarkus that the request comes from a script
([Chapter 17](17-security-with-keycloak.md)). When the session has expired,
Quarkus answers with status 499 rather than a redirect to Keycloak, and the
middleware sends the whole page to `/login`, which returns the user to the
same place after the login. The same header is what the backend's filter
against cross-site requests looks for.

There is no token anywhere in this code, and no storage of one. The browser
sends the session cookie with every request on its own.

## Data from the server

TanStack Query keeps data from the server in a cache, loads it again when
it may be outdated, and tells the components whether it is loading or
failed. Each kind of data gets a small hook. Loading a ticket also keeps its
version, the `ETag` from [Chapter 15](15-rest-and-mcp.md):

```ts
export function useTicket(number: string) {
  return useQuery({
    queryKey: ["tickets", number],
    queryFn: async () => {
      const { data, error, response } = await api.GET("/api/tickets/{number}", {
        params: { path: { number } },
      });
      if (error) throw new ProblemError(error, response.status);
      return { ticket: data, version: response.headers.get("ETag") ?? "" };
    },
  });
}
```

Resolving sends the version back, and refreshes the ticket when it worked:

```ts
export function useResolveTicket(number: string) {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ solution, version }: { solution: string; version: string }) => {
      const { error, response } = await api.POST("/api/tickets/{number}/resolve", {
        params: { path: { number }, header: { "If-Match": version } },
        body: { solution },
      });
      if (error) throw new ProblemError(error, response.status);
    },
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ["tickets", number] }),
  });
}
```

`ProblemError` wraps the Problem Details of the response. Every screen
handles it in the same way, by its type: a 412 shows "This ticket was
changed in the meantime" with a button to reload, a 404 shows "This ticket
does not exist or is not visible to you", and an unexpected error shows a
short apology with the trace ID, which the user can quote to support.

## Forms that show the core's violations

The form for a new ticket shows how the frontend and the core share the
work. The browser checks what HTML can check: required fields and lengths.
Everything else is sent to the backend, and the violations that come back
are shown next to their fields:

```tsx
export function NewTicketForm() {
  const createTicket = useCreateTicket();
  const navigate = useNavigate();
  const violations = violationsByField(createTicket.error);

  function submit(form: FormData) {
    createTicket.mutate(
      {
        title: String(form.get("title")),
        description: String(form.get("description")),
        category: String(form.get("category")),
        priority: String(form.get("priority")),
      },
      { onSuccess: (created) => navigate(`/tickets/${created.number}`) },
    );
  }

  return (
    <form action={submit}>
      <Field name="title" label="Title" violation={violations.title}>
        <input name="title" required minLength={5} maxLength={200} />
      </Field>
      <Field name="description" label="What happened?" violation={violations.description}>
        <textarea name="description" required rows={8} />
      </Field>
      <Field name="category" label="Category" violation={violations.category}>
        <CategorySelect name="category" />
      </Field>
      <Field name="priority" label="Priority" violation={violations.priority}>
        <PrioritySelect name="priority" />
      </Field>
      <button type="submit" disabled={createTicket.isPending}>Open ticket</button>
    </form>
  );
}
```

The limits `minLength={5}` and `maxLength={200}` repeat the format of a
title from [Chapter 03](03-domain-modelling.md). That is a harmless copy: it
gives the user immediate feedback, and the value object in the core still
has the final word. The rule about critical priority is not repeated. The
form lets the user choose "critical" for a printer problem, the core
rejects it, and the form shows the core's message under the priority
field. When the business changes that rule, the frontend does not change
at all.

`Field` renders the label, the input, and the message, and connects the
input to the message with `aria-describedby`, so that screen readers read
the error together with the field. The message comes from the violation's
code:

```ts
export function message(violation: Violation): string {
  return messages[violation.code] ?? violation.message;
}
```

`messages` holds the texts of the user's language, keyed by code, such as
`"priority.critical-not-allowed"`. A code without a translation falls back
to the core's English message. The codes are part of the API contract and
stay stable; the texts can be improved at any time.

## Showing what the user may do

The detail page of a ticket has buttons for commenting, resolving,
reopening, and reassigning. Which of them should a user see? The answer
depends on the user's permissions, and also on the ticket: its state, its
team, its organization. Computing that in the frontend would copy
`TicketAccess` from [Chapter 13](13-use-cases-and-ports.md) into
TypeScript.

The helpdesk avoids the copy. The `GetTicket` use case asks `TicketAccess`
which actions the actor may take on this ticket, and the response lists
them:

```json
{
  "number": "HD-004711",
  "title": "VPN is down",
  "state": "ASSIGNED",
  "team": "network",
  "actions": ["comment", "resolve", "wait-for-customer"]
}
```

The page shows a button for each listed action, and no other. The backend
still checks every request, so a manipulated page gains nothing. But the
user never sees a button that will only produce an error, and the rule
behind the buttons lives in one place.

For the parts of the app that do not depend on a ticket, such as the menu
entry for contract administration, the app asks `/api/me` once. It returns
the user's name, organization, and permissions, and the menu shows the
entries the permissions allow.

## Language and accessibility

The app's texts are kept in message files per language, like the
violation messages. Dates and times are formatted in the user's time zone
with the browser's `Intl` API, while the backend sends and stores every
instant in UTC ([Chapter 02](02-modern-java.md)). Every input has a label,
every error is connected to its input, and the main paths work with the
keyboard alone. The end-to-end tests of [Chapter 20](20-testing.md) use
labels and roles to find elements, which keeps them honest about this.

## The build

`npm run build` checks the types and produces the folder `dist/`: an
`index.html`, and JavaScript, CSS, and image files whose names contain a
hash of their content, such as `assets/index-3f9a2c1b.js`. The app needs no
configuration at runtime. It calls the API under the same address it was
loaded from, so the same build runs in every environment.
[Chapter 22](22-build-and-ship.md) uploads it to the storage bucket for
static content.

## The theory behind this chapter

The backend for frontend and the protection against cross-site requests
come from [Chapter 07](07-security-and-identity.md). The split between
format checks in the frontend and business rules in the core comes from
[Chapter 03](03-domain-modelling.md), and contract-first APIs and Problem
Details from [Chapter 06](06-integration.md).
