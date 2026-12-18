# Chapter 1: Work with an agent, think like an assembly programmer

Assembly is a small language with a large number of ways to be wrong. A
coding agent can draft instructions quickly, but it does not remove the need
to understand the machine state those instructions change. This chapter
sets up a working loop: state behavior precisely, ask for a small change,
assemble and run it, then use concrete evidence to decide what to do next.

## 1.1 What an agent can and cannot do for you

A coding agent can turn a short specification into NASM source, explain
registers and instruction choices, interpret assembler diagnostics, and
suggest a focused test. It can also confidently use the wrong calling
convention, omit an edge case, or explain code that does something different
from what you asked.

The difference matters especially in assembly. A high-level language hides
many details behind types and function calls. In assembly, the program's
state is explicit: general-purpose registers hold values, memory addresses
must be calculated, flags are changed by instructions, and the stack follows
a convention shared with other code. A mistake in any one of these can
produce a program that assembles successfully but behaves incorrectly.

Use the agent to reduce typing and explore alternatives. Use the machine to
check what the program actually does.

## 1.2 Set up the tools

These examples target 64-bit x86 Linux. Install NASM, GNU binutils, and GDB
using your distribution's package manager. Confirm that the assembler and
linker are available:

```sh
nasm -v
ld --version
gdb --version
```

The first example uses NASM's ELF64 object format and links directly with
GNU `ld`; it does not require a C compiler or a C runtime. If you are using
a different operating system or processor, stop here and choose the matching
target before asking an agent to write code. Assembly syntax and system-call
interfaces are platform-specific.

## 1.3 Give the agent a testable brief

Avoid a prompt like “write a hello world in assembly.” It leaves open the
processor, operating system, assembler, entry point, output, and build
method. A better request names those decisions and describes observable
behavior:

> Write a minimal x86-64 Linux program in NASM syntax. Use `_start` as the
> entry point, write exactly `Hello, world!` followed by one newline to
> standard output using the Linux `write` system call, then exit with status
> zero using the Linux `exit` system call. Do not use the C runtime. Show the
> source, explain the registers used by each system call, and give the
> commands to assemble and link it as an ELF64 executable.

This brief is small enough to check directly. It also asks for an
explanation, not just code. If you do not understand why an instruction or
register is there, ask the agent to explain it before moving on.

## 1.4 Build and run the first program

Here is one minimal implementation:

```nasm
global _start

section .rodata
message:     db "Hello, world!", 10
message_len: equ $ - message

section .text
_start:
    mov eax, 1                  ; Linux x86-64: write
    mov edi, 1                  ; file descriptor: standard output
    lea rsi, [rel message]      ; address of the bytes to write
    mov edx, message_len        ; number of bytes
    syscall

    mov eax, 60                 ; Linux x86-64: exit
    xor edi, edi                ; status: zero
    syscall
```

Save it as `hello.asm`, then build and run it:

```sh
nasm -f elf64 -o hello.o hello.asm
ld -o hello hello.o
./hello
```

The `db` directive places the message bytes in a read-only data section.
`message_len` is an assembly-time constant: `$` is the current assembly
position, so subtracting the label at the start gives the message's byte
length, including its newline.

On Linux x86-64, a system call number goes in `eax`. Its first three
arguments go in `rdi`, `rsi`, and `rdx`. For `write`, those arguments are
the file descriptor, buffer address, and byte count. For `exit`, the first
argument is the status code. These are Linux system-call rules, not the
System V AMD64 function-calling convention used when calling ordinary
functions. Later chapters compare the two.

This program is intentionally minimal. It assumes `write` completes the
whole request and does not check for an error. Real programs must handle
short writes and errors; the later I/O chapter will build that behavior.
Keep this limitation in the specification rather than letting an agent
quietly grow the first example into a larger program.

## 1.5 Verify the output, not the explanation

A successful assembly and link prove that the source is syntactically valid
and produced an executable. They do not prove that the output is right.
Capture the output and compare the bytes, including the final newline:

```sh
./hello > actual.txt
printf 'Hello, world!\n' > expected.txt
cmp expected.txt actual.txt
```

`cmp` prints nothing and exits successfully when the files match. Check the
exit status as well:

```sh
./hello
printf 'exit status: %s\n' "$?"
```

That second command reports the status of the program, not of `printf`.
You should see `exit status: 0`.

If a command fails, give the agent the exact command and diagnostic. Ask for
the smallest correction that addresses the evidence. Do not ask it to
rewrite the whole program just because one label is misspelled; a large
rewrite makes it harder to know whether the fix was correct.

## 1.6 Inspect the executable

The assembler translates source into machine instructions, and the linker
turns the object file into an executable. Inspecting the result is another
way to check the agent's work:

```sh
objdump -d -Mintel hello
```

The disassembly should show the `write` system call setup, the `syscall`
instruction, then the `exit` setup and another `syscall`. Addresses and
instruction encodings will vary with tool versions, so check the sequence
and operands rather than copying a disassembly listing as a golden output.

You can ask the agent to explain any instruction in the disassembly, then
compare its explanation with the source and the Linux ABI documentation.
This keeps the agent in the role of tutor: it helps you build a mental model
you can verify instead of asking you to trust a generated listing.

## 1.7 Keep each agent task small

For low-level code, ask for one behavior at a time. A useful task states:

- The target: x86-64 Linux, NASM, and the required output format.
- The behavior: inputs, outputs, and what should happen for invalid input.
- The boundaries: files the agent may change and commands it may run.
- The evidence: build commands, expected output, exit status, or test cases.
- The explanation: registers, flags, memory layout, and assumptions.

Read the diff before accepting it. Assemble and run the code yourself. When
a test fails, preserve the failing case and let the next change address that
case. This makes the work reviewable and gives the agent useful feedback
without handing over the definition of “correct.”

The next chapter builds the machine model behind this process: registers,
memory, flags, and the stack. Once those concepts are clear, you can ask an
agent for increasingly useful code and still recognize when its answer
needs correction.
