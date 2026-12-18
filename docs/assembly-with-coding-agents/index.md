# Assembly with Coding Agents

**A Practical Guide to x86-64 Linux and NASM**

Learn how to write, understand, and verify assembly programs with the help
of coding agents. The examples target x86-64 Linux and NASM. The goal is not
to have an agent produce opaque code for you, but to use it as a tutor and
pair programmer while you retain control of the program's behavior.

The book starts with a small working program and builds toward functions,
memory, data structures, and a complete command-line program. Each step
connects the assembly to the machine model, Linux interfaces, and checks
that can be run locally.

## Who this book is for

You should be comfortable using a terminal and reading a small program in a
high-level language. No previous assembly experience is required. The
examples assume a 64-bit x86 Linux environment with NASM, GNU binutils,
and GDB installed.

## How to use the coding agent

Ask the agent to explain its choices, especially register use, flags,
calling conventions, and memory layout. Give it a precise behavior to
implement, then assemble and run the result yourself. Treat compiler output,
tests, and debugger state as evidence; an agent's confident explanation is
not proof that the program is correct.

The command examples use a local agent with permission to read and edit the
book's example files and run the stated build and test commands. Review each
proposed change before accepting it. Do not give an agent access to files,
credentials, or system privileges that the exercise does not need.

## Contents

### Part I — Start with the machine

- [Chapter 1: Work with an agent, think like an assembly programmer](chapters/01-work-with-an-agent.md)
- [Chapter 2: Registers, memory, flags, and the stack](chapters/02-registers-memory-flags-stack.md)
- [Chapter 3: From source file to executable: NASM, object files, and linking](chapters/03-source-to-executable.md)
- [Chapter 4: The x86-64 Linux system-call interface](chapters/04-system-call-interface.md)

### Part II — Build programs one concept at a time

- [Chapter 5: Your first program: output, exit, and error cases](chapters/05-first-program.md)
- [Chapter 6: Arithmetic, comparisons, and control flow](chapters/06-arithmetic-control-flow.md)
- [Chapter 7: Functions, the System V AMD64 ABI, and stack discipline](chapters/07-functions-abi-stack.md)
- [Chapter 8: Arrays, strings, and addressing modes](chapters/08-arrays-strings-addressing.md)
- [Chapter 9: Calling C libraries and interoperating with C](chapters/09-calling-c.md)

### Part III — Make agent-assisted work reliable

- [Chapter 10: Writing specifications and prompts for low-level code](chapters/10-specifications-and-prompts.md)
- [Chapter 11: Testing behavior and inspecting machine code](chapters/11-testing-and-inspection.md)
- [Chapter 12: Debugging with GDB and reading failures](chapters/12-debugging-with-gdb.md)
- [Chapter 13: Reviewing agent-generated assembly for correctness and safety](chapters/13-reviewing-agent-generated-assembly.md)
- [Chapter 14: A complete command-line program, from brief to verified build](chapters/14-complete-program.md)

The example code for each chapter is in the repository's
`code/chapterN` directories.
