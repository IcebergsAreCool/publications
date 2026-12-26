# 02 — Java building blocks for architecture

!!! abstract "In short"
    - A *dependency* is a "knows about" relation between two pieces of
      code. In Java you can see most of them in the `import` lines.
      Changes and failures travel along dependencies, so architecture is
      mostly about controlling them.
    - *Interfaces* let a class depend on what another class does rather
      than on how it does it. *Dependency injection* hands a class the
      objects it needs instead of letting it create them.
    - *Dependency inversion* combines the two. The important code owns an
      interface, and the technical code implements it. This makes the
      arrows point toward the business rules. It is the key move behind
      hexagonal, onion, and clean architecture.
    - One place, the *composition root*, creates the objects and connects
      them. Tests use simple *fakes* instead of real databases and mail
      servers, and a tool such as ArchUnit lets the build check the rules.

Brookmere Library sends a reminder to every member whose book is
overdue. The first version of the code was short and did its job:

```java
public class OverdueReminder {
    private final SmtpMailer mailer = new SmtpMailer("smtp.brookmere.example", 587);

    public void remindAll(List<OpenLoan> loans) {
        for (OpenLoan loan : loans) {
            if (LocalDate.now().isAfter(loan.dueOn())) {
                mailer.send(loan.email(), "Overdue: " + loan.title(), "Please return it.");
            }
        }
    }
}
```

Then someone wanted to test it. To see whether the right members get a
reminder, the test has to run `remindAll` — and that sends real emails,
through a real mail server, to whatever addresses are in the test data.
Worse, whether a loan counts as overdue depends on the day the test runs.
A test written today may fail next month.

Nothing about the reminder *rule* is hard. What makes the code hard to
test is what it depends on, and how. This chapter explains the handful of
Java techniques that every architecture in this book uses to control
dependencies, starting from the very beginning. If you already know
interfaces, dependency injection, and the dependency inversion
principle, skim the headings and move on to Chapter 03.

## Packages and visibility

A Java *package* is a named group of classes. The package name is
written at the top of every file, and it matches the folder the file is
in:

```text
src/main/java/
└── com/example/library/
    ├── reminders/
    │   ├── OverdueReminder.java     package com.example.library.reminders;
    │   └── OpenLoan.java
    └── mail/
        └── SmtpMessageSender.java   package com.example.library.mail;
```

Packages are the first tool of architecture in Java, for two reasons.
They give the code a *map*: someone looking for the reminder rules looks
in `reminders`. And they control *visibility*, that is, who may use a
class at all.

| Modifier | Who may use the class or member |
| --- | --- |
| `public` | Any code anywhere |
| *(none)* — called *package-private* | Only code in the same package |
| `protected` | The same package, and subclasses |
| `private` | Only the class itself (for members) |

Most Java developers make every class `public` out of habit. That throws
away a useful tool. A class without the `public` keyword is invisible
outside its package, so no other package can come to depend on it. The
modular monolith in Chapter 11 relies on this: each module shows a few
public classes and hides everything else.

!!! tip "Make classes package-private by default"
    Start every new class without `public`, and add it only when another
    package really needs the class. Every public class is a promise that
    other code may rely on it. Fewer promises mean more freedom to change.

## What a dependency is

Class A *depends on* class B when A's source code uses B in any way: it
creates a B with `new`, calls B's methods, has a field or parameter of
type B, extends B, or calls a static method on B. Without B, A does not
compile.

In a diagram, a dependency is an arrow from A to B:

```mermaid
flowchart LR
    OR[OverdueReminder] --> SM[SmtpMailer]
    OR --> LD[LocalDate.now]
```

The first `OverdueReminder` depends on two things. `SmtpMailer` is
obvious: it is created with `new` in a field. The second is easy to miss:
`LocalDate.now()` reads the computer's clock. That is a dependency on the
current time, hidden in a static call.

In Java, most dependencies on other packages are visible in the `import`
lines at the top of a file. That makes imports the quickest way to
inspect a class's architecture: if the reminder rules import
`org.springframework.mail`, they know how mail is sent.

Dependencies matter because three things travel along them:

- **Changes.** If `SmtpMailer` changes its constructor, `OverdueReminder`
  must change too.
- **Requirements.** To compile, run, or test `OverdueReminder`, you need
  `SmtpMailer` — and everything *it* depends on, such as a mail server.
  Dependencies are *transitive*: if A depends on B and B on C, then A
  effectively depends on C.
- **Knowledge.** To understand `OverdueReminder`, a reader must
  understand how `SmtpMailer` behaves, including what happens when the
  mail server is down.

An architecture is, at its heart, a set of rules about which of these
arrows are allowed.

## Coupling and cohesion

Two words appear in almost every text on software design.

**Coupling** describes how strongly two parts depend on each other. Low
coupling means a part can change without forcing changes elsewhere.

**Cohesion** describes how strongly the things *inside* one part belong
together. High cohesion means a part has one clear purpose, and
everything in it serves that purpose.

The goal is **low coupling between parts and high cohesion inside each
part**. A package that contains the loan rules, and nothing else, has
high cohesion. If it can be changed without touching the web code, it is
loosely coupled to the web code.

| Kind of coupling | Example | How strong |
| --- | --- | --- |
| On a concrete class | `new SmtpMailer(...)` inside the rules | Strong: the rules know the exact implementation |
| On an interface | The rules call a `MessageSender` interface | Weaker: the rules know only what is done, not how |
| On shared data | Two classes read the same database table | Hidden and strong: a column change breaks both, and the compiler cannot warn you |
| On time | The rules call `LocalDate.now()` | Hidden: results change from day to day |
| On a message | One part publishes an event; another reacts to it | Weakest: the publisher does not know who listens |

Coupling is not bad in itself; code that works together must be coupled
somehow. The question is *where* coupling is strong. Inside one part,
strong coupling is fine — that is cohesion. Between parts that change for
different reasons, it is what makes changes expensive.

## Interfaces: depending on what, not how

A Java *interface* describes what an object can do, without saying how.
It lists method signatures, and any class can promise to provide them by
writing `implements`.

The reminder rule needs to send a message. It does not care whether the
message goes by email, SMS, or into a test's list. So it can depend on an
interface instead:

```java
package com.example.library.reminders;

public interface MessageSender {
    void send(String to, String subject, String body);
}
```

The reminder rule now looks like this. It also receives a `Clock` — Java's
own interface to the current time — instead of calling `LocalDate.now()`
without one:

```java
package com.example.library.reminders;

import java.time.Clock;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;

public class OverdueReminder {
    private final MessageSender sender;
    private final Clock clock;

    public OverdueReminder(MessageSender sender, Clock clock) {
        this.sender = sender;
        this.clock = clock;
    }

    public int remindAll(List<OpenLoan> loans) {
        LocalDate today = LocalDate.now(clock);
        int sent = 0;
        for (OpenLoan loan : loans) {
            long daysLate = ChronoUnit.DAYS.between(loan.dueOn(), today);
            if (daysLate > 0) {
                sender.send(loan.email(), "Overdue: " + loan.title(),
                        "Your book was due " + daysLate + " days ago. Please return it.");
                sent++;
            }
        }
        return sent;
    }
}
```

`OpenLoan` is a *record*: a short way, since Java 16, to write a class
that only holds data. The compiler adds the constructor, the accessor
methods `email()`, `title()`, and `dueOn()`, and `equals`, `hashCode`,
and `toString`.

```java
package com.example.library.reminders;

import java.time.LocalDate;

public record OpenLoan(String email, String title, LocalDate dueOn) {}
```

Look at the imports of `OverdueReminder`. Only `java.time` and
`java.util`: no mail library, no framework. The class knows *that* a
message is sent, not *how*.

The real email code implements the interface, in a separate package:

```java
package com.example.library.mail;

import com.example.library.reminders.MessageSender;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;

public class SmtpMessageSender implements MessageSender {
    private final JavaMailSender mailSender;

    public SmtpMessageSender(JavaMailSender mailSender) {
        this.mailSender = mailSender;
    }

    @Override
    public void send(String to, String subject, String body) {
        var message = new SimpleMailMessage();
        message.setFrom("loans@brookmere-library.example");
        message.setTo(to);
        message.setSubject(subject);
        message.setText(body);
        mailSender.send(message);
    }
}
```

`JavaMailSender` and `SimpleMailMessage` come from the Spring Framework.
They appear here and nowhere else. If the library switches from email to
text messages, a new class `SmsMessageSender implements MessageSender`
appears, and `OverdueReminder` does not change.

## Dependency injection

The second `OverdueReminder` does not create its `MessageSender` or its
`Clock`. It receives them through its constructor. That is *dependency
injection*: an object gets the objects it needs — its *dependencies* —
from outside, instead of creating or finding them itself.

| Style | Code | Problem |
| --- | --- | --- |
| Create it yourself | A field set with `new SmtpMailer(…)` | Fixed to one implementation; cannot be replaced in a test |
| Look it up | A call such as `Registry.get(…)` inside the class | Hidden: the constructor does not show what the class needs |
| **Constructor injection** | Constructor parameters: a `MessageSender` and a `Clock` | None of the above: dependencies are visible and replaceable |

Constructor injection has a further benefit that is easy to overlook:
the constructor is an honest list of what the class needs. A constructor
with nine parameters is a warning that the class does too much.

Dependency injection does not need a framework. It is just passing
objects to constructors. Frameworks such as Spring can do the passing
for you, as the section on the composition root shows.

## Dependency inversion

Put the two ideas together, and look at the dependency arrows before and
after:

```mermaid
flowchart LR
    subgraph BEFORE["Before"]
        direction LR
        R1[reminders<br/>OverdueReminder] --> M1[mail<br/>SmtpMailer]
    end
    subgraph AFTER["After"]
        direction LR
        R2[reminders<br/>OverdueReminder] --> I2[reminders<br/>MessageSender<br/>interface]
        M2[mail<br/>SmtpMessageSender] --> I2
    end
```

Before, the reminder rule depended on the mail code. After, the mail
code depends on an interface in the `reminders` package. At runtime the
call still goes from the reminder to the mail code. But the *source code*
dependency now points the other way: from `mail` to `reminders`. The
arrow has been *inverted*.

This is the **dependency inversion principle**, formulated by Robert C.
Martin in the 1990s:

1. High-level modules should not depend on low-level modules. Both
   should depend on abstractions.
2. Abstractions should not depend on details. Details should depend on
   abstractions.

"High-level" means closer to the purpose of the application: the
reminder rule. "Low-level" means closer to the machine: SMTP. An
"abstraction" here is an interface.

The detail that makes it work is easy to miss: **the interface belongs to
the high-level side.** `MessageSender` lives in `reminders`, and it is
designed around what the reminder needs — "send this message to this
person" — not around what an SMTP library offers. If the interface lived
in the `mail` package and mirrored the SMTP library's methods, the
reminder would still depend on the mail package, and nothing would have
been inverted.

!!! warning "An interface in the wrong place inverts nothing"
    A common mistake is to create an interface next to its
    implementation — `mail/MailService.java` and
    `mail/MailServiceImpl.java` — and call it dependency inversion. The
    rules still import from `mail`, so the arrow still points from the
    rules to the technical code. Put the interface where it is *used*,
    and name it after what the user needs.

Dependency inversion is the single most important technique in this
book. Hexagonal architecture calls the inverted interfaces *ports*
(Chapter 06). Onion architecture puts them in an inner ring (Chapter 07).
Clean architecture calls them *gateways* and *boundaries*, and turns the
principle into its central rule (Chapter 08).

## The composition root

If no class creates its own dependencies, something still has to create
the objects and connect them. That place is called the *composition
root*. In a plain Java application, it is the `main` method:

```java
package com.example.library;

import com.example.library.mail.SmtpMessageSender;
import com.example.library.reminders.OpenLoan;
import com.example.library.reminders.OverdueReminder;
import org.springframework.mail.javamail.JavaMailSenderImpl;

import java.time.Clock;
import java.time.LocalDate;
import java.util.List;

public class Main {
    public static void main(String[] args) {
        var mailSender = new JavaMailSenderImpl();
        mailSender.setHost("smtp.brookmere.example");
        mailSender.setPort(587);

        var reminder = new OverdueReminder(
                new SmtpMessageSender(mailSender),
                Clock.systemDefaultZone());

        List<OpenLoan> loans = List.of(
                new OpenLoan("ada@example.org", "Dune", LocalDate.of(2027, 3, 1)));
        reminder.remindAll(loans);
    }
}
```

The composition root is the one place that knows every concrete class.
It is allowed to depend on everything, because it is the place where the
application is assembled. Everything else depends on as little as
possible. Changing the mail technology, or using a fixed clock in a
demonstration, is a change in this one place.

In a Spring application, Spring is the composition root. It creates
objects — Spring calls them *beans* — and passes them to constructors
automatically. You tell it which objects to create, either by annotating
classes with `@Component` or `@Service`, or with a configuration class:

```java
package com.example.library;

import com.example.library.mail.SmtpMessageSender;
import com.example.library.reminders.MessageSender;
import com.example.library.reminders.OverdueReminder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.mail.javamail.JavaMailSender;

import java.time.Clock;

@Configuration
public class ReminderConfiguration {

    @Bean
    Clock clock() {
        return Clock.systemDefaultZone();
    }

    @Bean
    MessageSender messageSender(JavaMailSender mailSender) {
        return new SmtpMessageSender(mailSender);
    }

    @Bean
    OverdueReminder overdueReminder(MessageSender sender, Clock clock) {
        return new OverdueReminder(sender, clock);
    }
}
```

| Annotation | What it tells Spring |
| --- | --- |
| `@Configuration` | This class contains instructions for creating objects |
| `@Bean` | Call this method once, and keep the object it returns for anyone who needs one of its type |
| `@Component`, `@Service`, `@Repository` | Create one object of this class, passing whatever its constructor asks for |

Both styles are dependency injection. The difference is architectural:
with `@Bean` methods in a configuration class, `OverdueReminder` needs no
Spring annotation at all, so the reminder rules stay free of the
framework. With `@Service` on `OverdueReminder`, the rules import Spring.
Several architectures in this book care about that difference, and say
which style they prefer.

## Testing with fakes

Now the test that was impossible at the start of the chapter is easy. It
gives the reminder a *fake* sender that only records what it was asked
to send, and a clock that always shows the same moment:

```java
package com.example.library.reminders;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class OverdueReminderTest {

    static class RecordingSender implements MessageSender {
        final List<String> recipients = new ArrayList<>();

        @Override
        public void send(String to, String subject, String body) {
            recipients.add(to);
        }
    }

    @Test
    void remindsOnlyMembersWhoseBooksAreOverdue() {
        var sender = new RecordingSender();
        var clock = Clock.fixed(Instant.parse("2027-03-10T09:00:00Z"), ZoneOffset.UTC);
        var reminder = new OverdueReminder(sender, clock);

        int sent = reminder.remindAll(List.of(
                new OpenLoan("ada@example.org", "Dune", LocalDate.of(2027, 3, 1)),
                new OpenLoan("ben@example.org", "Emma", LocalDate.of(2027, 3, 20))));

        assertThat(sent).isEqualTo(1);
        assertThat(sender.recipients).containsExactly("ada@example.org");
    }
}
```

The test runs in a few milliseconds. It sends no email, needs no server,
and gives the same result on every day of the year. `@Test` marks a test
method for JUnit, and `assertThat(...)` comes from AssertJ, a library for
readable checks.

People use several words for objects that stand in for real ones in a
test. The differences are small but worth knowing:

| Kind | What it does | Example |
| --- | --- | --- |
| **Stub** | Returns fixed answers | A clock that always says 10 March |
| **Fake** | A working, simplified implementation | A list that records sent messages; a repository that keeps objects in a `HashMap` |
| **Mock** | Checks that certain calls happened, usually made with a library such as Mockito | "Expect `send` to be called once with ada@example.org" |

Fakes are often the best choice for architecture-level code, because a
fake behaves like the real thing and can be reused in many tests. Mocks
are handy for one-off checks, but tests full of mocks tend to repeat the
implementation, and break whenever it changes.

!!! note "Why architecture and testing go together"
    If a class is hard to test, it usually has a dependency problem: it
    creates what it needs, reads hidden global state such as the clock,
    or depends on a concrete technical class. The cure for the test is
    the same as the cure for the architecture. That is why so many
    architectures name testability as their first goal.

## Bigger boundaries: modules

Packages are the smallest unit of architecture in Java. Two larger units
are useful when packages alone are not strict enough:

| Unit | What it is | What it enforces |
| --- | --- | --- |
| Package | A folder of classes | Package-private visibility; nothing else |
| Build module (Maven or Gradle) | A separate project with its own list of dependencies, built into its own JAR | A module can use another only if it lists it as a dependency. Cycles are impossible |
| Java module (`module-info.java`) | A JAR that declares which of its packages other modules may use | Packages not listed in `exports` are invisible, even if their classes are public |

A Java module declaration looks like this:

```text
module com.example.library.reminders {
    exports com.example.library.reminders;   // others may use this package
    // every other package of the module stays hidden
}
```

Chapter 07 uses Maven modules to make the rings of an onion impossible to
break, and Chapter 11 discusses Java modules for a modular monolith.

## Letting the build check the rules

Rules that only exist in a diagram are broken under deadline pressure:
someone adds one quick import, the build stays green, and the
architecture starts to decay. The cure is to let the build check the
rules.

*ArchUnit* is a Java library that does that. It reads the compiled
classes and checks rules you write as ordinary tests. This rule says
that the reminder rules must not know about the mail code or about
Spring:

```java
package com.example.library;

import com.tngtech.archunit.junit.AnalyzeClasses;
import com.tngtech.archunit.junit.ArchTest;
import com.tngtech.archunit.lang.ArchRule;

import static com.tngtech.archunit.lang.syntax.ArchRuleDefinition.noClasses;

@AnalyzeClasses(packages = "com.example.library")
class ArchitectureTest {

    @ArchTest
    static final ArchRule remindersDoNotKnowHowMessagesAreSent =
            noClasses().that().resideInAPackage("..reminders..")
                    .should().dependOnClassesThat()
                    .resideInAnyPackage("..mail..", "org.springframework..");
}
```

The two dots in `"..reminders.."` mean "any package whose name contains
`reminders`". If someone adds `import com.example.library.mail.SmtpMessageSender`
to `OverdueReminder`, this test fails and names the offending class and
line. Every architecture chapter in this book ends its code with a rule
like this one.

## Summary

- A dependency is a "knows about" relation. Changes, requirements, and
  knowledge travel along it. The `import` lines show most of them; static
  calls such as `LocalDate.now()` hide some.
- Aim for low coupling between parts and high cohesion inside each part.
- Packages group code and, through package-private visibility, hide it.
  Make classes `public` only when another package needs them.
- Interfaces let code depend on *what* is done, not *how*. Constructor
  injection makes dependencies visible and replaceable.
- Dependency inversion puts an interface on the side of the important
  code, designed for its needs, and lets the technical code implement it.
  The source-code arrow then points toward the rules.
- One composition root creates and connects the objects; with Spring,
  configuration classes keep framework annotations out of the rules.
- Fakes make tests fast and stable. A class that is hard to test usually
  has a dependency problem.
- Build modules and Java modules make boundaries stricter; ArchUnit lets
  the build check the rules on every change.
