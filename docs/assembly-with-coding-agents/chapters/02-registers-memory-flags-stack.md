# Chapter 2: Registers, memory, flags, and the stack

The program in [Chapter 1](01-work-with-an-agent.md) passed values to Linux
in registers, but it treated those registers mostly as names in a recipe.
To write or review assembly, you need a clearer model: registers are small
storage locations inside the processor, memory is addressed byte by byte,
some instructions leave results in flags, and the stack is a region of
memory managed through a dedicated register. This chapter builds that model
with a program whose result can be checked by its exit status.

## 2.1 Registers are named pieces of machine state

An x86-64 processor has general-purpose registers that can hold integer
values and addresses. Commonly used names include `rax`, `rbx`, `rcx`,
`rdx`, `rsi`, `rdi`, and `rsp`. The `r` prefix identifies the 64-bit
registers. Many have smaller names for their low-order bits:

| 64-bit | Low 32-bit | Low 16-bit | Low 8-bit |
| --- | --- | --- | --- |
| `rax` | `eax` | `ax` | `al` |
| `rbx` | `ebx` | `bx` | `bl` |
| `rcx` | `ecx` | `cx` | `cl` |
| `rdx` | `edx` | `dx` | `dl` |
| `rsi` | `esi` | `si` | `sil` |
| `rdi` | `edi` | `di` | `dil` |

These are not separate registers. They name overlapping parts of the same
register. Writing to `al` changes just the low eight bits of `rax`; the
other bits remain unchanged. Writing to `eax` is a special case: in
64-bit mode, it also clears the upper 32 bits of `rax`. This is why the
Chapter 1 example can put the small system-call number in `eax` before
`syscall` without separately clearing `rax`.

The register name communicates the size of the operation. For example,
`mov eax, 7` writes a 32-bit value, while `mov rax, 7` writes a 64-bit
value. Choose widths deliberately, especially when values could be
negative, larger than 32 bits, or used as addresses.

## 2.2 Values and addresses are different

An immediate value is written directly in an instruction:

```nasm
mov rax, 42
```

After this instruction, `rax` contains the number 42. A memory operand in
square brackets instead means “read from” or “write to” a memory address:

```nasm
mov [rel result], rax
```

This stores the contents of `rax` at the address named by `result`.
Conversely, `mov rax, [rel result]` loads the value stored there into
`rax`.

The `lea` instruction calculates an address without reading the data at
that address. In Chapter 1, `lea rsi, [rel message]` puts the address of the
message in `rsi`; it does not put the first characters of the message
there. The `rel` qualifier asks NASM to encode a position-relative address,
which is useful for data labels in 64-bit code.

Memory is a sequence of bytes. Labels give names to locations; they do not
give the data an automatic type. The instruction's operand width tells the
processor how many bytes to read or write. NASM can infer a width from a
register, as in `mov [rel result], rax`. When the operands do not specify a
width, state it explicitly:

```nasm
cmp qword [rel result], 42
```

Here `qword` tells NASM that the memory operand is eight bytes wide. Other
common size words are `byte` (one byte), `word` (two bytes), and `dword`
(four bytes).

## 2.3 Instructions can leave clues in flags

The processor's flags record facts about the result of some instructions.
For example, `add` updates flags based on the sum, and `cmp` updates flags
as if it subtracted its second operand from its first, without keeping the
subtraction result. Conditional jumps read those flags:

```nasm
cmp rax, 42
je .equal
```

`je` (jump if equal) branches when the zero flag, `ZF`, is set. For `cmp`,
that means the operands were equal. `jne` branches when they were not equal.
Other conditions check signed or unsigned comparisons; the right choice
depends on how the values are meant to be interpreted.

Treat a comparison and its conditional jump as a pair. An instruction
between them that changes flags can replace the result of the comparison.
For instance, `add`, `sub`, `cmp`, `test`, and `xor` update flags. A `mov`
does not. If an agent inserts an instruction between `cmp` and `je`, check
whether that instruction overwrites the flags before trusting the branch.

## 2.4 The stack is memory with a convention

`rsp` holds the address at the top of the stack. On x86-64, `push rax`
decreases `rsp` by eight and stores the value of `rax` there. `pop rax`
loads the top eight bytes into `rax` and increases `rsp` by eight. The stack
grows toward lower addresses.

The stack is useful for temporary values and for function calls. A `call`
instruction saves the address of the next instruction on the stack before
jumping to a function; `ret` takes that saved address back and continues
there. Functions also follow rules about stack alignment and which
registers must be preserved. Those rules are part of the System V AMD64
ABI, which we will use when calling functions in a later chapter.

At `_start`, this program is not inside a function called by C code. It can
still use `push` and `pop`, but it must keep its stack balanced: every push
needs a matching pop before the program exits or calls code that depends on
the stack layout.

## 2.5 A small program using all four ideas

This program adds two values, stores the result in memory, compares it, and
temporarily saves it on the stack. It exits with status zero if the checks
pass, and status one if one fails:

```nasm
global _start

section .bss
result: resq 1

section .text
_start:
    mov rax, 17
    mov rbx, 25
    add rax, rbx
    mov [rel result], rax

    cmp qword [rel result], 42
    jne .failed

    push rax
    xor eax, eax
    pop rax

    cmp rax, 42
    jne .failed

    mov eax, 60
    xor edi, edi
    syscall

.failed:
    mov eax, 60
    mov edi, 1
    syscall
```

The first two instructions put 17 and 25 in registers. `add` replaces the
value in `rax` with their sum, 42. The store writes that value into the
eight-byte `result` location reserved by `resq 1` in the uninitialized-data
section.

The first `cmp` reads the value back from memory. If it is not 42, `jne`
branches to the failure exit. Otherwise the program pushes the sum onto the
stack, clears `eax`, and pops the saved value back into `rax`. The second
comparison checks that the push and pop restored the value. The stack
pointer is back where it started before either exit path.

`xor eax, eax` is a common way to set a register to zero. It also updates
flags, which is why the program performs a new `cmp` before its next
conditional jump. The exit system calls use the same registers as in
Chapter 1: `eax` holds the Linux system-call number 60, and `edi` holds the
exit status.

## 2.6 Assemble and check the result

Save the program as `state.asm`, then build it directly as an ELF64
executable:

```sh
nasm -f elf64 -o state.o state.asm
ld -o state state.o
```

Run it and check the status:

```sh
./state
printf 'exit status: %s\n' "$?"
```

The expected status is zero. To check that the failure path works too, make
a temporary copy and change `mov rbx, 25` to `mov rbx, 24`. The resulting
program should exit with status one. Keep the original unchanged so the
passing version remains available for comparison.

## 2.7 Ask the agent to explain state changes

When an agent writes assembly, ask it to describe the state before and after
each instruction that matters. For this example, a useful review request is:

> Trace `rax`, `rbx`, `rsp`, and `result` through the successful path.
> Explain which instructions change flags, why each conditional jump takes
> its branch, and whether the stack pointer is restored before exit.

Then verify the explanation against the source, the test status, and a
debugger if needed. A trace that skips a register write or assumes a flag
survives an intervening instruction is a concrete review finding, not a
matter of style.

The next chapter follows this source through NASM, an ELF object file, and
the linker. Understanding those stages will help distinguish a source error
from an assembly error, a link error, or a program that runs but behaves
incorrectly.
