# Chapter 9: Calling C libraries and interoperating with C

Every program so far has been self-contained: `_start`, system calls, and
functions written in this book, linked with `ld`. That keeps every
instruction visible, but it means writing everything yourself. The C
library already provides formatted output, string functions, memory
allocation, and much more, and most code that assembly must cooperate with
is written in C. This chapter links assembly with C in both directions:
assembly calling the C library, and C calling the assembly functions from
earlier chapters. The second direction is also how Chapter 11 tests them.

Chapter 3 warned against switching from `ld` to `gcc` as a way to fix a link
error. This chapter makes that switch deliberately, and the differences it
brings are the subject of the chapter.

## 9.1 What changes with the C library

When `gcc` links a program, it adds the C runtime: startup code that
provides `_start`, initializes the C library, and then calls a function
named `main`. Your program supplies `main` instead of `_start`, and `main`
is an ordinary function under the System V ABI:

```c
int main(int argc, char **argv);
```

`argc` arrives in `edi` and `argv` in `rsi`, already extracted from the
stack layout of Chapter 8. `main` returns its exit status in `eax`, and the
runtime passes it to the C library's `exit`, which flushes buffered output
and then ends the process.

`gcc` is used here only as a linker driver: it runs `ld` with the runtime's
object files, the C library, and the right options. NASM still assembles the
`.asm` files.

## 9.2 Position-independent executables

By default, `gcc` on current Linux distributions builds a
*position-independent executable* (PIE): the kernel may load it at a
different address each time it runs, which makes some attacks harder.
`file` reports the difference:

```text
args: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), dynamically linked, ...
```

Code in a PIE cannot contain absolute addresses of its own data, because
those addresses are not known until the program is loaded. It must use
`rip`-relative addressing, which the book's examples have used from the
start. Three rules follow for NASM source:

- Write `default rel` at the top of the file. It makes every `[label]`
  operand `rip`-relative, so a forgotten `rel` cannot produce an absolute
  address.
- Call functions in shared libraries as `call printf wrt ..plt`. The
  procedure linkage table (PLT) is a small table of jumps that the dynamic
  loader fills in with the library function's actual address.
- Load an address with `lea`, never with `mov reg, label`, and never index
  from a label directly (Chapter 8).

Breaking these rules produces link errors or warnings, depending on the
instruction:

| Source | Result with `gcc` |
| --- | --- |
| `call printf` | error: relocation `R_X86_64_PC32` against symbol `printf@@GLIBC_2.2.5` can not be used when making a PIE object |
| `mov eax, [v + 8*rcx]` | error: relocation `R_X86_64_32S` against `.data` can not be used when making a PIE object |
| `mov rdi, format` | warnings: relocation in read-only section `.text`; creating `DT_TEXTREL` in a PIE |

The last row is the dangerous one: `mov rdi, format` loads a 64-bit
absolute address, and the linker accepts it by asking the loader to patch
the code at startup, a *text relocation*. The program runs, but its code
pages must be writable while the loader patches them. Link with
`-Wl,--fatal-warnings` to turn those warnings into a failed build, as
Chapter 3 did for `ld`.

`gcc -no-pie` builds a traditional executable at a fixed address, where all
three forms link. Use it only when the specification says so; an agent that
adds `-no-pie` to make a link error go away has hidden a portability
problem rather than fixed it.

## 9.3 Call a C function

This program prints each command-line argument with its index and length,
using `strlen` and `printf` from the C library. Save it as `args.asm`:

```nasm
default rel                     ; [label] means [rel label] in this file

global main

extern printf
extern strlen

section .rodata
format: db "%d %zu %s", 10, 0

section .text
; int main(int argc, char **argv)
main:
    push rbx                    ; three callee-saved registers; with
    push r12                    ; the return address that makes 32 bytes,
    push r13                    ; so rsp is a multiple of 16 again

    mov ebx, edi                ; rbx = argc
    mov r12, rsi                ; r12 = argv
    xor r13d, r13d              ; r13 = index

.next:
    cmp r13, rbx
    jae .done
    mov rdi, [r12 + 8*r13]
    call strlen wrt ..plt       ; rax = length of argv[r13]

    lea rdi, [format]
    mov esi, r13d
    mov rdx, rax
    mov rcx, [r12 + 8*r13]
    xor eax, eax                ; variadic call: no vector registers used
    call printf wrt ..plt

    inc r13
    jmp .next

.done:
    xor eax, eax                ; return 0
    pop r13
    pop r12
    pop rbx
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
```

Build and run it:

```sh
nasm -f elf64 -Werror -o args.o args.asm
gcc -Wl,--fatal-warnings -o args args.o
./args one 'two words'
```

```text
0 6 ./args
1 3 one
2 9 two words
```

The format string ends with a zero byte, because `printf` expects a C
string. Its arguments follow the calling convention from Chapter 7: the
format in `rdi`, then `esi`, `rdx`, and `rcx` for the three values. `%d`
reads a 32-bit `int`, so the index goes in `esi`; `%zu` reads a 64-bit
`size_t`, the type `strlen` returns.

`printf` is *variadic*: it accepts a variable number of arguments. For a
variadic call, the ABI requires `al` to hold the number of vector registers
used for arguments, an upper bound from 0 to 8. Floating-point arguments
travel in vector registers (`xmm0` to `xmm7`), and integer arguments do not
count. This call passes none, so `xor eax, eax` sets `al` to zero.

The C library's functions are ordinary ABI functions, so they may change
every caller-saved register. The loop keeps `argc`, `argv`, and the index in
callee-saved registers, and `main` saves and restores those registers for
its own caller, the C runtime.

The last line declares an empty `.note.GNU-stack` section with no execute
permission. It tells the linker that this object does not need an
executable stack. `ld -z noexecstack` stated that for the whole program in
earlier chapters; with `gcc`, each object should state it, because some
toolchains warn or make the stack executable when an object lacks the note.

## 9.4 Alignment now matters

Chapter 7 claimed that misalignment does no harm until the code calls
something that depends on it. The C library does. This program prints a
floating-point number, which `printf` receives in `xmm0`:

```nasm
default rel
global main
extern printf
section .rodata
format: db "%.1f", 10, 0
half:   dq 0.5
section .text
main:
    sub rsp, 8                  ; aligned: entry rsp is 8 past a multiple of 16
    lea rdi, [format]
    movsd xmm0, [half]
    mov eax, 1                  ; one vector register holds an argument
    call printf wrt ..plt
    xor eax, eax
    add rsp, 8
    ret
section .note.GNU-stack noalloc noexec nowrite progbits
```

It prints `0.5`. Change `sub rsp, 8` and `add rsp, 8` to 16, so that the call
happens with `rsp` a multiple of 16 plus eight, and the program crashes with
a segmentation fault. When `al` is nonzero, `printf` saves the vector
registers with instructions that require 16-byte-aligned addresses.

With integer arguments only, the misaligned version happens to work. That
is the trap. An earlier draft of `args.asm` had a fourth adjustment,
`sub rsp, 8`, after the three pushes, on the mistaken belief that three
pushes left the stack misaligned. Every test passed, because neither
`strlen` nor an integer-only `printf` depends on alignment. GDB shows the
difference: stop at `printf` and print `rsp` modulo 16.

```sh
gdb -q -batch -ex 'break printf' -ex run -ex 'print (long)$rsp % 16' ./args
```

The correct version prints 8, the value a function sees at entry when its
caller was aligned. The draft printed 0. The program would have crashed the
first time someone added a `%f` to the format string. Count the pushes by
hand, and check the count in the debugger, whenever assembly calls C.

## 9.5 Leave through the C library

The C library buffers output: `printf` collects text in memory and writes
it when the buffer fills, at a newline if standard output is a terminal, or
when the program exits through the library. A program that ends with the
`exit` system call skips that last step.

Replace `main`'s return with the raw system call after a `printf`:

```nasm
    lea rdi, [format]
    xor eax, eax
    call printf wrt ..plt
    mov eax, 60                 ; exit system call: skips the C library
    xor edi, edi
    syscall
```

On a terminal the text appears, because the terminal is line-buffered and
the format ends with a newline. Redirect the output to a file or a pipe and
it is gone: the file is empty, because the buffer was never written. The
fix is to return from `main`, or to call the C library's `exit`. In a
program that uses the C library, the raw `exit` system call is a review
finding even when the program works in a terminal.

## 9.6 Call assembly from C

The other direction needs a C declaration for each assembly function. Its
prototype is a promise that the assembly code keeps the ABI's rules for the
declared types. Save the declarations as `asmlib.h`:

```c
/* Functions implemented in assembly (strings.asm, format.asm, io.asm). */
#ifndef ASMLIB_H
#define ASMLIB_H

#include <stddef.h>
#include <stdint.h>

size_t string_length(const char *s);
int parse_i64(const char *s, int64_t *result);
char *format_i64(int64_t value, char *end);
long write_all(int fd, const void *buffer, size_t length);

#endif
```

Each declaration follows from the function's contract comment.
`parse_i64` takes a string in `rdi` and a result address in `rsi`, and
returns a status in `eax`, which is an `int`. `format_i64` returns an
address, so it returns a pointer. `write_all` returns zero or a negative
error number in the full `rax`, a `long`.

This program calls them. Save it as `demo.c`:

```c
#include <inttypes.h>
#include <stdio.h>

#include "asmlib.h"

int main(void)
{
    const char *inputs[] = { "42", "-9223372036854775808", "12a", "" };

    for (size_t i = 0; i < sizeof inputs / sizeof inputs[0]; i++) {
        int64_t value = 0;
        int status = parse_i64(inputs[i], &value);
        printf("parse_i64(\"%s\") = %d, value %" PRId64 "\n",
               inputs[i], status, value);
    }

    char buffer[32];
    char *end = buffer + sizeof buffer - 1;
    *end = '\0';
    char *text = format_i64(-1234567, end);
    printf("format_i64 -> \"%s\", %zu characters\n",
           text, string_length(text));
    return 0;
}
```

```text
parse_i64("42") = 0, value 42
parse_i64("-9223372036854775808") = 0, value -9223372036854775808
parse_i64("12a") = 1, value 0
parse_i64("") = 1, value 0
format_i64 -> "-1234567", 8 characters
```

`format_i64` does not write a terminating zero, so the program puts one at
the end of the buffer and passes its address as the end of the output area.
The rejected inputs leave `value` at the zero it was initialized with, which
confirms the contract's “unchanged” promise.

The C compiler checks calls against the prototype, but nothing checks the
prototype against the assembly. If `asmlib.h` declared `parse_i64` as
returning `int64_t`, the compiler would read all of `rax`, and the program
would still work, because `xor eax, eax` and `mov eax, 1` clear the upper
half. Declare it as returning `char`, and an assembly version that set only
`al` would also seem to work, until the leftover upper bits made a wrong
answer. The header is a specification that only tests can enforce.

## 9.7 Build the mixed program

The library files from Chapter 8 need one change: each gets the
`.note.GNU-stack` line at its end, because they are now linked by `gcc`.
NASM assembles them as before, and `gcc` compiles the C file and links:

```make
AS      := nasm
ASFLAGS := -f elf64 -Werror
CC      := gcc
CFLAGS  := -std=c17 -Wall -Wextra -O2
LDFLAGS := -Wl,--fatal-warnings

LIBRARY := strings.o format.o io.o

all: args demo

args: args.o
	$(CC) $(LDFLAGS) -o $@ $^

demo: demo.o $(LIBRARY)
	$(CC) $(LDFLAGS) -o $@ $^

%.o: %.asm linux.inc
	$(AS) $(ASFLAGS) -o $@ $<

demo.o: demo.c asmlib.h
	$(CC) $(CFLAGS) -c -o $@ $<

test: all
	bash test.sh

clean:
	rm -f args demo *.o

.PHONY: all test clean
```

`-Wl,--fatal-warnings` passes `--fatal-warnings` through `gcc` to the
linker. The `test.sh` in the code for this chapter compares the output of
both programs with the listings above.

When you link object files with `-l` libraries, order matters, unlike the
object files of Chapter 3: the linker searches a library only for symbols
that are still undefined at that point on the command line. Put libraries
after the objects that use them. The C library itself is added by `gcc`
automatically, at the end.

## 9.8 Review interop code

Calls across the language boundary combine every convention in Part II.
Review them with these questions:

- Is `rsp` a multiple of 16 at every call into C, counted from entry and
  checked in GDB?
- Is `al` set before every variadic call, to at least the number of vector
  registers that carry arguments?
- Does every value needed after a C call live in a callee-saved register?
- Is every data address loaded with `lea` or a `rip`-relative operand, and
  every library function called through `wrt ..plt`?
- Does the program leave through `main`'s return or the C library's
  `exit`, not the system call?
- Does each C prototype match the contract of the assembly function: the
  argument registers, the width of the return value, and who owns each
  buffer?
- Did the build change from `ld` to `gcc`, or gain `-no-pie`, for a reason
  stated in the specification?

A request to an agent can demand the evidence:

> Write `print_args.asm`, a `main` function for `gcc` that prints each
> argument on its own line with `puts`. Use `default rel` and call `puts`
> through the PLT. For each `call`, show `rsp` modulo 16, counting from
> `main`'s entry. List the registers whose values the loop needs after each
> call and confirm that all of them are callee-saved. Build with
> `-Wl,--fatal-warnings` and show the GDB command that confirms the
> alignment at `puts`.

This chapter completes the parts of the language the rest of the book
relies on. Part III turns to the working method: how to write the
specification an agent builds from, how to test and debug its result, and
how to review it, starting with specifications for low-level code.
