# Chapter 3: From source file to executable: NASM, object files, and linking

Every program so far has been built with two commands: `nasm`, then `ld`.
Together with running the result, those commands form three stages, and
each stage fails in its own way. A source error stops the assembler. A
missing symbol stops the linker. A program can also pass both stages and
still crash or return the wrong result. When something fails, first decide
which stage reported it. That tells you what evidence to collect and what
kind of fix to accept from an agent.

This chapter follows `state.asm` from
[Chapter 2](02-registers-memory-flags-stack.md) through NASM, an ELF object
file, and the GNU linker. It then splits the program into two source files
and turns the build into one repeatable command.

## 3.1 Three stages, three kinds of evidence

The path from source file to running program has three steps:

| Stage | Tool | Input | Output | Typical failure |
| --- | --- | --- | --- | --- |
| Assemble | `nasm` | one `.asm` source file | one `.o` object file | syntax error, unknown symbol, invalid operands |
| Link | `ld` | one or more `.o` files | an executable | undefined reference, missing entry point |
| Run | the kernel | the executable | output and exit status | crash, wrong output, wrong status |

The assembler translates one source file at a time. It knows the labels and
instructions in that file, but not where the code will finally be placed in
memory or what other files will provide. The linker combines object files,
gives every label its final address, and records where execution starts.
When you run the program, the kernel maps the executable into memory and
jumps to that starting address.

Each stage checks different things. NASM can tell you that an instruction is
misspelled; it cannot tell you that a symbol defined in another file is
missing. The linker can tell you that, but it cannot tell you that the
program writes to read-only memory. Only running the program reveals that,
and only a test shows that a program which runs without crashing produces
the right result.

## 3.2 What NASM puts in an object file

Assemble Chapter 2's program and ask what kind of file NASM produced:

```sh
nasm -f elf64 -o state.o state.asm
file state.o
```

`-f elf64` selects the 64-bit ELF object format used by Linux. `file`
reports:

```text
state.o: ELF 64-bit LSB relocatable, x86-64, version 1 (SYSV), not stripped
```

*Relocatable* means the file is not ready to run. It holds machine code and
data in named sections, a symbol table that names locations within those
sections, and relocation records that list places the linker must still fill
in. List the symbols with `nm`:

```sh
nm state.o
```

```text
0000000000000000 T _start
0000000000000031 t _start.failed
0000000000000000 b result
```

Each line shows a value, a type letter, and a name. In an object file, the
value is an offset within the symbol's section, not a memory address; that
is why `_start` and `result` are both at zero. `T` and `t` mark symbols in
the code section, `.text`. `b` marks a symbol in `.bss`. An uppercase letter
means the symbol is global, so the linker can use it to connect files. A
lowercase letter means it is local to this object file.

`_start` is global because the source says `global _start`. `result` is
local because nothing exports it. The label written as `.failed` appears as
`_start.failed`: NASM treats a label that begins with a dot as local to the
preceding ordinary label and builds its full name from both. That is why
each function in a larger program can have its own `.failed` label without
a collision.

## 3.3 Relocations mark the gaps the linker fills

`[rel result]` asks for an address relative to the instruction pointer,
`rip`. While an instruction executes, `rip` holds the address of the next
instruction, so the encoded instruction must contain the distance from there
to `result`. NASM cannot compute that distance. `result` is in `.bss`, the
code is in `.text`, and the linker has not yet decided where either section
will go. NASM writes placeholder bytes and a relocation record instead.
Disassemble the object file with its relocations shown:

```sh
objdump -dr -Mintel state.o
```

The two instructions that use `result` look like this:

```text
   d:   48 89 05 00 00 00 00    mov    QWORD PTR [rip+0x0],rax        # 14 <_start+0x14>
                        10: R_X86_64_PC32       .bss-0x4
  14:   48 83 3d 00 00 00 00    cmp    QWORD PTR [rip+0x0],0x2a        # 1c <_start+0x1c>
  1b:   2a
                        17: R_X86_64_PC32       .bss-0x5
```

Read the first relocation as an instruction to the linker: at offset `0x10`
in `.text`, store the 32-bit distance to the start of `.bss`, adjusted by
−4. The offset is where the four placeholder bytes begin. The adjustment
turns “distance from the placeholder” into “distance from the next
instruction,” which is what `rip`-relative addressing uses. In the `cmp`, a
one-byte immediate (`2a`, the value 42) follows the placeholder, so the
adjustment is −5. The record names `.bss` rather than `result` because
`result` is a local symbol; NASM describes it as an offset from the start of
its section, here zero.

The `jne` instructions have no relocations. Their target is in the same
section, so NASM already knows the distance.

The first instruction of the disassembly is worth checking too:

```text
   0:   b8 11 00 00 00          mov    eax,0x11
```

The source says `mov rax, 17`. NASM chose the shorter encoding of
`mov eax, 17`, which has the same effect because writing `eax` clears the
upper half of `rax`, as Chapter 2 explained. The disassembly shows what the
processor will execute, and that is not always a character-for-character
copy of the source. Other NASM versions may make different choices.

A listing file shows the same information next to the source. Ask NASM to
write one while it assembles:

```sh
nasm -f elf64 -l state.lst -o state.o state.asm
```

Lines 8 to 14 of `state.lst` read:

```text
     8 00000000 B811000000                  mov rax, 17
     9 00000005 BB19000000                  mov rbx, 25
    10 0000000A 4801D8                      add rax, rbx
    11 0000000D 488905(00000000)            mov [rel result], rax
    12
    13 00000014 48833D(00000000)2A          cmp qword [rel result], 42
    14 0000001C 7513                        jne .failed
```

Each row gives the source line number, the offset in the section, the bytes
generated, and the source text. Bytes in parentheses are placeholders the
linker will replace. When you ask an agent to explain an encoding or to
justify an instruction choice, a listing lets you check each claim against a
specific source line and byte sequence.

## 3.4 What the linker decides

Link the object file into an executable:

```sh
ld -o state state.o
file state
```

```text
state: ELF 64-bit LSB executable, x86-64, version 1 (SYSV), statically linked, not stripped
```

The linker did four things. It laid out the sections of its input files in
memory, assigned each symbol a final address, filled in each relocation, and
recorded the entry point. Unless told otherwise, the entry point is the
address of the symbol `_start`. List the symbols again:

```sh
nm state
```

```text
0000000000402000 B __bss_start
0000000000402000 B _edata
0000000000402008 B _end
0000000000401000 T _start
0000000000401031 t _start.failed
0000000000402000 b result
```

The values are now memory addresses. `_start.failed` is still `0x31` bytes
after `_start`, because the linker moves a section as a whole.
`__bss_start`, `_edata`, and `_end` were not in the source; the linker
defines them to mark the boundaries of the data area. Check the entry point
recorded in the ELF header:

```sh
readelf -h state | grep Entry
```

```text
  Entry point address:               0x401000
```

That is the address of `_start`. Now disassemble the executable:

```sh
objdump -d -Mintel state
```

The store to `result` now reads:

```text
  40100d:       48 89 05 ec 0f 00 00    mov    QWORD PTR [rip+0xfec],rax        # 402000 <__bss_start>
```

The placeholder has become `ec 0f 00 00`, the little-endian encoding of
`0xfec`. The next instruction starts at `0x401014`, and
`0x401014 + 0xfec = 0x402000`, the address of `result`. `objdump` labels the
target `__bss_start` because that linker-defined symbol has the same
address. The exact addresses depend on your linker's defaults. Check the
relationship, that the distance leads from the next instruction to
`result`, rather than the numbers.

## 3.5 Segments decide what the running program may do

Sections organize the object file for the linker. The kernel works with
segments instead: ranges of the file to map into memory, each with access
permissions. List them with `readelf`:

```sh
readelf -l -W state
```

```text
Program Headers:
  Type           Offset   VirtAddr           PhysAddr           FileSiz  MemSiz   Flg Align
  LOAD           0x000000 0x0000000000400000 0x0000000000400000 0x0000e8 0x0000e8 R   0x1000
  LOAD           0x001000 0x0000000000401000 0x0000000000401000 0x00003d 0x00003d R E 0x1000
  LOAD           0x001000 0x0000000000402000 0x0000000000402000 0x000000 0x000008 RW  0x1000

 Section to Segment mapping:
  Segment Sections...
   00
   01     .text
   02     .bss
```

The first segment holds the ELF headers and is read-only. The second holds
`.text` and is readable and executable (`R E`), but not writable. The third
holds `.bss` and is readable and writable (`RW`). Its file size is zero and
its memory size is eight: uninitialized data takes no space in the file, and
the kernel provides zero-filled memory when the program starts.

These permissions are enforced while the program runs. To see that, make a
copy of `state.asm` named `readonly.asm` and move `result` into read-only
data. Replace

```nasm
section .bss
result: resq 1
```

with

```nasm
section .rodata
result: dq 0
```

Then build and run the copy:

```sh
nasm -f elf64 -o readonly.o readonly.asm
ld -o readonly readonly.o
./readonly
printf 'exit status: %s\n' "$?"
```

Both tools succeed. The shell then reports a segmentation fault, and the
exit status is 139: 128 plus 11, the number of the `SIGSEGV` signal. The
first `mov [rel result], rax` tries to write to a page mapped read-only, and
the processor refuses. Neither NASM nor `ld` could object, because a store
to a read-only address is a valid instruction. Only the running program
discovers the conflict. Running `readelf -l -W readonly` shows `.rodata` in a
segment marked `R`. Data that the program changes belongs in `.bss` or
`.data`.

## 3.6 Read the error at the stage that reported it

Assembler messages name a source file and a line. Make a temporary copy of
`state.asm` named `broken.asm`, misspell the `mov` on line 9 as `mvo`, and
assemble the copy:

```text
broken.asm:9: error: instruction expected, found `mvo rbx'
```

The fix belongs exactly where the message points. A misspelled label is
similar, but it can produce more than one message. Undo the change, then
replace `[rel result]` on line 11 with `[rel reslt]`:

```text
broken.asm:11: error: symbol `reslt' not defined
broken.asm:27: error: label `_start.failed' changed during code generation (offset 0x32 -> 0x2a) [-w+error=label-redef-late]
```

Only the first error describes the mistake. The second is a side effect of
it and disappears when `reslt` is corrected; your NASM version may not print
it at all. When the assembler reports several errors, fix the first one and
assemble again before reading the rest.

A message can also point away from the real cause. Assemble the unchanged
`state.asm` without the format option:

```sh
nasm -o state.o state.asm
```

```text
state.asm:8: error: instruction not supported in 16-bit mode
state.asm:9: error: instruction not supported in 16-bit mode
state.asm:10: error: instruction not supported in 16-bit mode
```

The list continues for most of the file, even though the source is correct.
Without `-f`, NASM produces its default format, a flat binary of 16-bit
code, in which 64-bit registers do not exist. When every instruction in a
file that assembled before suddenly fails, check the command before the
source.

Linker messages name a symbol and an object file. Return to `broken.asm`
with the misspelled `reslt`. A tempting “fix” is to declare the name as
external by adding a line below `global _start`:

```nasm
extern reslt
```

NASM now accepts the file, because `extern` promises that another object
file will define `reslt`. No other object file does, so the linker reports:

```text
ld: broken.o: in function `_start':
broken.asm:(.text+0x10): undefined reference to `reslt'
```

Your linker may print its full path, such as
`/usr/bin/x86_64-linux-gnu-ld.bfd`, instead of `ld`. The location
`.text+0x10` is the relocation offset from Section 3.3: the placeholder in
the `mov` that starts at offset `0xd`. The `extern` line did not fix the
error; it moved the error to a later stage. In an agent's diff, an `extern`
added to silence an assembler error deserves a question: which file is
supposed to define this symbol?

Some linker problems produce only a warning. Make a fresh copy of
`state.asm`, delete the `global _start` line, then assemble and link it:

```text
ld: warning: cannot find entry symbol _start; defaulting to 0000000000401000
```

`ld` exits with status zero, the executable exists, and running it also
gives status zero. That is luck. Without a global `_start`, the linker used
the start of `.text` as the entry point, and `_start` happens to be the
first instruction there. Place a helper routine or constant data ahead of
it, and the program starts by executing the wrong bytes. Treat linker
warnings as failures until you have explained them. Section 3.8 makes the
build enforce that.

## 3.7 Link more than one object file

Larger programs are split across source files, and the linker connects
them. Move the expected value into its own file, `values.asm`:

```nasm
global expected

section .rodata
expected: dq 42
```

Then write `check.asm`, which uses it:

```nasm
global _start
extern expected

section .bss
result: resq 1

section .text
_start:
    mov rax, 17
    mov rbx, 25
    add rax, rbx
    mov [rel result], rax

    mov rcx, [rel expected]
    cmp [rel result], rcx
    jne .failed

    push rax
    xor eax, eax
    pop rax

    cmp rax, rcx
    jne .failed

    mov eax, 60
    xor edi, edi
    syscall

.failed:
    mov eax, 60
    mov edi, 1
    syscall
```

`global expected` exports the symbol from `values.o`, and `extern expected`
declares that `check.o` uses a symbol defined elsewhere. This time `extern`
is correct, because the other file exists. The program loads `expected` into
`rcx` before comparing, because `cmp` cannot take two memory operands; NASM
rejects `cmp [rel result], [rel expected]` with “invalid combination of
opcode and operands.” The push, `xor`, and pop do not change `rcx`, so the
second comparison can reuse it.

Assemble each file, then link both objects:

```sh
nasm -f elf64 -o check.o check.asm
nasm -f elf64 -o values.o values.asm
ld -o check check.o values.o
./check
printf 'exit status: %s\n' "$?"
```

The status should be zero. `nm check.o` lists the external symbol as
`U expected`: undefined in this object, to be supplied by another. If you
leave `values.o` off the `ld` command line, the linker reports the gap:

```text
ld: check.o: in function `_start':
check.asm:(.text+0x17): undefined reference to `expected'
```

In the linked executable, `nm check` shows `expected` with type `R`, at an
address in a read-only segment.

The order of object files on the `ld` command line affects where their
sections are placed, not whether their symbols are found. Libraries behave
differently; Chapter 9 returns to them when calling C code.

## 3.8 Make the build one command

Typing each command works for one file. With several, it is easy to forget
a file, use inconsistent flags, or run an old executable. A `Makefile`
records the build once, so that you and the agent run the same steps:

```make
AS      := nasm
ASFLAGS := -f elf64
LD      := ld
LDFLAGS := --fatal-warnings -z noexecstack

check: check.o values.o
	$(LD) $(LDFLAGS) -o $@ $^

%.o: %.asm
	$(AS) $(ASFLAGS) -o $@ $<

test: check
	./check

clean:
	rm -f check *.o

.PHONY: test clean
```

The `check` rule links both objects; `$@` stands for the target and `$^` for
all its prerequisites. The pattern rule builds any `.o` file from the `.asm`
file of the same name, with `$<` naming that source file. `make` rebuilds
only what is out of date: edit `values.asm`, and it reassembles `values.o`
and relinks, but leaves `check.o` alone. Recipe lines must start with a tab
character. If an editor or agent replaces the tabs with spaces, `make` stops
with a “missing separator” error.

Two linker flags make the build stricter. `--fatal-warnings` turns linker
warnings into errors, so a missing `global _start` now stops the build and
leaves no executable behind:

```text
ld --fatal-warnings -z noexecstack -o check check.o values.o
ld: warning: cannot find entry symbol _start; defaulting to 0000000000401000
make: *** [Makefile:7: check] Error 1
```

`-z noexecstack` marks the program's stack as non-executable. These programs
never run code from the stack, and saying so explicitly also avoids a
warning that some binutils versions print for NASM objects without a
`.note.GNU-stack` section. `--fatal-warnings` would otherwise turn that
warning into a failed build.

`make test` builds whatever is out of date, then runs the program. `make`
treats a nonzero exit status as a failure, so the program's own checks
become a test result. Change `expected` to 41 in `values.asm`, and the test
fails:

```text
nasm -f elf64 -o values.o values.asm
ld --fatal-warnings -z noexecstack -o check check.o values.o
./check
make: *** [Makefile:13: test] Error 1
```

Restore the value before moving on. From here, `make test` is the one
command to give an agent as the build-and-test step.

## 3.9 Ask the agent about the build, not only the source

When a build fails, give the agent the same evidence you would use
yourself: the command, its complete output, and the stage that failed. A
paraphrase drops the details a diagnosis depends on, such as the symbol
name, the section offset, and the file. A useful request looks like this:

> `make test` fails at the link step with the output below. Identify the
> symbol and object file the linker is reporting, explain why NASM accepted
> the source, and propose the smallest source change that fixes the cause.
> Do not change the Makefile or the linker flags. Run `make test` after the
> change and report the result.

Naming the stage matters. An agent that treats a link error as a syntax
problem will look in the wrong place, and one that treats a crash as a build
problem will change the wrong file.

Then review the fix as carefully as any other change. Some edits make a
build succeed by hiding the problem:

- An `extern` added for a name that should be defined in the same file.
  Check the spelling first.
- A removed `--fatal-warnings`, or a new flag that silences a warning,
  without an explanation of what the warning meant.
- A switch from `ld` to `gcc`. `gcc` links in the C runtime, which defines
  its own `_start` and calls a `main` function. With these programs it fails
  with “multiple definition of `_start`” and “undefined reference to
  `main`.” Using the C runtime is a design decision, which Chapter 9 makes
  deliberately; it is not a link fix.
- Data moved to a different section to stop a crash, without a statement of
  whether the program needs to write that data.

Accept a build fix when you can say which stage failed, why it failed, and
how the change addresses that cause. A successful build on its own does not
tell you that.

Every program so far ends with a system call. The next chapter examines that
interface: how Linux identifies system calls, which registers carry
arguments and results, which registers the kernel changes, and how errors
are reported. Those rules decide whether an agent's system-call code is
correct, and the build from this chapter is how you will check it.
