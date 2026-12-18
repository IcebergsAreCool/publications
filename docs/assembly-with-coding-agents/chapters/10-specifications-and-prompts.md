# Chapter 10: Writing specifications and prompts for low-level code

Part II taught the rules that assembly code must follow. Part III is about
the working method: how to get correct code from an agent and know that it
is correct. It starts before any code exists, with the specification. An
agent given a vague request fills the gaps with plausible guesses: a
register choice, a signedness, a definition of “word.” In a high-level
language, many guesses are harmless. In assembly, each one is a place for a
bug that assembles, links, and passes a casual test.

This chapter writes a complete specification for one function,
`count_buffer`, which counts lines, words, and bytes. Chapters 11 to 14
implement it, test it, debug it, review it, and build a command-line
program around it.

## 10.1 What a low-level specification must decide

A specification for an assembly function answers more questions than one
for a function in C, because the language answers fewer of them. Before
asking for code, decide each of the following:

| Part | Questions it answers |
| --- | --- |
| Purpose | What is the function for, in one sentence? |
| Interface | Which registers carry which arguments? What does it return, and how wide is the result? What memory layout do shared structures have? |
| Definitions | What exactly do the words in the purpose mean? |
| Behavior | What is the result for each kind of input, including the boundaries? |
| Preconditions | What must the caller guarantee, and what happens if it does not? |
| Resources | Which memory may the function read and write? How much stack does it use? Which registers does it change? |
| Non-goals | What is deliberately left out? |
| Evidence | Which tests and commands demonstrate that the function meets all of the above? |

The interface row is where the ABI from Chapter 7 enters. The resources row
is what makes assembly different: a C function cannot accidentally read the
byte after a buffer without the compiler and tools having some chance of
noticing, but an assembly loop with an off-by-one does so silently.

## 10.2 Purpose and interface

`count_buffer` is the core of a word-counting program. It processes input
one buffer at a time, because a program reads large inputs in pieces, and it
accumulates totals across calls. That last requirement shapes the
interface: a word can start in one buffer and end in the next, so the
function needs state that survives between calls.

The interface is a C declaration and a structure with a fixed layout. Write
them as a header, `counts.h`, which is also what C code will include:

```c
/* Line, word, and byte counting: the interface of count_buffer. */
#ifndef COUNTS_H
#define COUNTS_H

#include <stddef.h>
#include <stdint.h>

struct counts {
    uint64_t lines;   /* offset  0: newline bytes seen */
    uint64_t words;   /* offset  8: words started */
    uint64_t bytes;   /* offset 16: bytes seen */
    uint64_t in_word; /* offset 24: 1 if the last byte seen was a word byte */
};

/* The assembly code depends on this layout. */
_Static_assert(offsetof(struct counts, lines) == 0, "lines at 0");
_Static_assert(offsetof(struct counts, words) == 8, "words at 8");
_Static_assert(offsetof(struct counts, bytes) == 16, "bytes at 16");
_Static_assert(offsetof(struct counts, in_word) == 24, "in_word at 24");
_Static_assert(sizeof(struct counts) == 32, "32 bytes in all");

void count_buffer(struct counts *counts, const unsigned char *buffer,
                  size_t length);

void count_buffer_reference(struct counts *counts,
                            const unsigned char *buffer, size_t length);

#endif
```

The assembly code will address the fields as `[rdi]`, `[rdi + 8]`,
`[rdi + 16]`, and `[rdi + 24]`. Nothing in NASM knows about the C structure,
so the header states the offsets and the compiler checks them. If someone
reorders the fields, every C file that includes the header fails to
compile:

```text
counts.h:17:1: error: static assertion failed: "words at 8"
counts.h:18:1: error: static assertion failed: "bytes at 16"
```

The declaration fixes the registers: under the System V ABI, `counts` is in
`rdi`, `buffer` in `rsi`, and `length` in `rdx`. `buffer` points to
`unsigned char`, because the bytes are data, not text in any particular
encoding, and their values are compared as 0 to 255. The function returns
nothing; its results are in the structure.

`count_buffer_reference` is the second declaration. Section 10.5 explains
it.

## 10.3 Definitions and behavior

“Count the words” is not yet a specification. The program's users will
compare the result with `wc`, but `wc`'s definition of a word depends on the
locale and differs between implementations. The specification therefore
defines its terms without reference to any other tool:

- A **whitespace byte** is one of six values: space (32), tab (9), newline
  (10), vertical tab (11), form feed (12), and carriage return (13). These
  are the bytes the C function `isspace` accepts in the C locale.
- Every other byte, including zero and bytes 128 to 255, is a **word
  byte**.
- A **word** starts at each word byte that is the first byte of the input or
  follows a whitespace byte. Across calls, “follows” refers to the last byte
  of the previous call, as recorded in `in_word`.
- A **line** is counted for each newline byte. A final line without a
  newline is not counted, as in `wc`.

The behavior then follows in four statements. For each call:

1. `lines` increases by the number of newline bytes in the buffer.
2. `words` increases by the number of words that start in the buffer.
3. `bytes` increases by `length`.
4. `in_word` becomes 1 if the buffer's last byte is a word byte, and 0 if it
   is a whitespace byte. If `length` is zero, it is unchanged.

A caller starts with a structure of zeros and calls the function once per
buffer.

## 10.4 Examples are part of the specification

Definitions in prose leave room for misreading. A table of examples removes
much of it, and doubles as the first set of tests. Each row starts from a
zeroed structure; a `|` separates the buffers of consecutive calls:

| Input | `lines` | `words` | `bytes` | `in_word` |
| --- | --- | --- | --- | --- |
| (empty) | 0 | 0 | 0 | 0 |
| `hello world\n` | 1 | 2 | 12 | 0 |
| two spaces, `a`, two spaces | 0 | 1 | 5 | 0 |
| `a` \| `b` | 0 | 1 | 2 | 1 |
| `a` \| space, `b` | 0 | 2 | 3 | 1 |
| `a\r\nb` | 1 | 2 | 4 | 1 |
| `\v\f` | 0 | 0 | 2 | 0 |
| one zero byte | 0 | 1 | 1 | 1 |
| bytes 255 and 254 | 0 | 1 | 2 | 1 |
| `\n\n` | 2 | 0 | 2 | 0 |
| `x` \| (empty) | 0 | 1 | 1 | 1 |

Choose rows the way Chapter 8 chose test inputs: one per rule, and one for
each boundary. The split rows test the state that crosses calls: a word
split across two buffers counts once, and a word that starts after a
buffer boundary counts separately. The zero byte and the high bytes test
the claim that every non-whitespace byte is a word byte; a common
implementation shortcut treats every byte up to 32 as whitespace and would
fail the zero-byte row. The last row tests that an empty call leaves
`in_word` alone.

## 10.5 A reference model

Some definitions are easier to state as code. A *reference model* is an
implementation written for clarity rather than speed, in a language where
it is easy to review. It is part of the specification: where the prose and
the model disagree, the disagreement is a bug in the specification, and you
fix it before any assembly is written. Save the model as `reference.c`:

```c
/* Reference model of count_buffer: written for clarity, not speed. */
#include "counts.h"

static int is_space(unsigned char byte)
{
    /* Space, tab, newline, vertical tab, form feed, carriage return. */
    return byte == ' ' || (byte >= '\t' && byte <= '\r');
}

void count_buffer_reference(struct counts *counts,
                            const unsigned char *buffer, size_t length)
{
    for (size_t i = 0; i < length; i++) {
        unsigned char byte = buffer[i];

        if (byte == '\n')
            counts->lines++;
        if (is_space(byte)) {
            counts->in_word = 0;
        } else if (!counts->in_word) {
            counts->in_word = 1;
            counts->words++;
        }
    }
    counts->bytes += length;
}
```

Every row of the table in Section 10.4 was produced by running this model,
which checks the table and the model against each other. Chapter 11 uses the
model a second way: it runs the model and the assembly function on the same
random inputs and compares the results.

## 10.6 Preconditions, resources, and non-goals

The remaining parts of the specification state what the caller must
guarantee and what the function may touch.

**Preconditions.** `counts` points to a writable `struct counts`. If
`length` is greater than zero, `buffer` points to at least `length`
readable bytes. If `length` is zero, `buffer` is not read and may be any
value, including a null pointer. The function does not check these
conditions; violating them is undefined behavior, as for C's `memcpy`.

**Resources.** The function reads only the bytes `buffer[0]` to
`buffer[length - 1]` and the structure. It writes only the structure. It
follows the System V ABI: it preserves `rbx`, `rbp`, `rsp`, and `r12` to
`r15`, and leaves the direction flag clear. It calls no other function and
uses no stack beyond its return address, so it needs no particular
alignment.

**Non-goals.** The function does not interpret multibyte characters: a
UTF-8 encoded non-breaking space is two word bytes. It does not detect
overflow of the 64-bit counts, which would take more input than any
storage holds. It is not optimized; a straightforward byte-at-a-time loop
is acceptable.

The non-goals matter as much as the goals. Without the last one, an agent
asked to write a counting function may produce a version that processes
eight bytes at a time, with a more complicated tail case, and reads past the
end of the buffer when the length is not a multiple of eight. The
specification has ruled that out twice: the resources section limits which
bytes it may read, and the non-goals section says speed is not the point.

## 10.7 From specification to prompt

The specification lives in the repository, as `count_buffer.md` next to the
code, together with `counts.h` and `reference.c`. The prompt that asks an
agent to implement it is short, because it points to the specification
instead of repeating it, and it says what to deliver and how the work will
be judged:

> Implement `count_buffer` in NASM as `count.asm`, following the
> specification in `count_buffer.md` and the interface in `counts.h`. Start
> the function with a contract comment derived from the specification. Do
> not change `count_buffer.md`, `counts.h`, or `reference.c`; if the
> specification is ambiguous or wrong, stop and report the problem instead
> of choosing an interpretation. For each register you use, state what it
> holds. Explain how the loop guarantees that it reads no byte outside the
> buffer, including when `length` is zero. Run `make test` and report the
> output.

Three parts of this prompt deserve attention.

*Do not change the specification.* An agent that meets an inconvenient
requirement may change the requirement. Saying which files are fixed makes
that a visible violation instead of a quiet edit.

*Stop and report ambiguity.* A question costs less than a wrong
interpretation buried in working code. Before asking for code at all, it is
often worth asking only for questions:

> Read `count_buffer.md`, `counts.h`, and `reference.c`. Do not write code.
> List every point where the specification is ambiguous, where the prose
> and the reference model could disagree, or where an implementation would
> have to guess. For each, quote the relevant text.

Answers such as “is a carriage return whitespace?” show that the
specification already decides the point. Answers that it does not decide
show where to add a definition or a row to the example table.

*Ask for the argument, not only the code.* The explanation of the loop's
bounds is a claim you can check line by line. An agent that cannot explain
why the loop stops at the right byte has not shown that it does.

## 10.8 Keep the specification, code, and tests in step

The specification is not a document to write once and forget. Each later
change follows the same order: change the specification, then the tests
and the reference model, then the code. A pull request that changes the
code's behavior without changing the specification is incomplete, whoever
wrote it.

The contract comment at the top of the assembly function is a summary of
the specification, not a second source of truth. When the two disagree,
the specification wins, and the comment is corrected.

Review a specification with these questions before handing it to an agent:

- Does every term in the purpose have a definition?
- Does the interface name every register, every structure offset, and the
  width of every value?
- Does the example table have a row for each rule and each boundary,
  including empty input and state carried across calls?
- Do the preconditions say what the function may assume, and the resources
  section what it may touch?
- Do the non-goals rule out the elaborations an agent is likely to add?
- Is there a reference model, and does it reproduce the example table?
- Does the evidence section name the commands that will decide whether the
  work is done?

The next chapter supplies that evidence: an assembly implementation of
`count_buffer`, a C test harness that checks it against the examples and the
reference model, a check of the ABI rules the function promises to follow,
and an inspection of the machine code it assembles to.
