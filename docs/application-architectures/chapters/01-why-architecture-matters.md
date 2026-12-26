# 01 — Why application architecture matters

!!! abstract "In short"
    - An *application architecture* is the set of decisions about how the
      code inside one application is divided into parts, what each part is
      responsible for, and which parts may depend on which.
    - Its purpose is to keep the application easy to understand, test,
      and change as it grows. Code that works today but cannot be changed
      safely tomorrow has an architecture problem.
    - Every architecture in this book answers two questions: how the code
      is grouped, and which way the dependencies point.
    - Most architectures protect the *business rules* from the *technical
      details*, because the two change for different reasons and at
      different speeds.

Brookmere Library's lending system began as a weekend project. A
volunteer wrote it in a few evenings: a web page where members could see
their loans, a form for the librarians to record a loan, and a database
behind both. It worked, and everyone was happy.

Three years later, the library council decided that loans should last
21 days instead of 28. The change took two weeks. The loan period was
written in eleven places: in the web page that showed the due date, in
the SQL that found overdue loans, in the reminder emails, in a report,
in two different versions of the "record a loan" code, and in a few
places nobody found until members complained. Testing the change meant
starting the whole application, with a database full of copied data, and
clicking through it by hand.

Then the library wanted a self-service machine in the entrance hall,
where members could borrow books without a librarian. The developers
found that the rules for borrowing — how many books, what about unpaid
fees — lived inside the code of the librarians' web form. To reuse them,
they copied it.

None of this was caused by one bad line of code. Each piece, on its own,
was reasonable. The problem was how the pieces were put together. That
is what an application architecture is about, and this chapter explains
what it decides, what it is for, and how the architectures in this book
relate to each other.

## What an application architecture is

An *application* is a program that does something useful for its users:
the library's lending system, an online shop, a booking system for a
doctor's practice. An application of any size is made of many parts —
classes, packages, modules — and those parts use each other.

The *architecture* of an application is the set of decisions about those
parts:

- **Which parts exist.** For example: a part for the web pages, a part
  for the lending rules, a part for the database.
- **What each part is responsible for.** The lending rules decide
  whether a member may borrow a book. They do not decide how the answer
  appears on screen.
- **Which parts may depend on which.** The web part may use the lending
  rules. The lending rules may not use the web part.

Martin Fowler, one of the best-known writers on the subject, likes to
quote his colleague Ralph Johnson: architecture is about "the important
stuff, whatever that is". In practice the important stuff is the set of
decisions that are expensive to change later. Renaming a variable is cheap at any time.
Moving every database call out of the business code, after three years,
is not.

### What it is not

The word *architecture* is used for many things, so it helps to draw
some lines:

| Term | What it is about | Example from the library |
| --- | --- | --- |
| **Application architecture** (this book) | The structure inside one application | Where the rule "at most five loans" lives, and what it may depend on |
| **System architecture** | How several applications and services work together | The lending system, the library catalogue, and the city's payment service, connected over the network |
| **Infrastructure** | The machines, networks, and services the software runs on | A database server, a container platform, a mail server |
| **Design pattern** | A reusable solution to a small, recurring design problem | A *repository* that hides how loans are stored |
| **Framework** | A library that calls your code and gives it a structure | Spring Boot, Jakarta EE, Quarkus |

A framework is not an architecture, even though frameworks push you
toward one. Spring Boot lets you build a layered, a hexagonal, or a
vertical-slice application. Chapter 13 comes back to this, because
"we use Spring, so we have an architecture" is a common confusion.

## What an architecture is for

A program that does what it should already has the most important
quality: it works. Architecture is about the qualities that matter
*after* that, while the program lives and changes. These are the forces
an architecture balances:

| Force | The question it asks | What happens without it |
| --- | --- | --- |
| **Changeability** | How many places does a change touch? | A rule change takes two weeks, as at Brookmere |
| **Understandability** | Can a new developer find where something happens? | Knowledge lives in a few people's heads |
| **Testability** | Can the rules be tested quickly, without a database or network? | Tests are slow, so nobody runs them, so bugs ship |
| **Replaceability** | Can a technology be swapped without rewriting the rules? | An old library or database stays forever |
| **Reuse across entry points** | Can a second user interface use the same rules? | Rules are copied, and the copies drift apart |
| **Working in parallel** | Can several people or teams change different parts without stepping on each other? | Every change needs everyone's agreement |
| **Simplicity** | How much code and how many concepts does the structure add? | Too much structure for a small problem slows everyone down |

The last row matters as much as the others. Every architecture adds
something: interfaces, packages, rules, mapping code. On a large,
long-lived application, that pays back many times. On a script that
runs once, it is pure cost. Choosing an architecture means choosing how
much structure the problem deserves.

!!! tip "Architecture is for the future reader"
    Most code is read many more times than it is written, and most of the
    reading happens during changes. A good architecture lets someone who
    has never seen the code guess where to look. Asking "where would a
    newcomer expect this?" is a good test for any structural decision.

## The big ball of mud

In 1997 Brian Foote and Joseph Yoder published a paper with a memorable
title: *Big Ball of Mud*. They described the most common architecture in
real software — the one with no visible architecture at all:

> A big ball of mud is a haphazardly structured, sprawling, sloppy,
> duct-tape-and-baling-wire, spaghetti-code jungle.

Their point was not to mock such systems. Big balls of mud are common
because they are the natural result of many small, reasonable decisions
under time pressure. Each new feature goes wherever it is quickest to
add. Each shortcut saves an hour today. After a few years, everything
depends on everything else.

You can recognize a ball of mud by its symptoms:

| Symptom | What it looks like |
| --- | --- |
| Shotgun surgery | One business change needs edits in many unrelated files |
| Fear of change | Developers avoid touching certain classes, because they do not know what will break |
| Slow, fragile tests | Testing one rule needs the whole application, a database, and test data |
| Copied logic | The same rule exists in several places, in slightly different versions |
| God classes | A few huge classes, such as `LoanService` with 4,000 lines, that everything uses |
| Hidden rules | Business decisions buried in SQL, in web templates, or in configuration |

Every architecture in this book is, in part, a strategy for not ending
up there.

## Two questions every architecture answers

Architectures can look very different on a diagram — stacks, hexagons,
onions, slices. Underneath, each one answers the same two questions.

### Question 1: How is the code grouped?

There are two basic ways to put code into groups:

- **By technical role.** All web controllers together, all database code
  together, all business services together. A package is called `web`,
  `service`, or `repository`. Layered architecture works this way
  (Chapter 04).
- **By business purpose.** Everything about borrowing together,
  everything about the catalogue together. A package is called
  `lending`, `catalog`, or `membership`. Vertical slices (Chapter 09) and
  modular monoliths (Chapter 11) work this way.

```mermaid
flowchart TB
    subgraph TECH["Grouped by technical role"]
        direction LR
        W[web<br/>LoanController<br/>BookController<br/>MemberController]
        S[service<br/>LoanService<br/>BookService<br/>MemberService]
        R[repository<br/>LoanRepository<br/>BookRepository<br/>MemberRepository]
    end
    subgraph BIZ["Grouped by business purpose"]
        direction LR
        L[lending<br/>LoanController<br/>LoanService<br/>LoanRepository]
        C[catalog<br/>BookController<br/>BookService<br/>BookRepository]
        M[membership<br/>MemberController<br/>MemberService<br/>MemberRepository]
    end
```

Both contain the same classes. What differs is what sits next to what,
and so what changes together. A new rule about loans touches one
package on the right, and three on the left.

Many architectures combine both: first by business purpose, then by
technical role inside each group. Entity-Control-Boundary in its Java
form does this (Chapter 05), and so do most modular monoliths.

### Question 2: Which way do the dependencies point?

A *dependency* is a "knows about" relation: class A depends on class B
when A's code uses B, so that A cannot be compiled without B. Chapter 02
explains this precisely. For now, picture an arrow from A to B.

Dependencies matter because changes travel *against* the arrows. If the
lending rules depend on the database code, then a change to the database
code can break the lending rules, and the lending rules cannot be tested
without the database. If the arrow points the other way, the rules are
safe from database changes.

```mermaid
flowchart LR
    subgraph A["Dependencies toward the database"]
        direction TB
        W1[Web] --> R1[Rules] --> D1[Database code]
    end
    subgraph B["Dependencies toward the rules"]
        direction TB
        W2[Web] --> R2[Rules]
        D2[Database code] --> R2
    end
```

On the left, the classic layered arrangement: everything rests on the
database. On the right, the arrangement of hexagonal, onion, and clean
architecture: the rules sit in the middle, and both the web code and the
database code depend on them. Chapter 02 shows the Java technique that
makes the right-hand picture possible: *dependency inversion*.

## Business rules and technical details

Why would anyone want the dependencies to point toward the rules? The
reason is that the code of an application changes for two kinds of
reasons, and the two are very different.

**Business rules** change when the business changes. The library council
decides on a new loan period. A new type of member, such as schools,
gets a higher limit. A fee is capped. These changes come from the people
who run the library, and they happen whenever the library's policies
change.

**Technical details** change when the technology changes. The database
gets a new version. A mail service is replaced. The web framework is
upgraded. A mobile app is added next to the website. These changes come
from developers and operations, and the business rules do not change at
all.

| Kind of code | Example at Brookmere | Changes when… | Who asks for the change |
| --- | --- | --- | --- |
| Domain rules | "A member with an overdue book may not borrow another" | The library's policy changes | Librarians, the council |
| Application flow | "To borrow: check the rules, record the loan, mark the book as lent, send a confirmation" | A process changes | Librarians, product owner |
| Technical details | SQL for the `loans` table, the email service, HTTP and JSON | Technology changes | Developers, operations |

When the three kinds of code are mixed in one class, that class changes
for every reason in the table, and every change risks breaking the
others. A developer upgrading the mail library has to read, and may
break, the fee calculation. A product owner asking for a new rule waits
for a developer who understands SQL, HTTP, and the mail service.

Separating them is the oldest idea in software design. It goes back to
David Parnas, who argued in 1972 that a system should be divided so that
each module hides one decision that is likely to change. An architecture
applies that idea at the largest scale: it decides which big decisions
are hidden from which parts of the code.

!!! note "Domain, business logic, core"
    Writers use several words for the business rules and their data:
    *domain logic*, *business logic*, *domain model*, *core*. This book
    uses **domain** for the subject the application is about (lending
    books), **domain model** for the code that represents it, and
    **business rules** for the decisions in that code. The glossary
    lists the alternatives.

## The architectures in this book

The architectures in this book were invented over about forty years, and
most of them reacted to the ones before.

```mermaid
---
title: Ideas in this book, roughly in order
---
flowchart LR
    subgraph S70["1970s"]
        direction TB
        A1["MVC<br/>(Reenskaug)"] ~~~ A2["Information hiding<br/>(Parnas)"]
    end
    subgraph S90["1990s"]
        direction TB
        B1["Entity-Control-Boundary<br/>(Jacobson, 1992)"] ~~~ B2["Layers as a pattern<br/>(Buschmann and others, 1996)"] ~~~ B3["Big Ball of Mud<br/>(Foote and Yoder, 1997)"]
    end
    subgraph S00["2000s"]
        direction TB
        C1["Transaction script and domain model<br/>(Fowler, 2002)"] ~~~ C2["Domain-driven design<br/>(Evans, 2003)"] ~~~ C3["Hexagonal architecture<br/>(Cockburn, 2005)"] ~~~ C4["Onion architecture<br/>(Palermo, 2008)"] ~~~ C5["DCI<br/>(Reenskaug and Coplien, 2009)"]
    end
    subgraph S10["2010s"]
        direction TB
        D1["CQRS<br/>(Young, around 2010)"] ~~~ D2["Clean architecture<br/>(Martin, 2012)"] ~~~ D3["Functional core, imperative shell<br/>(Bernhardt, 2012)"] ~~~ D4["Vertical slices<br/>(Bogard, 2018)"] ~~~ D5["Modular monoliths<br/>(around 2018)"]
    end
    S70 --> S90 --> S00 --> S10
```

| Architecture | Grouping | Dependencies point toward | Best known for | Chapter |
| --- | --- | --- | --- | --- |
| Layered | Technical role | The lowest layer, usually the database | Being the default in most frameworks | 04 |
| Entity-Control-Boundary | Use case and object role, often by feature first | Not fixed by the architecture | Turning use cases into objects | 05 |
| Hexagonal | Inside versus outside | The application inside | Ports and adapters; many ways in and out | 06 |
| Onion | Rings around the domain model | The domain model | Explicit rings inside the core | 07 |
| Clean | Rings for entities, use cases, adapters, frameworks | The entities | The dependency rule; presenters | 08 |
| Vertical slices | Feature (request) | Whatever each slice needs | Little sharing between features | 09 |
| CQRS and event sourcing | Writing versus reading | Usually the domain on the write side | Separate read models; history as data | 10 |
| Modular monolith | Business module | Module interfaces | Independent modules in one deployable | 11 |

You do not have to choose only one. The hexagonal, onion, and clean
architectures are close relatives and can be read as three versions of
the same idea. CQRS can be used inside any of them. A modular monolith
says how to divide an application into modules, and leaves open how
each module is built inside. Chapter 13 shows the common combinations.

## How to read the rest of the book

Chapter 02 explains the Java building blocks that every architecture
uses: packages, interfaces, dependency injection, and dependency
inversion. If you already know them well, skim it. Chapter 03 introduces
the library's rules and builds the first version of the application,
without any architecture, so that you can feel the problems that the
architectures solve.

From Chapter 04 on, each chapter builds the same use case, *borrow a
book*, in a different architecture, and answers the same five change
requests. Read them in order the first time: each architecture is
easiest to understand as an answer to the weaknesses of the one before.

## Summary

- An application architecture decides which parts an application has,
  what each is responsible for, and which may depend on which.
- Its purpose is to keep the application changeable, understandable,
  and testable as it grows, without adding more structure than the
  problem needs.
- Without deliberate structure, applications tend to become a *big ball
  of mud*: everything depends on everything, and every change is risky.
- Every architecture answers two questions: how code is grouped (by
  technical role or by business purpose), and which way dependencies
  point (toward the database or toward the rules).
- Business rules and technical details change for different reasons.
  Most modern architectures keep them apart, and make the technical
  details depend on the rules, not the other way round.
